# frozen_string_literal: true

# Numbered fields (local:auto-increment-field on a form class): the form gives the
# field the next number when a record is first saved, and the record keeps
# that number on every later save. The real ontology numbers the CBGP ID on
# both the Alta request form and the admin Member form: it is never typed.
# The store is stubbed: lookups and writes never reach Virtuoso.
RSpec.describe 'numbered fields (local:auto-increment-field)' do
  before do
    @written = nil
    allow(CBGP::Dataset).to receive(:write_dataset_to_db) do |*args, **kwargs|
      kwargs = args.first if kwargs.empty?
      @written = kwargs[:dataset]
      { old_values: {} }
    end
    allow(CBGP::Dataset).to receive(:get_record_key).and_return(nil)
    allow(CBGP::Dataset).to receive(:highest_stored_number).and_return(3330)
    allow(CBGP::Dataset).to receive(:stored_field_value).and_return(nil)
  end

  def alta_params(**extra)
    { 'database' => 'memberrequest', 'record_key' => '', 'member_name' => 'Ana', 'member_surnames' => 'Prueba',
      'member_dni_nie_pas' => '12345678Z', 'member_start_date' => '2027-01-11',
      'member_category' => 'predoctoral_researcher_project_funded',
      'member_research_area_group' => 'synthetic-biology_bioengineering_2' }.merge(extra.transform_keys(&:to_s))
  end

  # The CBGP ID a saved dataset holds (its method name is not its class name).
  def cbgp_id(dataset)
    field = dataset.fields.find { |f| f[:questionclass] == 'member_cbgp_id' }
    dataset.public_send(field[:method])
  end

  def save(params, form:)
    CBGP::Dataset.load_from_params_and_write(params: params, form: form)
    cbgp_id(@written)
  end

  describe 'CBGP::Dataset.form_numbered_fields' do
    it 'lists the CBGP ID for the Alta request form and for the Member form, and nothing for other forms' do
      expect(CBGP::Dataset.form_numbered_fields(form: 'memberrequest_alta')).to eq(['member_cbgp_id'])
      expect(CBGP::Dataset.form_numbered_fields(form: 'member')).to eq(['member_cbgp_id'])
      expect(CBGP::Dataset.form_numbered_fields(form: 'memberrequest_baja')).to eq([])
    end

    it 'is empty, not an error, for a name that is not a class name' do
      expect(CBGP::Dataset.form_numbered_fields(form: 'member> } ; ?x')).to eq([])
    end
  end

  describe 'saving an Alta request' do
    it 'gives a new request the highest number in either store, plus one' do
      expect(save(alta_params, form: 'memberrequest_alta')).to eq('3331')
      expect(CBGP::Dataset).to have_received(:highest_stored_number).with(questionclass: 'member_cbgp_id')
    end

    it 'ignores a number posted with the form' do
      expect(save(alta_params(member_cbgp_id: '9999'), form: 'memberrequest_alta')).to eq('3331')
    end

    it 'keeps the number an edited request already holds, whatever is posted' do
      allow(CBGP::Dataset).to receive(:stored_field_value)
        .with(hash_including(database: 'memberrequest', record_key: 'req-7', questionclass: 'member_cbgp_id'))
        .and_return('3100')
      expect(save(alta_params('record_key' => 'req-7', member_cbgp_id: '1'), form: 'memberrequest_alta')).to eq('3100')
      expect(CBGP::Dataset).not_to have_received(:highest_stored_number)
    end

    it 'numbers an edited request that has no number yet (one sent before numbering existed)' do
      expect(save(alta_params('record_key' => 'req-old'), form: 'memberrequest_alta')).to eq('3331')
    end
  end

  describe 'saving on the admin Member form' do
    let(:member_params) do
      { 'database' => 'member', 'record_key' => '', 'member_name' => 'Ana', 'member_surnames' => 'Prueba',
        'member_dni_nie_pas' => '12345678Z', 'member_cbgp_id' => '42' }
    end

    it 'numbers a new member, ignoring a typed CBGP ID' do
      expect(save(member_params, form: 'member')).to eq('3331')
    end

    it "keeps an existing member's CBGP ID, whatever is typed" do
      allow(CBGP::Dataset).to receive(:stored_field_value)
        .with(hash_including(database: 'member', record_key: 'm-9', questionclass: 'member_cbgp_id')).and_return('1200')
      expect(save(member_params.merge('record_key' => 'm-9'), form: 'member')).to eq('1200')
      expect(CBGP::Dataset).not_to have_received(:highest_stored_number)
    end
  end

  describe 'the form page' do
    it 'marks the CBGP ID numbered on the Alta and Member forms, so both show it read-only' do
      numbered = lambda do |form|
        q = Questionnaire.new(questionnaire_type: form)
        q.sections.flat_map(&:questions).find { |x| x.questionid == 'member_cbgp_id' }&.numbered
      end
      expect(numbered.call('memberrequest_alta')).to be(true)
      expect(numbered.call('member')).to be(true)
    end
  end
end
