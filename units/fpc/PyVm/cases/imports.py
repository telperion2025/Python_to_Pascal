def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

import sys
print('import sys name', sys.__name__)
print('import sys version_info', sys.version_info[0])

import builtins
print('import builtins name', builtins.__name__)
print('import builtins has len', hasattr(builtins, 'len'))

# absolute import
import pkg_imports
print('import pkg name', pkg_imports.__name__)
print('import pkg version', pkg_imports.__version__)
print('import pkg value_a', pkg_imports.value_a)
print('import pkg value_b', pkg_imports.value_b)
print('import pkg all', pkg_imports.__all__)

# from import
from pkg_imports import value_a, value_b
print('from import value_a', value_a)
print('from import value_b', value_b)

# from import with alias
from pkg_imports import value_a as va
print('from import alias', va)

# from module import
from pkg_imports.module_a import value_a as ma, func_a, ClassA
print('from module value', ma)
print('from module func', func_a())
print('from module class', ClassA.attr)

# import submodule
import pkg_imports.module_a
print('import submodule name', pkg_imports.module_a.__name__)
print('import submodule value', pkg_imports.module_a.value_a)

# import subpackage
import pkg_imports.sub1
print('import subpkg name', pkg_imports.sub1.__name__)
print('import subpkg value', pkg_imports.sub1.sub_value)

from pkg_imports.sub1 import sub_value
print('from subpkg import', sub_value)

from pkg_imports.sub1.sub_module import sub_func
print('from submodule func', sub_func())

# import sub2
import pkg_imports.sub2
print('import sub2 value', pkg_imports.sub2.sub2_value)

# relative import (from within package - simulated)
# This would be in a module inside the package
# from . import module_a  # relative import
# from .. import something  # parent relative import

# __name__ attribute
print('module name main', __name__)
print('pkg module name', pkg_imports.module_a.__name__)
print('subpkg name', pkg_imports.sub1.__name__)

# __package__ attribute
print('module package', __package__)
print('pkg module package', pkg_imports.module_a.__package__)

# __spec__ attribute
print('pkg spec name', pkg_imports.__spec__.name)
print('module spec name', pkg_imports.module_a.__spec__.name)
print('subpkg spec name', pkg_imports.sub1.__spec__.name)

# __path__ attribute
print('pkg has path', hasattr(pkg_imports, '__path__'))
print('module has path', hasattr(pkg_imports.module_a, '__path__'))

# __file__ attribute (contains path - avoid printing)
print('pkg has file', hasattr(pkg_imports, '__file__'))
print('module has file', hasattr(pkg_imports.module_a, '__file__'))

# __loader__ attribute
print('pkg has loader', hasattr(pkg_imports, '__loader__'))

# __cached__ attribute
print('pkg has cached', hasattr(pkg_imports, '__cached__'))

# __builtins__ attribute
print('module has builtins', hasattr(pkg_imports.module_a, '__builtins__'))

# __doc__ attribute
print('pkg doc', pkg_imports.__doc__)
print('module doc', pkg_imports.module_a.__doc__)

# __all__ attribute
print('pkg all', pkg_imports.__all__)
print('sub1 all', pkg_imports.sub1.__all__)

# import * (star import)
# from pkg_imports import *  # This would import everything in __all__
# We test it manually:
for name in pkg_imports.__all__:
    if hasattr(pkg_imports, name):
        print('star import has', name)

# circular imports
try:
    from pkg_imports import cycle_a
    print('cycle a value', cycle_a.value_cycle_a)
    print('cycle a get_b', cycle_a.get_b())
except Exception as e:
    print('cycle error', type(e).__name__, str(e))

try:
    from pkg_imports import cycle_b
    print('cycle b value', cycle_b.value_cycle_b)
    print('cycle b get_a', cycle_b.get_a())
except Exception as e:
    print('cycle b error', type(e).__name__, str(e))

# import errors
err('import nonexistent', lambda: __import__('nonexistent_module_xyz'))
err('import bad name', lambda: __import__('123invalid'))

# from import errors
err('from import missing', lambda: eval('from pkg_imports import nonexistent'))

# import system modules
print('sys modules has builtins', 'builtins' in sys.modules)
print('sys modules has pkg', 'pkg_imports' in sys.modules)

# reload (manual - can't use importlib)
# importlib.reload(pkg_imports)  # Would need importlib

# sys.path (contains paths - avoid printing)
print('sys path type', type(sys.path).__name__)
print('sys path len positive', len(sys.path) > 0)

# sys.builtin_module_names
print('sys builtin has sys', 'sys' in sys.builtin_module_names)
print('sys builtin has builtins', 'builtins' in sys.builtin_module_names)

# module __dict__
print('module dict has value_a', 'value_a' in pkg_imports.module_a.__dict__)
print('module dict has func_a', 'func_a' in pkg_imports.module_a.__dict__)

# dir on module
print('dir module has value_a', 'value_a' in dir(pkg_imports.module_a))
print('dir module has func_a', 'func_a' in dir(pkg_imports.module_a))

# final imports test
print('final sys name', sys.__name__)
print('final builtins name', builtins.__name__)
print('final pkg name', pkg_imports.__name__)
print('final module name', pkg_imports.module_a.__name__)
print('final subpkg name', pkg_imports.sub1.__name__)

# === More import tests ===
import sys
print('import sys path type', type(sys.path).__name__)
print('import sys path len', len(sys.path) > 0)
print('import sys modules type', type(sys.modules).__name__)
print('import sys modules has sys', 'sys' in sys.modules)
print('import sys modules has builtins', 'builtins' in sys.modules)
print('import sys argv type', type(sys.argv).__name__)
print('import sys platform type', type(sys.platform).__name__)
print('import sys version type', type(sys.version).__name__)
print('import sys maxsize type', type(sys.maxsize).__name__)
print('import sys maxsize positive', sys.maxsize > 0)
print('import sys byteorder', sys.byteorder in ('little', 'big'))
print('import sys executable has python', 'python' in sys.executable.lower())

import builtins
print('import builtins len', builtins.len([1, 2, 3]))
print('import builtins abs', builtins.abs(-5))
print('import builtins min', builtins.min(3, 1, 2))
print('import builtins max', builtins.max(3, 1, 2))
print('import builtins sum', builtins.sum([1, 2, 3]))
print('import builtins sorted', builtins.sorted([3, 1, 2]))
print('import builtins repr', builtins.repr('hello'))
print('import builtins str', builtins.str(42))
print('import builtins int', builtins.int('42'))
print('import builtins float', builtins.float('3.14'))
print('import builtins bool', builtins.bool(1))
print('import builtins list', builtins.list('ab'))
print('import builtins dict', builtins.dict(a=1))
print('import builtins set', builtins.sorted(builtins.set([3, 1, 2])))
print('import builtins tuple', builtins.tuple([1, 2]))
print('import builtins type', builtins.type(42).__name__)
print('import builtins isinstance', builtins.isinstance(42, int))
print('import builtins hasattr', builtins.hasattr('', 'upper'))
print('import builtins getattr', builtins.getattr('', 'upper')())
print('import builtins callable', builtins.callable(builtins.len))
print('import builtins dir has len', 'len' in builtins.dir(builtins))
print('import builtins vars has len', 'len' in builtins.vars(builtins))
print('import builtins Exception', builtins.Exception.__name__)
print('import builtins ValueError', builtins.ValueError.__name__)
print('import builtins TypeError', builtins.TypeError.__name__)
print('import builtins StopIteration', builtins.StopIteration.__name__)

# Package imports
import pkg_imports
print('import pkg name', pkg_imports.__name__)
print('import pkg file has cases', 'cases' in pkg_imports.__file__)
print('import pkg path type', type(pkg_imports.__path__).__name__)
print('import pkg package', pkg_imports.__package__)
print('import pkg spec name', pkg_imports.__spec__.name)
print('import pkg loader type', type(pkg_imports.__spec__.loader).__name__)

import pkg_imports.module_a
print('import module_a name', pkg_imports.module_a.__name__)
print('import module_a package', pkg_imports.module_a.__package__)
print('import module_a spec', pkg_imports.module_a.__spec__.name)

from pkg_imports import module_b
print('import from module_b name', module_b.__name__)

from pkg_imports.module_a import *
print('import star has func_a', 'func_a' in dir())

import pkg_imports.sub1
print('import sub1 name', pkg_imports.sub1.__name__)
print('import sub1 package', pkg_imports.sub1.__package__)
print('import sub1 path', type(pkg_imports.sub1.__path__).__name__)

import pkg_imports.sub1.sub_module
print('import sub_module name', pkg_imports.sub1.sub_module.__name__)
print('import sub_module package', pkg_imports.sub1.sub_module.__package__)

from pkg_imports.sub1 import sub_module
print('import from sub_module name', sub_module.__name__)

# Relative imports (within package)
from pkg_imports import cycle_a
print('import cycle_a name', cycle_a.__name__)

# __all__ test
import pkg_imports.module_a as ma
print('import module_a all', hasattr(ma, '__all__'))

# import error tests
def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

err('import nonexistent', lambda: __import__('nonexistent_module_xyz'))
err('import from nonexistent', lambda: __import__('nonexistent_module_xyz', fromlist=['foo']))

# reload (without importlib)
print('import sys modules count', len(sys.modules) > 0)

print('imports final2 done')
