#!/usr/bin/env python3
"""Record packets of scapy 2.8.0 and filters of tcpdump for units/fpc/Packets.

Writes packets_goldens.inc: the bytes of packets with their summary, the text
of show2 and the session; capture files of Wireshark's two formats; and which
packets tcpdump 4.99 picks for a filter.

Left out of the text of show2: the fields of ICMP extensions, which the unit
does not have, and a field unused of length 0. The names of ports are those
of the table in Packets.pas, since scapy takes them from /etc/services.
Run: python3 src/packets_goldens.py
"""
import re
import subprocess
import tempfile
from pathlib import Path

from scapy.all import (ARP, BOOTP, DHCP, DNS, DNSQR, DNSRR, ICMP, IP, TCP, UDP,
                       CookedLinux, Dot1Q, Ether, ICMPv6EchoReply,
                       ICMPv6EchoRequest, ICMPv6ND_NA, ICMPv6ND_NS,
                       ICMPv6NDOptDstLLAddr, ICMPv6NDOptSrcLLAddr,
                       IPv6, IPv6ExtHdrHopByHop, Loopback, Padding, PacketList,
                       Raw, hexdump, wrpcap, wrpcapng)
from scapy.layers.l2 import CookedLinuxV2

ROOT = Path(__file__).resolve().parents[1]
UNIT = (ROOT / "units/fpc/Packets/Packets.pas").read_text()
rows = []

table = UNIT[UNIT.index("SERVICES: array"):]
table = re.sub(r"\s+", " ", table[:table.index(");")])
services = {int(n): s for n, s in
            re.findall(r"Value: (\d+); Name: '(\w+)'", table)}
for layer in (TCP, UDP):
    for field in ("sport", "dport"):
        names = layer().get_field(field)
        names.i2s = dict(services)
        names.s2i = {s: n for n, s in services.items()}


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        str(f) if isinstance(f, int) else
        "x" + (f.encode() if isinstance(f, str) else f).hex()
        for f in fields]))


A, B = "00:11:22:33:44:55", "00:11:22:33:44:66"
eth = Ether(src=A, dst=B)
ip = IP(src="10.0.0.1", dst="10.0.0.2")
back = IP(src="10.0.0.2", dst="10.0.0.1")
ip6 = IPv6(src="fe80::1", dst="2001:db8::2")
PACKETS = [
    Ether(dst="ff:ff:ff:ff:ff:ff", src=A) /
    ARP(psrc="10.0.0.1", pdst="10.0.0.2", hwsrc=A),
    eth / ARP(op=2, psrc="10.0.0.2", pdst="10.0.0.1", hwsrc=B, hwdst=A),
    eth / ARP(op=3, psrc="10.0.0.2", pdst="10.0.0.1", hwsrc=B, hwdst=A) /
    Padding(b"\0" * 18),
    eth / Dot1Q(vlan=5, prio=3) / IP(src="10.0.0.1", dst="10.0.0.2",
                                     flags="DF", tos=16) /
    TCP(sport=40000, dport=80, flags="PA", seq=1, ack=4294967295,
        options=[("MSS", 1460), ("NOP", None), ("WScale", 7), ("SAckOK", b""),
                 ("Timestamp", (1, 2)), (77, b"ab"), ("SAck", (5, 9))]) /
    b"GET / HTTP/1.0\r\n\r\n",
    eth / ip / TCP(sport=443, dport=50000, flags="SA"),
    eth / ip / TCP(sport=50001, dport=22, flags="FSRPAUECN") /
    Padding(b"\0" * 6),
    ip / ICMP(id=5, seq=2) / b"\x00\xffabc'\"\\~\x7f\t",
    ip / ICMP(type=0, id=5, seq=2),
    ip / ICMP(type=3, code=3) / back / UDP(sport=1, dport=33434),
    ip / ICMP(type=3, code=4, nexthopmtu=1400) / back / TCP(sport=1, dport=80),
    ip / ICMP(type=11, code=0) / back / ICMP(id=9, seq=1),
    ip / ICMP(type=5, code=1, gw="1.2.3.4") / back /
    UDP(sport=1, dport=33434) / b"x",
    IP(src="10.0.0.1", dst="10.0.0.2", flags="MF", id=7) / UDP(sport=9,
                                                               dport=7) /
    (b"y" * 8),
    IP(src="10.0.0.1", dst="10.0.0.2", frag=2, id=7, proto=17) / (b"y" * 8),
    IP(src="10.0.0.1", dst="224.0.0.5", proto=89) / b"ospf",
    eth / ip / UDP(sport=50000, dport=53) /
    DNS(id=7, rd=1, qd=DNSQR(qname="www.a.org", qtype="AAAA")),
    eth / ip6 / UDP(sport=53, dport=4444) /
    DNS(id=7, qr=1, rd=1, ra=1, qd=DNSQR(qname="www.a.org"),
        an=[DNSRR(rrname="www.a.org", type="CNAME", rdata="b.org"),
            DNSRR(rrname="b.org", type="A", rdata="1.2.3.4", ttl=7),
            DNSRR(rrname="b.org", type="TXT", rdata=[b"hi", b"you"])],
        ns=DNSRR(rrname="b.org", type="NS", rdata="ns.b.org"),
        ar=DNSRR(rrname="ns.b.org", type="AAAA", rdata="::5")),
    ip / UDP(sport=53, dport=4444) / DNS(id=8, qr=1, rcode=3, qd=DNSQR(
        qname="no.a.org")),
    ip / UDP(sport=5353, dport=5353) / DNS(id=0, qd=DNSQR(
        qname="_http._tcp.local", qtype="PTR", unicastresponse=1)),
    eth / IP(src="0.0.0.0", dst="255.255.255.255") / UDP(sport=68, dport=67) /
    BOOTP(op=1, chaddr=bytes.fromhex(A.replace(":", "")), xid=77,
          flags="B") /
    DHCP(options=[("message-type", "discover"), ("client_id", b"\x01abc"),
                  ("hostname", b"pc"), ("requested_addr", "10.0.0.9"),
                  ("lease_time", 3600), ("param_req_list", [1, 3, 6]), "end"]),
    ip / UDP(sport=67, dport=68) /
    BOOTP(op=2, yiaddr="10.0.0.9", sname=b"srv", file=b"boot") /
    DHCP(options=[("message-type", "ack"), ("subnet_mask", "255.255.255.0"),
                  ("router", "10.0.0.1", "10.0.0.3"), "end", "pad", "pad"]),
    eth / ip6 / TCP(sport=1025, dport=8080, flags="") / b"z",
    eth / ip6 / Raw(b"no header"),
    Ether(src=A, dst=B, type=0x88cc) / b"lldp",
    Ether(src=A, dst=B, type=0x1234) / b"?",
    CookedLinux(proto=0x800, src=b"\0\x11\x22\x33\x44\x55\0\0", lladdrlen=6) /
    ip / UDP(sport=9, dport=9),
    Loopback() / ip / UDP(sport=9, dport=9) / b"abc",
]
LINKS = {Ether: 1, IP: 101, IPv6: 101, CookedLinux: 113, Loopback: 0}
SKIP = ("extpad", "ext  ", "unused    = b''")
wires = []
for p in PACKETS:
    link = LINKS[type(p)]
    wire = bytes(p)
    q = type(p)(wire)
    text = q.show(dump=True)
    text = "\n".join(l for l in text.split("\n") if not
                     l.strip().startswith(SKIP))
    if type(p) in (CookedLinux, Loopback):
        # shown differently: see the header of Packets.pas
        text = ""
    add("packet", link, wire, q.summary(), text)
    if link == 1:
        name = list(PacketList([q]).sessions())[0]
        add("session", link, wire, name)
        wires.append(q)
for p in (ip6 / ICMPv6EchoRequest(id=1, seq=2, data=b"zz"),
          ip6 / ICMPv6EchoReply(id=1, seq=2),
          ip6 / ICMPv6ND_NS(tgt="fe80::2") / ICMPv6NDOptSrcLLAddr(lladdr=A),
          ip6 / ICMPv6ND_NA(tgt="fe80::2", R=1, S=1, O=0) /
          ICMPv6NDOptDstLLAddr(lladdr=A),
          ip6 / IPv6ExtHdrHopByHop() / UDP(sport=1, dport=2) / b"abc"):
    add("icmp6", bytes(p))
q = PACKETS[3].__class__(bytes(PACKETS[3]))
for form in ("%IP.src%:%TCP.sport% > %-12s,IP.dst%|%r,TCP.flags%|%TCP.flags%",
             "%03xr,IP.proto% %5s,IP.ttl% %IP.chksum% %% %5dr,IP.ttl%"):
    add("sprintf", bytes(q), form, q.sprintf(form))
add("hexdump", bytes(q), hexdump(q, dump=True))

FILTERS = ["tcp", "udp", "icmp", "arp", "ip", "ip6", "port 80", "tcp port 80",
           "udp port 80", "src port 443", "dst port 53", "port 53 or port 67",
           "port 80 or 53", "portrange 50-70", "tcp and (port 443 or port 22)",
           "tcp and port 443 or port 22", "not tcp", "! udp and ip",
           "host 10.0.0.1", "src host 10.0.0.2", "src 10.0.0.1",
           "dst net 10.0.0.0/24", "net 10", "src or dst host 10.0.0.2",
           "src and dst net 10.0.0.0/8", "ip host 10.0.0.2",
           "arp host 10.0.0.2", "ether host 00:11:22:33:44:55",
           "ether src 00:11:22:33:44:55", "ether dst ff:ff:ff:ff:ff:ff",
           "broadcast", "less 60", "greater 100", "ip proto 17", "proto 6",
           "host fe80::1", "ip6 net 2001:db8::/32", "tcp src port 443",
           "port http or port https", "not (arp or ip6)", "vlan", "vlan 5",
           "vlan 6", "ip proto \\udp", "udp && port domain || arp"]
with tempfile.TemporaryDirectory() as tmp:
    path = tmp + "/all.pcap"
    for i, p in enumerate(wires):
        p.time = 1700000000 + i + 0.25
    wrpcap(path, wires)
    data = Path(path).read_bytes()
    add("pcap", data, len(wires))
    small = wires[:3]
    wrpcapng(tmp + "/ng", small)
    add("pcap", Path(tmp + "/ng").read_bytes(), 3)
    from scapy.utils import PcapWriter
    w = PcapWriter(tmp + "/big", endianness=">", nano=True)
    for p in small:
        w.write(p)
    w.close()
    add("pcap", Path(tmp + "/big").read_bytes(), 3)
    for f in FILTERS:
        out = subprocess.run(["tcpdump", "-r", path, "-w", "-", f],
                             capture_output=True, check=True).stdout
        (Path(tmp) / "out").write_bytes(out)
        from scapy.all import rdpcap
        got = rdpcap(tmp + "/out")
        add("filter", f, " ".join(str(int(p.time) - 1700000000) for p in got))
    for f in ("port", "tcp and", "(tcp", "foo", "host 1.2.3.4.5", "port 99999",
              "tcp udp", "and tcp"):
        bad = subprocess.run(["tcpdump", "-r", path, "-w", "-", f],
                             capture_output=True).returncode
        assert bad, f
        add("badfilter", f)

OUT = ROOT / "units/fpc/Packets/packets_goldens.inc"
with open(OUT, "w") as f:
    f.write("{ Recorded by src/packets_goldens.py from scapy 2.8.0 and"
            " tcpdump;\n  do not edit. }\n")
    f.write("const\n  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    f.write(",\n".join("    " + " +\n    ".join(
        "'" + r[i:i + 200] + "'" for i in range(0, len(r), 200))
        for r in rows))
    f.write(");\n")
print(len(rows), "rows")
