# frozen_string_literal: true

require 'rack/test'
require 'tmpdir'
require_relative '../app/controllers/application_controller'

# The deployment's own logo, footer and dashboard links (lib/branding.rb).
RSpec.describe 'branding', type: :request do
  include Rack::Test::Methods

  def app
    CBGP::DatabasesApp
  end

  settings = %w[SITE_LOGO SITE_FOOTER_FILE SITE_DASHBOARD_LINKS_FILE]

  around do |example|
    saved = settings.to_h { |key| [key, ENV.fetch(key, nil)] }
    settings.each { |key| ENV.delete(key) }
    CBGP::Branding.reset!
    Dir.mktmpdir { |dir| @dir = dir and example.run }
  ensure
    saved.each { |key, value| ENV[key] = value }
  end

  def file(name, content)
    File.join(@dir, name).tap { |path| File.binwrite(path, content) }
  end

  def sign_in(user)
    post '/cbgp/login', username: user, password: 'test'
  end

  before do
    header 'Host', 'localhost'
    allow(CBGP::Requests).to receive(:pending).and_return([])
  end

  def login_page
    get '/cbgp/login'
    last_response.body
  end

  def dashboard
    sign_in('test-admin')
    get '/cbgp/dashboard'
    expect(last_response.status).to eq(200)
    last_response.body
  end

  it 'shows the built-in logo and footer when nothing is set' do
    expect(login_page).to include('src="/images/logo_CBGP.jpg"', '&copy;')
    get '/branding/logo'
    expect(last_response.status).to eq(404)
  end

  it 'shows the footer on the dashboard, and no institution-specific links by default' do
    body = dashboard
    expect(body).to include('<footer class="branding">', '&copy;')
    expect(body).not_to include('Gonzalo')
  end

  it 'serves the configured logo file, without a login' do
    ENV['SITE_LOGO'] = file('logo.png', 'PNGDATA')
    expect(login_page).to include('src="/branding/logo"')
    get '/branding/logo'
    expect(last_response.status).to eq(200)
    expect(last_response.headers['Content-Type']).to start_with('image/png')
    expect(last_response.body).to eq('PNGDATA')
  end

  it 'uses a web address as it is, escaped' do
    ENV['SITE_LOGO'] = 'https://example.org/l.png?a=1&b="2'
    expect(login_page).to include('src="https://example.org/l.png?a=1&amp;b=&quot;2"')
  end

  it 'never serves a file that is not an image' do
    ENV['SITE_LOGO'] = file('secrets.env', 'PASS=x')
    expect { expect(login_page).to include('src="/images/logo_CBGP.jpg"') }.to output(/SITE_LOGO/).to_stderr
    get '/branding/logo'
    expect(last_response.status).to eq(404)
  end

  it 'puts the footer file in every page as it is, never running it as ERB' do
    ENV['SITE_FOOTER_FILE'] = file('footer.html', '<b>Our institute</b> <%= 6 * 7 %>')
    [login_page, dashboard].each do |body|
      expect(body).to include('<b>Our institute</b> <%= 6 * 7 %>')
      expect(body).not_to include('Sara Curiel')
    end
  end

  it 'reads a footer saved by a Windows editor' do
    ENV['SITE_FOOTER_FILE'] = file('footer.html', 'Biotecnología © 2026'.encode('Windows-1252'))
    expect(login_page.dup.force_encoding('UTF-8')).to include('Biotecnología © 2026')
  end

  it 'falls back to the built-in footer, and says so once, when the file is missing' do
    ENV['SITE_FOOTER_FILE'] = File.join(@dir, 'absent.html')
    expect { 2.times { expect(login_page).to include('Sara Curiel') } }
      .to output(/\A\[BRANDING\] SITE_FOOTER_FILE: cannot read .*absent\.html\n\z/).to_stderr
  end

  it 'shows the dashboard links to administrators only' do
    ENV['SITE_DASHBOARD_LINKS_FILE'] = file('links.html', '<a href="/our/list">Our list</a>')
    expect(dashboard).to include('<a href="/our/list">Our list</a>')
    clear_cookies
    expect(login_page).not_to include('Our list')
    sign_in('test-user')
    get '/cbgp/user-dashboard'
    expect(last_response.status).to eq(200)
    expect(last_response.body).not_to include('Our list')
  end
end
