# frozen_string_literal: true

require 'rack/test'
require_relative '../app/controllers/application_controller'

# What a "user" account (the login the whole institute shares) can reach:
# only the user-facing forms. Decided by Mark on 2026-12-18 before the beta,
# after testing showed the shared login could read every member record (DNIs
# included) and, through a hand-made post to the user-form route, overwrite
# any record.
RSpec.describe 'a user account', type: :request do
  include Rack::Test::Methods

  def app
    CBGP::DatabasesApp
  end

  def sign_in(user)
    post '/cbgp/login', username: user, password: 'test'
  end

  before { header 'Host', 'localhost' }

  context 'when signed in as a user' do
    before { sign_in('test-user') }

    it 'can open its dashboard and a user-facing form' do
      get '/cbgp/user-dashboard'
      expect(last_response.status).to eq(200)
      get '/cbgp/dataset/user-database/userproject'
      expect(last_response.status).to eq(200)
    end

    it 'is refused searching, reading, history and the loaders' do
      [
        '/cbgp/query-dataset/member?member_surnames=garcia',
        '/cbgp/search-dataset/member',
        '/cbgp/dataset/member/some-id',
        '/cbgp/dataset/member',
        '/cbgp/history/member/member_name/x',
        '/cbgp/facets/member'
      ].each do |path|
        get path
        expect(last_response.status).to eq(403), path
      end
      post '/cbgp/query-history/member', member_name: 'x'
      expect(last_response.status).to eq(403)
    end

    it 'is sent to its own dashboard from the administrators\' one' do
      get '/cbgp/dashboard'
      expect(last_response.status).to eq(302)
      expect(URI(last_response.headers['Location']).path).to eq('/cbgp/user-dashboard')
    end

    it 'cannot open an administrators\' form through the user-form address' do
      get '/cbgp/dataset/user-database/member'
      expect(last_response.status).to eq(404)
    end

    it 'cannot save through the user-form route with an administrators\' form' do
      expect(CBGP::Dataset).not_to receive(:load_from_params_and_write)
      post '/cbgp/validate-user-dataset/member', form_class: 'member', member_name: 'x'
      expect(last_response.status).to eq(404)
    end

    it 'always creates a new record: a primary_id in the post is ignored' do
      received = nil
      allow(CBGP::Dataset).to receive(:load_from_params_and_write) do |*args, **kwargs|
        opts = kwargs.empty? ? args.first : kwargs
        received = [opts[:params]['primary_id'], opts[:form]]
        CBGP::Dataset.new(type: opts[:form])
      end
      allow(CBGP::Triggers).to receive(:check_and_fire)

      post '/cbgp/validate-user-dataset/project', form_class: 'userproject', primary_id: 'someone-elses-record',
                                                  project_title: 'x'

      expect(received).to eq(['', 'userproject'])
    end

    it 'can make the name look-up a user-facing form declares, and no other' do
      allow(CBGP::Dataset).to receive(:fetch_reference_suggestions).and_return([])
      get '/cbgp/reference/suggest/member', q: 'gar', via: 'member_dni_nie_pas', label_method: 'member_surnames'
      expect(last_response.status).to eq(200)

      get '/cbgp/reference/suggest/member', q: 'gar', via: 'member_dni_nie_pas', label_method: 'member_birth_date'
      expect(last_response.status).to eq(403)
      allow(CBGP::Dataset).to receive(:fetch_reference_label).and_return('x')
      get '/cbgp/reference/label/member', via: 'member_dni_nie_pas', label_method: 'member_birth_date', value: '1'
      expect(last_response.status).to eq(403)
    end

    it 'is not offered the change-of-category form while it is disabled' do
      get '/cbgp/user-dashboard'
      expect(last_response.body).not_to include('memberrequest_cambio')
      expect(last_response.body).to include('memberrequest_alta')
      get '/cbgp/dataset/user-database/memberrequest_cambio'
      expect(last_response.status).to eq(404)
    end
  end

  context 'when signed in as an administrator' do
    before { sign_in('test-admin') }

    it 'can still make any name look-up' do
      allow(CBGP::Dataset).to receive(:fetch_reference_suggestions).and_return([])
      get '/cbgp/reference/suggest/member', q: 'gar', via: 'member_dni_nie_pas', label_method: 'member_birth_date'
      expect(last_response.status).to eq(200)
    end
  end
end
