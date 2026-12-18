# frozen_string_literal: true

require 'rack/test'
require_relative '../../app/controllers/application_controller'

# Failure alerts (lib/failure_alerts.rb): an error in a page, an unsent
# notification or a failing MCP tool emails FAILURE_ALERT_TO, at most once an
# hour per problem, and never raises.
RSpec.describe CBGP::FailureAlerts do
  around do |example|
    original = ENV.fetch('FAILURE_ALERT_TO', nil)
    ENV['FAILURE_ALERT_TO'] = 'mark@example.org, gonzalo@example.org'
    described_class.reset!
    example.run
  ensure
    ENV['FAILURE_ALERT_TO'] = original
    described_class.reset!
  end

  # Each email "sent", as its keywords (rspec-mocks may pass them as one hash).
  let(:sent) { [] }

  before do
    allow(MyHelpers).to receive(:_send_notification) { |*args, **kwargs| sent << (kwargs.empty? ? args.first : kwargs) }
  end

  let(:t0) { Time.utc(2026, 12, 18, 10, 0, 0) }

  def boom
    raise ArgumentError, 'bad value'
  rescue ArgumentError => e
    e
  end

  it 'emails every address in FAILURE_ALERT_TO' do
    expect(described_class.report(what: 'Backup failed', details: ['disk full'], now: t0)).to eq(:sent)
    expect(sent.size).to eq(1)
    expect(sent.first).to include(to: ['mark@example.org', 'gonzalo@example.org'], subject: '[CBGP Databases] Backup failed')
    expect(sent.first[:message]).to include('disk full')
  end

  it 'only logs when FAILURE_ALERT_TO is not set' do
    ENV['FAILURE_ALERT_TO'] = ' '
    expect { expect(described_class.report(what: 'x', now: t0)).to eq(:no_recipients) }
      .to output(/FAILURE_ALERT_TO is not set/).to_stderr
    expect(sent).to be_empty
  end

  it 'emails the same problem once an hour, then says how often it repeated' do
    expect(described_class.report(what: 'x', now: t0)).to eq(:sent)
    expect(described_class.report(what: 'x', now: t0 + 60)).to eq(:repeat)
    expect(described_class.report(what: 'x', now: t0 + 120)).to eq(:repeat)
    expect(described_class.report(what: 'other', now: t0 + 120)).to eq(:sent)
    expect(sent.size).to eq(2)
    expect(sent.first[:message]).not_to include('more time')

    expect(described_class.report(what: 'x', now: t0 + 3601)).to eq(:sent)
    expect(sent.size).to eq(3)
    expect(sent.last[:message]).to include('also happened 2 more time(s)')
  end

  it 'never raises when the email itself fails (e.g. the mail server is down)' do
    allow(MyHelpers).to receive(:_send_notification).and_raise(Net::SMTPAuthenticationError.new('535'))
    expect(described_class.report(what: 'x', now: t0)).to eq(:failed)
  end

  it 'reports an exception with where it happened in the code, and the context given' do
    described_class.report_exception(boom, context: { 'Page' => 'GET /cbgp/dashboard', 'Account' => 'laura' }, now: t0)
    expect(sent.first[:subject]).to start_with('[CBGP Databases] Error: ArgumentError in spec/lib/failure_alerts_spec.rb:')
    expect(sent.first[:message]).to include('Page: GET /cbgp/dashboard', 'Account: laura', 'ArgumentError: bad value')
  end

  describe 'a database that does not answer' do
    # Port 9 (discard) on localhost: nothing listens there, so it refuses.
    it 'is reported once from reads, which still raise as before, without the query' do
      client = CBGP::SparqlClient.new('http://127.0.0.1:9/sparql')
      2.times { expect { client.query('SELECT * WHERE { ?s ?p "García" } LIMIT 1') }.to raise_error(StandardError) }
      expect(sent.size).to eq(1)
      expect(sent.first[:subject]).to eq('[CBGP Databases] The database at 127.0.0.1:9 is not working')
      expect(sent.first[:message]).not_to include('García')
    end

    it 'is not reported a second time by the page that failed because of it' do
      client = CBGP::SparqlClient.new('http://127.0.0.1:9/sparql')
      error = begin
        client.query('ASK { ?s ?p ?o }')
      rescue StandardError => e
        e
      end
      expect(described_class.report_exception(error, context: { 'Page' => 'GET /cbgp/dashboard' })).to eq(:store_already_reported)
      expect(sent.size).to eq(1)
    end

    it 'leaves other network errors to the page alert (e.g. a lookup on an outside service)' do
      error = begin
        raise SocketError, 'getaddrinfo: Name or service not known'
      rescue SocketError => e
        e
      end
      expect(described_class.report_exception(error)).to eq(:sent)
    end

    it 'is reported from writes too' do
      client = CBGP::VirtuosoUpdateClient.new(endpoint: 'http://127.0.0.1:9/sparql-auth', user: 'u', password: 'p')
      expect { client.update('INSERT DATA { <a:b> <a:c> "García" }') }.to raise_error(StandardError)
      expect(sent.size).to eq(1)
      expect(sent.first[:message]).not_to include('García')
    end
  end

  describe 'a notification that fails' do
    it 'is reported, after the save it belongs to has worked' do
      handler = double('handler')
      allow(handler).to receive(:fire).and_raise(KeyError, 'no address for "new_member_reviewer"')
      stub_const('CBGP::Triggers::REGISTRY', { 'email' => handler })
      dataset = instance_double(CBGP::Dataset, form_type: 'member', primary_id: 'm-1')

      expect { CBGP::Triggers.dispatch(type: 'email', params: { recipient_key: 'new_member_reviewer' }, dataset: dataset) }
        .to output(/trigger failed/).to_stderr
      expect(sent.first[:subject]).to eq('[CBGP Databases] A email notification could not be sent')
      expect(sent.first[:message]).to include('Record: member/m-1', 'Recipient key: new_member_reviewer')
    end
  end

  describe 'an error in a page', type: :request do
    include Rack::Test::Methods

    def app
      CBGP::DatabasesApp
    end

    before(:all) do
      CBGP::DatabasesApp.get('/cbgp/spec-only-error') { raise ArgumentError, 'bad value' }
    end

    before do
      header 'Host', 'localhost'
      post '/cbgp/login', username: 'test-admin', password: 'test'
    end

    it 'answers a link to a record that no longer exists with "not found", and no alert' do
      allow_any_instance_of(CBGP::DatabasesApp).to receive(:get_record_form).and_return(nil)
      allow(CBGP::Dataset).to receive(:load_from_primary_id).and_raise(SystemExit, "can't load record with primary id x")
      get '/cbgp/dataset/member/no-such-record'
      expect(last_response.status).to eq(404)
      expect(last_response.body).to include(CGI.escapeHTML(ui_text('record_not_found.title')))
      expect(sent).to be_empty
    end

    # Found 2026-12-18 testing the request forms: an unknown form name in the
    # address crashed with NoMethodError, a 500 and an alert email.
    it 'answers a link to a form that does not exist with "not found", and no alert' do
      ['/cbgp/dataset/user-database/no_such_form', '/cbgp/dataset/no_such_form'].each do |path|
        get path
        expect(last_response.status).to eq(404), path
        expect(last_response.body).to include(CGI.escapeHTML(ui_text('form_not_found.title')))
      end
      expect(sent).to be_empty
    end

    it 'shows the error page and emails the page and account, without the query string' do
      get '/cbgp/spec-only-error?name=Garc%C3%ADa'
      expect(last_response.status).to eq(500)
      expect(last_response.body).to include(ui_text('error.title'))
      expect(sent.size).to eq(1)
      expect(sent.first[:message]).to include('Page: GET /cbgp/spec-only-error', 'Account: test-admin')
      expect(sent.first[:message]).not_to include('García', 'name=')
    end
  end
end
