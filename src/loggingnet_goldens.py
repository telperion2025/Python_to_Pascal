#!/usr/bin/env python3
"""Generate the goldens of units/fpc/LoggingNet from real CPython 3.12.

    python3.12 src/loggingnet_goldens.py CERTDIR [-v]

The network handlers of logging.handlers talk to the scripted server of
netscript.py, or to a UDP socket of the script. CERTDIR holds the public test
certificates of CPython (Lib/test/certdata). The verbs:

    rec|NAME|LEVEL|MSG|ARG...   the record that the others use
    exc|TYPE|TEXT               gives it an exception
    socket|HOST, datagram|HOST, syslog|HOST|FACILITY|KIND, smtp|..., http|...
                                a new handler; HOST '' is the Unix socket,
                                and the port is that of the server
    emit [N]                    sends the record; the errors are printed
"""

import gc
import logging
import logging.handlers
import os
import re
import socket
import sys
import tempfile
import time

import netscript

NOW = 1700000000.25
KINDS = {'': None, 'udp': socket.SOCK_DGRAM, 'tcp': socket.SOCK_STREAM}


def handle_error(self, record):
    e = sys.exc_info()[1]
    print('error %s: %s' % (type(e).__name__, e))


class Runner(netscript.Runner):
    handler = None
    receiver = None
    path = None

    def close(self):
        if self.handler:
            self.handler.close()
            self.handler = None
        if self.receiver:
            self.receiver.close()
            self.receiver = None
            if self.path:
                os.unlink(self.path)
                self.path = None

    def run(self, line):
        r = super().run(line)
        if line == 'end':
            # the name of this computer and the time
            r = re.sub(r'(?i)(ehlo|helo) .*?\\r', r'\1 <host>\\r', r)
            r = re.sub(r'Date: \w{3}, \d\d \w{3} \d{4} \d\d:\d\d:\d\d '
                       r'[-+]\d{4}', 'Date: <date>', r)
        return r

    def port(self):
        if self.receiver:
            return self.receiver.getsockname()[1]
        return self.server.port

    def address(self, host):
        return (host, self.port()) if host else (
            self.path or self.server.path, None)

    def do_rec(self, name, level, msg, *args):
        self.record = logging.makeLogRecord({
            'name': name, 'msg': msg, 'args': args, 'levelno': int(level),
            'levelname': logging.getLevelName(int(level)),
            'pathname': '/src/app.py', 'filename': 'app.py', 'module': 'app',
            'lineno': 42, 'funcName': 'run', 'created': NOW, 'msecs': 250.0,
            'relativeCreated': 12.5, 'thread': 140000000000001,
            'threadName': 'MainThread', 'processName': 'MainProcess',
            'process': 4321, 'taskName': None})
        return ''

    def do_exc(self, name, text):
        e = {'ValueError': ValueError}[name](text)
        self.record.exc_info = (type(e), e, None)
        return ''

    def do_extra(self, name, value):
        setattr(self.record, name, value)
        return ''

    def do_udp(self):
        self.receiver = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.receiver.bind(('127.0.0.1', 0))
        self.receiver.settimeout(20)
        return ''

    def do_unixudp(self):
        self.path = tempfile.mktemp()
        self.receiver = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
        self.receiver.bind(self.path)
        self.receiver.settimeout(20)
        return ''

    def do_recv(self):
        return repr(self.receiver.recv(65536))

    def do_socket(self, host=''):
        self.handler = logging.handlers.SocketHandler(*self.address(host))
        return repr(self.handler)

    def do_datagram(self, host=''):
        self.handler = logging.handlers.DatagramHandler(*self.address(host))
        return repr(self.handler)

    def do_pickle(self):
        h = self.handler or logging.handlers.SocketHandler('x', 1)
        return repr(h.makePickle(self.record))

    def do_syslog(self, host='', facility='1', kind=''):
        address = self.address(host)
        self.handler = logging.handlers.SysLogHandler(
            address if host else address[0], int(facility), KINDS[kind])
        return repr(self.handler)

    def do_ident(self, ident, nul='1'):
        self.handler.ident = ident
        self.handler.append_nul = nul == '1'
        return ''

    def do_format(self, fmt):
        self.handler.setFormatter(logging.Formatter(fmt))
        return ''

    def do_priority(self, facility, priority):
        h = logging.handlers.SysLogHandler
        return h.encodePriority(h, facility, priority)

    def do_smtp(self, to, subject='log', user='', password='', secure=''):
        self.handler = logging.handlers.SMTPHandler(
            ('127.0.0.1', self.port()), 'app@example.com',
            to.split(';'), subject, (user, password) if user else None,
            () if secure else None, 20)
        return repr(self.handler)

    def do_http(self, url, method='GET', user='', password=''):
        self.handler = logging.handlers.HTTPHandler(
            '127.0.0.1:%d' % self.port(), url, method,
            credentials=(user, password) if user else None)
        return self.handler.method

    def do_emit(self, times='1'):
        for _ in range(int(times)):
            self.handler.emit(self.record)
        # closes the connection that a failed handler leaves
        gc.collect()
        return ''

    def do_drop(self):
        """close the socket as a broken connection does"""
        self.handler.sock.close()
        return ''

    def do_onerror(self, flag):
        self.handler.closeOnError = flag == '1'
        return ''

    def do_connected(self):
        return self.handler.sock is not None

    def do_retry(self, seconds):
        """fail to connect at NOW + seconds"""
        h = self.handler
        old = h.port
        with socket.socket() as s:
            s.bind(('127.0.0.1', 0))
            h.port = s.getsockname()[1]
        h.address = (h.host, h.port)
        real, time.time = time.time, lambda: NOW + float(seconds)
        h.createSocket()
        time.time = real
        h.port = old
        h.address = (h.host, h.port)
        return repr((h.retryTime - NOW, h.retryPeriod, h.sock is None))


SCRIPTS = r"""
= pickles
rec|app|20|hello
pickle
rec|app.net|40|%s is %s|x1|caf\xc3\xa9
pickle
extra|user|andy
pickle
exc|ValueError|bad
pickle

= records over TCP
server
 eof
rec|app|30|one %s|two
socket|127.0.0.1
connected
emit|2
connected
end

= a connection that was lost
server
 bytes 10
 accept
 eof
rec|app|30|x1
socket|127.0.0.1
emit
drop
emit
connected
emit
connected
end

= records over a Unix socket (Unix)
unixserver
 eof
rec|app|30|unix
socket
emit
end

= the time between attempts
server
socket|127.0.0.1
retry|0
retry|0.5
retry|1
retry|4
retry|10
retry|30
retry|100
retry|1000
connected
end

= records in datagrams
udp
rec|app|30|one
datagram|127.0.0.1
emit
recv
emit
recv
end

= Unix datagrams (Unix)
unixudp
rec|app|30|one
datagram
emit
recv
end

= priorities
priority|user|info
priority|local7|debug
priority|kern|panic
priority|solaris-cron|err
priority|nothing|info
priority|user|nothing

= syslog over UDP
udp
rec|app|10|debug
syslog|127.0.0.1
emit
recv
rec|app|20|info caf\xc3\xa9
emit
recv
rec|app|30|warning
emit
recv
rec|app|40|error
emit
recv
rec|app|50|critical
ident|prog:\x20
emit
recv
ident||0
rec|app|35|another level
format|%(name)s %(levelname)s %(message)s
emit
recv
end

= facilities
udp
rec|app|20|x1
syslog|127.0.0.1|16
emit
recv
end

= syslog over TCP
server
 eof
rec|app|20|one
syslog|127.0.0.1|3|tcp
emit|2
end

= syslog over a Unix datagram socket (Unix)
unixudp
rec|app|20|one
syslog
emit
recv
end

= syslog over a Unix stream socket (Unix)
unixserver
 eof
rec|app|20|one
syslog
emit|2
end

= an email
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SIZE\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 sent\r\n
 line
 send 221 bye\r\n
rec|app|40|disk %s full|/dev/sda1
smtp|a@example.com;b@example.com|Trouble
emit
end

= an email that is not ASCII
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 sent\r\n
 line
 send 221 bye\r\n
rec|app|40|caf\xc3\xa9 \xe2\x82\xac 5\nline two\n.dot
smtp|a@example.com|Gr\xc3\xbc\xc3\x9fe
emit
end

= an email after a login
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH PLAIN\r\n
 line
 send 235 welcome\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 sent\r\n
 line
 send 221 bye\r\n
rec|app|40|x1
smtp|a@example.com|s1|me|secret
emit
end

= an email over TLS
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 STARTTLS\r\n
 line
 send 220 go\r\n
 tls
 line
 send 250-mx\r\n250 AUTH PLAIN\r\n
 line
 send 535 no\r\n
rec|app|40|x1
smtp|a@example.com|s1|me|secret|tls
emit
end

= a server that refuses the email
server
 send 554 no\r\n
rec|app|40|x1
smtp|a@example.com
emit
end

= http get
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n
rec|app|20|a & b = %s|c d
http|/log
emit
end

= http get with a query and credentials
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n
rec|app|20|x1
extra|user|andy
http|/log?a=1|get|me|pass word
emit
end

= http post
server
 head
 until taskName=None
 send HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n
rec|app|20|x %s|\xc3\xbc
http|/log|post
emit
end

= http errors
server
rec|app|20|x1
http|/log|PUT
http|/a b
emit
end
"""


def main():
    logging.Handler.handleError = handle_error
    netscript.generate('LoggingNet', Runner(sys.argv[1]), SCRIPTS)


if __name__ == '__main__':
    main()
