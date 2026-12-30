# frozen_string_literal: true

require_relative '../records'

module Mcp
  module Tools
    # search_records sees only what each record holds NOW, and only the fields
    # the forms have today (it is built from the ontology). This tool reads the
    # stored values themselves, in every version: an earlier status, a former
    # group, or a field since removed from the form (its values stay in every
    # record not saved since, and in the history of every record that was).
    class SearchHistory < Mcp::Tool
      DEFAULT_LIMIT = 25
      MAX_LIMIT = 200
      OPS = %w[contains equals].freeze

      tool_name 'search_history'
      title 'Search past values'
      summary 'Find records by a value they hold now OR held in an earlier version, including fields no longer on the form.'
      description <<~TEXT
        Use it when search_records cannot answer: "who WAS in group X", "which projects were ever Proposed", or a
        field that is no longer on the form (search_records only knows today's fields and today's values).
        One field, one value. field = a name from describe_form, or the exact OLD name of a removed field (an unknown
        name returns the list of removed fields that still have stored values). value omitted = any value.
        op: contains (default; ignores case and accents) or equals. Fixed-list fields take the answer id or the label.

        Each record: form, record_key, label (deleted: true if the record no longer exists), holds_now (its current
        version still has the value), matches [{value, valid_from, valid_until}]: the periods it held the value
        (valid_until null = it still does). limit 0 = count only.
        field_on_form false = the field was removed from the form: say so in your answer.

        Example: search_history {"form":"member","field":"member_research_area_group","value":"synthetic biology"}
      TEXT
      param :form, type: 'string', required: true, description: 'Form name (or storage name) from describe_form'
      param :field, type: 'string', required: true,
                    description: 'Field name from describe_form, or the exact old name of a field removed from the form'
      param :value, type: 'string', description: 'Text to find. Omit to find every record that ever had a value in the field'
      param :op, type: 'string', enum: OPS, description: 'contains (default) or equals'
      param :limit, type: 'integer', description: "Records per page (default #{DEFAULT_LIMIT}, max #{MAX_LIMIT}). 0 = count only"
      param :offset, type: 'integer', description: 'Skip this many records (for the next page). Default 0.'

      def self.run(args)
        ctx = Records::Context.new
        form = ctx.form!(args['form'])
        field, questionclass = resolve_field(ctx, form, args['field'])
        rows = field_value_versions(form_type: form.storage, questionclass: questionclass)
        raise ToolError, unknown_field_message(ctx, form, questionclass) if rows.empty? && field.nil?

        op = OPS.include?(args['op'].to_s) ? args['op'].to_s : 'contains'
        wanted = args['value'].to_s.strip
        matching = rows.select { |r| wanted.empty? || match?(ctx, field, r[:value], wanted, op) }
        by_record = matching.group_by { |r| r[:record_key] }
                            .sort_by { |_id, list| list.map { |r| r[:valid_from].to_s }.max.to_s }.reverse

        limit = (args['limit'] || DEFAULT_LIMIT).to_i.clamp(0, MAX_LIMIT)
        result = { form: form.name, field: questionclass, field_label: field && field[:label], field_on_form: !field.nil?,
                   total: by_record.size }
        result[:note] = removed_note if field.nil?
        return result.compact if limit.zero? # a count: nothing to page through

        offset = [args['offset'].to_i, 0].max
        page = by_record.slice(offset, limit) || []
        order = version_order(form, page.map(&:first))
        result.merge(returned: page.size, offset: offset, has_more: offset + page.size < by_record.size,
                     records: build(ctx, form, field, page, order)).compact
      end

      # [the field from today's ontology or nil, its question class]. A name not
      # on the form is still accepted (it may be a removed field), if it is a
      # valid name at all.
      def self.resolve_field(ctx, form, name)
        wanted = name.to_s.strip
        known = ctx.fields(form.name)
        field = known.find { |f| f[:questionclass] == wanted } ||
                known.find { |f| f[:questionclass].casecmp?(wanted) } ||
                known.find { |f| Records.fold(f[:label]) == Records.fold(wanted) }
        return [field, field[:questionclass]] if field

        [nil, validate_local_name!(wanted, field: 'field')]
      end

      def self.match?(ctx, field, stored, wanted, op)
        texts = [stored]
        label = field && ctx.vocabulary_label(field, stored)
        texts << label if label
        if op == 'equals'
          texts.any? { |t| t == wanted || Records.fold(t) == Records.fold(wanted) }
        else
          texts.any? { |t| Records.fold(t).include?(Records.fold(wanted)) }
        end
      end

      # Each record's versions, oldest first: its history snapshots, then its
      # current version. Needed to tell two consecutive versions holding the
      # same value (one span) from a value that came back after a gap (two).
      def self.version_order(form, ids)
        history = history_snapshots(form_type: form.storage).group_by do |snap|
          record_key_from_history_graph(graph_uri: snap[:graph_uri], form_type: form.storage)
        end
        ids.to_h do |id|
          past = history[id].to_a.sort_by { |snap| snap[:generated_at].to_s }
          [id, past.map { |snap| snap[:graph_uri] } + ["#{BASE_URI}#{form.storage}/context/#{id}"]]
        end
      end

      def self.build(ctx, form, field, page, order)
        # Every record on the page, not only those whose CURRENT version
        # matched: one that has since moved on to another value still exists.
        # Only a record with no current version at all has been deleted.
        identities = ctx.build_records(form, page.map { |id, _| ctx.graph_uri(form, id) })
                        .to_h { |rec| [rec[:record_key], rec.slice(:form, :record_key, :label)] }
        page.map do |id, list|
          identity = identities[id] || { form: form.name, record_key: id, deleted: true }
          identity.merge(holds_now: list.any? { |r| r[:current] },
                         matches: spans(list, order[id]).map { |span| shown(ctx, field, span) })
        end
      end

      # The record's matching rows as periods: consecutive versions holding the
      # same value make one period, from the first one's start to the last
      # one's end. Oldest first.
      def self.spans(rows, order)
        position = order.each_with_index.to_h
        rows.group_by { |r| r[:value] }.flat_map do |_value, list|
          list.sort_by { |r| position.fetch(r[:graph_uri], -1) }
              .slice_when { |a, b| !position.key?(a[:graph_uri]) || position[b[:graph_uri]] != position[a[:graph_uri]] + 1 }
              .map { |run| run.first.merge(valid_until: run.last[:valid_until]) }
        end.sort_by { |r| r[:valid_from].to_s }
      end

      def self.shown(ctx, field, row)
        label = field && ctx.vocabulary_label(field, row[:value])
        shown = { value: row[:value] }
        shown[:value_label] = label if label
        shown.merge(valid_from: row[:valid_from], valid_until: row[:valid_until]) # valid_until nil = current: keep it
      end

      def self.unknown_field_message(ctx, form, questionclass)
        on_form = ctx.fields(form.name).map { |f| f[:questionclass] }
        removed = stored_field_names(form_type: form.storage) - on_form
        "No record of #{form.name} has ever had a value in a field '#{questionclass}'. " \
          "Fields removed from the form that still have stored values: #{removed.empty? ? 'none' : removed.join(', ')}. " \
          'For the current fields, call describe_form.'
      end

      def self.removed_note
        'This field is no longer on the form. Its values come from stored versions: records saved since it was ' \
          'removed no longer hold it in their current version, only in their history.'
      end
    end
  end
end
