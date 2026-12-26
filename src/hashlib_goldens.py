#!/usr/bin/env python3.12
"""Record what CPython 3.12's hashlib and hmac answer.

Writes units/fpc/HashLib/hashlib_goldens.inc: lines of fields with a bar
between them, the first one names the kind of case and the last one is the
result, or "!" and the text of the exception.

Run: python3.12 src/hashlib_goldens.py (with OpenSSL 3)
"""

import hashlib
import hmac
import os
import random
import sys

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'HashLib', 'hashlib_goldens.inc')
NAMES = '''MD5 SSL3-MD5 md5 Md5 SHA1 SHA-1 SSL3-SHA1 sha224 SHA2-224 SHA-224
SHA2-256 sha-256 SHA2-384 SHA-384 SHA2-512 SHA-512 SHA2-512/224 SHA-512/224
SHA512-224 sha512_224 SHA512_224 Sha512_224 SHA2-512/256 SHA-512/256
SHA512-256 SHA512_256
sha256_192 SHA3-224 SHA3_224 sha3_224 SHA3-256 sha3-384 SHA3-512 SHA3_512
sha3_512 sha3224 SHAKE-128 SHAKE128 shake128 SHAKE_128 shake_128 shake256
SHAKE-256 shake_256 BLAKE2S-256 BLAKE2s256 BLAKE2B-512 blake2b512 Blake2b
BLAKE2S blake2s SM3 sm3 RIPEMD-160 RIPEMD160 ripemd RMD160 rmd-160 MD5-SHA1
md5_sha1 sha_256 sha_1 SHA sha 2.16.840.1.101.3.4.2.1 1.3.14.3.2.26
1.2.840.113549.2.5 1.3.36.3.2.1 1.2.156.10197.1.401 md5sha1 mdc2 md4
whirlpool sha2_256 SHA_512 SHA-3-256 nope'''.split()
ALL = sorted(hashlib.algorithms_available)
KIND = ['ripemd160', 'sm3', 'md5-sha1']


def outcome(f):
    try:
        r = f()
        return r.hex() if isinstance(r, bytes) else r
    except Exception as e:
        return '!' + str(e)


def cases():
    rng = random.Random(162)
    for name in NAMES:
        def info():
            h = hashlib.new(name)
            return '%s %d %d' % (h.name, h.digest_size, h.block_size)
        yield 'name', name, outcome(info)
    sizes = [0, 1, 3, 54, 55, 56, 57, 63, 64, 65, 111, 112, 119, 120, 127,
             128, 129, 200, 1000]
    for name in KIND + [n for n in ALL if n not in KIND]:
        if name.startswith('shake'):
            continue
        for n in sizes if name in KIND else [70, 300]:
            data = rng.randbytes(n)
            yield 'hash', name, data.hex(), hashlib.new(name, data).hexdigest()
    for name in ALL + ['nope', 'RMD160', 'SHA-256']:
        for n in (3, 64, 150):
            key, msg = rng.randbytes(n), rng.randbytes(rng.randrange(90))

            def mac():
                h = hmac.new(key, msg, name)
                return '%s %d %d %s' % (h.name, h.digest_size, h.block_size,
                                        h.hexdigest())
            yield 'hmac', name, key.hex(), msg.hex(), outcome(mac)
        if name != 'nope':
            size = rng.choice([1, 20, 64, 65, 150])
            salt = rng.randbytes(9)
            yield 'pbkdf2', name, key.hex(), salt.hex(), 3, size, outcome(
                lambda: hashlib.pbkdf2_hmac(name, key, salt, 3, size))
    for rounds, size in ((0, 1), (-1, 1), (1, 0), (2, 33)):
        yield 'pbkdf2', 'sha256', '', '', rounds, size, outcome(
            lambda: hashlib.pbkdf2_hmac('sha256', b'', b'', rounds, size))
    for n, r, p, maxmem, size in (
            (2, 1, 1, 0, 64), (3, 1, 1, 0, 4), (1, 1, 1, 0, 4),
            (0, 1, 1, 0, 4), (-2, 1, 1, 0, 4), (2, 0, 1, 0, 4),
            (2, 1, 0, 0, 4), (2, -1, 1, 0, 4), (2, 1, -1, 0, 4),
            (2, 1, 1, 0, 0), (2, 1, 1, 0, -1), (2 ** 15, 8, 1, 0, 4),
            (2 ** 16, 1, 1, 0, 4), (2 ** 16, 1, 1, 2 ** 30, 4),
            (2, 2 ** 30, 1, 0, 4), (2, 1, 2 ** 30, 0, 4),
            (16, 1, 1, 2432, 4), (16, 1, 1, 2431, 4), (16, 2, 3, 5376, 70),
            (16, 2, 3, 5375, 70), (16, 8, 1, 100, 4), (16, 8, 1, -1, 4),
            (16, 8, 1, 2 ** 31, 4), (64, 3, 2, 0, 100)):
        yield 'scrypt', n, r, p, maxmem, size, outcome(
            lambda: hashlib.scrypt(b'password', salt=b'NaCl', n=n, r=r, p=p,
                                   maxmem=maxmem, dklen=size))
    yield 'available', ' '.join(ALL)
    yield 'guaranteed', ' '.join(sorted(hashlib.algorithms_guaranteed))


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    lines = ['|'.join(map(str, c)) for c in cases()]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/hashlib_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  cHashCases: array[0..%d] of string = (\n'
                % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(len(lines), 'cases')


if __name__ == '__main__':
    main()
