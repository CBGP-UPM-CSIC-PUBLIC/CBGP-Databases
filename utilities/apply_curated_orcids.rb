require 'dotenv'
Dotenv.load(File.expand_path('../.env', __dir__))
require 'require_all'
require 'csv'
require_all '../app'

# Writes curated ORCIDs onto member records, matched by CBGP ID only.
#
#   ruby apply_curated_orcids.rb <orcid_curated.csv> [--limit N] [--dry-run]
#
# The CSV has columns cbgp_id, orcid, note. Its rows come from a person, not
# from this script: a curator (or a one-off, recorded resolution of a name to
# exactly one member) decided which member each ORCID belongs to. This script
# never matches on names - identifiers only (2026-12-14 rule).
#
# Per row: exactly one member must have that CBGP ID, and no OTHER member may
# already have that ORCID. A member with no ORCID gets it (a new version, so
# the change is in the history); one that already has the same ORCID is left
# alone; one with a different ORCID is reported and left alone for a person to
# decide. --limit N stops after N writes: run with --limit 1 first and compare
# the whole record before and after, as for any bulk write.
#
# Written 2026-12-15 for Ana's ORCID curation plus 10 ORCIDs from the
# institute's ORCID list that had only ever been applied to active members.

ORCID_FORMAT = /\A\d{4}-\d{4}-\d{4}-\d{3}[\dX]\z/

def orcid_checksum_ok?(orcid)
  digits = orcid.delete('-')
  total = digits[0, 15].each_char.reduce(0) { |t, c| (t + c.to_i) * 2 }
  check = (12 - (total % 11)) % 11
  digits[15] == (check == 10 ? 'X' : check.to_s)
end

path = ARGV.find { |a| !a.start_with?('--') } or abort 'provide the curated ORCID CSV as the first argument'
limit_index = ARGV.index('--limit')
limit = limit_index ? Integer(ARGV[limit_index + 1]) : nil
dry_run = ARGV.include?('--dry-run')

graphs = execute_search(dataset_type: 'member', broad: true) || []
members = fetch_datasets_raw_data(graph_uris: graphs, database: 'member')
by_id = members.group_by { |m| m[:member_cbgp_id].to_s.strip }
by_orcid = members.group_by { |m| m[:member_orcid].to_s.strip }

written = 0
counts = Hash.new(0)
CSV.foreach(path, headers: true, encoding: 'bom|utf-8') do |row|
  break if limit && written >= limit

  id = row['cbgp_id'].to_s.strip
  orcid = row['orcid'].to_s.strip.upcase
  unless orcid.match?(ORCID_FORMAT) && orcid_checksum_ok?(orcid)
    puts "SKIP #{id}: #{orcid.inspect} is not a valid ORCID"
    counts[:invalid] += 1
    next
  end

  matches = by_id.fetch(id, [])
  if matches.size != 1
    puts "SKIP #{id}: #{matches.size} members have this CBGP ID"
    counts[:not_one_member] += 1
    next
  end
  member = matches.first

  others = by_orcid.fetch(orcid, []).reject { |m| m[:dataset] == member[:dataset] }
  unless others.empty?
    puts "SKIP #{id}: #{orcid} already belongs to CBGP ID(s) #{others.map { |m| m[:member_cbgp_id] }.join(', ')}"
    counts[:orcid_elsewhere] += 1
    next
  end

  current = member[:member_orcid].to_s.strip
  if current == orcid
    counts[:already_set] += 1
    next
  end
  unless current.empty?
    puts "CONFLICT #{id}: has #{current}, curated file says #{orcid} - left alone"
    counts[:conflict] += 1
    next
  end

  graph = member[:dataset].to_s
  puts "#{dry_run ? 'WOULD SET' : 'SET'} #{id} -> #{orcid}"
  unless dry_run
    ds = CBGP::Dataset.load_from_graph(database: 'member', graph: graph, pre_fetched_primary_id: graph.split('/').last)
    ds.orcid = orcid
    CBGP::Dataset.write_to_db(dataset: ds, oldid: ds.primary_id)
  end
  written += 1
  counts[:set] += 1
end

puts
puts counts.map { |k, v| "#{k}: #{v}" }.join(', ')
