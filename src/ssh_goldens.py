#!/usr/bin/env python3
"""Record keys, fingerprints and signatures for units/fpc/Ssh.

Writes units/fpc/Ssh/ssh_goldens.inc from ssh-keygen (OpenSSH 9.6p1) and
paramiko 5.1.0. The keys are new on each run and used nowhere else. Run:
    python3 src/ssh_goldens.py
"""
import subprocess
import tempfile
from pathlib import Path

import paramiko

OUT = Path(__file__).resolve().parents[1] / "units/fpc/Ssh/ssh_goldens.inc"
rows = []


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        str(f) if isinstance(f, int) else
        "x" + (f.encode() if isinstance(f, str) else f).hex()
        for f in fields]))


def keygen(*args):
    return subprocess.run(["ssh-keygen", *args], check=True,
                          capture_output=True, text=True).stdout


with tempfile.TemporaryDirectory() as tmp:
    for kind, bits, cls in (("ed25519", 256, paramiko.Ed25519Key),
                            ("rsa", 2048, paramiko.RSAKey),
                            ("ecdsa", 256, paramiko.ECDSAKey),
                            ("ecdsa", 384, paramiko.ECDSAKey),
                            ("ecdsa", 521, paramiko.ECDSAKey)):
        path = "%s/%s%d" % (tmp, kind, bits)
        keygen("-q", "-t", kind, "-b", str(bits), "-N", "", "-f", path,
               "-C", "a comment")
        text = Path(path).read_text()
        key = cls.from_private_key_file(path)
        algorithms = (["rsa-sha2-256", "rsa-sha2-512"] if kind == "rsa"
                      else [key.get_name()])
        add("key", bits, text, Path(path + ".pub").read_text().strip(),
            keygen("-lf", path).split()[1],
            keygen("-lE", "md5", "-f", path).split()[1][4:], key.asbytes())
        for a in algorithms:
            add("sign", text, a, "some data",
                key.sign_ssh_data(b"some data", a).asbytes())
        keygen("-q", "-p", "-N", "", "-m", "PEM", "-f", path) \
            if kind != "ed25519" else None
        add("same", text, Path(path).read_text(), "")
        if kind != "ed25519":
            keygen("-q", "-p", "-N", "secret", "-m", "PEM", "-f", path)
            add("same", text, Path(path).read_text(), "secret")
    keygen("-q", "-t", "ed25519", "-N", "secret", "-f", tmp + "/locked")
    add("locked", Path(tmp + "/locked").read_text())
    pub = keygen("-y", "-f", tmp + "/ed25519256").split()
    known = Path(tmp + "/known")
    known.write_text("plain.example,10.0.0.1 %s %s\n"
                     "[other.example]:2222 %s %s\n" % (*pub[:2], *pub[:2]))
    keygen("-q", "-H", "-f", str(known))
    add("known", known.read_text(), " ".join(pub[:2]))
    for host in ("plain.example", "[other.example]:2222"):
        hashed = paramiko.HostKeys.hash_host(host)
        add("hash", host, hashed)

with open(OUT, "w") as f:
    f.write("{ Recorded by src/ssh_goldens.py; do not edit. The keys in here"
            "\n  were made for it and open nothing. }\n")
    f.write("const\n  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    f.write(",\n".join("    " + " +\n    ".join(
        "'" + r[i:i + 200] + "'" for i in range(0, len(r), 200))
        for r in rows))
    f.write(");\n")
print(len(rows), "rows")
