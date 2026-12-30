require 'dotenv'
Dotenv.load(File.expand_path('../.env', __dir__))
require 'require_all'
require 'csv'
require 'fileutils'
require_all '../app'

# Exports both stores (current + history) to one CSV per form, one row per
# record VERSION, so the whole database - history included - can be reloaded
# from scratch, into the same ontology or (through a mapping file) into a
# changed one. utilities/load_store_csv.rb is its other half.
#
#   ruby export_store_csv.rb <output_dir>
#
# Columns: record_id, version, snapshot_id, form, created, recorded_at,
# superseded_at, change_reason, change_detail, then one column per field
# (questionclass) found in ANY version - not just the fields today's ontology
# has, so a renamed or removed field still shows up, under its old name.
# Multiple-cardinality values are joined with " | ", in their stored order.
#
# A record's versions are its history snapshots in the order the time machine
# reads them (by recorded_at), then its current record if it still has one.
# A deleted record has no current row; its last row's change_reason is
# "deleted". snapshot_id is blank on the current row.
#
# Every triple in a record's graph must be one this script understands (the
# shape write_dataset_to_db_query and delete_dataset_query write). Anything
# else stops the export with a list, rather than being silently left out:
# an export that drops data is worse than none.
#
# The output contains personal data (DNI/NIE, phones, mail): keep it out of
# git and out of anything shared.
#
# Written 2026-12-15: the institute's beta data will be entered through the
# forms, and a later ontology change (Sara's project rework) may need a
# from-scratch reload that keeps all of it, history included.

MULTI_SEPARATOR = ' | '.freeze
META_COLUMNS = %w[record_id version snapshot_id form created recorded_at superseded_at
                  change_reason change_detail].freeze

RDF_TYPE = 'http://www.w3.org/1999/02/22-rdf-syntax-ns#type'.freeze
SIO = 'http://semanticscience.org/resource/'.freeze
DCT = 'http://purl.org/dc/terms/'.freeze
PROV = 'http://www.w3.org/ns/prov#'.freeze
CBGP_NS_URI = ONTOLOGY_NAMESPACE # app/controllers/configuration.rb
BATCH = 100

out_dir = ARGV[0] or abort 'provide an output directory'
FileUtils.mkdir_p(out_dir)

def triples_by_graph(repository, graphs)
  by_graph = Hash.new { |h, k| h[k] = [] }
  graphs.each_slice(BATCH) do |slice|
    rows = repository.query(<<~SPARQL)
      SELECT ?g ?s ?p ?o WHERE {
        VALUES ?g { #{slice.map { |g| "<#{g}>" }.join(' ')} }
        GRAPH ?g { ?s ?p ?o }
      }
    SPARQL
    rows.each { |r| by_graph[r[:g].to_s] << [r[:s].to_s, r[:p].to_s, r[:o]] }
  end
  by_graph
end

def graphs_in(repository, kind)
  repository.query(<<~SPARQL).map { |r| r[:g].to_s }
    SELECT DISTINCT ?g WHERE {
      GRAPH ?g { ?s ?p ?o }
      FILTER(STRSTARTS(STR(?g), "#{BASE_URI}") && CONTAINS(STR(?g), "/#{kind}/"))
    }
  SPARQL
end

# One graph's triples -> { form:, created:, modified:, fields: { qc => [values in order] }, ... }.
# Raises with the offending triples if anything is not of the known shape.
def parse_record(graph, triples, database:, record_id:, history:)
  dataset = "#{BASE_URI}#{database}/dataset/#{record_id}"
  context = "#{BASE_URI}#{database}/context/#{record_id}"
  frag = "#{dataset}#primary_id" # the stored node holding the record key (its old name; never renamed)
  attr_prefix = "#{dataset}/"

  out = { fields: Hash.new { |h, k| h[k] = [] } }
  attrs = Hash.new { |h, k| h[k] = {} }
  unknown = []
  seen_structure = Hash.new(0)

  triples.each do |s, p, o|
    os = o.to_s
    case [s, p]
    in [^dataset, RDF_TYPE] if os == "#{SIO}SIO_000089" || os == "#{CBGP_NS_URI}#{database}"
      seen_structure[:type] += 1
    in [^dataset, p2] if p2 == "#{SIO}SIO_000671" && os == frag
      seen_structure[:id_link] += 1
    in [^frag, p2] if p2 == "#{SIO}SIO_000300" && os == record_id
      seen_structure[:id_value] += 1
    in [^frag, RDF_TYPE] if os == "#{SIO}SIO_000115"
      seen_structure[:id_type] += 1
    in [^dataset, p2] if p2 == "#{SIO}SIO_000008" && os.start_with?(attr_prefix)
      attrs[os][:linked] = true
    in [s2, RDF_TYPE] if s2.start_with?(attr_prefix) && os.start_with?(CBGP_NS_URI)
      attrs[s2][:field] = os.delete_prefix(CBGP_NS_URI)
    in [s2, p2] if s2.start_with?(attr_prefix) && p2 == "#{SIO}SIO_000300" && o.literal?
      (attrs[s2][:values] ||= []) << o
    in [^context, p2] if p2 == "#{DCT}created"
      out[:created] = os
    in [^context, p2] if p2 == "#{DCT}modified"
      out[:modified] = os
    in [^context, p2] if p2 == "#{DCT}type" && os.start_with?(CBGP_NS_URI)
      out[:form] = os.delete_prefix(CBGP_NS_URI)
    in [^graph, p2] if history && p2 == "#{PROV}generatedAtTime"
      out[:generated_at] = os
    in [^graph, p2] if history && p2 == "#{PROV}invalidatedAtTime"
      out[:invalidated_at] = os
    in [^graph, 'urn:local:history-reason'] if history
      out[:reason] = os
    in [^graph, 'urn:local:history-detail'] if history
      out[:detail] = os
    else
      unknown << [s, p, os]
    end
  end

  attrs.each do |uri, a|
    values = a[:values] || []
    unless a[:linked] && a[:field] && values.size == 1
      unknown << [uri, '(attribute)', a.inspect]
      next
    end
    index = uri[/_(\d+)\z/, 1]
    out[:fields][a[:field]] << [index ? index.to_i : 0, values.first.to_s]
  end
  out[:fields].transform_values! { |pairs| pairs.sort_by(&:first).map(&:last) }

  missing = %i[type id_link id_value id_type].reject { |k| seen_structure[k].positive? }
  unknown << [graph, '(missing structure)', missing.inspect] unless missing.empty?
  unknown << [graph, '(no dcterms:modified)', ''] unless out[:modified]
  if history && out[:generated_at] != out[:modified]
    unknown << [graph, '(generatedAtTime differs from modified)', "#{out[:generated_at]} vs #{out[:modified]}"]
  end
  raise "unrecognised content in #{graph}:\n" + unknown.first(20).map { |t| "  #{t.join('  ')}" }.join("\n") unless unknown.empty?

  out
end

current_graphs = graphs_in(DATABASE, 'context')
history_graphs = graphs_in(HISTORY_DATABASE, 'history')

records = Hash.new { |h, k| h[k] = { history: [], current: nil } } # [database, record_id] => ...

triples_by_graph(DATABASE, current_graphs).each do |graph, triples|
  database, record_id = graph.delete_prefix(BASE_URI).match(%r{\A([^/]+)/context/([^/]+)\z})&.captures
  raise "unexpected current graph name #{graph}" unless database

  records[[database, record_id]][:current] = parse_record(graph, triples, database: database, record_id: record_id, history: false)
end

triples_by_graph(HISTORY_DATABASE, history_graphs).each do |graph, triples|
  database, record_id, snapshot_id = graph.delete_prefix(BASE_URI).match(%r{\A([^/]+)/history/([^/]+)/([^/]+)\z})&.captures
  raise "unexpected history graph name #{graph}" unless database

  snap = parse_record(graph, triples, database: database, record_id: record_id, history: true)
  snap[:snapshot_id] = snapshot_id
  records[[database, record_id]][:history] << snap
end

counts = {}
records.group_by { |(database, _), _| database }.sort.each do |database, entries|
  known = (CBGP::Dataset.fields_for(database) rescue []).map { |f| f[:questionclass] }
  seen = entries.flat_map { |_, r| (r[:history] + [r[:current]].compact).flat_map { |v| v[:fields].keys } }.uniq
  columns = known.select { |qc| seen.include?(qc) } + (seen - known).sort

  rows = 0
  CSV.open(File.join(out_dir, "#{database}.csv"), 'w') do |csv|
    csv << META_COLUMNS + columns
    entries.sort_by { |(_, id), _| id }.each do |(_, record_id), r|
      versions = r[:history].sort_by { |v| v[:modified].to_s } + [r[:current]].compact
      versions.each_with_index do |v, i|
        cells = columns.map do |qc|
          values = v[:fields].fetch(qc, [])
          bad = values.find { |x| x.include?(MULTI_SEPARATOR) || x.empty? } if values.size > 1
          raise "#{database} #{record_id} #{qc}: a value is empty or contains #{MULTI_SEPARATOR.inspect}" if bad

          # nil (an empty cell) = no value; "" (written as a quoted "") = a
          # stored empty string, which the app does write - e.g. 929
          # publications had publication_open_access "" on 2026-12-15, and the
          # first full round trip dropped them until this distinction was made.
          values.empty? ? nil : values.join(MULTI_SEPARATOR)
        end
        csv << [record_id, i + 1, v[:snapshot_id], v[:form], v[:created], v[:modified],
                v[:invalidated_at], v[:reason], v[:detail]] + cells
        rows += 1
      end
    end
  end
  extra = seen - known
  counts[database] = "#{entries.size} records, #{rows} rows, #{columns.size} field columns" +
                     (extra.empty? ? '' : " (not in today's ontology: #{extra.join(', ')})")
end

counts.each { |db, c| puts "#{db}: #{c}" }
puts "graphs read: #{current_graphs.size} current, #{history_graphs.size} history"
