"""Makes the tables of the Brotli decoder from the C sources.

    python3 src/brotli_tables.py <folder of brotli-1.2.1>

Writes units/fpc/Brotli/brotli_tables.inc: the dictionary of RFC 7932
(c/common/dictionary_inc.h), compressed with zlib and in base64, and the
transforms (c/common/transform.c).
"""

import base64
import re
import sys
import zlib
from pathlib import Path

OUT = Path(__file__).parent.parent / "units/fpc/Brotli/brotli_tables.inc"
common = Path(sys.argv[1]) / "c/common"


def without_comments(text):
    return re.sub(r"/\*.*?\*/", "", text, flags=re.S)


def c_string(text):
    """The value of a C literal, which may be in several pieces."""
    pieces = re.findall(r'"((?:[^"\\]|\\.)*)"', text)
    out = bytearray()
    for piece in pieces:
        for m in re.finditer(r"\\x([0-9a-f]{2})|\\([0-7]{1,3})|\\(.)|(.)",
                             piece, re.S):
            if m[1]:
                out.append(int(m[1], 16))
            elif m[2]:
                out.append(int(m[2], 8))
            elif m[3]:
                out += {"n": b"\n", "t": b"\t", '"': b'"', "\\": b"\\",
                        "'": b"'"}[m[3]]
            else:
                out += m[4].encode()
    return bytes(out)


def numbers(values, indent="    "):
    lines, line = [], indent
    for i, value in enumerate(values):
        item = str(value) + ("," if i + 1 < len(values) else "")
        if len(line) + len(item) > 76:
            lines.append(line.rstrip())
            line = indent
        line += item + " "
    lines.append(line.rstrip())
    return "\n".join(lines)


source = (common / "dictionary_inc.h").read_text()
body = source[source.index("{") + 1:source.rindex("}")]
if '"' in body:
    words = c_string(body)
else:
    words = bytes(map(int, re.findall(r"\d+", body)))
assert len(words) == 122784
packed = base64.b64encode(zlib.compress(words, 9)).decode()
lines = [packed[i:i + 72] for i in range(0, len(packed), 72)]

source = without_comments((common / "transform.c").read_text())
text = c_string(re.search(r"kPrefixSuffix\[217\] =(.*?);", source, re.S)[1])
text += b"\0"
assert len(text) == 217
places = [int(x, 16) for x in re.findall(r"0x[0-9A-F]+", re.search(
    r"kPrefixSuffixMap\[50\] = \{(.*?)\}", source, re.S)[1])]
assert len(places) == 50
header = without_comments((common / "transform.h").read_text())
kinds = {name: int(n) for name, n in re.findall(
    r"(BROTLI_TRANSFORM_\w+) = (\d+)", header)}
triplets = [kinds[x] if x in kinds else int(x) for x in re.search(
    r"kTransformsData\[\] = \{(.*?)\}", source,
    re.S)[1].replace(",", " ").split()]
assert len(triplets) == 3 * 121

with OUT.open("w", encoding="utf-8", newline="\n") as f:
    f.write("{ Made by src/brotli_tables.py from brotli 1.2.1. }\n\nconst\n")
    f.write("  { kBrotliDictionaryData, with zlib and in base64 }\n")
    f.write("  DICTIONARY_DATA: array[0..%d] of string[72] = (\n    "
            % (len(lines) - 1))
    f.write(",\n    ".join("'%s'" % x for x in lines) + ");\n")
    f.write("  { kPrefixSuffix: strings with their lengths before them }\n")
    f.write("  PREFIX_SUFFIX: array[0..216] of Byte = (\n%s);\n"
            % numbers(text))
    f.write("  { kPrefixSuffixMap }\n")
    f.write("  PREFIX_SUFFIX_MAP: array[0..49] of Byte = (\n%s);\n"
            % numbers(places))
    f.write("  { kTransformsData: prefix, type and suffix }\n")
    f.write("  TRANSFORMS: array[0..362] of Byte = (\n%s);\n"
            % numbers(triplets))
print("wrote", OUT.name)
