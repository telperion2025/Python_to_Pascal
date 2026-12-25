#!/usr/bin/env python3
"""Tokens made by PyJWT, for the tests of Jwt, and a check of ours by it.

    python3 src/jwt_goldens.py > units/fpc/Jwt/jwt_goldens.inc
    TEST_PROGRAM tokens | python3 src/jwt_goldens.py check
"""
import json
import sys
from importlib.metadata import version

import jwt
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec, ed25519, rsa
from jwt.algorithms import (ECAlgorithm, OKPAlgorithm, RSAAlgorithm)

SECRET = 'a secret for the tests that is long enough: 64 bytes for HS512!!'
CLAIMS = {'sub': 'andré', 'n': 1, 'x': 1.5, 'list': [1, None, True],
          'o': {'a': 'b/c'}, 'exp': 2000000000}


def quote(text):
    parts = []
    for line in text.split('\n'):
        chunks = [line[i:i + 60] for i in range(0, len(line), 60)] or ['']
        parts.append(' +\n    '.join("'%s'" % c.replace("'", "''")
                                     for c in chunks))
    return '#10 +\n    '.join(parts).replace("''#10", '#10')


def check():
    for line in sys.stdin:
        algorithm, key, token = line.rstrip('\n').split('\t')
        got = jwt.decode(token, key.replace('|', '\n'), [algorithm])
        assert got == CLAIMS, got
        print(algorithm, 'accepted by PyJWT')


def main():
    if sys.argv[1:] == ['check']:
        return check()
    keys = {'RSA': rsa.generate_private_key(65537, 2048),
            'P256': ec.generate_private_key(ec.SECP256R1()),
            'P384': ec.generate_private_key(ec.SECP384R1()),
            'P521': ec.generate_private_key(ec.SECP521R1()),
            'ED': ed25519.Ed25519PrivateKey.generate()}
    print('{ PyJWT %s, written by src/jwt_goldens.py }' % version('pyjwt'))
    print('const')
    print("  SECRET = %s;" % quote(SECRET))
    print("  CLAIMS = %s;" % quote(json.dumps(CLAIMS, ensure_ascii=False)))
    for name, key in keys.items():
        pem = key.private_bytes(serialization.Encoding.PEM,
                                serialization.PrivateFormat.PKCS8,
                                serialization.NoEncryption()).decode()
        public = key.public_key().public_bytes(
            serialization.Encoding.PEM,
            serialization.PublicFormat.SubjectPublicKeyInfo).decode()
        kind = (RSAAlgorithm if name == 'RSA' else
                OKPAlgorithm if name == 'ED' else ECAlgorithm)
        jwk = kind.to_jwk(key.public_key(), as_dict=True)
        jwk.pop('key_ops', None)
        print('  KEY_%s =\n    %s;' % (name, quote(pem)))
        print('  PUB_%s =\n    %s;' % (name, quote(public)))
        print('  JWK_%s =\n    %s;' % (name, quote(json.dumps(jwk))))
    rows = []
    for algorithm in ('HS256 HS384 HS512 RS256 RS384 RS512 PS256 PS384 '
                      'PS512 ES256 ES384 ES512 EdDSA').split():
        name = {'HS': '', 'RS': 'RSA', 'PS': 'RSA', 'Ed': 'ED',
                'ES': 'P' + algorithm[2:].replace('512', '521')
                }[algorithm[:2]]
        token = jwt.encode(CLAIMS, keys[name] if name else SECRET,
                           algorithm, headers={'kid': 'k1'})
        private, public = (("KEY_%s" % name, "PUB_%s" % name) if name
                           else ('SECRET', 'SECRET'))
        rows.append("    ('%s', %s, %s,\n    %s)"
                    % (algorithm, private, public, quote(token)))
    print('  TOKENS: array[0..%d, 0..3] of string = (' % (len(rows) - 1))
    print(',\n'.join(rows) + ');')


main()
