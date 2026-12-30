# frozen_string_literal: true

# Request forms (lib/requests.rb): a member's Alta / Cambio / Baja request is
# submitted on a user-facing form and later ACCEPTED by an administrator, which
# changes the member record (or, for an Alta, usually creates a new one). These examples use
# the real ontology's request forms; the store is stubbed: lookups, writes and
# triggers never reach Virtuoso.
RSpec.describe CBGP::Requests do
  before do
    described_class.clear_cache!
    @writes = []
    # (*args, **kwargs): in this rspec-mocks the keywords may arrive as one hash
    allow(described_class).to receive(:write_dataset_to_db) do |*args, **kwargs|
      kwargs = args.first if kwargs.empty?
      @writes << kwargs.merge(values: snapshot(kwargs[:dataset]))
      { old_values: {} }
    end
    allow(CBGP::Triggers).to receive(:check_and_fire)
    allow(described_class).to receive(:execute_search).and_return([])
  end

  # The values a dataset held at write time: accept! goes on changing the
  # request after writing the changed record, so the dataset object alone would not
  # show what was written.
  def snapshot(dataset)
    dataset.fields.each_with_object({}) do |f, out|
      out[f[:questionclass]] = dataset.public_send(f[:method]) if f[:method]
    end
  end

  def request(form, id: 'req-1', **values)
    ds = CBGP::Dataset.new_with_defaults(type: form, form: form)
    ds.record_key = id
    values.each { |qc, v| described_class.set(ds, qc.to_s, v) }
    ds
  end

  def member(id, **values)
    ds = CBGP::Dataset.new(type: 'member')
    ds.record_key = id
    values.each { |qc, v| described_class.set(ds, qc.to_s, v) }
    ds
  end

  # load_from_record_key answers from these records, by record key.
  def stored(*datasets)
    by_id = datasets.to_h { |d| [d.record_key, d] }
    allow(CBGP::Dataset).to receive(:load_from_record_key) do |*args, **kwargs|
      by_id.fetch((kwargs.empty? ? args.first : kwargs)[:record_key])
    end
  end

  def matching(*ids)
    allow(described_class).to receive(:execute_search)
      .with(hash_including(dataset_type: 'member')).and_return(ids.map { |id| "http://g/member/context/#{id}" })
  end

  def write_to(form)
    @writes.select { |w| w[:form] == form }
  end

  # The %{form} and %{field} an error message is filled with.
  def labels(request_form)
    { form: cached_label_for_id(id: 'member').to_s,
      field: described_class.identifier_labels(described_class.config(request_form)).join(' / ') }
  end

  describe '.config' do
    it 'reads an Alta request form: changes member records, may create one, sets them Pending' do
      cfg = described_class.config('memberrequest_alta')
      expect(cfg).to include(changed_form: 'member', may_create: true,
                             status_field: 'memberrequest_status', changed_record_field: 'memberrequest_changed_record')
      expect(cfg[:states].keys).to contain_exactly('pending', 'accepted', 'rejected')
      expect(cfg[:values_set_on_accept]).to eq([%w[member_status pending]])
    end

    it 'reads a Baja request form: may not create, sets the member Historical' do
      cfg = described_class.config('memberrequest_baja')
      expect(cfg[:may_create]).to be(false)
      expect(cfg[:values_set_on_accept]).to eq([%w[member_status historical]])
    end

    it 'is nil for a form that is not a request form, and for a name that is not a class name' do
      expect(described_class.config('member')).to be_nil
      expect(described_class.config('member> } ; ?x')).to be_nil
    end

    it 'lists the request forms' do
      expect(described_class.request_forms).to include('memberrequest_alta', 'memberrequest_cambio', 'memberrequest_baja')
    end
  end

  describe '.state' do
    it 'is pending for a new request (the form default) and for one with no state at all' do
      expect(described_class.state(request('memberrequest_alta'))).to eq('pending')
      expect(described_class.state(request('memberrequest_alta', memberrequest_status: ''))).to eq('pending')
    end

    it 'reads the accepted and rejected answers' do
      expect(described_class.state(request('memberrequest_baja', memberrequest_status: 'request_status_accepted'))).to eq('accepted')
      expect(described_class.state(request('memberrequest_baja', memberrequest_status: 'request_status_rejected'))).to eq('rejected')
    end
  end

  describe '.identifiers' do
    it "uses the member form's identifier fields only, never the name" do
      req = request('memberrequest_baja', member_name: 'Ana', member_surnames: 'Prueba', member_dni_nie_pas: ' 12345678Z ')
      expect(described_class.identifiers(req)).to eq([%w[member_dni_nie_pas 12345678Z]])
    end
  end

  describe '.accept! creating a new record (Alta)' do
    let(:alta) do
      request('memberrequest_alta', member_name: 'Ana', member_surnames: 'Prueba', member_dni_nie_pas: '12345678Z',
                                    member_start_date: '2027-01-11', member_category: 'predoctoral_researcher_project_funded')
    end

    before { stored(alta) }

    it 'creates the member from the request, Pending, and records its record key on the accepted request' do
      new_key = described_class.accept!(form: 'memberrequest_alta', request_id: 'req-1', create: true)

      changed = write_to('member').first
      expect(changed[:oldid]).to be_nil
      expect(changed[:dataset].record_key).to eq(new_key)
      expect(changed[:values]).to include('member_name' => 'Ana', 'member_dni_nie_pas' => '12345678Z',
                                         'member_category' => 'predoctoral_researcher_project_funded',
                                         'member_status' => 'pending')
      expect(changed[:note]).to start_with(ui_text('request.history_note', form: cached_label_for_id(id: 'memberrequest_alta').to_s))

      req = write_to('memberrequest_alta').first
      expect(req[:oldid]).to eq('req-1')
      expect(req[:values]).to include('memberrequest_status' => 'request_status_accepted', 'memberrequest_changed_record' => new_key)
    end

    it 'fires only the answer triggers on the new member, not the form-level ones' do
      described_class.accept!(form: 'memberrequest_alta', request_id: 'req-1', create: true)
      expect(CBGP::Triggers).to have_received(:check_and_fire).with(hash_including(check_form_level: false))
    end

    it 'gives the new member the CBGP ID the request was numbered with' do
      described_class.set(alta, 'member_cbgp_id', '3331')
      described_class.accept!(form: 'memberrequest_alta', request_id: 'req-1', create: true)
      expect(write_to('member').first[:values]).to include('member_cbgp_id' => '3331')
    end

    it "keeps a returning member's own CBGP ID when the Alta is accepted as a change to their record" do
      described_class.set(alta, 'member_cbgp_id', '3331')
      stored(alta, member('m-1', member_dni_nie_pas: '12345678Z', member_cbgp_id: '120', member_status: 'historical'))
      matching('m-1')
      described_class.accept!(form: 'memberrequest_alta', request_id: 'req-1', changed_record_key: 'm-1')
      expect(write_to('member').first[:values]).to include('member_cbgp_id' => '120', 'member_status' => 'pending')
    end

    it 'is refused when a member already has the identifier, and writes nothing' do
      matching('existing-member')
      expect { described_class.accept!(form: 'memberrequest_alta', request_id: 'req-1', create: true) }
        .to raise_error(CBGP::Requests::Error, ui_text('request.error_exists', **labels('memberrequest_alta')))
      expect(@writes).to be_empty
    end
  end

  describe '.accept! as a change to an existing record' do
    let(:existing) do
      member('m-1', member_name: 'Ana', member_dni_nie_pas: '12345678Z', member_category: 'masters',
                    member_research_area_group: 'synthetic-biology_bioengineering_2', member_status: 'active')
    end
    let(:cambio) do
      request('memberrequest_cambio', member_dni_nie_pas: '12345678Z', memberrequest_change_kind: 'change_kind_category',
                                      member_category: 'project_funded_contracted_researcher',
                                      memberrequest_effective_date: '2027-03-01')
    end

    it 'changes what the request says, leaves what it left blank, and notes what the member has no field for' do
      stored(cambio, existing)
      matching('m-1')
      expect(described_class.accept!(form: 'memberrequest_cambio', request_id: 'req-1', changed_record_key: 'm-1')).to eq('m-1')

      changed = write_to('member').first
      expect(changed[:oldid]).to eq('m-1')
      expect(changed[:values]).to include('member_category' => 'project_funded_contracted_researcher',
                                         'member_research_area_group' => 'synthetic-biology_bioengineering_2',
                                         'member_status' => 'active')
      expect(changed[:note]).to include('2027-03-01')
      expect(changed[:note]).to include(cached_label_for_id(id: 'change_kind_category').to_s)
      expect(changed[:note]).not_to include('project_funded_contracted_researcher') # copied, so not a note
    end

    it 'sets the member Historical on a Baja' do
      baja = request('memberrequest_baja', member_dni_nie_pas: '12345678Z', member_end_date: '2027-06-30')
      stored(baja, existing)
      matching('m-1')
      described_class.accept!(form: 'memberrequest_baja', request_id: 'req-1', changed_record_key: 'm-1')
      expect(write_to('member').first[:values]).to include('member_status' => 'historical', 'member_end_date' => '2027-06-30')
    end

    it 'is refused for a record that does not share the identifier' do
      stored(cambio, existing)
      matching('someone-else')
      expect { described_class.accept!(form: 'memberrequest_cambio', request_id: 'req-1', changed_record_key: 'm-1') }
        .to raise_error(CBGP::Requests::Error, ui_text('request.error_no_match', **labels('memberrequest_cambio')))
      expect(@writes).to be_empty
    end

    it 'cannot create a record from a form that may not' do
      stored(cambio)
      expect { described_class.accept!(form: 'memberrequest_cambio', request_id: 'req-1', create: true) }
        .to raise_error(CBGP::Requests::Error, ui_text('request.error_cannot_create', **labels('memberrequest_cambio')))
      expect(@writes).to be_empty
    end

    it 'is refused for a request that is no longer pending' do
      stored(request('memberrequest_cambio', member_dni_nie_pas: '12345678Z', memberrequest_status: 'request_status_accepted'),
             existing)
      matching('m-1')
      expect { described_class.accept!(form: 'memberrequest_cambio', request_id: 'req-1', changed_record_key: 'm-1') }
        .to raise_error(CBGP::Requests::Error, ui_text('request.error_not_pending'))
      expect(@writes).to be_empty
    end
  end

  describe '.reject!' do
    it 'marks a pending request rejected and touches nothing else' do
      stored(request('memberrequest_baja', member_dni_nie_pas: '12345678Z'))
      described_class.reject!(form: 'memberrequest_baja', request_id: 'req-1')
      expect(@writes.size).to eq(1)
      expect(@writes.first).to include(form: 'memberrequest_baja', oldid: 'req-1')
      expect(@writes.first[:values]).to include('memberrequest_status' => 'request_status_rejected')
    end

    it 'is refused once the request has been accepted' do
      stored(request('memberrequest_baja', memberrequest_status: 'request_status_accepted'))
      expect { described_class.reject!(form: 'memberrequest_baja', request_id: 'req-1') }
        .to raise_error(CBGP::Requests::Error)
      expect(@writes).to be_empty
    end
  end

  describe '.panel_for' do
    it 'is nil on a record of an ordinary form' do
      expect(described_class.panel_for(form: 'member', entry: member('m-1'))).to be_nil
    end

    it 'offers the matching members of a pending request' do
      allow(described_class).to receive(:record_label).and_return('Ana Prueba')
      matching('m-1')
      panel = described_class.panel_for(form: 'memberrequest_cambio',
                                        entry: request('memberrequest_cambio', member_dni_nie_pas: '12345678Z'))
      expect(panel).to include(state: 'pending', has_identifier: true, may_create: false, changed_record: nil)
      expect(panel[:matches]).to eq([{ record_key: 'm-1', label: 'Ana Prueba', link: '/cbgp/dataset/member/m-1' }])
    end

    it 'links an accepted request to the record it changed and looks nothing up' do
      panel = described_class.panel_for(form: 'memberrequest_alta',
                                        entry: request('memberrequest_alta', memberrequest_status: 'request_status_accepted',
                                                                            memberrequest_changed_record: 'm-9'))
      expect(panel).to include(state: 'accepted', matches: [], changed_record: { record_key: 'm-9', link: '/cbgp/dataset/member/m-9' })
      expect(described_class).not_to have_received(:execute_search)
    end
  end
end
