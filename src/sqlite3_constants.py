"""Writes units/fpc/Sqlite3/sqlite3_constants.inc from CPython 3.12.

    python3.12 src/sqlite3_constants.py CPYTHON_MODULES_SQLITE_MODULE_C

The constants are the SQLITE_* names of the _sqlite3 module, with the
values of the SQLite that it was built with; ERROR_CODES is the
error_codes[] table of Modules/_sqlite/module.c, in its order."""

import os
import re
import sqlite3
import sys

src = open(sys.argv[1]).read()
i = src.index('error_codes[] = {')
j = src.index('};', i)
codes = [c for c in re.findall(r'DECLARE_ERROR_CODE\((\w+)\)', src[i:j])
         if hasattr(sqlite3, c)]
names = sorted(k for k in dir(sqlite3) if k.startswith('SQLITE_'))
L = ['{ Generated from the SQLITE_* names of CPython 3.12 _sqlite3 (module.c,',
     '  SQLite %s headers). Do not edit. }' % sqlite3.sqlite_version, '',
     'const']
for k in names:
    L.append('  %s = %d;' % (k, getattr(sqlite3, k)))
L += ['', 'type', '  TSqliteErrorCode = record', '    Name: string;',
      '    Value: Integer;', '  end;', '', 'const',
      '  { error_codes[] of module.c: pysqlite_error_name() searches it in'
      ' order }',
      '  ERROR_CODES: array[0..%d] of TSqliteErrorCode = (' % (len(codes) - 1)]
for k, c in enumerate(codes):
    L.append("    (Name: '%s'; Value: %s)%s"
             % (c, c, ',' if k < len(codes) - 1 else ''))
L.append('  );')
out = os.path.join(os.path.dirname(__file__), '..', 'units', 'fpc',
                   'Sqlite3', 'sqlite3_constants.inc')
with open(out, 'w') as f:
    f.write('\n'.join(L) + '\n')
