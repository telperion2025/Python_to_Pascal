#!/usr/bin/env python3
"""What reportlab 5.2.0 writes, for units/fpc/PdfWriter.

Writes units/fpc/PdfWriter/pdfwriter_goldens.inc: the PDF files of the
drawings in this script, which test_PdfWriter.pas draws again, a font made
here for the test, and rows of single results.

Run: python3 src/reportlab_goldens.py (needs reportlab, pillow, fonttools)
"""
import io
import os
import random
import struct
import tempfile
import zlib
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import newTable
from fontTools.ttLib.tables._c_m_a_p import CmapSubtable
from PIL import Image
from reportlab import rl_config
from reportlab.lib import colors
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from pascal_literals import pas

OUT = Path(__file__).resolve().parents[1] / \
    "units/fpc/PdfWriter/pdfwriter_goldens.inc"
TMP = Path(tempfile.mkdtemp(prefix="pygold", dir="/tmp"))
rnd = random.Random(20261227)
os.chdir(TMP)  # the names of files get into the PDF files
rl_config.invariant = 1
files, rows, blobs = [], [], []


def row(*fields):
    rows.append("\t".join(str(f) for f in fields))


def num(v):
    return repr(float(v))


# ---- the test font ----

def make_font(formats=(4, 12), name="PyGold"):
    order = [".notdef", "space", "A", "B", "Aacute", "acute", "e", "euro",
             "alpha", "clef", "hyphen"]
    cmap = {32: "space", 0xA0: "space", 65: "A", 66: "B", 0xC1: "Aacute",
            101: "e", 0x20AC: "euro", 0x3B1: "alpha", 45: "hyphen"}
    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)

    def box(x0, y0, x1, y1):
        pen = TTGlyphPen(None)
        pen.moveTo((x0, y0))
        pen.lineTo((x0, y1))
        pen.lineTo((x1, y1))
        pen.lineTo((x1, y0))
        pen.closePath()
        return pen.glyph()

    glyphs = {n: box(50, 0, 400 + 20 * i, 500 + 10 * i)
              for i, n in enumerate(order)}
    glyphs["space"] = TTGlyphPen(None).glyph()
    pen = TTGlyphPen(glyphs)
    pen.addComponent("A", (1, 0, 0, 1, 0, 0))
    pen.addComponent("acute", (0.5, 0, 0, 0.5, 100, 300))
    glyphs["Aacute"] = pen.glyph()
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(
        {n: (450 + 25 * i, 50) for i, n in enumerate(order)})
    fb.setupHorizontalHeader(ascent=820, descent=-210)
    fb.setupNameTable({"familyName": name, "styleName": "Regular",
                       "psName": name + "-Regular",
                       "uniqueFontIdentifier": name, "fullName": name,
                       "version": "Version 1.0"})
    fb.setupOS2(sTypoAscender=800, sTypoDescender=-200, sCapHeight=690,
                usWeightClass=400)
    fb.setupPost(italicAngle=0)
    fb.updateHead(created=3000000000, modified=3000000000)
    fb.font.recalcTimestamp = False
    table = newTable("cmap")
    table.tableVersion = 0
    table.tables = []
    for f in formats:
        sub = CmapSubtable.newSubtable(f)
        sub.platformID, sub.platEncID = {0: (1, 0), 4: (3, 1), 6: (0, 3),
                                         12: (3, 10)}[f]
        sub.language = 0
        sub.cmap = dict(cmap)
        if f == 0:
            sub.cmap = {k: v for k, v in cmap.items() if k < 256}
        if f == 6:
            sub.cmap = {k: v for k, v in cmap.items() if k < 128}
        if f == 12:
            sub.cmap[0x1D11E] = "clef"
        table.tables.append(sub)
    fb.font["cmap"] = table
    b = io.BytesIO()
    fb.font.save(b)
    return b.getvalue()


FONT = make_font()
blobs.append(("FONT_HEX", FONT.hex()))
pdfmetrics.registerFont(TTFont("PyGold", io.BytesIO(FONT)))
for fmts in ((0,), (6,), (4,), (12,)):
    data = make_font(fmts, "Fmt%d" % fmts[0])
    blobs.append(("FONT_HEX_%d" % fmts[0], data.hex()))
    f = TTFont("Fmt%d" % fmts[0], io.BytesIO(data))
    row("fontwidth", fmts[0], num(f.stringWidth("AB e\u20ac\u03b1\U0001d11eZ-",
                                                10)))

# ---- pictures ----


def png(mode, size, data, **kw):
    im = Image.new(mode, size)
    im.putdata(data)
    if "palette" in kw:
        im.putpalette(kw.pop("palette"))
    b = io.BytesIO()
    im.save(b, "PNG", **kw)
    return b.getvalue()


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(
        ">I", zlib.crc32(tag + data))


def raw_png(w, h, depth, kind, lace=0, extra=b""):
    """a PNG file with random bytes and all the filters"""
    chans = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[kind]
    passes = [(0, 0, 1, 1)]
    if lace:
        passes = [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4),
                  (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)]
    out = b""
    for x0, y0, dx, dy in passes:
        pw, ph = (w - x0 + dx - 1) // dx, (h - y0 + dy - 1) // dy
        if pw <= 0 or ph <= 0:
            continue
        for y in range(ph):
            n = (pw * chans * depth + 7) // 8
            out += bytes([y % 5]) + bytes(rnd.randrange(256)
                                          for _ in range(n))
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(
        ">IIBBBBB", w, h, depth, kind, 0, 0, lace)) + extra +
        chunk(b"IDAT", zlib.compress(out)) + chunk(b"IEND", b""))


pal = bytes(rnd.randrange(256) for _ in range(768))
pics = []
for depth, kind in ((1, 0), (2, 0), (4, 0), (8, 0), (8, 2), (16, 2), (1, 3),
                    (2, 3), (4, 3), (8, 3), (8, 4), (16, 4), (8, 6),
                    (16, 6)):
    for lace in (0, 1):
        ex = b""
        if kind == 3:
            ex = chunk(b"PLTE", pal[:3 << depth])
        pics.append(("%d/%d/%d" % (depth, kind, lace),
                     raw_png(11, 7, depth, kind, lace, ex)))
pics.append(("trns", raw_png(9, 6, 2, 3, 0, chunk(b"PLTE", pal[:12]) +
                             chunk(b"tRNS", b"\x00\x80"))))
for name, data in pics:
    r = ImageReader(io.BytesIO(data))
    rgb = r.getRGBData()
    alpha = r.mode
    im = Image.open(io.BytesIO(data))
    a = b""
    if im.mode in ("RGBA", "LA"):
        a = im.getchannel("A").tobytes()
    elif "transparency" in im.info:
        a = im.convert("RGBA").getchannel("A").tobytes()
    row("png", name, data.hex(), *r.getSize(), r.mode, rgb.hex(), a.hex())

JPEGS = {}
for mode in ("L", "RGB", "CMYK"):
    im = Image.new(mode, (9, 5))
    n = len(im.getbands())
    im.putdata([rnd.randrange(256) if n == 1 else
                tuple(rnd.randrange(256) for _ in range(n))
                for _ in range(45)])
    b = io.BytesIO()
    im.save(b, "JPEG", quality=20)
    JPEGS[mode] = b.getvalue()
    blobs.append(("JPEG_%s" % mode, b.getvalue().hex()))
PNG_ALPHA = pics[24][1]
blobs.append(("PNG_ALPHA", PNG_ALPHA.hex()))
PNG_RGB = pics[8][1]
blobs.append(("PNG_RGB", PNG_RGB.hex()))

# ---- whole files ----


def pdf(name, compression=0, size=(300, 400), **kw):
    def deco(fn):
        b = io.BytesIO()
        c = canvas.Canvas(b, pagesize=size, pageCompression=compression, **kw)
        fn(c)
        c.save()
        files.append((name, b.getvalue()))
        return fn
    return deco


@pdf("empty")
def _(c):
    c.showPage()


@pdf("text")
def _(c):
    c.setTitle("A title with (brackets)")
    c.setAuthor("Grüße €")
    c.setSubject("Ελληνικά")
    c.setKeywords(["one", "two"])
    c.setCreator("test")
    c.drawString(20, 380, "Hello, World (1\\2)")
    c.setFont("Times-Roman", 14)
    c.drawString(20, 360, "Grüße, 5 € α β ☎ ✈ end")
    c.setFont("Courier-Bold", 9.5, 11)
    c.drawRightString(280, 340, "right side")
    c.drawCentredString(150, 320, "in the middle", mode=2, charSpace=1.5,
                        wordSpace=2)
    c.drawRightString(280, 300, "a b c", charSpace=0.5, wordSpace=3)
    c.setFontSize(12)
    for i, s in enumerate(("1.25", "100", "(33)", "abc", "12.5%")):
        c.drawAlignedString(150, 280 - 14 * i, s)
    c.setFont("Symbol", 12)
    c.drawString(20, 200, "αβγ")
    c.setFont("ZapfDingbats", 12)
    c.drawString(20, 180, "✁✂")


@pdf("textobject")
def _(c):
    t = c.beginText(30, 350)
    t.setFont("Helvetica-Oblique", 11)
    t.textLine("first line")
    t.setFillColor(colors.red)
    t.textLines("""  three
       lines (x)
    here  """)
    t.moveCursor(10, 5)
    t.moveCursor(3, 4.5)
    t.textOut("some ")
    t.setRise(4)
    t.setRise(-3)
    t.textOut("raised")
    t.setRise(0)
    t.setCharSpace(1)
    t.setWordSpace(2.25)
    t.setHorizScale(90)
    t.setLeading(20)
    t.textLines(["with", "", "a list"])
    t.setFillGray(0.5)
    t.setStrokeColorRGB(0, 0.25, 1)
    t.setTextRenderMode(1)
    t.setTextTransform(1, 0.2, -0.2, 1, 40, 100)
    t.textLine("turned")
    t.setFillColorCMYK(0.1, 0.2, 0.3, 0.4)
    t.setFillColor(colors.Color(1, 0, 0, 0.5))
    t.setTextRenderMode(0)
    t.setXPos(12)
    t.textOut("done")
    c.drawText(t)
    row("textat", num(t.getX()), num(t.getY()))


@pdf("shapes")
def _(c):
    c.line(10, 10, 100, 100.5)
    c.lines([(1, 2, 3, 4), (5, 6, 7, 8)])
    c.grid([10, 20, 30], [40, 50, 60, 70])
    c.cross(50, 60, 10, 2)
    c.bezier(1, 2, 3, 4, 5, 6, 7, 8)
    c.setLineWidth(0.3)
    c.setLineCap(1)
    c.setLineJoin(2)
    c.setMiterLimit(5)
    c.setDash([3, 1.5], 2)
    c.arc(10, 10, 60, 40, 20, 200)
    c.setDash()
    c.rect(100, 100, 50, 60)
    c.setStrokeColor("blue")
    c.setFillColor("#ff8000")
    c.rect(100, 200, 50, 60, stroke=0, fill=1)
    c.ellipse(10, 200, 60, 260, fill=1)
    c.wedge(60, 200, 100, 240, 30, 300, stroke=1, fill=1)
    c.circle(200, 300, 25.5)
    c.roundRect(200, 100, 60, 70, 10, fill=1)
    c.roundRect(200, 200, 60, 70, [1, 0, 3, 4])
    p = c.beginPath()
    p.moveTo(10, 300)
    p.lineTo(50, 350)
    p.curveTo(60, 360, 70, 300, 80, 310)
    p.arcTo(80, 300, 100, 320, 0, -90)
    p.close()
    p.rect(1, 2, 3, 4)
    p.circle(20, 30, 4)
    c.drawPath(p, fill=1, stroke=0, fillMode=1)
    c.saveState()
    c.clipPath(p, stroke=0)
    c.restoreState()
    c._fillMode = 1
    c.rect(1, 1, 5, 5, fill=1)
    c.drawPath(p, stroke=0, fill=0)


@pdf("states")
def _(c):
    c.translate(10, 20)
    c.translate(5, 5)
    c.rotate(30)
    c.scale(2, 0.5)
    c.rect(0, 0, 10, 10)
    c.skew(10, 20)
    c.saveState()
    c.setFillColorCMYK(0.1, 0, 0.5, 0.25, 0.5)
    c.setFillAlpha(0.5)
    c.setStrokeAlpha(0.25)
    c.setStrokeColorCMYK(0, 1, 0, 0)
    c.setBlendMode("Multiply")
    c.setStrokeOverprint(True)
    c.setFillOverprint(True)
    c.setOverprintMask(True)
    c.rect(0, 0, 10, 10, fill=1)
    c.restoreState()
    c.setFillAlpha(0.5)
    c.setFillGray(0.25)
    c.setStrokeGray(0.75, 0.1)
    c.resetTransforms()
    c.rect(0, 0, 5, 5)
    c.showPage()
    spot = colors.CMYKColorSep(0.8, 0.1, 0, 0, spotName="MY BLUE",
                               density=0.5)
    c.setFillColor(spot)
    c.setStrokeColor(colors.PCMYKColor(10, 20, 30, 40, density=50))
    c.rect(1, 2, 3, 4, fill=1)
    c.setFillColor(colors.Color(0.1, 0.2, 0.3, 0.4), alpha=0.9)


@pdf("gradients")
def _(c):
    c.linearGradient(10, 10, 200, 300, (colors.red, colors.yellow))
    c.linearGradient(10, 10, 200, 300, (colors.red, colors.yellow,
                                        colors.blue), extend=False)
    c.radialGradient(100, 100, 50, (colors.red, colors.white, colors.blue),
                     (0.1, 0.8, 0.5))
    c.radialGradient(100, 100, 50, (colors.CMYKColor(1, 0, 0, 0),
                                    colors.CMYKColor(0, 0, 1, 0)), (0, 1))
    c.linearGradient(0, 0, 1, 1, (colors.red,))


@pdf("links", lang="en-GB")
def _(c):
    c.bookmarkPage("start")
    c.addOutlineEntry("Start (here)", "start", 0, 0)
    c.addOutlineEntry("Übung", "sub", 1, 1)
    c.addOutlineEntry("deep", "deep", 2)
    c.addOutlineEntry("Second", "second", 0)
    c.translate(10, 20)
    c.bookmarkHorizontal("sub", 5, 7)
    c.bookmarkHorizontalAbsolute("deep", 200)
    c.linkAbsolute("to second", "second", (1, 2, 30, 40))
    c.linkRect("rel", "second", (1, 2, 30, 40), relative=1, thickness=2,
               color=colors.green, dashArray=[3, 2])
    c.linkURL("http://example.com/a(b)", (5, 5, 50, 60))
    c.linkURL("other.pdf", (5, 5, 50, 60), relative=1, thickness=1,
              color=colors.red, kind="GoToR")
    c.textAnnotation("a note", (10, 10, 20, 20), relative=1)
    c.freeTextAnnotation("free", "/Helv 12 Tf", (10, 10, 20, 20))
    c.highlightAnnotation("high", (10, 10, 20, 20), Color=[1, 1, 0])
    c.showOutline()
    c.showPage()
    c.bookmarkPage("second", fit="FitR", left=1, top=2, bottom=3, right=4)
    c.bookmarkPage("h", fit="FitH", top=22)
    c.bookmarkPage("v", fit="FitV", left=21)
    c.bookmarkPage("x", fit="XYZ", left=21, top=5, zoom=2)
    c.line(1, 2, 3, 4)
    c.linkAbsolute("whole page", "start")
    c.linkAbsolute("h", "h", (1, 2, 3, 4))
    c.linkAbsolute("v", "v", (1, 2, 3, 4))
    c.linkAbsolute("x", "x", (1, 2, 3, 4))


@pdf("pages")
def _(c):
    c.setViewerPreference("HideToolbar", "true")
    c.setViewerPreference("PrintScaling", "None")
    c.addPageLabel(2, "ARABIC", 1, "p-")
    c.addPageLabel(0, "ROMAN_LOWER")
    c.addPageLabel(1, None, None, "cover")
    c.drawString(10, 10, "1")
    c.setPageTransition("Split", 2, 90, "V", "O")
    c.showPage()
    c.setPageTransition("Blinds")
    c.setPageRotation(90)
    c.setPageDuration(4)
    c.drawString(10, 10, "2")
    c.showPage()
    c.setPageTransition()
    c.setPageSize((500, 200.5))
    c.setCropBox((1, 2, 3, 4))
    c.setTrimBox((5, 6, 7, 8.5))
    c.drawString(10, 10, "3")
    c.addPostScriptCommand("%hi", 0)
    c.addPostScriptCommand("%hi", 1)
    c.addPostScriptCommand("%ho", 2)
    c.showFullScreen0()


@pdf("forms")
def _(c):
    c.drawString(10, 10, "before")
    c.beginForm("Stamp", 0, 0, 100, 50)
    c.setFont("Times-Bold", 20)
    c.drawString(5, 5, "stamp")
    c.beginForm("Inner form")
    c.rect(1, 1, 2, 2)
    c.endForm()
    c.doForm("Inner form")
    c.endForm()
    c.saveState()
    c.translate(20, 200)
    c.doForm("Stamp")
    c.restoreState()
    c.showPage()
    c.doForm("Stamp")


@pdf("topdown", bottomup=0)
def _(c):
    c.drawString(10, 10, "top")
    t = c.beginText(20, 30)
    t.textLines("a\nb")
    t.setTextTransform(1, 2, 3, 4, 5, 6)
    t.textLine("c")
    c.drawText(t)
    c.rect(5, 5, 10, 10)


@pdf("cropmarks", cropMarks=True)
def _(c):
    c.drawString(10, 10, "marks")
    c.linkAbsolute("x", "x", (1, 2, 3, 4))
    c.bookmarkPage("x")


@pdf("enforce", enforceColorSpace="CMYK")
def _(c):
    c.setFillColor(colors.CMYKColor(0.1, 0.2, 0.3, 0.4))
    c.rect(1, 2, 3, 4, fill=1)


@pdf("truetype")
def _(c):
    c.setFont("PyGold", 18)
    c.drawString(20, 300, "AB Áe €α")
    c.drawRightString(280, 280, "Á BA-𝄞")
    c.setFont("Helvetica", 10)
    c.drawString(20, 260, "AB")
    t = c.beginText(20, 200)
    t.setFont("PyGold", 10)
    t.textLine("BAZ")
    t.setFont("Helvetica", 10)
    t.textLine("and")
    c.drawText(t)


@pdf("compressed", 1)
def _(c):
    c.setFont("PyGold", 18)
    for i in range(30):
        c.drawString(20, 380 - 12 * i, "AB Áe %d" % i)
    c.drawImage(ImageReader(io.BytesIO(PNG_RGB)), 10, 10)


@pdf("pictures")
def _(c):
    for i, m in enumerate(JPEGS):
        name = "pygold%d.jpg" % i
        Path(name).write_bytes(JPEGS[m])
        c.drawImage(name, 10 + 50 * i, 300, 40, 30)
    Path("pygold.png").write_bytes(PNG_RGB)
    c.drawImage("pygold.png", 10, 10, mask=[0, 10, 20, 30, 40, 250])
    c.drawImage("pygold.png", 10, 10, mask="auto")
    a = ImageReader(io.BytesIO(PNG_ALPHA))
    c.drawImage(a, 10, 200, mask="auto")
    c.drawImage(a, 50, 200)
    c.drawImage(a, 50, 200, 100, 20, mask="auto",
                preserveAspectRatio=True, anchor="ne")
    for i, w in enumerate("sw s se w c e nw n ne".split()):
        c.drawImage(a, 100, 100, 50, 60 + i, preserveAspectRatio=True,
                    anchor=w)
        c.drawImage(a, 100, 100, -50, 60 + i, anchor=w,
                    anchorAtXY=True)


# ---- small functions ----


def attempt(fn):
    try:
        r = fn()
    except Exception as e:
        return "error: " + type(e).__name__
    return r


def small():
    from reportlab.lib import colors, pagesizes, styles, units, sequencer
    row("names", " ".join(sorted(
        n for n in colors.getAllNamedColors() if n[0] != "_")))
    texts = """red RED Red navy ReportLabBlue reportlabbluepcmyk #336699 #369
        0x336699 336699 #33669980 0x33669980 rgb(255,0,0) rgb(100%,50%,0%)
        rgba(255,0,0,0.5) rgba(10,20,30,50%) hsl(120,100%,50%)
        hsl(200,30%,70%) hsla(120,100%,50%,0.3) cmyk(0,0,1,0)
        cmyk(10%,20%,30%,40%) pcmyk(100,65,0,30) cmyka(0,1,0,0,0.5)
        Whiter(red,0.5) Blacker(red,0.5) Whiter(red) nosuch rgb(1,2)
        rgb(a,b,c) #12 #xyz hsl(120,100,50) transparent
        Color(1,0,0) CMYKColor(0,1,0,0)""".split()
    for t in texts:
        row("color", t, attempt(lambda: repr(colors.toColor(t))))
    for v, a in ((0x336699, 0), (0x33669980, 1), (0, 0), (0xffffff, 0)):
        row("hex", v, a, repr(colors.HexColor(v, hasAlpha=a)))
    make = [colors.Color(.2, .4, .6), colors.Color(1, 0, 0, .5),
            colors.Color(.3, .3, .3), colors.CMYKColor(.1, .2, .3, .4),
            colors.CMYKColor(0, 1, 0, 0, spotName="Hot", density=.7),
            colors.PCMYKColor(100, 65, 0, 30),
            colors.PCMYKColor(10, 20, 30, 40, density=50, spotName="S"),
            colors.CMYKColorSep(0, .5, 1, 0, spotName="Gold", density=.5),
            colors.PCMYKColorSep(0, 50, 100, 0, spotName="Gold")]
    for i, c in enumerate(make):
        row("repr", i, repr(c))
        row("hexval", i, c.hexval(), c.hexvala())
        row("bw", i, attempt(lambda: repr(colors.color2bw(c))))
        # in percent for the PCMYK colours
        row("alpha", i, attempt(lambda: repr(c.clone(
            alpha=25 if isinstance(c, colors.PCMYKColor) else .25))))
        row("whiter", i, attempt(lambda: repr(colors.Whiter(c, .3))))
        row("blacker", i, attempt(lambda: repr(colors.Blacker(c, .3))))
        for j, d in enumerate(make):
            row("mix", i, j, attempt(lambda: repr(
                colors.linearlyInterpolatedColor(c, d, 1, 5, 2))))
            row("dist", i, j, attempt(
                lambda: num(colors.colorDistance(c, d))))
            row("same", i, j, int(c == d))
            row("cdist", i, j, attempt(
                lambda: num(colors.cmykDistance(c, d))))
        if isinstance(c, colors.CMYKColor):
            for r in (0, 1):
                row("fader", i, r, "/".join(
                    repr(x) for x in c.fader(4, reverse=r)))
        for rule in "RGB CMYK SEP SEP_BLACK SEP_CMYK".split():
            fn = getattr(colors, "_enforce" + rule)
            row("enforce", i, rule, attempt(lambda: repr(fn(c))))
    for v in ((.1, .2, .3), (0, 0, 0), (1, 1, 1), (1, .5, 0)):
        row("rgb2cmyk", *map(num, v), *map(num, colors.rgb2cmyk(*v)))
        row("hsl2rgb", *map(num, v), *map(num, colors.hsl2rgb(*v)))
    for v in ((.1, .2, .3, .4), (0, 0, 0, 1), (1, 1, 0, .5)):
        row("cmyk2rgb", *map(num, v), *map(num, colors.cmyk2rgb(v)))
    for v in ((1, 0, 0), (.21, .4, .59), (0, 0, .1)):
        row("describe", *map(num, v),
            colors.describe(colors.Color(*v), mode=1))
    for t in ("A4 A0 letter LETTER legal B5 C6 TABLOID LEDGER "
              "ELEVENSEVENTEEN").split():
        for f in ("landscape", "portrait"):
            row("size", t, f, *map(num, getattr(pagesizes, f)(
                getattr(pagesizes, t))))
    for t in ("2.5cm", "1in", "10mm", "3pica", "12pt", "12", " 7 mm ",
              "1 inch", "-2cm", "3em", "x", "", "1i", "2.5 CM"):
        row("length", t, attempt(lambda: num(units.toLength(t))))
    for k in "1aAiI":
        for n in (0, 1, 4, 9, 26, 27, 52, 53, 703, 1994, 3999, -3):
            row("number", k, n, attempt(
                lambda: sequencer._type2formatter[k](n)))
    sheet = styles.getSampleStyleSheet()
    for n in ("Normal BodyText Italic Heading1 Heading2 Heading3 Heading4 "
              "Heading5 Heading6 Title Bullet Definition Code h1 title "
              "bu").split():
        s = sheet[n]
        row("sheet", n, s.name, s.fontName, num(s.fontSize),
            num(s.leading), num(s.leftIndent), num(s.firstLineIndent),
            s.alignment, num(s.spaceBefore), num(s.spaceAfter),
            num(s.bulletIndent), num(s.bulletFontSize))
    q = sequencer.Sequencer()
    ops = """n:|n:|n:Fig|t:Fig|d:Fig|n:|n:|d:|t:|f:Fig,A|N:Fig|T:Fig|
        f:Fig,i|N:Fig|f:Ch,I|c:Ch,Sec|n:Ch|n:Sec|n:Sec|N:Ch|t:Sec|n:Sec|
        r:Fig,7|n:Fig|r:Fig|n:Fig|F:%(Ch)s.%(Sec+)s|F:%(Ch+)s-%(Sec)s|
        F:%(New+)s %(New)s 100%%|F:none|r:|n:""".split("|")
    for op in ops:
        k, _, a = op.strip().partition(":")
        v = a.split(",")
        r = {
            "n": lambda: q.next(a or None), "t": lambda: q._this(a or None),
            "N": lambda: q.nextf(a or None),
            "T": lambda: q.thisf(a or None),
            "d": lambda: q.setDefaultCounter(a or None),
            "f": lambda: q.setFormat(*v), "c": lambda: q.chain(*v),
            "r": lambda: q.reset(v[0] or None, *map(int, v[1:])),
            "F": lambda: q.format(a)}[k]()
        row("seq", k, a, "" if r is None else r)


# ---- write ----


def main():
    small()
    out = ["{ Made by src/reportlab_goldens.py from reportlab 5.2.0. }", ""]
    out.append("const")
    for name, value in blobs:
        out.append("  %s =\n    %s;" % (name, pas(value)))
    out.append("")
    out.append("type")
    out.append("  TGoldFile = record")
    out.append("    Name, Data: string;")
    out.append("  end;")
    out.append("")
    out.append("const")
    out.append("  FILES: array[0..%d] of TGoldFile = (" % (len(files) - 1))
    out.append(",\n".join("    (Name: '%s'; Data:\n    %s)" % (n, pas(d))
                          for n, d in files) + ");")
    out.append("")
    out.append("  ROWS: array[0..%d] of string = (" % (len(rows) - 1))
    out.append(",\n".join("    " + pas(r) for r in rows) + ");")
    OUT.write_text("\n".join(out) + "\n")
    print(len(files), "files,", len(rows), "rows,", OUT.stat().st_size)


main()
