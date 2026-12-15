# frozen_string_literal: true

# Covers Multiple-cardinality field read order, fixed 2026-08-26. Author
# order matters for real biology papers (first/last author position is
# significant) - Crossref/DataCite already preserve it and the parsers
# already build dataset.authors in the right order (see crossref_parser.rb/
# datacite_parser.rb), and write_dataset_to_db_query already embeds that
# order in each attribute node's own URI ("..._1", "..._2", ...). But
# fetch_datasets_raw_data - the shared batch-fetch used every time a record
# is loaded - used to just flatten SPARQL result rows in whatever order
# Virtuoso's query planner returned them, with no ORDER BY and no use of the
# index already sitting in each attribute's URI. This spec pins the fix:
# read order is reconstructed from that URI suffix, not left to chance.
RSpec.describe 'Multiple-cardinality field read order' do
  # Deliberately out of order, in the one-row-per-value shape
  # fetch_datasets_raw_data's SPARQL query returns (?graph ?field ?attribute
  # ?value).
  def row(field, value, attribute, graph: 'http://example.org/pub/1')
    RDF::Query::Solution.new(
      graph: RDF::URI(graph),
      field: RDF::URI("https://w3id.org/CBGP-App##{field}"),
      attribute: RDF::URI(attribute),
      value: RDF::Literal.new(value)
    )
  end

  let(:rows) do
    [
      row('publication_authors', 'Third Author', 'http://example.org/pub/1/publication_authors_3'),
      row('publication_authors', 'First Author', 'http://example.org/pub/1/publication_authors_1'),
      row('publication_authors', 'Second Author', 'http://example.org/pub/1/publication_authors_2')
    ]
  end

  it 'returns Multiple-cardinality values in their original write-time order, not SPARQL row order' do
    allow(DATABASE).to receive(:query).and_return(rows)

    result = fetch_datasets_raw_data(graph_uris: ['http://example.org/pub/1'], database: 'publication')

    expect(result.first[:publication_authors]).to eq(['First Author', 'Second Author', 'Third Author'])
  end

  it 'sorts a row with no numeric suffix (or no attribute bound) to the end, rather than raising' do
    malformed_rows = rows + [
      row('publication_authors', 'Malformed Suffix Author', 'http://example.org/pub/1/publication_authors_not-a-number')
    ]
    allow(DATABASE).to receive(:query).and_return(malformed_rows)

    result = fetch_datasets_raw_data(graph_uris: ['http://example.org/pub/1'], database: 'publication')

    expect(result.first[:publication_authors].last).to eq('Malformed Suffix Author')
    expect(result.first[:publication_authors]).to eq(
      ['First Author', 'Second Author', 'Third Author', 'Malformed Suffix Author']
    )
  end

  # Two Multiple fields on one record used to come back as their cross
  # product (one OPTIONAL per field). A 251-author, 223-affiliation ICTV
  # paper made ~112,000 rows and the full publication fetch timed out
  # (2026-12-14). Interleaved per-value rows must still regroup correctly.
  it 'regroups interleaved per-value rows of several Multiple fields, each in its own order' do
    interleaved = [
      row('publication_affiliations', 'Uni B', 'http://example.org/pub/1/publication_affiliations_2'),
      row('publication_authors', 'Second Author', 'http://example.org/pub/1/publication_authors_2'),
      row('publication_affiliations', 'Uni A', 'http://example.org/pub/1/publication_affiliations_1'),
      row('publication_authors', 'First Author', 'http://example.org/pub/1/publication_authors_1'),
      row('publication_title', 'A Title', 'http://example.org/pub/1/publication_title_1')
    ]
    allow(DATABASE).to receive(:query).and_return(interleaved)

    result = fetch_datasets_raw_data(graph_uris: ['http://example.org/pub/1'], database: 'publication')

    expect(result.size).to eq(1)
    expect(result.first).to include(
      dataset: 'http://example.org/pub/1',
      publication_authors: ['First Author', 'Second Author'],
      publication_affiliations: ['Uni A', 'Uni B'],
      publication_title: 'A Title'
    )
  end

  it 'ignores attributes whose type is not one of the form\'s fields' do
    stray = rows + [
      RDF::Query::Solution.new(
        graph: RDF::URI('http://example.org/pub/1'),
        field: RDF::URI('http://example.org/other#something'),
        attribute: RDF::URI('http://example.org/pub/1/something_1'),
        value: RDF::Literal.new('stray')
      ),
      row('not_a_publication_field', 'stray', 'http://example.org/pub/1/not_a_publication_field_1')
    ]
    allow(DATABASE).to receive(:query).and_return(stray)

    result = fetch_datasets_raw_data(graph_uris: ['http://example.org/pub/1'], database: 'publication')

    expect(result.first.keys).to contain_exactly(:dataset, :publication_authors)
  end
end
