# frozen_string_literal: true

# Covers CBGP::Loaders.rematch_publication_xrefs: after the bulk DOI load's
# background ORCID mining finds a member's ORCID, the publications that
# member is on gain it in cbgp_author_orcids. That is an EDIT of an existing
# publication, so it must replace the old version (oldid: the old version
# goes to history), not add a second set of triples to the same graph. Until
# 2026-12-17 it called pub.write_to_db with no oldid: no history entry for
# the change, and a second dcterms:created/modified in the record's graph.
# utilities/rematch_xrefs_after_orcid_mining.rb, the same job as a script,
# already passed oldid.
RSpec.describe 'CBGP::Loaders.rematch_publication_xrefs' do
  let(:pub) { double('publication dataset', primary_id: 'pub-1', cbgp_author_orcids: ['0000-0001-1111-1111']) }

  before do
    allow(CBGP::Parsers).to receive(:resolve_doi_registration_agency).and_return('Crossref')
    allow(CBGP::Parsers).to receive(:crossref_parser).and_return(pub: true, authors: [{ given: 'Ana', family: 'Ruiz' }])
    allow(CBGP::Parsers).to receive(:match_authors_to_personnel).and_return(['0000-0002-2222-2222'])
    allow_any_instance_of(Object).to receive(:execute_search).and_return(['graph://publication/pub-1'])
    allow(CBGP::Dataset).to receive(:load_from_graph).and_return(pub)
    allow(pub).to receive(:cbgp_author_orcids=)
    allow(pub).to receive(:write_to_db)
    allow(CBGP::Dataset).to receive(:write_to_db)
  end

  it 'saves the gained ORCID as an edit that replaces the old version' do
    CBGP::Loaders.rematch_publication_xrefs(doi: '10.1/a', database: 'publication', member_index: [])

    expect(pub).to have_received(:cbgp_author_orcids=).with(%w[0000-0001-1111-1111 0000-0002-2222-2222])
    expect(CBGP::Dataset).to have_received(:write_to_db).with(hash_including(dataset: pub, oldid: 'pub-1'))
    expect(pub).not_to have_received(:write_to_db)
  end

  it 'writes nothing when the publication already has every matched ORCID' do
    allow(CBGP::Parsers).to receive(:match_authors_to_personnel).and_return(['0000-0001-1111-1111'])

    CBGP::Loaders.rematch_publication_xrefs(doi: '10.1/a', database: 'publication', member_index: [])

    expect(CBGP::Dataset).not_to have_received(:write_to_db)
    expect(pub).not_to have_received(:write_to_db)
  end
end
