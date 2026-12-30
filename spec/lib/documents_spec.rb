# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'
require_relative '../support/document_python'

# Covers the generic printable documents (lib/documents.rb + lib/fill_pdf.py):
# which documents a form offers, where a template is looked for, what goes
# in each box, and that the printed values are fixed on the page. The only
# ontology-specific part is the real member_alta_sheet / member_baja_sheet
# declarations; the
# fixture template (spec/fixtures/documents/ficha_prueba.pdf, invented, made
# in LibreOffice) has boxes for member fields, two of them deliberately wrong.
RSpec.describe CBGP::Documents do
  include DocumentPython

  def fixture
    File.expand_path('../fixtures/documents/ficha_prueba.pdf', __dir__)
  end

  def member(**values)
    ds = CBGP::Dataset.new(type: 'member')
    ds.record_key = 'm-1'
    values.each { |method, value| ds.public_send("#{method}=", value) }
    ds
  end

  def with_templates(files = {})
    Dir.mktmpdir do |dir|
      files.each { |name, source| FileUtils.cp(source, File.join(dir, name)) }
      stub_const('DOCUMENT_TEMPLATES_DIR', dir)
      yield dir
    end
  end

  let(:sheet) { CBGP::Documents::Document.new(id: 'member_alta_sheet', label: 'x', template: 'hoja_alta.pdf') }

  before { described_class.clear_cache! }

  describe '.for_form' do
    it 'reads the member form\'s Alta and Baja sheets from the ontology, labelled in the current language, in label order' do
      english = described_class.for_form('member', language: 'en')
      spanish = described_class.for_form('member', language: 'es')

      expect(english.map(&:id)).to eq(%w[member_alta_sheet member_baja_sheet])
      expect(english.map(&:template)).to eq(%w[hoja_alta.pdf hoja_baja.pdf])
      expect(english.map(&:label)).to eq(['Alta sheet (for signature)', 'Baja sheet (for signature)'])
      expect(spanish.map(&:label)).to eq(['Hoja de alta (para firmar)', 'Hoja de baja (para firmar)'])
      expect(english.first.label).to eq('Alta sheet (for signature)')
      expect(spanish.first.label).to eq('Hoja de alta (para firmar)')
    end

    it 'is empty for a form that offers none, and for a name the ontology does not know' do
      expect(described_class.for_form('publication')).to eq([])
      expect(described_class.for_form('no_such_form')).to eq([])
      expect(described_class.for_form('bad name; DROP')).to eq([])
    end
  end

  describe '.template_path' do
    it 'is nil when no templates folder is configured' do
      stub_const('DOCUMENT_TEMPLATES_DIR', '')
      expect(described_class.template_path(sheet)).to be_nil
    end

    it 'finds the file in the templates folder' do
      with_templates('hoja_alta.pdf' => fixture) do |dir|
        expect(described_class.template_path(sheet)).to eq(File.join(dir, 'hoja_alta.pdf'))
      end
    end

    it 'is nil when the file is not there' do
      with_templates { expect(described_class.template_path(sheet)).to be_nil }
    end

    it 'accepts a plain .pdf file name only, never a path' do
      with_templates('hoja_alta.pdf' => fixture) do
        ['../hoja_alta.pdf', 'sub/hoja_alta.pdf', '/etc/passwd', 'hoja_alta.odt', '.pdf', ''].each do |name|
          document = CBGP::Documents::Document.new(id: 'd', label: 'd', template: name)
          expect(described_class.template_path(document)).to be_nil, name
        end
      end
    end
  end

  describe '.values_for' do
    let(:boxes) do
      [{ name: 'member_name', type: 'text' }, { name: 'member_start_date', type: 'text' },
       { name: 'member_nationality', type: 'text' }, { name: 'member_gender=female', type: 'check' },
       { name: 'member_gender=male', type: 'check' }, { name: 'doc_date', type: 'text' },
       { name: 'member_no_such_field', type: 'text' }, { name: 'member_surnames', type: 'text' }]
    end
    let(:entry) { member(name: 'Zofia', start_date: '2027-02-01', nationality: 'poland', gender: 'female') }

    it 'gives each box its field\'s value, dates as dd/mm/yyyy and answers by their label' do
      values = described_class.values_for(entry, boxes, 'es')

      expect(values['member_name']).to eq('Zofia')
      expect(values['member_start_date']).to eq('01/02/2027')
      expect(values['member_nationality']).to eq('Polonia')
      expect(values['doc_date']).to eq(Date.today.strftime('%d/%m/%Y'))
    end

    it 'gives answer labels in the language asked for (the template\'s), not the interface\'s' do
      expect(described_class.values_for(entry, boxes, 'en')['member_nationality']).to eq('Poland')
    end

    it 'ticks a field=answer box only when the record has that answer' do
      values = described_class.values_for(entry, boxes, 'es')

      expect(values['member_gender=female']).to be(true)
      expect(values['member_gender=male']).to be(false)
    end

    it 'leaves out a box that matches no field, and a blank field' do
      values = described_class.values_for(entry, boxes, 'es')

      expect(values).not_to have_key('member_no_such_field')
      expect(values).not_to have_key('member_surnames')
    end

    it 'does not tick a box whose name has no answer part, nor fill a text box named field=answer' do
      odd = [{ name: 'member_gender', type: 'check' }, { name: 'member_gender=female', type: 'text' }]
      values = described_class.values_for(entry, odd, 'es')

      expect(values['member_gender']).to be_falsey
      expect(values['member_gender=female']).to be_nil
    end
  end

  describe '.file_name' do
    it 'is the template name plus the record\'s automatic number, when it has one' do
      expect(described_class.file_name(sheet, member(cbgp_id: '3173'), 'member')).to eq('hoja_alta-3173.pdf')
    end

    it 'is the template name alone when the record has no number yet' do
      expect(described_class.file_name(sheet, member, 'member')).to eq('hoja_alta.pdf')
    end

    it 'cannot be made to carry odd characters into the download header' do
      expect(described_class.file_name(sheet, member(cbgp_id: "31\"73\r\n"), 'member')).to match(/\Ahoja_alta-[\w.\-]+\.pdf\z/)
    end
  end

  describe '.render' do
    it 'raises TemplateMissing, naming the file, when the template is not on this server' do
      with_templates do
        expect { described_class.render(dataset: member, form: 'member', document: sheet) }
          .to raise_error(CBGP::Documents::TemplateMissing) { |e| expect(e.file).to eq('hoja_alta.pdf') }
      end
    end

    it 'fills the template and fixes the values on the page: no form fields are left' do
      needs_document_python!
      with_templates('hoja_alta.pdf' => fixture) do
        entry = member(name: 'Marija', surname: 'Ćužić Dvořák', start_date: '2027-02-01', nationality: 'poland',
                       gender: 'female', cbgp_id: '3173')
        pdf, name = described_class.render(dataset: entry, form: 'member', document: sheet)
        text = pdf_text(pdf)

        expect(pdf).to start_with('%PDF')
        expect(name).to eq('hoja_alta-3173.pdf')
        expect(text).to include('Marija', 'Ćužić Dvořák', '01/02/2027', 'Polonia')
        expect(text).to include('FIELDS=False')
      end
    end

    it 'wraps a long text in a tall box' do
      needs_document_python!
      with_templates('hoja_alta.pdf' => fixture) do
        long = 'Financiación inventada para la prueba, con un texto largo que necesita varias líneas ' * 3
        pdf, = described_class.render(dataset: member(funding_comments: long.strip), form: 'member', document: sheet)

        expect(pdf_text(pdf)).to include('Financiación inventada')
      end
    end

    it 'reports an unreadable template as a FillError, not a crash' do
      needs_document_python!
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, 'hoja_alta.pdf'), 'not a pdf')
        stub_const('DOCUMENT_TEMPLATES_DIR', dir)
        expect { described_class.render(dataset: member, form: 'member', document: sheet) }
          .to raise_error(CBGP::Documents::FillError)
      end
    end
  end

  describe '.check' do
    it 'says when no templates folder is configured, or the template is missing' do
      stub_const('DOCUMENT_TEMPLATES_DIR', '')
      expect(described_class.check(form: 'member', document: sheet)[:status]).to eq(:dir_unset)
      with_templates { expect(described_class.check(form: 'member', document: sheet)[:status]).to eq(:missing) }
    end

    it 'lists the boxes that match no field or no answer of the form' do
      needs_document_python!
      with_templates('hoja_alta.pdf' => fixture) do
        result = described_class.check(form: 'member', document: sheet)

        expect(result[:status]).to eq(:unknown)
        expect(result[:count]).to eq(10)
        expect(result[:unknown]).to contain_exactly('member_no_such_field', 'member_gender=no_such_answer')
      end
    end

    # The real templates live in the private CBGP-Paper-Forms repository, so
    # these run only where it is checked out next to this one (not on CI).
    { 'hoja_alta.pdf' => ['member_alta_sheet', 15], 'hoja_baja.pdf' => ['member_baja_sheet', 10] }
      .each do |file, (id, boxes)|
        it "finds the real #{file} boxes all recognised" do
          needs_document_python!
          real = File.expand_path("../../../CBGP-Paper-Forms/#{file}", __dir__)
          skip 'no CBGP-Paper-Forms checkout next to this one' unless File.exist?(real)

          document = CBGP::Documents::Document.new(id: id, label: 'x', template: file)
          with_templates(file => real) do
            expect(described_class.check(form: 'member', document: document)).to include(status: :ok, count: boxes)
          end
        end
      end
  end
end
