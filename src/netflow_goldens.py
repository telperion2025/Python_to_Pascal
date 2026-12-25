#!/usr/bin/env python3
"""Export packets of softflowd 1.1 as netflow 0.12 reads them, and sFlow
datagrams as sflowtool 6 prints them, for units/fpc/NetFlow.

Writes flow_elements.inc and netflow_goldens.inc there. Needs softflowd and
sflowtool in the PATH.
Run: python3 src/netflow_goldens.py
"""
import re
import socket
import struct
import subprocess
import tempfile
from pathlib import Path

import netflow
from netflow.ipfix import IPFIXFieldTypes
from netflow.v9 import V9_FIELD_TYPES
from scapy.all import (ICMP, IP, TCP, UDP, Ether, IPv6, Raw, bind_layers,
                       wrpcap)

DIR = Path(__file__).resolve().parents[1] / "units/fpc/NetFlow"
rows = []

# ---- the registry ----

KINDS = {
    "unsigned8": "Unsigned", "unsigned16": "Unsigned",
    "unsigned32": "Unsigned", "unsigned64": "Unsigned",
    "signed8": "Signed", "signed16": "Signed", "signed32": "Signed",
    "signed64": "Signed", "float32": "Float", "float64": "Float",
    "boolean": "Boolean", "macAddress": "Mac", "string": "String",
    "dateTimeSeconds": "Seconds", "dateTimeMilliseconds": "Milliseconds",
    "dateTimeMicroseconds": "Ntp", "dateTimeNanoseconds": "Ntp",
    "ipv4Address": "Ip", "ipv6Address": "Ip"}
elements = {}
for entry in IPFIXFieldTypes.iana_field_types:
    if entry[1] and entry[1] != "Reserved" and " " not in entry[1]:
        elements[entry[0]] = (entry[1], KINDS.get(entry[2], "Bytes"))
with (DIR / "flow_elements.inc").open("w", newline="\n") as f:
    f.write("{ Written by src/netflow_goldens.py from the registry of IANA, "
            "\"IPFIX\n  Information Elements\"; do not edit. }\nconst\n"
            "  ELEMENTS: array[0..%d] of record\n    Id: Word;\n"
            "    Name: string;\n    Kind: TFlowKind;\n  end = (\n"
            % (len(elements) - 1))
    items = sorted(elements.items())
    for i, (number, (name, kind)) in enumerate(items):
        f.write("    (Id: %d; Name: '%s';\n      Kind: fk%s)%s\n"
                % (number, name, kind, "," if i < len(items) - 1 else ");"))


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        "x" + (f.encode() if isinstance(f, str) else f).hex()
        for f in fields]))


# ---- NetFlow and IPFIX by softflowd ----

A, B = "10.0.0.9", "10.0.0.5"
ether = Ether(src="02:00:00:00:00:01", dst="02:00:00:00:00:02")
packets = []
t = 1700000000.0
for i, flags in enumerate("S A PA FA".split()):
    for src, dst, sp, dp in ((A, B, 35676, 8000), (B, A, 8000, 35676)):
        p = ether / IP(src=src, dst=dst, tos=16) / TCP(
            sport=sp, dport=dp, flags=flags) / Raw(b"x" * (i * 10))
        p.time = t
        t += 0.25
        packets.append(p)
for layer in (UDP(sport=5353, dport=53) / Raw(b"q" * 30), ICMP()):
    p = ether / IP(src=A, dst="192.0.2.77") / layer
    p.time = t
    packets.append(p)
p = ether / IPv6(src="2001:db8::1", dst="2001:db8::2") / UDP(
    sport=1000, dport=2000) / Raw(b"z" * 100)
p.time = t + 1
packets.append(p)


def export(version, extra=()):
    server = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    server.bind(("127.0.0.1", 0))
    server.settimeout(3)
    with tempfile.TemporaryDirectory() as d:
        pcap = d + "/p.pcap"
        wrpcap(pcap, packets)
        subprocess.run(
            ["softflowd", "-r", pcap, "-v", str(version), "-n",
             "127.0.0.1:%d" % server.getsockname()[1], "-p", d + "/pid",
             "-c", d + "/ctl", "-d", *extra], check=True,
            capture_output=True)
    result = []
    try:
        while True:
            result.append(server.recv(65535))
            server.settimeout(0.3)
    except socket.timeout:
        return result


def plain_flows(data_set, template):
    """netflow takes the padding of a set for one more flow; cut that off."""
    size = sum(field.field_length for field in template.fields)
    data_set.flows = data_set.flows[:(data_set.length - 4) // size]


read = netflow.v9.V9DataFlowSet.__init__


def read_set(self, data, template):
    read(self, data, template)
    plain_flows(self, template)


netflow.v9.V9DataFlowSet.__init__ = read_set

BY_NAME = {v: k for k, v in V9_FIELD_TYPES.items()}
BY_NAME.update({v[0]: k for k, v in elements.items()})
FIXED = {"IPV4_SRC_ADDR": 8, "IPV4_DST_ADDR": 12, "NEXT_HOP": 15, "INPUT": 10,
         "OUTPUT": 14, "IN_PACKETS": 2, "IN_OCTETS": 1, "FIRST_SWITCHED": 22,
         "LAST_SWITCHED": 21, "SRC_PORT": 7, "DST_PORT": 11, "TCP_FLAGS": 6,
         "PROTO": 4, "TOS": 5, "SRC_AS": 16, "DST_AS": 17, "SRC_MASK": 9,
         "DST_MASK": 13}


def number(value):
    if isinstance(value, bool):
        return int(value)
    if isinstance(value, str) and re.fullmatch(r"[0-9a-f:]+|[0-9.]+", value):
        import ipaddress
        try:
            return int(ipaddress.ip_address(value))
        except ValueError:
            pass
    if isinstance(value, str):
        return int.from_bytes(value.encode(), "big")
    if isinstance(value, tuple):
        return (value[0] << 32) | value[1]
    if isinstance(value, bytes):
        return int.from_bytes(value, "big")
    return value


def record(version, data, templates):
    p = netflow.parse_packet(data, templates)
    # netflow does not tell the numbers of a company from those of the
    # registry, so one of two fields with the same number is lost
    twins = {f.id for fields in templates["ipfix"].values() for f in fields
             if hasattr(f, "enterprise_number")}
    flows = []
    for flow in p.flows:
        fields = []
        for name, value in flow.data.items():
            if version in (1, 5):
                if name not in FIXED:
                    continue
                key = FIXED[name]
            else:
                key = BY_NAME[name]
                if key == 0:    # it does not know the number
                    continue
            if key not in twins:
                fields.append((key, number(value)))
        flows.append(",".join("%d=%x" % f for f in sorted(fields)))
    h = p.header
    add("flow", str(version), str(getattr(h, "sequence", getattr(
        h, "sequence_number", 0))), data, ";".join(flows))


for version, extra in ((1, ()), (5, ("-s", "1")), (9, ("-6",)),
                       (10, ("-6",)), (10, ("-6", "-b", "-T", "ether")),
                       (9, ("-6", "-A", "milli")),
                       (10, ("-6", "-A", "nano"))):
    templates = {"netflow": {}, "ipfix": {}}
    for data in export(version, extra):
        record(version, data, templates)
    add("forget")

# ---- sFlow ----


def u32(*values):
    return struct.pack("!%dI" % len(values), *values)


def u64(value):
    return struct.pack("!Q", value)


def opaque(data):
    return u32(len(data)) + data + bytes(-len(data) % 4)


def tagged(tag, data):
    return u32(tag) + opaque(data)


frame = bytes(ether / IP(src=A, dst=B) / TCP(sport=1, dport=80) / Raw(
    b"GET / HTTP/1.1\r\n"))[:61]
six = bytes(ether / IPv6(src="2001:db8::1", dst="2001:db8::2") / UDP(
    sport=7, dport=9))
header = tagged(1, u32(1, 1518, 4) + opaque(frame))
switch = tagged(1001, u32(10, 1, 20, 2))
router = tagged(1002, u32(1) + bytes([10, 0, 0, 254]) + u32(24, 16))
interface = tagged(1, u32(3, 6) + u64(10**9) + u32(1, 3) + u64(2**40 + 1)
                   + u32(1, 2, 3, 4, 5, 6) + u64(77) + u32(7, 8, 9, 10, 11, 2))
ethernet = tagged(2, u32(*range(1, 14)))
vlan = tagged(5, u32(10) + u64(2**33) + u32(1, 2, 3, 4))
processor = tagged(1001, u32(0, 2100, 2080) + u64(3997478912)
                   + u64(1083838464))
cpu = tagged(2003, struct.pack("!3f", 0.5, 1.25, 10.0) + u32(*range(1, 15)))
memory = tagged(2004, b"".join(u64(i * 10**9) for i in range(1, 8))
                + u32(1, 2, 3, 4))
disk = tagged(2005, u64(5) + u64(4) + u32(1234, 9) + u64(8) + u32(7, 6)
              + u64(5) + u32(4))
nio = tagged(2006, u64(100) + u32(1, 2, 3) + u64(200) + u32(4, 5, 6))
unknown = tagged(4000 << 12 | 5, b"private")


def datagram(samples, agent=u32(1) + bytes([192, 0, 2, 1])):
    return (u32(5) + agent + u32(100, 5250248, 4017060520, len(samples))
            + b"".join(samples))


def flow_sample(records, port_in=3, port_out=5):
    return tagged(1, u32(17, 3, 512, 100000, 2, port_in, port_out,
                         len(records)) + b"".join(records))


def counters(records, source=3):
    return tagged(2, u32(2503508, source, len(records)) + b"".join(records))


datagrams = [
    datagram([flow_sample([header, switch, router])]),
    datagram([flow_sample([tagged(1, u32(1, 62, 0) + opaque(six))], 3,
                          2 << 30 | 7)],
             u32(2) + bytes.fromhex("20010db8000000000000000000000009")),
    datagram([counters([interface, ethernet]), counters([vlan], 4)]),
    datagram([counters([processor], 2 << 24 | 1)]),
    datagram([counters([cpu, memory, disk, nio, unknown], 2 << 24 | 1),
              flow_sample([unknown, header])]),
    datagram([tagged(3, u32(18, 0, 70000, 1024, 5, 0, 0, 70000, 0, 70001, 1)
                     + header),
              tagged(4, u32(19, 0, 70000, 1) + interface)]),
]
SKIP = {"datagramSourceIP", "datagramSize", "unixSecondsUTC", "localtime",
        "startDatagram", "endDatagram", "unixSecondsUTC_uS",
        "pcapTimestamp", "pcapTimestamp_uS", "startSample", "endSample"}
for d in datagrams:
    with tempfile.TemporaryDirectory() as folder:
        wrpcap(folder + "/s.pcap", [ether / IP(src="192.0.2.1", dst=B) / UDP(
            sport=9999, dport=6343) / Raw(d)])
        text = subprocess.run(["sflowtool", "-r", folder + "/s.pcap"],
                              check=True, capture_output=True).stdout.decode()
    lines = [x.rstrip() for x in text.split("\n")
             if x.strip() and x.split()[0] not in SKIP]
    add("sflow", d, "\n".join(lines))

with (DIR / "netflow_goldens.inc").open("w", newline="\n") as f:
    f.write("{ Recorded by src/netflow_goldens.py from netflow 0.12.2 and "
            "sflowtool; do\n  not edit. }\nconst\n"
            "  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 200] for j in range(0, len(row), 200)]
        f.write("    " + " +\n    ".join("'%s'" % p for p in parts)
                + (",\n" if i < len(rows) - 1 else ");\n"))
print(len(rows), "rows")
