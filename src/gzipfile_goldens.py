"""Generate CPython 3.12 goldens for GzipFile, open and python -m gzip.

Scripts of small steps are run here, and test_GzipX.pas runs the same
steps with units/fpc/GzipX. A step is a word with arguments; its result is
one line, or the class and the text of the exception. Writes
units/fpc/GzipX/gzipfile_goldens.inc.

Run: python3.12 -I src/gzipfile_goldens.py
"""
import gzip
import io
import os
import random
import re
import sys
import tempfile
import warnings
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(HERE, '..', 'units', 'fpc', 'GzipX',
                   'gzipfile_goldens.inc')


def show(data):
    """Bytes as hex; long ones as their length and sum."""
    if len(data) <= 60:
        return data.hex() or '-'
    return '%d:%08x' % (len(data), zlib.crc32(data))


def payload(arg):
    """text*count, or =hex"""
    if arg.startswith('='):
        return bytes.fromhex(arg[1:])
    text, _, count = arg.partition('*')
    return text.encode().replace(b'~', b'\n') * int(count or 1)


def optional(arg):
    return None if arg == 'None' else arg.replace('EMPTY', '')


def newline(arg):
    return {'None': None, 'EMPTY': '', 'LF': '\n', 'CRLF': '\r\n'}[arg]


class Machine:
    def __init__(self):
        self.buf = io.BytesIO()
        self.f = self.raw = None

    def set(self, f):
        self.f = f
        return type(f).__name__

    def target(self, arg):
        return self.buf if arg == 'buf' else self.raw

    def step(self, line):
        word, *a = line.split(' ')
        f = self.f
        if word == 'new':       # a new buffer with these bytes
            self.buf = io.BytesIO(payload(a[0]) if a else b'')
            return ''
        if word == 'pack':      # append a gzip member to the buffer
            self.buf.seek(0, 2)
            self.buf.write(gzip.compress(payload(a[0]), 6, mtime=int(a[1])))
            self.buf.seek(0)
            return ''
        if word == 'more':      # append plain bytes to it
            self.buf.seek(0, 2)
            self.buf.write(payload(a[0]))
            self.buf.seek(0)
            return ''
        if word == 'cut':       # drop its last bytes
            data = self.buf.getvalue()[:-int(a[0])]
            self.buf = io.BytesIO(data)
            return ''
        if word == 'flip':      # change the byte at this place from the end
            data = bytearray(self.buf.getvalue())
            data[-int(a[0])] ^= int(a[1])
            self.buf = io.BytesIO(data)
            return ''
        if word == 'start':
            return str(self.buf.seek(0))
        if word == 'buf':       # what a reader finds in the buffer
            data = self.buf.getvalue()
            return '%s %s' % (data[:10].hex(), show(gzip.decompress(data)))
        if word == 'exact':     # its bytes, the same with the same zlib only
            return show(self.buf.getvalue())
        if word == 'raw':       # a file object of open()
            self.raw = open(a[0], a[1])
            return ''
        if word == 'rawclose':
            self.raw.close()
            return ''
        if word == 'gz':        # GzipFile(name, mode, level, fileobj, mtime)
            return self.set(gzip.GzipFile(
                optional(a[1]), optional(a[2]), int(a[3]),
                self.target(a[0]), None if a[4] == 'None' else int(a[4])))
        if word == 'file':      # GzipFile(name, mode, level, mtime=mtime)
            return self.set(gzip.GzipFile(a[0], optional(a[1]), int(a[2]),
                                          mtime=int(a[3])))
        if word == 'open':      # gzip.open(...)
            return self.set(gzip.open(
                self.buf if a[0] == 'buf' else a[0], a[1], 9,
                optional(a[2]), optional(a[3]), newline(a[4])))
        if word in ('read', 'read1', 'readline', 'peek'):
            return show(getattr(f, word)(int(a[0])))
        if word == 'readinto':
            b = bytearray(int(a[0]))
            n = f.readinto(b)
            return '%d %s' % (n, show(bytes(b[:n])))
        if word == 'lines':
            return ' '.join(show(x) for x in f)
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
        if word in ('tell', 'rewind', 'flush', 'close', 'readable',
                    'writable', 'seekable', 'isatty'):
            return str(getattr(f, word)())
        if word == 'flushmode':
            return str(f.flush(int(a[0])))
        if word in ('closed', 'mode', 'mtime'):
            return str(getattr(f, word))
        if word == 'name':
            return ascii(f.name)
        if word == 'fileno':
            return str(f.fileno() > 2)
        if word == 'repr':
            return re.sub(r'( at)? 0x[0-9a-f]+', '', repr(f))
        if word == 'disk':      # what is in this file
            with open(a[0], 'rb') as g:
                data = g.read()
            if data[:2] == b'\x1f\x8b':
                data = gzip.decompress(data)
            return show(data)
        if word == 'head':      # the first bytes of this file
            with open(a[0], 'rb') as g:
                return g.read(int(a[1])).hex()
        if word == 'put':       # write a file as it is
            with open(a[0], 'wb') as g:
                g.write(payload(a[1]))
            return ''
        if word == 'exists':
            return str(os.path.exists(a[0]))
        if word == 'command':   # python -m gzip; the buffer is the input
            return self.command(a)
        raise SystemError(line)

    def command(self, args):
        class Std:
            def __init__(self, buffer):
                self.buffer = buffer
        out, err, text = io.BytesIO(), io.StringIO(), io.StringIO()
        code = 0
        text.buffer = out
        old = sys.argv, sys.stdin, sys.stdout, sys.stderr
        sys.argv = ['/x/gzip.py'] + args
        sys.stdin, sys.stdout, sys.stderr = Std(self.buf), text, err
        try:
            gzip.main()
        except SystemExit as e:
            code = e.code
            if isinstance(code, str):
                err.write(code + '\n')
                code = 1
        finally:
            sys.argv, sys.stdin, sys.stdout, sys.stderr = old
        data = out.getvalue()
        if data[:2] == b'\x1f\x8b':
            data = data[:4] + data[8:10] + gzip.decompress(data)
        return ascii((code, text.getvalue(), show(data), err.getvalue()))


def outcome(machine, line):
    with warnings.catch_warnings(record=True) as seen:
        warnings.simplefilter('always')
        try:
            result = machine.step(line)
        except zlib.error as e:
            result = '!error: %s' % e
        except (OSError, ValueError, EOFError, AttributeError,
                LookupError) as e:
            result = '!%s: %s' % (type(e).__name__, e)
    for w in seen:
        if w.category is not ResourceWarning:
            result += ' [%s: %s]' % (w.category.__name__, w.message)
    return result


HAND = """
new
gz buf None wb 9 0
name
mode
readable
writable
seekable
isatty
write hello*3
tell
write =00ff41
flush
seek 30 0
seek 4 1
tell
seek 3 0
seek 0 2
read 4
read1 4
peek 4
readline 4
rewind
mtime
repr
closed
fileno
close
close
closed
repr
write x
tell
flush
seek 0 0
read 1
fileno
readable
buf
exact
start
gz buf None rb 9 None
mtime
name
mode
writable
isatty
peek 1
mtime
read 5
tell
seek 2 0
read 4
seek -3 1
read 4
seek 0 2
read 4
seek -4 2
read 40
seek 100 0
tell
seek -1 0
seek 0 5
rewind
read1 -1
rewind
readinto 7
readline 3
lines
write abc
flush
repr
fileno
close
closed
read 1
readline 1
peek 1
seek 0 0
tell
lines
new
pack one~two~~three 1700000000
pack ~four 0
more =0000000000
pack end*5 4294967295
gz buf shown.gz rb 9 None
name
readline -1
readline 2
readline -1
mtime
lines
mtime
tell
rewind
lines
new
gz buf some/dir/data.txt.gz wb 1 1234567890
name
close
exact
new
gz buf data.gz.gz w 6 1
close
exact
new
gz buf .gz wb 0 1
close
exact
new
gz buf Größe.gz wb 9 1
close
exact
new
gz buf 漢字.gz wb 9 1
name
close
exact
new
gz buf None wb -1 0
write hello*2000
close
exact
gz buf None wb 10 0
gz buf None wb -2 0
gz buf None wt 9 0
gz buf None rU 9 0
gz buf None z 9 0
gz buf None xb 9 0
close
new
gz buf None None 9 0
all
new hello
gz buf None rb 9 0
read 1
read 0
new =1f
gz buf None rb 9 0
read 1
new =1f8b08
gz buf None rb 9 0
read 1
new =1f8b0900000000000000
gz buf None rb 9 0
read 1
new =1f8b08000000000000ff
gz buf None rb 9 0
read 1
new =1f8b08040000000000ff0500
gz buf None rb 9 0
read 1
new =1f8b08080000000000ff4142
gz buf None rb 9 0
read 1
new =1f8b08000000000000ffffff
gz buf None rb 9 0
read 1
read 1
new
pack abc*100 0
flip 8 1
gz buf None rb 9 0
read 299
read 2
new
pack abc*100 0
flip 8 128
gz buf None rb 9 0
all
new
pack abc*100 0
flip 4 1
gz buf None rb 9 0
all
new
pack abc*100 0
cut 3
gz buf None rb 9 0
read 299
read 299
new
pack abc*100 0
cut 9
gz buf None rb 9 0
read 100
all
new
pack abc*100 0
more junk
gz buf None rb 9 0
read 100
read 200
read 1
new
pack ab~*50000 0
gz buf None rb 9 0
read 10
peek 1
read1 100000
read1 100000
seek 140000 0
readline -1
all
raw w1.bin wb
gz raw None None 9 0
name
write from~a~file
fileno
repr
close
rawclose
disk w1.bin
head w1.bin 17
raw w1.bin rb
gz raw None None 9 None
name
repr
lines
close
rawclose
raw w1.bin rb
gz raw None wb 9 0
rawclose
raw w1.bin ab
gz raw other.name ab 9 5
write more
close
rawclose
disk w1.bin
file f1.gz wb 9 0
name
write first~
fileno
repr
close
head f1.gz 13
file f1.gz ab 9 0
write second~
close
disk f1.gz
file f1.gz None 9 0
mode
name
lines
close
file f1.gz xb 9 0
file f2.gz x 9 0
write third
close
disk f2.gz
file f3.gz wb 12 0
exists f3.gz
file missing.gz rb 9 0
file missing.gz r+w 9 0
open f4.gz wt None None LF
puttext one~two~
close
disk f4.gz
open f4.gz rt None None None
text
close
open f4.gz at latin-1 None LF
puttext grün~
close
disk f4.gz
open f4.gz rt utf-8 None None
text
close
open f4.gz rt utf-8 replace None
text
close
open f4.gz rt latin-1 None EMPTY
text
close
open f5.gz wt utf-16 None CRLF
puttext a~b~
close
disk f5.gz
open f5.gz xt utf-8 None None
open f5.gz rbt None None None
open f5.gz rb utf-8 None None
open f5.gz rb None strict None
open f5.gz rb None None LF
open f5.gz qt None None None
open f5.gz rt nonsense None None
open f5.gz r None None None
all
new
pack x~y~z 0
open buf rt utf-8 None None
text
close
new
open buf wb None None None
write abc
close
start
open buf rb None None None
all
new
gz buf None wb 9 0
write abc
flushmode 0
flushmode 2
flushmode 3
flushmode 4
write def
close
exact
new
gz buf None wb 9 0
flushmode 4
flushmode 2
close
closed
new
gz buf None wb 9 0
write a*32767
write b
write c
write d*70000
tell
seek 200000 0
close
buf
exact
new
gz buf None wb 0 0
write abc~*100000
close
exact
put p1.txt plain*1000
command p1.txt
disk p1.txt.gz
put p2.txt.gz junk
command -d p2.txt
command -d p1.txt.gz
disk p1.txt
new some~input*20
command
new some~input*20
command -
new some~input*20
command --fast
new some~input*20
command --best -
new
pack packed*9 0
command -d
new
pack packed*9 0
command --decompress -
command --best --fast
command --nonsense
command -h
""".strip().split('\n')


def random_script(rng):
    lines = ['new']
    names = 'ab~*%d', 'hello_world~*%d', '=%s'
    if rng.random() < 0.5:
        for _ in range(rng.randint(1, 3)):
            if rng.random() < 0.3:
                data = '=' + rng.randbytes(rng.randint(1, 80)).hex()
            else:
                data = rng.choice(names[:2]) % rng.choice(
                    [1, 7, 300, 3000, 20000])
            lines.append('pack %s %d' % (data, rng.randrange(2 ** 32)))
            if rng.random() < 0.3:
                lines.append('more =' + '00' * rng.randint(1, 9))
        damage = rng.random()
        if damage < 0.1:
            lines.append('cut %d' % rng.randint(1, 12))
        elif damage < 0.2:
            lines.append('flip %d %d' % (rng.randint(1, 8),
                                         1 << rng.randrange(8)))
        lines.append('gz buf None rb 9 None')
        for _ in range(rng.randint(3, 14)):
            op = rng.choice(['read', 'read', 'read1', 'readline', 'readinto',
                             'seek', 'seek', 'tell', 'rewind', 'mtime',
                             'peek'])
            if op in ('read', 'read1', 'readline', 'readinto', 'peek'):
                op += ' %d' % rng.choice([0, 1, 5, 50, 1000, 9000, 40000])
            elif op == 'seek':
                whence = rng.choice([0, 0, 1, 2])
                low = 0 if whence == 0 else -3000
                op += ' %d %d' % (rng.randint(low, 30000) //
                                  rng.choice([1, 1, 50]), whence)
            lines.append(op)
        lines.append(rng.choice(['all', 'lines', 'close']))
        if lines[-1] == 'lines':
            lines[-1] = 'all'
    else:
        lines.append('gz buf %s wb %d %d' % (
            rng.choice(['None', 'a.gz', 'b']), rng.randint(-1, 9),
            rng.randrange(2 ** 32)))
        for _ in range(rng.randint(1, 10)):
            r = rng.random()
            if r < 0.6:
                lines.append('write ' + rng.choice(names[:2]) %
                             rng.choice([1, 7, 300, 3000, 20000]))
            elif r < 0.7:
                lines.append('write =' +
                             rng.randbytes(rng.randint(1, 80)).hex())
            elif r < 0.8:
                lines.append('seek %d 1' % rng.choice([0, 9, 40000]))
            else:
                lines.append(rng.choice(['tell', 'flush', 'flushmode 3',
                                         'flushmode 1']))
        lines += ['close', 'buf', 'exact']
    return lines


def main():
    rng = random.Random(20261227)
    lines = list(HAND)
    for _ in range(120):
        lines += random_script(rng)
    machine = Machine()
    pairs = []
    os.environ['COLUMNS'] = '80'
    old = os.getcwd()
    with tempfile.TemporaryDirectory() as tmp:
        os.chdir(tmp)
        try:
            for line in lines:
                pairs.append((line, outcome(machine, line)))
        finally:
            os.chdir(old)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/gzipfile_goldens.py from CPython %s '
                '(zlib %s).\n  Do not edit. Steps and their results. }\n\n'
                'const\n  GzSteps: array[0..%d, 0..1] of string = (\n' % (
                    sys.version.split()[0], zlib.ZLIB_RUNTIME_VERSION,
                    len(pairs) - 1))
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
