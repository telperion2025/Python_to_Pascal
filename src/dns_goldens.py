#!/usr/bin/env python3
"""Record names, records and messages of dnspython 2.9.2 for units/fpc/Dns.

Writes units/fpc/Dns/dns_goldens.inc. Run: python3 src/dns_goldens.py
"""
import random
from pathlib import Path

import dns.flags
import dns.message
import dns.name
import dns.rcode
import dns.rdata
import dns.rdataclass
import dns.rdatatype
import dns.reversename
import dns.rrset

OUT = Path(__file__).resolve().parents[1] / "units/fpc/Dns/dns_goldens.inc"
rows = []
# dnspython puts the records of a set into a message in a random order
random.shuffle = lambda x: None


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        "x" + (f.encode() if isinstance(f, str) else f).hex()
        for f in fields]))


for text in ("www.example.org", "Example.ORG.", ".", "a\\.b.c", "a\\032b.c.",
             "a\\@b.c", "_dmarc.example.org", "x" * 63 + ".org", "*.a",
             "a\\200.b", "a\\$;x.b", "a..b", ".a", "x" * 64,
             ".".join(["x" * 60] * 5), "a\\300", "a\\12"):
    try:
        out = dns.name.from_text(text).to_text()
    except Exception:
        out = "error"
    add("name", text, out)
for a, b in (("www.example.org", "example.org"), ("example.org", "example.org"),
             ("example.org", "www.example.org"), ("xexample.org", "example.org"),
             ("a.B.c", "b.C"), ("a", ".")):
    n, z = dns.name.from_text(a), dns.name.from_text(b)
    add("sub", a, b, str(int(n.is_subdomain(z))))
for a in ("192.0.2.1", "45.55.99.72", "2001:db8::1", "::"):
    n = dns.reversename.from_address(a)
    add("reverse", a, n.to_text(), dns.reversename.to_address(n))

RECORDS = [
    ("A", "192.0.2.1"), ("AAAA", "2001:db8::1"), ("NS", "ns1.example.org."),
    ("CNAME", "a\\.b.example.org."), ("PTR", "host."), ("DNAME", "new.org."),
    ("SOA", "ns1.example.org. admin.example.org. 2024010101 7200 3600 "
            "1209600 4294967295"),
    ("MX", "10 mail.example.org."), ("MX", "0 ."),
    ("TXT", '"v=spf1 -all"'), ("TXT", '"one" "two \\"x\\" \\\\ \\200\\007"'),
    ("TXT", '""'), ("TXT", "word"), ("SPF", '"v=spf1 -all"'),
    ("SRV", "0 5 5060 sip.example.org."), ("HINFO", '"PC" "Linux"'),
    ("NAPTR", '100 10 "S" "SIP+D2U" "!^.*$!sip:a@b.c!" _sip._udp.b.c.'),
    ("RP", "admin.a.org. txt.a.org."), ("AFSDB", "1 afs.a.org."),
    ("CAA", '0 issue "letsencrypt.org"'), ("CAA", '128 iodef ""'),
    ("DS", "60485 5 1 2BB183AF5F22588179A53B0A98631FAD1A292118"),
    ("CDS", "60485 5 1 2bb183af5f22588179a53b0a98631fad1a292118"),
    ("DNSKEY", "257 3 13 " + "mdsswUyr3DPW132mOi8V9xESWE8jTo0dxCjjnopKl+GqJxpV"
     "XckHAeF+KkxLbxILfDLUT0rAK9iUzy1L53eKGQ=="),
    ("SSHFP", "4 2 " + "ab" * 32), ("TLSA", "3 1 1 " + "cd" * 32),
    ("RRSIG", "A 8 2 3600 20240201000000 20240101000000 12345 example.org. "
     "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8g"),
    ("NSEC", "b.example.org. A NS MX RRSIG NSEC CAA"),
    ("TYPE4711", "\\# 3 010203"), ("TYPE4711", "\\# 0"),
]
for kind, text in RECORDS:
    t = dns.rdatatype.from_text(kind)
    rd = dns.rdata.from_text("IN", t, text)
    add("record", kind, text, rd.to_wire(), rd.to_text())

BASE = "id 1234\nopcode QUERY\nrcode %s\nflags %s\n;QUESTION\n%s\n" \
       ";ANSWER\n%s\n;AUTHORITY\n%s\n;ADDITIONAL\n%s\n"
MESSAGES = [
    ("NOERROR", "RD", "www.example.org. IN A", "", "", ""),
    ("NXDOMAIN", "QR RD RA", "no.example.org. IN MX", "",
     "example.org. 60 IN SOA ns1.example.org. a.example.org. 1 2 3 4 5", ""),
    ("NOERROR", "QR AA RD RA AD CD", "www.example.org. IN A",
     "www.example.org. 300 IN CNAME web.example.org.\n"
     "web.example.org. 60 IN A 192.0.2.1\nweb.example.org. 60 IN A 192.0.2.2",
     "example.org. 3600 IN NS ns1.example.org.\n"
     "example.org. 3600 IN NS ns2.example.org.",
     "ns1.example.org. 9 IN A 192.0.2.9\n"
     "ns1.example.org. 9 IN AAAA 2001:db8::9"),
    ("NOERROR", "QR TC", "example.org. IN MX",
     "example.org. 1 IN MX 10 mail.example.org.\n"
     "example.org. 1 IN MX 20 mail.other.net.", "",
     "_sip._tcp.example.org. 5 IN SRV 1 2 3 mail.example.org.\n"
     "example.org. 5 IN TXT \"example.org\""),
]
for m in MESSAGES:
    msg = dns.message.from_text(BASE % m)
    add("message", msg.to_wire(), msg.to_text())
for payload, flags, rcode in ((1232, 0, 0), (4096, dns.flags.DO, 16)):
    msg = dns.message.from_text(BASE % MESSAGES[0])
    msg.use_edns(0, flags, payload)
    msg.set_rcode(rcode)
    add("message", msg.to_wire(), msg.to_text())

head = bytes([4, 210, 129, 0, 0, 1, 0, 0, 0, 0, 0, 0])
tail = b"\0\1\0\1"
for wire in (b"", head, head + b"\3www\0" + tail, head + b"\xc0\x0c" + tail,
             head + b"\xc0\x40" + tail, head + b"\x41a" + tail,
             head + b"\0" + tail + b"x", head + (b"\x3f" + b"x" * 63) * 4
             + b"\0" + tail, head[:7] + b"\1" + head[8:] + b"\0" + tail +
             b"\0\0\1\0\1\0\0\0\0\0\5\1\2\3\4\5",
             head[:7] + b"\1" + head[8:] + b"\0" + tail +
             b"\0\0\2\0\1\0\0\0\0\0\2\1a\0"):
    try:
        out = dns.message.from_wire(wire).to_text()
    except Exception:
        out = "error"
    add("wire", wire, out)

with open(OUT, "w") as f:
    f.write("{ Recorded by src/dns_goldens.py from dnspython 2.9.2; do not"
            " edit. }\n")
    f.write("const\n  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    f.write(",\n".join("    " + " +\n    ".join(
        "'" + r[i:i + 200] + "'" for i in range(0, len(r), 200))
        for r in rows))
    f.write(");\n")
print(len(rows), "rows")
