"""Record CPython mailbox behaviour for the Mailbox unit.

Run with CPython 3.12 on Linux (the checked-in .inc was made with
3.12.13):

    python3.12 src/mailbox_goldens.py

Writes units/fpc/Mailbox/mailbox_goldens.inc. Each case is a script of
ops run in a fresh scratch directory; the expected value of a case is
the #2-joined list of op results ('ok', a value, or
'E:<exception name>:<str(exception)>'). Ops are joined by #2 and their
fields by #1. Message sources are named by index into a corpus of raw
messages (MbCorpus in the .inc).

Normalisations applied to every result, by both this script and the
Pascal harness, so results do not depend on the clock, the host or the
scratch path:
  - the scratch directory prints as '<D>';
  - 'MAILER-DAEMON <asctime>' and 'From nobody <ctime>' with a year of
    2025 or later (that is, the current time) print as '<now>';
  - Maildir dates of 1.7e9 or more print as '<now>', others as '%.3f';
  - Maildir unique names print as the token 'K<n>' given when the key
    was first returned by add();
  - Maildir.colon is set to '!' (CPython's documented setting for
    hosts that do not allow ':' in file names) so the same scripts run
    on Windows;
  - Babyl writes its 'Labels:' line in set order, which CPython does
    not fix; the label list of that line is printed sorted, and
    Babyl.get_labels() and the list folders are printed sorted.
Every message in that corpus is non-multipart. mailbox_parts_goldens.inc
has the same kind of scripts for a corpus of messages with parts, with
get_string of 8-bit messages too. The ops 'str' (as_string), 'decp'
(what walk() and get_payload(decode=True) give), 'setp' (set_payload of
a part) and 'att' (attach) are only in there.
"""

import io
import os
import random
import re
import shutil
import sys
import email
import email.generator
import email.header
import mailbox

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Mailbox', 'mailbox_goldens.inc')
OUT_PARTS = OUT.replace('mailbox_goldens', 'mailbox_parts_goldens')
SCRATCH = '/tmp/mbgold'
SEED = 20261229
N_CASES = 700
N_PARTS_CASES = 200

mailbox.Maildir.colon = '!'

# ---------------------------------------------------------------- corpus

CORPUS = [
    b"From: alice@example.com\nTo: bob@example.com\nSubject: hello\n\n"
    b"Hi Bob,\nhow are you?\n",
    b"Subject: second\n\nbody two\nFrom line in body\n>From quoted\n",
    b"From someone@example.com Sat Jan  3 01:05:34 1996\n"
    b"Subject: with envelope\n\nenvelope body\n",
    b"Subject: crlf\r\nX-Thing: yes\r\n\r\nline one\r\nline two\r\n",
    b"Subject: folded\n  continued here\n\tand a tab\nX-Y: z\n\nfold body\n",
    b"Subject: caf\xc3\xa9\nX-Raw: \xff\xfe\n\nbody \xe9\xe8\n",
    b"Subject:nospace\nX-Two:  two spaces\n\nspacing body",
    b"no headers just a body line\nand another\n",
    b"Subject: only headers\n",
    b"Subject: no newline at all",
    b"",
    b"\n",
    b"\nbody after blank\n",
    b"Bad header line\nSubject: x\n\nb\n",
    b"X-A: 1\nx-a: 2\nX-A: 3\n\nmulti\n",
    b"Status: RO\nX-Status: AF\nSubject: flagged\n\nflag body\n",
    b"Status: R\nSubject: read\n\nread body\n",
    b"X-Status: D\nSubject: deleted\n\nbye\n",
    b"Subject: trailing   \nX-E:\n\nb\n",
    b"Subject: a\n \nX-W: a\n   \n b\n\nws body\n",
    b":empty name\nX: 1\n\nb\n",
    b"X: 1\nFrom mid envelope\nY: 2\n\nb\n",
    b"X: 1\nFrom last envelope\n\nb\n",
    b" continuation first\nX: 1\n\nb\n",
    b"Subject: three blank\n\n\n\nend\n\n",
    b"Subject: From in body\n\nFrom the start\nmiddle\nFrom again\n",
    b"Subject: cr only\rX: y\r\rbody\rline\r",
    b"Subject: x\n\nFrom ",
    b"From MAILER-DAEMON Thu Jan  1 00:00:00 1970\n\nempty headers\n",
    b"From \nSubject: blank envelope\n\nbody\n",
    b"Subject: long\n\n" + b"word " * 60 + b"\n",
    b"Date: Mon, 1 Jan 2001 00:00:00 +0000\nFrom: x@y\nReply-To: r@y\n"
    b"To: t@y\nCC: c@y\nSubject: visible\nX-Other: o\n\nvis body\n",
    b"Content-Type: text/plain; charset=utf-8\n"
    b"Content-Transfer-Encoding: 8bit\n\ncaf\xc3\xa9\nFrom here\n",
    b"Subject: tabs\tinside\nX:\t\tv\n\nb\n",
    b"Subject: ends in space \n\nb\n",
    b"Subject: x\n\n\x1f\x0c\nnot a separator\n\x1f\n",
    b"Subject: x\n\n\x01\x01\x01\x01\nmmdf marker in body\n",
    b"Subject: x\n\n*** EOOH ***\nbabyl marker in body\n",
    b"Subject: babyl\n\nno blank line in body\n",
    b"Subject: babyl2\n\npara one\n\npara two\n",
]

def multi(head, boundary, parts, preamble=b'', epilogue=b'\n', end=True):
    sep = b'--' + boundary
    res = head + b'\n' + preamble
    res += b''.join(sep + b'\n' + p + b'\n' for p in parts)
    return res + (sep + b'--' if end else b'') + epilogue


MIXED = b'MIME-Version: 1.0\nContent-Type: multipart/mixed; boundary="BB"\n'
PLAIN = b'Content-Type: text/plain\n\n'
PARTS_CORPUS = [
    multi(b'Subject: two parts\n' + MIXED, b'BB',
          [PLAIN + b'one\nFrom one', b'\nno headers\n']),
    multi(MIXED + b'Subject: around\n', b'BB', [PLAIN + b'x', PLAIN],
          b'before\nFrom before\n', b'\nafter\nFrom after\n'),
    multi(b'From a@b Mon Jan  1 00:00:00 2001\nSubject: 8 bit\n' + MIXED,
          b'BB', [b'Content-Type: text/plain; charset=utf-8\n'
                  b'Content-Transfer-Encoding: 8bit\n\n'
                  b'caf\xc3\xa9\nFrom caf\xc3\xa9',
                  b'X-A: \xe9\nContent-Transfer-Encoding: base64\n\n'
                  b'aGVsbG8=\n',
                  b'Content-Transfer-Encoding: quoted-printable\n\n'
                  b'a=3Db=\nc\n']),
    # one inside the other
    multi(MIXED, b'BB', [multi(
        b'Content-Type: multipart/alternative; boundary=CC\n', b'CC',
        [PLAIN + b'plain', b'Content-Type: text/html\n\n<p>']),
        PLAIN + b'last\n']),
    # no end, no start, no boundary, no parts
    multi(b'Subject: open\n' + MIXED, b'BB', [PLAIN + b'x\n'], b'', b'',
          False),
    MIXED + b'\nno separator\nFrom here\n',
    b'Content-Type: multipart/mixed\n\n--BB\n\nx\n--BB--\n',
    MIXED + b'\n--BB--\n',
    MIXED,
    b'Content-Type: message/rfc822\nSubject: outer\n\nSubject: inner\n'
    b'From: x@y\n\nFrom inner\ntext\n',
    b'Content-Type: message/rfc822\n\n' + MIXED + b'\n--BB\n\np\n--BB--\n',
    b'Content-Type: message/delivery-status\n\nReporting-MTA: dns; a\n\n'
    b'Final-Recipient: rfc822; b\nStatus: 5.0.0\n\n',
    multi(b'Content-Type: multipart/digest; boundary=DD\n', b'DD',
          [b'\nSubject: d1\n\nbody 1\n', b'\nSubject: d2\n\nbody 2\n']),
    multi(b'Content-Type: multipart/signed; boundary=SS\n', b'SS',
          [b'Content-Type: text/plain\nSubject: ' + b'long ' * 30
           + b'\n\nsigned\n', b'Content-Type: x/y\n\nsig\n']),
    multi(MIXED, b'BB', [PLAIN + b'crlf\n']).replace(b'\n', b'\r\n'),
    # a space behind the separator, and text that looks like one
    MIXED + b'\n--BB  \n\none\n--BBx\n--BB\t\n\ntwo\n--BB--  \nend\n',
    b'Content-Type: text/multipart\nSubject: no parts\n\n--BB\n',
    b'Content-Type: multipart\nSubject: bad type\n\nbody\n',
    # and some without parts
    CORPUS[0], CORPUS[5], CORPUS[15], CORPUS[32],
]
TEXTS = ['new text\n', 'From x\ny', '', '--BB\nz\n']

# Raw files used to seed mailboxes that CPython did not write.
RAW = [
    # 0: mbox with two messages and a From line without blank before it
    b"From a@b Mon Jan  1 00:00:00 2001\nSubject: one\n\nbody1\n"
    b"From b@c Tue Jan  2 00:00:00 2001\nSubject: two\n\nbody2\n\n",
    # 1: mbox with leading junk and no trailing blank line
    b"junk before\nFrom x@y Wed Jan  3 00:00:00 2001\nSubject: j\n\nlast",
    # 2: MMDF with an unterminated last message
    b"\x01\x01\x01\x01\nFrom a@b Mon Jan  1 00:00:00 2001\nSubject: m1\n\n"
    b"mbody\n\x01\x01\x01\x01\n\x01\x01\x01\x01\nFrom c@d x\nSubject: m2\n"
    b"\nunterminated\n",
    # 3: Babyl written by hand with labels
    b"BABYL OPTIONS:\nVersion: 5\nLabels:foo\n\x1f\x0c\n1, answered,,"
    b" foo, bar,\nSubject: hb\n\n*** EOOH ***\nSubject: hb\n\nb1\n\nmore\n"
    b"\n\x1f\x0c\n1,,\nSubject: hb2\n\n*** EOOH ***\n\nb2\n\n\x1f",
    # 4: .mh_sequences contents
    b"unseen: 1-3 5\nflagged: 2\n",
    b"bad line without colon\n",
    b"replied: 1 x\n",
    b"cur: 2-4\nunseen:\n",
    b"a:b: 1\n",
    b"s: +1-+2 1_0\n",
    # 10: Babyl with a lone \x1f line and no options header
    b"\x1f\x0c\n1, unseen,,\nSubject: lone\n\n*** EOOH ***\nSubject: lone"
    b"\n\nlb\n\n\x1f\nstray\n\x1f\x0c\n1,,\nSubject: z\n\n*** EOOH ***\n"
    b"Subject: z\n\nzb\n\nzz\n\x1f",
    # 11: MH message file
    b"Subject: mh raw\nX: 1\n\nmh body\n",
]

HNAMES = ['Subject', 'X-Test', 'Status', 'X-Status', 'From', 'To',
          'subject', 'Date', 'CC', 'Reply-To']
HVALUES = ['hello', 'two words', '', 'RO', 'A', 'x@y', 'D', 'RFA',
           'with\n continuation', 'with\n\ttab', 'trailing ', 'a\nb: x',
           'Mon, 1 Jan 2001 00:00:00 +0000']
PAYLOADS = ['new body\n', 'From start\nnext\n', '', 'no newline',
            'a\r\nb\r\n', 'x\nFrom y\n\n']
FLAGS = ['', 'S', 'RS', 'FPRST', 'T', 'D', 'O', 'RO', 'AF', 'DFA', 'Zx',
         'RODFAx', 'ab', 'F']
SEQS = ['unseen', 'flagged', 'replied', 'cur', 'mine']
LABELS = ['unseen', 'deleted', 'filed', 'answered', 'forwarded', 'edited',
          'resent', 'foo', 'bar']
DATES = ['0', '86400.5', '1000000000.25', '1234567890', '999999999.5']
FROMS = ['alice@example.com', 'MAILER-DAEMON', 'bob Sat Jan  3 01:05:34 1996',
         'x Thu Feb 29 12:00:00 2000', 'x Fri Feb 30 12:00:00 2001',
         'x mon jan  1 00:00:61 2001', 'x Mon Jan 1 0:0:0 2001',
         'x Monday Jan  1 00:00:00 2001', 'nodate', 'x Mon Jan 01 24:00:00 2001',
         'x Tue Dec 31 23:59:59 1999 extra']
FROMTIMES = ['-', '0', '951825600', '1234567890']
SUBDIRS = ['new', 'cur', 'tmp']
INFOS = ['', '2,S', '2,FR', '1,xyz', 'junk']
CLASSES = {'P': mailbox.Message, 'D': mailbox.MaildirMessage,
           'X': mailbox.mboxMessage, 'F': mailbox.MMDFMessage,
           'H': mailbox.MHMessage, 'Y': mailbox.BabylMessage}
CLSNAME = {v: k for k, v in CLASSES.items()}

NOW_RE = re.compile(r'(MAILER-DAEMON|From nobody) '
                    r'(\w{3} \w{3} [ \d]\d \d\d:\d\d:\d\d (\d{4}))')


def b2s(b):
    return b.decode('latin-1')


def s2s(s):
    """A str that may hold surrogate escapes, as one char per byte."""
    return s.encode('utf-8', 'surrogateescape').decode('latin-1')


def flatten(m, mangle=False, unixfrom=False):
    buf = io.BytesIO()
    email.generator.BytesGenerator(buf, mangle, 0).flatten(m, unixfrom)
    return buf.getvalue()


def tree(m):
    """the payload; a list as the headers and the payload of each part"""
    pl = m._payload
    if not isinstance(pl, list):
        return '~' if pl is None else s2s(pl)
    return '[%s]' % '\x05'.join(
        '\x03'.join(s2s(k) + '\x04' + s2s(v) for k, v in p._headers)
        + '\x06' + tree(p) for p in pl)


class Session:
    def __init__(self, d):
        self.d = d
        self.msgs = {}
        self.boxes = {}
        self.tokens = {}     # maildir uniq -> token
        self.ntok = 0

    # ------------------------------------------------------- formatting
    def norm(self, s):
        s = s.replace(self.d, '<D>')

        def sub(mo):
            if int(mo.group(3)) >= 2025:
                return mo.group(1) + ' <now>'
            return mo.group(0)
        s = NOW_RE.sub(sub, s)
        for uniq, tok in self.tokens.items():
            s = s.replace(uniq, tok)
        return s

    def err(self, e):
        return 'E:%s:%s' % (type(e).__name__, str(e))

    def tok(self, key):
        if isinstance(key, str):
            if key not in self.tokens:
                self.tokens[key] = 'K%d' % self.ntok
                self.ntok += 1
            return self.tokens[key]
        return str(key)

    def key(self, slot, tok):
        box = self.boxes[slot]
        if isinstance(box, mailbox.Maildir):
            for uniq, t in self.tokens.items():
                if t == tok:
                    return uniq
            return tok
        return int(tok)

    def show(self, m):
        out = [CLSNAME.get(type(m), '?')]
        uf = m.get_unixfrom()
        out.append('uf=' + ('~' if uf is None else s2s(uf)))
        out.append('h=' + '\x03'.join(
            s2s(k) + '\x04' + (v.encode(maxlinelen=0) if isinstance(
                v, email.header.Header) else s2s(v))
            for k, v in m._headers))
        out.append('p=' + tree(m))
        if isinstance(m, mailbox.MaildirMessage):
            dt = m.get_date()
            out.append('sub=%s info=%s flags=%s date=%s' % (
                m.get_subdir(), m.get_info(), m.get_flags(),
                '<now>' if dt >= 1.7e9 else '%.3f' % dt))
        elif isinstance(m, mailbox._mboxMMDFMessage):
            out.append('from=%s flags=%s' % (s2s(m.get_from()),
                                             s2s(m.get_flags())))
        elif isinstance(m, mailbox.MHMessage):
            out.append('seq=' + ','.join(m.get_sequences()))
        elif isinstance(m, mailbox.BabylMessage):
            out.append('lab=' + ','.join(
                ('b:' + b2s(x)) if isinstance(x, bytes) else ('s:' + x)
                for x in m.get_labels()))
            out.append('vis=' + b2s(flatten(m._visible)))
        try:
            out.append('fl=' + b2s(flatten(m)))
        except Exception as e:
            out.append('fl=E:' + type(e).__name__)
        return '|'.join(out)

    def src(self, tok):
        kind, n = tok[0], tok[1:]
        if kind == 'm':
            return self.msgs[n]
        if kind == 'c':
            return CORPUS[int(n)]
        if kind == 't':
            return CORPUS[int(n)].decode('latin-1')
        if kind == 's':
            return io.BytesIO(CORPUS[int(n)])
        raise AssertionError(tok)

    def dump_box(self, slot):
        box = self.boxes[slot]
        path = box._path
        if isinstance(box, mailbox.Maildir):
            parts = []
            for sub in ('cur', 'new', 'tmp'):
                p = os.path.join(path, sub)
                ents = []
                for n in os.listdir(p):
                    with open(os.path.join(p, n), 'rb') as f:
                        ents.append((self.norm(n), b2s(f.read())))
                ents.sort()
                parts.append(sub + ':' + '\x03'.join(
                    a + '\x04' + b for a, b in ents))
            extra = sorted(n for n in os.listdir(path)
                           if n not in ('cur', 'new', 'tmp'))
            parts.append('top:' + ','.join(extra))
            return '|'.join(parts)
        if isinstance(box, mailbox.MH):
            ents = []
            for n in sorted(os.listdir(path)):
                p = os.path.join(path, n)
                if os.path.isdir(p):
                    ents.append(n + '/')
                else:
                    with open(p, 'rb') as f:
                        ents.append(n + '\x04' + b2s(f.read()))
            return '\x03'.join(ents)
        with open(path, 'rb') as f:
            data = b2s(f.read())
        if isinstance(box, mailbox.Babyl):
            data = re.sub(r'(?m)^Labels:(.*)$',
                          lambda mo: 'Labels:' + ','.join(
                              sorted(mo.group(1).split(','))), data, count=1)
        locks = sorted(n for n in os.listdir(os.path.dirname(path))
                       if n.endswith('.lock'))
        return data + '|locks=' + ','.join(locks)

    def ls(self, rel):
        p = os.path.join(self.d, rel)
        out = []
        for n in sorted(os.listdir(p)):
            out.append(n + ('/' if os.path.isdir(os.path.join(p, n)) else ''))
        return ','.join(out)

    # -------------------------------------------------------------- ops
    def run(self, op):
        try:
            r = self.run1(op)
        except Exception as e:
            r = self.err(e)
        return self.norm(r)

    def run1(self, op):
        c = op[0]
        a = op[1:]
        if c == 'new':
            self.msgs[a[0]] = CLASSES[a[1]]()
            return 'ok'
        if c == 'parse':
            self.msgs[a[0]] = CLASSES[a[1]](CORPUS[int(a[2])])
            return 'ok'
        if c == 'conv':
            self.msgs[a[0]] = CLASSES[a[1]](self.msgs[a[2]])
            return 'ok'
        if c in ('hadd', 'hdel', 'hrep', 'hget', 'pay', 'ufrom', 'sub',
                 'info', 'flags', 'aflag', 'rflag', 'date', 'from',
                 'seqs', 'aseq', 'rseq', 'labels', 'alab', 'rlab', 'vis',
                 'visb', 'uvis', 'show', 'flat', 'gfl', 'gseqm', 'glabm',
                 'gvis', 'has', 'str', 'decp', 'setp', 'att'):
            return self.msgop(c, self.msgs[a[0]], a[1:])
        if c == 'open':
            slot, fmt, rel, create = a
            cls = {'mbox': mailbox.mbox, 'mmdf': mailbox.MMDF,
                   'babyl': mailbox.Babyl, 'mh': mailbox.MH,
                   'maildir': mailbox.Maildir}[fmt]
            self.boxes[slot] = cls(os.path.join(self.d, rel),
                                   create=create == '1')
            return 'ok'
        if c == 'wraw':
            with open(os.path.join(self.d, a[0]), 'wb') as f:
                f.write(RAW[int(a[1])])
            return 'ok'
        if c == 'mkd':
            os.makedirs(os.path.join(self.d, a[0]))
            return 'ok'
        if c == 'rmf':
            os.remove(os.path.join(self.d, a[0]))
            return 'ok'
        if c == 'ls':
            return self.ls(a[0])
        box = self.boxes[a[0]]
        if c == 'add':
            return self.tok(box.add(self.src(a[1])))
        if c == 'set':
            box[self.key(a[0], a[1])] = self.src(a[2])
            return 'ok'
        if c == 'rm':
            box.remove(self.key(a[0], a[1]))
            return 'ok'
        if c == 'del':
            del box[self.key(a[0], a[1])]
            return 'ok'
        if c == 'disc':
            box.discard(self.key(a[0], a[1]))
            return 'ok'
        if c == 'get':
            return self.show(box.get_message(self.key(a[0], a[1])))
        if c == 'item':
            return self.show(box[self.key(a[0], a[1])])
        if c == 'getd':
            m = box.get(self.key(a[0], a[1]))
            return '~' if m is None else self.show(m)
        if c == 'getb':
            if len(a) > 2:
                return b2s(box.get_bytes(self.key(a[0], a[1]), True))
            return b2s(box.get_bytes(self.key(a[0], a[1])))
        if c == 'gets':
            if len(a) > 2:
                return s2s(box.get_string(self.key(a[0], a[1]), True))
            return s2s(box.get_string(self.key(a[0], a[1])))
        if c == 'getf':
            if len(a) > 2:
                f = box.get_file(self.key(a[0], a[1]), True)
            else:
                f = box.get_file(self.key(a[0], a[1]))
            try:
                return b2s(f.read())
            finally:
                f.close()
        if c == 'keys':
            ks = [self.tok(k) for k in box.keys()]
            if isinstance(box, mailbox.Maildir):
                ks.sort(key=lambda t: int(t[1:]))
            return ','.join(ks)
        if c == 'len':
            return str(len(box))
        if c == 'in':
            return str(self.key(a[0], a[1]) in box)
        if c == 'flush':
            box.flush()
            return 'ok'
        if c == 'close':
            box.close()
            return 'ok'
        if c == 'lock':
            box.lock()
            return 'ok'
        if c == 'unlock':
            box.unlock()
            return 'ok'
        if c == 'dump':
            return self.dump_box(a[0])
        if c == 'clear':
            box.clear()
            return 'ok'
        if c == 'pop':
            m = box.pop(self.key(a[0], a[1]))
            return '~' if m is None else self.show(m)
        if c == 'popitem':
            k, m = box.popitem()
            return self.tok(k) + '=' + self.show(m)
        if c == 'values':
            items = [(self.tok(k), self.show(m)) for k, m in box.iteritems()]
            if isinstance(box, mailbox.Maildir):
                items.sort(key=lambda t: int(t[0][1:]))
            return '\x03'.join(k + '=' + v for k, v in items)
        if c == 'upd':
            pairs = []
            for i in range(1, len(a), 2):
                pairs.append((self.key(a[0], a[i]), self.src(a[i + 1])))
            box.update(pairs)
            return 'ok'
        if c == 'gseq':
            return '\x03'.join('%s=%s' % (k, ','.join(map(str, v)))
                               for k, v in box.get_sequences().items())
        if c == 'sseq':
            d = {}
            for spec in a[1:]:
                name, _, ks = spec.partition('=')
                d[name] = [int(x) for x in ks.split(',') if x]
            box.set_sequences(d)
            return 'ok'
        if c == 'pack':
            box.pack()
            return 'ok'
        if c == 'lsf':
            return ','.join(sorted(box.list_folders()))
        if c == 'addf':
            self.boxes[a[1]] = box.add_folder(a[2])
            return 'ok'
        if c == 'getfo':
            self.boxes[a[1]] = box.get_folder(a[2])
            return 'ok'
        if c == 'rmfo':
            box.remove_folder(a[1])
            return 'ok'
        if c == 'glab':
            return ','.join(sorted(
                ('b:' + b2s(x)) if isinstance(x, bytes) else ('s:' + x)
                for x in box.get_labels()))
        if c == 'clean':
            box.clean()
            return 'ok'
        raise AssertionError(op)

    def eight_bit(self, op):
        try:
            box = self.boxes[op[1]]
            k = self.key(op[1], op[2])
            if len(op) > 3:
                b = box.get_bytes(k, True)
            else:
                b = box.get_bytes(k)
        except Exception:
            return False
        return any(x > 127 for x in b)

    def msgop(self, c, m, a):
        if c == 'hadd':
            m[a[0]] = a[1]
        elif c == 'hdel':
            del m[a[0]]
        elif c == 'hrep':
            m.replace_header(a[0], a[1])
        elif c == 'hget':
            vals = [s2s(v) for k, v in m._headers
                    if k.lower() == a[0].lower()]
            return '\x03'.join(vals) if vals else '~'
        elif c == 'has':
            return str(a[0] in m)
        elif c == 'pay':
            m.set_payload(a[0])
        elif c == 'ufrom':
            m.set_unixfrom(None if a[0] == '~' else a[0])
        elif c == 'sub':
            m.set_subdir(a[0])
        elif c == 'info':
            m.set_info(a[0])
        elif c == 'flags':
            m.set_flags(a[0])
        elif c == 'aflag':
            m.add_flag(a[0])
        elif c == 'rflag':
            m.remove_flag(a[0])
        elif c == 'date':
            m.set_date(a[0])
        elif c == 'from':
            if a[1] == '-':
                m.set_from(a[0])
            else:
                import time
                m.set_from(a[0], time.gmtime(int(a[1])))
        elif c == 'seqs':
            m.set_sequences([x for x in a[0].split(',') if x])
        elif c == 'aseq':
            m.add_sequence(a[0])
        elif c == 'rseq':
            m.remove_sequence(a[0])
        elif c == 'labels':
            m.set_labels([x for x in a[0].split(',') if x])
        elif c == 'alab':
            m.add_label(a[0])
        elif c == 'rlab':
            m.remove_label(a[0])
        elif c == 'vis':
            m.set_visible(self.msgs[a[0]])
        elif c == 'visb':
            m.set_visible(CORPUS[int(a[0])])
        elif c == 'uvis':
            m.update_visible()
        elif c == 'show':
            return self.show(m)
        elif c == 'flat':
            return b2s(flatten(m, a[0] == '1', a[1] == '1'))
        elif c == 'gfl':
            return s2s(m.get_flags())
        elif c == 'gseqm':
            return ','.join(m.get_sequences())
        elif c == 'glabm':
            return ','.join(('b:' + b2s(x)) if isinstance(x, bytes)
                            else ('s:' + x) for x in m.get_labels())
        elif c == 'gvis':
            return self.show(m.get_visible())
        elif c == 'str':
            return s2s(m.as_string(a[0] == '1'))
        elif c == 'decp':
            return '\x03'.join(
                '%s=%s' % (p.get_content_type(), '~' if p.is_multipart()
                           else b2s(p.get_payload(decode=True) or b''))
                for p in m.walk())
        elif c == 'setp':
            m.get_payload(int(a[0])).set_payload(a[1])
        elif c == 'att':
            m.attach(email.message_from_bytes(CORPUS[int(a[0])]))
        return 'ok'


# ------------------------------------------------------- script builder

ASCII_CORPUS = [i for i, b in enumerate(CORPUS) if all(x < 128 for x in b)]


class Builder:
    def __init__(self, rng):
        self.rng = rng
        self.ops = []
        self.nmsg = 0
        self.keys = {}       # slot -> list of key tokens (maybe stale)
        self.nk = 0          # maildir tokens handed out
        self.cls = {}        # message var -> class letter

    def r(self, seq):
        return self.rng.choice(seq)

    def msgvar(self):
        return str(self.rng.randrange(max(1, self.nmsg)))

    def conv(self, cls=None):
        v = str(self.nmsg)
        cls = cls or self.r('PDXFHY')
        self.ops.append(['conv', v, cls, self.msgvar()])
        self.cls[v] = cls
        self.nmsg += 1
        return v

    def getter(self, v):
        cls = self.cls[v]
        g = {'D': 'gfl', 'X': 'gfl', 'F': 'gfl', 'H': 'gseqm',
             'Y': self.r(['glabm', 'gvis'])}.get(cls, 'show')
        self.ops.append([g, v])

    def make_msg(self, cls=None):
        rng = self.rng
        v = str(self.nmsg)
        self.nmsg += 1
        cls = cls or self.r('PDXFHY')
        self.cls[v] = cls
        k = rng.random()
        if k < 0.15:
            self.ops.append(['new', v, cls])
        elif k < 0.75 or self.nmsg == 1:
            self.ops.append(['parse', v, cls,
                             str(rng.randrange(len(CORPUS)))])
        else:
            self.ops.append(['conv', v, cls,
                             str(rng.randrange(self.nmsg - 1))])
        for _ in range(rng.randrange(4)):
            self.msg_mod(v, cls)
        return v

    def msg_mod(self, v, cls):
        rng = self.rng
        k = rng.random()
        if k < 0.25:
            self.ops.append(['hadd', v, self.r(HNAMES), self.r(HVALUES)])
        elif k < 0.3:
            self.ops.append(['hdel', v, self.r(HNAMES)])
        elif k < 0.35:
            self.ops.append(['hrep', v, self.r(HNAMES), self.r(HVALUES)])
        elif k < 0.4:
            self.ops.append(['pay', v, self.r(PAYLOADS)])
        elif k < 0.43:
            self.ops.append(['ufrom', v, self.r(['~', 'From x@y Mon Jan  1 '
                                                 '00:00:00 2001'])])
        elif cls == 'D':
            c = self.r(['sub', 'info', 'flags', 'aflag', 'rflag', 'date'])
            arg = {'sub': SUBDIRS, 'info': INFOS, 'flags': FLAGS,
                   'aflag': FLAGS, 'rflag': FLAGS, 'date': DATES}[c]
            self.ops.append([c, v, self.r(arg)])
        elif cls in 'XF':
            c = self.r(['flags', 'aflag', 'rflag', 'from'])
            if c == 'from':
                self.ops.append(['from', v, self.r(FROMS),
                                 self.r(FROMTIMES)])
            else:
                self.ops.append([c, v, self.r(FLAGS)])
        elif cls == 'H':
            c = self.r(['seqs', 'aseq', 'rseq'])
            if c == 'seqs':
                self.ops.append(['seqs', v, ','.join(
                    rng.sample(SEQS, rng.randrange(3)))])
            else:
                self.ops.append([c, v, self.r(SEQS)])
        elif cls == 'Y':
            c = self.r(['labels', 'alab', 'rlab', 'vis', 'visb', 'uvis'])
            if c == 'labels':
                self.ops.append(['labels', v, ','.join(
                    rng.sample(LABELS, rng.randrange(4)))])
            elif c == 'vis':
                self.ops.append(['vis', v, str(rng.randrange(self.nmsg))])
            elif c == 'visb':
                self.ops.append(['visb', v, str(rng.randrange(len(CORPUS)))])
            elif c == 'uvis':
                self.ops.append(['uvis', v])
            else:
                self.ops.append([c, v, self.r(LABELS)])
        else:
            self.ops.append(['hadd', v, self.r(HNAMES), self.r(HVALUES)])

    def src(self, ascii_only=False):
        rng = self.rng
        k = rng.random()
        if k < 0.45 and self.nmsg:
            return 'm' + str(rng.randrange(self.nmsg))
        pool = ASCII_CORPUS if ascii_only else range(len(CORPUS))
        n = str(self.r(list(pool)))
        if k < 0.75:
            return 'c' + n
        if k < 0.88:
            return 't' + n
        return 's' + n

    def keytok(self, slot, fmt):
        ks = self.keys.get(slot, [])
        if ks and self.rng.random() < 0.85:
            return self.r(ks)
        if fmt == 'maildir':
            return self.r(['K99', 'nosuch'])
        return str(self.rng.randrange(0, 12))

    def add_key(self, slot, fmt, nadded):
        if fmt == 'maildir':
            t = 'K%d' % self.nk
            self.nk += 1
        else:
            t = str(nadded + 1 if fmt == 'mh' else nadded)
        self.keys.setdefault(slot, []).append(t)


def build_case(rng, fmt):
    b = Builder(rng)
    ops = b.ops
    rel = {'mbox': 'box.mbox', 'mmdf': 'box.mmdf', 'babyl': 'box.babyl',
           'mh': 'mh', 'maildir': 'md'}[fmt]
    # optional pre-seeded content
    nadded = 0
    if fmt in ('mbox', 'mmdf', 'babyl') and rng.random() < 0.25:
        raw = {'mbox': [0, 1], 'mmdf': [2], 'babyl': [3, 10]}[fmt]
        ops.append(['wraw', rel, str(rng.choice(raw))])
        b.keys['b0'] = ['0', '1']
        nadded = 2
    if fmt == 'mh' and rng.random() < 0.3:
        ops.append(['mkd', 'mh'])
        ops.append(['wraw', 'mh/.mh_sequences', str(rng.randrange(4, 10))])
        for n in rng.sample(['1', '2', '3', '5', '7'], rng.randrange(1, 4)):
            ops.append(['wraw', 'mh/' + n, '11'])
    if rng.random() < 0.05:
        ops.append(['open', 'b0', fmt, rel, '0'])
    ops.append(['open', 'b0', fmt, rel, '1'])
    if fmt == 'mh' and ops[0][0] == 'mkd':
        b.keys.setdefault('b0', []).extend(['1', '2', '3', '5'])
    for _ in range(rng.randrange(1, 4)):
        b.make_msg()
    nops = rng.randrange(6, 26)
    for _ in range(nops):
        k = rng.random()
        if k < 0.25:
            ops.append(['add', 'b0', b.src()])
            b.add_key('b0', fmt, nadded)
            nadded += 1
        elif k < 0.3:
            b.make_msg()
        elif k < 0.36 and b.nmsg:
            v = b.msgvar()
            b.msg_mod(v, b.cls[v])
        elif k < 0.42:
            ops.append(['get', 'b0', b.keytok('b0', fmt)])
        elif k < 0.46:
            ops.append(['getb', 'b0', b.keytok('b0', fmt)] +
                       (['1'] if fmt in ('mbox', 'mmdf') and
                        rng.random() < 0.5 else []))
        elif k < 0.49:
            ops.append(['getf', 'b0', b.keytok('b0', fmt)] +
                       (['1'] if fmt in ('mbox', 'mmdf') and
                        rng.random() < 0.5 else []))
        elif k < 0.52:
            ops.append(['set', 'b0', b.keytok('b0', fmt), b.src()])
        elif k < 0.56:
            ops.append([rng.choice(['rm', 'disc', 'del']), 'b0',
                        b.keytok('b0', fmt)])
        elif k < 0.6:
            ops.append([rng.choice(['keys', 'len']), 'b0'])
        elif k < 0.63:
            ops.append(['in', 'b0', b.keytok('b0', fmt)])
        elif k < 0.68:
            ops.append(['flush', 'b0'])
        elif k < 0.72:
            ops.append(['dump', 'b0'])
        elif k < 0.74:
            ops.append([rng.choice(['lock', 'unlock']), 'b0'])
        elif k < 0.76:
            ops.append(['pop', 'b0', b.keytok('b0', fmt)])
        elif k < 0.77 and fmt != 'maildir':
            # Maildir's popitem takes the first key in directory order
            ops.append(['popitem', 'b0'])
        elif k < 0.79:
            ops.append(['values', 'b0'])
        elif k < 0.80:
            ops.append(['getd', 'b0', b.keytok('b0', fmt)])
        elif k < 0.81:
            ops.append(['item', 'b0', b.keytok('b0', fmt)])
        elif k < 0.82 and b.nmsg:
            ops.append(['upd', 'b0', b.keytok('b0', fmt), b.src(),
                        b.keytok('b0', fmt), b.src()])
        elif k < 0.85 and b.nmsg:
            v = b.msgvar()
            if rng.random() < 0.5:
                ops.append(['show', v])
            else:
                b.getter(v)
        elif k < 0.86 and b.nmsg:
            ops.append(['flat', b.msgvar(), rng.choice('01'),
                        rng.choice('01')])
        elif k < 0.87 and b.nmsg:
            ops.append(['hget', b.msgvar(), b.r(HNAMES)])
        elif k < 0.88 and b.nmsg:
            ops.append(['has', b.msgvar(), b.r(HNAMES)])
        elif k < 0.9 and b.nmsg:
            b.conv()
        elif k < 0.93:
            # ASCII-only get_string (CPython's str generator sanitizes 8-bit)
            ops.append(['gets', 'b0', b.keytok('b0', fmt)] +
                       (['1'] if fmt in ('mbox', 'mmdf') and
                        rng.random() < 0.5 else []))
        elif k < 0.95:
            ops.append(['close', 'b0'])
            ops.append(['open', 'b0', fmt, rel, '1'])
        else:
            if fmt == 'mh':
                c = rng.choice(['gseq', 'sseq', 'pack', 'lsf', 'addf',
                                'getfo', 'rmfo', 'ls'])
            elif fmt == 'maildir':
                c = rng.choice(['lsf', 'addf', 'getfo', 'rmfo', 'clean',
                                'ls'])
            elif fmt == 'babyl':
                c = rng.choice(['glab', 'clear'])
            else:
                c = rng.choice(['clear', 'ls'])
            if c == 'sseq':
                specs = []
                for s in rng.sample(SEQS, rng.randrange(1, 3)):
                    specs.append(s + '=' + ','.join(
                        rng.sample(['1', '2', '3', '4', '5', '6', '8'],
                                   rng.randrange(0, 5))))
                ops.append(['sseq', 'b0'] + specs)
            elif c in ('addf', 'getfo'):
                ops.append([c, 'b0', 'b1', rng.choice(['sub', 'other'])])
                if rng.random() < 0.6:
                    ops.append(['add', 'b1', b.src()])
                    ops.append(['keys', 'b1'] if fmt == 'mh' else
                               ['len', 'b1'])
                    if fmt == 'maildir':
                        b.nk += 1
            elif c == 'rmfo':
                ops.append(['rmfo', 'b0', rng.choice(['sub', 'other'])])
            elif c == 'ls':
                ops.append(['ls', rel if fmt in ('mh', 'maildir') else '.'])
            else:
                ops.append([c, 'b0'])
    ops.append(['dump', 'b0'])
    ops.append(['close', 'b0'])
    return ops


def build_msg_case(rng):
    """Message-class only scripts: conversions, flags, headers, flatten."""
    b = Builder(rng)
    for _ in range(rng.randrange(2, 6)):
        b.make_msg()
    for _ in range(rng.randrange(5, 20)):
        k = rng.random()
        v = b.msgvar()
        if k < 0.35:
            b.conv()
        elif k < 0.6:
            b.msg_mod(v, b.cls[v])
        elif k < 0.85:
            b.ops.append(['show', v])
        elif k < 0.9:
            b.ops.append(['flat', v, rng.choice('01'), rng.choice('01')])
        else:
            b.getter(v)
    for i in range(b.nmsg):
        b.ops.append(['show', str(i)])
    return b.ops


def build_parts_case(rng, fmt):
    """build_case or build_msg_case, with the ops for parts in between"""
    ops = build_msg_case(rng) if fmt is None else build_case(rng, fmt)
    res = []
    known = []
    for op in ops:
        res.append(op)
        if op[0] in ('new', 'parse', 'conv'):
            known.append(op[1])
        if not known or rng.random() < 0.6:
            continue
        v = rng.choice(known)
        k = rng.random()
        if k < 0.35:
            res.append(['str', v, rng.choice('01')])
        elif k < 0.6:
            res.append(['decp', v])
        elif k < 0.8:
            res.append(['setp', v, rng.choice(['0', '1', '-1']),
                        rng.choice(TEXTS)])
        elif k < 0.9:
            # a boundary, as the one that is made without is random
            v = 'a' + v
            res.append(['new', v, 'P'])
            res.append(['hadd', v, 'Content-Type',
                        'multipart/mixed; boundary="A B"'])
            for _ in range(rng.randrange(1, 4)):
                res.append(['att', v, str(rng.randrange(len(CORPUS)))])
            res.append(['show', v])
        else:
            res.append(['att', v, str(rng.randrange(len(CORPUS)))])
    return res


def parts_main():
    global CORPUS, ASCII_CORPUS
    CORPUS = PARTS_CORPUS
    ASCII_CORPUS = [i for i, b in enumerate(CORPUS) if b.isascii()]
    rng = random.Random(SEED + 1)
    os.makedirs(SCRATCH)
    fmts = ['mbox', 'mmdf', 'babyl', 'mh', 'maildir', None]
    cases = []
    while len(cases) < N_PARTS_CASES:
        ops = build_parts_case(rng, fmts[len(cases) % 6])
        d = os.path.join(SCRATCH, 'p%d' % len(cases))
        os.makedirs(d)
        s = Session(d)
        cases.append((ops, [s.run(op) for op in ops]))
        for box in s.boxes.values():
            try:
                box.close()
            except Exception:
                pass
    shutil.rmtree(SCRATCH, ignore_errors=True)
    write(OUT_PARTS, 'MbParts', cases)


def main():
    rng = random.Random(SEED)
    shutil.rmtree(SCRATCH, ignore_errors=True)
    os.makedirs(SCRATCH)
    fmts = ['mbox', 'mmdf', 'babyl', 'mh', 'maildir']
    cases = []
    n = 0
    while len(cases) < N_CASES:
        n += 1
        if n % 7 == 0:
            ops = build_msg_case(rng)
        else:
            ops = build_case(rng, fmts[n % 5])
        d = os.path.join(SCRATCH, 'c%d' % n)
        os.makedirs(d)
        s = Session(d)
        res = []
        kept = []
        for op in ops:
            if op[0] == 'gets' and s.eight_bit(op):
                # CPython's str generator re-encodes 8-bit content
                # (see the unit header); the bytes are checked by getb
                continue
            r = s.run(op)
            kept.append(op)
            res.append(r)
        for box in s.boxes.values():
            try:
                box.close()
            except Exception:
                pass
        cases.append((kept, res))
    shutil.rmtree(SCRATCH, ignore_errors=True)
    write(OUT, 'Mb', cases)
    parts_main()


def write(name, pre, cases):
    with open(name, 'w', encoding='latin-1', newline='\n') as f:
        f.write('{ Generated by src/mailbox_goldens.py from CPython %s '
                'mailbox. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  %sCorpusCount = %d;\n' % (pre, len(CORPUS)))
        f.write('  %sCorpus: array[0..%d] of string = (\n' %
                (pre, len(CORPUS) - 1))
        f.write(',\n'.join('    ' + lit(b2s(c)) for c in CORPUS) + ');\n')
        if pre == 'Mb':
            f.write('  MbRaw: array[0..%d] of string = (\n' % (len(RAW) - 1))
            f.write(',\n'.join('    ' + lit(b2s(c)) for c in RAW) + ');\n')
        f.write('  %sGoldenCount = %d;\n' % (pre, len(cases)))
        f.write('  %sGoldenOps: array[0..%d] of string = (\n' %
                (pre, len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  %sGoldenExpected: array[0..%d] of string = (\n' %
                (pre, len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in cases) + ');\n')
    nres = sum(len(c[1]) for c in cases)
    nerr = sum(r.startswith('E:') for c in cases for r in c[1])
    print(len(cases), 'cases', nres, 'results', nerr, 'error results')
    from collections import Counter
    print(Counter(r.split(':')[1] for c in cases for r in c[1]
                  if r.startswith('E:')).most_common())


def lit(s):
    b = s.encode('latin-1')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
            if 32 <= ch < 127:
                if not inq:
                    out.append("'")
                    inq = True
                out.append("''" if ch == 39 else chr(ch))
            else:
                if inq:
                    out.append("'")
                    inq = False
                out.append('#%d' % ch)
        if inq:
            out.append("'")
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


if __name__ == '__main__':
    main()
