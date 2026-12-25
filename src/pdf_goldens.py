#!/usr/bin/env python3
"""The tables of PdfReader from the package pypdf, and small PDF files made
by reportlab and pikepdf with what pypdf reads from them.

    python3 src/pdf_goldens.py tables > units/fpc/PdfReader/pdf_tables.inc
    python3 src/pdf_goldens.py > units/fpc/PdfReader/pdf_goldens.inc
"""
import io
import sys
from importlib.metadata import version

from pypdf import PdfReader
from pypdf._codecs import charset_encoding
from pypdf._codecs.adobe_glyphs import adobe_glyphs
from pypdf._codecs.core_font_metrics import CORE_FONT_METRICS


def tables():
    print('{ from pypdf %s, written by src/pdf_goldens.py }\n\nconst'
          % version('pypdf'))
    for name, key in (('WIN_ANSI', '/WinAnsiEncoding'),
                      ('MAC_ROMAN', '/MacRomanEncoding'),
                      ('STANDARD', '/StandardEncoding'),
                      ('PDF_DOC', '/PDFDocEncoding')):
        codes = [ord(c) if isinstance(c, str) and len(c) == 1 else 0
                 for c in charset_encoding[key]]
        assert len(codes) == 256
        print('  %s: array[0..255] of Word = (' % name)
        lines = [', '.join('$%04X' % c for c in codes[i:i + 8])
                 for i in range(0, 256, 8)]
        print('    ' + ',\n    '.join(lines) + ');\n')
    print('type\n  TGlyph = record\n    Name: string;\n    Code: Word;\n'
          '  end;\n\nconst')
    rows = []
    for name, value in sorted(adobe_glyphs.items()):
        c = ord(value) if len(value) == 1 else 0
        if (0x20 <= c < 0x250 or 0x2C6 <= c <= 0x2DD or 0x370 <= c < 0x460
                or 0x2010 <= c < 0x2030 or 0x2030 <= c < 0x2300
                or 0x2500 <= c < 0x2600 or 0xFB00 <= c < 0xFB05):
            rows.append("    (Name: '%s'; Code: $%04X)" % (
                name.lstrip('/'), c))
    rows.sort()
    print('  GLYPHS: array[0..%d] of TGlyph = (' % (len(rows) - 1))
    print(',\n'.join(rows) + ');\n')
    print('  { of the characters 32 to 126, in thousandths }')
    for label, name in (('HELVETICA', 'Helvetica'),
                        ('HELVETICA_BOLD', 'Helvetica-Bold'),
                        ('TIMES', 'Times-Roman'),
                        ('TIMES_BOLD', 'Times-Bold')):
        widths = CORE_FONT_METRICS[name].character_widths
        row = [str(widths.get(chr(c), widths.get('default', 500)))
               for c in range(32, 127)]
        lines = [', '.join(row[i:i + 12]) for i in range(0, len(row), 12)]
        print('  %s: array[32..126] of Word = (' % label)
        print('    ' + ',\n    '.join(lines) + ');\n')



def quoted(s, step=66):
    s = s.replace("'", "''")
    parts = [s[i:i + step] for i in range(0, len(s), step)] or ['']
    return "'" + "' +\n    '".join(parts) + "'"


def by_reportlab():
    from PIL import Image
    from reportlab.lib.utils import ImageReader
    from reportlab.pdfbase import pdfmetrics
    from reportlab.pdfbase.ttfonts import TTFont
    from reportlab.pdfgen import canvas
    pdfmetrics.registerFont(TTFont('Vera', 'Vera.ttf'))
    out = io.BytesIO()
    c = canvas.Canvas(out, pagesize=(300, 200), invariant=1)
    c.setTitle('Netz \u00dcbersicht \u2013 \u0416')
    c.setAuthor('A (B) \\ C')
    c.setSubject('routers')
    c.setKeywords('one, two')
    c.setFont('Helvetica', 12)
    c.drawString(20, 170, 'Hello router, na\u00efve caf\u00e9')
    c.drawString(20, 150, 'left')
    c.drawString(120, 150, 'right')
    c.setFont('Times-Bold', 10)
    c.drawString(20, 130, 'Price (net): 5 \u20ac')
    text = c.beginText(20, 110)
    text.setFont('Courier', 9)
    text.textLines('interface eth0\n  no shutdown')
    c.drawText(text)
    c.setFont('Vera', 11)
    c.drawString(20, 70, 'Vera \u00e9\u00e1dek \u03a9')
    c.showPage()
    c.beginForm('stamp')
    c.setFont('Helvetica-Bold', 8)
    c.drawString(0, 0, 'in a form')
    c.endForm()
    c.saveState()
    c.translate(30, 40)
    c.doForm('stamp')
    c.restoreState()
    rgb = Image.new('RGB', (4, 3), (250, 10, 20))
    rgb.putpixel((1, 1), (1, 2, 3))
    c.drawImage(ImageReader(rgb), 10, 100, 40, 30)
    c.saveState()
    c.rotate(90)
    c.setFont('Helvetica', 8)
    c.drawString(20, -200, 'up the side')
    c.restoreState()
    c.showPage()
    c.save()
    return out.getvalue()


XMP = """<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?>
<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF
 xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description
 rdf:about="" xmlns:dc="http://purl.org/dc/elements/1.1/"
 xmlns:pdf="http://ns.adobe.com/pdf/1.3/"
 xmlns:xmp="http://ns.adobe.com/xap/1.0/" pdf:Producer="by hand">
<dc:title><rdf:Alt><rdf:li xml:lang="x-default">A title</rdf:li></rdf:Alt>
</dc:title><dc:creator><rdf:Seq><rdf:li>Ann</rdf:li><rdf:li>Bo</rdf:li>
</rdf:Seq></dc:creator><xmp:CreateDate>2024-05-06T07:08:09Z</xmp:CreateDate>
</rdf:Description></rdf:RDF></x:xmpmeta>
<?xpacket end="w"?>"""


def by_pikepdf(data):
    import pikepdf
    from pikepdf import Array, Dictionary, Name, Stream
    pdf = pikepdf.open(io.BytesIO(data))
    root = pdf.Root
    root.Metadata = Stream(pdf, XMP.encode(), Type=Name.Metadata,
                           Subtype=Name.XML)
    root.PageLayout = Name.TwoColumnLeft
    page = pdf.pages[1].obj
    palette = Stream(pdf, bytes([0, 1, 1, 0]), Width=2, Height=2,
                     Type=Name.XObject, Subtype=Name.Image,
                     BitsPerComponent=8, ColorSpace=Array(
                         [Name.Indexed, Name.DeviceRGB, 1,
                          b'\xff\0\0\0\0\xff']))
    grey = Stream(pdf, b'\0\x40\x80\xff', Width=2, Height=2,
                  Type=Name.XObject, Subtype=Name.Image, BitsPerComponent=8,
                  ColorSpace=Name.DeviceGray)
    page.Resources.XObject.Pal = palette
    page.Resources.XObject.Grey = grey
    out = io.BytesIO()
    pdf.save(out, object_stream_mode=pikepdf.ObjectStreamMode.generate,
             compress_streams=True, recompress_flate=True,
             deterministic_id=True)
    return out.getvalue()


def by_hand():
    """no compression, odd spellings, and a table that is wrong"""
    code = (b"BT /F1 10 Tf 12 TL 20 100 Td [(Wo) 20 (rd) -400 (gap)] TJ\n"
            b"(two\\\nlines \\101\\) ) ' 5 0 (third) \" T* <666f7572> Tj ET\n"
            b"BI /W 1 /H 1 /BPC 8 /CS /G ID \x01 EI\n"
            b"BT /F2 10 Tf 1 0 0 1 20 20 Tm (ab\\001) Tj ET")
    objects = [
        b'<</Type/Catalog/Pages 2 0 R>>',
        b'<</Type/Pages/Kids[3 0 R 3 0 R]/Count 2/MediaBox[0 0 200 120]'
        b'/Rotate 90/Resources<</Font<</F1 5 0 R/F2 6 0 R>>>>>>',
        b'<</Type/Page/Parent 2 0 R/Contents 4 0 R>>',
        b'<</Length 7 0 R>>stream\r\n' + code + b'\r\nendstream',
        b'<</Type/Font/Subtype/Type1/BaseFont/Helvetica'
        b'/Encoding/WinAnsiEncoding>>',
        b'<</Type/Font/Subtype/Type1/BaseFont/Odd#20Name/FirstChar 97'
        b'/Widths[500 500]/Encoding<</Differences[1/uni20AC 97/alpha'
        b'/Euro]>>>>',
        str(len(code)).encode(),
        b'<</Title(old % \\050 way)/Author<FEFF0041006E006E>'
        b"/CreationDate(D:20080916084343-07'00')/N 5 /B true>>",
    ]
    out = b'%PDF-1.4\n%\xe2\xe3\xcf\xd3\n'
    for i, o in enumerate(objects):
        out += b'%d 0 obj\n%s\nendobj\n' % (i + 1, o)
    return out + (b'trailer <</Root 1 0 R/Info 8 0 R/Size 9>>\n'
                  b'startxref\n99999\n%%EOF\n')


def main():
    first = by_reportlab()
    files = [('reportlab', first), ('streams', by_pikepdf(first)),
             ('hand', by_hand())]
    print('{ pypdf %s, reportlab %s, pikepdf %s; written by '
          'src/pdf_goldens.py }\n' % tuple(
              version(x) for x in ('pypdf', 'reportlab', 'pikepdf')))
    print('type\n  TFile = record\n    Name, Hex: string;\n'
          '    Info, Words: string;\n  end;\n')
    print('const\n  FILES: array[0..%d] of TFile = (' % (len(files) - 1))
    rows = []
    for name, data in files:
        r = PdfReader(io.BytesIO(data))
        info = ''.join('%s=%s|' % (k[1:], str(v).lstrip('/')) for k, v in r.metadata.items())
        words = '|'.join(' '.join(p.extract_text().split()) for p in r.pages)
        rows.append("    (Name: '%s'; Hex:\n    %s;\n    Info:\n    %s;\n"
                    "    Words:\n    %s)" % (
                        name, quoted(data.hex()),
                        quoted(info.encode().hex()),
                        quoted(words.encode().hex())))
        print(name, info, words, sep='\n', file=sys.stderr)
    print(',\n'.join(rows) + ');')


if sys.argv[1:] == ['tables']:
    tables()
else:
    main()
