"""Write units/fpc/PdfWriter/pdf_fontdata.inc from the package reportlab.

    python src/reportlab_fontdata.py

The names of the glyphs of the standard encodings, the widths of the glyphs
of the 14 standard fonts, and the characters that each encoding can write.
"""

import os
import sys

import reportlab
from reportlab.pdfbase import _fontdata, rl_codecs

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'PdfWriter',
                   'pdf_fontdata.inc')


def text(name, words, sep=' '):
    """A Pascal string constant of the words, in short lines."""
    lines, cur = [], ''
    for i, w in enumerate(words):
        piece = w + (sep if i + 1 < len(words) else '')
        if len(cur) + len(piece) > 70:
            lines.append(cur)
            cur = ''
        cur += piece
    lines.append(cur)
    body = ' +\n    '.join("'%s'" % x for x in lines)
    return '  %s =\n    %s;\n' % (name, body)


def main():
    rl_codecs.RL_Codecs.register()
    out = ['{ from reportlab %s, written by src/reportlab_fontdata.py }\n'
           % reportlab.Version, 'const']
    out.append('  { the names of the glyphs of the codes 0 to 255; - is '
               'none }')
    for enc in _fontdata.standardEncodings:
        vec = _fontdata.encodings[enc]
        assert len(vec) == 256
        out.append(text('VEC_' + enc[:-8].upper(), [n or '-' for n in vec]))
    out.append('  { the characters an encoding can write: character, code; '
               'in hex }')
    for enc in _fontdata.standardEncodings:
        words = []
        for cp in range(0x10000):
            if 0xD800 <= cp < 0xE000:
                continue
            try:
                b = chr(cp).encode(enc)
            except UnicodeEncodeError:
                continue
            words.append('%04X%02X' % (cp, b[0]))
        out.append(text('MAP_' + enc[:-8].upper(), words, ''))
    out.append('  { the widths of the glyphs }')
    seen, faces = {}, []
    for face in _fontdata.standardFonts:
        w = _fontdata.widthsByFontGlyph[face]
        key = tuple(sorted(w.items()))
        if key not in seen:
            seen[key] = 'WID_' + face.upper().replace('-', '_')
            out.append(text(seen[key], ['%s %d' % x for x in key]))
        faces.append((face, seen[key]))
    out.append('type')
    out.append('  TFaceData = record')
    out.append('    Name, Family: string;')
    out.append('    Bold, Italic, Ascent, Descent: Integer;')
    out.append('    Widths: string;')
    out.append('  end;\n')
    out.append('const')
    out.append('  FACES: array[0..%d] of TFaceData = (' % (len(faces) - 1))
    for i, (face, wid) in enumerate(faces):
        fam, b, it = _fontdata.standardFontAttributes[face]
        asc, desc = _fontdata.ascent_descent[face]
        out.append("    (Name: '%s'; Family: '%s';" % (face, fam))
        out.append('      Bold: %d; Italic: %d; Ascent: %d; Descent: %d;'
                   % (b, it, asc, desc))
        out.append('      Widths: %s)%s'
                   % (wid, ',' if i + 1 < len(faces) else ');'))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('\n'.join(out) + '\n')
    print('wrote', os.path.normpath(OUT))


if __name__ == '__main__':
    sys.exit(main())
