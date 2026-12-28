"""Reference data for units/fpc/WebSockets from websockets 17.4.

    python3 src/websockets_goldens.py [seed]

writes units/fpc/WebSockets/websockets_goldens.inc. With a seed other than
the default the random part is another one, which is good for an extra test.

A row has fields with tabs between them. The first is the kind, the last is
what Python gives.
"""

import base64
import email.utils
import itertools
import logging
import os
import random
import re
import secrets
import sys
import zlib
from pathlib import Path

for name in list(os.environ):
    if name.startswith("WEBSOCKETS_") or name.lower().endswith("_proxy"):
        del os.environ[name]

from websockets import client, exceptions, frames, headers, http11, proxy
from websockets import server, uri, utils
from websockets.datastructures import Headers
from websockets.extensions import permessage_deflate as pmd
from websockets.protocol import State
from websockets.streams import StreamReader
from websockets.sync import messages

from pascal_literals import pas

SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 17
OUT = Path(__file__).parent.parent / (
    "units/fpc/WebSockets/websockets_goldens.inc")

rnd = random.Random(SEED)
rows = []

email.utils.formatdate = lambda *a, **k: "X"

counter = [0]


def token_bytes(n):
    counter[0] += 1
    return bytes((counter[0] * 37 + i * 101 + 5) & 255 for i in range(n))


secrets.token_bytes = token_bytes


def esc(s):
    return (s.replace("\\", "\\\\").replace("\n", "\\n")
            .replace("\t", "\\t").replace("\r", "\\r"))


def add(kind, *fields):
    rows.append("\t".join([kind] + [esc(str(f)) for f in fields]))


def error(exc):
    text = "%s: %s" % (type(exc).__name__, exc)
    if isinstance(exc, exceptions.WebSocketException) and exc.__cause__:
        text += " <- %s: %s" % (type(exc.__cause__).__name__, exc.__cause__)
    return text


def attempt(func, *args):
    try:
        return func(*args)
    except Exception as exc:
        return error(exc)


def params(p):
    return ",".join(k if v is None else k + "=" + v for k, v in p)


def show_headers(h):
    return ";".join("%s=%s" % x for x in h.raw_items())


def show_request(r):
    return "%s %s %s [%s]" % (r.method, r.path, r.protocol,
                              show_headers(r.headers))


def show_response(r):
    return "%d %s [%s] %s" % (r.status_code, r.reason_phrase,
                              show_headers(r.headers), r.body.hex())


# ---- the headers -------------------------------------------------------

LISTS = [
    "", " ", ",", "Upgrade", "keep-alive, Upgrade", "Upgrade,", ",, a ,,b,",
    "a b", "a,b c", "websocket", "h2c/1, websocket", "websocket/13", "a/",
    "/a", "foo; bar", "foo", "foo;", "foo; bar=", "foo; bar=1; baz",
    'foo; bar="1"', 'foo; bar="a b"', 'foo; bar="a\\b"', 'foo; bar="',
    "foo; bar=1, qux; q", "permessage-deflate; client_max_window_bits",
    "permessage-deflate; server_max_window_bits=10, x-webkit-deflate-frame",
    "a\tb", "a ;\tb = c , d", 'a; b=""', 'a; b="\\""', "é", "a, é", "a; é=1",
    "a;b;c;d=1", "a;;b", "a,;b", "Basic Zm9vOmJhcg==", "Basic", "Basic ",
    "basic Zm9vOmJhcg==", "Digest x", "Basic Zm9v", "Basic Zm9vOmJhcg== x",
    "Basic ????", "Basic YTpiOmM=", "Basic OmI=", "Basic YTo=", "Basic /w==",
    "Basic YTpi", "Basic YTpiCg", "Basic " + base64.b64encode(
        "ü:ö€".encode()).decode(), "Basic Zm9vOmJhcg", "Basic Zm9vOmJhcg=",
    "Bearer abc", "Basic Zm9v\tOg==",
]


def random_list():
    pieces = ["a", "bc", "websocket", "Upgrade", "x-1", " ", " ", "\t", ",",
              ",", ";", ";", "=", '"', "\\", "/", "10", "é", "!#$", "(", "0",
              '"x y"', "Basic "]
    return "".join(rnd.choice(pieces) for _ in range(rnd.randrange(1, 9)))


def show_extensions(text):
    found = headers.parse_extension(text)
    return "|".join("%s{%s}" % (n, params(p)) for n, p in found) + \
        " = " + headers.build_extension(found)


for text in LISTS + [random_list() for _ in range(100)]:
    add("connection", text,
        attempt(lambda: "|".join(headers.parse_connection(text))))
    add("upgrade", text,
        attempt(lambda: "|".join(headers.parse_upgrade(text))))
    add("extension", text, attempt(show_extensions, text))
    add("subprotocol", text,
        attempt(lambda: "|".join(headers.parse_subprotocol(text))))
    add("authorization", text,
        attempt(lambda: "|".join(headers.parse_authorization_basic(text))))
    add("www", text, attempt(headers.build_www_authenticate_basic, text))
    add("validate", text,
        attempt(lambda: headers.validate_subprotocols([text]) or "ok"))

for user, password in [("a", "b"), ("", ""), ("a:b", "c"), ("ü", "€"),
                       ("hello", "iloveyou"), ("a", "b:c")]:
    add("basic", user, password,
        attempt(headers.build_authorization_basic, user, password))

for host in ["localhost", "1.2.3.4", "::1", "fe80::1%eth0", "xn--bcher-kva",
             "", "a:b", "bücher.example"]:
    for port in [80, 443, 8765]:
        for secure in (False, True):
            for always in (False, True):
                add("host", host, port, int(secure), int(always),
                    attempt(lambda: headers.build_host(
                        host, port, secure, always_include_port=always)))

# ---- Headers -----------------------------------------------------------

NAMES = ["Host", "host", "X-A", "x-a", "Set-Cookie", "é", "Date"]
VALUES = ["a", "b, c", "", "ü", "1"]


def headers_script():
    h = Headers()
    ops = []
    for _ in range(rnd.randrange(1, 14)):
        op = rnd.choice(["set", "set", "set", "insecure", "get", "del", "all",
                         "has", "tryget", "default", "update", "clear"
                         if rnd.random() < 0.2 else "set"])
        name, value = rnd.choice(NAMES), rnd.choice(VALUES)

        def do():
            if op == "set":
                h[name] = value
            elif op == "insecure":
                h.set_insecure(name, value)
            elif op == "get":
                return h[name]
            elif op == "tryget":
                return str(h.get(name))
            elif op == "del":
                del h[name]
            elif op == "all":
                return "|".join(h.get_all(name))
            elif op == "has":
                return str(name in h)
            elif op == "default":
                h.setdefault(name, value)
            elif op == "update":
                h.update({name: value, "New": "1"})
            elif op == "clear":
                h.clear()
            return ""

        result = attempt(do)
        rows.append("\t".join(["headers", op, name, value, esc(
            "%s / %d %s %s %s" % (result, len(h), list(h), h,
                                  attempt(lambda: h.serialize().hex())))]))
    rows.append("headers\trepr\t\t\t" + esc(repr(h)))


for _ in range(20):
    rows.append("headers\tnew\t\t\t")
    headers_script()

# ---- addresses ---------------------------------------------------------

URIS = [
    "ws://localhost/", "wss://localhost/", "ws://localhost", "ws://localhost?q",
    "ws://localhost/path?query", "ws://localhost/path;params",
    "WS://LOCALHOST/PATH?QUERY", "ws://user:pass@localhost/",
    "ws://localhost:8765/a%20b", "wss://a.b.c:99999/", "http://localhost/",
    "https://localhost/", "ws://localhost/path#fragment", "ws://user@localhost/",
    "ws:///path", "", "localhost", "ws://[::1]:80/", "ws://[::1/",
    "ws://höst.example/pä?ü=ö", "ws://üser:pässword@localhost/",
    "ws://user:@localhost/", "ws://:pass@localhost/", "ws://localhost:/",
    "ws://localhost:0/", "ws://localhost:abc/", "wss://EXAMPLE.com:443?a=b",
    "ws://a%41b/", "ws://us%40er:p%3As@h/", "ws://h/%", "ws://h/#", "ws://h?#",
    "ws://bücher.example/", "ws://h/a b", "ws://h/\u20ac",
    "ws://-ä.example/", "ws://" + "ä" * 70 + "/", "ws://1.2.3.4:5/",
    "ws+unix://h/", "ws://h:80:90/", "ws://a@b@c/", "ws://a:b@c:d@e/",
]


def show_uri(text):
    u = uri.parse_uri(text)
    return "|".join(str(x) for x in (
        int(u.secure), u.host, u.port, u.path, u.query, u.username,
        u.password, u.resource_name))


for text in URIS:
    add("uri", text, attempt(show_uri, text))

PROXIES = [
    "http://proxy:8080", "https://proxy:8080", "http://proxy", "https://proxy",
    "socks4://proxy", "socks4a://proxy:1", "socks5://proxy", "socks5h://proxy",
    "http://user:pass@proxy:8080", "http://user@proxy:8080", "ftp://proxy",
    "http://proxy/path", "http://proxy/", "http://proxy/?q", "http://proxy/#f",
    "http://hȍst:8080", "http://üser:pässword@höst:8080", "proxy:8080", "",
    "http://", "socks5://proxy/x", "HTTP://PROXY", "http://proxy:x",
    "http://user:@proxy", "http://[::1]:3128",
]


def show_proxy(text):
    p = proxy.parse_proxy(text)
    return "|".join(str(x) for x in (
        p.scheme, p.host, p.port, p.username, p.password))


for text in PROXIES:
    add("proxy", text, attempt(show_proxy, text))
    for target in ("ws://example.com/x", "wss://example.com/",
                   "ws://[::1]:99/"):
        for agent in ("", "me/1"):
            add("tunnel", text, target, agent, attempt(
                lambda: proxy.prepare_connect_request(
                    proxy.parse_proxy(text), uri.parse_uri(target),
                    agent or None).decode()))


def choose_proxy(text, env):
    saved = dict(os.environ)
    try:
        for item in env.split(" "):
            if item:
                k, v = item.split("=")
                os.environ[k] = v
        return str(proxy.get_proxy(uri.parse_uri(text)))
    finally:
        os.environ.clear()
        os.environ.update(saved)


for env in ["", "http_proxy=http://p:1", "https_proxy=http://p:2",
            "ws_proxy=http://p:3", "wss_proxy=http://p:4",
            "socks_proxy=http://p:5", "socks_proxy=socks5://p:6",
            "http_proxy=http://p:1 https_proxy=http://p:2",
            "http_proxy=http://p:1 https_proxy=http://p:2 ws_proxy=http://w",
            "https_proxy=http://p:2 no_proxy=example.com",
            "https_proxy=http://p:2 no_proxy=*",
            "https_proxy=http://p:2 no_proxy=example.com:80",
            "https_proxy=http://p:2 no_proxy=other,.com"]:
    for text in ("ws://example.com/", "wss://example.com/"):
        add("getproxy", text, env, attempt(choose_proxy, text, env))

# ---- frames ------------------------------------------------------------

SAMPLES = [
    b"", b"a", b"Spam", "café".encode(), "€uro \U0001f600".encode(),
    b"\x00\xff", b"\xe2\x82", b"\x82\xac", b"\xf0\x9f\x98", b"\x98\x80 x",
    b"x" * 74, b"x" * 75, b"x" * 76, b"\x01\x02" * 40, b"ab\r\n\t'\"\\",
    b"x" * 125, b"y" * 126, b"z" * 300, ("ä" * 60).encode(),
    ("a" + "€" * 40).encode(), b"\xff" * 30, b"\x03\xe8", b"\x03\xe8bye",
    b"\x03\xe9" + "ü".encode(), b"\x03\xe8\xff", b"\x03", b"\x00\x01",
    b"\x0b\xb8", b"\x13\x87x", b"\x13\x88", b"\x03\xed", b"\x03\xee",
    b"\x03\xf7", b"\x03\xf4", b"\x03\xf6", b"\xc0\x80", b"\xed\xa0\x80",
    b"\xf4\x90\x80\x80", b"abc\xe2\x28\xa1", b"\xc3",
]


def random_sample():
    n = rnd.choice([0, 1, 2, 3, 5, 9, 30, 80])
    if rnd.random() < 0.5:
        text = "".join(chr(rnd.choice([65, 97, 32, 0xe4, 0x20ac, 0x1f600, 10]))
                       for _ in range(n)).encode()
        a = rnd.randrange(0, 4)
        return text[min(a, len(text)):len(text) - rnd.randrange(0, 3)]
    return bytes(rnd.choice([0, 255, 128, 65, 200, 226, 130])
                 for _ in range(n))


for data in SAMPLES + [random_sample() for _ in range(25)]:
    for clean in range(4):
        add("fragment", data.hex(), clean, frames.is_utf8_fragment(
            data, bool(clean & 1), bool(clean & 2)))
    try:
        data.decode()
        text = "ok"
    except UnicodeDecodeError as exc:
        text = "%s at %d: %s" % (exc.reason, exc.start, exc)
    add("utf8", data.hex(), text)

    def close(data):
        c = frames.Close.parse(data)
        return "%d|%s|%s|%s" % (c.code, c.reason, c, c.serialize().hex())

    add("close", data.hex(), attempt(close, data))
    for opcode in (0, 1, 2, 8, 9, 10):
        fin, rsv = rnd.random() < 0.7, rnd.choice([0, 0, 0, 1, 2, 4])
        f = frames.Frame(frames.Opcode(opcode), data, fin, bool(rsv & 4),
                         bool(rsv & 2), bool(rsv & 1))

        def frame():
            counter[0] = opcode
            return "%s %s" % (f.serialize(mask=False).hex(),
                              f.serialize(mask=True).hex())

        add("frame", opcode, data.hex(), int(fin), rsv, str(f),
            attempt(frame))

for code in [0, 999, 1000, 1001, 1002, 1003, 1004, 1005, 1006, 1007, 1011,
             1012, 1014, 1015, 1016, 2999, 3000, 3456, 4000, 4999, 5000]:
    for reason in ("", "why not"):
        c = frames.Close(code, reason)
        add("mkclose", code, reason, str(c),
            attempt(lambda: c.serialize().hex()))

for n in (1, 124, 125, 126, 127, 65535, 65536):
    counter[0] = n
    f = frames.Frame(frames.Opcode.BINARY, b"\x55" * n)
    data = f.serialize(mask=True)
    add("length", n, len(data), data[:20].hex(), zlib.crc32(data))

for key in ["dGhlIHNhbXBsZSBub25jZQ==", "x3JJHMbDL1EzLkh9GBhXDw==", ""]:
    add("accept", key, utils.accept_key(key))

# ---- HTTP messages -----------------------------------------------------

REQUESTS = [
    "GET /chat HTTP/1.1\r\nHost: a\r\nUpgrade: websocket\r\n\r\n",
    "GET /chat HTTP/1.1\r\n\r\n", "GET /chat\r\n\r\n",
    "OPTIONS * HTTP/1.1\r\n\r\n", "GET /x HTTP/1.0\r\n\r\n",
    "GET /x HTTP/2\r\n\r\n", "POST /x HTTP/1.1\r\nContent-Length: 0\r\n\r\n",
    "GET /x HTTP/1.1\nHost: a\n\n", "", "GET /x HTTP/1.1\r\nHost: a",
    "GET / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n",
    "GET / HTTP/1.1\r\nContent-Length: 5\r\n\r\nabcde",
    "GET / HTTP/1.1\r\nfoo\r\n\r\n", "GET / HTTP/1.1\r\n: x\r\n\r\n",
    "GET / HTTP/1.1\r\na b: x\r\n\r\n", "GET / HTTP/1.1\r\na: b\x01\r\n\r\n",
    "GET / HTTP/1.1\r\na:  b\tc  \r\nA:\r\n\r\n",
    "GET / HTTP/1.1\r\na: \xe9\r\n\r\n", "GET /\xe9 HTTP/1.1\r\n\r\n",
    "GET  / HTTP/1.1\r\n\r\n", "\r\n\r\n", "GET / HTTP/1.1\r\n x: y\r\n\r\n",
    "GET /" + "a" * 8180 + " HTTP/1.1\r\n\r\n", "GET /" + "a" * 9000,
    "GET / HTTP/1.1\r\na: " + "b" * 8190 + "\r\n\r\n",
    "GET / HTTP/1.1\r\n" + "a: b\r\n" * 128 + "\r\n",
    "GET / HTTP/1.1\r\n" + "a: b\r\n" * 129 + "\r\n",
    "get / http/1.1\r\n\r\n", "GET / HTTP/1.1 \r\n\r\n",
]
RESPONSES = [
    "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\n\r\n",
    "HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nHello world",
    "HTTP/1.1 200 OK\r\n\r\nHello", "HTTP/1.1 204 No Content\r\n\r\nx",
    "HTTP/1.1 304 Not Modified\r\n\r\n", "HTTP/1.1 100 Continue\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n"
    "6\r\nHello \r\n5;x=1\r\nworld\r\n0\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n"
    "6\r\nHello \r\n5\r\nworld\r\n0\r\nA: b\r\nC: d\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nxyz\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nabc\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nA\r\n0123456789\r\n0"
    "\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n-1\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n 2 \r\nab\r\n0\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n100001\r\n",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: gzip\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nTransfer-Encoding: gzip, chunked\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: x\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: -1\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: 1048577\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: 99999999999999999999999\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nContent-Length: 2\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: +2\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nabc",
    "HTTP/1.1 200 OK\r\nContent-Type: a\r\nContent-Length: 0\r\n\r\n",
    "HTTP/1.1 200\r\n\r\n", "HTTP/1.1 200 \r\n\r\n", "HTTP/1.0 200 OK\r\n\r\n",
    "HTTP/1.1 OK 200\r\n\r\n", "HTTP/1.1 007 OK\r\n\r\n",
    "HTTP/1.1 1000 OK\r\n\r\n", "HTTP/1.1 99 OK\r\n\r\n",
    "HTTP/1.1 600 OK\r\n\r\n", "HTTP/1.1 599 \x01\r\n\r\n",
    "HTTP/1.1 599 caf\xe9\r\n\r\n", "HTTP/2 200 OK\r\n\r\n", "SIP/7\r\n\r\n",
    "HTTP/1.1 +99 OK\r\n\r\n", "", "HTTP/1.1 200 OK\r\nfoo\r\n\r\n",
    "HTTP/1.1 407 Proxy\r\nContent-Length: 3\r\n\r\nabc",
]


def http(kind, chunks):
    reader = StreamReader()
    if kind == "request":
        gen = http11.Request.parse(reader.read_line)
    else:
        gen = http11.Response.parse(
            reader.read_line, reader.read_exact, reader.read_to_eof,
            proxy=kind == "proxied")
    try:
        next(gen)
        for chunk in chunks:
            reader.feed_data(chunk)
            next(gen)
        reader.feed_eof()
        next(gen)
    except StopIteration as done:
        r = done.value
        text = show_request(r) if kind == "request" else show_response(r)
        return "%s ... %s" % (text, attempt(lambda: r.serialize().hex()))
    return "more"


def portions(data):
    """In parts of 1 to 60 bytes, as the test does it"""
    at, parts = 1, []
    while at <= len(data):
        n = 1 + (at * 7 + len(data)) % 60
        parts.append(data[at - 1:at - 1 + n])
        at += n
    return parts


def cut(data):
    """In parts, sometimes byte by byte"""
    if rnd.random() < 0.3 and len(data) < 200:
        return [data[i:i + 1] for i in range(len(data))]
    parts = []
    while data:
        n = rnd.choice([1, 2, 7, 50, 5000])
        parts.append(data[:n])
        data = data[n:]
    return parts


def mutate(text):
    text = bytearray(text.encode("latin-1"))
    for _ in range(rnd.randrange(1, 3)):
        if text:
            i = rnd.randrange(len(text))
            r = rnd.random()
            if r < 0.4:
                del text[i]
            elif r < 0.7:
                text.insert(i, rnd.choice(b" :\r\n\ta0,"))
            else:
                text[i] = rnd.choice(b" :\r\n\ta0Z\x00\xff")
    return bytes(text)


def http_row(kind, data):
    """A long run of one letter is written as {letter*count}"""
    short = re.sub("([ab])\\1{99,}",
                   lambda m: "{%s*%d}" % (m[1], len(m[0])),
                   data.decode("latin-1"))
    result = attempt(http, kind, portions(data))
    if len(result) > 1500:
        result = "%d %d" % (len(result.encode()), zlib.crc32(result.encode()))
    add("http", kind, short, result)


for text in REQUESTS:
    http_row("request", text.encode("latin-1"))
for text in RESPONSES:
    http_row("response", text.encode("latin-1"))
    http_row("proxied", text.encode("latin-1"))
for _ in range(150):
    text = rnd.choice([t for t in REQUESTS if len(t) < 300])
    http_row("request", mutate(text))
    text = rnd.choice(RESPONSES)
    http_row(rnd.choice(["response", "response", "proxied"]), mutate(text))

# ---- the extension -----------------------------------------------------


def factory(side, spec):
    """'server_no_context_takeover client_... server_max client_max
    require', with 0 for None and -1 for True"""
    s = [int(x) for x in spec.split(" ")]
    bits = [None if x == 0 else True if x == -1 else x for x in s[2:4]]
    if side == "client":
        return pmd.ClientPerMessageDeflateFactory(
            bool(s[0]), bool(s[1]), *bits)
    return pmd.ServerPerMessageDeflateFactory(
        bool(s[0]), bool(s[1]), *bits,
        require_client_max_window_bits=bool(s[4]))


PARAMS = ["server_no_context_takeover", "client_no_context_takeover",
          "server_max_window_bits=10", "server_max_window_bits=8",
          "server_max_window_bits=15", "server_max_window_bits=16",
          "server_max_window_bits", "client_max_window_bits",
          "client_max_window_bits=10", "client_max_window_bits=8",
          "client_max_window_bits=15", "client_max_window_bits=07",
          "server_no_context_takeover=1", "client_no_context_takeover=x",
          "unknown", "unknown=1", "server_max_window_bits=012"]


def negotiate(side, spec, text):
    f = factory(side, spec)
    p = [tuple((x.split("=") + [None])[:2]) for x in text.split(",") if x]
    if side == "client":
        return "%s -> %r" % (params(f.get_request_params()),
                             f.process_response_params(p, []))
    answer, extension = f.process_request_params(p, [])
    return "%s -> %r" % (params(answer), extension)


for number in range(350):
    side = rnd.choice(["client", "server"])
    spec = "%d %d %d %d %d" % (
        rnd.random() < 0.3, rnd.random() < 0.3,
        rnd.choice([0, 0, 8, 9, 10, 12, 15, 16 if number % 9 == 0 else 0]),
        rnd.choice([0, -1 if side == "client" else 0, 8, 9, 10, 12, 15, 16
                    if number % 9 == 0 else 0]),
        rnd.random() < 0.3)
    chosen = rnd.sample(PARAMS, rnd.choice([0, 1, 1, 2, 2, 3]))
    if rnd.random() < 0.7:
        # no name twice
        seen = {}
        for x in chosen:
            seen.setdefault(x.split("=")[0], x)
        chosen = list(seen.values())
    add("deflate", side, spec, ",".join(chosen),
        attempt(negotiate, side, spec, ",".join(chosen)))

# ---- the protocol ------------------------------------------------------


class Keeper(logging.Handler):
    def __init__(self):
        super().__init__()
        self.lines = []

    def emit(self, record):
        text = record.getMessage()
        if record.exc_info:
            text += " !! %s: %s" % (record.exc_info[0].__name__,
                                    record.exc_info[1])
        self.lines.append(record.levelname[0] + " " + text)


keeper = Keeper()
for name in ("client", "server"):
    logger = logging.getLogger("websockets." + name)
    logger.setLevel(logging.DEBUG)
    logger.propagate = False
    logger.addHandler(keeper)

GUID = b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


def limit(text):
    return None if text == "" else int(text)


class Side:
    """One protocol, from the text of its configuration:
    side|state|max size|max fragment|deflate|subprotocols|origin(s)|uri"""

    def __init__(self, text):
        side, state, size, part, deflate, subs, origin, address = \
            text.split("|")
        self.client = side == "client"
        keys = dict(state=State[state], max_size=(limit(size), limit(part)))
        if deflate:
            keys["extensions"] = [factory(side, x)
                                  for x in deflate.split("&")]
        if subs:
            keys["subprotocols"] = subs.split(",")
        if self.client:
            self.p = client.ClientProtocol(
                uri.parse_uri(address), origin=origin or None, **keys)
        else:
            if origin:
                keys["origins"] = [
                    None if x == "None" else
                    re.compile(x[1:]) if x.startswith("~") else x
                    for x in origin.split(" ")]
            self.p = server.ServerProtocol(**keys)
            if subs.startswith("!"):
                self.p.select_subprotocol = lambda offered: \
                    "|".join(offered) or None
        self.request = None

    def do(self, op, arg):
        p = self.p
        if op == "receive":
            for part in arg.split(" "):
                p.receive_data(bytes.fromhex(part))
        elif op == "http":
            p.receive_data(arg.encode("latin-1"))
        elif op == "eof":
            p.receive_eof()
        elif op == "send_eof":
            p.send_eof()
        elif op in ("text", "binary", "cont"):
            fin, data = arg.split(" ", 1)
            func = {"text": p.send_text, "binary": p.send_binary,
                    "cont": p.send_continuation}[op]
            func(bytes.fromhex(data), fin == "1")
        elif op == "ping":
            p.send_ping(bytes.fromhex(arg))
        elif op == "pong":
            p.send_pong(bytes.fromhex(arg))
        elif op == "close":
            if arg == "":
                p.send_close()
            else:
                code, reason = arg.split(" ", 1)
                p.send_close(int(code), reason)
        elif op == "fail":
            code, reason = arg.split(" ", 1)
            p.fail(int(code), reason)
        elif op == "connect":
            r = p.connect()
            if arg:
                name, value = arg.split("=", 1)
                r.headers[name] = value
            p.send_request(r)
            return show_request(r)
        elif op == "accept":
            r = p.accept(self.request)
            if arg:
                name, value = arg.split("=", 1)
                r.headers[name] = value
            p.send_response(r)
            return show_response(r)
        elif op == "reject":
            status, text = arg.split(" ", 1)
            r = p.reject(int(status), text)
            p.send_response(r)
            return show_response(r)
        elif op == "end":
            return "%s|%s|%s|%s|%s|%s|%s|%s" % (
                p.close_code, p.close_reason,
                attempt(lambda: error(p.close_exc)),
                "" if p.parser_exc is None else "%s: %s" % (
                    type(p.parser_exc).__name__, p.parser_exc),
                "" if p.handshake_exc is None else error(p.handshake_exc),
                p.origin, p.extensions, p.subprotocol)
        else:
            raise RuntimeError(op)
        return ""

    def writes(self):
        out = []
        for data in self.p.data_to_send():
            if data == b"":
                out.append("EOF")
            elif data[:5] in (b"GET /", b"HTTP/"):
                out.append(data.decode("latin-1"))
            else:
                out.append(data.hex())
        return out

    def events(self):
        out = []
        for e in self.p.events_received():
            if isinstance(e, frames.Frame):
                out.append("%d:%s:%d%d%d%d" % (
                    e.opcode, bytes(e.data).hex(), e.fin, e.rsv1, e.rsv2,
                    e.rsv3))
            elif isinstance(e, http11.Request):
                self.request = e
                out.append(show_request(e))
            else:
                out.append(show_response(e))
        return out

    def report(self, result):
        parts = [result]
        parts += ["W " + x for x in self.writes()]
        parts += ["E " + x for x in self.events()]
        parts += ["L " + x for x in keeper.lines]
        keeper.lines.clear()
        parts.append("%s %s" % (self.p.state.name, self.p.close_expected()))
        return " ~ ".join(parts)


def script(config, ops):
    counter[0] = 0
    keeper.lines.clear()
    side = Side(config)
    add("protocol", config, side.report(""))
    for op, arg in ops(side) if callable(ops) else ops:
        add("do", op, arg, side.report(attempt(side.do, op, arg)))
    add("do", "end", "", side.do("end", ""))


def raw(opcode, data=b"", fin=True, rsv=0, mask=None, bits=None):
    head = bytes([(fin << 7) | (rsv << 4) | opcode])
    n = len(data)
    flag = 128 if mask is not None else 0
    if bits == 64 or bits is None and n > 65535:
        head += bytes([flag | 127]) + n.to_bytes(8, "big")
    elif bits == 16 or bits is None and n > 125:
        head += bytes([flag | 126]) + n.to_bytes(2, "big")
    else:
        head += bytes([flag | n])
    if mask is not None:
        head += mask
        data = bytes(b ^ mask[i % 4] for i, b in enumerate(data))
    return head + data


def squeeze(data, context=[None]):
    c = zlib.compressobj(wbits=-12)
    return (c.compress(data) + c.flush(zlib.Z_SYNC_FLUSH))[:-4]


def frame_script(side, deflate):
    def ops(s):
        mask = None if side == "client" else b"\x01\x02\x03\x04"
        for _ in range(rnd.randrange(2, 9)):
            r = rnd.random()
            if r < 0.6:
                data = b""
                for _ in range(rnd.randrange(1, 4)):
                    op = rnd.choice([0, 1, 1, 2, 2, 8, 9, 10, 1, 2, 0]
                                    if rnd.random() < 0.93 else
                                    [3, 7, 11, 15])
                    fin = op > 7 or rnd.random() < 0.6
                    if op == 8:
                        body = rnd.choice(
                            [b"", b"\x03\xe8", b"\x03\xe9bye", b"\x03",
                             b"\x03\xe8\xff", b"\x03\xee", b"\x0f\xa0x"])
                    else:
                        body = rnd.choice(
                            [b"", b"Hello", b"caf\xc3\xa9", b"\xff\x00",
                             b"q" * 30, b"r" * 130])
                        if op > 7:
                            body = body[:125]
                    rsv = 0
                    if deflate and op in (1, 2) and rnd.random() < 0.8:
                        body, rsv = squeeze(body * rnd.randrange(1, 4)), 4
                        if rnd.random() < 0.1:
                            body = body[1:]
                    elif rnd.random() < 0.03:
                        rsv = rnd.choice([1, 2, 4])
                    use = mask
                    if rnd.random() < 0.03:
                        use = b"abcd" if mask is None else None
                    data += raw(op, body, fin, rsv, use, rnd.choice(
                        [None] * 12 + [16, 64]))
                if rnd.random() < 0.05:
                    data = data[:-1]
                parts = [x.hex() for x in cut(data)] or [""]
                if len(parts) > 40:
                    parts = [data.hex()]
                yield "receive", " ".join(parts)
            elif r < 0.65:
                yield "eof", ""
            elif deflate:
                yield "ping", rnd.randbytes(2).hex()
            elif r < 0.8:
                yield (rnd.choice(["text", "binary", "cont"]),
                       "%d %s" % (rnd.random() < 0.7, rnd.choice(
                           [b"", b"Hi", b"\xff", b"s" * 126]).hex()))
            elif r < 0.85:
                yield rnd.choice(["ping", "pong"]), rnd.choice(
                    ["", "61", "62" * 125, "62" * 126])
            elif r < 0.94:
                yield "close", rnd.choice(["", "1000 ", "1001 going", "1006 ",
                                           "4000 " + "x" * 130, "999 ",
                                           "1005 x"])
            else:
                yield "fail", rnd.choice(["1002 bad", "1006 gone", "1011 "])
        if rnd.random() < 0.7:
            yield "eof", ""
    return ops


for number in range(130):
    side = rnd.choice(["client", "server"])
    deflate = rnd.random() < 0.35
    config = "|".join([
        side, rnd.choice(["OPEN"] * 9 + ["CLOSING", "CONNECTING", "CLOSED"])
        if number > 110 else "OPEN",
        rnd.choice(["1048576", "", "20", "100"]),
        rnd.choice(["", "", "16"]), "", "", "", "ws://h/"])
    if deflate:
        # the extension comes from the opening handshake
        continue_with = frame_script(side, True)
        head = config.split("|")
        head[1], head[4] = "CONNECTING", "0 0 0 0 0"
        config = "|".join(head)

        def both(s, side=side, then=continue_with):
            if side == "client":
                yield "connect", ""
                yield "http", (
                    "HTTP/1.1 101 Switching Protocols\r\n"
                    "Upgrade: websocket\r\nConnection: Upgrade\r\n"
                    "Sec-WebSocket-Accept: %s\r\nSec-WebSocket-Extensions: "
                    "permessage-deflate\r\n\r\n" % utils.accept_key(s.p.key))
            else:
                yield "http", (
                    "GET / HTTP/1.1\r\nHost: h\r\nUpgrade: websocket\r\n"
                    "Connection: Upgrade\r\n"
                    "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n"
                    "Sec-WebSocket-Version: 13\r\nSec-WebSocket-Extensions: "
                    "permessage-deflate\r\n\r\n")
                yield "accept", ""
            yield from then(s)

        script(config, both)
    else:
        script(config, frame_script(side, False))

# opening handshakes

CLIENTS = [
    "client|CONNECTING|1048576||||" + x for x in (
        "|ws://example.com/test", "http://o|wss://example.com:99/?a=b",
        "|ws://user:pw@[::1]:80/", "|ws://bücher.example/")] + [
    "client|CONNECTING|1048576||0 0 0 -1 0|chat||ws://h/",
    "client|CONNECTING|1048576||0 0 0 -1 0&0 0 0 0 0|chat,superchat||ws://h/",
    "client|CONNECTING|1048576||1 1 10 10 0|a,b|https://x|ws://h/"]
SERVERS = [
    "server|CONNECTING|1048576||||" + x for x in (
        "|", "http://a|", "http://a None|", "~http://a+$ https://b|",
        "~http://[ab]|", "None|")] + [
    "server|CONNECTING|1048576||0 0 0 0 0|||",
    "server|CONNECTING|1048576||0 0 12 12 0|chat||",
    "server|CONNECTING|1048576||0 0 0 12 1&0 0 0 0 0|superchat,chat||",
    "server|CONNECTING|1048576|||!x||"]

ANSWER = [
    ("Upgrade", "websocket"), ("Connection", "Upgrade"),
    ("Sec-WebSocket-Accept", "ACCEPT")]
QUESTION = [
    ("Host", "example.com"), ("Upgrade", "websocket"),
    ("Connection", "Upgrade"),
    ("Sec-WebSocket-Key", "dGhlIHNhbXBsZSBub25jZQ=="),
    ("Sec-WebSocket-Version", "13")]
EXTRA = [
    ("Sec-WebSocket-Protocol", "chat"), ("Sec-WebSocket-Protocol", "other"),
    ("Sec-WebSocket-Protocol", "chat, superchat"),
    ("Sec-WebSocket-Protocol", "a"), ("Sec-WebSocket-Protocol", "x y"),
    ("Sec-WebSocket-Extensions", "permessage-deflate"),
    ("Sec-WebSocket-Extensions", "permessage-deflate; client_max_window_bits"),
    ("Sec-WebSocket-Extensions",
     "permessage-deflate; server_max_window_bits=10; "
     "client_max_window_bits=10; server_no_context_takeover; "
     "client_no_context_takeover"),
    ("Sec-WebSocket-Extensions", "permessage-deflate; bad"),
    ("Sec-WebSocket-Extensions", "unknown"),
    ("Sec-WebSocket-Extensions", "permessage-deflate, permessage-deflate"),
    ("Sec-WebSocket-Extensions", "a;;"),
    ("Origin", "http://a"), ("Origin", "http://aaa"), ("Origin", "http://b"),
    ("Origin", "https://b"), ("Upgrade", "h2c"), ("Upgrade", "WebSocket"),
    ("Connection", "close"), ("Connection", "keep-alive, upgrade"),
    ("Sec-WebSocket-Version", "8"), ("Sec-WebSocket-Version", "x"),
    ("Sec-WebSocket-Key", "abc"), ("Sec-WebSocket-Key", "????"),
    ("Sec-WebSocket-Key", "dGhlIHNhbXBsZSBub25jZQ"),
    ("Sec-WebSocket-Accept", "wrong"), ("Set-Cookie", "a=b"),
    ("Content-Length", "3"), ("X", "\xe9"),
]


def change(items):
    items = list(items)
    for _ in range(rnd.choice([0, 1, 1, 2, 3])):
        r = rnd.random()
        if r < 0.2 and items:
            del items[rnd.randrange(len(items))]
        elif r < 0.75:
            items.append(rnd.choice(EXTRA))
        else:
            name, value = rnd.choice(EXTRA)
            items = [x for x in items if x[0] != name] + [(name, value)]
    return "".join("%s: %s\r\n" % x for x in items)


def client_ops(s):
    yield "connect", rnd.choice(["", "", "User-Agent=x", "Cookie=ä"])
    start = rnd.choice(["HTTP/1.1 101 Switching Protocols"] * 7 +
                       ["HTTP/1.1 302 Found", "HTTP/1.1 200 OK", "SSH-2.0",
                        "HTTP/1.1 101"])
    text = start + "\r\n" + change(ANSWER).replace(
        "ACCEPT", utils.accept_key(s.p.key)) + "\r\n"
    more = raw(1, b"early").decode("latin-1") if rnd.random() < 0.2 else ""
    if rnd.random() < 0.1:
        yield "http", text[:20]
        yield "http", text[20:] + more
    else:
        yield "http", text + more
    if rnd.random() < 0.7:
        yield "eof", ""


def server_ops(s):
    start = rnd.choice(["GET /chat HTTP/1.1"] * 9 +
                       ["GET /", "POST / HTTP/1.1", "GET / HTTP/1.0",
                        "\x16\x03\x01"])
    text = start + "\r\n" + change(QUESTION) + "\r\n"
    if rnd.random() < 0.05:
        text = "GET /" + "a" * 9000
    if rnd.random() < 0.05:
        text = text[:-2]
    more = raw(1, b"early", mask=b"abcd").decode("latin-1") \
        if rnd.random() < 0.2 else ""
    yield "http", text + more
    if s.request is not None:
        yield rnd.choice([("accept", "")] * 6 + [
            ("accept", "X-Y=1"), ("reject", "404 Nothing\n"),
            ("reject", "500 ü"), ("reject", "299 x")])
    if rnd.random() < 0.7:
        yield "eof", ""


for number in range(110):
    script(rnd.choice(CLIENTS), client_ops)
    script(rnd.choice(SERVERS), server_ops)

# ---- a client and a server together ------------------------------------


def pair(number):
    counter[0] = 0
    keeper.lines.clear()
    deflate = rnd.choice(["0 0 0 -1 0", "1 0 0 -1 0", "0 1 0 -1 0",
                          "1 1 10 10 0", "0 0 9 9 0", "0 0 0 0 0", ""])
    answer = rnd.choice(["0 0 0 0 0", "0 0 12 12 0", "1 1 0 0 0",
                         "0 0 9 9 0", ""])
    texts = ["client|CONNECTING|1048576||%s|||ws://h/" % deflate,
             "server|CONNECTING|1048576||%s|||" % answer]
    sides = [Side(x) for x in texts]

    def step(who, op, arg):
        result = attempt(sides[who].do, op, arg)
        report = [result]
        busy = True
        while busy:
            busy = False
            for i in (0, 1):
                for data in sides[i].p.data_to_send():
                    busy = True
                    if data:
                        if sides[1 - i].p.state != State.CLOSED:
                            sides[1 - i].p.receive_data(data)
                    elif sides[1 - i].p.state != State.CLOSED:
                        sides[1 - i].p.receive_eof()
            for i in (0, 1):
                report += ["%d %s" % (i, x) for x in sides[i].events()]
        report += ["L " + x for x in keeper.lines
                   if "GMT" not in x]
        keeper.lines.clear()
        return " ~ ".join(report)

    add("pair", *texts, "")
    todo = [(0, "connect", ""), (1, "accept", "")]
    for _ in range(rnd.randrange(3, 14)):
        who = rnd.randrange(2)
        r = rnd.random()
        words = ["Hello ", "world ", "\u20ac", "aaaaaaaaaaaaaaaa", "x", "1234"]
        if r < 0.7:
            data = "".join(rnd.choice(words) for _ in range(
                rnd.choice([0, 1, 3, 10, 60]))).encode()
            todo.append((who, rnd.choice(["text", "binary"]),
                         "1 " + data.hex()))
        elif r < 0.85:
            todo.append((who, "text", "0 " + b"first part ".hex()))
            if rnd.random() < 0.5:
                todo.append((who, "ping", "70"))
            todo.append((who, "cont", "0 " + b"second first ".hex()))
            todo.append((who, "cont", "1 " + rnd.choice(["", "7a" * 40])))
        else:
            todo.append((who, rnd.choice(["ping", "pong"]), "7171"))
    todo.append(rnd.choice([(0, "close", "1000 bye"), (1, "close", ""),
                            (1, "fail", "1011 broken"), (1, "close", "4000 x")]))
    for who, op, arg in todo:
        add("both", who, op, arg, step(who, op, arg))
    add("both", 0, "end", "", sides[0].do("end", ""))
    add("both", 1, "end", "", sides[1].do("end", ""))


for number in range(25):
    pair(number)

# ---- the queue of messages ---------------------------------------------


def assembler(high, low):
    log = []
    a = messages.Assembler(high, low, lambda: log.append("pause"),
                           lambda: log.append("resume"))
    add("assembler", "" if high is None else high,
        "" if low is None else low, "ok")
    waiting = 0
    more = False
    for _ in range(rnd.randrange(5, 40)):
        r = rnd.random()
        if r < 0.65:
            op = 0 if more else rnd.choice([1, 2])
            fin = rnd.random() < 0.6
            more = not fin
            data = rnd.choice([b"", b"a", b"\xe2\x82\xac", b"\xe2\x82",
                               b"\xac", b"xyz"] + [b"ok"] * 9)
            arg = "%d %d %s" % (op, fin, data.hex())
            name = "put"
        elif r < 0.67:
            name, arg = "close", ""
        else:
            # without a time to wait: an error if it is not there
            name, arg = "get", rnd.choice(["", "", "text", "bytes"])

        def do():
            if name == "put":
                op, fin, data = arg.split(" ")
                a.put(frames.Frame(frames.Opcode(int(op)),
                                   bytes.fromhex(data), fin == "1"))
            elif name == "close":
                a.close()
            else:
                try:
                    m = a.get(0, {"": None, "text": True, "bytes": False}[arg])
                except TimeoutError:
                    return "TimeoutError"
                return ("text " + m.encode().hex() if isinstance(m, str)
                        else "bytes " + bytes(m).hex())
            return ""

        result = attempt(do)
        add("queue", name, arg, result + " " + ",".join(log))
        log.clear()


for high, low in [(None, None), (16, None), (0, None), (4, 2), (2, 2),
                  (None, 1), (3, 0), (1, 1)] * 6:
    assembler(high, low)
for high, low in [(4, -2), (2, 3)]:
    add("assembler", high, low, attempt(messages.Assembler, high, low))

# ---- the times of backoff() --------------------------------------------

times = [x for x in itertools.islice(client.backoff(), 12)]
add("backoff", " ".join("%.6f" % x for x in times[1:]))

lines = ["{ made by src/websockets_goldens.py; do not change by hand }", "",
         "const", "  ROWS: array[0..%d] of string = (" % (len(rows) - 1)]
OUT.write_text("\n".join(lines) + "\n" +
               ",\n".join("    " + pas(x) for x in rows) + ");\n")
print(len(rows), "rows,", OUT.stat().st_size, "bytes")
