#!/usr/bin/env python3
"""Record reference results for units/fpc/Cryptography.

Writes units/fpc/Cryptography/cryptography_goldens.inc from cryptography
51.0.1, pycryptodome 4.8.0, pyasn1 and the openssl command. Run:
    python3 src/cryptography_goldens.py
Everything but the RSA, EC and PEM lines is the same on every run.
"""
import base64
import random
import subprocess
import tempfile
import warnings
from pathlib import Path

warnings.simplefilter("ignore")
from Crypto.Cipher import AES as PAES, DES as PDES, PKCS1_OAEP
from Crypto.Hash import SHA256 as PSHA256
from Crypto.PublicKey import RSA as PRSA
from Crypto.Signature import pkcs1_15
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives import hashes, hmac, padding, serialization
from cryptography.hazmat.primitives.asymmetric import ec, ed25519, rsa, x25519
from cryptography.hazmat.primitives.asymmetric import padding as apad
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes
from cryptography.hazmat.primitives.ciphers.aead import (
    AESCCM, AESGCM, ChaCha20Poly1305)
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
from cryptography.hazmat.primitives.kdf.scrypt import Scrypt
from pyasn1.codec.der import encoder
from pyasn1.type import univ

OUT = (Path(__file__).resolve().parents[1]
       / "units/fpc/Cryptography/cryptography_goldens.inc")
rnd = random.Random(20261225)
rows = []


def b(n):
    return rnd.randbytes(n)


def add(kind, *fields):
    out = [kind]
    for f in fields:
        if isinstance(f, str):
            f = f.encode()
        out.append(str(f) if isinstance(f, int) else ("x" + f.hex()))
    rows.append(" ".join(out))


def openssl_integer(v):
    with tempfile.NamedTemporaryFile() as out:
        subprocess.run(["openssl", "asn1parse", "-genstr", "INTEGER:%d" % v,
                        "-noout", "-out", out.name], check=True)
        return Path(out.name).read_bytes()


HASHES = [("md5", hashes.MD5), ("sha1", hashes.SHA1), ("sha224", hashes.SHA224),
          ("sha256", hashes.SHA256), ("sha384", hashes.SHA384),
          ("sha512", hashes.SHA512)]

# ciphers: algorithm mode key iv plain cipher
try:
    from cryptography.hazmat.decrepit.ciphers.algorithms import TripleDES
except ImportError:
    TripleDES = algorithms.TripleDES
from cryptography.hazmat.decrepit.ciphers import modes as old_modes


def mode(name):
    return getattr(modes, name, None) or getattr(old_modes, name)


for bits in (128, 192, 256):
    for name, block in [("ECB", 1), ("CBC", 1), ("CTR", 0), ("CFB", 0),
                        ("CFB8", 0), ("OFB", 0)]:
        for n in (0, 16, 64) if block else (0, 1, 16, 37, 100):
            key, iv, data = b(bits // 8), b(16), b(n)
            m = modes.ECB() if name == "ECB" else mode(name)(iv)
            e = Cipher(algorithms.AES(key), m).encryptor()
            add("cipher", 0, name, key, b"" if name == "ECB" else iv, data,
                e.update(data) + e.finalize())
for klen in (16, 24):
    for name in ("ECB", "CBC", "CFB", "CFB8", "OFB"):
        key, iv = b(klen), b(8)
        data = b(24 if name in ("ECB", "CBC") else 21)
        m = modes.ECB() if name == "ECB" else mode(name)(iv)
        e = Cipher(TripleDES(key), m).encryptor()
        add("cipher", 1, name, key, b"" if name == "ECB" else iv, data,
            e.update(data) + e.finalize())
for name in ("ECB", "CBC"):
    key, iv, data = b(8), b(8), b(40)
    e = (PDES.new(key, PDES.MODE_ECB) if name == "ECB"
         else PDES.new(key, PDES.MODE_CBC, iv))
    add("cipher", 2, name, key, b"" if name == "ECB" else iv, data,
        e.encrypt(data))
# the book's DES example
add("cipher", 2, "ECB", "mycipher", "", "user      "[:8],
    PDES.new(b"mycipher", PDES.MODE_ECB).encrypt(b"user    "))
for n in (0, 5, 200):
    key, iv, data = b(32), b(16), b(n)
    e = Cipher(algorithms.ChaCha20(key, iv), None).encryptor()
    add("cipher", 3, "", key, iv, data, e.update(data) + e.finalize())

# gcm: key iv aad plain cipher tag
for klen in (16, 24, 32):
    for nlen, alen, n in ((12, 0, 0), (12, 20, 33), (8, 5, 64), (16, 0, 1)):
        key, iv, aad, data = b(klen), b(nlen), b(alen), b(n)
        e = Cipher(algorithms.AES(key), modes.GCM(iv)).encryptor()
        e.authenticate_additional_data(aad)
        c = e.update(data) + e.finalize()
        add("gcm", key, iv, aad, data, c, e.tag)
        add("aead", 0, 16, key, iv, aad, data,
            AESGCM(key).encrypt(iv, data, aad))
for klen in (16, 24, 32):
    for nlen, tag, alen, n in ((7, 4, 0, 0), (12, 16, 9, 50), (13, 8, 300, 16)):
        key, iv, aad, data = b(klen), b(nlen), b(alen), b(n)
        add("aead", 1, tag, key, iv, aad, data,
            AESCCM(key, tag).encrypt(iv, data, aad))
for alen, n in ((0, 0), (12, 114), (0, 64)):
    key, iv, aad, data = b(32), b(12), b(alen), b(n)
    add("aead", 2, 16, key, iv, aad, data,
        ChaCha20Poly1305(key).encrypt(iv, data, aad))

for bits in (64, 128, 256):
    for n in (0, 1, 7, 8, 15, 16, 17, 32):
        data = b(n)
        p = padding.PKCS7(bits).padder()
        q = padding.ANSIX923(bits).padder()
        add("pad", bits, data, p.update(data) + p.finalize(),
            q.update(data) + q.finalize())
for bits in (64, 128):
    for tail in (b"\0", b"\x03\x02\x03", b"\x11", b"\xff", b"\0\0\x03", b"\1",
                 bytes([16] * 16), bytes([8] * 8), b"\2\2"):
        size = bits // 8
        data = b"A" * ((-len(tail)) % size) + tail
        res = []
        for cls in (padding.PKCS7, padding.ANSIX923):
            u = cls(bits).unpadder()
            try:
                res.append(b"+" + u.update(data) + u.finalize())
            except ValueError as e:
                res.append(b"-" + str(e).encode())
        add("unpad", bits, data, *res)

for i, (name, h) in enumerate(HASHES):
    for klen, n in ((0, 0), (20, 50), (200, 1000)):
        key, data = b(klen), b(n)
        d = hashes.Hash(h())
        d.update(data)
        m = hmac.HMAC(key, h())
        m.update(data)
        add("hash", i, key, data, d.finalize(), m.finalize())
    pw, salt = b(9), b(16)
    if i:
        add("pbkdf2", i, 1000, 40, pw, salt,
            PBKDF2HMAC(h(), 40, salt, 1000).derive(pw))
        add("hkdf", i, 100, pw, salt, b"info",
            HKDF(h(), 100, salt, b"info").derive(pw))
add("pbkdf2", 3, 100000, 32, "password", "0123456789abcdef",
    PBKDF2HMAC(hashes.SHA256(), 32, b"0123456789abcdef", 100000)
    .derive(b"password"))
add("hkdf", 3, 32, "secret", "", "",
    HKDF(hashes.SHA256(), 32, None, None).derive(b"secret"))
for n, r, p in ((16, 1, 1), (1024, 8, 16), (16384, 8, 1)):
    add("scrypt", n, r, p, 64, "password", "NaCl",
        Scrypt(b"NaCl", 64, n, r, p).derive(b"password"))

for data in (b"", b"Secret message", b(100)):
    key = base64.urlsafe_b64encode(b(32))
    iv, t = b(16), rnd.randrange(2**31)
    add("fernet", key, t, iv, data, Fernet(key)._encrypt_from_parts(data, t, iv))

# keys
ENC, PRI, PUB = (serialization.Encoding, serialization.PrivateFormat,
                 serialization.PublicFormat)
NONE = serialization.NoEncryption()
OPENSSL = serialization.PrivateFormat.TraditionalOpenSSL


def raw(n):
    return n.to_bytes((n.bit_length() + 7) // 8, "big")


msg = b"a secret message"
for bits, exp in ((2048, 65537), (1024, 3), (3072, 65537)):
    k = rsa.generate_private_key(exp, bits)
    n = k.private_numbers()
    add("rsa", bits,
        k.private_bytes(ENC.PEM, PRI.PKCS8, NONE),
        k.private_bytes(ENC.PEM, OPENSSL, NONE),
        k.private_bytes(ENC.PEM, PRI.PKCS8,
                        serialization.BestAvailableEncryption(b"pa ss")),
        k.public_key().public_bytes(ENC.PEM, PUB.SubjectPublicKeyInfo),
        raw(n.public_numbers.n), raw(n.public_numbers.e), raw(n.d), raw(n.p),
        raw(n.q), raw(n.dmp1), raw(n.dmq1), raw(n.iqmp))
    pem = k.private_bytes(ENC.PEM, PRI.PKCS8, NONE)
    for i, (name, h) in enumerate(HASHES):
        add("rsasign", i, 0, pem, msg, k.sign(msg, apad.PKCS1v15(), h()))
        if i and not (bits == 1024 and i == 5):
            add("rsasign", i, 1, pem, msg,
                k.sign(msg, apad.PSS(apad.MGF1(h()), 20), h()))
            if bits > 1024 or i < 4:
                add("rsacrypt", i, 2, pem, msg, k.public_key().encrypt(
                    msg, apad.OAEP(apad.MGF1(h()), h(), None)))
    add("rsacrypt", 3, 0, pem, msg, k.public_key().encrypt(msg, apad.PKCS1v15()))
    pk = PRSA.import_key(pem)
    add("rsasign", 3, 0, pem, msg, pkcs1_15.new(pk).sign(PSHA256.new(msg)))
    add("rsacrypt", 1, 2, pem, msg, PKCS1_OAEP.new(pk.publickey()).encrypt(msg))

for i, (curve, h) in enumerate(((ec.SECP256R1, 3), (ec.SECP384R1, 4),
                                (ec.SECP521R1, 5))):
    k, peer = ec.generate_private_key(curve()), ec.generate_private_key(curve())
    size = (k.key_size + 7) // 8
    add("ec", i, k.key_size,
        k.private_bytes(ENC.PEM, PRI.PKCS8, NONE),
        k.private_bytes(ENC.PEM, OPENSSL, NONE),
        k.public_key().public_bytes(ENC.PEM, PUB.SubjectPublicKeyInfo),
        k.private_numbers().private_value.to_bytes(size, "big"),
        k.public_key().public_bytes(ENC.X962, PUB.UncompressedPoint),
        h, msg, k.sign(msg, ec.ECDSA(HASHES[h][1]())),
        peer.public_key().public_bytes(ENC.PEM, PUB.SubjectPublicKeyInfo),
        k.exchange(ec.ECDH(), peer.public_key()))
RAWB = (ENC.Raw, PRI.Raw, NONE)
for _ in range(3):
    s = b(32)
    k = ed25519.Ed25519PrivateKey.from_private_bytes(s)
    add("ed25519", s, k.public_key().public_bytes(ENC.Raw, PUB.Raw),
        k.private_bytes(ENC.PEM, PRI.PKCS8, NONE),
        k.public_key().public_bytes(ENC.PEM, PUB.SubjectPublicKeyInfo),
        msg, k.sign(msg))
    s, t = b(32), b(32)
    k = x25519.X25519PrivateKey.from_private_bytes(s)
    o = x25519.X25519PrivateKey.from_private_bytes(t)
    add("x25519", s, k.public_key().public_bytes(ENC.Raw, PUB.Raw),
        o.public_key().public_bytes(ENC.Raw, PUB.Raw),
        k.exchange(o.public_key()))

for _ in range(5):
    m = rnd.getrandbits(1024) | 1 | 1 << 1023
    x, y = rnd.getrandbits(1000), rnd.getrandbits(600)
    add("modexp", raw(x), raw(y), raw(m), raw(pow(x, y, m)))

for v in (0, 1, -1, 127, 128, 255, 256, -128, -129, 32767, 32768, -32768,
          -32769, 2**31, 2**63 - 1, -2**63):
    # by OpenSSL: pyasn1 writes -128 in two bytes, against X.690 8.3.2
    add("asn1int", str(v), openssl_integer(v))
for v in (0, 2**63, 2**64 - 1, 12345):
    add("asn1uint", str(v), encoder.encode(univ.Integer(v)))
for v in ("1.3.6.1.2.1.1.1.0", "1.2.840.113549.1.1.1", "2.999.3", "0.0",
          "2.5.4.3", "1.3.6.1.4.1.4294967295.1", "2.100.3"):
    add("asn1oid", v, encoder.encode(univ.ObjectIdentifier(v)))
for n in (0, 127, 128, 255, 256, 70000):
    e = encoder.encode(univ.OctetString(b"z" * n))
    add("asn1octets", n, e[:len(e) - n])


def literal(s):
    # long strings become sums of shorter ones
    parts = [s[i:i + 200] for i in range(0, len(s), 200)] or [""]
    return " +\n    ".join("'" + p + "'" for p in parts)


with open(OUT, "w") as f:
    f.write("{ Recorded by src/cryptography_goldens.py; do not edit. }\n")
    f.write("const\n  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    f.write(",\n".join("    " + literal(r) for r in rows))
    f.write(");\n")
print(len(rows), "rows")
