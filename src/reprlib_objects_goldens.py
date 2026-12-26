"""Record what reprlib, repr() and pprint give for the collection types.

Run with CPython 3.12 (python3.12 -I src/reprlib_objects_goldens.py; it
re-runs itself with PYTHONHASHSEED=0). The values are nests of
OrderedDict, defaultdict, Counter, ChainMap, deque, UserDict, UserList,
UserString, SimpleNamespace, mappingproxy, dataclass instances and arrays,
written as JSON trees (see build below) around pickled values from
src/reprlib_goldens.py. Writes units/fpc/ReprLib/objects_goldens.inc and
units/fpc/PPrint/objects_goldens.inc.
"""
import array
import collections
import dataclasses
import importlib.util
import json
import os
import pickle
import sys
import types

assert sys.version_info[:2] == (3, 12), sys.version

if os.environ.get("PYTHONHASHSEED") != "0":
    os.execve(sys.executable, [sys.executable, "-s", "-P",
                               os.path.abspath(__file__)],
              dict(os.environ, PYTHONHASHSEED="0"))

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    "pprint_goldens", os.path.join(HERE, "pprint_goldens.py"))
pp = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pp)
gen = pp.gen
rnd = gen.rnd
rnd.seed(20261225)


class Orders(collections.OrderedDict):
    pass


class Groups(collections.defaultdict):
    pass


class Tally(collections.Counter):
    pass


class Layers(collections.ChainMap):
    pass


class Window(collections.deque):
    pass


class Settings(types.SimpleNamespace):
    pass


NAMES = ["x", "y", "name", "a_rather_long_field_name", "\u00e9t\u00e9"]
CLASSES = {}


class Outer:
    pass


def dataclass_of(qualname, names):
    key = (qualname, tuple(names))
    if key not in CLASSES:
        c = dataclasses.make_dataclass(qualname.split(".")[-1], names)
        c.__qualname__ = qualname
        CLASSES[key] = c
    return CLASSES[key]


def basic(depth=1):
    while True:
        v = gen.rand_value(rnd.randint(0, depth))
        if not gen.has_nan_in_hashable(v):
            return v, ["p", pickle.dumps(v, protocol=4).hex()]


def key():
    k = rnd.choice([rnd.choice(["a", "b", "key", "k" * rnd.randint(1, 30)]),
                    rnd.randint(-5, 200), None, (1, 2), b"x", 2.5])
    return k, ["p", pickle.dumps(k, protocol=4).hex()]


def items(depth, values=None):
    d, tree = {}, []
    for _ in range(rnd.choice([0, 1, 2, 3, 5, 9])):
        k, kt = key()
        if k in d:
            continue
        v, vt = values() if values else value(depth - 1)
        d[k] = v
        tree.append([kt, vt])
    return d, tree


def several(depth):
    pairs = [value(depth - 1) for _ in range(rnd.choice([0, 1, 2, 3, 6, 12]))]
    return [p[0] for p in pairs], [p[1] for p in pairs]


def count():
    c = rnd.choice([rnd.randint(-2, 9), rnd.randint(0, 3), 2.5])
    if rnd.random() < 0.01:
        c = "many"
    return c, ["p", pickle.dumps(c, protocol=4).hex()]


def fields(depth):
    names = rnd.sample(NAMES, rnd.randint(0, len(NAMES)))
    pairs = [value(depth - 1) for _ in names]
    return names, [p[0] for p in pairs], [[n, p[1]]
                                          for n, p in zip(names, pairs)]


def value(depth):
    """(object, tree) for a random value"""
    if depth <= 0 or rnd.random() < 0.25:
        return basic()
    kind = rnd.choice("od dd c cm dq dq ud ul us ns mp dc dc ar l t d".split())
    if kind == "od":
        cls = rnd.choice([collections.OrderedDict] * 3 + [Orders])
        d, t = items(depth)
        return cls(d), [kind, cls.__name__, t]
    if kind == "dd":
        cls = rnd.choice([collections.defaultdict] * 3 + [Groups])
        f = rnd.choice([None, int, list, collections.OrderedDict])
        d, t = items(depth)
        ft = "" if f is None else f.__module__ + " " + f.__name__
        return cls(f, d), [kind, cls.__name__, ft, t]
    if kind == "c":
        cls = rnd.choice([collections.Counter] * 3 + [Tally])
        d, t = items(depth, count)
        return cls(d), [kind, cls.__name__, t]
    if kind == "cm":
        cls = rnd.choice([collections.ChainMap] * 3 + [Layers])
        maps = [items(depth) for _ in range(rnd.randint(0, 3))]
        return cls(*[m[0] for m in maps]), \
            [kind, cls.__name__, [["d", m[1]] for m in maps]]
    if kind == "dq":
        cls = rnd.choice([collections.deque] * 3 + [Window])
        m = rnd.choice([None, None, 0, 2, 5, 100])
        v, t = several(depth)
        return cls(v, m), [kind, cls.__name__, -1 if m is None else m, t]
    if kind == "ud":
        d, t = items(depth)
        return collections.UserDict(d), [kind, ["d", t]]
    if kind == "ul":
        v, t = several(depth)
        return collections.UserList(v), [kind, ["l", t]]
    if kind == "us":
        s = rnd.choice([gen.rand_str(), "several words " * rnd.randint(1, 9)])
        return collections.UserString(s), [kind, s]
    if kind == "ns":
        cls = rnd.choice([types.SimpleNamespace] * 3 + [Settings])
        n, v, t = fields(depth)
        name = "" if cls is types.SimpleNamespace else cls.__name__
        return cls(**dict(zip(n, v))), [kind, name, t]
    if kind == "mp":
        d, t = items(depth)
        return types.MappingProxyType(d), [kind, ["d", t]]
    if kind == "dc":
        n, v, t = fields(depth)
        q = rnd.choice(["Point", "InventoryItem", "Outer.Inner"])
        return dataclass_of(q, n)(*v), [kind, q, t]
    if kind == "ar":
        code = rnd.choice("bihldfu")
        n = rnd.choice([0, 1, 3, 7, 30])
        if code == "u":
            v = [rnd.choice("ab'\u00e9\u4e2d") for _ in range(n)]
        elif code in "df":
            v = [rnd.randint(-9, 9) / 4 for _ in range(n)]
        else:
            v = [rnd.randint(-99, 99) for _ in range(n)]
        return array.array(code, v), \
            [kind, code, [["p", pickle.dumps(x, protocol=4).hex()]
                          for x in v]]
    if kind == "d":
        d, t = items(depth)
        return d, [kind, t]
    v, t = several(depth)
    return (v if kind == "l" else tuple(v)), [kind, t]


def write(path, name, cases):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("{ Generated by src/reprlib_objects_goldens.py from CPython "
                "%s; do not edit. }\nconst\n  %sCount = %d;\n"
                % (sys.version.split()[0], name, len(cases)))
        for part, i in (("Cases", 0), ("Expected", 1)):
            f.write("  %s%s: array[0..%d] of string = (\n%s);\n" % (
                name, part, len(cases) - 1,
                ",\n".join("    " + gen.lit(c[i]) for c in cases)))


def main():
    reprs, prints = [], []
    while len(reprs) < 600:
        v, t = value(rnd.randint(1, 3))
        if t[0] == "p" or len(repr(v)) > 500:
            continue
        case = {"v": t}
        if rnd.random() < 0.4:
            reprs.append((json.dumps(case), repr(v)))
            continue
        c, fill, indent = gen.rand_config()
        case.update(c=c, f=fill, i=indent)
        reprs.append((json.dumps(case), gen.run(v, c, fill, indent)))
    while len(prints) < 900:
        v, t = value(rnd.randint(1, 3))
        if t[0] == "p" or len(repr(v)) > 500:
            continue
        o = pp.rand_options()
        pp.ID_FALLBACK[0] = False
        text = pp.run(v, o)
        if pp.ID_FALLBACK[0]:
            continue
        prints.append((json.dumps(dict(o, v=t)), text))
    units = os.path.join(HERE, "..", "units", "fpc")
    write(os.path.join(units, "ReprLib", "objects_goldens.inc"), "ReprObj",
          reprs)
    write(os.path.join(units, "PPrint", "objects_goldens.inc"), "PpObj",
          prints)


if __name__ == "__main__":
    main()
