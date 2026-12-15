require 'dotenv'
Dotenv.load(File.expand_path('../.env', __dir__))
require 'require_all'
require 'csv'
require 'yaml'
require_all '../app'

# Loads an export made by utilities/export_store_csv.rb into EMPTY stores:
# every version of every record, history included, with its original
# timestamps. A from-scratch reload, not a merge.
#
#   ruby load_store_csv.rb <export_dir> [--map map.yml] [--check]
#
# Which stores: VIRTUOSO_HOST / VIRTUOSO_HISTORY_HOST, as for the app. Set
# them on the command line to load somewhere other than .env says
# (Dotenv.load never overrides a variable that is already set).
#
# --check reads and validates everything and writes nothing.
#
# Each version is built with record_insert_query (lib/queries.rb) - the same
# code the app saves records with - so a reloaded record has exactly the
# shape a saved one has. Older versions go into the history store as
# snapshots (with their snapshot id, recorded/superseded times, reason and
# detail); the last version, unless the record was deleted, becomes the
# current record. Triggers, defaults and calculated fields do NOT run: this
# restores what was stored, it does not re-save it.
#
# A changed ontology: give a mapping file, e.g.
#
#   member:
#     rename: { member_old_name: member_new_name }   # column -> field
#     drop: [member_retired_field]                    # columns to leave out
#     values:                                         # stored value -> new value
#       member_category: { old_code: new_code }
#     forms: { old_form: new_form }                   # the form column
#
# Every column must then be a field of the record's form in TODAY's ontology
# (or be renamed or dropped). The load stops before writing anything if one
# is not, and lists them - nothing is silently dropped.
#
# The target stores must hold no records of the databases being loaded:
# this refuses to write over existing data.
#
# Written 2026-12-15 with export_store_csv.rb; proven by a round trip
# (export -> load into empty stores -> export again -> identical).

META_COLUMNS = %w[record_id version snapshot_id form created recorded_at superseded_at
                  change_reason change_detail].freeze
MULTI_SEPARATOR = ' | '.freeze

dir = ARGV.find { |a| !a.start_with?('--') && !a.end_with?('.yml', '.yaml') } or abort 'provide the export directory'
map_index = ARGV.index('--map')
mapping = map_index ? YAML.safe_load(File.read(ARGV[map_index + 1])) : {}
check_only = ARGV.include?('--check')

def fail_with(problems)
  abort "Nothing written. #{problems.size} problem(s):\n" + problems.first(40).map { |p| "  #{p}" }.join("\n") +
        (problems.size > 40 ? "\n  ... and #{problems.size - 40} more" : '')
end

problems = []
plan = [] # [database, record_id, [versions]] ready to write

Dir[File.join(dir, '*.csv')].sort.each do |path|
  database = File.basename(path, '.csv')
  rules = mapping.fetch(database, {}) || {}
  renames = rules.fetch('rename', {}) || {}
  drops = rules.fetch('drop', []) || []
  value_maps = rules.fetch('values', {}) || {}
  form_map = rules.fetch('forms', {}) || {}

  rows = CSV.read(path, headers: true, encoding: 'bom|utf-8')
  missing_meta = META_COLUMNS - rows.headers
  problems << "#{database}.csv: missing column(s) #{missing_meta.join(', ')}" unless missing_meta.empty?
  next unless missing_meta.empty?

  field_columns = rows.headers - META_COLUMNS
  fields_by_form = Hash.new do |h, form|
    h[form] = (CBGP::Dataset.fields_for(form) rescue []).to_h { |f| [f[:questionclass], f] }
  end

  rows.group_by { |r| r['record_id'] }.each do |record_id, record_rows|
    record_rows = record_rows.sort_by { |r| r['version'].to_i }
    unless record_rows.map { |r| r['version'].to_i } == (1..record_rows.size).to_a
      problems << "#{database} #{record_id}: versions are not 1..#{record_rows.size}"
      next
    end

    deleted = record_rows.last['change_reason'] == 'deleted'
    versions = record_rows.each_with_index.map do |r, i|
      current = !deleted && i == record_rows.size - 1
      form = form_map.fetch(r['form'], r['form']).to_s
      problems << "#{database} #{record_id} v#{r['version']}: no form" if form.empty?
      if storage_dbname_for(form) != database
        problems << "#{database} #{record_id} v#{r['version']}: form #{form} is not stored as #{database}"
      end
      if current && !r['snapshot_id'].to_s.empty?
        problems << "#{database} #{record_id}: last version has a snapshot_id but is not marked deleted"
      end
      if !current && (r['snapshot_id'].to_s.empty? || r['superseded_at'].to_s.empty?)
        problems << "#{database} #{record_id} v#{r['version']}: an older version needs snapshot_id and superseded_at"
      end

      form_fields = fields_by_form[form]
      field_values = []
      field_columns.each do |column|
        # nil (an empty cell) = no value; "" (a quoted "") = a stored empty
        # string, kept as one (see export_store_csv.rb).
        raw = r[column]
        next if raw.nil? || drops.include?(column)

        qc = renames.fetch(column, column)
        field = form_fields[qc]
        unless field
          problems << "#{database} #{record_id} v#{r['version']}: column #{column}" \
                      "#{qc == column ? '' : " (renamed #{qc})"} is not a field of form #{form} in today's ontology"
          next
        end
        values = field[:cardinality] == 'Multiple' && !raw.empty? ? raw.split(MULTI_SEPARATOR, -1) : [raw]
        vmap = value_maps.fetch(qc, value_maps.fetch(column, {})) || {}
        values = values.map { |v| vmap.fetch(v, v) }
        field_values << [field, field[:cardinality] == 'Multiple' ? values : values.first]
      end

      { current: current, form: form, field_values: field_values, row: r }
    end
    plan << [database, record_id, versions]
  end
end

fail_with(problems) unless problems.empty?

databases = plan.map(&:first).uniq
occupied = databases.select do |db|
  [DATABASE, HISTORY_DATABASE].any? do |repo|
    repo.query("ASK { GRAPH ?g { ?s ?p ?o } FILTER(STRSTARTS(STR(?g), \"#{BASE_URI}#{db}/\")) }").then { |r| r == true }
  end
end
fail_with(occupied.map { |db| "the target stores already hold #{db} records; this loader only fills empty ones" }) unless occupied.empty?

version_count = plan.sum { |_, _, v| v.size }
puts "#{plan.size} records, #{version_count} versions, databases: #{databases.join(', ')}"
puts "stores: current #{ENV['VIRTUOSO_HOST']}, history #{ENV['VIRTUOSO_HISTORY_HOST']}"
exit if check_only

written = 0
plan.each do |database, record_id, versions|
  versions.each do |v|
    r = v[:row]
    common = { database: database, form: v[:form], primary_id: record_id, field_values: v[:field_values],
               created: r['created'], modified: r['recorded_at'] }
    if v[:current]
      DATABASE_UPDATE.update(record_insert_query(**common))
    else
      snapshot_graph = "#{BASE_URI}#{database}/history/#{record_id}/#{r['snapshot_id']}"
      meta = [
        "<#{snapshot_graph}> prov:generatedAtTime \"#{r['recorded_at']}\"^^xsd:dateTime ;",
        "   prov:invalidatedAtTime \"#{r['superseded_at']}\"^^xsd:dateTime ;",
        "   local:history-reason \"#{escape_for_literal(r['change_reason'].to_s)}\" ;",
        "   local:history-detail \"#{escape_for_literal(r['change_detail'].to_s)}\" ."
      ]
      HISTORY_DATABASE_UPDATE.update(record_insert_query(**common, graph: snapshot_graph, extra_triples: meta))
    end
    written += 1
    print "\r#{written}/#{version_count}" if (written % 100).zero?
  end
end
puts "\r#{written}/#{version_count} versions written."
