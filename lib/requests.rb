# frozen_string_literal: true

require 'sparql'

# Requests: records submitted through a user-facing form that an administrator
# later APPLIES to another record (or turns into a new one) instead of editing
# that record directly. The institute's first use is the member request forms
# (Alta, Cambio, Baja): a person asks to be added, changed or removed, and the
# personnel office applies the request to the member record.
#
# Nothing here knows about members. A form is a request form when the ontology
# says so, on the form class:
#
#   local:applies-to            the form whose records requests are applied to
#   local:apply-may-create      true if applying may create a new record there
#   local:request-status-field  the (hidden) field holding the request's state;
#                               its answers carry local:request-state
#                               "pending" / "applied" / "rejected"
#   local:request-target-field  the (hidden) field that records which record
#                               the request was applied to
#   local:has-apply-settings    fixed values written into the target on apply
#                               (local:apply-sets-field / local:apply-sets-value)
#
# Applying copies every request field that the target form also has (the same
# question class means the same thing), adds the fixed values, and saves the
# target as a new version, so its history keeps the earlier one. Request fields
# the target has no place for (e.g. the date a change takes effect) go into
# that history entry's note.
#
# Which target record: only the target form's identifier fields
# (local:is-primary-id) are compared, exactly. Never names - identically named
# people exist (Mark's rule, 2026-12-14). A request that matches no record can
# only create one, and only if the form allows it; a request that matches a
# record can only be applied to it.
module CBGP
  module Requests
    class Error < StandardError; end

    @@config_cache = {}
    @@forms_cache = nil

    def self.clear_cache!
      @@config_cache = {}
      @@forms_cache = nil
    end

    def self.fragment(term)
      term.to_s.split('#').last
    end

    def self.query(sparql)
      SPARQL.parse("#{PREFIXES}\n#{sparql}").execute($ontology)
    end
    private_class_method :query

    # The request forms the ontology declares, e.g. ["memberrequest_alta", ...].
    def self.request_forms
      @@forms_cache ||= query('SELECT DISTINCT ?f WHERE { ?f local:applies-to ?t }').map { |r| fragment(r[:f]) }.sort
    end

    # The form's request configuration, or nil when it is not a request form.
    def self.config(form)
      form = form.to_s
      return @@config_cache[form] if @@config_cache.key?(form)

      @@config_cache[form] = build_config(form)
    end

    def self.build_config(form)
      return nil unless form.match?(/\A[A-Za-z0-9_][\w-]*\z/)

      row = query(<<~Q).first
        SELECT ?target ?create ?status ?link WHERE {
          cbgp:#{form} local:applies-to ?target ;
                       local:request-status-field ?status ;
                       local:request-target-field ?link .
          OPTIONAL { cbgp:#{form} local:apply-may-create ?create }
        }
      Q
      return nil unless row

      status_field = fragment(row[:status])
      states = query(<<~Q).to_h { |r| [r[:state].to_s, fragment(r[:answer])] }
        SELECT ?answer ?state WHERE {
          cbgp:#{status_field} local:answer-block ?block .
          ?answer rdfs:subClassOf ?block ; local:request-state ?state .
        }
      Q
      settings = query(<<~Q).map { |r| [fragment(r[:field]), fragment(r[:value])] }
        SELECT ?field ?value WHERE {
          cbgp:#{form} local:has-apply-settings ?s .
          ?s local:apply-sets-field ?field ; local:apply-sets-value ?value .
        }
      Q
      { form: form, target: fragment(row[:target]), may_create: row[:create].to_s == 'true',
        status_field: status_field, target_field: fragment(row[:link]), states: states, settings: settings }
    end
    private_class_method :build_config

    def self.request_form?(form)
      !config(form).nil?
    end

    # --- reading and writing a field by question class -------------------------

    def self.field(dataset, questionclass)
      dataset.fields.find { |f| f[:questionclass] == questionclass }
    end

    def self.get(dataset, questionclass)
      f = field(dataset, questionclass)
      f && f[:method] ? dataset.public_send(f[:method]) : nil
    end

    def self.set(dataset, questionclass, value)
      f = field(dataset, questionclass)
      raise Error, "#{dataset.form_type} has no field #{questionclass}" unless f && f[:method]

      multiple = f[:cardinality].to_s.casecmp('multiple').zero?
      dataset.public_send("#{f[:method]}=", multiple ? Array(value) : value)
    end

    # "pending", "applied" or "rejected". A request with no state yet (made
    # before the default existed, say) is pending.
    def self.state(request, cfg = config(request.form_type))
      stored = fragment(get(request, cfg[:status_field]))
      cfg[:states].key(stored) || 'pending'
    end

    # The target form's identifier fields that this request also carries a
    # value for: [[questionclass, value], ...].
    def self.identifiers(request, cfg = config(request.form_type))
      CBGP::Dataset.fields_for(cfg[:target]).select { |f| f[:is_external_primary].to_s == 'true' }.filter_map do |f|
        value = get(request, f[:questionclass])
        next if blank_field_value?(value) || value.is_a?(Array)

        [f[:questionclass], value.to_s.strip]
      end
    end

    # Primary ids of the target records sharing one of the request's
    # identifiers, exactly (the same exact search a "search link" runs).
    def self.matches(request, cfg = config(request.form_type))
      target_db = storage_dbname_for(cfg[:target])
      identifiers(request, cfg).flat_map do |qc, value|
        graphs = execute_search(dataset_type: target_db, search_params: { qc => value, "#{qc}__exact" => '1' }) || []
        graphs.map { |g| g.to_s.split('/').last }
      end.uniq
    end

    # --- the actions -------------------------------------------------------------

    # Applies a pending request: to the existing record +target_id+, or, with
    # +create: true+, as a new record. Returns the target record's primary id.
    def self.apply!(form:, request_id:, target_id: nil, create: false, language: current_language)
      cfg = config(form) or raise Error, "#{form} is not a request form"
      request = CBGP::Dataset.load_from_primary_id(database: form, primary_id: request_id)
      raise Error, ui_text('request.error_not_pending') unless state(request, cfg) == 'pending'

      found = matches(request, cfg)
      if create
        raise Error, ui_text('request.error_cannot_create') unless cfg[:may_create]
        raise Error, ui_text('request.error_exists') unless found.empty?

        target = CBGP::Dataset.new_with_defaults(type: cfg[:target], form: cfg[:target])
        oldid = nil
      else
        raise Error, ui_text('request.error_no_match') unless found.include?(target_id.to_s)

        target = CBGP::Dataset.load_from_primary_id(database: cfg[:target], primary_id: target_id)
        oldid = target_id.to_s
      end

      copy_fields(request, target, cfg)
      cfg[:settings].each { |qc, value| set(target, qc, value) }
      note = request_note(request, target, cfg, language: language)

      target.primary_id = SecureRandom.uuid if target.primary_id.to_s.strip.empty?
      result = write_dataset_to_db(dataset: target, oldid: oldid, form: cfg[:target], note: note)
      target.old_values = result&.dig(:old_values)
      # Answer triggers only (e.g. a status that sends an email), as for any
      # administrator save; form-level triggers are for user submissions.
      CBGP::Triggers.check_and_fire(dataset: target, check_form_level: false)

      set(request, cfg[:status_field], cfg[:states].fetch('applied'))
      set(request, cfg[:target_field], target.primary_id)
      write_dataset_to_db(dataset: request, oldid: request_id, form: form)
      target.primary_id
    end

    def self.reject!(form:, request_id:)
      cfg = config(form) or raise Error, "#{form} is not a request form"
      request = CBGP::Dataset.load_from_primary_id(database: form, primary_id: request_id)
      raise Error, ui_text('request.error_not_pending') unless state(request, cfg) == 'pending'

      set(request, cfg[:status_field], cfg[:states].fetch('rejected'))
      write_dataset_to_db(dataset: request, oldid: request_id, form: form)
    end

    # Copies every non-blank request value whose question class the target
    # form also has. Blank request fields leave the target's value alone.
    # A number the request form gave itself (local:numbers-field, e.g. the
    # CBGP ID of an Alta) only fills a target that has none: someone returning
    # keeps the number they already had.
    def self.copy_fields(request, target, cfg)
      target_fields = target.fields.map { |f| f[:questionclass] }
      numbered = CBGP::Dataset.form_numbered_fields(form: request.form_type)
      request.fields.each do |f|
        qc = f[:questionclass]
        next if [cfg[:status_field], cfg[:target_field]].include?(qc) || !target_fields.include?(qc) || f[:method].nil?

        value = request.public_send(f[:method])
        next if blank_field_value?(value)
        next if numbered.include?(qc) && !blank_field_value?(get(target, qc))

        set(target, qc, value)
      end
    end
    private_class_method :copy_fields

    # "Request: Personal: cambio de categoría o de grupo. Qué cambia: Categoría;
    # Fecha en que el cambio es efectivo: 2027-01-15" - the request fields the
    # target has no field for, for the target's history.
    def self.request_note(request, target, cfg, language:)
      target_fields = target.fields.map { |f| f[:questionclass] }
      extras = request.fields.filter_map do |f|
        qc = f[:questionclass]
        next if [cfg[:status_field], cfg[:target_field]].include?(qc) || target_fields.include?(qc) || f[:method].nil?

        value = request.public_send(f[:method])
        next if blank_field_value?(value)

        "#{f[:label]}: #{Array(value).map { |v| resolve_display_value(f, v) }.join(', ')}"
      end
      head = ui_text('request.history_note', language: language,
                                             form: cached_label_for_id(id: cfg[:form], language: language).to_s)
      ([head] + extras).join(' · ')
    end
    private_class_method :request_note

    # --- what the pages show ------------------------------------------------------

    # Everything the request panel on a request's page needs, or nil when
    # +form+ is not a request form.
    def self.panel_for(form:, entry:)
      cfg = config(form) or return nil
      st = state(entry, cfg)
      target_db = storage_dbname_for(cfg[:target])
      found = st == 'pending' ? matches(entry, cfg) : []
      {
        form: form,
        target_form: cfg[:target],
        target_label: cached_label_for_id(id: cfg[:target]).to_s,
        state: st,
        state_label: cached_label_for_id(id: cfg[:states][st].to_s).to_s,
        identifier_labels: CBGP::Dataset.fields_for(cfg[:target]).select { |f| f[:is_external_primary].to_s == 'true' }
                                        .map { |f| f[:label] },
        has_identifier: !identifiers(entry, cfg).empty?,
        may_create: cfg[:may_create],
        matches: found.map { |id| { id: id, label: record_label(cfg[:target], id), link: "/cbgp/dataset/#{target_db}/#{id}" } },
        applied_to: (id = get(entry, cfg[:target_field]).to_s).empty? ? nil : { id: id, link: "/cbgp/dataset/#{target_db}/#{id}" }
      }
    end

    # The first two shown fields of a record, e.g. a member's name and
    # surnames - enough to recognise it in a list.
    def self.record_label(form, primary_id)
      dataset = CBGP::Dataset.load_from_primary_id(database: form, primary_id: primary_id)
      shown = dataset.fields.reject { |f| f[:widget].to_s.end_with?('hiddenfield') || f[:method].nil? }.first(2)
      shown.map { |f| Array(dataset.public_send(f[:method])).join(' ') }.reject(&:empty?).join(' ')
    rescue StandardError
      primary_id
    end

    # The pending requests of every request form, newest first:
    # [{form:, form_label:, id:, label:, created:, link:}, ...]
    def self.pending
      request_forms.group_by { |f| storage_dbname_for(f) }.flat_map do |dbname, forms|
        graphs = execute_search(dataset_type: dbname, broad: true) || []
        next [] if graphs.empty?

        record_forms = batch_retrieve_record_forms(graph_uris: graphs)
        created = created_times(graphs)
        fetch_datasets_raw_data(graph_uris: graphs, database: dbname).filter_map do |raw|
          graph = raw[:dataset].to_s
          form = record_forms[graph]
          next unless forms.include?(form)

          cfg = config(form)
          stored = fragment(raw[cfg[:status_field].to_sym])
          next unless (cfg[:states].key(stored) || 'pending') == 'pending'

          shown = CBGP::Dataset.fields_for(form).reject { |f| f[:widget].to_s.end_with?('hiddenfield') }.first(3)
          id = graph.split('/').last
          { form: form, form_label: cached_label_for_id(id: form).to_s, id: id,
            label: shown.map { |f| Array(raw[f[:questionclass].to_sym]).join(' ') }.reject(&:empty?).join(' · '),
            created: created[graph].to_s[0, 10], link: "/cbgp/dataset/#{form}/#{id}" }
        end
      end.sort_by { |r| r[:created] }.reverse
    end

    def self.created_times(graphs)
      graphs.each_slice(200).each_with_object({}) do |slice, out|
        DATABASE.query(<<~Q).each { |r| out[r[:g].to_s] = r[:created].to_s }
          #{PREFIXES}
          SELECT ?g ?created WHERE {
            VALUES ?g { #{slice.map { |g| "<#{g}>" }.join(' ')} }
            GRAPH ?g { ?g dcterms:created ?created }
          }
        Q
      end
    end
    private_class_method :created_times
  end
end
