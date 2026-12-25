#!/usr/bin/env python3
"""Results of nmap 7.94 as python-nmap 0.7.1 reads them, for units/fpc/Nmap.

Writes units/fpc/Nmap/nmap_goldens.inc: scans of servers that this script
starts on the loopback, a list scan, and one document put together by hand
for what a scan of the loopback does not show (systems, MAC addresses,
several names, scripts about the host).
Run as root: python3 src/nmap_goldens.py
"""
import json
import socket
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

import nmap

OUT = Path(__file__).resolve().parents[1] / "units/fpc/Nmap/nmap_goldens.inc"
rows = []

MADE = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE nmaprun>
<!-- made by hand after the DTD of nmap -->
<nmaprun scanner="nmap" args="nmap -oX - -O 192.0.2.0/30" start="1700000000"
 startstr="Tue Nov 14 22:13:20 2023" version="7.94" xmloutputversion="1.05">
<scaninfo type="syn" protocol="tcp" numservices="2" services="22,80"/>
<scaninfo type="udp" protocol="udp" numservices="1" services="53"/>
<host starttime="1700000000" endtime="1700000009">
<status state="up" reason="arp-response" reason_ttl="0"/>
<address addr="192.0.2.2" addrtype="ipv4"/>
<address addr="00:11:22:33:44:55" addrtype="mac" vendor="Cimsys; &quot;x&quot;"/>
<hostnames><hostname name="www.example.org" type="user"/>
<hostname name="host.example.org" type="PTR"/></hostnames>
<ports><extraports state="closed" count="1"/>
<port protocol="tcp" portid="22"><state state="open" reason="syn-ack"
 reason_ttl="64"/><service name="ssh" product="OpenSSH"
 version="9.6p1; &quot;Ubuntu&quot;" extrainfo="Ubuntu Linux; protocol 2.0"
 ostype="Linux" method="probed" conf="10"><cpe>cpe:/a:openbsd:openssh:9.6p1</cpe>
<cpe>cpe:/o:linux:linux_kernel</cpe></service>
<script id="ssh-hostkey" output="&#xa;  256 aa:bb (ED25519)"><table>
<elem key="type">ssh-ed25519</elem></table></script>
<script id="banner" output="SSH-2.0-OpenSSH"/></port>
<port protocol="udp" portid="53"><state state="open|filtered"
 reason="no-response" reason_ttl="0"/><service name="domain" method="table"
 conf="3"/></port></ports>
<os><portused state="open" proto="tcp" portid="22"/>
<osmatch name="Linux 5.0 - 5.14" accuracy="98" line="68942">
<osclass type="general purpose" vendor="Linux" osfamily="Linux" osgen="5.X"
 accuracy="98"><cpe>cpe:/o:linux:linux_kernel:5</cpe></osclass></osmatch>
<osmatch name="MikroTik RouterOS 7.2" accuracy="95" line="1">
<osclass type="router" vendor="MikroTik" osfamily="RouterOS" osgen="7.X"
 accuracy="95"><cpe>cpe:/o:mikrotik:routeros:7</cpe>
<cpe>cpe:/o:linux:linux_kernel:5.6.3</cpe></osclass>
<osclass type="general purpose" vendor="Linux" osfamily="Linux" osgen="5.X"
 accuracy="95"/></osmatch></os>
<uptime seconds="123456" lastboot="Mon Nov 13 11:55:44 2023"/>
<hostscript><script id="nbstat" output="NetBIOS name: X"/>
<script id="smb-os" output="none"/></hostscript>
</host>
<host><status state="up" reason="user-set" reason_ttl="0"/>
<address addr="2001:db8::7" addrtype="ipv6"/><hostnames/>
<ports><port protocol="tcp" portid="80"><state state="closed"
 reason="reset" reason_ttl="64"/><service name="http" method="table"
 conf="3"/></port></ports></host>
<runstats><finished time="1700000009" timestr="Tue Nov 14 22:13:29 2023"
 summary="" elapsed="9.12" exit="success"/><hosts up="2" down="2" total="4"/>
</runstats></nmaprun>
"""


class Handler(BaseHTTPRequestHandler):
    server_version = "Test/1.0"
    sys_version = ""

    def do_GET(self):
        body = b"<title>A page</title>"
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Quiet(HTTPServer):
    def handle_error(self, *args):   # nmap ends some connections early
        pass


web = Quiet(("127.0.0.1", 0), Handler)
threading.Thread(target=web.serve_forever, daemon=True).start()
other = socket.socket()
other.bind(("127.0.0.1", 0))        # not listening: a closed port
ports = "%d,%d" % (web.server_port, other.getsockname()[1])


def flatten(value, path=""):
    if isinstance(value, dict):
        for key, item in value.items():
            yield from flatten(item, path + "/" + str(key))
    elif isinstance(value, list):
        for i, item in enumerate(value):
            yield from flatten(item, path + "/" + str(i))
    else:
        yield path + "=" + json.dumps(value)[1:-1] if isinstance(
            value, str) else path + "=" + str(value)


def add(xml):
    scanner = nmap.PortScanner()
    result = scanner.analyse_nmap_xml_scan(xml)
    fields = [xml, "\n".join(flatten(result)),
              scanner.csv().replace("\r\n", "\n"),
              " ".join(scanner.all_hosts())]
    rows.append(" ".join("x" + f.encode().hex() for f in fields))


def run(*args):
    return subprocess.run(["nmap", "-oX", "-", *args], check=True,
                          capture_output=True).stdout.decode()


add(MADE)
add(run("-p", ports, "-sV", "--script", "http-title,banner", "127.0.0.1"))
add(run("-p", ports, "-sT", "-n", "127.0.0.1", "127.0.0.2"))
add(run("-sL", "-n", "192.0.2.8/30"))
add(run("-sn", "-n", "127.0.0.1"))

with OUT.open("w", newline="\n") as f:
    f.write("{ Recorded by src/nmap_goldens.py from nmap 7.94 and "
            "python-nmap 0.7.1; do not\n  edit. }\nconst\n"
            "  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 200] for j in range(0, len(row), 200)]
        f.write("    " + " +\n    ".join("'%s'" % p for p in parts)
                + (",\n" if i < len(rows) - 1 else ");\n"))
print(len(rows), "rows")
