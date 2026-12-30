# frozen_string_literal: true

require 'date'
require 'json'
require 'open3'

# Generic printable documents: the ontology can declare, via
# local:has-documents, that a form offers a document to print from any of its
# records - for example a sheet to be signed on paper. Nothing here knows
# about any particular document: the ontology gives each one a label (the
# button text) and a template FILE NAME (local:document-template); the
# deployment gives the folder the templates live in (DOCUMENT_TEMPLATES_DIR);
# the template itself decides what is printed where.
#
# A template is a PDF with form boxes (made in LibreOffice, see the
# CBGP-Paper-Forms repository). Each box is named after what goes in it:
#   member_name                  a field: its value, shown as everywhere else
#                                (an answer by its label), dates as dd/mm/yyyy
#   member_gender=female         a tick box: ticked when the record has that answer
#   doc_date                     the day the document is printed
# Answer labels are in the TEMPLATE's language (the PDF's own /Lang), not the
# language of whoever prints it: a Spanish sheet gets Spanish labels. A box
# whose name matches nothing prints empty, and the check page lists it.
#
# The filling itself is lib/fill_pdf.py (pypdf + reportlab): it draws the
# values onto the page and removes the boxes, so the printed values cannot be
# edited afterwards (to correct one, correct the record and print again).
# Nothing is stored: the PDF goes straight to the browser.
#
# A document is always offered on its form's records, whatever their state:
# printing is a human decision.
module CBGP
  module Documents
    Document = Struct.new(:id, :label, :template, keyword_init: true)

    # The template file is not in DOCUMENT_TEMPLATES_DIR (or that is unset).
    class TemplateMissing < StandardError
      attr_reader :file

      def initialize(file)
        @file = file
        super("template not available: #{file}")
      end
    end

    # The template could not be read or filled (not a PDF with form boxes,
    # Python or its libraries missing, ...): a failure of the system.
    class FillError < StandardError; end

    SCRIPT = File.expand_path('fill_pdf.py', __dir__)
    # A template is named by its file name alone: never a path, so the
    # ontology can never point outside the templates folder.
    SAFE_FILE_NAME = /\A[\w\-][\w.\-]*\.pdf\z/i
    LANGUAGES = %w[en es].freeze

    @cache = {}

    def self.clear_cache!
      @cache.clear
    end

    # @return [Array<Document>] the documents +form+ offers, sorted by label
    #   (a stable order for the Print links); [] if none, or if the
    #   declaration cannot be read (failing open: a mistake in the ontology
    #   must never stop a record from opening)
    def self.for_form(form, language: current_language)
      @cache[[form.to_s, language.to_s]] ||= get_form_documents_query(form_class: form, language: language).map do |row|
        id = row[:d].to_s.split('#').last
        label = (row[:label] || row[:label_en] || id).to_s
        Document.new(id: id, label: label, template: row[:template].to_s.strip)
      end.sort_by { |d| [d.label.downcase, d.id] }
    rescue StandardError => e
      warn "[DOCUMENTS] documents of #{form.inspect} not read: #{e.class}: #{e.message}"
      []
    end

    def self.find(form:, id:)
      for_form(form).find { |d| d.id == id.to_s }
    end

    # Every [form, Document] pair the ontology declares, for the check page.
    def self.all
      get_all_documents_query.map { |row| row[:form].to_s.split('#').last }.uniq.sort.flat_map do |form|
        for_form(form).map { |d| [form, d] }
      end
    end

    def self.templates_dir
      DOCUMENT_TEMPLATES_DIR.to_s
    end

    # The template's full path, or nil when the folder is unset, the name is
    # not a plain .pdf file name, or the file is not there.
    def self.template_path(document)
      return nil if templates_dir.empty? || !document.template.match?(SAFE_FILE_NAME)

      path = File.join(templates_dir, document.template)
      File.file?(path) ? path : nil
    end

    # The template's boxes and language, read from the PDF itself.
    # @return [Hash] { language: 'es' or nil, boxes: [{ name:, type: 'text'|'check' }] }
    def self.template_info(path)
      info = JSON.parse(run_python('boxes', path).dup.force_encoding(Encoding::UTF_8))
      { language: info['language'].to_s.downcase[/\A[a-z]{2,3}/],
        boxes: Array(info['boxes']).map { |b| { name: b['name'].to_s, type: b['type'].to_s } } }
    rescue JSON::ParserError => e
      raise FillError, "unexpected answer from fill_pdf.py: #{e.message}"
    end

    # The filled PDF for one record.
    # @return [Array(String, String)] the PDF bytes and a file name for it
    # @raise [TemplateMissing] when the template is not on this server
    # @raise [FillError] when it cannot be read or filled
    def self.render(dataset:, form:, document:)
      path = template_path(document) or raise TemplateMissing, document.template

      info = template_info(path)
      language = LANGUAGES.include?(info[:language]) ? info[:language] : current_language
      values = values_for(dataset, info[:boxes], language)
      [run_python('fill', path, stdin: JSON.generate(values: values)), file_name(document, dataset, form)]
    end

    # What goes in each box: text for a text box, true for a tick box that is
    # ticked. A box that matches nothing is left out (it prints empty).
    def self.values_for(dataset, boxes, language)
      boxes.each_with_object({}) do |box, values|
        value = box_value(dataset, box, language)
        values[box[:name]] = value unless value.nil?
      end
    end

    def self.box_value(dataset, box, language)
      name = box[:name]
      return Date.today.strftime('%d/%m/%Y') if name == 'doc_date' && box[:type] == 'text'

      field_name, answer = name.split('=', 2)
      field = record_field(dataset, field_name)
      return nil unless field

      stored = Array(dataset.public_send(field[:method])).reject { |v| blank_field_value?(v) }
      if box[:type] == 'check'
        answer && stored.any? { |v| v.to_s.split('#').last == answer }
      elsif answer.nil?
        stored.empty? ? nil : stored.map { |v| shown_value(field, v, language) }.join(', ')
      end
    end

    # A stored value as people read it, in +language+.
    def self.shown_value(field, value, language)
      return format_date(value) if field[:class] == 'date'
      return format_currency(value, language: language) if field[:class] == 'currency'
      return value.to_s unless controlled_vocabulary_field?(field)

      cached_label_for_id(id: value.to_s.split('#').last, language: language) || value.to_s
    end

    def self.format_date(value)
      Date.iso8601(value.to_s.strip[0, 10]).strftime('%d/%m/%Y')
    rescue ArgumentError, TypeError
      value.to_s
    end

    def self.record_field(dataset, questionclass)
      dataset.fields.find { |f| f[:questionclass] == questionclass && f[:method] }
    end

    # The template's name, plus the record's number where its form numbers
    # one automatically (e.g. hoja_alta-3173.pdf), so saved copies are easy
    # to tell apart.
    def self.file_name(document, dataset, form)
      base = File.basename(document.template, '.*')
      number = CBGP::Dataset.form_numbered_fields(form: form).filter_map do |questionclass|
        field = record_field(dataset, questionclass)
        value = field && Array(dataset.public_send(field[:method])).first
        blank_field_value?(value) ? nil : value.to_s
      end.first
      "#{[base, number].compact.join('-').gsub(/[^\w.\-]/, '_')}.pdf"
    end

    # Checks one document's template for the check page.
    # @return [Hash] status: :dir_unset | :missing | :unreadable | :unknown | :ok,
    #   count: number of boxes, unknown: names of boxes that match nothing
    def self.check(form:, document:)
      return { status: :dir_unset } if templates_dir.empty?

      path = template_path(document)
      return { status: :missing } unless path

      boxes = template_info(path)[:boxes]
      unknown = boxes.reject { |box| known_box?(form, box) }.map { |box| box[:name] }
      { status: unknown.empty? ? :ok : :unknown, count: boxes.size, unknown: unknown }
    rescue FillError => e
      warn "[DOCUMENTS] template #{document.template} not readable: #{e.message}"
      { status: :unreadable }
    end

    def self.known_box?(form, box)
      return true if box[:name] == 'doc_date' && box[:type] == 'text'

      field_name, answer = box[:name].split('=', 2)
      field = CBGP::Dataset.fields_for(form).find { |f| f[:questionclass] == field_name && f[:method] }
      return false unless field
      return answer.nil? if box[:type] == 'text'

      # A tick box must name one of THIS field's answers.
      !answer.to_s.empty? && answer_in_block?(answer: answer, block: field[:answers])
    rescue ArgumentError # not a valid name at all
      false
    end

    def self.run_python(command, path, stdin: '')
      out, err, status = Open3.capture3(DOCUMENT_PYTHON, '-I', SCRIPT, command, path,
                                        stdin_data: stdin, binmode: true)
      raise FillError, "fill_pdf.py #{command} failed: #{err.to_s.strip.lines.last.to_s.strip}" unless status.success?

      out
    rescue SystemCallError => e # no such Python
      raise FillError, "could not run #{DOCUMENT_PYTHON}: #{e.message}"
    end
    private_class_method :run_python
  end
end
