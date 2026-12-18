# frozen_string_literal: true

# lib/sparql_parse_lock.rb: the sparql gem's parser fails now and then when two
# threads parse at once (3 in 160 measured 2026-12-18); the MCP warm-up thread
# made searches come back empty in the test run that way.
RSpec.describe 'CBGP::SparqlParseLock' do
  query = 'PREFIX rdfs: <http://www.w3.org/2000/01/rdf-schema#> ' \
          'SELECT ?s ?l WHERE { ?s rdfs:label ?l FILTER(lang(?l) = "en" && regex(STR(?l), "a", "i")) }'

  it 'wraps SPARQL.parse and SPARQL.execute' do
    expect(SPARQL.singleton_class.ancestors).to include(CBGP::SparqlParseLock)
    expect(SPARQL.execute(query, $ontology).size).to eq(SPARQL.parse(query).execute($ontology).size)
  end

  it 'gives every thread the same answer when several parse and run queries at once' do
    expected = SPARQL.parse(query).execute($ontology).size
    errors = Queue.new
    sizes = Queue.new

    threads = Array.new(4) do
      Thread.new do
        25.times do
          sizes << SPARQL.parse(query).execute($ontology).size
        rescue StandardError => e
          errors << "#{e.class}: #{e.message}"
        end
      end
    end
    threads.each(&:join)

    expect(errors.size).to eq(0), -> { "errors: #{Array.new(errors.size) { errors.pop }.uniq}" }
    expect(Array.new(sizes.size) { sizes.pop }.uniq).to eq([expected])
  end
end
