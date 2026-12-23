"""Generate units/fpc/ZipImport/zipimport_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/zipimport_goldens.py

The verbs are those of importlib_goldens.py, and these for archives:

    zip|COMMENT                 begins an archive
    add|NAME|DATA|METHOD|FLAGS  METHOD is stored, deflated (as one stored
                                block) or raw (DATA is compressed)
    addpyc|NAME|...             a .pyc file, with the arguments of 'pyc'; T in
                                them is the time of the entries
    write|PATH|BEFORE           writes it after the bytes BEFORE
    patch|PATH|OFFSET|DATA      changes bytes of a file, OFFSET from its end
    cut|PATH|N                  removes N bytes at the end of a file

All entries are of 2001-02-03 04:05:06."""

import builtins
import importlib
import marshal
import os
import shutil
import struct
import sys
import time
import zlib

import importlib_goldens as base
import netscript

zipimport = netscript.module('zipimport')

DOSTIME = 4 << 11 | 5 << 5 | 6 // 2
DOSDATE = (2001 - 1980) << 9 | 2 << 5 | 3


def binary(text):
    return text.encode('utf-8', 'surrogateescape')


class Runner(base.Runner):
    def close(self):
        super().close()
        zipimport._zip_directory_cache.clear()
        sys.path_hooks.insert(0, zipimport.zipimporter)

    def do_zip(self, comment=''):
        self.comment = binary(comment)
        self.body = b''
        self.central = b''
        self.count = 0
        return ''

    def do_add(self, name, text='', method='stored', flags='0'):
        self.add(name, binary(text), method, int(flags))
        return ''

    def add(self, name, data, method, flags):
        size, crc = len(data), zlib.crc32(data)
        if method == 'deflated':
            data = b'\x01' + struct.pack('<HH', size, size ^ 0xffff) + data
        elif method == 'raw':
            size = 0
        code = 0 if method == 'stored' else 8
        name = binary(name)
        head = struct.pack('<HHHHHLLLHH', 20, flags, code, DOSTIME, DOSDATE,
                           crc, len(data), size, len(name), 0)
        self.central += b'PK\x01\x02\x14\x00' + head + struct.pack(
            '<HHHLL', 0, 0, 0, 0, len(self.body)) + name
        self.body += b'PK\x03\x04' + head + name + data
        self.count += 1

    def do_addpyc(self, name, text, flags, a='0', b='0', tail=''):
        when = int(time.mktime((2001, 2, 3, 4, 5, 6, -1, -1, -1)))
        if a[0] == 'T':
            a = str(when + int(a[1:] or '0'))
        path = os.path.join(base.TEMP, 'temp.pyc')
        self.do_pyc('temp.pyc', text, flags, a, b, tail)
        with open(path, 'rb') as f:
            data = f.read()
        os.remove(path)
        self.add(name, data, 'stored', 0)
        return ''

    def do_write(self, path, before=''):
        end = b'PK\x05\x06' + struct.pack(
            '<HHHHLLH', 0, 0, self.count, self.count, len(self.central),
            len(self.body), len(self.comment))
        with open(os.path.join(base.TEMP, path), 'wb') as f:
            f.write(binary(before) + self.body + self.central + end +
                    self.comment)
        return ''

    def do_patch(self, path, offset, data):
        with open(os.path.join(base.TEMP, path), 'r+b') as f:
            f.seek(-int(offset), 2)
            f.write(binary(data))
        return ''

    def do_cut(self, path, count):
        path = os.path.join(base.TEMP, path)
        os.truncate(path, os.path.getsize(path) - int(count))
        return ''

    def do_importer(self, var, path=''):
        self.vars[var] = imp = zipimport.zipimporter(path)
        return '%r archive=%r prefix=%r' % (imp, imp.archive, imp.prefix)

    def do_names(self, var):
        # with < for the backslash of an escape, which looks like the path
        # separator of Windows
        return '\n'.join(repr(x).replace('\\', '<')
                         for x in self.vars[var]._files)

    def do_entry(self, var, name):
        """without the CRC, which the marshal format changes"""
        return repr(self.vars[var]._files[name][:-1])

    def do_dircache(self):
        return '\n'.join(map(repr, zipimport._zip_directory_cache))

    def do_dirclear(self):
        zipimport._zip_directory_cache.clear()
        return ''

    def do_invalid(self, var):
        self.vars[var].invalidate_caches()
        return ''

    def do_findin(self, var, name):
        self.vars['spec'] = spec = self.vars[var].find_spec(name)
        return self.do_spec('spec') if spec else 'None'


DEFLATED = zlib.compressobj(9, zlib.DEFLATED, -15)
DEFLATED = DEFLATED.compress(b"X = 'text text text text'") + DEFLATED.flush()
DEFLATED = ''.join('\\x%02x' % b for b in DEFLATED)

SCRIPT = r'''
= Modules in an archive
zip
add|a.py|X = 'a'\r\nY = 1\rZ = 2
add|p/|
add|p/__init__.py|X = 'p'
add|p/m.py|X = 'm'|deflated
add|p/q/__init__.py|from . import n
add|p/q/n.py|from ..m import X
add|c.py|DEFLATED|raw
add|ns/|
add|ns/x.py|X = 'x'
add|bare/y.py|X = 'y'
add|data/file.txt|some data
write|z.zip
path|<T>/z.zip
import|a
attrs|a
specof|a
repr|a
import|p.m
attrs|p
attrs|p.m
import|p.q
attrs|p.q
attrs|p.q.n
import|c
get|c|X
import|ns.x
attrs|ns
import|bare.y
import|nothing
import|p.nothing
import|a.x
cache
dircache
modules
reload|a
find|p.q.n
loader|l|of|a
call|l|has
call|l|get_filename|a
call|l|get_filename|p
call|l|get_filename|p.q
call|l|get_filename|b
call|l|is_package|a
call|l|is_package|p
call|l|is_package|b
call|l|get_source|a
call|l|get_source|p
call|l|get_source|c
call|l|get_source|b
call|l|get_code|a
call|l|get_code|p
call|l|get_code|b
call|l|get_data|data/file.txt
call|l|get_data|<T>/z.zip/data/file.txt
call|l|get_data|<T>/z.zip/data/none.txt
call|l|get_data|data
call|l|load_module|a
call|l|load_module|p
call|l|load_module|b
delmod|a
call|l|load_module|a
attrs|a
names|l
entry|l|a.py
entry|l|p/m.py
call|l|exec_module|a
end
= The path of an importer
zip
add|a/b/c.py|X = 1
add|a/b/|
add|a/|
write|z.zip
importer|i|<T>/z.zip
importer|i|<T>/z.zip/
importer|i|<T>/z.zip/a
importer|i|<T>/z.zip/a/b/
call|i|is_package|c
call|i|is_package|x.y.c
call|i|get_filename|c
call|i|get_data|a/b/c.py
call|i|get_data|c.py
findin|i|c
findin|i|x.c
findin|i|d
importer|i|<T>/z.zip/a
findin|i|b
findin|i|c
importer|i|<T>/z.zip/no/such
findin|i|c
importer|i|<T>/z.zip/a//b
importer|i|
importer|i|<T>
importer|i|<T>/none
importer|i|<T>/none/z.zip
importer|i|none.zip
importer|i|../z.zip
importer|i|../z.zip/a/b
findin|i|c
importer|i|/
dircache
path|<T>/z.zip/a/b
import|c
repr|c
path|<T>/z.zip/a
import|b.c
attrs|b
end
= Bytecode in an archive
zip
addpyc|a.pyc|X = 'compiled'|0|T|12
add|a.py|X = 'source'
addpyc|b.pyc|X = 'alone'|0|1|1
addpyc|p/__init__.pyc|X = 'package'|0|1|1
add|p/__init__.py|X = 'older source'
addpyc|early.pyc|X = 'compiled'|0|T-1|12
add|early.py|X = 'source'
addpyc|late.pyc|X = 'compiled'|0|T1|12
add|late.py|X = 'source'
addpyc|later.pyc|X = 'compiled'|0|T2|12
add|later.py|X = 'source'
addpyc|size.pyc|X = 'compiled'|0|T|13
add|size.py|X = 'source'
addpyc|stale.pyc|X = 'compiled'|0|T|13
addpyc|stale/__init__.pyc|X = 'compiled'|0|T|13
add|stale/__init__.py|
write|z.zip
path|<T>/z.zip
flag|verbose|1
import|a
flag|verbose|0
get|a|X
attrs|a
loader|l|of|a
call|l|get_source|a
call|l|get_filename|a
import|b
attrs|b
call|l|get_source|b
call|l|get_filename|b
import|p
attrs|p
import|early
get|early|X
import|late
get|late|X
import|later
get|later|X
repr|later
flag|verbose|1
import|size
flag|verbose|0
get|size|X
call|l|get_filename|size
import|stale
repr|stale
end
= Bytecode with a hash in an archive
zip
addpyc|a.pyc|X = 'compiled'|3|X = 'source'
add|a.py|X = 'source'
addpyc|b.pyc|X = 'compiled'|3|other
add|b.py|X = 'source'
addpyc|c.pyc|X = 'compiled'|1|other
add|c.py|X = 'source'
addpyc|d.pyc|X = 'compiled'|3|other
write|z.zip
path|<T>/z.zip
import|a
get|a|X
import|b
get|b|X
import|c
get|c|X
import|d
get|d|X
flag|check|always
reload|c
get|c|X
flag|check|never
reload|b
get|b|X
end
= Bad bytecode in an archive
zip
add|magic.pyc|short
add|both.pyc|short
add|both.py|X = 'source'
add|flags.pyc|\xcb\r\r\n\x08\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00N
add|eof.pyc|\xcb\r\r\n\x00\x00\x00\x00
addpyc|none.pyc||0|0|0|N
addpyc|unknown.pyc||0|0|0|\x01
add|empty.pyc|
addpyc|hash.pyc|X = 1|3|other
add|hash.py|raise ValueError('source')
write|z.zip
path|<T>/z.zip
import|magic
import|both
get|both|X
repr|both
import|flags
import|eof
import|none
import|unknown
import|empty
import|hash
modules
importer|i|<T>/z.zip
call|i|get_code|magic
call|i|get_filename|magic
call|i|get_source|magic
call|i|is_package|magic
call|i|load_module|magic
call|i|load_module|hash
findin|i|magic
end
= Bad archives
zip
add|a.py|X = 1
add|b.py|X = 2
write|z.zip
file|short.zip|PK
importer|i|<T>/short.zip
file|empty.zip|
importer|i|<T>/empty.zip
file|text.zip|this is a text and not an archive at all
importer|i|<T>/text.zip
path|<T>/text.zip
import|a
cache
write|c.zip
patch|c.zip|10|\xff\xff\x00\x00
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|6|\xff\xff\x00\x00
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|6|\x50
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|10|\x10
importer|i|<T>/c.zip
names|i
write|c.zip
patch|c.zip|44|\xff
dirclear
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|42|\xff
dirclear
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|40|\x01
dirclear
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|80|\xff
dirclear
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|122|\x00
dirclear
importer|i|<T>/c.zip
write|c.zip
patch|c.zip|72|\x00
dirclear
importer|i|<T>/c.zip
write|c.zip
cut|c.zip|1
dirclear
importer|i|<T>/c.zip
write|c.zip
cut|c.zip|22
dirclear
importer|i|<T>/c.zip
names|i
zip|a comment
add|a.py|X = 1
write|c.zip
dirclear
importer|i|<T>/c.zip
cut|c.zip|20
dirclear
importer|i|<T>/c.zip
end
= A bad entry
zip
add|a.py|X = 1
add|b.py|X = 2|deflated
add|c.py|\xff\xff\xff|raw
add|d.py|\x4b|raw
write|z.zip
importer|i|<T>/z.zip
call|i|get_code|c
call|i|get_code|d
entry|i|a.py
entry|i|b.py
rm|z.zip
call|i|get_code|b
call|i|is_package|b
file|z.zip|short
call|i|get_code|b
zip
add|a.py|X = 1
write|z.zip
patch|z.zip|111|PX
call|i|get_code|a
write|z.zip
cut|z.zip|75
call|i|get_code|a
end
= Archives after other data and with a comment
zip|PK\x05\x06 is in this comment, and it is a long one, longer than an end
add|a.py|X = 1
write|z.zip|#!/usr/bin/env python\n
path|<T>/z.zip
import|a
zip|this one is fine
add|b.py|X = 1
write|y.zip|#!/usr/bin/env python\n
path|<T>/y.zip
import|b
get|b|X
loader|l|of|b
entry|l|b.py
end
= Names in an archive
zip
add|\xfcber.py|X = 'cp437'
add|\xc3\xbcber.py|X = 'utf-8'|stored|2048
add|gr\x81n.py|X = 'cp437'
add|\x00\x01\x7f\x80\xe0\xff|
add|same.py|X = 'first'
add|same.py|X = 'second'
write|z.zip
path|<T>/z.zip
import|über
get|über|X
import|grün
import|same
get|same|X
loader|l|of|same
names|l
call|l|get_filename|über
zip
add|\xff.py|X = 1|stored|2048
write|y.zip
importer|i|<T>/y.zip
add|bytes.py|# \xff
end
= Archives that change
zip
add|a.py|X = 1
write|z.zip
path|<T>/z.zip
import|a
importer|i|<T>/z.zip
zip
add|b.py|X = 2
add|a.py|X = 'other'
write|z.zip
import|b
importer|j|<T>/z.zip
names|j
invalid|j
names|j
names|i
import|b
invalidate
import|b
reload|a
get|a|X
rm|z.zip
invalidate
dircache
names|i
import|c
invalid|i
names|i
write|z.zip
invalidate
import|b
dirclear
dircache
end
= Archives and namespace packages
zip
add|ns/|
add|ns/a.py|X = 'zip'
write|z.zip
file|dir/ns/b.py|X = 'dir'
zip
add|ns/|
add|ns/c.py|X = 'second zip'
add|top.py|import ns.a, ns.b, ns.c\nprint(ns.b.X)
write|y.zip
path|<T>/z.zip|<T>/dir|<T>/y.zip
import|top
attrs|ns
repr|ns
modules
end
= What zipimport says
flag|verbose|1
zip
add|a.py|X = 1|deflated
add|b.py|X = 1
write|z.zip
path|<T>/z.zip
import|a
import|b
loader|l|of|a
call|l|load_module|a
flag|verbose|2
import|c
call|l|get_code|b
call|l|get_filename|c
end
= Modules that fail in an archive
zip
add|boom.py|raise ValueError('boom')
add|gone.py|import sys\ndel sys.modules['gone']
write|z.zip
path|<T>/z.zip
import|boom
import|gone
importer|i|<T>/z.zip
call|i|load_module|boom
call|i|load_module|gone
modules
end
'''.replace('DEFLATED', DEFLATED)

if __name__ == '__main__':
    builtins.__import__ = importlib.__import__
    try:
        netscript.generate('ZipImport', Runner(), SCRIPT)
    finally:
        os.chdir('/')
        shutil.rmtree(base.TEMP, ignore_errors=True)
