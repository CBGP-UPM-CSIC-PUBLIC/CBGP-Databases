#!/usr/bin/env ruby
# frozen_string_literal: true
#
# One-off migration (2026-12-30): requests saved before the request vocabulary
# was renamed ("Apply" became "Accept"; see docs/source/glossary.md) still hold
# two old ontology names. This rewrites them, in the current store AND the
# history store:
#
#   - the request status answer   request_status_applied  -> request_status_accepted
#   - the hidden field holding the record key of the changed record
#                                 memberrequest_applied_to -> memberrequest_changed_record
#     (its rdf:type, and the attribute node's own IRI, which ends in the field name)
#
# Requests saved after the rename already use the new names. Nothing else is
# touched. Idempotent: once the old names are gone nothing matches, so it is
# safe to re-run. Use --dry-run to count what would change.
#
# Run it on a server once that server's ontology has the new names (old
# requests would otherwise read as having no status, i.e. Pending).
#
# Usage:
#   ruby utilities/rename_request_vocabulary.rb --dry-run
#   ruby utilities/rename_request_vocabulary.rb

require 'dotenv'
Dotenv.load(File.expand_path('../.env', __dir__))
require 'require_all'
require_all '../app'

dry_run = ARGV.include?('--dry-run')

OLD_STATUS = 'request_status_applied'
NEW_STATUS = 'request_status_accepted'
OLD_FIELD = 'memberrequest_applied_to'
NEW_FIELD = 'memberrequest_changed_record'

# The status value: stored as the answer's name (a literal) or, in older
# records, possibly as the answer's IRI. Either way only the last part changes.
status_where = <<~WHERE
  GRAPH ?g { ?a sio:SIO_000300 ?v .
    FILTER((isLiteral(?v) && STR(?v) = "#{OLD_STATUS}") || (isIRI(?v) && STRENDS(STR(?v), "##{OLD_STATUS}"))) }
WHERE

# The changed-record field: its attribute node (IRI ending in the field name),
# every triple about it, and the record's link to it.
field_where = <<~WHERE
  GRAPH ?g { ?a rdf:type cbgp:#{OLD_FIELD} . ?a ?p ?o . ?d sio:SIO_000008 ?a }
WHERE

{ 'current store' => [DATABASE, DATABASE_UPDATE],
  'history store' => [HISTORY_DATABASE, HISTORY_DATABASE_UPDATE] }.each do |name, (reader, writer)|
  statuses = reader.query("#{PREFIXES} SELECT (COUNT(*) AS ?n) WHERE { #{status_where} }").first[:n].to_i
  fields = reader.query("#{PREFIXES} SELECT (COUNT(DISTINCT ?a) AS ?n) WHERE { GRAPH ?g { ?a rdf:type cbgp:#{OLD_FIELD} } }")
                 .first[:n].to_i
  warn "  #{name}: #{statuses} status value(s) #{OLD_STATUS}, #{fields} #{OLD_FIELD} field(s)"
  next if dry_run

  if statuses.positive?
    writer.update(<<~U)
      #{PREFIXES}
      DELETE { GRAPH ?g { ?a sio:SIO_000300 ?v } }
      INSERT { GRAPH ?g { ?a sio:SIO_000300 ?nv } }
      WHERE { #{status_where}
        BIND(IF(isIRI(?v), IRI(REPLACE(STR(?v), "#{OLD_STATUS}$", "#{NEW_STATUS}")),
                           STRDT("#{NEW_STATUS}", datatype(?v))) AS ?nv) }
    U
  end
  next unless fields.positive?

  writer.update(<<~U)
    #{PREFIXES}
    DELETE { GRAPH ?g { ?a ?p ?o . ?d sio:SIO_000008 ?a } }
    INSERT { GRAPH ?g { ?n ?p ?o2 . ?d sio:SIO_000008 ?n } }
    WHERE { #{field_where}
      BIND(IRI(REPLACE(STR(?a), "#{OLD_FIELD}$", "#{NEW_FIELD}")) AS ?n)
      BIND(IF(?o = cbgp:#{OLD_FIELD}, cbgp:#{NEW_FIELD}, ?o) AS ?o2) }
  U
end
warn dry_run ? 'Dry run - nothing changed.' : 'Done.'
