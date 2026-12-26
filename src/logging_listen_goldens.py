#!/usr/bin/env python3
"""Goldens of units/fpc/LoggingListen from CPython 3.12.13.

    python3.12 src/logging_listen_goldens.py

Each case is what a client sends to the server of logging.config.listen, and
then the state of three loggers and what was printed about errors."""

import json
import logging
import logging.config
import os
import platform
import socket
import struct
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'LoggingListen',
                   'logging_listen_goldens.inc')

DURING = ('\nDuring handling of the above exception, another exception '
          'occurred:\n\n')
CAUSE = ('\nThe above exception was the direct cause of the following '
         'exception:\n\n')

printed = []


def one(e):
    name = type(e).__name__
    if name == 'JSONDecodeError':
        # the messages of the parser are another module's business
        return name + '\n'
    msg = str(e)
    if '<_io.StringIO object at' in msg:
        a = msg.index(' at 0x')
        msg = msg[:a] + msg[msg.index('>', a):]
    r = name + (': ' + msg if msg else '') + '\n'
    if e.__cause__ is not None:
        r = one(e.__cause__) + CAUSE + r
    return r


def print_exc(*a, **k):
    last = sys.exc_info()[1]
    first = last
    # the error of dictConfig is the newest one that is not of the file
    chain = []
    while first is not None:
        chain.append(first)
        first = first.__context__
    for e in chain[1:]:
        if type(e).__name__ in ('JSONDecodeError', 'AssertionError') or (
                isinstance(e, ValueError) and e.__cause__ is not None):
            first = e
            break
    else:
        first = [e for e in chain if e is not last][-1]
    printed.append(one(first) + DURING + one(last))


def handle_error(self, request, client_address):
    printed.append('handler: ' + one(sys.exc_info()[1]))


traceback.print_exc = print_exc
logging.config.ThreadingTCPServer.handle_error = handle_error


def verify(data):
    if data[:1] == b'!':
        return None
    if data[:1] == b'+':
        return data[1:]
    return data


def state():
    out = []
    for n in ['', 'a', 'a.b']:
        lg = logging.getLogger(n) if n else logging.root
        out.append('%s:%d:%d:%d:[%s]' % (
            n, lg.level, lg.propagate, lg.disabled,
            ','.join('%s/%d/%s' % (type(h).__name__, h.level, h.name)
                     for h in lg.handlers)))
    return ' '.join(out)


def d(**k):
    return json.dumps(dict({'version': 1}, **k))


NULL = {'class': 'logging.NullHandler', 'level': 'ERROR'}
INI = '''[loggers]
keys=root,ab

[handlers]
keys=h

[formatters]
keys=

[logger_root]
level=%s
handlers=h

[logger_ab]
level=INFO
qualname=a.b
propagate=0
handlers=

[handler_h]
class=NullHandler
level=CRITICAL
args=()
'''


def framed(s):
    b = s.encode('utf-8', 'surrogateescape')
    return struct.pack('>L', len(b)) + b


TEXTS = [
    d(root={'level': 'DEBUG', 'handlers': ['n']}, handlers={'n': NULL}),
    d(loggers={'a': {'level': 'WARNING'}}),
    d(loggers={'a.b': {'level': 17, 'propagate': False}},
      disable_existing_loggers=False),
    INI % 'INFO',
    INI % 'ERROR',
    d(incremental=True, root={'level': 'ERROR'}),
    '', '{}', '[]', '3', 'null', '"x"', '{', 'nonsense', '[loggers]\n',
    '[loggers]\nkeys=\n', INI % 'NOSUCH',
    json.dumps({'version': 2}),
    d(handlers={'x': {'class': 'no.such.Class'}}),
    d(handlers={'x': {'class': 'logging.NullHandler', 'level': 'QUITE'}}),
    d(loggers={'a': {'handlers': ['none']}}),
    d(root={'level': [1]}),
    d(formatters={'f': {'format': 'plain', 'style': '?'}}),
    # what verify does
    '!' + d(root={'level': 'CRITICAL'}),
    '+' + d(root={'level': 'CRITICAL'}),
    '+' + INI % 'DEBUG', '!', '+',
    # not UTF-8, and UTF-8 with more than ASCII
    '\udcff\udcfe', '{"version": 1, "x": "\udce9"}',
    d(root={'level': 'INFO', 'handlers': ['ü€']},
      handlers={'ü€': NULL}).encode().decode('unicode_escape')
    .encode('utf-8', 'surrogatepass').decode('utf-8'),
    '# a comment\n' + INI % 'WARNING',
]

# not a whole request
RAW = [b'', b'\0', b'\0\0\0', b'\0\0\0\0', b'\0\0\0\x02{}extra']


def main():
    server = logging.config.listen(0, verify)
    alive = [server.is_alive()]
    server.start()
    server.ready.wait()
    alive.append(server.is_alive() and server.port > 0)
    rows = []
    for data in [framed(t) for t in TEXTS] + RAW:
        printed.clear()
        server.ready.clear()
        with socket.create_connection(('localhost', server.port)) as c:
            c.sendall(data)
            c.shutdown(socket.SHUT_WR)
            try:
                while c.recv(100):
                    pass
            except ConnectionResetError:
                pass
        rows.append((data, state() + ' ready=%d' % server.ready.is_set(),
                     ''.join(printed)))
    logging.config.stopListening()
    server.join()
    alive.append(server.is_alive())
    assert alive == [False, True, False], alive
    text = ('{ Generated by src/logging_listen_goldens.py from CPython %s. '
            'Do not edit. }\n\ntype\n  TCase = record\n'
            '    Data, State, Printed: string;\n  end;\n\nconst\n'
            '  Cases: array[0..%d] of TCase = (\n'
            % (platform.python_version(), len(rows) - 1))
    text += ',\n'.join(
        '    (Data: %s;\n     State: %s;\n     Printed: %s)' % (
            lit(a), lit(s.encode()), lit(p.encode('utf-8',
                                                  'surrogateescape')))
        for a, s, p in rows) + ');\n'
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write(text)
    print(len(rows), 'cases', file=sys.stderr)


def lit(data):
    parts, out, inq = [], '', False
    for ch in data:
        if 32 <= ch < 127:
            out += ('' if inq else "'") + ("''" if ch == 39 else chr(ch))
            inq = True
        else:
            out += ("'" if inq else '') + '#%d' % ch
            inq = False
        if len(out) > 60:
            parts.append(out + ("'" if inq else ''))
            out, inq = '', False
    if out or not parts:
        parts.append((out + ("'" if inq else '')) or "''")
    return ' +\n       '.join(parts)


main()
