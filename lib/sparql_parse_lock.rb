# frozen_string_literal: true

require 'monitor'
require 'sparql'

# The sparql gem's query parser is not thread-safe: two threads parsing at the
# same moment occasionally fail with errors such as "TypeError: no implicit
# conversion of nil into Array" or "invalid SPARQL::Algebra::Expression
# operand: nil" (measured 2026-12-18: 3 failures in 160 parses across 4
# threads). Running an already parsed query is safe, as long as each thread
# parses its own (a parsed query object must never be shared: it keeps state
# while it runs).
#
# The app has background threads that read the ontology while a page is being
# answered: the MCP warm-up at start-up and the ORCID look-ups after a bulk DOI
# load. Found because the MCP warm-up made searches come back empty during the
# test run once MCP_TOKEN was set. The same could happen on a real server in
# the first seconds after a restart.
#
# Parsing takes milliseconds, so one lock for the whole process costs nothing
# noticeable. A Monitor (re-entrant) is used in case a parse ever triggers
# another parse in the same thread. SPARQL.execute calls SPARQL.parse, so it
# is covered too.
module CBGP
  module SparqlParseLock
    LOCK = Monitor.new

    def parse(*args, **options, &block)
      LOCK.synchronize { super }
    end
  end
end

SPARQL.singleton_class.prepend(CBGP::SparqlParseLock) unless SPARQL.singleton_class.include?(CBGP::SparqlParseLock)
