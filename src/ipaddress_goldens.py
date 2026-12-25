#!/usr/bin/env python3.12
"""Generate units/fpc/IpAddress/ipaddress_goldens.inc from CPython 3.12.

    python3.12 -I src/ipaddress_goldens.py > units/fpc/IpAddress/ipaddress_goldens.inc

Every expected value is recorded from the ipaddress module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

A case is fields joined with '`':
    i`NET                  iter(ip_network(NET)): the first 6 addresses
    h`NET                  ip_network(NET).hosts(): the first 6 hosts
    g`NET`N                ip_network(NET)[N]
    n`NET`DIFF`NEW         subnets(prefixlen_diff=DIFF, new_prefix=NEW,
                           -1 for None): the first 5
    a`ADDR`N / s`ADDR`N    ip_address(ADDR) + N / - N
    d`ADDR                 int(ip_address(ADDR))
    p`N                    v4_int_to_packed(N).hex()
    q`HI`LO                v6_int_to_packed(HI << 64 | LO).hex()
    r`FIRST`LAST           summarize_address_range(...)
    c`NET,NET,...          collapse_addresses(networks)
    m`ITEM,ITEM,...        sorted(items, key=get_mixed_type_key) of
                           addresses, and networks with a '/'
i, h and n expect a JSON list of the strings taken, followed by true
when the iterator was exhausted. The others expect the str() of the
result (JSON list of str for r, c and m). An exception gives
'E:<Exception>:<str(exc)>'.
"""

import ipaddress as ip
import json
import random
import sys

random.seed(20261217)

CASES = []


def dump(v):
    return json.dumps(v, separators=(',', ':'))


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


def add(fields, fn):
    try:
        exp = fn()
    except (ValueError, TypeError, IndexError) as e:
        exp = err(e)
    CASES.append(('`'.join(str(f) for f in fields), exp))


def take(it, n):
    out = []
    for x in it:
        if len(out) == n:
            return out + [False]
        out.append(str(x))
    return out + [True]


def rnet(version=None):
    v = version or random.choice([4, 4, 6])
    bits = 32 if v == 4 else 128
    r = random.random()
    if r < 0.35:
        plen = random.choice([0, 1, bits - 3, bits - 2, bits - 1, bits,
                              bits - 1, bits])
    else:
        plen = random.randint(0, bits)
    a = random.getrandbits(bits)
    if random.random() < 0.15:
        a = random.choice([0, (1 << bits) - 1, 1 << (bits - 1)])
    cls = ip.IPv4Network if v == 4 else ip.IPv6Network
    return cls((a, plen), strict=False)


def raddr(version=None):
    v = version or random.choice([4, 4, 6])
    bits = 32 if v == 4 else 128
    r = random.random()
    if r < 0.2:
        a = random.choice([0, 1, 2, (1 << bits) - 1, (1 << bits) - 2,
                           1 << 63, (1 << 64) - 1, 1 << 64, 1 << 31])
        a &= (1 << bits) - 1
    else:
        a = random.getrandbits(bits)
    cls = ip.IPv4Address if v == 4 else ip.IPv6Address
    return cls(a)


I64 = [0, 1, -1, 2, -2, 255, 256, -256, -257, 1 << 31, 1 << 32,
       -(1 << 32), (1 << 62), (1 << 63) - 1, -(1 << 63), 1000, -1000]

for _ in range(500):
    n = rnet()
    add(['i', n], lambda: dump(take(iter(n), 6)))
    add(['h', n], lambda: dump(take(n.hosts(), 6)))

for _ in range(900):
    n = rnet()
    na = n.num_addresses
    idx = random.choice(I64 + [na - 1, na, -na, -na - 1, na // 2, -(na // 2)])
    if not -(1 << 63) <= idx < (1 << 63):
        continue
    add(['g', n, idx], lambda: str(n[idx]))

for _ in range(700):
    n = rnet()
    bits = n.max_prefixlen
    if random.random() < 0.6:
        diff = random.choice([1, 1, 2, 3, 0, -1, 4, 8, bits, bits + 1])
        new = -1
    else:
        diff = random.choice([1, 1, 1, 2])
        new = random.choice([0, n.prefixlen, n.prefixlen + 1, n.prefixlen - 1,
                             bits, bits + 1, n.prefixlen + 3,
                             random.randint(0, bits)])
    add(['n', n, diff, new],
        lambda: dump(take(n.subnets(prefixlen_diff=diff,
                                    new_prefix=None if new < 0 else new), 5)))

SCOPED = ['fe80::1%eth0', 'fe80::ffff%1', '::%x', 'ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff%z']
for _ in range(800):
    a = raddr() if random.random() > 0.05 else ip.ip_address(random.choice(SCOPED))
    d = random.choice(I64)
    add(['a', a, d], lambda: str(a + d))
    add(['s', a, d], lambda: str(a - d))

for _ in range(200):
    a = raddr()
    add(['d', a], lambda: str(int(a)))

for _ in range(150):
    v = random.choice(I64 + [0xFFFFFFFF, 0x100000000, 0x7F000001])
    add(['p', v], lambda: ip.v4_int_to_packed(v).hex())
for _ in range(50):
    v = int(raddr(6))
    add(['q', v >> 64, v & ((1 << 64) - 1)],
        lambda: ip.v6_int_to_packed(v).hex())

for _ in range(700):
    r = random.random()
    v = random.choice([4, 6])
    bits = 32 if v == 4 else 128
    if r < 0.05:
        a, b = raddr(4), raddr(6)
    elif r < 0.12:
        cls = ip.IPv4Address if v == 4 else ip.IPv6Address
        a, b = cls(0), cls((1 << bits) - 1)
        if random.random() < 0.5:
            a = cls(random.getrandbits(bits))
    else:
        a = raddr(v)
        span = random.choice([0, 1, 2, 5, 17, 255, 1000, 1 << 20,
                              random.getrandbits(bits // 2),
                              random.getrandbits(bits)])
        if random.random() < 0.1:
            span = -random.randint(1, 100)
        cls = type(a)
        b = cls(max(0, min((1 << bits) - 1, int(a) + span)))
    add(['r', a, b],
        lambda: dump([str(x) for x in ip.summarize_address_range(a, b)]))


def collapse_case():
    v = random.choice([4, 6])
    nets = []
    base = random.getrandbits(32 if v == 4 else 128)
    bits = 32 if v == 4 else 128
    for _ in range(random.randint(0, 9)):
        r = random.random()
        if r < 0.45:
            a = (base + random.randint(0, 20)) % (1 << bits)
            nets.append((ip.IPv4Network if v == 4 else ip.IPv6Network)((a, bits)))
        else:
            plen = random.randint(max(0, bits - 8), bits - 1)
            a = (base + random.randint(0, 600)) % (1 << bits)
            nets.append((ip.IPv4Network if v == 4 else ip.IPv6Network)(
                (a, plen), strict=False))
    if random.random() < 0.08 and nets:
        nets.insert(random.randint(0, len(nets)), rnet(10 - v))
    return nets


for _ in range(700):
    nets = collapse_case()
    vs = {n.version for n in nets}
    hosts = [n for n in nets if n.prefixlen == n.max_prefixlen]
    others = [n for n in nets if n.prefixlen != n.max_prefixlen]
    if len(vs) > 1:
        # only the explicit same-list checks are deterministic
        hv = {n.version for n in hosts}
        ov = {n.version for n in others}
        if len(hv) <= 1 and len(ov) <= 1:
            continue
    add(['c', ','.join(str(n) for n in nets)],
        lambda: dump([str(x) for x in ip.collapse_addresses(nets)]))


# after the others, so that these stay as they are
for _ in range(60):
    items = []
    for _ in range(random.randint(0, 9)):
        n = rnet()
        items.append(n)
        r = random.random()
        if r < 0.4:
            items.append(n.network_address)
        elif r < 0.6:
            items.append(n[-1])
        elif r < 0.8 and n.prefixlen < n.max_prefixlen:
            items.append(next(n.subnets()))
    random.shuffle(items)
    add(['m', ','.join(map(str, items))],
        lambda: dump([str(x)
                      for x in sorted(items, key=ip.get_mixed_type_key)]))


def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        cur += ch.replace("'", "''")
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    return (" +\n" + indent).join(pieces)


n = len(CASES)
w = sys.stdout.write
w('{ ipaddress_goldens.inc - generated by src/ipaddress_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  IpCases[i] is an operation (see the generator) and\n'
  '  IpExpected[i] its CPython result. }\n\n' % sys.version_info[:3])
w('const\n  IpCaseCount = %d;\n' % n)
w('  IpCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  IpExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
