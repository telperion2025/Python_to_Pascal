#!/usr/bin/env python3
"""The names of time zones that units/extras/ICalendar/ICalZones.pas knows.

Writes units/extras/ICalendar/icalendar_zones.inc from icalendar 7.3.3: the
names that Windows gives to zones, and all names of UTC.
Run: python3 src/icalendar_tables.py
"""
from pathlib import Path

from icalendar.timezone.tzid import get_equivalent_tzids
from icalendar.timezone.windows_to_olson import WINDOWS_TO_OLSON

OUT = Path(__file__).resolve().parents[1] / \
    "units/extras/ICalendar/icalendar_zones.inc"


def main():
    lines = ["{ Written by src/icalendar_tables.py from icalendar 7.3.3; do"
             " not edit.",
             "  The names of Windows come from the Unicode CLDR project. }",
             "const",
             "  WindowsZones: array[0..%d] of array[0..1] of string = ("
             % (len(WINDOWS_TO_OLSON) - 1)]
    pairs = sorted(WINDOWS_TO_OLSON.items())
    for i, (name, olson) in enumerate(pairs):
        assert "'" not in name + olson
        end = ");" if i == len(pairs) - 1 else ","
        lines.append("    ('%s',\n      '%s')%s" % (name, olson, end))
    utc = get_equivalent_tzids("UTC")
    lines += ["", "  { all of them mean UTC }",
              "  UtcNames: array[0..%d] of string = (" % (len(utc) - 1)]
    for i, name in enumerate(utc):
        lines.append("    '%s'%s" % (name, ");" if i == len(utc) - 1 else ","))
    OUT.write_text("\n".join(lines) + "\n")


main()
