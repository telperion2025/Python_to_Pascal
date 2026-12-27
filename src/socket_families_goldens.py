"""Golden values for the address families of SocketX.

Usage: python3.12 src/socket_families_goldens.py [other python3.12]
Writes units/fpc/SocketX/socket_families_goldens.inc.

It needs a C compiler. The other Python gives the values of the families
that this one was built without (Bluetooth and QIPCRTR).
A small library in front of bind() and getsockname() notes the C record that
Python makes of an address, and gives Python a record to read, so that no
family has to be known to the kernel.
"""
import ctypes
import json
import os
import socket
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'SocketX',
                   'socket_families_goldens.inc')

SHIM = r'''
#include <string.h>
#include <sys/socket.h>
unsigned char noted[256], given[256], control[4096];
int noted_len, given_len, control_len;
int bind(int fd, const struct sockaddr *a, socklen_t n)
{ noted_len = n; memcpy(noted, a, n); return 0; }
int getsockname(int fd, struct sockaddr *a, socklen_t *n)
{ memcpy(a, given, given_len); *n = given_len; return 0; }
ssize_t sendmsg(int fd, const struct msghdr *m, int flags)
{ control_len = m->msg_controllen;
  memcpy(control, m->msg_control, control_len); return 0; }
'''

if 'SHIM' not in os.environ:
    with tempfile.TemporaryDirectory() as d:
        with open(d + '/shim.c', 'w') as f:
            f.write(SHIM)
        subprocess.check_call(['cc', '-shared', '-fPIC', '-o', d + '/shim.so',
                               d + '/shim.c'])
        sys.exit(subprocess.call(
            [sys.executable, '-B', os.path.abspath(__file__)] + sys.argv[1:],
            env=dict(os.environ, SHIM=d + '/shim.so',
                     LD_PRELOAD=d + '/shim.so')))

lib = ctypes.CDLL(os.environ['SHIM'])


def var(name, kind):
    return kind.in_dll(lib, name)


def record(family, data):
    """The bytes without what older versions leave in unused places."""
    data = bytearray(data)
    if family == 42:
        data[2:4] = b'\0\0'
    elif family == 31 and len(data) == 10:
        data[9] = 0
    return data.hex()


NUMBERS = {'AF_QIPCRTR': 42, 'AF_BLUETOOTH': 31}
KINDS = [(name, getattr(socket, name, NUMBERS.get(name)), proto)
         for name, protos in [
    ('AF_NETLINK', [0]), ('AF_QIPCRTR', [0]), ('AF_VSOCK', [0]),
    ('AF_BLUETOOTH', [0, 1, 2, 3, 9]), ('AF_PACKET', [0]), ('AF_TIPC', [0]),
    ('AF_CAN', [1, 2, 6, 7, 9]), ('AF_ALG', [0]), ('AF_RDS', [0]),
    ('AF_INET', [0]), ('AF_INET6', [0]), ('AF_IPX', [0])]
    for proto in protos]

# the same addresses, in the same order, as in test_SocketFamilies.pas
BD = ['00:11:22:33:44:55', 'aA:bB:Cc:0:1:fF', '1:2:3:4:5:6', '1:2:3:4:5',
      '1:2:3:4:5:6:7', '1:2:3:4:5:6 ', ' 1: 2:\t3:4:5:6', '1 :2:3:4:5:6',
      '0x1:0X2f:3:4:5:6', '+1:+2:3:4:5:6', '-1:2:3:4:5:6', '-0:2:3:4:5:6',
      '100:2:3:4:5:6', '1:2:3:4:5:100', '100000001:2:3:4:5:6',
      '10000000000000001:2:3:4:5:6', '000000000000000000001:2:3:4:5:6',
      '-FFFFFFFFFFFFFFFF:2:3:4:5:6', '', ':::::', '1:2:3:4:5:', '1-2-3-4-5-6',
      'g:2:3:4:5:6', '1:2:3:4:5:6g']
ADDRS = [None, 'path', b'\0name',
         ('127.0.0.1', 80), ('', 0), ('127.0.0.1', -1), ('127.0.0.1', 65536),
         ('::1', 80, 0, 0), ('::1', 443, 0xFFFFF, 7), ('::1', 80, 0x100000, 0),
         ('::1', 70000, 0, 0), (99, b'\1\2'),
         (0, 0), (1, 2), (4294967295, 4294967294), (305419896, 2596069104),
         ('lo', 3, 0, 0, b''), ('lo', 2048, 4, 772, b'\1\2\3\4\5\6'),
         ('lo', 65535, 255, 65535, b'12345678'), ('lo', 1, 0, 0, b'123456789'),
         ('lo', -1, 0, 0, b''), ('lo', 65536, 0, 0, b''),
         ('lo', 1, 256, 65537, b''), ('lo', 1, -1, -2, b''),
         ('nosuchif0', 1, 0, 0, b''), ('', 1, 0, 0, b''),
         ('l\0o', 1, 0, 0, b''),
         ('nosuchif0nosuchif0nosuchif0', 1, 0, 0, b''),
         (1, 10, 20, 30, 2), (2, 10, 20, 30, 3), (3, 10, 20, 30, 1),
         (4, 10, 20, 30, 2), (257, 10, 20, 30, 2), (1, 10, 20, 30, 4294967295),
         (3, 4294967295, 4294967294, 0, 200),
         ('',), ('lo',), ('nosuchif0',), ('fifteen_letters',),
         ('sixteen__letters',), ('l\0o',),
         ('', 1, 2), ('lo', 4294967295, 305419896), ('nosuchif0', 1, 2),
         ('sixteen__letters', 1, 2), ('l\0o', 1, 2),
         ('', 0, 0x40000, 255), ('lo', 0xFFEEDDCCBBAA9988, 0x3FFFF, 254),
         ('nosuchif0', 1, 2, 3), ('sixteen__letters', 1, 2, 3),
         ('hash', 'sha256', 0, 0), ('skcipher', 'cbc(aes)', 1, 2),
         ('', '', 65535, 65535), ('thirteen_char', 'x' * 63, 0, 0),
         ('fourteen_chars', 'x', 0, 0), ('hash', 'x' * 64, 0, 0),
         ('fourteen_chars', 'x' * 64, 0, 0), ('ha\0sh', 'x', 0, 0),
         ('hash', 'x\0', 0, 0),
         (0,), (1,), (65535,), ('a', 'b')]
ADDRS += [(b, 5) for b in BD] + [
    ('1:2:3:4:5:6', 255), ('1:2:3:4:5:6', 256), ('1:2:3:4:5:6', 65535),
    ('1:2:3:4:5:6', 65536), ('1:2:3:4:5:6', -1)]


def text(value):
    # quoted for Pascal, on lines that are not too long
    out = []
    while True:
        part, value = value[:60], value[60:]
        out.append("'" + part.replace("'", "''") + "'")
        if not value:
            return ' +\n    '.join(out)


def error(exc):
    return type(exc).__name__ + ': ' + str(exc)


pair = socket.socketpair()


def make(family, proto):
    return socket.socket(family, socket.SOCK_RAW, proto,
                         fileno=os.dup(pair[0].fileno()))


def packed(sock, addr):
    note = var('noted_len', ctypes.c_int)
    note.value = 0
    try:
        sock.bind(addr)
    except socket.gaierror:
        return '-'              # a name for the resolver
    except Exception as exc:
        return error(exc)
    return record(sock.family,
                  var('noted', ctypes.c_ubyte * 256)[:note.value])


packs, unpacks = [], []
missing = []
for name, family, proto in KINDS:
    if not hasattr(socket, name):
        missing.append(name)
        continue
    if 'ONLY' in os.environ and name not in os.environ['ONLY'].split():
        continue
    sock = make(family, proto)
    for n, addr in enumerate(ADDRS):
        a = addr
        if name == 'AF_BLUETOOTH' and proto == 2:
            # the bytes of an SCO address are text in Pascal
            a = addr if type(addr) is tuple or addr is None else (
                addr.encode() if type(addr) is str else addr)
        packs.append('%d|%d|%d|%s' % (family, proto, n, packed(sock, a)))
    if name == 'AF_BLUETOOTH' and proto == 2:
        for n, b in enumerate(BD):
            packs.append('%d|%d|%d|%s' % (family, proto, 1000 + n,
                                          packed(sock, b.encode())))
    # and the other way round: records with all kinds of bytes
    size = {38: 88, 29: 24, 17: 20, 2: 16, 21: 16, 10: 28}.get(family, 16)
    for seed in range(12):
        body = bytes((seed * 37 + i * (seed * 2 + 1) * 13) & 255
                     for i in range(size - 2))
        if seed == 0:
            body = bytes(size - 2)
        fam = socket.AF_INET if name == 'AF_RDS' else family
        rec = bytearray(fam.to_bytes(2, 'little') + body)
        if name == 'AF_PACKET':
            rec[4:8] = [0, 1, 0x7FFFFFF][seed % 3].to_bytes(4, 'little')
            rec[11] = seed % 9
        elif name == 'AF_CAN':
            rec[4:8] = [0, 1, 0x7FFFFFF][seed % 3].to_bytes(4, 'little')
        elif name == 'AF_TIPC':
            rec[2] = seed % 5
        elif name == 'AF_ALG' and seed % 3 != 0:
            rec[2:16] = b'hash'.ljust(14, b'\0')
            rec[24:88] = (b'sha%d' % seed).ljust(64, b'\0')
        elif name == 'AF_ALG':
            rec[2:16] = b'fourteen_chars'
            rec[24:88] = b'y' * 64
        rec = bytes(rec)
        var('given', ctypes.c_ubyte * 256)[:len(rec)] = rec
        var('given_len', ctypes.c_int).value = len(rec)
        try:
            got = repr(sock.getsockname())
        except Exception as exc:
            got = error(exc)
        unpacks.append('%d|%d|%s|%s' % (family, proto, rec.hex(), got))
    sock.close()

if 'ONLY' in os.environ:
    json.dump([packs, unpacks], sys.stdout)
    sys.exit()
if missing:
    more = json.loads(subprocess.check_output(
        [sys.argv[1], '-B', os.path.abspath(__file__)],
        env=dict(os.environ, ONLY=' '.join(missing))))
    packs += more[0]
    unpacks += more[1]

controls = []
var('given_len', ctypes.c_int).value = 0
sock = make(socket.AF_ALG, 0)
for op, iv, assoc in [(0, None, None), (1, b'0123456789abcdef', None),
                      (3, None, 0), (1, b'123', 16), (0, b'x' * 12, 77),
                      (2, None, 2147483647), (-1, None, None), (1, None, -1),
                      (-5, b'1', -2)]:
    args = {'op': op}
    if iv is not None:
        args['iv'] = iv
    if assoc is not None:
        args['assoclen'] = assoc
    try:
        sock.sendmsg_afalg([b'data'], **args)
        got = bytes(var('control', ctypes.c_ubyte * 4096)[
            :var('control_len', ctypes.c_int).value]).hex()
    except Exception as exc:
        got = error(exc)
    controls.append('%d|%s|%s|%s' % (op, (iv or b'').decode(),
                                     '' if assoc is None else assoc, got))

with open(OUT, 'w', newline='\n') as f:
    f.write('{ Made by src/socket_families_goldens.py. Do not edit. }\n')
    f.write('const\n')
    for name, rows in [('Packs', packs), ('Unpacks', unpacks),
                       ('Controls', controls)]:
        f.write('  %s: array[0..%d] of string = (\n    ' %
                (name, len(rows) - 1))
        f.write(',\n    '.join(text(r) for r in rows))
        f.write(');\n')
