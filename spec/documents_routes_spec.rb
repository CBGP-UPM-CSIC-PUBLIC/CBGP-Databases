# frozen_string_literal: true

require 'rack/test'
require 'tmpdir'
require 'fileutils'
require_relative '../app/controllers/application_controller'
require_relative 'support/document_python'

# The printable-document pages (lib/documents.rb): the PDF of one record, the
# "Print:" links on the record page, and the page that checks the templates.
# Uses the real member_alta_sheet declaration and the invented fixture
# template (copied in as hoja_alta.pdf).
RSpec.describe 'printable documents', type: :request do
  include Rack::Test::Methods
  include DocumentPython

  def app
    CBGP::DatabasesApp
  end

  def fixture
    File.expand_path('fixtures/documents/ficha_prueba.pdf', __dir__)
  end

  def sign_in(user)
    post '/cbgp/login', username: user, password: 'test'
  end

  let(:entry) do
    ds = CBGP::Dataset.new(type: 'member')
    ds.record_key = 'm-1'
    ds.name = 'Marija'
    ds.surname = 'Ćužić'
    ds.cbgp_id = '3173'
    ds.status = 'historical' # a document is offered whatever the record's state
    ds
  end

  before do
    @templates = Dir.mktmpdir
    stub_const('DOCUMENT_TEMPLATES_DIR', @templates)
    header 'Host', 'localhost'
    CBGP::Documents.clear_cache!
    allow(CBGP::Dataset).to receive(:load_from_record_key).and_return(entry)
    allow(CBGP::RelatedRecords).to receive(:panels_for).and_return([])
    allow_any_instance_of(CBGP::DatabasesApp).to receive(:get_record_form).and_return('member')
  end

  after { FileUtils.remove_entry(@templates) if @templates && File.directory?(@templates) }

  def install_template
    FileUtils.cp(fixture, File.join(@templates, 'hoja_alta.pdf'))
  end

  context 'when signed in as an administrator' do
    before { sign_in('test-admin') }

    it 'serves the filled PDF, kept by no cache, named after the template and the record\'s number' do
      needs_document_python!
      install_template
      get '/cbgp/document/member/m-1/member_alta_sheet'

      expect(last_response.status).to eq(200)
      expect(last_response.content_type).to start_with('application/pdf')
      expect(last_response.headers['Cache-Control']).to include('no-store')
      expect(last_response.headers['Content-Disposition']).to eq('inline; filename="hoja_alta-3173.pdf"')
      expect(pdf_text(last_response.body)).to include('Marija', 'Ćužić', 'FIELDS=False')
    end

    it 'says the template is not available, naming the file, when it was not copied to the server' do
      get '/cbgp/document/member/m-1/member_alta_sheet'

      expect(last_response.status).to eq(404)
      expect(last_response.body).to include('hoja_alta.pdf')
    end

    it 'answers 404 for a document the form does not offer' do
      get '/cbgp/document/member/m-1/no_such_document'
      expect(last_response.status).to eq(404)
    end

    it 'shows the Print links on the record page, whatever the record\'s state, Alta before Baja' do
      get '/cbgp/dataset/member/m-1'

      expect(last_response.status).to eq(200)
      body = last_response.body
      expect(body).to include('/cbgp/document/member/m-1/member_alta_sheet', 'Alta sheet (for signature)',
                              '/cbgp/document/member/m-1/member_baja_sheet', 'Baja sheet (for signature)')
      expect(body.index('member_alta_sheet')).to be < body.index('member_baja_sheet')
    end

    it 'shows no Print panel on a form that offers no documents' do
      allow_any_instance_of(CBGP::DatabasesApp).to receive(:get_record_form).and_return('publication')
      publication = CBGP::Dataset.new(type: 'publication')
      publication.record_key = 'p-1'
      allow(CBGP::Dataset).to receive(:load_from_record_key).and_return(publication)
      get '/cbgp/dataset/publication/p-1'

      expect(last_response.status).to eq(200)
      expect(last_response.body).not_to include('/cbgp/document/')
    end

    it 'lists the documents and the state of each template on the check page' do
      get '/cbgp/documents'

      expect(last_response.status).to eq(200)
      expect(last_response.body).to include('Alta sheet (for signature)', 'hoja_alta.pdf',
                                            'Baja sheet (for signature)', 'hoja_baja.pdf',
                                            'The template is not on this server')
    end

    it 'names the boxes that match no field on the check page' do
      needs_document_python!
      install_template
      get '/cbgp/documents'

      expect(last_response.body).to include('member_no_such_field', 'member_gender=no_such_answer')
    end

    it 'says so on the check page when the server has no templates folder' do
      stub_const('DOCUMENT_TEMPLATES_DIR', '')
      get '/cbgp/documents'

      expect(last_response.body).to include('DOCUMENT_TEMPLATES_DIR')
    end

    it 'links the check page from the dashboard' do
      get '/cbgp/dashboard'
      expect(last_response.body).to include('href="/cbgp/documents"')
    end
  end

  context 'when signed in as a user' do
    before { sign_in('test-user') }

    it 'is refused the documents and the check page' do
      install_template
      get '/cbgp/document/member/m-1/member_alta_sheet'
      expect(last_response.status).to eq(403)
      get '/cbgp/documents'
      expect(last_response.status).to eq(403)
    end
  end

  it 'asks for a login first' do
    get '/cbgp/document/member/m-1/member_alta_sheet'
    expect(last_response.status).to eq(401)
  end
end
