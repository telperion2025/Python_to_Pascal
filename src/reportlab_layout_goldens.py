#!/usr/bin/env python3
"""What the page layout of reportlab 5.2.0 writes, for units/fpc/PdfWriter.

Writes units/fpc/PdfWriter/pdflayout_goldens.inc: documents in a small
language, which test_PdfWriter.pas builds again, with the MD5 sums of the
PDF files. To see the files themselves set PDFWRITER_DUMP to a directory,
here and for the test.

Run: python3 src/reportlab_layout_goldens.py (needs reportlab, pillow)
"""
import hashlib
import io
import os
import random
import signal
import tempfile
from pathlib import Path

from PIL import Image as PilImage
from reportlab import rl_config
from reportlab.lib import colors, sequencer
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY, TA_LEFT, TA_RIGHT
from reportlab.lib.styles import ListStyle, ParagraphStyle
from reportlab.platypus import (
    AnchorFlowable, BaseDocTemplate, CondPageBreak, Frame, FrameBreak,
    HRFlowable, Image, Indenter, KeepInFrame, KeepTogether, ListFlowable,
    ListItem, NextFrameFlowable, NextPageTemplate, NotAtTopPageBreak,
    PageBreak, PageBreakIfNotEmpty, PageTemplate, Paragraph, Preformatted,
    SimpleDocTemplate, Spacer, Table)
from reportlab.platypus import tables
from reportlab.platypus.tableofcontents import TableOfContents

from pascal_literals import pas

OUT = Path(__file__).resolve().parents[1] / \
    "units/fpc/PdfWriter/pdflayout_goldens.inc"
DUMP = os.environ.get("PDFWRITER_DUMP")
os.chdir(tempfile.mkdtemp(prefix="pygold", dir="/tmp"))
rl_config.invariant = 1
rnd = random.Random(20261227)
PNG = io.BytesIO()
PilImage.frombytes("RGB", (4, 3), bytes(range(36))).save(PNG, "png")
PNG = PNG.getvalue()
Path("pygold.png").write_bytes(PNG)



class SortedSet(set):
    """When a table cuts joined cells it goes through a set of them, in an
    order that is not specified. The port goes from the left to the right."""

    def __iter__(self):
        return iter(sorted(set.__iter__(self)))


tables.set = SortedSet
ROWS = dict(sf="splitfirst", sl="splitlast", si="inrowsplitstart",
            se="inrowsplitend")

ALIGN = dict(left=TA_LEFT, center=TA_CENTER, right=TA_RIGHT,
             justify=TA_JUSTIFY)
TEXTS = set("fontName bulletFontName bulletAnchor autoLeading endDots "
            "textTransform underlineWidth underlineOffset underlineGap "
            "strikeWidth strikeOffset strikeGap bulletAlign bulletType "
            "bulletFormat bulletText".split())
FLAGS = set("allowWidows allowOrphans splitLongWords justifyBreaks "
            "linkUnderline keepWithNext pageBreakBefore "
            "frameBreakBefore".split())


def style(spec, cls=ParagraphStyle):
    kw = {}
    for item in filter(None, spec.split(";")):
        k, v = item.split("=", 1)
        if k.endswith("Color"):
            v = colors.toColor(v)
        elif k == "alignment":
            v = ALIGN[v]
        elif k in FLAGS:
            v = int(v)
        elif k == "justifyLastLine":
            v = int(v)
        elif k == "bulletDir":
            pass
        elif k == "start":
            v = v.split(" ")
            v = v[0] if len(v) == 1 else v
        elif k == "borderPadding":
            v = tuple(float(x) for x in v.split(" "))
        elif k == "bulletDedent" and v == "auto":
            pass
        elif k not in TEXTS:
            v = float(v)
        kw[k] = v
    return cls("s", **kw)


def color(s):
    return None if s == "None" else colors.toColor(s)


def numbers(s, auto=None):
    return [auto if x == "auto" else float(x) for x in s.split(" ")]


def order(f):
    """One order of a TableStyle."""
    op = f[1]
    c0, r0, c1, r1 = f[2].split(",")
    a = f[3:]
    start, stop = ((int(c), ROWS.get(r) or int(r))
                   for c, r in ((c0, r0), (c1, r1)))
    if op in ("SPAN", "NOSPLIT"):
        a = []
    elif op == "FONT":
        a = a[:1] + [float(x) for x in a[1:]]
    elif op in ("FONTNAME", "ALIGN", "VALIGN", "HREF", "DESTINATION"):
        pass
    elif op == "TEXTCOLOR":
        a = [color(a[0])]
    elif op in ("ROWBACKGROUNDS", "COLBACKGROUNDS"):
        a = [[color(x) for x in a[0].split(" ")]]
    elif op == "BACKGROUND":
        k = a[0].split(" ")
        if k[0] == "LINEARGRADIENT":
            n = [float(x) for x in k[1:5]]
            a = [[k[0], n[:2], n[2:], int(k[5]),
                  [color(x) for x in k[6:]], None]]
        elif k[0] == "RADIALGRADIENT":
            n = [float(x) for x in k[1:4]]
            a = [[k[0], n[:2], (n[2], k[4]), int(k[5]),
                  [color(x) for x in k[6:]], None]]
        elif len(k) > 1:
            a = [[k[0]] + [color(x) for x in k[1:]]]
        else:
            a = [color(k[0])]
    elif "GRID" in op or op in ("BOX", "OUTLINE") or "LINE" in op:
        w, c, cap, dash, join, count, space = a
        a = [float(w), color(c), None if cap == "-1" else int(cap),
             [float(x) for x in dash.split(" ")] if dash else None,
             None if join == "-1" else int(join), int(count),
             float(space) if space else None]
    else:
        a = [float(a[0])]
    return (op, start, stop) + tuple(a)


def width(s):
    if s == "auto":
        return None
    return s if s == "*" or s.endswith("%") else float(s)


def number(s):
    return float(s) if s else None


class Reader:
    def __init__(self, spec):
        self.lines = spec.split("\n")
        self.at = 0

    def block(self):
        out = []
        while self.at < len(self.lines):
            f = self.lines[self.at].split("|")
            self.at += 1
            if f[0] == "}":
                break
            out.append(self.make(f))
        return out

    def make(self, f):
        k = f[0]
        if k == "p":
            return Paragraph(f[3], style(f[1]), bulletText=f[2] or None)
        if k == "h":
            p = Paragraph(f[2], style(f[3]))
            p.entry = (int(f[1]), f[2], f[4])
            return p
        if k == "toc":
            kw = {}
            if f[2]:
                kw["formatter"] = "p. %d".__mod__
            return TableOfContents(
                dotsMinLevel=int(f[1]), levelStyles=[
                    style(x) for x in f[3].split("/")], **kw)
        if k == "pre":
            return Preformatted(f[2].replace("~", "\n"), style(f[1]))
        if k == "sp":
            return Spacer(float(f[1]), float(f[2]))
        if k == "pb":
            return PageBreak(f[1] or None)
        if k == "pbne":
            return PageBreakIfNotEmpty(f[1] or None)
        if k == "cond":
            return CondPageBreak(float(f[1]))
        if k == "nat":
            return NotAtTopPageBreak()
        if k == "rule":
            w = f[1] if f[1].endswith("%") else float(f[1])
            return HRFlowable(width=w, thickness=float(f[2]),
                              color=colors.toColor(f[3]), hAlign=f[4])
        if k == "anchor":
            return AnchorFlowable(f[1])
        if k == "indent":
            return Indenter(float(f[1]), float(f[2]))
        if k == "fb":
            return FrameBreak(f[1] or None)
        if k == "nf":
            return NextFrameFlowable(f[1])
        if k == "npt":
            ids = f[1].split(",")
            return NextPageTemplate(ids[0] if len(ids) == 1 else ids)
        if k == "img":
            return Image(io.BytesIO(PNG), number(f[1]), number(f[2]),
                         kind=f[3], hAlign=f[4])
        if k == "kt":
            return KeepTogether(self.block())
        if k == "kif":
            return KeepInFrame(float(f[1]), float(f[2]), self.block(),
                               mode=f[3])
        if k == "table":
            return self.table(f)
        if k == "list":
            st = style(f[1], ListStyle)
            return ListFlowable(self.block(), style=st)
        if k == "item":
            kw = {}
            if f[1]:
                kw["value"] = f[1]
            if f[2]:
                kw["style"] = style(f[2], ListStyle)
            return ListItem(self.block(), **kw)
        raise ValueError(f)

    def table(self, f):
        rows, cols = int(f[1]), int(f[2])
        data = [["" for _ in range(cols)] for _ in range(rows)]
        orders = []
        kw = dict(colWidths=[width(x) for x in f[3].split(" ")],
                  rowHeights=numbers(f[4]))
        if len(kw["rowHeights"]) == 1:
            kw["rowHeights"] *= rows
        for item in filter(None, f[5].split(";")):
            k, v = item.split("=")
            if k == "repeatRows" and " " in v:
                v = tuple(int(x) for x in v.split(" "))
            elif k in ("cornerRadii", "minRowHeights"):
                v = numbers(v)
            elif k == "rowSplitRange":
                v = tuple(int(x) for x in v.split(" "))
            elif k == "shadow":
                v = v.split(" ")
                v = tables.ShadowStyle(float(v[0]), float(v[1]), v[2], v[3],
                                       int(v[4]))
            elif k != "hAlign":
                v = int(v)
            kw[k] = v
        while True:
            f = self.lines[self.at].split("|")
            self.at += 1
            if f[0] == "}":
                break
            if f[0] == "o":
                orders.append(order(f))
            elif f[0] == "c":
                data[int(f[1])][int(f[2])] = f[3].replace("~", "\n")
            else:
                data[int(f[1])][int(f[2])] = self.block()
        return Table(data, style=orders, **kw)


def dot(c, kind, label):
    t = c._curr_tx_info
    c.circle(t["cur_x"], t["cur_y"], len(label or "x"))


class Endless(BaseException):
    """The document is left out, as when reportlab cuts a row for ever."""


def on_alarm(*_):
    raise Endless


signal.signal(signal.SIGALRM, on_alarm)


def on_page(c, doc):
    if doc.page > 40:
        raise Endless
    c.setNamedCB("dot", dot)
    if doc.page == 1:
        c.bookmarkPage("here")
    c.drawString(5, 5, "Page %d" % doc.page)


def after_flowable(doc, f):
    e = getattr(f, "entry", None)
    if e:
        if e[2]:
            doc.canv.bookmarkPage(e[2])
        doc.notify("TOCEntry", (e[0], e[1], doc.page, e[2] or None))


BaseDocTemplate.afterFlowable = after_flowable


def build(spec):
    sequencer._sequencer = None
    lines = spec.split("\n")
    f = lines.pop(0).split("|")
    b = io.BytesIO()
    kw = dict(pagesize=(float(f[1]), float(f[2])), pageCompression=0,
              title="T", author="A", showBoundary=int(f[4]))
    m = [float(x) for x in f[3].split(",")]
    kw.update(leftMargin=m[0], rightMargin=m[1], topMargin=m[2],
              bottomMargin=m[3])
    templates = []
    while lines and lines[0].startswith("tpl|"):
        t = lines.pop(0).split("|")
        frames = []
        for fr in t[3].split(";"):
            x = fr.split(",")
            frames.append(Frame(*map(float, x[:4]), id=x[4]))
        templates.append(PageTemplate(
            id=t[1], frames=frames, onPage=on_page,
            autoNextPageTemplate=t[2] or None))
    try:
        story = Reader("\n".join(lines)).block() if lines else []
        if templates:
            doc = BaseDocTemplate(b, **kw)
            doc.addPageTemplates(templates)
            (doc.multiBuild if "\ntoc|" in spec else doc.build)(story)
        else:
            doc = SimpleDocTemplate(b, **kw)
            run = doc.multiBuild if "\ntoc|" in spec else doc.build
            run(story, onFirstPage=on_page, onLaterPages=on_page)
    except Exception as e:  # whatever it is, the port has it too
        if isinstance(e, (TypeError, AttributeError, RecursionError)):
            # The text of a LayoutError for a table can have an error of
            # its own. An indenter in a row with a height, and lists that
            # are drawn after a split was tried, work in the port. A range
            # for splits that does not fit the table is an endless
            # recursion here and a ValueError there.
            raise Endless from e
        if DUMP:
            print(type(e).__name__, str(e)[-300:].replace("\n", " "))
        return type(e).__name__.encode()
    return b.getvalue()


stories = []


def story(name, spec):
    spec = spec.strip("\n")
    signal.alarm(20)
    try:
        data = build(spec)
    except Endless:
        print("mark-endless", name) if DUMP else 0
        return
    finally:
        signal.alarm(0)
    if DUMP:
        Path(DUMP, name + ".py.pdf").write_bytes(data)
    if len(data) < 30:
        stories.append((name, spec, "error: " + data.decode()))
    else:
        stories.append((name, spec, hashlib.md5(data).hexdigest()))


# ---- random texts ----

WORDS = ("a an the of and to in is it page words table paper lines "
         "paragraph reportlab document splitting letters Quick brown "
         "fox jumps over lazy dog. Typography justification, "
         "internationalisation &amp; &lt;tag&gt; caf\u00e9 "
         "no\u00a0break 3.14 na\u00efve \u20ac5 "
         "un\u00adbe\u00adliev\u00adable hy\u00adphen\u00adation").split(" ")
LONG = ["x" * 60, "abcdefghij" * 9, "W" * 33]
COLORS = "red blue green #336699 rgb(10,200,30) navy".split()
FONTS = "Helvetica Times-Roman Courier Helvetica-Bold".split()


def words(n, long=False):
    out = [rnd.choice(WORDS) for _ in range(n)]
    if long and rnd.random() < 0.5:
        out.insert(rnd.randrange(n + 1), rnd.choice(LONG))
    return " ".join(out)


def tag(inner):
    c = rnd.choice(COLORS)
    k = rnd.randrange(16)
    if k < 2:
        return "<b>%s</b>" % inner
    if k < 4:
        return "<i>%s</i>" % inner
    if k == 4:
        return "<u>%s</u>" % inner
    if k == 5:
        return '<u color="%s" width="0.1*F" offset="-0.2*f" kind="double"' \
            ' gap="1">%s</u>' % (c, inner)
    if k == 6:
        return "<strike>%s</strike>" % inner
    if k == 7:
        return '<font color="%s" size="%s">%s</font>' % (
            c, rnd.choice(["14", "+3", "-2", "7", "0.2in"]), inner)
    if k == 8:
        return '<font face="%s">%s</font>' % (rnd.choice(
            ["Courier", "times", "Helvetica-Bold", "Symbol"]), inner)
    if k == 9:
        return '<a href="%s" color="%s">%s</a>' % (rnd.choice(
            ["https://example.com/a", "#here", "document:here",
             "mailto:a@example.com", "pdf:other.pdf"]), c, inner)
    if k == 10:
        return '<link href="#here" underline="1" ucolor="%s">%s</link>' % (
            c, inner)
    if k == 11:
        return "<super>%s</super>" % inner
    if k == 12:
        return '<sub rise="3" size="70%%">%s</sub>' % inner
    if k == 13:
        return '<span backColor="%s">%s</span>' % (c, inner)
    if k == 14:
        return "<strong><em>%s</em></strong>" % inner
    return "<nobr>%s</nobr>" % inner


SPECIAL = ["<br/>", '<a name="here"/>', '<img src="pygold.png"/>',
           '<img src="pygold.png" width="20" height="15" valign="%s"/>',
           '<onDraw name="dot" label="ab"/>', "<greek>abc</greek>",
           '<unichar name="greek small letter alpha"/>',
           '<unichar code="0x20ac"/>', "<seq/>", '<seq id="x"/>',
           "&alpha;&nbsp;&#65;&#x42;&nosuch;",
           '<img src="pygold.png" width="10%%" height="50%%"/>']
VALIGN = ("baseline sub super top text-top middle bottom text-bottom 3 "
          "-20%").split()


def special():
    s = rnd.choice(SPECIAL)
    if s.count("%s"):
        return s % rnd.choice(VALIGN)
    return s.replace("%%", "%")


def marked(n):
    out = []
    while n > 0:
        k = rnd.randrange(1, 9)
        w = words(k)
        r = rnd.random()
        if r < 0.45:
            if rnd.random() < 0.3:
                w = tag(w) + " " + words(1)
            w = tag(w)
        elif r < 0.6:
            w += special()
        out.append(w)
        n -= k
    return "".join(o + rnd.choice([" ", " ", " ", ""]) for o in out)


def pstyle(rich=1.0):
    s = []

    def maybe(p, text, *values):
        if rnd.random() < p * rich:
            s.append(text % rnd.choice(values))

    size = rnd.choice([8, 10, 10, 12, 15])
    s.append("fontSize=%s;leading=%s" % (size, size * 1.2))
    maybe(.7, "alignment=%s", "left", "center", "right", "justify",
          "justify")
    maybe(.3, "fontName=%s", *FONTS)
    maybe(.2, "leftIndent=%s", 10, 25)
    maybe(.2, "rightIndent=%s", 10, 15)
    maybe(.2, "firstLineIndent=%s", 12, -8)
    maybe(.3, "spaceBefore=%s", 5, 12)
    maybe(.3, "spaceAfter=%s", 6, 9)
    maybe(.2, "autoLeading=%s", "min", "max", "off")
    maybe(.15, "textColor=%s", *COLORS)
    maybe(.1, "backColor=%s", *COLORS)
    maybe(.1, "borderColor=%s;borderWidth=1.5", *COLORS)
    maybe(.1, "borderColor=red;borderWidth=1;borderRadius=%s", 3)
    maybe(.1, "borderPadding=%s", "3", "1 2 3 4", "2 5")
    maybe(.15, "allowWidows=%s", 0)
    maybe(.15, "allowOrphans=%s", 1)
    maybe(.1, "textTransform=%s", "uppercase", "lowercase", "capitalize",
          "none")
    maybe(.1, "endDots=%s", ".", " .")
    maybe(.1, "splitLongWords=%s", 0)
    maybe(.1, "justifyLastLine=%s", 3)
    maybe(.1, "justifyBreaks=%s", 1)
    maybe(.1, "spaceShrinkage=%s", 0, 0.1)
    maybe(.1, "underlineWidth=%s", "0.05*F", "2")
    maybe(.1, "underlineOffset=%s", "-1", "-0.3*L")
    maybe(.05, "underlineColor=%s;strikeColor=red", *COLORS)
    maybe(.05, "strikeWidth=%s;strikeOffset=2;strikeGap=2", "1")
    maybe(.08, "linkUnderline=%s", 1)
    return ";".join(s)


def para(style_spec=None, n=None):
    st = pstyle() if style_spec is None else style_spec
    n = n or rnd.choice([1, 4, 12, 30, 60])
    text = marked(n) if rnd.random() < .6 else words(n, True)
    bullet = ""
    if rnd.random() < .12:
        bullet = rnd.choice(["-", "12.5", "\u2022"])
        st += ";bulletIndent=%s;bulletAnchor=%s;leftIndent=20" % (
            rnd.choice([0, 4]),
            rnd.choice(["start", "middle", "end", "numeric"]))
    elif rnd.random() < .06:
        text = '<bullet color="red" indent="3">a<b>b</b></bullet>' + text
    elif rnd.random() < .06:
        text = '<para align="right" fg="blue" size="9" lindent="+5">' + \
            text + "</para>"
    return "p|%s|%s|%s" % (st, bullet, text)


def simple_item(rich):
    k = rnd.randrange(12)
    if k < 6 or not rich:
        return para()
    return [
        "sp|0|%s" % rnd.choice([5, 12, 40]),
        "rule|%s|%s|%s|%s" % (
            rnd.choice(["80%", "100%", "50"]), rnd.choice([1, 2.5]),
            rnd.choice(COLORS), rnd.choice(["LEFT", "CENTER", "RIGHT"])),
        "anchor|spot",
        "pre|%s|%s" % (pstyle(.3), "~".join(
            "  " * i + "line %d" % i for i in range(rnd.randrange(1, 9)))),
        "img|%s|%s" % (rnd.choice(["||direct", "30|20|direct",
                                   "300|200|percentage",
                                   "40|40|proportional"]),
                       rnd.choice(["LEFT", "CENTER", "RIGHT"])),
        para(),
    ][k - 6]


def make_list(depth=0):
    kind = rnd.choice(["bullet", "1", "a", "I", "i", "A"])
    st = "bulletType=%s;leftIndent=%s" % (kind, rnd.choice([18, 25]))
    if rnd.random() < .3:
        st += ";bulletColor=%s" % rnd.choice(COLORS)
    if kind == "bullet" and rnd.random() < .5:
        st += ";start=%s" % rnd.choice(
            ["circle", "square", "\u2022 -", "diamond circle square"])
    elif kind != "bullet" and rnd.random() < .5:
        st += ";start=%d" % rnd.randrange(1, 12)
    if rnd.random() < .3:
        st += ";bulletFormat=%s"
        st += rnd.choice([".", ")"])
    if rnd.random() < .3:
        st += ";bulletAlign=%s" % rnd.choice(
            ["left", "right", "center", "numeric"])
    if rnd.random() < .2:
        st += ";bulletDir=rtl;rightIndent=20"
    if rnd.random() < .2:
        st += ";bulletDedent=%s" % rnd.choice(["auto", "12"])
    if rnd.random() < .2:
        st += ";bulletFontSize=8;bulletOffsetY=-2"
    if rnd.random() < .2:
        st += ";spaceBefore=6;spaceAfter=8"
    out = ["list|" + st]
    for _ in range(rnd.randrange(1, 6)):
        r = rnd.random()
        if r < .55:
            out.append(para(pstyle(.3), rnd.choice([3, 15])))
        elif r < .8 or depth == 2:
            out.append("item|%s|%s" % (
                rnd.choice(["", "", "7" if kind != "bullet" else "square"]),
                rnd.choice(["", "", "bulletType=%s;leftIndent=30"
                            % kind])))
            for _ in range(rnd.randrange(1, 4)):
                out.append(para(pstyle(.3), 6))
            out.append("}")
        else:
            out += make_list(depth + 1)
    return out + ["}"]


def table_order(rows, cols):
    """A random order of a style."""
    def cells():
        r = rnd.random()
        if r < .4:
            return "0,0,-1,-1"
        c = sorted(rnd.randrange(cols) for _ in range(2))
        q = sorted(rnd.randrange(rows) for _ in range(2))
        if r < .5:
            return "%d,%d,%d,-1" % (c[0], q[0], c[1])
        if r < .58:
            k = rnd.choice(["sf", "sl", "si"])
            return "%d,%s,%d,%s" % (c[0], k, c[1], k)
        if r < .6:
            return "%d,-2,%d,-1" % (c[0], c[1])
        return "%d,%d,%d,%d" % (c[0], q[0], c[1], q[1])

    k = rnd.randrange(20)
    c = rnd.choice(COLORS)
    if k < 8:
        op = rnd.choice("GRID GRID BOX INNERGRID OUTLINE LINEBELOW "
                        "LINEABOVE LINEBEFORE LINEAFTER".split())
        a = "|%s|%s|%s|%s|%s|%s|%s" % (
            rnd.choice([.25, .5, 1, 3, 0]), rnd.choice([c, c, "None"]),
            rnd.choice([1, 1, 0, 2, -1]), rnd.choice(["", "", "3", "4 2"]),
            rnd.choice([1, 1, 0, 2, -1]), rnd.choice([1, 1, 1, 2, 3]),
            rnd.choice(["", "", "1", "2.5"]))
    elif k < 11:
        op = "BACKGROUND"
        a = "|" + rnd.choice(
            [c, c, c, "VERTICAL red blue", "HORIZONTAL %s green navy" % c,
             "VERTICAL2 red %s" % c, "HORIZONTAL2 yellow %s" % c,
             "LINEARGRADIENT 0.1 0.2 0.9 1 1 red %s" % c,
             "RADIALGRADIENT 0.5 0.5 0.7 %s 0 white %s" % (rnd.choice(
                 ["width", "height", "min", "max"]), c)])
    elif k == 11:
        op = rnd.choice(["ROWBACKGROUNDS", "COLBACKGROUNDS"])
        a = "|" + rnd.choice(["yellow None", "red green " + c, c])
    else:
        op, a = rnd.choice([
            ("FONT", "|Courier|8"), ("FONT", "|Times-Roman|12|15"),
            ("FONT", "|Helvetica-Bold"), ("FONTNAME", "|Courier-Bold"),
            ("FONTSIZE", "|14"), ("LEADING", "|16"),
            ("TEXTCOLOR", "|" + c), ("ALIGN", "|RIGHT"),
            ("ALIGN", "|CENTER"), ("ALIGN", "|DECIMAL"), ("ALIGN", "|LEFT"),
            ("VALIGN", "|TOP"), ("VALIGN", "|MIDDLE"),
            ("VALIGN", "|BOTTOM"), ("LEFTPADDING", "|2"),
            ("RIGHTPADDING", "|0"), ("TOPPADDING", "|8"),
            ("BOTTOMPADDING", "|1.5"), ("HREF", "|https://example.com/t"),
            ("DESTINATION", "|here"), ("VALIGN", "|TOP"),
            ("VALIGN", "|MIDDLE")])
    return "o|%s|%s%s" % (op, cells(), a)


def make_table(depth=0):
    rows = rnd.choice([1, 2, 3, 5, 9, 25]) if not depth else 2
    cols = rnd.randrange(1, 5) if not depth else 2
    widths = " ".join(rnd.choice(
        ["auto", "auto", "auto", "*", "30%", "50", "71.3"])
        for _ in range(cols))
    if rnd.random() < .35:
        widths = "auto"
    elif rnd.random() < .3:
        widths = rnd.choice(["60", "*", "25%"])
    heights = "auto"
    if rnd.random() < .15:
        heights = " ".join(rnd.choice(["auto", "20", "33.3"])
                           for _ in range(rows))
    elif rnd.random() < .1:
        heights = "25"
    opts = []

    def maybe(p, text):
        if rnd.random() < p:
            opts.append(text)

    maybe(.35, "repeatRows=%s" % rnd.choice([1, 1, 2]))
    if not opts:
        maybe(.05, "repeatRows=0 2")
    in_row = rnd.random() < .5
    if in_row:
        maybe(1, "splitInRow=%d" % rnd.choice([1, 1, 20]))
        maybe(.2, "splitByRow=0")
    maybe(.2, "hAlign=" + rnd.choice(["LEFT", "RIGHT"]))
    maybe(.1, "cornerRadii=" + rnd.choice(["8 8 8 8", "5 10", "0 0 12 4"]))
    maybe(.05, "rowSplitRange=" + rnd.choice(["2 -2", "1 4"]))
    maybe(.05, "shadow=5 -5 grey white 4")
    maybe(.05, "longTableOptimize=0")
    maybe(.05, "minRowHeights=30 10")
    maybe(.1, "spaceBefore=7")
    maybe(.1, "spaceAfter=9")
    out = ["table|%d|%d|%s|%s|%s" % (rows, cols, widths, heights,
                                     ";".join(opts))]
    if rnd.random() < .5:
        out.append("o|GRID|0,0,-1,-1|0.5|black|1||1|1|")
    if in_row and rnd.random() < .7:
        out.append("o|VALIGN|0,0,-1,-1|" + rnd.choice(["TOP", "MIDDLE"]))
    for _ in range(rnd.randrange(8)):
        out.append(table_order(rows, cols))
    taken = set()
    if rnd.random() < .4:
        for _ in range(rnd.randrange(1, 4)):
            c = rnd.randrange(cols)
            r = rnd.randrange(rows)
            c1 = min(cols - 1, c + rnd.randrange(3))
            r1 = min(rows - 1, r + rnd.choice([0, 0, 1, 2, 6]))
            now = {(x, y) for x in range(c, c1 + 1)
                   for y in range(r, r1 + 1)}
            if now & taken:
                continue
            taken |= now
            out.append("o|SPAN|%d,%d,%d,%d" % (
                c, r, c1 if c1 < cols - 1 else -1, r1))
    if rnd.random() < .1 and rows > 2:
        out.append("o|NOSPLIT|0,1,0,%d" % rnd.randrange(1, rows))
    for r in range(rows):
        for c in range(cols):
            k = rnd.random()
            if k < .07:
                continue
            if k < .7 or depth == 2:
                out.append("c|%d|%d|%s" % (r, c, rnd.choice(
                    [str(rnd.randrange(1000) / 10), words(1), words(2),
                     words(2) + "~" + words(1), "a~b~c~d", "x"])
                    .replace("&amp;", "&")))
                continue
            out.append("f|%d|%d" % (r, c))
            for _ in range(rnd.choice([1, 1, 1, 2, 3])):
                k = rnd.random()
                if k < .75:
                    out.append(para(pstyle(.2), rnd.choice([2, 8, 25])))
                elif k < .8 and not depth:
                    out += make_table(depth + 1)
                elif k < .85:
                    out.append("indent|10|5")
                elif k < .88 and "auto" not in widths and \
                        "*" not in widths and not depth:
                    # else reportlab measures the text "<... object at
                    # 0x...>", which is never the same
                    out += make_list(1)
                else:
                    # the same for lines with a width in percent
                    x = simple_item(1)
                    if x.startswith("rule") and "%" in x:
                        x = "rule|40|1|red|LEFT"
                    out.append(x)
            out.append("}")
    # reportlab has errors of its own with a picture in percent in a cell
    out = [x.replace('width="10%" height="50%"', 'width="9" height="7"')
           .replace('valign="-20%"', 'valign="-2"') for x in out]
    return out + ["}"]


def random_story(name, rich):
    w, h = rnd.choice([(300, 300), (400, 250), (220, 500)])
    out = ["doc|%s|%s|%s|%d" % (w, h, rnd.choice(
        ["40,40,30,30", "72,72,72,72", "20,30,10,25"]),
        rnd.random() < .2)]
    ids = []
    if rich and rnd.random() < .6:
        half = w / 2
        out.append("tpl|one||20,20,%s,%s,f1" % (w - 40, h - 40))
        out.append("tpl|two|%s|20,20,%s,%s,f1;%s,20,%s,%s,f2" % (
            rnd.choice(["", "one"]), half - 25, h - 40, half + 5,
            half - 25, h - 60))
        ids = ["one", "two"]
    n = rnd.randrange(3, 10) if rich else 4
    i = 0
    while i < n:
        i += 1
        r = rnd.random()
        if not rich or r < .6:
            out.append(simple_item(rich))
        elif r < .67:
            out += make_list()
        elif r < .73:
            out.append("kt")
            out += [simple_item(1) for _ in range(rnd.randrange(1, 4))]
            out.append("}")
        elif r < .78:
            out.append("kif|%s|%s|%s" % (
                rnd.choice([0, 100, 150]), rnd.choice([0, 60, 120]),
                rnd.choice(["shrink", "shrink", "truncate", "overflow",
                            "error"])))
            out += [simple_item(1) for _ in range(rnd.randrange(1, 3))]
            out.append("}")
        elif r < .82:
            out.append("indent|%s|%s" % (15, 10))
            out.append(para())
            out.append("indent|-15|-10")
        elif r < .86:
            for _ in range(rnd.randrange(1, 3)):
                out.append(para(pstyle(.4) + ";keepWithNext=1", 5))
            out.append(para())
        elif r < .9:
            out.append(rnd.choice(["pb|", "cond|100", "nat", "pbne|",
                                   "fb|"]))
        elif r < .93:
            out.append(para(pstyle(.4) + ";%sBreakBefore=1" % rnd.choice(
                ["page", "frame"]), 5))
        elif ids:
            out.append(rnd.choice(["npt|two", "npt|one", "npt|one,*,two",
                                   "pb|two", "nf|f1", "pbne|one"]))
    story(name, "\n".join(out))


# ---- chosen ones ----

story("empty", "doc|300|300|72,72,72,72|0")
story("plain", """
doc|300|300|72,72,72,72|1
p|||Hello world
p|alignment=justify||""" + words(80))
for i, t in enumerate(["a<b>c", "<font colour='red'>x</font>",
                       "<font size='x'>a</font>", "<b>a</i>",
                       "<seq template='%(a+)s.%(b)s'/>",
                       "a<br>b", "<unknown>a</unknown> b", "a & b < c",
                       "<super rise='x'>a</super>", "<a name=''/>",
                       "<img/>", "x<u kind='wavy'>y</u>", "",
                       "<para>a</para> b", "<greek>\u20ac</greek>",
                       "<unichar name='nothing at all'/>",
                       "<seqreset id='a' base='4'/><seq id='a'/>"
                       "<seqformat id='a' value='I'/><seq id='a'/>"
                       "<seq id='a' inc='no'/>", "<br/>", "a<br/><br/>b ",
                       "<seqdefault id='q'/><seq/><seqchain order='q r'/>"
                       "<seq id='r'/><seq id='r'/><seq id='q'/>"
                       "<seq id='r'/>"]):
    story("mark%d" % i, "doc|300|300|72,72,72,72|0\np|||" + t)
for i in range(60):
    random_story("para%d" % i, False)
for i in range(120):
    random_story("story%d" % i, True)
for i in range(150):
    w, h = rnd.choice([(300, 300), (400, 250), (500, 400)])
    spec = ["doc|%d|%d|30,30,20,20|0" % (w, h)]
    if rnd.random() < .5:
        spec.append(para(pstyle(.2), rnd.choice([4, 40])))
    spec += make_table()
    if rnd.random() < .5:
        spec.append(para(pstyle(.2), 4))
    story("table%d" % i, "\n".join(spec))
for i in range(20):
    spec = ["doc|300|250|30,30,20,20|0",
            "toc|%d|%s|%s" % (rnd.choice([1, 0, -1]), rnd.choice(["", "1"]),
                              rnd.choice([
                                  "fontSize=10;leading=12",
                                  "fontSize=12;leading=14;spaceBefore=4/"
                                  "fontSize=9;leading=11;leftIndent=12",
                                  pstyle(.3)]))]
    if rnd.random() < .5:
        spec.append("pb|")
    for j in range(rnd.randrange(30)):
        spec.append("h|%d|%s|%s|%s" % (
            rnd.randrange(4), words(rnd.choice([1, 2, 6])),
            rnd.choice(["", "fontSize=14;leading=17;keepWithNext=1"]),
            rnd.choice(["", "k%d" % j])))
        spec.append(para(pstyle(.2), rnd.choice([3, 20])))
    story("toc%d" % i, "\n".join(spec))


def main():
    out = ["{ Made by src/reportlab_layout_goldens.py from reportlab "
           "5.2.0. }", "", "type", "  TGoldStory = record",
           "    Name, Spec, Sum: string;", "  end;", "", "const",
           "  { bytes of a PNG file }",
           "  STORY_PNG =\n    %s;" % pas(PNG.hex()), "",
           "  STORIES: array[0..%d] of TGoldStory = (" % (len(stories) - 1),
           ",\n".join("    (Name: '%s'; Spec:\n    %s;\n    Sum: '%s')" % (
               n, pas(s), h) for n, s, h in stories) + ");"]
    OUT.write_text("\n".join(out) + "\n")
    errs = [s for s in stories if s[2].startswith("error")]
    print(len(stories), "documents,", len(errs), "errors,",
          OUT.stat().st_size, "bytes")


main()
