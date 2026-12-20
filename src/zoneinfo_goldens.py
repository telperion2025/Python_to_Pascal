"""Record CPython zoneinfo behaviour for the ZoneInfo unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13 and
the host tzdata named in its header):

    python3.12 src/zoneinfo_goldens.py

Writes units/fpc/ZoneInfo/zoneinfo_goldens.inc. The TZif bytes of 24
tzdata zones and 8 synthetic footer-rule zones are embedded as hex, so
the test does not depend on the tzdata of the machine that runs it.
Every expected value comes from zoneinfo.ZoneInfo.from_file on the
identical bytes:

  u #1 zone #1 ts          -> datetime.fromtimestamp(ts, zone):
                              'Y M D h m s fold utcoffset dst tzname'
  l #1 zone #1 Y M D h m s fold
                           -> aware local datetime:
                              'utcoffset dst tzname timestamp'

Instants come from every transition (+/-1 s), the transitions of
footer-rule years found by search, and random times 1850-2400; local
times from the wall-clock edges of those transitions with both folds,
plus random wall times.
"""

import io
import random
import struct
import sys
import zoneinfo
from datetime import datetime, timezone, timedelta
from pathlib import Path

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' /
       'ZoneInfo' / 'zoneinfo_goldens.inc')
TZDIR = Path('/usr/share/zoneinfo')

ZONES = ['America/New_York', 'Europe/London', 'Australia/Lord_Howe',
         'Africa/Casablanca', 'Europe/Dublin', 'Pacific/Apia',
         'Asia/Kolkata', 'America/St_Johns', 'Pacific/Chatham',
         'Antarctica/Troll', 'UTC', 'Etc/GMT+5', 'America/Sao_Paulo',
         'Asia/Tehran', 'Europe/Moscow', 'America/Santiago',
         'Asia/Jerusalem', 'America/Nuuk', 'Pacific/Kiritimati',
         'Asia/Gaza', 'EST5EDT', 'Africa/Cairo', 'America/Scoresbysund',
         'Asia/Kathmandu']

# Footer strings for synthetic zones with no transitions, covering the
# POSIX TZ forms tzdata rarely uses (Jn, n, explicit DST offset,
# signed and >24h transition times, southern hemisphere, no DST).
SYNTHETIC = ['AAA3BBB,J60/2,J300/2', 'CCC-1DDD,59/2,299/3',
             'EEE5FFF4,M3.2.0,M11.1.0',
             '<-0330>3:30<-0230>,M3.2.0/-1:30,M11.1.0/25',
             'GGG-10HHH-11,M10.1.0,M4.1.0',
             '<+0545>-5:45<+0645>,J1/0,J365/25', 'XXX0',
             'ZZZ-2YYY,M1.1.0/0,M12.5.6/24']


def tzif_footer_only(footer):
    """A TZif v2 file with one ttinfo and no transitions."""
    std = footer.split(',')[0]
    if std.startswith('<'):
        abbr = std[1:std.index('>')]
        rest = std[std.index('>') + 1:]
    else:
        i = 0
        while i < len(std) and std[i].isalpha():
            i += 1
        abbr, rest = std[:i], std[i:]
    j = 0
    while j < len(rest) and (rest[j] in '+-:' or rest[j].isdigit()):
        j += 1
    h, _, m = rest[:j].lstrip('+-').partition(':')
    off = -(int(h) * 3600 + int(m or 0) * 60) * (-1 if rest[0] == '-'
                                                   else 1)
    chars = abbr.encode() + b'\0'

    def block(timesize):
        hdr = (b'TZif2' + b'\0' * 15 +
               struct.pack('>6l', 0, 0, 0, 0, 1, len(chars)))
        return hdr + struct.pack('>lBB', off, 0, 0) + chars
    return block(4) + block(8) + b'\n' + footer.encode() + b'\n'


def transitions_v2(data):
    """Transition instants of the v2+ data block (or v1 if none)."""
    def counts(off):
        return struct.unpack('>6l', data[off + 20:off + 44])
    isut, isstd, leap, timecnt, typecnt, charcnt = counts(0)
    if data[4:5] == b'\0':
        return list(struct.unpack('>%dl' % timecnt,
                                  data[44:44 + 4 * timecnt]))
    v1len = (timecnt * 5 + typecnt * 6 + charcnt + leap * 8 + isstd +
             isut)
    off = 44 + v1len
    isut, isstd, leap, timecnt, typecnt, charcnt = counts(off)
    return list(struct.unpack('>%dq' % timecnt,
                              data[off + 44:off + 44 + 8 * timecnt]))


LO = int(datetime(1850, 1, 1, tzinfo=timezone.utc).timestamp())
HI = int(datetime(2400, 1, 1, tzinfo=timezone.utc).timestamp())


def offset_at(z, ts):
    return datetime.fromtimestamp(ts, z).utcoffset()


def footer_transitions(z, years):
    out = []
    for y in years:
        a = int(datetime(y, 1, 1, tzinfo=timezone.utc).timestamp())
        b = int(datetime(y + 1, 1, 1, tzinfo=timezone.utc).timestamp())
        prev = offset_at(z, a)
        t = a
        while t < b:
            n = min(t + 6 * 3600, b)
            cur = offset_at(z, n)
            if cur != prev:
                lo, hi = t, n
                while hi - lo > 1:
                    mid = (lo + hi) // 2
                    if offset_at(z, mid) == prev:
                        lo = mid
                    else:
                        hi = mid
                out.append(hi)
                prev = cur
            t = n
    return out


def u_case(z, ts):
    d = datetime.fromtimestamp(ts, z)
    return '%d %d %d %d %d %d %d %d %d %s' % (
        d.year, d.month, d.day, d.hour, d.minute, d.second, d.fold,
        d.utcoffset() // timedelta(seconds=1),
        d.dst() // timedelta(seconds=1), d.tzname())


def l_case(z, y, mo, d, h, mi, s, fold):
    dt = datetime(y, mo, d, h, mi, s, fold=fold, tzinfo=z)
    return '%d %d %s %d' % (dt.utcoffset() // timedelta(seconds=1),
                            dt.dst() // timedelta(seconds=1),
                            dt.tzname(), int(dt.timestamp()))


def zone_cases(rng, name, z, data, quota):
    insts = [t for t in transitions_v2(data) if LO < t < HI]
    insts += footer_transitions(z, [2037, 2038, 2100, 2399])
    insts = sorted(set(insts))
    if len(insts) > quota // 15:
        insts = sorted(rng.sample(insts, quota // 15))
    cases = []
    for t in insts:
        for dt in (-1, 0, 1):
            cases.append((('u', name, str(t + dt)), u_case(z, t + dt)))
        # wall-clock edges on both sides of the transition
        before = offset_at(z, t - 1)
        after = offset_at(z, t)
        for w in sorted({datetime(1970, 1, 1) + timedelta(seconds=t) + before,
                         datetime(1970, 1, 1) + timedelta(seconds=t) +
                         after}):
            for dw in (-1, 0, 1):
                v = w + timedelta(seconds=dw)
                for fold in (0, 1):
                    args = (v.year, v.month, v.day, v.hour, v.minute,
                            v.second, fold)
                    cases.append((('l', name) + tuple(map(str, args)),
                                  l_case(z, *args)))
    while len(cases) < quota:
        t = rng.randrange(LO, HI)
        if rng.random() < 0.5:
            cases.append((('u', name, str(t)), u_case(z, t)))
        else:
            v = datetime(1970, 1, 1) + timedelta(seconds=t)
            args = (v.year, v.month, v.day, v.hour, v.minute, v.second,
                    rng.randrange(2))
            cases.append((('l', name) + tuple(map(str, args)),
                          l_case(z, *args)))
    return cases


def lit(s):
    parts = [s[i:i + 200] for i in range(0, len(s), 200)] or ['']
    return ' +\n    '.join("'%s'" % p.replace("'", "''") for p in parts)


def main():
    rng = random.Random(20261220)
    zones = []
    for name in ZONES:
        zones.append((name, (TZDIR / name).resolve().read_bytes()))
    for i, footer in enumerate(SYNTHETIC):
        zones.append(('Synthetic%d' % i, tzif_footer_only(footer)))
    cases = []
    for name, data in zones:
        z = zoneinfo.ZoneInfo.from_file(io.BytesIO(data), key=name)
        quota = 150
        cases += zone_cases(rng, name, z, data, quota)
    version = (TZDIR / 'tzdata.zi').read_text().split('\n')[0]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/zoneinfo_goldens.py from CPython %s '
                'zoneinfo over host tzdata (%s). Do not edit.\n'
                '  Zones: TZif bytes as hex. Ops: u #1 zone #1 ts or\n'
                '  l #1 zone #1 Y #1 M #1 D #1 h #1 m #1 s #1 fold. }\n\n'
                % (sys.version.split()[0], version.lstrip('# ')))
        f.write('const\n  ZiZoneCount = %d;\n' % len(zones))
        f.write('  ZiZoneNames: array[0..%d] of string = (\n' %
                (len(zones) - 1))
        f.write(',\n'.join("    '%s'" % n for n, _ in zones) + ');\n')
        f.write('  ZiZoneHex: array[0..%d] of string = (\n' %
                (len(zones) - 1))
        f.write(',\n'.join('    ' + lit(d.hex()) for _, d in zones) +
                ');\n')
        f.write('  ZiGoldenCount = %d;\n' % len(cases))
        f.write('  ZiGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x01'.join(c[0])).replace(
            '\x01', "'#1'") for c in cases) + ');\n')
        f.write('  ZiGoldenExpected: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit(c[1]) for c in cases) + ');\n')
    print(len(zones), 'zones', len(cases), 'cases')


if __name__ == '__main__':
    main()
