#!/usr/bin/env python3
"""What pySerial 3.5 does with a port and with the devices of a made-up /sys,
for units/fpc/SerialPort.

Writes units/fpc/SerialPort/serial_goldens.inc. Runs on Linux.
Run: python3 src/serial_goldens.py
"""

import os
import pty
import shutil
import sys
import tempfile
import termios
from pathlib import Path

import serial
from serial.tools import list_ports_common, list_ports_linux

HERE = Path(__file__).resolve().parents[1] / "units/fpc/SerialPort"
OUT = HERE / "serial_goldens.inc"
sys.path.insert(0, str(Path(__file__).resolve().parent))


def quote(text):
    return "'" + text.replace("'", "''") + "'"


# ---- the settings that a terminal gets ------------------------------------

def attributes(**settings):
    master, slave = pty.openpty()
    try:
        port = serial.Serial(os.ttyname(slave), **settings)
        a = termios.tcgetattr(port.fd)
        port.close()
        return (a[0], a[1], a[2] & ~0o10017, a[3], a[2] & 0o10017,
                a[6][termios.VMIN] if isinstance(a[6][termios.VMIN], int)
                else a[6][termios.VMIN][0],
                a[6][termios.VTIME] if isinstance(a[6][termios.VTIME], int)
                else a[6][termios.VTIME][0])
    finally:
        os.close(master)
        os.close(slave)


CASES = []
for baud in (50, 1200, 9600, 57600, 115200, 921600, 4000000, 31250, 250000):
    CASES.append((baud, 8, "N", 1, False, False, -1))
for size in (5, 6, 7):
    CASES.append((9600, size, "N", 1, False, False, -1))
for parity in "EOMS":
    CASES.append((9600, 8, parity, 1, False, False, -1))
CASES += [(9600, 8, "N", 1.5, False, False, -1),
          (9600, 8, "N", 2, False, False, -1),
          (9600, 8, "N", 1, True, False, -1),
          (9600, 8, "N", 1, False, True, -1),
          (19200, 7, "E", 2, True, True, 0.5)]

lines = []
for baud, size, parity, stop, xon, rts, inter in CASES:
    got = attributes(baudrate=baud, bytesize=size, parity=parity,
                     stopbits=stop, xonxoff=xon, rtscts=rts,
                     inter_byte_timeout=None if inter < 0 else inter)
    lines.append("  CheckAttributes(%d, %d, '%s', %s, %s, %s, %s, '%s');" % (
        baud, size, parity, stop, xon, rts, inter,
        " ".join("%x" % x for x in got)))

# ---- the list of ports ----------------------------------------------------

sys.path.insert(0, str(HERE))
root = Path(tempfile.mkdtemp())
tree = (HERE / "sysfs.txt").read_text()
for line in tree.splitlines():
    if not line or line.startswith("#"):
        continue
    kind, path, *rest = line.split("|")
    target = root / path
    target.parent.mkdir(parents=True, exist_ok=True)
    if kind == "f":
        target.write_text(rest[0] + "\n")
    elif kind == "d":
        target.mkdir(parents=True, exist_ok=True)
    else:
        target.symlink_to(root / rest[0])

source = Path(list_ports_linux.__file__).read_text()
source = source.replace("'/sys/", "'%s/sys/" % root)
source = source.replace("'/dev/", "'%s/dev/" % root)
module = {"__name__": "ports"}
exec(compile(source, "ports", "exec"), module)
ports = []
for info in sorted(module["comports"]()):
    ports.append("  CheckPort(%s);" % ", ".join(quote(str(x or "")) for x in (
        info.device.replace(str(root), ""), info.name, info.description,
        info.hwid, info.manufacturer, info.product, info.interface)))
shutil.rmtree(root)

names = ["ttyS10", "ttyS2", "ttyUSB0", "ttyACM11", "ttyACM2", "COM3", "COM12",
         "a1b2", "a1b10", "a01b3"]
ordered = sorted(list_ports_common.ListPortInfo(n) for n in names)

with open(OUT, "w", newline="\n") as f:
    f.write("{ Recorded by src/serial_goldens.py from pySerial %s; do not edit. }"
            "\n\n" % serial.__version__)
    f.write("{$IFDEF LINUX}\nprocedure RunAttributes;\nbegin\n")
    f.write("\n".join(lines) + "\nend;\n\n")
    f.write("procedure RunPorts;\nbegin\n")
    f.write("\n".join(ports))
    f.write("\nend;\n{$ENDIF}\n\nconst\n  PORT_NAMES = %s;\n  PORT_ORDER = %s;\n"
            % (quote(" ".join(names)), quote(" ".join(p.device for p in ordered))))
