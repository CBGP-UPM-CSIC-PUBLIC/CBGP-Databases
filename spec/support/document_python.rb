# frozen_string_literal: true

# Specs that run lib/fill_pdf.py need a Python with pypdf and reportlab (the
# Docker image and CI have them as Debian packages; on a laptop, point
# DOCUMENT_PYTHON at a virtualenv). Without one they are skipped locally, but
# on CI a missing Python is a failure, so they can never be skipped unseen.
module DocumentPython
  def self.available?
    return @available unless @available.nil?

    @available = system(DOCUMENT_PYTHON, '-c', 'import pypdf, reportlab', out: File::NULL, err: File::NULL) || false
  end

  def needs_document_python!
    return if DocumentPython.available?
    raise "#{DOCUMENT_PYTHON} lacks pypdf/reportlab, which CI must install" if ENV['CI']

    skip "#{DOCUMENT_PYTHON} lacks pypdf/reportlab (set DOCUMENT_PYTHON to a Python that has them)"
  end

  # The text of a PDF, read back with pypdf.
  def pdf_text(pdf)
    out, status = Open3.capture2(DOCUMENT_PYTHON, '-I', '-c',
                                 'import sys, io; from pypdf import PdfReader; ' \
                                 'r = PdfReader(io.BytesIO(sys.stdin.buffer.read())); ' \
                                 'sys.stdout.buffer.write("\n".join(p.extract_text() for p in r.pages).encode()); ' \
                                 'sys.stdout.buffer.write(("\nFIELDS=%s" % bool(r.get_fields())).encode())',
                                 stdin_data: pdf, binmode: true)
    raise 'could not read the PDF back' unless status.success?

    out.force_encoding(Encoding::UTF_8)
  end
end
