#!/usr/bin/env python3
"""Generate the goldens of units/fpc/Ssl from real CPython 3.12.

    python3.12 ssl_goldens.py CERTDIR record OUT.json
    python3.12 ssl_goldens.py CERTDIR merge A.json B.json ...

CERTDIR holds the public test certificates of CPython
(Lib/test/certdata). "record" runs every script below and writes what
Python answered. Run it once for each OpenSSL version at hand; "merge"
then writes the include files, keeping the answers all versions agree on
and marking the others as '?', which the Pascal test does not compare.

A script is a list of commands, "verb|argument|...", that this file and
test_Ssl.pas both understand."""

import hashlib
import json
import os
import re
import socket
import ssl
import sys
import tempfile
import _ssl

CERTS = ['allsans.pem', 'badcert.pem', 'badkey.pem', 'ffdh3072.pem',
         'idnsans.pem', 'keycert.passwd.pem', 'keycert.pem', 'keycert2.pem',
         'keycert3.pem', 'keycert4.pem', 'keycertecc.pem', 'nosan.pem',
         'nullbytecert.pem', 'nullcert.pem', 'pycacert.pem',
         'revocation.crl', 'ssl_cert.pem', 'ssl_key.passwd.pem',
         'ssl_key.pem', 'talos-2019-0758.pem']
ATTRS = ['protocol', 'verify_mode', 'check_hostname', 'options',
         'minimum_version', 'maximum_version', 'verify_flags',
         'hostname_checks_common_name', '_host_flags',
         'post_handshake_auth', 'num_tickets', 'security_level',
         'keylog_filename']
PURPOSES = {'server': ssl.Purpose.SERVER_AUTH,
            'client': ssl.Purpose.CLIENT_AUTH,
            'other': ssl._ASN1Object.fromname('emailProtection')}


def pattern(n):
    return bytes((i * 7 + i // 256) & 255 for i in range(n))


def show(v):
    """bytes, shortened when long"""
    if isinstance(v, bytes) and len(v) > 64:
        return '%d:%s' % (len(v), hashlib.sha256(v).hexdigest()[:16])
    return repr(v)


def error(e):
    s = '%s: %s' % (type(e).__name__, e)
    if isinstance(e, ssl.SSLError):
        s += ' [%s|%s|%s' % (e.errno, getattr(e, 'library', '-'),
                             getattr(e, 'reason', '-'))
        if isinstance(e, ssl.SSLCertVerificationError):
            s += '|%s|%s' % (getattr(e, 'verify_code', '-'),
                             getattr(e, 'verify_message', '-'))
        s += ']'
    # OpenSSL 3.2 and later say "ssl/tls alert"
    s = s.replace('sslv3 alert', 'ssl/tls alert')
    return re.sub('fd=[0-9]+, ', '', s)


def num(s):
    return None if s in ('', 'None') else int(s, 0)


class Runner:
    def __init__(self):
        self.o = {}
        self.log = []

    def run(self, line):
        verb, *a = line.split('|')
        self.log = []
        try:
            r = getattr(self, 'do_' + verb)(*a)
        except Exception as e:
            if isinstance(e, (TypeError, NameError, KeyError)) and \
                    e.__traceback__.tb_next is None:
                raise
            r = error(e)
        return ' '.join(self.log + [r or 'ok'])

    # ---- contexts

    def do_ctx(self, n, proto):
        self.o[n] = ssl.SSLContext(int(proto))

    def do_default(self, n, purpose, ca='', cadata=''):
        self.o[n] = ssl.create_default_context(
            PURPOSES[purpose], cafile=ca or None,
            cadata=open(cadata).read() if cadata else None)

    def do_unverified(self, n, proto, reqs, chk, purpose, cert='', key='',
                      ca=''):
        self.o[n] = ssl._create_unverified_context(
            num(proto), cert_reqs=num(reqs), check_hostname=chk == '1',
            purpose=PURPOSES[purpose], certfile=cert or None,
            keyfile=key or None, cafile=ca or None)

    def do_set(self, n, attr, v):
        v = (v or None) if attr == 'keylog_filename' else int(v, 0)
        if attr in ('check_hostname', 'post_handshake_auth',
                    'hostname_checks_common_name'):
            v = bool(v)
        setattr(self.o[n], attr, v)

    def do_get(self, n):
        r = []
        for a in ATTRS:
            v = getattr(self.o[n], a)
            r.append(str(v if isinstance(v, (bool, str)) or v is None
                         else int(v)))
        return ' '.join(r)

    def do_ciphers(self, n, s):
        self.o[n].set_ciphers(s)

    def do_getciphers(self, n):
        return '; '.join(','.join(str(d[k]) for k in (
            'id', 'name', 'protocol', 'description', 'strength_bits',
            'alg_bits', 'aead', 'symmetric', 'digest', 'kea', 'auth'))
            for d in self.o[n].get_ciphers())

    def do_alpn(self, n, s):
        self.o[n].set_alpn_protocols(s.split(',') if s else [])

    def do_npn(self, n, s):
        self.o[n].set_npn_protocols(s.split(','))

    def do_ecdh(self, n, s):
        self.o[n].set_ecdh_curve(s)

    def do_dh(self, n, s):
        self.o[n].load_dh_params(s)

    def do_chain(self, n, cert, key='', pw=''):
        def cb():
            self.log.append('asked')
            if pw == 'cb!':
                raise ValueError('no password today')
            return pw[3:]
        if pw == '':
            p = None
        elif pw == 'long':
            p = 'a' * 5000
        elif pw.startswith('cb'):
            p = cb
        else:
            p = pw[1:]
        self.o[n].load_cert_chain(cert, key or None, p)

    def do_verify(self, n, ca='', path='', cadata=''):
        self.o[n].load_verify_locations(
            ca or None, path or None,
            open(cadata).read() if cadata else None)

    def do_cadata(self, n, text):
        self.o[n].load_verify_locations(cadata=text.replace('~', '\n'))

    def do_cader(self, n, names, extra=''):
        der = b''.join(ssl.PEM_cert_to_DER_cert(self.pem(x))
                       for x in names.split(',') if x)
        self.o[n].load_verify_locations(cadata=der + extra.encode())

    def pem(self, name):
        s = open(name).read()
        i = s.index(ssl.PEM_HEADER)
        return s[i:s.index(ssl.PEM_FOOTER, i) + len(ssl.PEM_FOOTER)]

    def do_stats(self, n):
        d = self.o[n].cert_store_stats()
        return '%d %d %d' % (d['x509'], d['crl'], d['x509_ca'])

    def do_sstats(self, n):
        d = self.o[n].session_stats()
        return ' '.join(str(d[k]) for k in (
            'number', 'connect', 'connect_good', 'connect_renegotiate',
            'accept', 'accept_good', 'accept_renegotiate', 'hits', 'misses',
            'timeouts', 'cache_full'))

    def do_cacerts(self, n):
        return '; '.join(repr(c) for c in self.o[n].get_ca_certs())

    def do_cacertsder(self, n):
        return '; '.join(show(c) for c in self.o[n].get_ca_certs(True))

    def do_sni(self, n, mode):
        def cb(sock, name, ctx):
            self.log.append('sni:%s:%s:%s' % (
                name, ctx is self.o[n], sock.context is self.o[n]))
            if mode == 'raise':
                raise ValueError('sni')
            if mode.startswith('alert:'):
                return int(mode[6:])
            if mode.startswith('switch:'):
                sock.context = self.o[mode[7:]]
        if mode == 'none':
            self.o[n].sni_callback = None
        elif mode == 'shim':
            self.o[n].set_servername_callback(cb)
        else:
            self.o[n].sni_callback = cb

    def do_msg(self, n, mode):
        def cb(conn, direction, version, ctype, mtype, data):
            if mode == 'raise':
                raise ValueError('msg')
            self.log.append('%s:%d:%d:%d' % (direction[0], version, ctype,
                                             mtype))
        self.o[n]._msg_callback = None if mode == 'none' else cb

    def do_keylog(self, name):
        with open(name) as f:
            return ' '.join(x if x[0] == '#' else x.split()[0]
                            for x in f.read().split('\n') if x)

    # ---- memory BIOs

    def do_bio(self, n):
        self.o[n] = ssl.MemoryBIO()

    def do_bwrite(self, n, s):
        return str(self.o[n].write(s.encode('latin-1')))

    def do_bread(self, n, k=''):
        return show(self.o[n].read(int(k)) if k else self.o[n].read())

    def do_bstat(self, n):
        return '%d %s' % (self.o[n].pending, self.o[n].eof)

    def do_beof(self, n):
        self.o[n].write_eof()

    # ---- connections. "pair" makes n.c and n.s over n.cs and n.sc

    def do_pair(self, n, c, s, host='', sess='', back='0'):
        cs, sc = ssl.MemoryBIO(), ssl.MemoryBIO()
        self.o[n + '.cs'], self.o[n + '.sc'] = cs, sc
        self.o[n + '.c'] = self.o[c].wrap_bio(
            sc, cs, server_hostname=host or None,
            session=self.o[sess] if sess else None)
        self.o[n + '.s'] = self.o[s].wrap_bio(cs, sc, server_side=True)

    def do_wrapbio(self, n, c, side, host='', sess=''):
        self.o[n] = self.o[c].wrap_bio(
            ssl.MemoryBIO(), ssl.MemoryBIO(), server_side=side == '1',
            server_hostname=host or None,
            session=self.o[sess] if sess else None)

    def step(self, n):
        try:
            self.o[n].do_handshake()
            self.log.append(n[-1] + ':done')
            return True
        except Exception as e:
            self.log.append(n[-1] + ':' + (
                'read' if isinstance(e, ssl.SSLWantReadError) else error(e)))
            return not isinstance(e, ssl.SSLWantReadError)

    def do_shake(self, n):
        cdone = sdone = False
        for i in range(6):
            cdone = cdone or self.step(n + '.c')
            sdone = sdone or self.step(n + '.s')
            if cdone and sdone:
                break

    def do_hs(self, n, block='0'):
        if block == '1':
            self.o[n].do_handshake(True)
        else:
            self.o[n].do_handshake()

    def do_w(self, n, s):
        return str(self.o[n].write(s.encode('latin-1')))

    def do_wn(self, n, k):
        return str(self.o[n].write(pattern(int(k))))

    def do_r(self, n, k):
        return show(self.o[n].read(int(k)))

    def do_rall(self, n):
        """everything there is, in pieces of 100000"""
        data = b''
        try:
            while True:
                b = self.o[n].read(100000)
                if not b:
                    self.log.append('eof')
                    break
                data += b
        except Exception as e:
            self.log.append(error(e))
        return show(data)

    def do_pend(self, n):
        return str(self.o[n].pending())

    def do_unwrap(self, n):
        r = self.o[n].unwrap()
        return 'None' if r is None else str(r is self.o[n])

    def do_pha(self, n):
        self.o[n].verify_client_post_handshake()

    def do_info(self, n):
        x = self.o[n]
        return ' '.join(str(v) for v in (
            x.version(), x.cipher(), x.selected_alpn_protocol(),
            x.selected_npn_protocol(), x.compression(), x.pending(),
            x.server_side, x.server_hostname, x.session_reused))

    def do_shared(self, n):
        return str(self.o[n].shared_ciphers())

    def do_cert(self, n):
        return repr(self.o[n].getpeercert())

    def do_der(self, n):
        return show(self.o[n].getpeercert(True))

    def do_chains(self, n):
        x = self.o[n]._sslobj
        return ' '.join(
            str([show(c.public_bytes(_ssl.ENCODING_DER)) for c in y or ()])
            for y in (x.get_verified_chain(), x.get_unverified_chain()))

    def do_bind(self, n, kind='tls-unique'):
        b = self.o[n].get_channel_binding(kind)
        return 'None' if b is None else str(len(b))

    def do_bindeq(self, n):
        return str(self.o[n + '.c'].get_channel_binding() ==
                   self.o[n + '.s'].get_channel_binding())

    def do_sess(self, name, n):
        self.o[name] = self.o[n].session
        return 'None' if self.o[name] is None else 'got'

    def do_sinfo(self, name):
        s = self.o[name]
        return '%s %d %s %d' % (s.has_ticket, s.timeout,
                                s.ticket_lifetime_hint, len(s.id))

    def do_setsess(self, n, name):
        self.o[n].session = self.o[name] if name else None

    def do_sesseq(self, a, b):
        return str(self.o[a] == self.o[b])

    def do_setctx(self, n, c):
        self.o[n].context = self.o[c]

    def do_isctx(self, n, c):
        return str(self.o[n].context is self.o[c])

    # ---- sockets

    def do_spair(self, n, c, s, host='', sess=''):
        a, b = socket.socketpair()
        a.settimeout(5)
        b.settimeout(5)
        self.o[n + '.c'] = self.o[c].wrap_socket(
            a, do_handshake_on_connect=False, server_hostname=host or None,
            session=self.o[sess] if sess else None)
        self.o[n + '.s'] = self.o[s].wrap_socket(
            b, server_side=True, do_handshake_on_connect=False)
        return '%d %d' % (a.fileno(), b.fileno())

    def do_wrap(self, n, c, side, host='', hs='1', ragged='1', kind='stream',
                sess=''):
        """wrap a socket that is not connected"""
        a = socket.socket(socket.AF_INET, socket.SOCK_DGRAM
                          if kind == 'dgram' else socket.SOCK_STREAM)
        try:
            self.o[n] = self.o[c].wrap_socket(
                a, server_side=side == '1', server_hostname=host or None,
                do_handshake_on_connect=hs == '1',
                suppress_ragged_eofs=ragged == '1',
                session=self.o[sess] if sess else None)
        finally:
            a.close()

    def do_nonblock(self, c):
        """do_handshake_on_connect of a socket that does not block"""
        a, b = socket.socketpair()
        a.setblocking(False)
        try:
            self.o[c].wrap_socket(a, server_hostname='localhost')
        finally:
            a.close()
            b.close()

    def do_listen(self, n):
        self.o[n].bind(('127.0.0.1', 0))
        self.o[n].listen()

    def do_conn(self, n, server, ex='0'):
        a = self.o[server].getsockname()
        if ex == '1':
            return str(self.o[n].connect_ex(a))
        self.o[n].connect(a)

    def do_refused(self, n, ex='0'):
        with socket.socket() as t:
            t.bind(('127.0.0.1', 0))
            a = t.getsockname()
        if ex == '1':
            return str(self.o[n].connect_ex(a) != 0)
        try:
            self.o[n].connect(a)
        except OSError as e:
            return type(e).__name__

    def do_accept(self, n, server):
        self.o[n], addr = self.o[server].accept()
        return addr[0]

    def do_time(self, n, t):
        self.o[n].settimeout(None if t == 'None' else float(t))

    def do_gettime(self, n):
        return str(self.o[n].gettimeout())

    def do_recv(self, n, k, flags='0'):
        return show(self.o[n].recv(int(k), int(flags)))

    def do_recvinto(self, n, size, k='0', flags='0'):
        b = bytearray(int(size))
        r = self.o[n].recv_into(b, int(k), int(flags))
        return '%d %s' % (r, show(bytes(b)))

    def do_recvfrom(self, n):
        self.o[n].recvfrom(10)

    def do_recvfrominto(self, n):
        self.o[n].recvfrom_into(bytearray(10))

    def do_send(self, n, s, flags='0'):
        return str(self.o[n].send(s.encode('latin-1'), int(flags)))

    def do_sendall(self, n, s, flags='0'):
        self.o[n].sendall(s.encode('latin-1'), int(flags))

    def do_sendalln(self, n, k):
        self.o[n].sendall(pattern(int(k)))

    def do_sendto(self, n):
        self.o[n].sendto(b'x', ('127.0.0.1', 9))

    def do_dup(self, n):
        self.o[n].dup()

    def do_shutdown(self, n, how):
        self.o[n].shutdown(int(how))

    def do_close(self, n):
        self.o[n].close()

    def do_detach(self, n):
        return str(self.o[n].detach() >= 0)

    def do_repr(self, n):
        s = repr(self.o[n])
        i = s.index('fd=')
        j = s.index(',', i)
        return s[:i] + s[j + 2:].split(', laddr')[0]

    def do_flags(self, n):
        x = self.o[n]
        return '%s %s %s %s %s' % (
            x.server_side, x.server_hostname, x.do_handshake_on_connect,
            x.suppress_ragged_eofs, x._sslobj is None)

    def do_lines(self, n):
        """two lines through makefile()"""
        with self.o[n].makefile('r', encoding='ascii') as f:
            return repr([f.readline(), f.readline()])

    def do_mkwrite(self, n, s):
        with self.o[n].makefile('wb') as f:
            return str(f.write(s.encode('latin-1')))

    def do_sendfile(self, n, name, offset='0', count=''):
        with open(name, 'rb') as f:
            r = self.o[n].sendfile(f, int(offset), num(count))
            return '%d %d' % (r, f.tell())

    def do_plain(self, n):
        """clear text to the other side of a wrapped pair"""
        socket.socket.sendall(self.o[n], b'GET / HTTP/1.0\r\n\r\n')

    # ---- the module

    def do_decode(self, name):
        return repr(_ssl._test_decode_cert(name))

    def do_pem(self, name):
        der = ssl.PEM_cert_to_DER_cert(self.pem(name))
        return '%s %s' % (show(der), ssl.DER_cert_to_PEM_cert(der) ==
                          self.pem(name) + '\n')

    def do_topem(self, s):
        return repr(ssl.DER_cert_to_PEM_cert(s.encode('latin-1')))

    def do_toder(self, s):
        return show(ssl.PEM_cert_to_DER_cert(s.replace('~', '\n')))

    def do_certtime(self, s):
        return str(ssl.cert_time_to_seconds(s))

    def do_dns(self, dn, host):
        return str(ssl._dnsname_match(dn, host))

    def do_ip(self, a, b):
        return str(ssl._ipaddress_match(a.replace('~', '\n'),
                                        ssl._inet_paton(b)))

    def do_oid(self, s):
        return ' '.join(map(str, ssl._ASN1Object(s)))

    def do_name(self, s):
        return ' '.join(map(str, ssl._ASN1Object.fromname(s)))

    def do_nid(self, s):
        return ' '.join(map(str, ssl._ASN1Object.fromnid(int(s))))

    def do_protoname(self, s):
        return ssl.get_protocol_name(int(s))

    def do_rand(self, s):
        return str(len(ssl.RAND_bytes(int(s))))

    def do_env(self, name, value):
        if value == 'unset':
            os.environ.pop(name, None)
        else:
            os.environ[name] = value

    def do_paths(self):
        p = ssl.get_default_verify_paths()
        return '%s %s %s %s' % (p.cafile, p.capath, p.openssl_cafile_env,
                                p.openssl_capath_env)


def script(text):
    return [x.strip() for x in text.strip().split('\n') if x.strip()]


# a client that trusts the test authority and two servers it signed
BASE = '''
ctx|c|16
verify|c|pycacert.pem
ctx|s|17
chain|s|keycert3.pem
'''

SCRIPTS = {}


def add(name, text, base=BASE):
    SCRIPTS[name] = script(base) + script(text)


add('attributes', '\n'.join(
    ['ctx|x%d|%d\nget|x%d' % (p, p, p) for p in
     (2, 3, 4, 5, 16, 17, 0, 6, 9999, -1)][:6] +
    ['ctx|y|%d' % p for p in (0, 1, 6, 9999, -1)] +
    ['set|x%d|%s|%s\nget|x%d' % (p, a, v, p) for p, a, v in (
        (16, 'verify_mode', 0), (16, 'verify_mode', 1),
        (16, 'verify_mode', 5), (16, 'check_hostname', 0),
        (16, 'verify_mode', 0), (16, 'check_hostname', 1),
        (17, 'check_hostname', 1), (2, 'verify_mode', 1),
        (2, 'check_hostname', 1), (16, 'options', 0), (16, 'options', -1),
        (16, 'options', 0x7fffffff), (17, 'options', 1 << 30),
        (16, 'verify_flags', 0), (16, 'verify_flags', 0x80024),
        (16, 'verify_flags', 1 << 32), (16, 'verify_flags', -1),
        (17, 'minimum_version', 768), (17, 'minimum_version', 769),
        (17, 'minimum_version', 772), (17, 'minimum_version', -1),
        (17, 'minimum_version', -2), (17, 'minimum_version', 999),
        (17, 'minimum_version', -5), (17, 'minimum_version', 1 << 31),
        (17, 'maximum_version', 768), (17, 'maximum_version', 770),
        (17, 'maximum_version', -2), (17, 'maximum_version', -1),
        (17, 'maximum_version', 0), (17, 'maximum_version', 1 << 40),
        (5, 'maximum_version', 771), (5, 'minimum_version', 771),
        (3, 'minimum_version', 768),
        (16, 'hostname_checks_common_name', 0),
        (16, 'hostname_checks_common_name', 1), (16, '_host_flags', 0x3d),
        (16, 'hostname_checks_common_name', 0),
        (16, 'post_handshake_auth', 1), (17, 'post_handshake_auth', 1),
        (16, 'num_tickets', 1), (17, 'num_tickets', 0),
        (17, 'num_tickets', 7), (17, 'num_tickets', -1),
        (2, 'num_tickets', 3))]), '')

add('helpers', '''
default|a|server|pycacert.pem
get|a
stats|a
default|b|client
get|b
stats|b
default|b|client|pycacert.pem
get|b
stats|b
default|a|server||pycacert.pem
stats|a
default|a|other
default|a|server|missing.pem
unverified|u||0|0|server
get|u
unverified|u||0|1|server
unverified|u||2|1|server|||pycacert.pem
get|u
stats|u
unverified|u||1|0|client|keycert3.pem||pycacert.pem
get|u
unverified|u|2|0|0|server
get|u
unverified|u|17|None|0|client
get|u
unverified|u||0|0|server||ssl_key.pem
unverified|u||0|0|server|ssl_cert.pem|ssl_key.pem
unverified|u||0|0|other
unverified|u||7|0|server
''', '')

add('chains', '''
ctx|c|16
chain|c|keycert.pem
chain|c|ssl_cert.pem|ssl_key.pem
chain|c|ssl_cert.pem|ssl_cert.pem
chain|c|ssl_cert.pem
chain|c|ssl_key.pem
chain|c|missing.pem
chain|c|ssl_cert.pem|missing.pem
chain|c|badcert.pem
chain|c|badkey.pem
chain|c|nullcert.pem
chain|c|keycert.pem|badkey.pem
chain|c|pycacert.pem|ssl_key.pem
chain|c|
chain|c|keycert.passwd.pem||=somepass
chain|c|ssl_cert.pem|ssl_key.passwd.pem|=somepass
chain|c|keycert.passwd.pem||=badpass
chain|c|keycert.passwd.pem||cb:somepass
chain|c|ssl_cert.pem|ssl_key.passwd.pem|cb:somepass
chain|c|keycert.passwd.pem||cb:badpass
chain|c|keycert.passwd.pem||cb!
chain|c|keycert.passwd.pem||long
chain|c|keycert.pem||cb!
chain|c|keycert.passwd.pem||=somepass
chain|c|keycertecc.pem
chain|c|keycert4.pem
''', '')

add('authorities', '''
ctx|c|16
stats|c
cacerts|c
verify|c
verify|c|missing.pem
verify|c||missing
verify|c|badcert.pem
verify|c|nullcert.pem
verify|c|ssl_key.pem
stats|c
verify|c|pycacert.pem
stats|c
cacerts|c
cacertsder|c
verify|c|keycert.pem
verify|c|keycert.pem
stats|c
verify|c|revocation.crl
stats|c
verify|c|keycert2.pem|.
stats|c
cacerts|c
ctx|d|16
verify|d|||pycacert.pem
verify|d|||pycacert.pem
verify|d|||keycert3.pem
stats|d
cadata|d|nothing here
cadata|d|-----BEGIN CERTIFICATE-----~
cadata|d|-----BEGIN CERTIFICATE-----~!!!~-----END CERTIFICATE-----~
verify|d|||badcert.pem
verify|d|||talos-2019-0758.pem
cader|d|
cader|d||junk
cader|d|pycacert.pem
cader|d|pycacert.pem,keycert3.pem,keycert4.pem
cader|d|pycacert.pem,keycert.pem|A
cader|d|pycacert.pem|0
stats|d
''', '')

add('parameters', '''
ctx|c|17
ciphers|c|AES128-SHA
getciphers|c
ciphers|c|ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:DHE-RSA-AES128-SHA256
getciphers|c
ciphers|c|^$:,;?*'dorothyx
ciphers|c|
ciphers|c|ALL:@SECLEVEL=0
get|c
ciphers|c|@SECLEVEL=3:HIGH
get|c
ecdh|c|prime256v1
ecdh|c|secp384r1
ecdh|c|X25519
ecdh|c|foo
ecdh|c|
ecdh|c|serverAuth
dh|c|ffdh3072.pem
dh|c|missing.pem
dh|c|nullcert.pem
dh|c|keycert.pem
alpn|c|
alpn|c|spdy,http/1.1
alpn|c|a,,b
alpn|c|h\u00e9
npn|c|spdy
npn|c|,
set|c|keylog_filename|missing/log
get|c
set|c|keylog_filename|log0
get|c
keylog|log0
set|c|keylog_filename|log0
keylog|log0
set|c|keylog_filename|
get|c
sstats|c
ctx|d|16
sni|d|ok
sni|d|none
getciphers|d
''', '')

add('memory', '''
bio|b
bstat|b
bread|b
bwrite|b|foo
bstat|b
bread|b
bwrite|b|foobar
bread|b|0
bread|b|4
bstat|b
bwrite|b|baz
bread|b|-5
bwrite|b|
bwrite|b|tail
beof|b
bstat|b
bwrite|b|more
bread|b|2
bstat|b
bread|b
bstat|b
bread|b
beof|b
''', '')

add('tls13', '''
pair|p|c|s|localhost
info|p.c
info|p.s
cert|p.c
der|p.c
hs|p.c
hs|p.c
bstat|p.cs
shake|p
info|p.c
info|p.s
shared|p.c
shared|p.s
cert|p.c
der|p.c
cert|p.s
der|p.s
chains|p.c
chains|p.s
bind|p.c
bind|p.s
bind|p.c|foo
w|p.c|hello
pend|p.s
r|p.s|2
pend|p.s
r|p.s|100
r|p.s|100
r|p.s|0
r|p.s|-1
w|p.c|
wn|p.s|50000
wn|p.s|3
rall|p.c
pha|p.s
pha|p.c
hs|p.c
sess|t|p.c
sinfo|t
sess|u|p.s
unwrap|p.c
r|p.s|5
w|p.s|late
r|p.c|10
unwrap|p.s
unwrap|p.c
r|p.c|5
w|p.c|x
hs|p.c
info|p.c
sstats|c
sstats|s
''')

add('tls12', '''
set|c|maximum_version|771
pair|p|c|s|localhost
shake|p
info|p.c
info|p.s
shared|p.s
bind|p.c
bindeq|p
w|p.c|one
w|p.c|two
r|p.s|10
r|p.s|10
r|p.s|10
pha|p.s
sess|t|p.c
sinfo|t
unwrap|p.c
unwrap|p.s
unwrap|p.c
pair|q|c|s|localhost|t
shake|q
info|q.c
info|q.s
bindeq|q
sess|u|q.c
sesseq|t|u
setsess|q.c|t
setsess|q.s|t
setsess|q.c|
ctx|d|16
wrapbio|w|d|0|localhost|t
wrapbio|w|s|0
wrapbio|w|c|1
wrapbio|w|c|0|localhost
setsess|w|t
setctx|w|d
isctx|w|d
isctx|w|c
pair|r|c|s|localhost
shake|r
sess|v|r.c
sesseq|t|v
sstats|c
sstats|s
''')

add('ciphers12', '''
set|c|maximum_version|771
ciphers|c|ECDHE-RSA-CHACHA20-POLY1305:DHE-RSA-AES128-GCM-SHA256
pair|p|c|s|localhost
shake|p
info|p.c
shared|p.s
dh|s|ffdh3072.pem
ciphers|c|DHE-RSA-AES128-GCM-SHA256
pair|q|c|s|localhost
shake|q
info|q.c
ecdh|s|secp384r1
ciphers|c|ECDHE-RSA-AES128-SHA256
pair|r|c|s|localhost
shake|r
info|r.s
ciphers|s|ECDHE-RSA-AES256-GCM-SHA384
pair|u|c|s|localhost
shake|u
info|u.s
''')

add('resume13', '''
pair|p|c|s|localhost
shake|p
sess|t0|p.c
w|p.s|x
r|p.c|1
sess|t|p.c
sinfo|t
unwrap|p.c
unwrap|p.s
pair|q|c|s|localhost|t
shake|q
info|q.c
info|q.s
sstats|s
set|s|num_tickets|0
pair|r|c|s|localhost
shake|r
sess|v|r.c
sinfo|v
''')

add('verification', '''
ctx|n|16
pair|p|n|s|localhost
shake|p
info|p.c
info|p.s
cert|p.c
pair|p|c|s|example.com
shake|p
hs|p.c
hs|p.s
pair|p|c|s|127.0.0.1
shake|p
pair|p|c|s|.example.com
pair|p|c|s|localhost.
pair|p|c|s|LOCALHOST
shake|p
info|p.c
pair|p|c|s|a..b
pair|p|c|s
shake|p
set|n|check_hostname|0
set|n|verify_mode|0
pair|p|n|s
shake|p
cert|p.c
der|p.c
chains|p.c
cert|p.s
set|n|verify_mode|1
pair|p|n|s
shake|p
set|c|verify_flags|0x8004
pair|p|c|s|localhost
shake|p
verify|c|revocation.crl
pair|p|c|s|localhost
shake|p
set|c|verify_flags|0x8020
pair|p|c|s|localhost
shake|p
''')

add('selfsigned', '''
ctx|c|16
verify|c|keycert.pem
ctx|s|17
chain|s|keycert.pem
pair|p|c|s|localhost
shake|p
cert|p.c
chains|p.c
pair|p|c|s|fakehostname
shake|p
ctx|e|17
chain|e|keycertecc.pem
verify|c|pycacert.pem
pair|p|c|e|localhost-ecc
shake|p
info|p.c
cert|p.c
''', '')

add('names', '''
verify|c|allsans.pem
ctx|a|17
chain|a|allsans.pem
pair|p|c|a|allsans
shake|p
cert|p.c
pair|p|c|a|127.0.0.1
shake|p
info|p.c
pair|p|c|a|::1
shake|p
info|p.c
pair|p|c|a|::2
shake|p
ctx|i|17
chain|i|idnsans.pem
pair|p|c|i|k\u00f6nig.idn.pythontest.net
shake|p
info|p.c
pair|p|c|i|xn--knig-5qa.idn.pythontest.net
shake|p
pair|p|c|i|foo.idna2003.example.org
shake|p
pair|p|c|i|python.example.org
shake|p
ctx|k|17
chain|k|nosan.pem
pair|p|c|k|localhost
shake|p
set|c|hostname_checks_common_name|0
pair|p|c|k|localhost
shake|p
''')

add('versions', '''
set|s|minimum_version|772
set|c|maximum_version|771
pair|p|c|s|localhost
shake|p
info|p.c
set|c|maximum_version|-1
set|s|minimum_version|771
set|s|maximum_version|771
set|c|minimum_version|772
pair|p|c|s|localhost
shake|p
ctx|t|5
set|t|check_hostname|0
set|t|verify_mode|0
pair|p|t|s|localhost
shake|p
info|p.c
set|c|minimum_version|771
ciphers|c|ECDHE-ECDSA-AES128-GCM-SHA256
pair|p|c|s|localhost
shake|p
''')

add('alpn', '\n'.join(
    '''ctx|c|16
verify|c|pycacert.pem
ctx|s|17
chain|s|keycert3.pem
%s
%s
pair|p|c|s|localhost
shake|p
info|p.c
info|p.s''' % ('alpn|c|' + c if c else '', 'alpn|s|' + s if s else '')
    for c, s in (('foo,bar', 'foo,bar,milkshake'), ('bar,foo', 'foo,bar'),
                 ('milkshake', 'foo,bar,milkshake'), ('x,y', 'foo,bar'),
                 ('foo', ''), ('', 'foo'))), '')

add('sni', '''
ctx|d|17
chain|d|keycert4.pem
sni|s|ok
pair|p|c|s|localhost
shake|p
pair|p|c|s|fakehostname
shake|p
sni|s|switch:d
pair|p|c|s|fakehostname
shake|p
info|p.c
isctx|p.s|d
isctx|p.s|s
pair|p|c|s|localhost
shake|p
sni|s|alert:49
pair|p|c|s|fakehostname
shake|p
sni|s|alert:112
pair|p|c|s|localhost
shake|p
sni|s|raise
pair|p|c|s|localhost
shake|p
sni|s|shim
pair|p|c|s|localhost
shake|p
set|c|check_hostname|0
pair|p|c|s
shake|p
pair|p|c|s|127.0.0.1
shake|p
set|c|check_hostname|1
sni|s|none
pair|p|c|s|localhost
shake|p
''')

add('client certificates', '''
set|s|verify_mode|2
verify|s|pycacert.pem
pair|p|c|s|localhost
shake|p
r|p.c|5
chain|c|keycert.pem
pair|p|c|s|localhost
shake|p
r|p.c|5
chain|c|keycert4.pem
pair|p|c|s|localhost
shake|p
cert|p.s
der|p.s
chains|p.s
cert|p.c
r|p.c|5
set|s|verify_mode|1
pair|p|c|s|localhost
shake|p
cert|p.s
set|c|maximum_version|771
set|s|verify_mode|2
pair|p|c|s|localhost
shake|p
chains|p.s
ctx|n|16
verify|n|pycacert.pem
set|n|maximum_version|771
pair|p|n|s|localhost
shake|p
''')

add('post handshake', '''
chain|c|keycert4.pem
verify|s|pycacert.pem
set|c|post_handshake_auth|1
set|s|post_handshake_auth|1
set|s|verify_mode|2
pair|p|c|s|localhost
shake|p
cert|p.s
pha|p.s
pha|p.s
w|p.s|hello
r|p.c|20
w|p.c|there
r|p.s|20
cert|p.s
pha|p.c
set|c|post_handshake_auth|0
pair|p|c|s|localhost
shake|p
pha|p.s
set|c|post_handshake_auth|1
set|s|verify_mode|0
pair|p|c|s|localhost
shake|p
pha|p.s
ctx|n|16
verify|n|pycacert.pem
set|n|post_handshake_auth|1
set|s|verify_mode|2
pair|p|n|s|localhost
shake|p
pha|p.s
w|p.s|a
r|p.c|10
w|p.c|b
r|p.s|10
r|p.c|10
r|p.c|10
set|s|verify_mode|1
pair|p|n|s|localhost
shake|p
pha|p.s
w|p.s|a
r|p.c|10
w|p.c|b
r|p.s|10
cert|p.s
''')

add('callbacks', '''
set|c|maximum_version|771
msg|c|on
pair|p|c|s|localhost
shake|p
w|p.c|x
r|p.s|5
unwrap|p.c
msg|c|none
msg|c|raise
pair|p|c|s|localhost
hs|p.c
hs|p.s
hs|p.c
set|c|keylog_filename|log1
msg|c|none
pair|p|c|s|localhost
shake|p
keylog|log1
set|c|maximum_version|-1
pair|p|c|s|localhost
shake|p
keylog|log1
set|s|keylog_filename|log2
pair|p|c|s|localhost
shake|p
keylog|log2
msg|s|on
pair|p|c|s|localhost
shake|p
''')

add('broken', '''
pair|p|c|s|localhost
bwrite|p.cs|GET / HTTP/1.0~~
shake|p
hs|p.s
pair|p|c|s|localhost
hs|p.c
beof|p.sc
hs|p.c
hs|p.c
pair|p|c|s|localhost
shake|p
beof|p.cs
r|p.s|5
r|p.s|5
beof|p.sc
rall|p.c
unwrap|p.c
pair|p|c|s|localhost
shake|p
bread|p.sc|0
bwrite|p.sc|garbage, not a record
rall|p.c
r|p.c|5
w|p.c|x
pair|p|c|s|localhost
shake|p
beof|p.sc
w|p.s|x
w|p.c|y
r|p.s|5
pair|p|c|s|localhost
r|p.c|5
w|p.c|x
unwrap|p.c
unwrap|p.s
pend|p.c
''')

add('sockets', '''
spair|p|c|s|localhost
flags|p.c
flags|p.s
repr|p.c
gettime|p.c
time|p.c|0
time|p.s|0
shake|p
info|p.c
info|p.s
cert|p.c
der|p.s
isctx|p.c|c
time|p.c|5
time|p.s|5
send|p.c|hello
recv|p.s|100
recv|p.s|0
time|p.s|0.05
recv|p.s|10
r|p.s|10
time|p.s|0
recv|p.s|10
time|p.s|5
sendall|p.c|a longer text
recvinto|p.s|8
pend|p.s
recvinto|p.s|20|3
recvinto|p.s|20
sendalln|p.c|40000
recvinto|p.s|16384
recvinto|p.s|16384
recvinto|p.s|16384
recv|p.c|5|2
recvinto|p.c|5|5|2
send|p.c|x|1
sendall|p.c|x|1
recvfrom|p.c
recvfrominto|p.c
sendto|p.c
dup|p.c
mkwrite|p.c|first~
sendall|p.c|\u000b
recv|p.s|100
recv|p.s|100
sendfile|p.c|keycert.pem
recv|p.s|100000
sendfile|p.c|keycert.pem|100|50
recv|p.s|100000
time|p.c|0
sendfile|p.c|keycert.pem
time|p.c|5
setctx|p.c|c
bind|p.c
bind|p.c|bar
hs|p.c
hs|p.c|1
sess|t|p.c
shared|p.s
unwrap|p.c
flags|p.c
info|p.c
cert|p.c
pend|p.c
bind|p.c
bind|p.c|bar
sess|t|p.c
hs|p.c
r|p.c|5
w|p.c|x
unwrap|p.c
pha|p.c
setctx|p.c|c
''')

add('unwrapping', '''
set|c|maximum_version|771
spair|p|c|s|localhost
time|p.c|0
time|p.s|0
shake|p
unwrap|p.c
time|p.s|5
recv|p.s|10
unwrap|p.s
time|p.c|5
unwrap|p.c
send|p.c|clear
recv|p.s|10
sendall|p.s|text
recvinto|p.c|10
sendfile|p.c|keycert.pem|0|20
recv|p.s|100
repr|p.s
time|p.c|0.05
recv|p.c|1
close|p.c
recv|p.s|5
close|p.s
recv|p.s|5
flags|p.s
close|p.s
hs|p.s
''')

add('ragged', '''
spair|p|c|s|localhost
time|p.c|0
time|p.s|0
shake|p
time|p.c|5
time|p.s|5
sendall|p.s|bye
shutdown|p.s|2
flags|p.s
recv|p.c|10
recv|p.c|10
recv|p.c|10
info|p.s
send|p.s|x
shutdown|p.c|1
recv|p.c|5
close|p.c
info|p.c
spair|p|c|s|localhost
time|p.c|0
time|p.s|0
shake|p
detach|p.s
flags|p.s
spair|p|c|s|localhost
plain|p.c
hs|p.s
plain|p.s
hs|p.c
spair|p|c|s|localhost
close|p.c
hs|p.s
time|p.s|0.05
spair|p|c|s|localhost
time|p.c|0.05
hs|p.c
hs|p.c
''')

add('unconnected', '''
wrap|a|c|0|localhost
flags|a
repr|a
info|a
pend|a
cert|a
hs|a
unwrap|a
setctx|a|c
shutdown|a|2
wrap|a|c|0|localhost|1|1|dgram
wrap|a|c|0
wrap|a|c|1
wrap|a|s|1|localhost
wrap|a|c|0|.example.org
refused|a
wrap|a|c|0|localhost
refused|a|1
refused|a
nonblock|c
wrap|l|s|1||0
listen|l
flags|l
conn|l|l
wrap|a|c|0|localhost|0|0
conn|a|l
conn|a|l
accept|b|l
flags|a
flags|b
time|a|0
time|b|0
hs|a
hs|b
hs|a
hs|b
info|a
info|b
time|a|5
time|b|5
send|a|hi
recv|b|10
shutdown|b|2
close|b
recv|a|10
wrap|a|c|0|localhost|0
conn|a|l|1
conn|a|l|1
accept|b|l
flags|a
''')

add('certificates', '\n'.join('decode|' + x for x in CERTS + ['missing.pem'])
    + '\n' + '\n'.join('pem|' + x for x in CERTS if x not in (
        'badcert.pem', 'badkey.pem', 'ffdh3072.pem', 'nullcert.pem',
        'revocation.crl', 'ssl_key.passwd.pem', 'ssl_key.pem')) + '''
topem|
topem|abc
topem|0123456789012345678901234567890123456789012345678901234567890123456789
toder|
toder|abc
toder|-----BEGIN CERTIFICATE-----~YWJj~
toder|-----BEGIN CERTIFICATE-----~YWJj~-----END CERTIFICATE-----~ ~
toder|-----BEGIN CERTIFICATE-----~YW!J*j~-----END CERTIFICATE-----
toder| -----BEGIN CERTIFICATE-----~YWJj~-----END CERTIFICATE-----
toder|-----BEGIN CERTIFICATE-----~YWJ~-----END CERTIFICATE-----
toder|-----BEGIN CERTIFICATE-----~YWJ\u00e9~-----END CERTIFICATE-----
''', '')

add('texts', '\n'.join('certtime|' + x for x in (
    'May  9 00:00:00 2007 GMT', 'Jan 05 09:34:43 2018 GMT',
    'JaN 5 09:34:43 2018 GmT', 'Jan 5 09:34 2018 GMT',
    'Jan 5 09:34:43 2018', 'Jan 5 09:34:43 2018 UTC', 'Jan 35 09:34:43 2018 '
    'GMT', 'Jon 5 09:34:43 2018 GMT', 'Jan 5 24:00:00 2018 GMT',
    'Jan 5 09:60:43 2018 GMT', 'Dec 31 23:59:60 2008 GMT',
    'Dec 31 23:59:61 2008 GMT', 'Dec 31 23:59:62 2008 GMT',
    'Feb 30 00:00:00 2017 GMT', 'Dec 31 23:59:59 9999 GMT',
    'Jan  1 00:00:00 0001 GMT', 'Jan  1 00:00:00 0000 GMT',
    'Jan  1 00:00:00 1950 GMT', 'Jan  0 00:00:00 1950 GMT',
    'Jan  1 00:00:00 1950 GMT x', 'Jan  1 00:00:00 1950 GMTx',
    'Jan 1  1:2:3   1950  GMT', '', 'Jan', 'Ja', 'Jan1 00:00:00 1950 GMT',
    'Jan 1 0000:00 1950 GMT', 'Jan 1 00:00:00 195 GMT',
    'Jan 1 00:00:00 19501 GMT', 'Feb 09 00:00:00 2007 GMT')) + '\n' +
    '\n'.join('dns|%s|%s' % x for x in (
        ('www.example.com', 'WWW.example.COM'), ('*.example.com',
         'a.example.com'), ('*.example.com', 'a.b.example.com'),
        ('*.example.com', 'example.com'), ('*.example.com', '.example.com'),
        ('', 'example.com'), ('*.example.com', 'a'), ('*.*.com', 'a.b.com'),
        ('www*.example.com', 'www1.example.com'), ('*', 'example.com'),
        ('a.*.com', 'a.b.com'), ('a.*', 'a.b'), ('*.', 'a.'), ('*a', 'ba'),
        ('*.EXAMPLE.com', 'a.example.COM'), ('a.com', 'b.com'),
        ('**.com', 'a.com'), ('*.a.com', ''))) + '\n' +
    '\n'.join('ip|%s|%s' % x for x in (
        ('127.0.0.1', '127.0.0.1'), ('127.0.0.1', '127.0.0.2'),
        ('127.0.0.1~', '127.0.0.1'), ('127.1', '127.0.0.1'),
        ('127.0.0.1', '127.1'), ('::1', '::1'), ('::1', '::2'),
        ('::1', '127.0.0.1'), ('0:0::1 ', '::1'), ('bogus', '::1'),
        ('', '::1'), ('1', '::1'), ('127.0.0.01', '127.0.0.1'),
        ('127.0.0.1 x', '127.0.0.1'), ('::ffff:1.2.3.4', '::ffff:102:304'),
        ('256.0.0.1', '127.0.0.1'))) + '''
oid|1.3.6.1.5.5.7.3.1
oid|1.3.6.1.5.5.7.3.2
oid|serverAuth
oid|1.3.6.1.4.1.99999.1
oid|
name|serverAuth
name|TLS Web Server Authentication
name|2.5.4.3
name|emailAddress
name|serverauth
name|bogus
nid|129
nid|130
nid|0
nid|-1
nid|100000
nid|13
protoname|2
protoname|3
protoname|5
protoname|16
protoname|17
protoname|18
protoname|-1
rand|0
rand|16
rand|-1
env|SSL_CERT_FILE|keycert.pem
env|SSL_CERT_DIR|.
paths
env|SSL_CERT_FILE|.
env|SSL_CERT_DIR|keycert.pem
paths
env|SSL_CERT_FILE|
env|SSL_CERT_DIR|missing
paths
ctx|c|16
env|SSL_CERT_FILE|pycacert.pem
default|c|server
env|SSL_CERT_FILE|missing.pem
default|c|server
env|SSL_CERT_FILE|unset
env|SSL_CERT_DIR|unset
env|SSLKEYLOGFILE|log3
default|c|client
get|c
unverified|c||0|0|server
get|c
env|SSLKEYLOGFILE|
default|c|client
get|c
env|SSLKEYLOGFILE|unset
''', '')


def record(certs, out):
    data = {}
    for name in CERTS:
        with open(os.path.join(certs, name), encoding='latin-1',
                  newline='') as f:
            data[name] = f.read()
    sys.unraisablehook = lambda *a: None
    import warnings
    warnings.simplefilter('ignore')
    res = {'version': ssl.OPENSSL_VERSION, 'certs': data, 'scripts': []}
    for title, lines in SCRIPTS.items():
        with tempfile.TemporaryDirectory() as d:
            old = os.getcwd()
            os.chdir(d)
            for name, text in data.items():
                with open(name, 'w', encoding='latin-1', newline='') as f:
                    f.write(text)
            r = Runner()
            got = []
            for line in lines:
                got.append([line, '-' if line.startswith('spair')
                            else r.run(line)])
                if line.startswith('spair'):
                    r.run(line)
            for x in r.o.values():
                if isinstance(x, socket.socket):
                    x.close()
            res['scripts'].append([title, got])
            os.chdir(old)
    with open(out, 'w') as f:
        json.dump(res, f, indent=1)


def quote(s):
    """a Pascal expression for the UTF-8 bytes of s"""
    out = []
    cur = ''
    for b in s.encode('utf-8', 'surrogateescape'):
        if 32 <= b < 127:
            piece = "''" if b == 39 else chr(b)
            cur += piece if cur[-1:] == 'q' or cur.startswith("'") else piece
        else:
            if cur:
                out.append("'" + cur + "'")
                cur = ''
            out.append('#%d' % b)
            continue
        if len(cur) > 60 and not cur.endswith("'"):
            out.append("'" + cur + "'")
            cur = ''
    if cur:
        out.append("'" + cur + "'")
    # numbers may touch strings; long expressions break after a plus
    lines, line = [], ''
    for p in out:
        if line and len(line) + len(p) > 64:
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return ' +\n    '.join(lines) if s else "''"


def merge(names):
    all_ = [json.load(open(n)) for n in names]
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                        'units', 'fpc', 'Ssl')
    first = all_[0]
    note = ', '.join(sorted({r['version'].split()[1] for r in all_}))
    out = ['{ Generated by src/ssl_goldens.py from CPython 3.12 with OpenSSL',
           '  %s. Do not edit. }' % note]
    body, open_ = [], 0
    for i, (title, got) in enumerate(first['scripts']):
        body.append("  (C: ''; R: %s)" % quote(title))
        for j, (line, res) in enumerate(got):
            if any(r['scripts'][i][1][j] != [line, res] for r in all_):
                assert all(r['scripts'][i][1][j][0] == line for r in all_)
                res = '?'
                open_ += 1
                print('differs:', title, '/', line)
                for r in all_:
                    print('   ', r['version'].split()[1],
                          r['scripts'][i][1][j][1][:300])
            body.append('  (C: %s;\n    R: %s)' % (quote(line), quote(res)))
    out.append('const')
    out.append('  STEPS: array[0..%d] of TStep = (' % (len(body) - 1))
    out.append(',\n'.join(body) + ');')
    with open(os.path.join(here, 'ssl_goldens.inc'), 'w', newline='\n') as f:
        f.write('\n'.join(out) + '\n')
    out = ['{ The public test certificates of CPython, Lib/test/certdata.',
           '  Generated by src/ssl_goldens.py. Do not edit. }', 'const']
    for n, (name, text) in enumerate(first['certs'].items()):
        out.append('  CERT_%d =\n    %s;' % (n, quote(text)))
    out.append('  CERT_FILES: array[0..%d] of TCertFile = (' % (
        len(first['certs']) - 1))
    out.append(',\n'.join("  (Name: '%s'; Text: CERT_%d)" % (name, n)
                          for n, name in enumerate(first['certs'])) + ');')
    with open(os.path.join(here, 'ssl_certs.inc'), 'w', newline='\n') as f:
        f.write('\n'.join(out) + '\n')
    print(len(body), 'steps,', open_, 'not compared')


if __name__ == '__main__':
    if sys.argv[2] == 'record':
        record(sys.argv[1], os.path.abspath(sys.argv[3]))
    else:
        merge(sys.argv[3:])
