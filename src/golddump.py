#!/usr/bin/env python3
"""golddump - regenerate known-answer golden values from CPython.

Usage:
    python3 src/golddump.py goldens/statistics.txt
    python3 src/golddump.py -e "statistics.mean([1.0, 2.0, 3.0])"

Input format (one expression per line):
    # comment lines are ignored
    name ::= python.expression

Output (one line per expression):
    name = <repr of the evaluated value>

Float reprs are valid Pascal Double literals (FPC parses Python's
repr format); `inf`/`nan` are emitted as MathX.Inf()/MathX.NaN() calls.
Copy the values into the unit's test_<Name>.pas as CheckNear/CheckInt64
expected arguments, spot-checking against the values already there.
"""

import argparse
import base64
import bisect
import collections
import calendar as _calendar_mod
import pprint as _pprint_mod
import cmath as _cmath_mod
import csv
import datetime
import difflib
import decimal
import fnmatch
import fractions
import heapq
import io
import itertools
import json
import shlex
import math
import random as _random
import statistics
import struct as _struct
import sys
import textwrap
import tomllib
import zoneinfo as _zoneinfo_mod
import re as _re_mod
import logging as _logging_mod

try:
    import array as _array
except ImportError:  # pragma: no cover
    _array = None

NAMESPACE = {
    "statistics": statistics,
    "math": math,
    "bisect": bisect,
    "heapq": heapq,
    "random": _random,
    "struct": _struct,
    "array": _array,
    "base64": base64,
    "decimal": decimal,
    "Decimal": decimal.Decimal,
    "fractions": fractions,
    "Fraction": fractions.Fraction,
    "json": json,
    "textwrap": textwrap,
    "tomllib": tomllib,
    "collections": collections,
    "csv": csv,
    "calendar": _calendar_mod,
    "pprint": _pprint_mod,
    "cmath": _cmath_mod,
    "zoneinfo": _zoneinfo_mod,
    "re": _re_mod,
    "logging": _logging_mod,
    "datetime": datetime,
    "difflib": difflib,
    "fnmatch": fnmatch,
    "io": io,
    "itertools": itertools,
    "shlex": shlex,
    "st": statistics,
    "m": math,
}

SAFE_BUILTINS = {
    "abs": abs,
    "bool": bool,
    "dict": dict,
    "float": float,
    "int": int,
    "len": len,
    "list": list,
    "max": max,
    "min": min,
    "range": range,
    "repr": repr,
    "round": round,
    "sorted": sorted,
    "str": str,
    "sum": sum,
    "tuple": tuple,
    "Inf": float("inf"),
    "NaN": float("nan"),
}


def format_value(v):
    if isinstance(v, float):
        if v != v:
            return "MathX.NaN()"
        if v in (float("inf"), float("-inf")):
            return "MathX.Inf()" if v > 0 else "-MathX.Inf()"
        return repr(v)
    if isinstance(v, bytes):
        if not v:
            return "' (empty bytes)'"
        return "$" + ",".join(f"{b:02X}" for b in v) + " (bytes)"
    return repr(v)


def evaluate(expr):
    return eval(expr, {"__builtins__": SAFE_BUILTINS}, dict(NAMESPACE))


def process(lines):
    for raw in lines:
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "::=" in line:
            name, expr = (part.strip() for part in line.split("::=", 1))
        else:
            name, expr = None, line
        value = evaluate(expr)
        rendered = format_value(value)
        if name:
            print(f"{name} = {rendered}")
        else:
            print(rendered)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("file", nargs="?", help="goldens file (default stdin)")
    parser.add_argument("-e", "--expr", help="single expression to evaluate")
    args = parser.parse_args(argv)
    if args.expr is not None:
        process([args.expr])
    elif args.file:
        with open(args.file) as fh:
            process(fh)
    else:
        process(sys.stdin)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
