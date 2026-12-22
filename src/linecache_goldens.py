"""Generate units/fpc/LineCache/linecache_goldens.inc from CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/linecache_goldens.py

The steps are "verb|argument|...", as netscript.py writes them:

    file|NAME|CONTENT     writes a file in a new directory, whose name is
                          <dir> in the answers
    touch|NAME            changes only the time of the file
    line|NAME|N, lines|NAME, check|NAME, update|NAME, clear, cached|NAME
    lazy|NAME|MODULE      with a loader that knows some modules
    path|DIRECTORY...     the module search path
    encoding|CONTENT|NAME detect_encoding()"""

import io
import os
import shutil
import sys
import tempfile

import netscript

linecache = netscript.module('linecache')
tokenize = netscript.module('tokenize')
linecache.tokenize = tokenize


class Loader:
    def get_source(self, name):
        if name == 'none':
            return None
        if name == 'fails':
            raise ImportError(name)
        if name == 'empty':
            return ''
        return 'one %s\r\ntwo\rthree\x0bfour\x85five\u2028six\n\nseven' % name


class Named(io.BytesIO):
    name = ''


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.dir = tempfile.mkdtemp()
        self.path = sys.path
        self.end()

    def end(self):
        shutil.rmtree(self.dir)
        os.mkdir(self.dir)
        linecache.clearcache()
        sys.path = self.path
        return ''

    def full(self, name):
        return name.replace('<dir>', self.dir)

    def run(self, line):
        return super().run(line).replace(self.dir, '<dir>')

    def do_file(self, name, content=''):
        name = os.path.join(self.dir, name)
        os.makedirs(os.path.dirname(name), exist_ok=True)
        with open(name, 'wb') as f:
            f.write(content.encode('utf-8', 'surrogateescape'))
        return ''

    def do_touch(self, name):
        os.utime(self.full(name), (1000, 1000))
        return ''

    def do_remove(self, name):
        os.unlink(self.full(name))
        return ''

    def do_line(self, name, n):
        return repr(linecache.getline(self.full(name), int(n)))

    def do_lines(self, name=''):
        return repr(linecache.getlines(self.full(name)))

    def do_update(self, name):
        return repr(linecache.updatecache(self.full(name)))

    def do_check(self, name=None):
        linecache.checkcache(name and self.full(name))
        return ''

    def do_clear(self):
        linecache.clearcache()
        return ''

    def do_cached(self, name):
        return self.full(name) in linecache.cache

    def do_lazy(self, name, module=''):
        return linecache.lazycache(self.full(name), {
            '__name__': module, '__loader__': Loader()})

    def do_path(self, *names):
        sys.path = [self.full(n) for n in names]
        return ''

    def do_encoding(self, content='', name=''):
        f = Named if name else io.BytesIO
        f = f(content.encode('utf-8', 'surrogateescape'))
        if name:
            f.name = name
        return tokenize.detect_encoding(f.readline)[0]


SCRIPT = r'''
= Files
file|a.py|first\n  second \nthird
line|<dir>/a.py|1
line|<dir>/a.py|2
line|<dir>/a.py|3
line|<dir>/a.py|4
line|<dir>/a.py|0
line|<dir>/a.py|-1
lines|<dir>/a.py
cached|<dir>/a.py
file|crlf.py|one\r\ntwo\rthree\n\n
lines|<dir>/crlf.py
file|empty.py|
lines|<dir>/empty.py
cached|<dir>/empty.py
lines|<dir>/none.py
cached|<dir>/none.py
line|<dir>/none.py|1
lines|<dir>
lines|
lines|<stdin>
line|<string>|1
lines|a\x00b
clear
cached|<dir>/a.py
end
= Changes
file|a.py|one\n
line|<dir>/a.py|1
file|a.py|other\n
line|<dir>/a.py|1
check|<dir>/none.py
check|<dir>/a.py
cached|<dir>/a.py
line|<dir>/a.py|1
check|<dir>/a.py
cached|<dir>/a.py
touch|<dir>/a.py
check
cached|<dir>/a.py
line|<dir>/a.py|1
file|a.py|third one\n
update|<dir>/a.py
file|b.py|b\n
line|<dir>/b.py|1
remove|<dir>/a.py
check
cached|<dir>/a.py
cached|<dir>/b.py
line|<dir>/b.py|1
remove|<dir>/b.py
line|<dir>/b.py|1
update|<dir>/b.py
end
= Loaders
lazy|<dir>/mod.py|mod
lazy|<dir>/mod.py|mod
cached|<dir>/mod.py
check
check|<dir>/mod.py
lines|<dir>/mod.py
lazy|<dir>/mod.py|mod
check
line|<dir>/mod.py|2
lazy|<dir>/x.py|
lazy|<stdin>|mod
lazy||mod
lazy|<dir>/no.py|none
lines|<dir>/no.py
cached|<dir>/no.py
lazy|<dir>/no.py|mod
lazy|<dir>/bad.py|fails
lines|<dir>/bad.py
lazy|<dir>/e.py|empty
lines|<dir>/e.py
lazy|<dir>/real.py|mod
file|real.py|from the file\n
lines|<dir>/real.py
end
= The search path
file|lib/m.py|in lib\n
file|other/m.py|in other\n
file|other/n.py|only in other\n
path|<dir>/lib|<dir>/other
line|m.py|1
line|n.py|1
cached|n.py
line|o.py|1
line|/n.py|1
path
clear
line|n.py|1
path|<dir>
line|lib/m.py|1
end
= Encodings
file|l.py|# coding: latin-1\nx = '\xe9'\n
lines|<dir>/l.py
file|u.py|x = '\xc3\xa9'\n
lines|<dir>/u.py
file|bad.py|x = '\xe9'\n
lines|<dir>/bad.py
cached|<dir>/bad.py
file|bom.py|\xef\xbb\xbfx = '\xc3\xa9'\n
lines|<dir>/bom.py
file|k.py|#!/usr/bin/python\n# -*- coding: koi8-r -*-\n# \xc1\n
lines|<dir>/k.py
file|w.py|# coding: nosuch\nx\n
lines|<dir>/w.py
encoding|
encoding|x = 1\n
encoding|# coding: utf-8
encoding|# coding=UTF_8_foo
encoding|# -*- coding: Latin-1 -*-\n
encoding|# vim: set fileencoding=iso-8859-15 :\n
encoding|# coding: iso-latin-1-unix\n
encoding|x # coding: latin-1\n
encoding|\n# coding: latin-1\n
encoding|x\n# coding: latin-1\n
encoding|\n\n# coding: latin-1\n
encoding|  \t#coding:cp1252\n
encoding|# coding : latin-1\n
encoding|# coding: \n
encoding|\xef\xbb\xbf# coding: utf-8\n
encoding|\xef\xbb\xbf
encoding|\xef\xbb\xbfx
encoding|\xef\xbb\xbf# coding: latin-1\n
encoding|\xef\xbb\xbf# coding: latin-1\n|f.py
encoding|# coding: nosuch\n
encoding|# coding: nosuch\n|f.py
encoding|\xe9\n
encoding|\xe9\n|it's.py
encoding|#\n\xe9\n
encoding|x\n\xe9\n
end
'''

if __name__ == '__main__':
    netscript.generate('LineCache', Runner(), SCRIPT)
