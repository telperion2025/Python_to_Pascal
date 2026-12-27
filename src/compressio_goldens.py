"""Generate CPython 3.12 goldens for the files of bz2 and lzma.

Scripts of small steps are run here, and test_CompressIO.pas runs the same
steps with units/fpc/Bz2X and units/fpc/Lzma. A step is a word with
arguments; its result is one line, or the class and the text of the
exception. Writes units/fpc/CompressIO/compressio_goldens.inc.

Run: python3.12 -I src/compressio_goldens.py
"""
import bz2
import io
import lzma
import os
import random
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gzipfile_goldens import newline, optional, payload, show  # noqa: E402
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(HERE, '..', 'units', 'fpc', 'CompressIO',
                   'compressio_goldens.inc')
MODULES = {'bz2': bz2, 'lzma': lzma}


def filters(text):
    """id:key=value:...;id... or - for None"""
    if text == '-':
        return None
    chain = []
    for part in text.split(';'):
        number, *options = part.split(':')
        spec = {'id': int(number)}
        for option in options:
            key, value = option.split('=')
            spec[key] = int(value)
        chain.append(spec)
    return chain


def number(text):
    return None if text == '-' else int(text)


class Unseekable(io.BytesIO):
    def seekable(self):
        return False


class Machine:
    def __init__(self):
        self.buf = io.BytesIO()
        self.f = self.d = None

    def fill(self, data):
        self.buf = io.BytesIO(data)
        return ''

    def set(self, f):
        self.f = f
        return type(f).__name__

    def file(self, module, where, mode, options):
        """BZ2File or LZMAFile; options are the level or the four of lzma"""
        target = self.buf if where == 'buf' else where
        if module == 'bz2':
            return bz2.BZ2File(target, mode,
                               compresslevel=int(options[0] if options else 9))
        if not options:
            return lzma.LZMAFile(target, mode)
        return lzma.LZMAFile(
            target, mode, format=number(options[0]), check=int(options[1]),
            preset=number(options[2]), filters=filters(options[3]))

    def step(self, line):
        word, *a = line.split(' ')
        f = self.f
        if word == 'new':
            return self.fill(payload(a[0]) if a else b'')
        if word == 'pack':
            return self.fill(self.buf.getvalue() +
                             MODULES[a[0]].compress(payload(a[1])))
        if word == 'more':
            return self.fill(self.buf.getvalue() + payload(a[0]))
        if word == 'cut':
            return self.fill(self.buf.getvalue()[:-int(a[0])])
        if word == 'flip':
            data = bytearray(self.buf.getvalue())
            data[-int(a[0])] ^= int(a[1])
            return self.fill(data)
        if word == 'start':
            return str(self.buf.seek(0))
        if word == 'pipe':      # the buffer as a file that cannot seek
            self.buf = Unseekable(self.buf.getvalue())
            return ''
        if word == 'buf':
            data = self.buf.getvalue()
            return show(MODULES[a[0]].decompress(data))
        if word == 'exact':
            return show(self.buf.getvalue())
        if word == 'file':
            return self.set(self.file(a[0], a[1], a[2].replace('EMPTY', ''),
                                      a[3:]))
        if word == 'open':
            return self.set(MODULES[a[0]].open(
                self.buf if a[1] == 'buf' else a[1], a[2],
                encoding=optional(a[3]), errors=optional(a[4]),
                newline=newline(a[5])))
        if word in ('read', 'read1', 'readline', 'peek'):
            return show(getattr(f, word)(int(a[0])))
        if word == 'readinto':
            b = bytearray(int(a[0]))
            n = f.readinto(b)
            return '%d %s' % (n, show(bytes(b[:n])))
        if word == 'lines':
            return ' '.join(show(x) for x in f)
        if word == 'readlines':
            return ' '.join(show(x) for x in f.readlines(int(a[0])))
        if word == 'writelines':
            return str(f.writelines([payload(x) for x in a]))
        if word == 'all':
            return show(f.read())
        if word == 'write':
            return str(f.write(payload(a[0])))
        if word == 'text':
            return ascii(f.read())
        if word == 'puttext':
            return str(f.write(a[0].replace('~', '\n')))
        if word == 'seek':
            return str(f.seek(int(a[0]), int(a[1])))
        if word in ('tell', 'flush', 'close', 'readable', 'writable',
                    'seekable'):
            return str(getattr(f, word)())
        if word == 'closed':
            return str(f.closed)
        if word == 'fileno':
            return str(f.fileno() > 2)
        if word == 'disk':
            with open(a[1], 'rb') as g:
                return show(MODULES[a[0]].decompress(g.read()))
        if word == 'decoder':   # a decompressor; its input is the buffer
            if a[0] == 'bz2':
                self.d = bz2.BZ2Decompressor()
            else:
                self.d = lzma.LZMADecompressor(
                    int(a[1]), number(a[2]), filters(a[3]))
            return type(self.d).__name__
        if word == 'feed':      # so many bytes of the buffer, max_length
            data = self.d.decompress(self.buf.read(int(a[0])), int(a[1]))
            return '%s %s %s %s' % (show(data), self.d.eof,
                                    self.d.needs_input,
                                    show(self.d.unused_data))
        if word == 'check':
            return str(self.d.check)
        if word == 'compress':  # lzma.compress into the buffer
            data = lzma.compress(payload(a[0]), int(a[1]), int(a[2]),
                                 number(a[3]), filters(a[4]))
            self.fill(data)
            return show(data)
        if word == 'decompress':
            return show(lzma.decompress(self.buf.getvalue(), int(a[0]),
                                        number(a[1]), filters(a[2])))
        if word == 'encode':
            return show(lzma._encode_filter_properties(filters(a[0])[0]))
        if word == 'decode':
            spec = lzma._decode_filter_properties(int(a[0]), payload(a[1]))
            return ' '.join('%s=%d' % x for x in sorted(spec.items()))
        raise SystemError(line)


def outcome(machine, line):
    try:
        return machine.step(line)
    except (OSError, ValueError, EOFError, lzma.LZMAError,
            OverflowError) as e:
        return '!%s: %s' % (type(e).__name__, e)


# the same for both modules; % is the name of the module
BOTH = """
new
file % buf w
write one~two~
write three*3
writelines ~a~ b
tell
readable
writable
seekable
flush
read 1
peek 1
read1 1
readline 1
readlines -1
readinto 3
lines
seek 0 0
fileno
closed
close
closed
close
write x
writelines
writelines a
tell
readable
seek 0 0
read 1
fileno
buf %
start
file % buf r
readable
writable
seekable
peek 1
read 2
tell
readline -1
readline 2
readinto 5
read1 3
read1 -1
read 5
seek 1 0
seek 3 1
read 3
seek -4 2
all
seek -90 1
readlines 4
readlines -1
seek 0 5
seek 0 0
lines
write x
writelines a
flush
close
read 1
readlines 1
lines
peek 0
new
pack % ab~*30000
pack % cd~*5
more junk
file % buf rb
read 100000
all
seek 89995 0
readline -1
peek 5
read1 20
tell
new junk
file % buf r
read 1
read 1
close
new
file % buf r
read 1
new
pack % hello*50
cut 5
file % buf r
read 10
all
new
pack % hello*50
flip 20 255
file % buf r
all
new
pack % hello*50
pipe
file % buf r
seekable
read 3
seek 0 0
all
file % f1.x wb
fileno
write first~
close
file % f1.x ab
write second~
close
disk % f1.x
file % f1.x x
file % f2.x xb
write third
close
file % f2.x r
fileno
all
file % missing.x r
file % f1.x rt
file % f1.x EMPTY
file % f1.x r+
file % f1.x U
open % f3.x wt utf-8 None LF
puttext grün~x~
close
open % f3.x rt utf-8 None None
text
close
open % f3.x at latin-1 None CRLF
puttext grün~
close
disk % f3.x
open % f3.x rt utf-8 None None
text
close
open % f3.x rt utf-8 replace EMPTY
text
close
open % f3.x rb None None None
readline -1
close
open % f3.x rbt None None None
open % f3.x rb utf-8 None None
open % f3.x rb None strict None
open % f3.x rb None None LF
new
open % buf wt ascii None LF
puttext abc
close
buf %
new
""".strip()

HAND = """
file bz2 buf w 0
file bz2 buf r 10
file bz2 buf w 1
write a
close
exact
file lzma buf r 1 -1 - -
file lzma buf r - 4 - -
file lzma buf r - -1 6 -
file lzma buf r 3 -1 - -
file lzma buf r 3 -1 - 33
file lzma buf w 0 -1 - -
file lzma buf w 9 -1 - -
file lzma buf w 2 4 - -
file lzma buf w - -1 99 -
file lzma buf w - -1 6 33
new
file lzma buf w 2 -1 9 -
write abc*100
close
exact
start
file lzma buf r
all
start
file lzma buf r 1 -1 - -
all
new
file lzma buf w - 0 2147483657 -
write abc*100
close
exact
new
file lzma buf w 3 -1 - 3:dist=5;33:preset=6
write abcde*100
close
exact
start
file lzma buf r 3 -1 - 3:dist=5;33:preset=6
all
compress x*30 1 -1 - -
compress x*30 1 1 0 -
compress x*30 1 10 9 -
compress x*30 1 3 - -
compress x*30 1 16 - -
compress x*30 1 0 4294967295 -
compress x*30 1 0 4294967296 -
compress x*30 2 -1 5 -
compress x*30 2 -1 77 -
compress x*30 2 -1 - 4611686018427387905:lc=2:lp=1:pb=1
decompress 0 - -
decompress 2 - -
decompress 1 - -
compress x*30 2 -1 - 33
compress x*30 2 -1 - 3;4611686018427387905
compress x*30 1 -1 - 4611686018427387905
compress x*30 1 -1 - 33:dict_size=65536:nice_len=32:mf=3:depth=5:mode=1
decompress 0 - -
compress x*30 1 -1 - 33:lc=9
compress x*30 1 -1 - 33:preset=22
compress x*30 1 -1 - 3:dist=300;33
compress x*30 1 -1 - 3;4;33
decompress 1 - -
decompress 1 1000 -
decompress 1 - 33
decompress 3 1000 33
decompress 3 - -
decompress 7 - -
compress x*30 1 -1 - 3;4;5;33
compress x*30 1 -1 - 3;4;5;6;33
compress x*30 1 -1 - 3
compress x*30 1 -1 - 77
compress x*30 3 -1 - -
compress x*30 3 -1 3 -
compress x*30 3 4 - 33
compress x*30 3 -1 - 7:start_offset=4;33
decompress 3 - 7:start_offset=4;33
decompress 3 - 33
decompress 3 - 78
encode 33
encode 33:dict_size=1048576
encode 33:preset=1
encode 4611686018427387905
encode 4611686018427387905:lc=1:lp=2:pb=0:dict_size=5000
encode 4611686018427387905:lc=8
encode 3
encode 3:dist=256
encode 3:dist=0
encode 4
encode 4:start_offset=5
encode 6:start_offset=16
encode 77
decode 33 =16
decode 33 =ff
decode 33 =
decode 4611686018427387905 =5d00008000
decode 4611686018427387905 =ff00008000
decode 3 =00
decode 3 =ff
decode 5 =
decode 5 =10000000
decode 7 =1000
decode 77 =00
new
pack lzma hello*3000
more tail
decoder lzma 0 - -
check
feed 5 -1
check
feed 10 -1
check
feed 20 10
feed 0 10
feed 0 100
feed 1000 0
feed 0 20000
feed 0 1
new
compress a 2 -1 - -
decoder lzma 0 - -
feed 100 -1
check
decoder lzma 2 - -
check
decoder lzma 3 - 33
check
decoder lzma 1 5 -
feed 0 -1
new
compress abc 1 0 - -
decoder lzma 1 - -
feed 1 0
feed 40 3
check
feed 100 -1
new
pack bz2 hello*3000
more tail
decoder bz2
feed 5 -1
feed 20 10
feed 1000 10
feed 0 100
feed 0 0
feed 0 20000
feed 0 1
""".strip()


def random_script(rng):
    name = rng.choice(['bz2', 'lzma'])
    lines = ['new']
    for _ in range(rng.randint(1, 3)):
        if rng.random() < 0.3:
            data = '=' + rng.randbytes(rng.randint(1, 80)).hex()
        else:
            data = rng.choice(['ab~*%d', 'hello_world~*%d']) % rng.choice(
                [1, 7, 300, 3000, 20000])
        lines.append('pack %s %s' % (name, data))
    damage = rng.random()
    if damage < 0.1:
        lines.append('cut %d' % rng.randint(1, 30))
    elif damage < 0.2:
        lines.append('more =' + rng.randbytes(rng.randint(1, 30)).hex())
    lines.append('file %s buf r' % name)
    for _ in range(rng.randint(3, 14)):
        op = rng.choice(['read', 'read', 'read1', 'readline', 'readinto',
                         'seek', 'seek', 'tell', 'peek'])
        if op == 'seek':
            whence = rng.choice([0, 0, 1, 2])
            low = 0 if whence == 0 else -3000
            op += ' %d %d' % (rng.randint(low, 30000) //
                              rng.choice([1, 1, 50]), whence)
        elif op != 'tell':
            op += ' %d' % rng.choice([0, 1, 5, 50, 1000, 9000, 40000])
        lines.append(op)
    return lines + ['all']


def main():
    rng = random.Random(20261227)
    lines = []
    for name in MODULES:
        lines += BOTH.replace('%', name).split('\n')
    lines += HAND.split('\n')
    for _ in range(80):
        lines += random_script(rng)
    machine = Machine()
    pairs = []
    old = os.getcwd()
    with tempfile.TemporaryDirectory() as tmp:
        os.chdir(tmp)
        try:
            for line in lines:
                pairs.append((line, outcome(machine, line)))
        finally:
            os.chdir(old)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/compressio_goldens.py from CPython %s '
                '(liblzma %s).\n  Do not edit. Steps and their results. }'
                '\n\nconst\n  CioSteps: array[0..%d, 0..1] of string = (\n' % (
                    sys.version.split()[0], '5', len(pairs) - 1))
        f.write(',\n'.join('    (%s,\n    %s)' % (pas(a), pas(b))
                           for a, b in pairs))
        f.write(');\n')
    print(len(pairs), 'steps')
    return pairs


if __name__ == '__main__':
    done = main()
    if '-v' in sys.argv:
        for pair in done:
            print(ascii('%s -> %s' % pair)[:200])
