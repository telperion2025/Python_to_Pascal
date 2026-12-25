#!/usr/bin/env python3
"""Messages of pysnmp 7.1 and values as Net-SNMP 5.9 prints them, for
units/fpc/Snmp.

Writes units/fpc/Snmp/snmp_goldens.inc. Needs snmpget in the PATH.
Run: python3 src/snmp_goldens.py
"""
import socket
import subprocess
import threading
from pathlib import Path

from pyasn1.codec.ber import decoder, encoder
from pyasn1.type import univ
from pysnmp.proto import api, rfc1902

OUT = Path(__file__).resolve().parents[1] / "units/fpc/Snmp/snmp_goldens.inc"
rows = []


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        "x" + (f.encode() if isinstance(f, str) else f).hex()
        for f in fields]))


O = "1.3.6.1.4.1.8072.9.1"
values = [
    ("int", v, rfc1902.Integer32(v))
    for v in (0, 1, -1, 127, 128, -128, -129, 32768, 2**31 - 1, -2**31)
] + [
    ("c32", v, rfc1902.Counter32(v)) for v in (0, 127, 128, 2**31, 2**32 - 1)
] + [
    ("g32", v, rfc1902.Gauge32(v)) for v in (0, 255, 256, 2**32 - 1)
] + [
    ("ticks", v, rfc1902.TimeTicks(v))
    for v in (0, 1, 99, 100, 5999, 6000, 360000, 8639999, 8640000, 17280001,
              599083, 2**32 - 1)
] + [
    ("c64", v, rfc1902.Counter64(v)) for v in (0, 2**32, 2**63, 2**64 - 1)
] + [
    ("oid", v, univ.ObjectIdentifier(v))
    for v in ("1.3.6.1.4.1.9", "0.0", "2.999.1", "1.3.6.1.4294967295")
] + [
    ("ip", v, rfc1902.IpAddress(v))
    for v in ("192.0.2.1", "0.0.0.0", "255.255.255.255")
] + [
    ("str", v, rfc1902.OctetString(v))
    for v in (b"", b"eth0", b'a "b" \\c', b"two\nlines\t.", b"\x00\x11\x22",
              bytes(range(40)), b"end\0", b"\0", b"caf\xc3\xa9", b" ",
              b"cisco Systems, Inc.\r\n170 West", b"mid\0dle", b"\x7f",
              b"x\0\0", bytes(range(16)))
] + [("null", "", univ.Null(""))]

# one responder for snmpget: any question is answered with the next value
server = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
server.bind(("127.0.0.1", 0))
port = server.getsockname()[1]
module = api.PROTOCOL_MODULES[api.SNMP_VERSION_2C]


def message(kind, version, community, request_id, binds, one=0, two=0):
    m = api.PROTOCOL_MODULES[version]
    pdu = getattr(m, kind)()
    if kind == "GetBulkRequestPDU":
        m.apiBulkPDU.set_defaults(pdu)
        m.apiBulkPDU.set_request_id(pdu, request_id)
        m.apiBulkPDU.set_non_repeaters(pdu, one)
        m.apiBulkPDU.set_max_repetitions(pdu, two)
        m.apiBulkPDU.set_varbinds(pdu, binds)
    else:
        m.apiPDU.set_defaults(pdu)
        m.apiPDU.set_request_id(pdu, request_id)
        m.apiPDU.set_varbinds(pdu, binds)
        if one:
            m.apiPDU.set_error_status(pdu, one)
            m.apiPDU.set_error_index(pdu, two)
    whole = m.Message()
    m.apiMessage.set_defaults(whole)
    m.apiMessage.set_community(whole, community)
    m.apiMessage.set_pdu(whole, pdu)
    return encoder.encode(whole)


def serve(value):
    data, addr = server.recvfrom(65535)
    question, _ = decoder.decode(data, asn1Spec=module.Message())
    pdu = module.apiMessage.get_pdu(question)
    server.sendto(message("GetResponsePDU", api.SNMP_VERSION_2C, "public",
                          int(module.apiPDU.get_request_id(pdu)),
                          [(O, value)]), addr)


def shown(value):
    thread = threading.Thread(target=serve, args=(value,))
    thread.start()
    out = subprocess.run(
        ["snmpget", "-v2c", "-c", "public", "-On", "-m", "", "-r0", "-t5",
         "127.0.0.1:%d" % port, O], capture_output=True).stdout
    thread.join()
    assert out.endswith(b"\n"), out
    return out[:-1]


for kind, plain, value in values:
    if not isinstance(plain, bytes):
        plain = str(plain)
    m = message("GetResponsePDU", api.SNMP_VERSION_2C, "public", 1,
                [(O, value)])
    add("value", kind, plain, m, shown(value))
for name in ("noSuchObject", "noSuchInstance", "endOfMibView"):
    value = getattr(rfc1902, name, None)
    if value is None:
        from pysnmp.proto import rfc1905
        value = getattr(rfc1905, name)
    m = message("GetResponsePDU", api.SNMP_VERSION_2C, "public", 1,
                [(O, value)])
    add("mark", m, value.prettyPrint(), shown(value))

null = univ.Null("")
two = [("1.3.6.1.2.1.1.3.0", null), ("1.3.6.1.4.1.9.2.1.61.0", null)]
for kind, tag in (("GetRequestPDU", 0xA0), ("GetNextRequestPDU", 0xA1)):
    for version in (api.SNMP_VERSION_1, api.SNMP_VERSION_2C):
        add("message", str(tag), str(int(version)), "secret", "1234567",
            "0", "0", message(kind, version, "secret", 1234567, two))
add("message", str(0xA5), "1", "public", "2147483647", "1", "50",
    message("GetBulkRequestPDU", api.SNMP_VERSION_2C, "public", 2147483647,
            two, 1, 50))
add("message", str(0xA2), "0", "public", "-5", "2", "1",
    message("GetResponsePDU", api.SNMP_VERSION_1, "public", -5, two, 2, 1))

# a trap of version 1
m = api.PROTOCOL_MODULES[api.SNMP_VERSION_1]
trap = m.TrapPDU()
m.apiTrapPDU.set_defaults(trap)
m.apiTrapPDU.set_enterprise(trap, (1, 3, 6, 1, 4, 1, 9))
m.apiTrapPDU.set_agent_address(trap, "192.0.2.9")
m.apiTrapPDU.set_generic_trap(trap, "enterpriseSpecific")
m.apiTrapPDU.set_specific_trap(trap, 17)
m.apiTrapPDU.set_timestamp(trap, 3000000000)
m.apiTrapPDU.set_varbinds(trap, two[:1])
whole = m.Message()
m.apiMessage.set_defaults(whole)
m.apiMessage.set_community(whole, "public")
m.apiMessage.set_pdu(whole, trap)
add("trap1", encoder.encode(whole))

with OUT.open("w", encoding="ascii", newline="\n") as f:
    f.write("{ Recorded by src/snmp_goldens.py from pysnmp and Net-SNMP; do "
            "not edit. }\nconst\n  GOLDENS: array[0..%d] of string = (\n"
            % (len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 200] for j in range(0, len(row), 200)]
        f.write("    " + " +\n    ".join("'%s'" % p for p in parts)
                + (",\n" if i < len(rows) - 1 else ");\n"))
print(len(rows), "rows")
