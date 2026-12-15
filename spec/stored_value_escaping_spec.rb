# frozen_string_literal: true

require 'rack/test'
require_relative '../app/controllers/application_controller'

# Found 2026-12-14, fixed 2026-12-15: the widget templates printed stored and
# typed values straight into the page (value="<%= @thisval %>" and similar), so
# text sent through a user-facing form could run as script on the page an
# administrator opens to review it. Every template now prints through h() (HTML)
# or js() (inside <script>). This renders the real admin edit page with a script
# payload stored in fields of several widget types and checks it only ever
# arrives as text.
RSpec.describe 'stored values on the edit page are escaped', type: :request do
  include Rack::Test::Methods

  PAYLOAD = %("><script>alert('x')</script><img src=x onerror=alert(1)>)

  def app
    CBGP::DatabasesApp
  end

  let(:entry) do
    ds = CBGP::Dataset.new(type: 'member')
    ds.primary_id = 'm-1'
    ds.name = PAYLOAD          # text widget
    ds.surname = PAYLOAD       # text widget, also the cross-reference label of members
    ds.office = PAYLOAD        # free-text widget
    ds.category = PAYLOAD      # tree selector: not an answer id, so the raw value is shown
    ds.research_area = PAYLOAD # tree selector
    ds.cbgp_id = PAYLOAD
    ds
  end

  before do
    header 'Host', 'localhost'
    post '/cbgp/login', username: 'test-admin', password: 'test'
    allow(CBGP::Dataset).to receive(:load_from_primary_id).and_return(entry)
    allow_any_instance_of(CBGP::DatabasesApp).to receive(:get_record_form).and_return(nil) # no live store in specs
    allow(CBGP::RelatedRecords).to receive(:panels_for).and_return([])
  end

  it 'never lets the payload become markup' do
    get '/cbgp/dataset/member/m-1'

    expect(last_response.status).to eq(200)
    body = last_response.body
    expect(body).not_to include("<script>alert('x')")
    expect(body).not_to include('<img src=x')
    expect(body).to include('&lt;script&gt;alert(&#39;x&#39;)&lt;/script&gt;')
  end

  it 'never lets the payload end a script block' do
    get '/cbgp/dataset/member/m-1'

    scripts = last_response.body.scan(%r{<script[^>]*>(.*?)</script>}m).flatten
    expect(scripts.join).not_to include("alert('x')")
  end
end
