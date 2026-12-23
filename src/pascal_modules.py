"""Writes units/fpc/PascalModules/ported_modules.inc: the modules of the
standard library that a unit of units/fpc ports, with the unit, from the
table of src/fpc_coverage.py.

    python3.12 src/pascal_modules.py

IsPackage is whether CPython 3.12's module is a package.
"""

import importlib.util
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fpc_coverage  # noqa: E402

OUT = os.path.join(fpc_coverage.ROOT, 'units', 'fpc', 'PascalModules',
                   'ported_modules.inc')


def main():
    rows = sorted((m, v[0].split('/')[0])
                  for m, v in fpc_coverage.REPO_MODULES.items())
    lines = ['{ The modules of the standard library that units of units/fpc',
             '  port, and the unit of each; written by src/pascal_modules.py',
             '  from src/fpc_coverage.py and CPython %s. Do not edit. }' %
             sys.version.split()[0], '',
             'const',
             '  PORTED_MODULES: array[0..%d] of TPortedModule = (' %
             (len(rows) - 1)]
    for i, (m, u) in enumerate(rows):
        sep = ',' if i < len(rows) - 1 else ''
        spec = importlib.util.find_spec(m)
        pkg = spec is not None and spec.submodule_search_locations is not None
        lines.append("    (Name: '%s'; UnitName: '%s'; IsPackage: %s)%s" %
                     (m, u, pkg, sep))
    lines.append('  );')
    with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')
    print(len(rows), 'modules')


if __name__ == '__main__':
    main()
