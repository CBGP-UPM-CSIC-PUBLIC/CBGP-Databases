require 'dotenv'
Dotenv.load(File.expand_path('../.env', __dir__))
require 'require_all'
require_all '../app'
require 'csv'
require 'set'

# Gives a low, never-used CBGP ID to each HISTORICAL member who has none.
#
#   ruby assign_placeholder_cbgp_ids.rb --pending <needs_cbgp_id_curation.csv> [--limit N] [--dry-run]
#
# Run it as the LAST step of a reload, after personnel_loader.rb and
# activos_consolidation_loader.rb (and after any administrator-supplied IDs
# have been loaded), so it only fills what is still missing.
#
# Why (decided by Mark, 2026-12-17): some past members' CBGP IDs could not be
# found in the institute's records. Left blank, such a member would get the
# NEXT number (highest + 1) the first time anyone saved the record, which looks
# like a new arrival's number. Instead each gets the lowest number never stored
# for member_cbgp_id, in the current or the history store: on 2026-12-17 the
# lowest ID in use was 206, so these come from 1-205. New numbers are always
# highest + 1, so these never affect them.
#
# - Only members whose status is historical. An Active member without an ID is
#   reported and left alone: for those the ID is looked up (e.g. on the
#   institute website) and confirmed by a person.
# - Never a member waiting for a same-person confirmation: personnel_loader.rb's
#   needs-cbgp-id report (--pending) lists document numbers whose name-matched
#   ID is shared with another document number ("name match, shared with ...").
#   Such a person probably HAS a real ID, on their other record; a made-up one
#   would give them two (found 2026-12-17: 7 of the first 24 were such cases).
# - Same order on every reload: by start date, end date, surnames, name, then
#   DNI/NIE/PAS, so the same source files give the same numbers.
# - Each write is a new version with a history note saying the number was
#   assigned here, so it is never mistaken for the original ID. If the real ID
#   turns up later, it replaces this one by an ordinary edit.
# - --limit N stops after N writes: run with --limit 1 first and compare the
#   whole record before and after, as for any bulk write.

NOTE = 'CBGP ID assigned during the data load: the original ID was not found in the institute records.'.freeze

pending_index = ARGV.index('--pending') or abort 'give --pending <the personnel loader\'s needs_cbgp_id_curation.csv>'
pending = CSV.read(ARGV[pending_index + 1], headers: true)
             .select { |r| r['candidate_ids'].to_s.include?('name match, shared') }
             .to_set { |r| r['dni_key'].to_s.strip.upcase.gsub(/[\s-]/, '') }
limit_index = ARGV.index('--limit')
limit = limit_index ? Integer(ARGV[limit_index + 1]) : nil
dry_run = ARGV.include?('--dry-run')

def plain(value)
  Array(value).first.to_s.strip
end

# Every whole number ever stored as a CBGP ID, current or history store.
def used_cbgp_ids
  query = <<~SPARQL
    #{PREFIXES}
    SELECT DISTINCT ?v WHERE {
      GRAPH ?g { ?a a cbgp:member_cbgp_id ; sio:SIO_000300 ?v . FILTER(REGEX(STR(?v), "^[0-9]+$")) }
    }
  SPARQL
  [DATABASE, HISTORY_DATABASE].flat_map { |store| store.query(query).map { |r| r[:v].to_s.to_i } }.to_set
end

graphs = execute_search(dataset_type: 'member', broad: true) || []
members = fetch_datasets_raw_data(graph_uris: graphs, database: 'member')
missing = members.select { |m| plain(m[:member_cbgp_id]).empty? }
status = ->(m) { plain(m[:member_status]).split('#').last.to_s.downcase }

waiting = missing.select { |m| pending.include?(plain(m[:member_dni_nie_pas]).upcase.gsub(/[\s-]/, '')) }
waiting.each do |m|
  puts "LEFT ALONE (waiting for a same-person confirmation): #{m[:dataset].to_s.split('/').last}"
end
missing -= waiting

others = missing.reject { |m| status.call(m) == 'historical' }
others.each do |m|
  puts "LEFT ALONE (status #{status.call(m).inspect}, not historical): #{m[:dataset].to_s.split('/').last}"
end

todo = missing.select { |m| status.call(m) == 'historical' }
              .sort_by do |m|
                %i[member_start_date member_end_date member_surnames member_name member_dni_nie_pas].map { |k| plain(m[k]) }
              end

used = used_cbgp_ids
next_free = 0
written = 0
todo.each do |m|
  break if limit && written >= limit

  next_free += 1 while next_free.zero? || used.include?(next_free)
  id = next_free
  used << id
  graph = m[:dataset].to_s
  puts "#{dry_run ? 'WOULD SET' : 'SET'} #{id} -> #{graph.split('/').last} " \
       "(#{plain(m[:member_start_date])} to #{plain(m[:member_end_date])})"
  unless dry_run
    ds = CBGP::Dataset.load_from_graph(database: 'member', graph: graph, pre_fetched_primary_id: graph.split('/').last)
    ds.cbgp_id = id.to_s
    write_dataset_to_db(dataset: ds, oldid: ds.primary_id, note: NOTE)
  end
  written += 1
end

puts
puts "historical without a CBGP ID: #{todo.size}; #{dry_run ? 'would set' : 'set'}: #{written}; " \
     "left alone (not historical): #{others.size}; left alone (waiting for confirmation): #{waiting.size}"
