# frozen_string_literal: true

require 'rack/test'
require_relative '../../app/controllers/application_controller'

# A form's local:is-primary-id fields (a member's DNI/NIE/PAS, a project's
# internal code, a DOI) identify a record. Saving a form looks the submitted
# identifier up, to catch one that already belongs to a record.
#
# Until 2026-12-14 a match was ADOPTED as the record being saved: a new entry
# took the existing record's id but deleted nothing (the write added its values
# into the existing record: two names, two categories, no history), and an
# edit that typed another record's identifier deleted itself into that record.
# The lookup was also a substring search. Now the record being saved keeps its
# own identity, the lookup is exact, and a clash with a DIFFERENT record is
# refused on an admin form, or becomes a separate record on a user-facing one.
RSpec.describe 'saving a record whose identifier already exists' do
  let(:base_params) do
    { 'database' => 'member', 'member_name' => 'Ana', 'member_surnames' => 'Prueba Ejemplo',
      'member_dni_nie_pas' => '12345678Z', 'primary_id' => '' }
  end

  before do
    @writes = []
    allow(CBGP::Dataset).to receive(:write_dataset_to_db) do |*args, **kwargs|
      @writes << (kwargs.empty? ? args.first : kwargs)
      nil
    end
    # The Member form numbers member_cbgp_id: a save asks for the record's own
    # stored number, and a new one for the highest; keep both off the network.
    allow(CBGP::Dataset).to receive(:highest_stored_number).and_return(3330)
    allow(CBGP::Dataset).to receive(:stored_field_value).and_return('1200')
  end

  def save(params, form: 'member')
    CBGP::Dataset.load_from_params_and_write(params: params, form: form)
  end

  def existing(*ids)
    allow(CBGP::Dataset).to receive(:get_primary_id).and_return(ids)
  end

  def written
    expect(@writes.size).to eq(1)
    @writes.first
  end

  context 'a new entry on an admin form' do
    it 'is saved as a new record when no record has the identifier' do
      existing
      save(base_params)
      expect(written[:oldid]).to be_nil
      expect(written[:dataset].primary_id).to match(/\A\h{8}-/)
    end

    it 'is refused, pointing at the existing record, and writes nothing' do
      existing('existing-record-id')
      expect { save(base_params) }.to raise_error(CBGP::Dataset::ValidationError) { |e|
        expect(e.errors.size).to eq(1)
        expect(e.errors.first[:message]).to include('12345678Z')
        expect(e.errors.first[:link]).to eq('/cbgp/dataset/member/existing-record-id')
      }
      expect(CBGP::Dataset).not_to have_received(:write_dataset_to_db)
    end
  end

  context 'an edit' do
    let(:params) { base_params.merge('primary_id' => 'record-being-edited') }

    it 'updates its own record when the identifier is its own' do
      existing('record-being-edited')
      save(params)
      expect(written[:dataset].primary_id).to eq('record-being-edited')
      expect(written[:oldid]).to eq('record-being-edited')
    end

    it 'is refused when the identifier belongs to another record, so neither record is touched' do
      existing('another-record')
      expect { save(params) }.to raise_error(CBGP::Dataset::ValidationError)
      expect(CBGP::Dataset).not_to have_received(:write_dataset_to_db)
    end

    it 'is not blocked by other records already sharing the value (e.g. a placeholder like XXXXXXXX)' do
      existing('another-record', 'record-being-edited')
      save(params)
      expect(written[:dataset].primary_id).to eq('record-being-edited')
    end
  end

  context 'a submission through a user-facing form' do
    before { allow(CBGP::Dataset).to receive(:form_category_for).with('member').and_return('UserFacing') }

    it 'never attaches to the existing record: it becomes a separate new record' do
      existing('existing-record-id')
      save(base_params)
      expect(written[:oldid]).to be_nil
      expect(written[:dataset].primary_id).not_to eq('existing-record-id')
    end
  end

  describe 'on the admin form page', type: :request do
    include Rack::Test::Methods

    def app
      CBGP::DatabasesApp
    end

    it 'shows the error with the typed value escaped and a link to the existing record' do
      existing('existing-record-id')
      header 'Host', 'localhost'
      post '/cbgp/login', username: 'test-admin', password: 'test'
      post '/cbgp/validate-dataset/member',
           base_params.merge('form_class' => 'member', 'member_dni_nie_pas' => '<b>1234</b>')

      expect(last_response.status).to eq(200)
      error_list = last_response.body[%r{<div class="error-messages">.*?</div>}m]
      expect(error_list).to include('&lt;b&gt;1234&lt;/b&gt;')
      expect(error_list).not_to include('<b>1234</b>')
      expect(error_list).to include('href="/cbgp/dataset/member/existing-record-id"')
      expect(@writes).to be_empty
    end
  end

  describe '.get_primary_id' do
    it 'looks the identifier up exactly, not as a "contains" search' do
      allow(CBGP::Dataset).to receive(:execute_search).and_return([])
      CBGP::Dataset.get_primary_id(questionclass: 'member_dni_nie_pas', questionvalue: '1234', dataset_type: 'member')
      expect(CBGP::Dataset).to have_received(:execute_search)
        .with(hash_including(search_params: hash_including('member_dni_nie_pas__exact' => '1')))
    end
  end
end
