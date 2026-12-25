#!/usr/bin/env python3
"""What requests, oauthlib and botocore make of the same requests, for the
tests of WebAuth.

    python3 src/webauth_goldens.py > units/fpc/WebAuth/webauth_goldens.inc
"""
import datetime
import json
import os
from importlib.metadata import version
from unittest import mock

import botocore.auth
from botocore.auth import (S3SigV4Auth, S3SigV4QueryAuth, SigV4Auth,
                           SigV4QueryAuth)
from botocore.awsrequest import AWSRequest
from botocore.credentials import Credentials
from oauthlib import oauth1, oauth2
from requests.auth import HTTPDigestAuth, _basic_auth_str

NOW = 1440938160   # 2015-08-30 12:36:00


def quote(text):
    chunks = [text[i:i + 58] for i in range(0, len(text), 58)] or ['']
    out = ' +\n      '.join("'%s'" % c.replace("'", "''") for c in chunks)
    return out.replace('\n\n', '\n')


def table(name, width, rows):
    print('  %s: array[0..%d, 0..%d] of string = ('
          % (name, len(rows) - 1, width - 1))
    print(',\n'.join('    (%s)' % ',\n      '.join(map(quote, r))
                     for r in rows) + ');')


def digests():
    rows = []
    nonce = 'dcd98b7102dd2f0e8b11d0f600bfb0c093'
    for realm, algorithm, qop, method, url in [
            ('testrealm@host.com', None, 'auth,auth-int', 'GET',
             '/dir/index.html'),
            ('a "b" c', 'MD5', 'auth', 'POST', '/x?a=1&b=%20'),
            ('r', 'MD5', None, 'GET', '/'),
            ('r', 'SHA', 'auth', 'PUT', '/a b'),
            ('r', 'SHA-256', 'auth', 'GET', '/'),
            ('r', 'SHA-512', 'auth', 'GET', '/'),
            ('r', 'MD5-sess', 'auth', 'GET', '/')]:
        challenge = 'Digest realm="%s", nonce="%s", opaque="5ccc"' % (
            realm.replace('"', '\\"'), nonce)
        chal = {'realm': realm, 'nonce': nonce, 'opaque': '5ccc'}
        if algorithm:
            challenge += ', algorithm=%s' % algorithm
            chal['algorithm'] = algorithm
        if qop:
            challenge += ', qop="%s"' % qop
            chal['qop'] = qop
        if algorithm == 'MD5-sess':
            # requests does it wrong up to now: compare with the RFC alone
            continue
        auth = HTTPDigestAuth('Mufasa', 'Circle Of Life')
        auth.init_per_thread_state()
        auth._thread_local.chal = chal
        with mock.patch.object(os, 'urandom', lambda n: b'12345678'), \
                mock.patch('time.ctime', lambda: 'now'):
            head = auth.build_digest_header(
                method, 'http://h' + url.replace(' ', '%20'))
        rows.append((challenge, method, url.replace(' ', '%20'),
                     dict(p.split('=', 1) for p in
                          head[7:].split(', '))['response'].strip('"'),
                     dict(p.split('=', 1) for p in head[7:].split(', '))
                     .get('cnonce', '').strip('"')))
    return rows


def oauth1s():
    rows = []
    for method, url, body, token, kind in [
            ('GET', 'http://photos.example.net/photos?file=vacation.jpg'
             '&size=original', '', True, 'HMAC-SHA1'),
            ('POST', 'https://api.example.com:443/1/update.json', 'status='
             'Hello+Ladies+%2B+Gentlemen%2C+a+signed+OAuth+request%21&b=~',
             True, 'HMAC-SHA1'),
            ('GET', 'HTTP://Example.com:80/r%20v/X?id=123&b5=%3D%253D&a3=a'
             '&c%40=&a2=r%20b&a3=2+q', '', True, 'HMAC-SHA256'),
            ('POST', 'https://x.org', '', False, 'HMAC-SHA1'),
            ('GET', 'https://x.org/a/', '', False, 'HMAC-SHA512'),
            ('GET', 'https://x.org/a/', '', True, 'PLAINTEXT')]:
        client = oauth1.Client('key&1', client_secret='secret/2',
                               resource_owner_key='tok' if token else None,
                               resource_owner_secret='s 3' if token
                               else None, signature_method=kind,
                               nonce='4572616e48616d6d65724c61686176',
                               timestamp=str(NOW),
                               callback_uri=None if token
                               else 'https://me.org/back?x=1',
                               verifier='v' if token else None)
        heads = {'Content-Type': 'application/x-www-form-urlencoded'} \
            if body else None
        head = client.sign(url, method, body or None, heads)[1]
        rows.append((method, url, body, 'yes' if token else '', kind,
                     '&'.join(sorted(head['Authorization'][6:]
                                     .split(', ')))))
    return rows


def oauth2s():
    client = oauth2.WebApplicationClient('id 1')
    verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'
    client.code_verifier = verifier
    rows = [('url', client.prepare_request_uri(
        'https://a.org/auth', redirect_uri='https://me.org/b?c=1',
        scope=['user', 'repo:read'], state='s&t')),
        ('pkce', client.create_code_challenge(verifier, 'S256')),
        ('code', client.prepare_request_body(
            'the/code', redirect_uri='https://me.org/b')),
        ('client', oauth2.BackendApplicationClient('x').prepare_request_body(
            scope=['a', 'b'], include_client_id=False)),
        ('password', oauth2.LegacyApplicationClient('x')
         .prepare_request_body('u', 'p&w', scope=['a'],
                               include_client_id=False)),
        ('refresh', client.prepare_refresh_body(
            refresh_token='r+t'))]
    return rows


def aws():
    rows = []
    moment = datetime.datetime.fromtimestamp(NOW, datetime.timezone.utc)

    class Clock(datetime.datetime):
        @classmethod
        def now(cls, tz=None):
            return moment

        @classmethod
        def utcnow(cls):
            return moment.replace(tzinfo=None)

    patches = [mock.patch('datetime.datetime', Clock)]
    if hasattr(botocore.auth, 'get_current_datetime'):
        patches.append(mock.patch.object(
            botocore.auth, 'get_current_datetime',
            lambda remove_tzinfo=True: moment.replace(tzinfo=None)))
    key = 'AKIDEXAMPLE', 'wJalrXUtnFEMI/K7MDENG+bPxRfiCYEXAMPLEKEY'
    for service, method, url, headers, body, token, expires in [
            ('iam', 'GET', 'https://iam.amazonaws.com/?Action=ListUsers'
             '&Version=2010-05-08', {'Content-Type':
             'application/x-www-form-urlencoded; charset=utf-8'}, '', '',
             0),
            ('ec2', 'POST', 'https://ec2.eu-west-1.amazonaws.com/',
             {'Content-Type': 'application/x-www-form-urlencoded'},
             'Action=DescribeVpcs&Version=2016-11-15', 'tok/en==', 0),
            ('dynamodb', 'POST', 'https://d.eu-west-1.amazonaws.com',
             {'X-Amz-Target': 'DynamoDB_20120810.ListTables',
              'Content-Type': 'application/x-amz-json-1.0',
              'My-Header': '  a   b c '}, '{}', '', 0),
            ('execute-api', 'GET', 'https://x.org/a%20b/c/../d//e/?b=2&a=1'
             '&a=%C3%A9&c', {}, '', '', 0),
            ('s3', 'PUT', 'https://b.s3.amazonaws.com/a%20b//c.txt', {},
             'hello', '', 0),
            ('s3', 'GET', 'https://b.s3.amazonaws.com/x/y?versionId=3', {},
             '', '', 600),
            ('sts', 'GET', 'https://sts.amazonaws.com/?Action=Get'
             'CallerIdentity&Version=2011-06-15', {}, '', 'tok/en==', 60)]:
        keys = Credentials(*key, token or None)
        request = AWSRequest(method, url, headers=dict(headers), data=body)
        args = (keys, service, 'eu-west-1')
        if expires:
            cls = S3SigV4QueryAuth if service == 's3' else SigV4QueryAuth
            signer = cls(*args, expires=expires)
        else:
            cls = S3SigV4Auth if service == 's3' else SigV4Auth
            signer = cls(*args)
        for p in patches:
            p.start()
        signer.add_auth(request)
        for p in patches:
            p.stop()
        want = (request.url.rsplit('X-Amz-Signature=', 1)[1] if expires
                else request.headers['Authorization'])
        rows.append((service, method, url, json.dumps(headers), body, token,
                     str(expires), want))
    return rows


print('{ requests %s, oauthlib %s, botocore %s, written by '
      'src/webauth_goldens.py }' % tuple(map(version, (
          'requests', 'oauthlib', 'botocore'))))
print('const')
print("  NOW = %d;" % NOW)
print("  BASIC = %s;" % quote(_basic_auth_str('Aladdin', 'open: sesame')))
table('DIGESTS', 5, digests())
table('OAUTH1S', 6, oauth1s())
table('OAUTH2S', 2, oauth2s())
table('AWS', 8, aws())
