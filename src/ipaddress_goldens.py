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
    f`OBJ`SPEC             format(OBJ, SPEC)
    x`OBJ                  repr, exploded, reverse_pointer and, of an
                           interface, its masks and properties
    y`OBJ`OBJ              ==, < and > of two interfaces, or
                           compare_networks of two networks
    D`N`V                  ip_address(N), or IPv<V>Address(N)
    k`ADDR`MASK`S          ip_network((ADDR, MASK), strict=S) and
                           ip_interface((ADDR, MASK))
    M`ITEM,... / C`ITEM,.. m and c with interfaces, too
In the last six kinds an OBJ or ITEM is an address, a network with a '/',
or an interface with an 'I' before it.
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


def riface(v=None):
    n = rnet(v)
    a = random.choice([n[0], n[-1], n[random.randrange(min(n.num_addresses, 1 << 62))]])
    return ip.ip_interface((a, n.prefixlen))


def mark(x):
    return ('I' if hasattr(x, 'ip') else '') + str(x)


LOW = [ip.ip_interface(x) for x in (
    '::/128', '::/0', '::1/128', '::1/64', '0.0.0.0/0', '127.0.0.1/8',
    '127.0.0.1/0', '::ffff:1.2.3.4/96', '::ffff:0:0/128', '10.1.2.3/8',
    'fe80::1/64', '224.0.0.1/4', '169.254.3.4/16', '2001:db8::1/32')]
SCOPE_IF = [ip.ip_interface(x) for x in ('fe80::1%eth0/64', '::%x/0')]
SPECS = ['', 's', '>50', '>50s', '*^50s', 'b', 'x', 'X', 'n', '#b', '#x', '#X',
         '#n', '_b', '_x', '_X', '_n', '#_b', '#_x', '#_X', '#_n', '_#x', 'd',
         '.5s', '+s', '10', '#s', 'xx', '_', '#']

for _ in range(500):
    x = random.choice([raddr, riface, lambda: random.choice(LOW)])()
    spec = random.choice(SPECS)
    add(['f', mark(x), spec], lambda: format(x, spec))


def describe(x):
    out = [repr(x), x.exploded, x.reverse_pointer]
    if hasattr(x, 'ip'):
        out += [str(x.netmask), str(x.hostmask), x.is_unspecified, x.is_loopback,
                str(x.network), str(x.ip), x.with_prefixlen]
    return dump(out)


for x in LOW + SCOPE_IF + [ip.ip_address(a) for a in SCOPED] + \
        [ip.ip_network('fe80::%1/64'), ip.ip_network('::ffff:0:0/96')] + \
        [random.choice([raddr, rnet, riface])() for _ in range(300)]:
    add(['x', mark(x)], lambda: describe(x))

for _ in range(500):
    if random.random() < 0.3:
        a, b = rnet(), rnet()
        if random.random() < 0.3:
            b = ip.ip_network((a[0], random.choice([a.prefixlen, a.max_prefixlen])))
        add(['y', mark(a), mark(b)], lambda: str(a.compare_networks(b)))
        continue
    a = random.choice(LOW) if random.random() < 0.3 else riface()
    r = random.random()
    b = riface(a.version) if r < 0.3 else riface() if r < 0.4 else \
        ip.ip_interface((a.ip, random.randint(0, a.max_prefixlen))) if r < 0.6 else \
        ip.ip_interface((a.network[random.choice([0, -1])], a.network.prefixlen))
    add(['y', mark(a), mark(b)], lambda: dump([a == b, a < b, a > b]))

for _ in range(200):
    v = random.choice([0, 0, 4, 6])
    x = random.choice([0, 1, -1, 1 << 32, (1 << 32) - 1, 1 << 128, (1 << 128) - 1,
                       random.getrandbits(32), random.getrandbits(100),
                       -random.getrandbits(80), random.getrandbits(140)])
    fn = {0: ip.ip_address, 4: ip.IPv4Address, 6: ip.IPv6Address}[v]
    add(['D', x, v], lambda: str(fn(x)))

MASKS4 = ['0', '8', '24', '32', '33', '255.255.0.0', '0.0.0.255', '255.0.255.0',
          '0.0.0.0', '-1', 'x', '', '255.255.255.255', '1.2.3', '024']
MASKS6 = ['0', '64', '128', '129', 'ffff::', '', '-1', '010']
for _ in range(250):
    n = rnet()
    a = n[0] if random.random() < 0.6 else raddr(n.version)
    mask = str(n.prefixlen) if random.random() < 0.3 else \
        random.choice(MASKS4 if n.version == 4 else MASKS6)
    strict = random.random() < 0.5
    neta = ip.IPv4Network if n.version == 4 else ip.IPv6Network
    ifa = ip.IPv4Interface if n.version == 4 else ip.IPv6Interface
    add(['k', a, mask, int(strict)],
        lambda: dump([str(ifa((a, mask))), str(neta((a, mask), strict))]))

for _ in range(300):
    items = []
    v = random.choice([4, 6, None])
    for _ in range(random.randint(0, 5)):
        n = rnet(v)
        items.append(n)
        for _ in range(random.randint(0, 3)):
            a = random.choice([n[0], n[-1]])
            items.append(random.choice([
                a, ip.ip_interface((a, n.prefixlen)),
                ip.ip_interface((a, random.randint(0, n.max_prefixlen)))]))
    random.shuffle(items)
    add(['M', ','.join(map(mark, items))],
        lambda: dump([mark(x)
                      for x in sorted(items, key=ip.get_mixed_type_key)]))

for _ in range(500):
    v = random.choice([4, 6])
    bits = 32 if v == 4 else 128
    base = random.getrandbits(bits)
    items = []
    for _ in range(random.randint(0, 9)):
        a = (ip.IPv4Address if v == 4 else ip.IPv6Address)(
            (base + random.randint(0, 20)) % (1 << bits))
        r = random.random()
        if r < 0.4:
            items.append(a)
        elif r < 0.7:
            items.append(ip.ip_interface((a, random.choice([bits, bits - 1, bits - 4, 8]))))
        else:
            items.append(ip.ip_network((a, random.randint(bits - 6, bits)), strict=False))
    if random.random() < 0.1 and len({type(x) for x in items}) == 1:
        # only then is it clear which two are named
        items.insert(random.randint(0, len(items)), getattr(
            ip, type(items[0]).__name__.replace(str(v), str(10 - v)))(
            '1.2.3.4' if v == 6 else '::5'))
    add(['C', ','.join(map(mark, items))],
        lambda: dump([str(x) for x in ip.collapse_addresses(items)]))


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
