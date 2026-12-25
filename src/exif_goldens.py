#!/usr/bin/env python3
"""The names of the EXIF tags from the package exifread, and small pictures
written by pillow with what exifread reads from them, for the unit Exif.

    python3 src/exif_goldens.py tags > units/fpc/Exif/exif_tags.inc
    python3 src/exif_goldens.py > units/fpc/Exif/exif_goldens.inc
"""
import io
import struct
import sys
from importlib.metadata import version

import exifread
from exifread.tags import exif as names
from PIL import Image
from PIL.TiffImagePlugin import IFDRational as R


def quoted(s, step=60):
    s = s.replace("'", "''") if step != 60 else s
    parts = [s[i:i + step] for i in range(0, len(s), step)] or ['']
    return "'" + "' +\n    '".join(parts) + "'"


def tables():
    print('{ from exifread %s, written by src/exif_goldens.py }\n'
          % version('exifread'))
    print('type\n  TTagName = record\n    Id: Word;\n    Name: string;\n'
          '  end;\n  TMeaning = record\n    Id: Word;\n    Value: Int64;\n'
          '    Text: string;\n  end;\n\nconst')
    meanings = []
    for label, table in (('EXIF_NAMES', names.EXIF_TAGS),
                         ('GPS_NAMES', names.GPS_TAGS),
                         ('INTEROP_NAMES', names.INTEROP_TAGS)):
        rows = []
        for tag, (name, extra) in sorted(table.items()):
            rows.append("    (Id: $%04X; Name: '%s')" % (tag, name))
            if isinstance(extra, dict):
                meanings += [(tag, v, t) for v, t in sorted(extra.items())]
        print('  %s: array[0..%d] of TTagName = (' % (label, len(rows) - 1))
        print(',\n'.join(rows) + ');\n')
    print('  MEANINGS: array[0..%d] of TMeaning = (' % (len(meanings) - 1))
    print(',\n'.join('    (Id: $%04X; Value: %d; Text:\n      %s)' % (
        tag, v, quoted(t, 61)) for tag, v, t in meanings) + ');')


def picture(form, order, tags, exif, gps, **more):
    image = Image.new('RGB', (8, 8), (200, 30, 30))
    e = Image.Exif()
    e.endian = order
    for k, v in tags.items():
        e[k] = v
    if exif:
        e.get_ifd(0x8769).update(exif)
    if gps:
        e.get_ifd(0x8825).update(gps)
    out = io.BytesIO()
    image.save(out, form, exif=e, **more)
    return out.getvalue()


def by_hand(order):
    """what pillow does not write: signs, floats, a second directory"""
    rows = [
        (0x010F, 2, 5, b'Acme\0'),
        (0x0112, 3, 1, struct.pack(order + 'Hxx', 6)),
        (0x011A, 5, 1, struct.pack(order + 'II', 5, 0)),
        (0x0102, 3, 3, struct.pack(order + 'HHH', 8, 8, 8)),
        (0x7777, 9, 2, struct.pack(order + 'ii', -5, 7)),
        (0x7778, 6, 3, struct.pack(order + 'bbbx', -1, 2, -128)),
        (0x7779, 10, 2, struct.pack(order + 'iiii', -4, 6, 9, 3)),
        (0x777A, 1, 60, bytes(range(60))),
        (0x777B, 99, 1, b'\0\0\0\0'),
        (0x777C, 8, 1, struct.pack(order + 'hxx', -300)),
        (0x9286, 7, 12, b'ASCII\0\0\0' + b'hey '),
    ]
    second = [(0x0100, 4, 1, struct.pack(order + 'I', 160)),
              (0x0103, 3, 1, struct.pack(order + 'Hxx', 6))]

    def directory(at, rows, after):
        body = struct.pack(order + 'H', len(rows))
        room = at + 2 + 12 * len(rows) + 4
        far = b''
        for tag, kind, count, data in rows:
            body += struct.pack(order + 'HHI', tag, kind, count)
            if len(data) <= 4:
                body += data.ljust(4, b'\0')
            else:
                body += struct.pack(order + 'I', room + len(far))
                far += data + b'\0' * (len(data) % 2)
        end = room + len(far)
        return body + struct.pack(order + 'I', end if after else 0) + far

    head = (b'II' if order == '<' else b'MM') + struct.pack(
        order + 'HI', 42, 8)
    first = directory(8, rows, True)
    return head + first + directory(8 + len(first), second, False)


def main():
    book = {0x010F: 'Canon', 0x0110: 'Canon EOS-5', 0x011A: R(300, 1),
            0x011B: R(300, 1), 0x0128: 2, 0x0112: 1,
            0x0131: 'Adobe Photoshop CS2 Windows',
            0x0132: '2008:03:09 22:00:01', 0x013B: 'Frank Noort',
            0x8298: 'Frank Noort'}
    taken = {0x9000: b'0220', 0x9003: '2002:10:28 11:05:09',
             0xA420: '2BF3A9E97BC886678DE12E6EB8835720',
             0x829A: R(1, 125), 0x829D: R(28, 10), 0x8827: 200,
             0x9209: 25, 0x9207: 5, 0xA403: 1, 0x920A: R(50, 1),
             0x9204: R(-1, 3), 0x9101: b'\1\2\3\0', 0xA001: 1,
             0x9286: b'ASCII\0\0\0a remark'}
    japan = {0: b'\2\2\0\0', 1: 'N', 2: (R(32), R(4), R(4349, 100)),
             3: 'E', 4: (R(131), R(28), R(328, 100)), 5: b'\0', 6: R(0)}
    lima = {1: 'S', 2: (R(12), R(2), R(3552, 100)), 3: 'W',
            4: (R(77), R(1), R(4152, 100)), 5: b'\1', 6: R(35, 2),
            7: (R(17), R(5), R(9)), 0x1D: '2024:05:06'}
    files = [
        ('book.jpg', picture('JPEG', '<', book, taken, japan)),
        ('lima.jpg', picture('JPEG', '>', book, None, lima)),
        ('lima.png', picture('PNG', '>', book, taken, lima)),
        ('book.webp', picture('WEBP', '<', book, None, japan)),
        ('hand_i.tif', by_hand('<')), ('hand_m.tif', by_hand('>')),
        ('plain.jpg', picture('JPEG', '<', {}, None, None)),
    ]
    print('{ exifread %s and pillow %s, written by src/exif_goldens.py }\n'
          % (version('exifread'), version('pillow')))
    print('type\n  TPicture = record\n    Name, Hex, Tags: string;\n  end;\n')
    print('const\n  PICTURES: array[0..%d] of TPicture = (' % (
        len(files) - 1))
    rows = []
    for name, data in files:
        # exifread expects a mark in WebP that pillow does not write, so it
        # gets the TIFF that is inside
        bare = data[data.index(b'EXIF') + 8:] if 'webp' in name else data
        tags = exifread.process_file(io.BytesIO(bare), details=True,
                                     extract_thumbnail=False)
        text = ''.join('%s=%s|' % (k, v) for k, v in tags.items())
        assert "'" not in text
        rows.append("    (Name: '%s'; Hex:\n    %s;\n    Tags:\n    %s)" % (
            name, quoted(data.hex()), quoted(text)))
    print(',\n'.join(rows) + ');')


if sys.argv[1:] == ['tags']:
    tables()
else:
    main()
