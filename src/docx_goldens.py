#!/usr/bin/env python3
"""What python-docx 1.2.0 does, for units/fpc/WordX.

Writes units/fpc/WordX/word_goldens.inc: scripts of operations on documents
with the result of each one. test_WordX.pas does the same with WordX. At the
end of a script stand the parts of the saved file with their MD5 sums.

Run: python3 src/docx_goldens.py (needs python-docx, lxml and pillow)
With the number of a script and a folder it writes the parts of that one:
     python3 src/docx_goldens.py 12 /tmp/parts
"""
import datetime as dt
import hashlib
import io
import random
import struct
import sys
import types
import warnings
import zipfile
from pathlib import Path

import docx
import docx.comments
import docx.opc.parts.coreprops
from docx.drawing import Drawing
from docx.enum import dml, section, style, table, text
from docx.oxml import parse_xml
from docx.oxml.ns import nsdecls
from docx.shared import Emu, RGBColor
from docx.table import Table, _Cell
from docx.text.hyperlink import Hyperlink
from docx.text.pagebreak import RenderedPageBreak
from docx.text.paragraph import Paragraph
from docx.text.run import Run
from lxml import etree
from PIL import Image

from pascal_literals import pas

OUT = Path(__file__).resolve().parents[1] / \
    "units/fpc/WordX/word_goldens.inc"
warnings.simplefilter("ignore")  # styles asked for by their id


class FixedClock(dt.datetime):
    @classmethod
    def now(cls, tz=None):
        return cls(2026, 12, 27, 12, 34, 56, tzinfo=tz)


CLOCK = types.SimpleNamespace(datetime=FixedClock, timezone=dt.timezone)
docx.comments.dt = CLOCK
docx.opc.parts.coreprops.dt = CLOCK

# ---- the enumerations, in the order of those in WordX.pas ----


def members(enum, names):
    return [None] + [getattr(enum, n) for n in names.split()]


ALIGN = members(text.WD_PARAGRAPH_ALIGNMENT,
                "LEFT CENTER RIGHT JUSTIFY DISTRIBUTE JUSTIFY_MED JUSTIFY_HI "
                "JUSTIFY_LOW THAI_JUSTIFY")
TABLE_ALIGN = members(table.WD_TABLE_ALIGNMENT, "LEFT CENTER RIGHT")
RULE = members(text.WD_LINE_SPACING,
               "SINGLE ONE_POINT_FIVE DOUBLE AT_LEAST EXACTLY MULTIPLE")
UNDERLINE = members(text.WD_UNDERLINE,
                    "NONE SINGLE WORDS DOUBLE DOTTED THICK DASH DOT_DASH "
                    "DOT_DOT_DASH WAVY DOTTED_HEAVY DASH_HEAVY DOT_DASH_HEAVY "
                    "DOT_DOT_DASH_HEAVY WAVY_HEAVY DASH_LONG WAVY_DOUBLE "
                    "DASH_LONG_HEAVY")
HIGHLIGHT = members(text.WD_COLOR_INDEX,
                    "AUTO BLACK BLUE BRIGHT_GREEN DARK_BLUE DARK_RED "
                    "DARK_YELLOW GRAY_25 GRAY_50 GREEN PINK RED TEAL TURQUOISE "
                    "VIOLET WHITE YELLOW")
THEME = members(dml.MSO_THEME_COLOR_INDEX,
                "ACCENT_1 ACCENT_2 ACCENT_3 ACCENT_4 ACCENT_5 ACCENT_6 "
                "BACKGROUND_1 BACKGROUND_2 DARK_1 DARK_2 FOLLOWED_HYPERLINK "
                "HYPERLINK LIGHT_1 LIGHT_2 TEXT_1 TEXT_2")
COLOR = members(dml.MSO_COLOR_TYPE, "RGB THEME AUTO")
TAB = members(text.WD_TAB_ALIGNMENT,
              "LEFT CENTER RIGHT DECIMAL BAR LIST CLEAR END NUM START")[1:]
LEADER = members(text.WD_TAB_LEADER,
                 "SPACES DOTS DASHES LINES HEAVY MIDDLE_DOT")[1:]
BREAK = members(text.WD_BREAK_TYPE,
                "LINE PAGE COLUMN LINE_CLEAR_LEFT LINE_CLEAR_RIGHT "
                "LINE_CLEAR_ALL")[1:]
ORIENT = members(section.WD_ORIENTATION, "PORTRAIT LANDSCAPE")[1:]
START = members(section.WD_SECTION_START,
                "CONTINUOUS NEW_COLUMN NEW_PAGE EVEN_PAGE ODD_PAGE")[1:]
VALIGN = members(table.WD_CELL_VERTICAL_ALIGNMENT, "TOP CENTER BOTTOM BOTH")
HEIGHT = members(table.WD_ROW_HEIGHT_RULE, "AUTO AT_LEAST EXACTLY")
DIRECTION = members(table.WD_TABLE_DIRECTION, "LTR RTL")
KIND = members(style.WD_STYLE_TYPE, "PARAGRAPH CHARACTER TABLE LIST")[1:]

FONT = {n: "flag" for n in (
    "bold italic all_caps small_caps strike double_strike outline shadow "
    "emboss imprint no_proof snap_to_grid hidden web_hidden rtl "
    "complex_script cs_bold cs_italic spec_vanish math subscript "
    "superscript").split()}
FONT.update(name="text", size="len", underline=UNDERLINE,
            highlight_color=HIGHLIGHT)
PARFMT = {n: "flag" for n in (
    "keep_with_next keep_together page_break_before widow_control").split()}
PARFMT.update({n: "len" for n in (
    "left_indent right_indent first_line_indent space_before "
    "space_after").split()})
PARFMT.update(alignment=ALIGN, line_spacing="float", line_height="len",
              line_spacing_rule=RULE)
PROPS = {
    "font": FONT,
    "color": {"rgb": "rgb", "theme_color": THEME, "type": COLOR},
    "format": PARFMT,
    "run": {"text": "text", "bold": "flag", "italic": "flag",
            "underline": UNDERLINE, "style": "style"},
    "para": {"text": "text", "alignment": ALIGN, "style": "style"},
    "table": {"alignment": TABLE_ALIGN, "autofit": "bool",
              "table_direction": DIRECTION, "style": "style"},
    "cell": {"text": "text", "vertical_alignment": VALIGN, "width": "len",
             "grid_span": "int"},
    "row": {"height": "len", "height_rule": HEIGHT,
            "grid_cols_before": "int", "grid_cols_after": "int"},
    "column": {"width": "len"},
    "section": dict({n: "len" for n in (
        "page_width page_height top_margin right_margin bottom_margin "
        "left_margin header_distance footer_distance gutter").split()},
        orientation=ORIENT, start_type=START,
        different_first_page_header_footer="bool"),
    "header": {"is_linked_to_previous": "bool"},
    "style": {"name": "text", "style_id": "text", "base_style": "style",
              "next_paragraph_style": "style", "hidden": "bool",
              "unhide_when_used": "bool", "quick_style": "bool",
              "locked": "bool", "priority": "int", "type": KIND,
              "builtin": "bool"},
    "latent": {"name": "text", "hidden": "flag", "locked": "flag",
               "quick_style": "flag", "unhide_when_used": "flag",
               "priority": "int"},
    "latents": {"default_to_hidden": "bool", "default_to_locked": "bool",
                "default_to_quick_style": "bool",
                "default_to_unhide_when_used": "bool",
                "default_priority": "int", "load_count": "int"},
    "tab": {"position": "len", "alignment": TAB, "leader": LEADER},
    "shape": {"width": "len", "height": "len", "type": "shape"},
    "comment": {"author": "text", "initials": "text", "comment_id": "int",
                "timestamp": "date", "text": "text"},
    "settings": {"odd_and_even_pages_header_footer": "bool"},
    "props": dict({n: "text" for n in (
        "author category comments content_status identifier keywords "
        "language last_modified_by subject title version").split()},
        created="date", last_printed="date", modified="date",
        revision="int"),
    "link": {"address": "text", "fragment": "text", "url": "text",
             "text": "text", "contains_page_break": "bool"},
}
READ_ONLY = {("color", "type"), ("cell", "grid_span"), ("shape", "type"),
             ("row", "grid_cols_before"), ("row", "grid_cols_after"),
             ("style", "type"), ("style", "builtin"), ("latent", "name"),
             ("comment", "comment_id"), ("comment", "timestamp"),
             ("comment", "text")} | {("link", n) for n in PROPS["link"]}
SHAPES = {3: 1, 4: 2, 12: 3, 15: 4}


def esc(s):
    return s.replace("\\", "\\\\").replace("\n", "\\n") \
        .replace("\t", "\\t").replace("\r", "\\r")


# ---- pictures ----

def pictures():
    out = {}

    def save(name, mode, size, fmt, **kw):
        b = io.BytesIO()
        Image.new(mode, size, 1).save(b, fmt, **kw)
        out[name] = b.getvalue()

    save("a.png", "1", (30, 20), "PNG")
    save("b.png", "L", (40, 10), "PNG", dpi=(300, 150))
    save("c.jpg", "L", (16, 8), "JPEG")
    save("d.jpg", "L", (24, 8), "JPEG", dpi=(200, 100))
    save("e.gif", "P", (12, 34), "GIF")
    save("f.bmp", "1", (32, 5), "BMP")
    save("g.bmp", "1", (32, 5), "BMP", dpi=(300, 300))
    save("h.tif", "1", (32, 9), "TIFF")
    save("i.tif", "1", (32, 9), "TIFF", dpi=(150, 75))
    # an Exif header in place of that of JFIF
    tiff = struct.pack("<2sHI", b"II", 42, 8) + struct.pack(
        "<H", 3) + struct.pack("<HHII", 0x11A, 5, 1, 50) + struct.pack(
        "<HHII", 0x11B, 5, 1, 58) + struct.pack(
        "<HHII", 0x128, 3, 1, 3) + struct.pack("<I", 0) + struct.pack(
        "<IIII", 100, 1, 50, 1)
    exif = b"Exif\0\0" + tiff
    jpg = out["c.jpg"]
    end = 4 + struct.unpack(">H", jpg[4:6])[0]
    out["j.jpg"] = jpg[:2] + b"\xff\xe1" + struct.pack(
        ">H", len(exif) + 2) + exif + jpg[end:]
    big = struct.pack(">2sHI", b"MM", 42, 8) + struct.pack(">H", 5)
    for tag, kind, value in ((0x100, 3, 77 << 16), (0x101, 4, 55),
                             (0x11A, 5, 74), (0x11B, 5, 82),
                             (0x128, 3, 2 << 16)):
        big += struct.pack(">HHII", tag, kind, 1, value)
    out["k.tif"] = big + struct.pack(">IIIII", 0, 72, 1, 2540, 10)
    out["bad.png"] = out["a.png"][:20]
    out["bad.jpg"] = b"\xff\xd8\xff\xe0\0\x10JFIF\0\1\1\1\0\1"
    out["none.txt"] = b"no picture at all, only a text"
    out["empty"] = b""
    return out


PICTURES = pictures()

# ---- files of others ----

W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'
RELS = "http://schemas.openxmlformats.org/package/2006/relationships"
KINDS = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
TYPES = "http://schemas.openxmlformats.org/package/2006/content-types"
MAIN = "application/vnd.openxmlformats-officedocument.wordprocessingml." \
    "document.main+xml"


def package(files):
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        for name, data in files:
            z.writestr(zipfile.ZipInfo(name), data)
    return b.getvalue()


def files():
    types_of = '<Types xmlns="%s"><Default Extension="xml" ContentType=' \
        '"application/xml"/><Default Extension="rels" ContentType=' \
        '"application/vnd.openxmlformats-package.relationships+xml"/>' \
        '<Default Extension="PNG" ContentType="image/png"/>' \
        '<Override PartName="/a/doc.xml" ContentType="%s"/></Types>'
    rel = '<Relationship Id="%s" Type="%s/%s" Target="%s"%s/>'
    root = '<?xml version="1.0"?>\n<Relationships xmlns="%s">%s' \
        '</Relationships>'
    top = root % (RELS, rel % ("rId9", KINDS, "officeDocument", "a/doc.xml",
                               ""))
    body = '<w:document %s>\n  <w:body>\n    <w:p>\n      <w:r><w:t ' \
        'xml:space="preserve"> one </w:t></w:r>\n    </w:p>\n  ' \
        '</w:body>\n</w:document>' % W
    more = root % (RELS, (rel % ("rId3", KINDS, "image", "../m/x.PNG", "")) +
                   (rel % ("rId7", KINDS, "hyperlink", "http://a.b/?c&amp;d",
                           ' TargetMode="External"')) +
                   (rel % ("odd", KINDS, "customXml", "/c/item.xml", "")))
    out = {}
    out["bare"] = package([
        ("[Content_Types].xml", types_of % (TYPES, MAIN)),
        ("_rels/.rels", top), ("a/doc.xml", body)])
    out["more"] = package([
        ("[Content_Types].xml", types_of % (TYPES, MAIN)),
        ("_rels/.rels", top), ("a/doc.xml", body),
        ("a/_rels/doc.xml.rels", more), ("m/x.PNG", PICTURES["a.png"]),
        ("c/item.xml", "<x>any</x>"), ("c/lost.xml", "<x>lost</x>")])
    out["sheet"] = package([
        ("[Content_Types].xml", types_of % (TYPES, "application/x-sheet")),
        ("_rels/.rels", top), ("a/doc.xml", body)])
    out["empty"] = package([
        ("[Content_Types].xml", types_of % (TYPES, MAIN)),
        ("_rels/.rels", root % (RELS, ""))])
    out["text"] = b"this is not a zip file"
    return out


FILES = files()

# ---- texts in the format of the file ----

NS = nsdecls("w", "r", "wp", "a", "pic")
BR = "<w:lastRenderedPageBreak/>"


def r(inner):
    return "<w:r>%s</w:r>" % inner


def t(s):
    return "<w:t>%s</w:t>" % s


def cell(width=None, span=None, merge=None, content="<w:p/>"):
    pr = ""
    if width is not None:
        pr += '<w:tcW w:w="%s" w:type="dxa"/>' % width
    if span:
        pr += '<w:gridSpan w:val="%d"/>' % span
    if merge == "":
        pr += "<w:vMerge/>"
    elif merge:
        pr += '<w:vMerge w:val="%s"/>' % merge
    return "<w:tc>%s%s</w:tc>" % ("<w:tcPr>%s</w:tcPr>" % pr if pr else "",
                                  content)


def grid(rows, n):
    return "<w:tbl><w:tblPr/><w:tblGrid>%s</w:tblGrid>%s</w:tbl>" % (
        '<w:gridCol w:w="1000"/>' * n,
        "".join("<w:tr>%s</w:tr>" % x for x in rows))


XML = {
    "breaks": "<w:p>%s</w:p><w:p><w:pPr><w:jc w:val='left'/></w:pPr>%s%s"
    "</w:p><w:p>%s</w:p><w:p>%s</w:p><w:p>%s%s</w:p><w:p/>" % (
        r(BR + t("after")), r("<w:rPr><w:b/></w:rPr>" + t("be") + BR +
                              t("tween") + "<w:tab/>"), r(t("more")),
        r(t("before") + BR),
        r("<w:rPr/>") + '<w:hyperlink w:anchor="here">%s</w:hyperlink>%s' % (
            r(t("li") + BR + t("nk")), r(t("tail"))),
        r(t("a") + BR + t("b")), r(BR + t("c"))),
    "links": '<w:p>%s<w:hyperlink r:id="LINK">%s</w:hyperlink>'
    '<w:hyperlink r:id="LINK" w:anchor="top" w:history="1">%s</w:hyperlink>'
    '<w:hyperlink w:anchor="only"/>%s</w:p>'
    '<w:p><w:hyperlink r:id="rId99">%s</w:hyperlink></w:p>' % (
        r(t("see ")), r(t("this ")) + r(t("page")), r(t("that")),
        r(t(" end")), r(t("lost"))),
    "marks": "<w:p>%s%s</w:p>" % (
        r(t("a") + "<w:br/><w:br w:type='page'/><w:br w:type='textWrapping'/>"
          "<w:cr/><w:noBreakHyphen/><w:ptab w:relativeTo='margin' "
          "w:alignment='left' w:leader='none'/><w:softHyphen/>" + t("b")),
        r("<w:drawing/>" + t("c") + "<w:sym/>" + t("d") + BR + "<w:drawing/>")),
    "merged": grid([
        cell(1000, 2, "restart") + cell(1000),
        cell(1000, 2, "") + cell(500),
        cell(None) + cell(1000) + cell("1000"),
    ], 3),
    "ragged": grid([
        "<w:tblPrEx/><w:trPr><w:gridBefore w:val='1'/><w:gridAfter "
        "w:val='1'/></w:trPr>" + cell(100) + cell(200),
        "<w:trPr><w:gridBefore w:val='1'/></w:trPr>" + cell(100) +
        cell(200) + cell(300),
        cell(100) + cell(200) + cell(300) + cell(400),
    ], 4),
    "nested": grid([
        cell(1000, content=r"<w:p><w:r><w:t>out</w:t></w:r></w:p>" +
             grid([cell(10) + cell(20)], 2) + "<w:p/>") + cell(
                 1000, content="<w:sdt/><w:p/>"),
        cell(1000) + cell(1000)], 2),
    "sections": "<w:p/><w:p><w:pPr><w:sectPr><w:pgSz w:w='100'/></w:sectPr>"
    "</w:pPr></w:p><w:tbl><w:tblPr/><w:tblGrid/></w:tbl><w:p>%s</w:p><w:p>"
    "<w:pPr><w:sectPr><w:titlePg w:val='0'/><w:type w:val='oddPage'/>"
    "</w:sectPr></w:pPr></w:p><w:sdt/><w:p/>" % r(t("x")),
    "looks": "<w:p><w:pPr><w:spacing w:line='240'/><w:ind w:left='1in' "
    "w:right='-12.6' w:firstLine='2cm'/><w:jc w:val='start'/></w:pPr>"
    "<w:r><w:rPr><w:b w:val='false'/><w:i w:val='on'/><w:caps w:val='2'/>"
    "<w:color w:val='auto'/><w:sz w:val='21'/><w:highlight w:val='no'/>"
    "<w:u/><w:vertAlign w:val='baseline'/></w:rPr></w:r>"
    "<w:r><w:rPr><w:sz w:val='11.5pt'/><w:color w:val='xx'/>"
    "<w:u w:val='odd'/></w:rPr></w:r></w:p>",
}


# ---- the machine ----

class Machine:
    def __init__(self):
        self.open()

    def open(self, data=None):
        self.doc = docx.Document(io.BytesIO(data) if data is not None
                                 else None)
        names = "para run table cell row column section header style latent"
        for n in (names + " tab shape comment link font format color "
                  "latents settings props").split():
            setattr(self, n, None)
        self.box = self.doc._body

    def target(self, kind):
        if kind == "settings":
            return self.doc.settings
        if kind == "props":
            return self.doc.core_properties
        if kind == "latents":
            return self.doc.styles.latent_styles
        return getattr(self, kind)

    def read(self, kind, name):
        how = PROPS[kind][name]
        o = self.target(kind)
        if name in ("line_spacing", "line_height"):
            v = o.line_spacing
            if (name == "line_height") != isinstance(v, Emu.__mro__[1]):
                v = None
        else:
            v = getattr(o, name)
        if how == "shape":
            return str(SHAPES.get(getattr(v, "value", v), 0))
        if isinstance(how, list):
            if how is UNDERLINE and isinstance(v, bool):
                v = UNDERLINE[2] if v else UNDERLINE[1]
            return str(how.index(v))
        if how == "text":
            return esc(v or "")
        if v is None:
            return "none"
        if how == "rgb":
            return str(v)
        if how == "style":
            return "style:" + esc(v.name or "")
        if how == "date":
            return v.strftime("%Y-%m-%dT%H:%M:%SZ")
        if how == "float":
            return "%.6f" % v
        if how in ("len", "int"):
            return str(int(v))
        return str(v)

    def write(self, kind, name, s):
        how = PROPS[kind][name]
        o = self.target(kind)
        if name == "style" and s:
            v = s
        elif isinstance(how, list):
            v = how[int(s)]
        elif how == "text":
            v = s
            if s == "" and kind in ("font", "style"):
                v = None
        elif how == "style":
            v = self.doc.styles[s] if s else None
        elif s == "none":
            v = None
        elif how == "rgb":
            v = RGBColor.from_string(s)
        elif how == "len":
            v = Emu(int(s))
        elif how == "int":
            v = int(s)
        elif how == "float":
            v = float(s)
        elif how == "date":
            v = dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ")
        else:
            v = s == "True"
        setattr(o, "line_spacing" if name == "line_height" else name, v)

    # each method is an operation; the result is a text

    def op_set(self, kind, name, s):
        if self.target(kind) is None:
            return "nothing"
        self.write(kind, name, s)
        return self.read(kind, name)

    def op_get(self, kind, *names):
        if self.target(kind) is None:
            return "nothing"
        return " ".join(self.read(kind, n) for n in names)

    def op_load(self, name):
        self.open(FILES[name])

    def op_reopen(self):
        self.open(self.save())

    def op_xml(self, name):
        body = self.doc._body._element
        link = ""
        if "LINK" in XML[name]:
            link = self.doc.part.relate_to(
                "http://a.b/c?d=1&e", KINDS + "/hyperlink", True)
        top = parse_xml("<w:body %s>%s</w:body>" % (
            NS, XML[name].replace("LINK", link)))
        for e in list(body):
            if not e.tag.endswith("}sectPr"):
                body.remove(e)
        for e in reversed(list(top)):
            body.insert(0, e)

    def op_box(self, name):
        self.box = self.doc._body if name == "body" else getattr(self, name)

    def op_para(self, s, st):
        self.para = self.box.add_paragraph(s, st or None)

    def op_before(self, s, st):
        self.para = self.para.insert_paragraph_before(s or None, st or None)

    def op_heading(self, s, level):
        self.para = self.doc.add_heading(s, int(level))

    def op_pagebreak(self):
        self.para = self.doc.add_page_break()

    def op_run(self, s, st):
        self.run = self.para.add_run(s or None, st or None)

    def op_addtext(self, s):
        self.run.add_text(s)

    def op_addtab(self):
        self.run.add_tab()

    def op_break(self, kind):
        self.run.add_break(BREAK[int(kind)])

    def op_clear(self, kind):
        if kind == "body":
            self.doc._body.clear_content()
        else:
            getattr(self, kind).clear()

    def op_picture(self, name, w, h):
        self.shape = self.run.add_picture(
            io.BytesIO(PICTURES[name]), Emu(int(w)) if w != "0" else None,
            Emu(int(h)) if h != "0" else None)
        return "%d %d" % (self.shape.width, self.shape.height)

    def op_table(self, rows, cols, st):
        self.table = self.doc.add_table(int(rows), int(cols), st or None)

    def op_boxtable(self, rows, cols, width):
        if isinstance(self.box, _Cell):
            self.table = self.box.add_table(int(rows), int(cols))
        else:
            self.table = self.box.add_table(int(rows), int(cols),
                                            Emu(int(width)))

    def op_pick(self, kind, i):
        i = int(i)
        if kind in ("para", "table"):
            seq = getattr(self.box, kind + "s" if kind == "table"
                          else "paragraphs")
        elif kind == "run":
            seq = self.para.runs
        elif kind == "linkrun":
            seq, kind = self.link.runs, "run"
        elif kind == "link":
            seq = self.para.hyperlinks
        elif kind in ("row", "column"):
            seq = getattr(self.table, kind + "s")
        elif kind == "section":
            seq = self.doc.sections
        elif kind == "shape":
            seq = self.doc.inline_shapes
        elif kind == "comment":
            seq = list(self.doc.comments)
        elif kind == "tab":
            seq = self.format.tab_stops
        elif kind == "stylecell":
            seq = None
        if i >= len(seq):
            return "none"
        setattr(self, kind, seq[i])
        return str(len(seq))

    def op_look(self, kind, of):
        o = getattr(self, of)
        if kind == "color":
            self.color = o.font.color
        else:
            setattr(self, kind, getattr(
                o, "font" if kind == "font" else "paragraph_format"))

    def op_cell(self, i, j):
        self.cell = self.table.cell(int(i), int(j))
        return esc(self.cell.text)

    def op_merge(self, a, b, c, d):
        self.cell = self.table.cell(int(a), int(b)).merge(
            self.table.cell(int(c), int(d)))

    def cells(self, seq):
        every = self.table._tbl.xpath(".//w:tc")
        return " ".join(str(every.index(c._tc)) for c in seq)

    def op_cells(self, kind, i):
        if kind == "row":
            return self.cells(self.table.row_cells(int(i)))
        if kind == "column":
            return self.cells(self.table.column_cells(int(i)))
        return self.cells(self.table.rows[int(i)].cells)

    def op_addrow(self):
        self.row = self.table.add_row()
        return str(self.row._index)

    def op_addcolumn(self, w):
        self.column = self.table.add_column(Emu(int(w)))
        return str(self.column._index)

    def op_section(self, start):
        self.section = self.doc.add_section(START[int(start)])

    def op_header(self, i):
        self.header = getattr(self.section, [
            "header", "footer", "first_page_header", "first_page_footer",
            "even_page_header", "even_page_footer"][int(i)])
        return str(self.header.is_linked_to_previous)

    def op_comment(self, i, j, s, author, initials):
        runs = self.para.runs
        self.comment = self.doc.add_comment(
            [runs[int(i)], runs[int(j)]], s, author, initials)

    def op_commentby(self, i):
        c = self.doc.comments.get(int(i))
        return "none" if c is None else esc(c.text)

    def op_style(self, name):
        self.style = self.doc.styles[name]

    def op_addstyle(self, name, kind, builtin):
        self.style = self.doc.styles.add_style(name, KIND[int(kind)],
                                               builtin == "True")

    def op_delstyle(self):
        self.style.delete()
        self.style = self.font = self.color = self.format = None

    def op_hasstyle(self, name):
        return str(name in self.doc.styles)

    def op_default(self, kind):
        s = self.doc.styles.default(KIND[int(kind)])
        return "none" if s is None else s.name

    def op_styles(self):
        return " ".join("%s:%d" % (s.name, KIND.index(s.type))
                        for s in self.doc.styles)

    def op_latent(self, name):
        self.latent = self.doc.styles.latent_styles[name]

    def op_addlatent(self, name):
        self.latent = self.doc.styles.latent_styles.add_latent_style(name)

    def op_dellatent(self):
        self.latent.delete()
        self.latent = None

    def op_addstop(self, pos, align, leader):
        self.tab = self.format.tab_stops.add_tab_stop(
            Emu(int(pos)), TAB[int(align)], LEADER[int(leader)])
        return str(len(self.format.tab_stops))

    def op_delstop(self, i):
        del self.format.tab_stops[int(i)]
        self.tab = None

    def op_clearstops(self):
        self.format.tab_stops.clear_all()
        self.tab = None

    def outline(self, o):
        if isinstance(o, Table):
            return "[%d %d]" % (len(o.rows), len(o.columns))
        return "(%s)" % esc(o.text)

    def op_items(self, kind):
        """What the box, the section or the paragraph has."""
        o = getattr(self, kind)
        return "".join(self.outline(x) for x in o.iter_inner_content())

    def op_runitems(self):
        out = ""
        for x in self.run.iter_inner_content():
            if isinstance(x, Drawing):
                out += "drawing:%s " % x.has_picture
            elif isinstance(x, RenderedPageBreak):
                out += "break "
            else:
                out += "(%s) " % esc(x)
        return out + str(self.run.contains_page_break)

    def op_image(self):
        d = [x for x in self.run.iter_inner_content()
             if isinstance(x, Drawing)][0]
        i = d.image
        return "%s %d %d %d %d" % (i.content_type, i.px_width, i.px_height,
                                   i.horz_dpi, i.vert_dpi)

    def op_fragments(self, i):
        out = "%s %d" % (self.para.contains_page_break,
                         len(self.para.rendered_page_breaks))
        b = self.para.rendered_page_breaks[int(i)]
        for p in (b.preceding_paragraph_fragment,
                  b.following_paragraph_fragment):
            out += " none" if p is None else " " + esc(p._p.xpath(
                "string-join(.//w:r/*/text(), '|')") if 0 else "|".join(
                    [p.text, p.style.name] +
                    [x.text for x in p.iter_inner_content()]))
        return out

    def save(self):
        b = io.BytesIO()
        self.doc.save(b)
        return b.getvalue()

    def op_save(self):
        out = []
        with zipfile.ZipFile(io.BytesIO(self.save())) as z:
            for i in z.infolist():
                data = z.read(i)
                out.append("%s=%s" % (
                    i.filename, hashlib.md5(data).hexdigest()[:12]))
        return " ".join(out)

    def op_parse(self, data):
        try:
            e = parse_xml(bytes.fromhex(data))
        except etree.XMLSyntaxError:
            return "error"
        return esc(etree.tostring(e, encoding="unicode"))

    def do(self, op, args):
        try:
            res = getattr(self, "op_" + op)(*args)
            return "ok" if res is None else res
        except Exception as e:
            if type(e) in (AttributeError, TypeError, NameError) and \
                    self.strict:
                raise
            s = e.args[0] if e.args else ""
            if isinstance(e, KeyError) and " " not in s:
                s = repr(s)  # the key of a dictionary, as str(e) has it
            return "%s: %s" % (type(e).__name__, esc(str(s)))

    strict = True


# ---- the scripts ----

SCRIPTS = []
INCH = 914400


def script(text):
    ops = []
    for line in text.strip().splitlines():
        f = [x.strip() for x in line.split("|")]
        ops.append([x.replace("\\n", "\n").replace("\\t", "\t")
                    .replace("\\r", "\r").replace("\\1", "\1")
                    .replace("_", " " if f[0] not in ("set", "get", "xml")
                             else "_") for x in f])
    SCRIPTS.append(ops)


script("save")
script(r"""
heading | Report | 0
para | A plain paragraph with some_ |
run | bold |
set | run | bold | True
run | _and some_ |
run | italic. |
set | run | italic | True
heading | Heading, level 1 | 1
para | Intense quote | Intense Quote
para | first item | List Bullet
para | first item in ordered list | List Number
run | |
picture | a.png | 1143000 | 0
table | 1 | 3 | Light Grid Accent 1
cell | 0 | 0
set | cell | text | Qty
cell | 0 | 1
set | cell | text | Id
addrow
cell | 1 | 2
set | cell | text | Spam, eggs\nand Bacon < 3 & "4"
pagebreak
save
items | box
reopen
items | box
save
""")
for lev in range(-1, 11):
    script("heading | H | %d\nget | para | style | text" % lev)
for name in PICTURES:
    script(r"""
para | |
run | x |
picture | %s | 0 | 0
picture | %s | 914400 | 0
picture | %s | 0 | 500000
picture | %s | 12345 | 54321
runitems
image
pick | shape | 1
get | shape | width | height | type
set | shape | width | 777777
set | shape | height | -1
save
reopen
pick | para | 0
pick | run | 0
image
""" % ((name,) * 4))
script(r"""
para | |
run | |
picture | a.png | 0 | 0
picture | a.png | 0 | 0
picture | b.png | 0 | 0
picture | c.jpg | 0 | 0
reopen
pick | shape | 3
get | shape | width | height | type
pick | para | 0
run | |
picture | b.png | 0 | 0
picture | d.jpg | 0 | 0
picture | e.gif | 99 | 0
save
""")
for name in FILES:
    script(r"""
load | %s
items | box
styles
para | two |
set | para | style | Heading 1
heading | x | 1
get | props | title | last_modified_by | revision | modified | author
get | settings | odd_and_even_pages_header_footer
pick | section | 0
table | 1 | 1 |
section | 2
section | 0
get | section | page_width | start_type
header | 0
box | header
para | head |
set | settings | odd_and_even_pages_header_footer | True
pick | comment | 0
box | body
pick | para | 0
comment | 0 | 0 | hi | |
run | |
picture | a.png | 0 | 0
save
reopen
save
""" % name)
script(r"""
xml | breaks
items | box
pick | para | 0
fragments | 0
pick | para | 1
fragments | 0
pick | run | 0
runitems
pick | para | 2
fragments | 0
pick | para | 3
fragments | 0
items | para
pick | link | 0
get | link | address | fragment | url | text | contains_page_break
pick | linkrun | 0
runitems
pick | para | 4
fragments | 0
fragments | 1
pick | para | 5
fragments | 0
save
""")
script(r"""
xml | links
pick | para | 0
get | para | text
items | para
pick | link | 0
get | link | address | fragment | url | text | contains_page_break
pick | link | 1
get | link | address | fragment | url | text | contains_page_break
pick | link | 2
get | link | address | fragment | url | text | contains_page_break
pick | para | 1
pick | link | 0
get | link | address
save
reopen
pick | para | 0
pick | link | 1
get | link | address | fragment | url | text | contains_page_break
""")
script(r"""
xml | marks
pick | para | 0
get | para | text
pick | run | 0
runitems
pick | run | 1
runitems
image
set | run | text | new\n\ttext\r\n
runitems
set | para | text |
save
""")
script(r"""
xml | looks
pick | para | 0
get | para | alignment
pick | run | 0
look | font | run
get | font | bold | italic
get | font | all_caps
get | font | size | underline | subscript | superscript
get | font | highlight_color
look | color | run
get | color | rgb | theme_color | type
set | color | theme_color | 3
get | color | rgb | type
pick | run | 1
look | font | run
get | font | size
get | font | underline
look | color | run
get | color | rgb
save
""")
script(r"""
pick | section | 0
get | section | page_width | page_height | orientation | start_type
get | section | left_margin | gutter | header_distance | top_margin
set | section | orientation | 1
set | section | page_width | 10058400
set | section | page_height | 7772400
set | section | top_margin | -914400
set | section | left_margin | -914400
set | section | gutter | none
section | 3
get | section | start_type | orientation | page_width
header | 0
box | header
para | in the first |
pick | section | 1
header | 0
items | header
set | header | is_linked_to_previous | False
box | header
para | in the second | Header
table | 1 | 1 |
boxtable | 1 | 2 | 1000000
header | 1
box | header
para | foot |
header | 3
set | section | different_first_page_header_footer | True
box | header
run | |
para | |
run | |
picture | a.png | 0 | 0
header | 4
set | header | is_linked_to_previous | False
set | settings | odd_and_even_pages_header_footer | True
save
set | header | is_linked_to_previous | True
section | 2
header | 0
items | header
box | header
para | seen by all |
save
reopen
pick | section | 1
header | 0
items | header
set | settings | odd_and_even_pages_header_footer | False
items | section
save
""")
script(r"""
xml | sections
pick | section | 0
items | section
get | section | page_width | page_height | start_type
pick | section | 1
items | section
get | section | page_width | start_type | different_first_page_header_footer
pick | section | 2
items | section
section | 1
pick | section | 3
items | section
save
""")
for name, rows, cols in (("merged", 3, 3), ("ragged", 3, 4),
                         ("nested", 2, 2)):
    ops = ["xml | " + name, "pick | table | 0"]
    for i in range(rows + 1):
        ops += ["cells | row | %d" % i, "cells | inrow | %d" % i]
    for i in range(cols + 1):
        ops.append("cells | column | %d" % i)
    ops += ["pick | row | 0", "get | row | grid_cols_before | grid_cols_after",
            "cell | 0 | 0", "get | cell | grid_span | width",
            "set | row | height | 100000", "set | row | height_rule | 3",
            "addrow", "addcolumn | 333333", "cell | 0 | 1",
            "set | cell | width | 99999", "box | cell", "para | deep |",
            "boxtable | 1 | 2 | 0", "items | box",
            "set | row | height | none", "set | row | height_rule | 0",
            "save"]
    script("\n".join(ops))
    for a in range(rows * cols):
        for b in range(0, rows * cols, 1 if name == "merged" else 3):
            script("xml | %s\npick | table | 0\nmerge | %d | %d | %d | %d\n"
                   "cells | row | 0\nsave" % (
                       name, a // cols, a % cols, b // cols, b % cols))
script(r"""
table | 4 | 4 | Table Grid
cell | 0 | 0
set | cell | text | a
cell | 1 | 1
set | cell | text | b\nc
cell | 2 | 2
set | cell | text | d
merge | 0 | 0 | 1 | 1
cell | 0 | 1
get | cell | text | grid_span | width
merge | 0 | 0 | 2 | 2
merge | 2 | 1 | 3 | 3
merge | 0 | 1 | 1 | 3
cells | inrow | 1
cells | inrow | 2
set | table | alignment | 2
set | table | autofit | False
set | table | table_direction | 2
set | table | style | Normal Table
set | table | style | Heading 1
set | table | style | Light Shading
cell | 9 | 9
save
""")
script(r"""
para | one | Body Text
style | Body Text
get | style | name | style_id | base_style | next_paragraph_style | type
get | style | hidden | priority | unhide_when_used | quick_style | locked
style | Heading 1
get | style | name | style_id | base_style | next_paragraph_style | builtin
style | heading 1
style | Heading1
style | Table Grid
get | style | type | base_style
addstyle | Mine | 0 | False
get | style | name | style_id | base_style | next_paragraph_style | builtin
set | style | base_style | Heading 2
set | style | next_paragraph_style | Body Text
set | style | next_paragraph_style | Mine
set | style | hidden | True
set | style | priority | 7
set | style | locked | True
set | style | locked | False
set | style | quick_style | True
set | style | unhide_when_used | True
look | font | style
set | font | name | Arial Ünï
set | font | size | 139700
look | format | style
set | format | space_before | 63500
addstop | 1828800 | 2 | 1
look | color | style
set | color | rgb | 3F2C36
set | style | name | Yours
set | style | style_id | your_id
set | para | style | Yours
get | para | style
addstyle | Mine Char | 1 | True
run | x | Mine Char
set | run | style | Yours
set | run | style | Default Paragraph Font
addstyle | Heading 9 | 0 | False
addstyle | caption | 2 | True
addstyle | a b  c | 3 | False
delstyle
hasstyle | Heading 3
hasstyle | heading 3
hasstyle | Heading3
hasstyle | nope
style | nope
default | 0
default | 1
default | 2
default | 3
styles
get | latents | default_to_hidden | default_to_locked | load_count
get | latents | default_to_quick_style | default_to_unhide_when_used
get | latents | default_priority
latent | Heading 1
get | latent | name | hidden | locked | quick_style | priority
set | latent | priority | none
set | latent | hidden | True
set | latent | locked | False
set | latent | quick_style | none
set | latent | unhide_when_used | True
latent | nope
addlatent | Header
addlatent | New One
get | latent | name | hidden | locked | quick_style | priority
latent | Title
dellatent
latent | Title
set | latents | default_priority | 5
set | latents | default_to_hidden | False
set | latents | default_to_locked | True
set | latents | load_count | none
save
""")
script(r"""
para | word_ |
run | second |
run | third |
comment | 0 | 1 | Look here | Ann | A
comment | 2 | 2 | |  |
comment | 1 | 1 | one\ntwo\n\nfour | Bob | B
get | comment | comment_id | author | initials | timestamp | text
box | comment
para | more |
para | styled | List Bullet
boxtable | 1 | 1 | 914400
run | |
set | comment | author | Carl & Co
set | comment | initials |
items | box
pick | comment | 1
get | comment | comment_id | author | initials | timestamp | text
commentby | 2
commentby | 7
save
reopen
pick | comment | 2
get | comment | comment_id | author | initials | timestamp | text
pick | para | 0
comment | 0 | 2 | again | |
save
""")
props = PROPS["props"]
script("\n".join(
    ["get | props | " + " | ".join(props)] +
    ["set | props | %s | Text %d <&> ä" % (n, i)
     for i, n in enumerate(props) if props[n] == "text"] +
    ["set | props | %s | 2024-02-29T23:59:01Z" % n for n in props
     if props[n] == "date"] +
    ["set | props | revision | 42", "set | props | revision | 0",
     "set | props | title | " + "é" * 255,
     "set | props | title | " + "x" * 256,
     "set | props | author |", "save", "reopen",
     "get | props | " + " | ".join(props)]))
script(r"""
para | |
run | |
addtext | _spaces_
addtext |
addtext | tab\there\nand there
addtab
break | 0
break | 1
break | 2
break | 3
break | 4
break | 5
get | run | text
clear | run
set | run | text | a\1b
set | run | text | ä€😀<>&"'
set | run | text | \n\t\n
save
before | earlier | Title
before | |
clear | body
para | x | nope
para | y | Table Grid
items | box
save
""")

TEXTS = """
<a/>|<a></a>|<a> </a>|<a>\n <b/>\n</a>|<a> <b/> x</a>|<a>x <b/> </a>
<a xml:space="preserve"> <b/> <c> </c></a>|<a>&lt;&#65;&#x20AC;&amp;&quot;</a>
<a b='1"' c="2'" d="&lt;&#10;&#13;\t\n x"/>|<a b="1" b="2"/>|<a b=1/>|<a b/>
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\r\n<a>\r\n\r</a>
<!-- one --><a><!-- two --><?go on ?><?stop?></a><!-- three -->
<a><!-- x -- y --></a>|<a><!-- x --->|<a><![CDATA[<b>&amp;]]> y</a>|<a>]]></a>
<a><![CDATA[ ]]><b/></a>|<a b="<"/>|<a>&nope;</a>|<a>&#0;</a>|<a>&#xD800;</a>
<a>&lt</a>|<a>&</a>|<a>\1</a>|<a b="\1"/>|<a|<a>|</a>|<a></b>|<a/><b/>|x<a/>
<a/>x|<a/> \n| <a/>| <?xml version="1.0"?><a/>|<a><?xml version="1.0"?></a>
<1a/>|<a 1b=""/>|<a \u0062="\u00fc\U0001f600"/>|<a b="1"c="2"/>
<a b = "1" / >|<a b = '1' >x</a >|< a/>|<a></ a>|<a &amp;="1"/>|<a b="&bad;"/>
<w:a/>|<x:a xmlns:x="u"/>|<x:a xmlns:x="u"><y xmlns="v" x:c="1"/><x:d/></x:a>
<a xmlns:x="u" xmlns:y="u"><y:b x:c="1"/></a>|<a x:b="1"/>|<a xmlns=""/>||<
<a xmlns:w="u"><b xmlns:w="u"/><w:c xmlns:w="v" w:d="2"/></a>|<a b="1" /><!--
"""
TEXTS = [x.encode().decode("unicode_escape") for x in
         TEXTS.strip("\n").replace("\n", "|").split("|")]
TEXTS = [x.replace("\\1", "\1") for x in TEXTS]
rnd = random.Random(12)
PIECE = '<w:p w:a="1" b="x &amp; y"> <w:r>a &lt; b</w:r> <!-- c --> ' \
    "<w:t c='2'/><?go on?></w:p>"
DATA = [x.encode("utf-8", "surrogatepass") for x in TEXTS]
for enc in ("utf-16", "utf-16-be", "utf-8-sig"):
    x = "<a>\u20ac\U0001f600</a>".encode(enc)
    DATA.append(b"\xfe\xff" + x if enc == "utf-16-be" else x)
for _ in range(400):
    x = PIECE.replace("<w:p", '<w:p xmlns:w="u"')
    for _ in range(rnd.randrange(1, 3)):
        i, j = sorted((rnd.randrange(len(x)), rnd.randrange(len(x))))
        k = rnd.randrange(4)
        if k == 0:
            x = x[:i] + x[i + 1:]
        elif k == 1:
            x = x[:i] + rnd.choice("<>&;/?!'\"= -x:") + x[i:]
        elif k == 2:
            x = x[:i] + x[i:min(j, i + 9)] + x[i:]
        else:
            x = x[:i] + x[min(j, i + 5):]
    DATA.append(x.encode())
SCRIPTS.append([["parse", x.hex()] for x in DATA])

rnd = random.Random(20261227)
STYLES = ["", "Normal", "Heading 1", "heading 2", "List Bullet", "Title",
          "Table Grid", "Strong", "Emphasis", "Quote", "Light List", "nope",
          "Body Text", "Caption", "Medium Grid 1", "No List"]
WORDS = ["", "a", " b", "c d ", "x\ty", "one\ntwo", "ü€", "<&>\"", "\n", "\r"]


def some_len():
    return rnd.choice([0, 1, 317, 318, 635, 952, 953, 12700, 6350, 19050,
                       INCH, -INCH, 5 * INCH // 3, 152400, 228600,
                       rnd.randrange(-10 ** 6, 10 ** 7), 2 ** 31, 10 ** 13])


def some_value(kind, name):
    how = PROPS[kind][name]
    if isinstance(how, list):
        return str(rnd.randrange(len(how)))
    if how == "text":
        return rnd.choice(WORDS)
    if how == "style":
        return rnd.choice(STYLES)
    if how in ("flag", "bool"):
        return rnd.choice(["True", "False"] + ["none"] * (how == "flag"))
    if how == "int":
        return str(rnd.randrange(0, 100))
    if how == "date":
        return "20%02d-0%d-1%dT0%d:10:20Z" % (
            rnd.randrange(30), rnd.randrange(1, 10), rnd.randrange(10),
            rnd.randrange(10))
    if how != "rgb" and rnd.random() < 0.15 and kind not in (
            "tab", "shape", "cell", "column"):
        return "none"
    if how == "rgb":
        return rnd.choice(["none", "000000", "FFFFFF", "12AB0F"])
    if how == "float":
        return rnd.choice(["1.0", "1.5", "2.0", "0.7", "1.15", "3.333"])
    v = some_len()
    # python-docx leaves an element without a value there
    return str(abs(v) if name == "size" else v)


def random_op(m):
    n = rnd.randrange
    have = [k for k in PROPS if m.target(k) is not None]
    ops = [["para", rnd.choice(WORDS), rnd.choice(STYLES)],
           ["heading", rnd.choice(WORDS), str(n(10))],
           ["table", str(n(4)), str(n(1, 4)), rnd.choice(STYLES)],
           ["box", "body"], ["section", str(n(5))], ["pick", "section",
                                                     str(n(3))],
           ["boxtable", str(n(3)), str(n(1, 3)), str(n(-10, 5 * INCH))],
           ["pick", "para", str(n(6))], ["pick", "table", str(n(2))],
           ["style", rnd.choice(STYLES[1:])], ["pick", "shape", str(n(3))],
           ["pick", "comment", str(n(3))], ["items", "box"],
           ["latent", rnd.choice(["Title", "toc 1", "Heading 2", "No"])]]
    if rnd.random() < 0.1:
        ops += [["reopen"], ["clear", "body"], ["addstyle", rnd.choice(
            ["S 1", "Heading 1", "S 2", "footer"]), str(n(4)),
            rnd.choice(["True", "False"])]]
    if m.para is not None:
        ops += [["run", rnd.choice(WORDS), rnd.choice(STYLES)]] * 2 + [
            ["pick", "run", str(n(3))], ["clear", "para"],
            ["items", "para"]]
        if m.para._p.getparent() is not None:
            ops.append(["before", rnd.choice(WORDS), rnd.choice(STYLES)])
        if m.para.part is m.doc.part and m.para.runs and \
                rnd.random() < 0.3:
            k = len(m.para.runs)
            i = n(k)
            ops += [["comment", str(i), str(n(i, k)), rnd.choice(WORDS),
                     rnd.choice(WORDS[:4]), rnd.choice(WORDS[:3])]] * 3
    if m.run is not None:
        ops += [["addtext", rnd.choice(WORDS)], ["addtab"],
                ["break", str(n(6))], ["clear", "run"], ["runitems"],
                ["picture", rnd.choice(list(PICTURES)[:11]),
                 str(rnd.choice([0, 0, 12700, INCH])),
                 str(rnd.choice([0, 0, 33333, INCH]))],
                ["look", "font", "run"], ["look", "color", "run"]]
    if m.style is not None and m.style.type != KIND[3]:
        ops += [["look", "font", "style"], ["look", "color", "style"]]
        if m.style.type in (KIND[0], KIND[2]):
            ops.append(["look", "format", "style"])
    if m.para is not None:
        ops.append(["pformat"])
    if m.format is not None:
        ops += [["addstop", str(some_len()), str(n(10)), str(n(6))],
                ["delstop", str(n(3))], ["pick", "tab", str(n(2))]]
        if rnd.random() < 0.1:
            ops.append(["clearstops"])
    if m.table is not None:
        i, j = len(m.table.rows), len(m.table.columns)
        i, j = max(1, i), max(1, j)
        ops += [["cell", str(n(i)), str(n(j))], ["addrow"],
                ["addcolumn", str(rnd.randrange(0, INCH))],
                ["pick", "row", str(n(i))], ["pick", "column", str(n(j))],
                ["cells", rnd.choice(["row", "column", "inrow"]),
                 str(n(i))]]
        ops += [["merge", str(n(i)), str(n(j)), str(n(i)), str(n(j))]] * 2
    if m.cell is not None:
        ops.append(["box", "cell"])
    if m.comment is not None:
        ops.append(["box", "comment"])
    if m.section is not None:
        ops += [["header", str(n(6))], ["items", "section"]]
    if m.header is not None:
        ops += [["box", "header"], ["items", "header"]]
    if rnd.random() < 0.5:
        k = rnd.choice(have)
        p = rnd.choice(list(PROPS[k]))
        if k == "style" and (
                p == "base_style" and m.style.type == KIND[3] or
                p == "next_paragraph_style" and m.style.type != KIND[0]):
            p = "name"
        if (k, p) in READ_ONLY or rnd.random() < 0.2:
            return ["get", k, p]
        return ["set", k, p, some_value(k, p)]
    return rnd.choice(ops)


def op_pformat(self):
    self.format = self.para.paragraph_format


Machine.op_pformat = op_pformat


def main():
    out = []

    def run(num, ops=None):
        m = Machine()
        rows = [["new", str(num), "ok"]]
        if ops is not None:
            for op in ops:
                rows.append(op + [m.do(op[0], op[1:])])
        else:
            for _ in range(rnd.randrange(5, 60)):
                op = random_op(m)
                rows.append(op + [m.do(op[0], op[1:])])
            for op in (["items", "box"], ["save"], ["reopen"], ["save"]):
                rows.append(op + [m.do(op[0], op[1:])])
        return rows, m

    count = len(SCRIPTS) + 200
    for num in range(count):
        rows, m = run(num, SCRIPTS[num] if num < len(SCRIPTS) else None)
        if len(sys.argv) > 2 and num == int(sys.argv[1]):
            folder = Path(sys.argv[2])
            last = None
            m2 = Machine()
            for row in rows[1:]:
                if row[0] == "save":
                    last = m2.save()
                    k = len(list(folder.glob("*")))
                    zipfile.ZipFile(io.BytesIO(last)).extractall(
                        folder / str(k))
                m2.do(row[0], row[1:-1])
            return
        out += ["\t".join(esc(x) if i < len(row) - 1 else x
                          for i, x in enumerate(row)) for row in rows]
    lines = ["{ made by src/docx_goldens.py; do not change by hand }", ""]

    def blobs(name, d):
        lines.append("  %s: array[0..%d] of string = (" % (
            name, 2 * len(d) - 1))
        lines.append(",\n".join("    %s, %s" % (pas(k), pas(v.hex()))
                                for k, v in d.items()) + ");")

    lines.append("const")
    blobs("PICTURES", PICTURES)
    blobs("PACKAGES", FILES)
    blobs("PIECES", {k: v.encode() for k, v in XML.items()})
    lines.append("  ROWS: array[0..%d] of string = (" % (len(out) - 1))
    lines.append(",\n".join("    " + pas(x) for x in out) + ");")
    OUT.write_text("\n".join(lines) + "\n")
    print(count, "scripts", len(out), "rows", OUT.stat().st_size, "bytes")


main()
