#!/usr/bin/env python3
"""Small databases in the MaxMind DB format, and what the package maxminddb
finds in them, for the tests of GeoIp. The writer below follows the
specification of the format; all networks and places are for this test.

    python3 src/geoip_goldens.py > units/fpc/GeoIp/geoip_goldens.inc
"""
import io
import ipaddress
import json
import struct
from importlib.metadata import version

import maxminddb


class U16(int):
    pass


class U64(int):
    pass


class U128(int):
    pass


class Single(float):
    pass


def head(kind, size):
    extra = b''
    if size >= 65821:
        size, extra = 31, (size - 65821).to_bytes(3, 'big')
    elif size >= 285:
        size, extra = 30, (size - 285).to_bytes(2, 'big')
    elif size >= 29:
        size, extra = 29, bytes([size - 29])
    if kind > 7:
        return bytes([size, kind - 7]) + extra
    return bytes([kind << 5 | size]) + extra


def pointer(at):
    if at < 2048:
        return bytes([0x20 | at >> 8, at & 255])
    at -= 2048
    if at < 1 << 19:
        return bytes([0x28 | at >> 16]) + (at & 0xFFFF).to_bytes(2, 'big')
    raise ValueError


class Writer:
    def __init__(self):
        self.data = b''
        self.known = {}

    def text(self, s, share):
        raw = s.encode()
        if share and s in self.known:
            return pointer(self.known[s])
        return head(2, len(raw)) + raw

    def encode(self, v, at, share=True):
        """v as bytes that will stand at the offset at"""
        if isinstance(v, bool):
            return head(14, int(v))
        if isinstance(v, str):
            out = self.text(v, share)
            if share and v not in self.known and len(v) > 3:
                self.known[v] = at
            return out
        if isinstance(v, bytes):
            return head(4, len(v)) + v
        if isinstance(v, Single):
            return head(15, 4) + struct.pack('>f', v)
        if isinstance(v, float):
            return head(3, 8) + struct.pack('>d', v)
        if isinstance(v, int):
            if v < 0:
                return head(8, 4) + struct.pack('>i', v)
            raw = v.to_bytes((v.bit_length() + 7) // 8, 'big')
            kind = 5 if isinstance(v, U16) else 9 if isinstance(v, U64) \
                else 10 if isinstance(v, U128) else 6
            return head(kind, len(raw)) + raw
        if isinstance(v, list):
            out = head(11, len(v))
            for x in v:
                out += self.encode(x, at + len(out), share)
            return out
        out = head(7, len(v))
        for k, x in v.items():
            out += self.encode(k, at + len(out), share)
            out += self.encode(x, at + len(out), share)
        return out

    def add(self, v):
        at = len(self.data)
        self.data += self.encode(v, at)
        return at


def database(bits, ip, kind, networks):
    w = Writer()
    nodes = [[None, None]]
    for net, value in networks:
        n = ipaddress.ip_network(net)
        number, length = int(n.network_address), n.prefixlen
        width = n.max_prefixlen
        if ip == 6 and n.version == 4:
            length, width = length + 96, 128
        node = 0
        for i in range(length):
            bit = number >> (width - 1 - i) & 1
            if i == length - 1:
                nodes[node][bit] = ('data', w.add(value))
            else:
                if nodes[node][bit] is None:
                    nodes.append([None, None])
                    nodes[node][bit] = len(nodes) - 1
                node = nodes[node][bit]
    count = len(nodes)
    tree = b''
    for pair in nodes:
        a, b = (count if x is None else x if isinstance(x, int)
                else count + 16 + x[1] for x in pair)
        if bits == 28:
            tree += (a & 0xFFFFFF).to_bytes(3, 'big') + bytes(
                [a >> 24 << 4 | b >> 24]) + (b & 0xFFFFFF).to_bytes(3, 'big')
        else:
            tree += a.to_bytes(bits // 8, 'big') + b.to_bytes(
                bits // 8, 'big')
    meta = {
        'binary_format_major_version': U16(2),
        'binary_format_minor_version': U16(0),
        'build_epoch': U64(1700000000),
        'database_type': kind,
        'description': {'en': 'for a test'},
        'ip_version': U16(ip),
        'languages': ['en', 'de'],
        'node_count': count,
        'record_size': U16(bits),
    }
    return tree + bytes(16) + w.data + b'\xab\xcd\xefMaxMind.com' + \
        Writer().encode(meta, 0, False)


def named(en, de=None, **more):
    names = {'en': en}
    if de:
        names['de'] = de
    return {**more, 'names': names}


ulm = {
    'city': named('Ulm', geoname_id=2820256),
    'continent': named('Europe', 'Europa', code='EU'),
    'country': named('Germany', 'Deutschland', iso_code='DE'),
    'location': {'accuracy_radius': U16(20), 'latitude': 48.4,
                 'longitude': 9.9833, 'time_zone': 'Europe/Berlin'},
    'postal': {'code': '89073'},
    'subdivisions': [named('Baden-W\u00fcrttemberg', iso_code='BW')],
}
lima = {
    'city': named('Lima'),
    'continent': named('South America', 'S\u00fcdamerika', code='SA'),
    'country': named('Peru', iso_code='PE'),
    'location': {'accuracy_radius': U16(100), 'latitude': -12.0432,
                 'longitude': -77.0282, 'time_zone': 'America/Lima'},
}
odd = {
    'array': [1, 2, U16(3)], 'boolean': True, 'no': False,
    'double': 42.123456, 'float': Single(1.1), 'int32': -268435456,
    'map': {'mapX': {'arrayX': [7, 8, 9], 'utf8': 'hello'}},
    'uint16': U16(100), 'uint32': 4294967295, 'uint64': U64(2 ** 62),
    'uint128': U128(5), 'zero': 0, 'empty': '', 'none': {}, 'nothing': [],
    'text': 'x' * 40, 'long': 'y' * 300,
}
more = [('10.%d.0.0/16' % i, {'number': i, 'net': 'net %d' % i, 'filler':
                              'z' * 60}) for i in range(1, 40)]
bases = [
    ('CITY', database(24, 6, 'Test-City', [
        ('198.51.100.0/24', ulm), ('203.0.113.128/25', lima),
        ('2001:db8:1::/48', ulm), ('2001:db8:2::1/128', lima)]),
     ['198.51.100.7', '198.51.101.7', '203.0.113.200', '203.0.113.1',
      '2001:db8:1:5::9', '2001:db8:2::1', '2001:db8:2::2', '::1']),
    ('TYPES', database(28, 4, 'Test-Types', [
        ('192.0.2.0/24', odd), ('0.0.0.0/2', {'low': True})] + []),
     ['192.0.2.255', '1.2.3.4', '255.255.255.255']),
    ('NETS', database(32, 4, 'Test-Nets', more),
     ['10.1.2.3', '10.39.0.1', '10.40.0.1', '10.20.30.40', '11.0.0.0']),
]


def quoted(s):
    s = s.replace("'", "''")
    parts = [s[i:i + 60] for i in range(0, len(s), 60)]
    return "'" + "' +\n    '".join(parts) + "'"


print('{ maxminddb %s, written by src/geoip_goldens.py }\n' % version(
    'maxminddb'))
rows = []
for name, data, asked in bases:
    print('const\n  %s: string =\n    %s;\n' % (name, quoted(data.hex())))
    db = maxminddb.open_database(io.BytesIO(data), maxminddb.MODE_FD)
    for ip in asked:
        value, prefix = db.get_with_prefix_len(ip)
        rows.append("    (Base: '%s'; Ip: '%s'; Prefix: %d; Entry:\n    %s)"
                    % (name, ip, prefix, quoted(json.dumps(value))))
print('type\n  TLookup = record\n    Base, Ip: string;\n    Prefix: Integer;'
      '\n    Entry: string;\n  end;\n\nconst')
print('  LOOKUPS: array[0..%d] of TLookup = (' % (len(rows) - 1))
print(',\n'.join(rows) + ');')
