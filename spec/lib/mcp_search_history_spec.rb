# frozen_string_literal: true

# search_history finds records by values in ANY version, current or past,
# including fields since removed from the ontology. The two stores are
# stubbed: field_value_versions / history_snapshots return hand-built rows.
RSpec.describe Mcp::Tools::SearchHistory do
  let(:base) { "#{BASE_URI}member" }

  def row(id, value, from:, until_at: nil, snapshot: nil)
    current = snapshot.nil?
    { record_key: id, current: current, value: value, valid_from: from, valid_until: until_at,
      graph_uri: current ? "#{base}/context/#{id}" : "#{base}/history/#{id}/#{snapshot}" }
  end

  def snap(id, snapshot, from)
    { graph_uri: "#{base}/history/#{id}/#{snapshot}", generated_at: from }
  end

  def call(args)
    JSON.parse(described_class.invoke(args).first[:text])
  end

  before do
    @rows = []
    @snaps = []
    allow(described_class).to receive(:field_value_versions) { @rows }
    allow(described_class).to receive(:history_snapshots) { @snaps }
    allow(described_class).to receive(:stored_field_names).and_return(%w[member_name member_old_unit])
    @deleted = []
    # Like the real one: a record with no current version is not returned.
    allow_any_instance_of(Mcp::Records::Context).to receive(:build_records) do |_ctx, _form, graphs|
      graphs.map { |g| g.split('/').last }.reject { |id| @deleted.include?(id) }
            .map { |id| { form: 'member', record_key: id, label: "Person #{id}" } }
    end
  end

  it 'finds a value a record held only in an earlier version, and says it no longer does' do
    @snaps = [snap('m1', 's1', '2026-01-01')]
    @rows = [row('m1', 'Lab A', from: '2026-01-01', until_at: '2026-03-01', snapshot: 's1'),
             row('m1', 'Lab B', from: '2026-03-01')]
    out = call('form' => 'member', 'field' => 'member_name', 'value' => 'lab a')
    expect(out['total']).to eq(1)
    rec = out['records'].first
    expect(rec).to include('record_key' => 'm1', 'label' => 'Person m1', 'holds_now' => false)
    expect(rec).not_to have_key('deleted')
    expect(rec['matches']).to eq([{ 'value' => 'Lab A', 'valid_from' => '2026-01-01', 'valid_until' => '2026-03-01' }])
  end

  it 'makes one period of consecutive versions holding the same value, and two when it came back after a gap' do
    @snaps = [snap('m1', 's1', '2026-01-01'), snap('m1', 's2', '2026-02-01'), snap('m1', 's3', '2026-03-01')]
    @rows = [row('m1', 'Lab A', from: '2026-01-01', until_at: '2026-02-01', snapshot: 's1'),
             row('m1', 'Lab A', from: '2026-02-01', until_at: '2026-03-01', snapshot: 's2'),
             # s3 has no value in the field at all
             row('m1', 'Lab A', from: '2026-04-01')]
    matches = call('form' => 'member', 'field' => 'member_name', 'value' => 'Lab A', 'op' => 'equals')['records'].first['matches']
    expect(matches.map { |m| [m['valid_from'], m['valid_until']] }).to eq([%w[2026-01-01 2026-03-01], ['2026-04-01', nil]])
  end

  it 'searches a field removed from the form by its old name, and says the field was removed' do
    @snaps = [snap('m2', 's1', '2025-05-01')]
    @rows = [row('m2', 'Unidad Vieja', from: '2025-05-01', until_at: '2026-06-01', snapshot: 's1')]
    @deleted = ['m2']
    out = call('form' => 'member', 'field' => 'member_old_unit', 'value' => 'unidad vieja')
    expect(out).to include('field' => 'member_old_unit', 'field_on_form' => false, 'total' => 1)
    expect(out['note']).to include('no longer on the form')
    expect(out['records'].first).to include('deleted' => true, 'holds_now' => false)
  end

  it 'lists the removed fields that still have values when the name is unknown' do
    expect { described_class.invoke('form' => 'member', 'field' => 'member_typo') }
      .to raise_error(Mcp::ToolError, /member_old_unit/)
  end

  it 'counts only, with limit 0, and does not look up any record' do
    @rows = [row('m1', 'x', from: '2026-01-01'), row('m2', 'y', from: '2026-01-01')]
    out = call('form' => 'member', 'field' => 'member_name', 'limit' => 0)
    expect(out).to include('total' => 2)
    expect(out.keys).not_to include('records', 'has_more')
    expect(described_class).not_to have_received(:history_snapshots)
  end

  it 'refuses a field name that could not be a field' do
    expect { described_class.invoke('form' => 'member', 'field' => 'x> } DROP') }.to raise_error(ArgumentError)
  end
end
