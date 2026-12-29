"""Fills a printable-document template (a PDF with form fields) and fixes the values on the page.

Called by lib/documents.rb, never by a person. Two commands:

  fill_pdf.py boxes TEMPLATE   prints JSON: {"language": "es-ES" or null,
                               "boxes": [{"name": ..., "type": "text" | "check"}, ...]}
  fill_pdf.py fill TEMPLATE    reads JSON {"values": {box name: text, or true for a ticked box}} on stdin,
                               writes the filled PDF on stdout

The filled PDF has NO form fields left: each value is drawn onto the page (an embedded Unicode font, so
names such as Ćužić or Dvořák print as written; long text is made smaller to fit, a tall box wraps it) and
the fields are removed, so nothing can be edited afterwards. Signatures go on top, by hand or in a PDF
reader. Nothing is stored: the PDF goes straight back to the caller.

Exit status 2 with a message on stderr when the template cannot be read or filled.
"""
import io
import json
import os
import sys

from pypdf import PdfReader, PdfWriter
from pypdf.generic import NameObject
from reportlab.lib.utils import simpleSplit
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

FONT = "DocSans"
FONT_FILES = [  # the first that exists; DejaVu Sans is in the Docker image already (fonts-dejavu-core)
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
]
MAX_SIZE = 10.0    # points
MIN_SIZE = 5.0
TALL_BOX = 30.0    # a box taller than this (points) holds several lines


def fail(message):
    sys.stderr.write(message + "\n")
    sys.exit(2)


def widget_info(annot):
    """(name, 'text' | 'check' | None, rect) of a widget annotation; the name and type may sit on its parent."""
    if annot.get("/Subtype") != "/Widget":
        return None, None, None
    node, name, ftype = annot, None, None
    while node is not None and (name is None or ftype is None):
        name = name if name is not None else node.get("/T")
        ftype = ftype if ftype is not None else node.get("/FT")
        parent = node.get("/Parent")
        node = parent.get_object() if parent is not None else None
    kind = {"/Tx": "text", "/Btn": "check"}.get(ftype)
    xs = sorted(float(v) for v in annot["/Rect"][0::2])
    ys = sorted(float(v) for v in annot["/Rect"][1::2])
    return (str(name) if name is not None else None), kind, (xs[0], ys[0], xs[1], ys[1])


def widgets(page):
    for ref in page.get("/Annots", None) or []:
        name, kind, rect = widget_info(ref.get_object())
        if name and kind:
            yield name, kind, rect


def language(reader):
    lang = reader.trailer["/Root"].get("/Lang")
    return str(lang) if lang else None


def boxes(path):
    reader = PdfReader(path)
    seen, out = set(), []
    for page in reader.pages:
        for name, kind, _rect in widgets(page):
            if name not in seen:
                seen.add(name)
                out.append({"name": name, "type": kind})
    return {"language": language(reader), "boxes": out}


def register_font():
    for path in FONT_FILES:
        if os.path.exists(path):
            pdfmetrics.registerFont(TTFont(FONT, path))
            return
    fail("no font found for the document text (looked for: " + ", ".join(FONT_FILES) + ")")


def draw_text(c, value, rect):
    x0, y0, x1, y1 = rect
    width, height = x1 - x0 - 4, y1 - y0
    if height > TALL_BOX:
        size = MAX_SIZE - 0.5
        lines = simpleSplit(value, FONT, size, width)
        while size > MIN_SIZE and len(lines) * size * 1.2 > height - 4:
            size -= 0.5
            lines = simpleSplit(value, FONT, size, width)
        c.setFont(FONT, size)
        y = y1 - 2 - size
        for line in lines:
            if y < y0:
                break
            c.drawString(x0 + 2, y, line)
            y -= size * 1.2
    else:
        size = min(MAX_SIZE, height * 0.62)
        while size > MIN_SIZE and pdfmetrics.stringWidth(value, FONT, size) > width:
            size -= 0.25
        c.setFont(FONT, size)
        c.drawString(x0 + 2, y0 + (height - size) / 2 + size * 0.18, value)


def draw_tick(c, rect):
    x0, y0, x1, y1 = rect
    c.setLineWidth(1.2)
    c.line(x0 + 2, y0 + 2, x1 - 2, y1 - 2)
    c.line(x0 + 2, y1 - 2, x1 - 2, y0 + 2)


def fill(path, values):
    register_font()
    reader = PdfReader(path)
    writer = PdfWriter()
    for source in reader.pages:
        page = writer.add_page(source)  # merge on the writer's copy: newer pypdf refuses a reader's page
        buf = io.BytesIO()
        c = canvas.Canvas(buf, pagesize=(float(page.mediabox.width), float(page.mediabox.height)))
        for name, kind, rect in widgets(page):
            value = values.get(name)
            if kind == "check" and value is True:
                draw_tick(c, rect)
            elif kind == "text" and isinstance(value, str) and value.strip():
                draw_text(c, value.replace("\r", " ").replace("\n", " ") if rect[3] - rect[1] <= TALL_BOX else value, rect)
        c.save()
        buf.seek(0)
        page.merge_page(PdfReader(buf).pages[0])
        if "/Annots" in page:
            del page[NameObject("/Annots")]
    lang = reader.trailer["/Root"].get("/Lang")
    if lang:
        writer._root_object[NameObject("/Lang")] = lang
    out = io.BytesIO()
    writer.write(out)
    return out.getvalue()


def main(argv):
    if len(argv) != 3 or argv[1] not in ("boxes", "fill"):
        fail("usage: fill_pdf.py boxes|fill TEMPLATE")
    command, path = argv[1], argv[2]
    try:
        if command == "boxes":
            sys.stdout.write(json.dumps(boxes(path), ensure_ascii=False))
        else:
            request = json.loads(sys.stdin.buffer.read().decode("utf-8"))
            sys.stdout.buffer.write(fill(path, request.get("values", {})))
    except SystemExit:
        raise
    except Exception as exc:  # any unreadable or odd template: a message for the caller, never a traceback
        fail(f"{type(exc).__name__}: {exc}")


if __name__ == "__main__":
    main(sys.argv)
