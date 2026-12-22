# frozen_string_literal: true

require 'rack/test'
require_relative '../app/controllers/application_controller'

# POST /mcp: the HTTP face of the MCP layer. Outside the session login, guarded
# by a bearer token that fails closed.
RSpec.describe 'POST /mcp', type: :request do
  include Rack::Test::Methods

  def app
    CBGP::DatabasesApp
  end

  def rpc(body, token: 'secret')
    header 'Host', 'localhost'
    header 'Authorization', "Bearer #{token}" if token
    post '/mcp', body.is_a?(String) ? body : JSON.generate(body), 'CONTENT_TYPE' => 'application/json'
  end

  let(:ping) { { jsonrpc: '2.0', id: 7, method: 'ping' } }

  context 'with MCP_TOKEN configured' do
    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with('MCP_TOKEN').and_return('secret')
    end

    it 'answers a JSON-RPC request for a caller with the token, with no browser session' do
      rpc(ping)
      expect(last_response.status).to eq(200)
      expect(last_response.content_type).to include('application/json')
      expect(JSON.parse(last_response.body)).to eq('jsonrpc' => '2.0', 'id' => 7, 'result' => {})
    end

    it 'lists the tools over HTTP' do
      rpc({ jsonrpc: '2.0', id: 1, method: 'tools/list' })
      names = JSON.parse(last_response.body).dig('result', 'tools').map { |t| t['name'] }
      expect(names).to include('describe_form', 'search_records', 'get_record', 'linked_records', 'record_history', 'render_timeline')
    end

    it 'refuses a wrong token and a missing one' do
      rpc(ping, token: 'wrong')
      expect(last_response.status).to eq(401)
      rpc(ping, token: nil)
      expect(last_response.status).to eq(401)
    end

    it 'acknowledges a notification with 202 and no body' do
      rpc({ jsonrpc: '2.0', method: 'notifications/initialized' })
      expect(last_response.status).to eq(202)
      expect(last_response.body).to eq('')
    end

    it 'answers invalid JSON with a JSON-RPC parse error' do
      rpc('{nope')
      expect(last_response.status).to eq(400)
      expect(JSON.parse(last_response.body).dig('error', 'code')).to eq(Mcp::Server::PARSE_ERROR)
    end

    it 'does not offer a GET stream' do
      header 'Host', 'localhost'
      get '/mcp'
      expect(last_response.status).to eq(405)
    end
  end

  context 'with MCP_TOKEN unset or blank' do
    it 'is disabled, never open' do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with('MCP_TOKEN').and_return('')
      rpc(ping, token: '')
      expect(last_response.status).to eq(503)
    end
  end
end

# GET /mcp/images/<uuid>.png: the pictures the MCP tools draw, opened by the user's browser from the agent's chat.
# No login and no token (Mark's decision, 2026-12-22): the random UUID is the key.
RSpec.describe 'GET /mcp/images/<uuid>.png', type: :request do
  include Rack::Test::Methods

  def app
    CBGP::DatabasesApp
  end

  let(:png) { "\x89PNG\r\n\x1a\npicture".b }
  let(:dir) { Dir.mktmpdir('cbgp-image-route') }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with('APP_BASE_URL').and_return('https://staff.example.org')
    allow(ENV).to receive(:[]).with('MCP_IMAGE_DIR').and_return(dir)
    header 'Host', 'localhost'
  end

  after { FileUtils.rm_rf(dir) }

  def saved_path
    URI(Mcp::ImageStore.save(png)).path
  end

  it 'serves a kept picture to a browser with no session and no token, as a PNG no shared cache keeps' do
    get saved_path
    expect(last_response.status).to eq(200)
    expect(last_response.content_type).to eq('image/png')
    expect(last_response.body.b).to eq(png)
    expect(last_response.headers['Cache-Control']).to include('private')
    expect(last_response.headers['X-Content-Type-Options']).to eq('nosniff')
  end

  it 'still serves it after the application restarts: nothing is kept in memory' do
    path = saved_path
    Mcp::ImageStore.instance_variable_set(:@pruned_at, nil)
    get path
    expect(last_response.status).to eq(200)
  end

  it 'answers 404 for a link with no picture behind it' do
    get "/mcp/images/#{SecureRandom.uuid}.png"
    expect(last_response.status).to eq(404)
    expect(last_response.body).to include('no picture')
  end

  it 'answers 410, saying why, once the picture is older than a year' do
    path = saved_path
    FileUtils.touch(File.join(dir, File.basename(path)), mtime: Time.now - (366 * 86_400))
    get path
    expect(last_response.status).to eq(410)
    expect(last_response.body).to include('365 days', 'draw it again')
  end

  it 'keeps everything else under /mcp/images behind the login' do
    get '/mcp/images/not-a-uuid.png'
    expect(last_response.status).to eq(401)
    get "/mcp/images/#{SecureRandom.uuid}.svg"
    expect(last_response.status).to eq(401)
  end
end
