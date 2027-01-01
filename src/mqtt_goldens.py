#!/usr/bin/env python3
"""Packets, texts and sessions of paho-mqtt 2.2, for units/fpc/Mqtt.

A session is a client of paho that talks to a socket of this script: each
step has what the client sent, logged and called.
Writes units/fpc/Mqtt/mqtt_goldens.inc.
Run: python3 src/mqtt_goldens.py
"""
import random
import re
import select
import socket
import struct
from pathlib import Path

import paho.mqtt.client as mqtt
from paho.mqtt import _packet, properties
from paho.mqtt.enums import CallbackAPIVersion, ConnackCode, MQTTErrorCode
from paho.mqtt.exception import MalformedPacket, MQTTException
from paho.mqtt.packettypes import PacketTypes
from paho.mqtt.properties import Properties, VariableByteIntegers
from paho.mqtt.reasoncodes import ReasonCode
from paho.mqtt.subscribeoptions import SubscribeOptions

# a socket gives bytes, the client collects them in a bytearray; the texts
# are to be those of bytes
read_bytes = properties.readBytes
properties.readBytes = lambda buffer, most: (
    bytes(read_bytes(buffer, most)[0]), read_bytes(buffer, most)[1])

OUT = Path(__file__).resolve().parents[1] / "units/fpc/Mqtt/mqtt_goldens.inc"
rnd = random.Random(20261228)
rows = []
ALL_PACKETS = list(range(1, 16)) + [99]


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        "x" + (f if isinstance(f, bytes) else str(f).encode()).hex()
        for f in fields]))


# ---- names and texts ----
for packet in range(1, 16):
    names = []
    for value in range(256):
        try:
            names.append("%d=%s" % (
                value, ReasonCode(packet, identifier=value).getName()))
        except (KeyError, ValueError):
            pass
    add("reasons", packet, PacketTypes.Names[packet], "\n".join(names))
for code in range(-3, 20):
    known = code in MQTTErrorCode._value2member_map_
    add("error", code, mqtt.error_string(code),
        mqtt.convert_disconnect_error_code_to_reason_code(code).value
        if known else 128)
for code in range(0, 10):
    add("connack", code, mqtt.connack_string(code),
        _packet.convert_connack_rc_to_reason_code(code).value)
for value in [0, 1, 127, 128, 16383, 16384, 2097151, 2097152, 268435455]:
    add("length", value, VariableByteIntegers.encode(value))

# ---- properties ----
TEXTS = ["", "a", "sensor/1", "text/plain", "it's", 'say "hi"', "both ' \"",
         "Grüße", "日本", "tab\there", "back\\slash", "x" * 130]
BYTES = [b"", b"\x00\x01\xff", b"id'7", b"\n\r\t\\", bytes(range(256))]
model = Properties(1)
NAMES = {number: name.replace(" ", "")
         for name, number in model.names.items()}


def random_value(number):
    kind = model.types[model.properties[number][0]]
    name = NAMES[number]
    if kind == "Byte":
        if name in ("RequestResponseInformation", "RequestProblemInformation",
                    "PayloadFormatIndicator"):
            return rnd.randint(0, 1)
        return rnd.choice([0, 1, 2, 255])
    if kind == "Two Byte Integer":
        return rnd.choice([1, 10, 256, 65535])
    if kind == "Four Byte Integer":
        return rnd.choice([1, 60, 65536, 268435455])
    if kind == "Variable Byte Integer":
        return rnd.choice([1, 127, 128, 16384, 268435455])
    if kind == "Binary Data":
        return rnd.choice(BYTES)
    if kind == "UTF-8 String Pair":
        return rnd.choice(TEXTS), rnd.choice(TEXTS)
    return rnd.choice(TEXTS)


def random_props(packet, most=5):
    """properties, and the lines from which the test makes the same ones"""
    props = Properties(packet)
    lines = []
    allowed = [n for n in NAMES if packet in model.properties[n][1]]
    chosen = rnd.sample(allowed, rnd.randint(0, min(most, len(allowed))))
    if 38 in chosen:
        chosen += [38] * rnd.randint(0, 2)
    for number in chosen:
        value = random_value(number)
        setattr(props, NAMES[number], value)
        if number == 38:
            text = value[0].encode().hex() + "," + value[1].encode().hex()
        elif isinstance(value, bytes):
            text = value.hex()
        elif isinstance(value, str):
            text = value.encode().hex()
        else:
            text = str(value)
        lines.append("%d=%s" % (number, text))
    return props, "\n".join(lines)


packed = []
for packet in ALL_PACKETS:
    if packet in (12, 13):
        continue
    for _ in range(12):
        props, spec = random_props(packet, 8)
        data = bytes(props.pack())
        packed.append((packet, data))
        add("props", packet, spec, data, props)


def mutate(data):
    data = bytearray(data)
    for _ in range(rnd.randint(1, 3)):
        what = rnd.randrange(4)
        at = rnd.randrange(len(data) + 1)
        if what == 0 and at < len(data):
            data[at] = rnd.randrange(256)
        elif what == 1:
            data.insert(at, rnd.choice([0, 1, 38, 127, 128, 255]))
        elif what == 2 and at < len(data):
            del data[at]
        elif what == 3:
            del data[at:]
    return bytes(data)


def unpack(packet, data):
    """None when paho reads a value past the end of the properties"""
    props = Properties(packet)
    try:
        _, size = props.unpack(data)
    except (MQTTException, IndexError, KeyError, ValueError, struct.error):
        return "error"
    if len(props.pack()) != size or size > len(data):
        return None
    return str(size) + " " + str(props)


for _ in range(600):
    packet, data = rnd.choice(packed)
    if rnd.random() < 0.1:
        packet = rnd.choice(ALL_PACKETS)
    data = mutate(data)
    result = unpack(packet, data)
    if result is not None:
        add("unpack", packet, data, result)


def refused(packet, name, value):
    try:
        setattr(Properties(packet), name, value)
    except (MQTTException, IndexError):
        # paho has no name for the properties of a will
        return 1
    return 0


for number, name in NAMES.items():
    if number == 38 or "Integer" not in model.types[
            model.properties[number][0]] and \
            model.types[model.properties[number][0]] != "Byte":
        continue
    for packet in ALL_PACKETS:
        for value in (0, 1, 2, 255, 65535, 65536, 268435455, 268435456):
            kind = model.types[model.properties[number][0]]
            limit = {"Byte": 255, "Two Byte Integer": 65535}.get(kind, 2 ** 32)
            # paho takes these and fails when it packs them
            if value <= limit:
                add("limit", packet, number, value,
                    refused(packet, name, value))

# ---- packets of a broker ----


def props_text(props):
    return "None" if props is None else str(props)


def decode(kind, header, data, version):
    try:
        if kind == PacketTypes.PUBLISH:
            r = _packet.decode_publish(header, data, version)
            return "%d %d %d %d %s %s %s" % (
                r.dup, r.qos, r.retain, r.mid, bytes(r.topic).hex(),
                bytes(r.payload).hex(), props_text(r.properties))
        if kind == PacketTypes.CONNACK:
            r = _packet.decode_connack(header, data, version)
            return "%d %d %s %s" % (r.flags, r.rc, r.reason,
                                    props_text(r.properties))
        if kind == PacketTypes.DISCONNECT:
            r = _packet.decode_disconnect(header, data, version)
            return "%s %s" % (r.reason, props_text(r.properties))
        if kind in (PacketTypes.SUBACK, PacketTypes.UNSUBACK):
            r = {PacketTypes.SUBACK: _packet.decode_suback,
                 PacketTypes.UNSUBACK: _packet.decode_unsuback}[kind](
                     header, data, version)
            return "%d %s %s" % (
                r.mid, ",".join(map(str, r.reason_codes)), r.properties)
        r = {PacketTypes.PUBACK: _packet.decode_puback,
             PacketTypes.PUBREC: _packet.decode_pubrec,
             PacketTypes.PUBREL: _packet.decode_pubrel,
             PacketTypes.PUBCOMP: _packet.decode_pubcomp}[kind](
                 header, data, version)
        return "%d %s %s" % (r.mid, r.reason, r.properties)
    except MalformedPacket:
        return "error"


def good_reasons(packet):
    return [v for v in range(256)
            if any(packet in p for p in ReasonCode.names.get(v, {}).values())]


def word(n):
    return struct.pack("!H", n)


def text(s):
    s = s if isinstance(s, bytes) else s.encode()
    return word(len(s)) + s


TOPICS = ["a", "home/kitchen/temp", "garden/1/moisture", "$SYS/uptime",
          "Küche/Licht", "a//b", "/", "x" * 200]


def make_packet(kind, version):
    """the first byte and the body of a packet that a broker might send"""
    five = version == 5
    props = bytes(random_props(kind)[0].pack()) if five else b""
    mid = word(rnd.choice([1, 2, 300, 65535]))
    if kind == PacketTypes.PUBLISH:
        qos = rnd.randint(0, 2)
        header = 0x30 | rnd.randint(0, 1) << 3 | qos << 1 | rnd.randint(0, 1)
        payload = rnd.choice([b"", b"21.5", b"\x00\xff", b"p" * 300])
        return header, text(rnd.choice(TOPICS)) + (mid if qos else b"") \
            + props + payload
    if kind == PacketTypes.CONNACK:
        codes = good_reasons(kind) + [1] if five else range(8)
        return 0x20, bytes([rnd.randint(0, 1), rnd.choice(codes)]) + props
    if kind == PacketTypes.DISCONNECT:
        body = bytes([rnd.choice(good_reasons(kind))]) + props
        return 0xE0, body[:rnd.choice([0, 1, 1000])]
    if kind in (PacketTypes.SUBACK, PacketTypes.UNSUBACK):
        codes = good_reasons(kind) if five else [0, 1, 2, 128]
        if kind == PacketTypes.UNSUBACK and not five:
            return 0xB0, mid
        return kind << 4, mid + props + bytes(
            rnd.choice(codes) for _ in range(rnd.randint(1, 4)))
    body = mid
    if five:
        body += (bytes([rnd.choice(good_reasons(kind))]) + props)[
            :rnd.choice([0, 1, 1000])]
    return kind << 4, body


def past_end(kind, data, version):
    """whether paho reads a property past the end of the properties"""
    if version != 5:
        return False
    try:
        if kind == PacketTypes.PUBLISH:
            return False
        at = {PacketTypes.CONNACK: 2, PacketTypes.DISCONNECT: 1,
              PacketTypes.SUBACK: 2, PacketTypes.UNSUBACK: 2}.get(kind, 3)
        return at < len(data) and unpack(kind, data[at:]) is None
    except IndexError:
        return False


for kind in (2, 3, 4, 5, 6, 7, 9, 11, 14):
    for version in (3, 4, 5):
        if kind == 14 and version != 5:
            continue
        for i in range(40 if version == 5 else 12):
            header, body = make_packet(kind, version)
            if i % 2:
                body = mutate(body)
                if kind == 3 and version == 5:
                    # the properties of a mutated one are tested above
                    try:
                        size = struct.unpack("!H", body[:2])[0] + 2
                    except struct.error:
                        size = 0
                    size += 2 if header & 6 else 0
                    if unpack(3, body[size:]) is None:
                        continue
            if past_end(kind, body, version):
                continue
            add("decode", kind, version, header, body,
                decode(kind, header, body, version))

# ---- topics ----
SUBS = ["#", "+", "a", "a/#", "a/+", "+/b", "+/+", "a//b", "a/+/b", "/", "/#",
        "$SYS/#", "$SYS/+", "+/uptime", "home/+/temp", "home/#", "a/", "+/",
        "home/kitchen/temp/#", "Küche/+", "a/b/c", "a/b/#", "#/a", "a+", ""]
NAMES2 = ["a", "a/b", "a//b", "a/b/c", "/", "//", "$SYS/uptime", "$SYS", "",
          "home/kitchen/temp", "home", "Küche/Licht", "a/", "/a", "b", "+"]
for sub in SUBS:
    add("match", sub, "".join(
        str(int(mqtt.topic_matches_sub(sub, name))) for name in NAMES2),
        "\n".join(NAMES2))
    add("filter", sub, int(
        mqtt.Client._filter_wildcard_len_check(sub.encode()) == 0))
for qos in range(-1, 4):
    for handling in range(-1, 4):
        flags = rnd.randrange(4)
        try:
            o = SubscribeOptions(qos, flags & 1 > 0, flags & 2 > 0, handling)
            add("options", qos, flags, handling, o.pack(), o)
        except AssertionError:
            add("options", qos, flags, handling, "error", "")


# ---- sessions ----
class Session:
    """a client, whose steps are written down"""

    def __init__(self, version, clean, client_id, settings):
        self.lines = []
        self.peer = None
        self.infos = []
        c = self.client = mqtt.Client(
            CallbackAPIVersion.VERSION2, client_id,
            clean_session=None if version == 5 else clean, protocol=version,
            manual_ack=settings.get("manual", 0) == 1)
        c.max_inflight_messages = settings["inflight"]
        c.max_queued_messages = settings["queued"]
        if "user" in settings:
            c.username_pw_set(settings["user"], settings.get("password"))
        will_spec = ""
        if "will" in settings:
            props = None
            if version == 5:
                props, will_spec = random_props(99)
            topic, payload, qos, retain = settings["will"]
            c.will_set(topic, payload, qos, retain, props)
        if settings.get("bridge"):
            c.enable_bridge_mode()
        c._create_socket = self.create_socket
        c.on_log = self.on_log
        c.on_connect = lambda c, u, flags, reason, props: self.line(
            "connect %d %s %s" % (flags.session_present, reason, props))
        c.on_disconnect = lambda c, u, flags, reason, props: self.line(
            "disconnect %d %s %s" % (
                flags.is_disconnect_packet_from_server, reason, props))
        c.on_publish = lambda c, u, mid, reason, props: self.line(
            "publish %d %s %s" % (mid, reason, props))
        c.on_subscribe = lambda c, u, mid, reasons, props: self.line(
            "subscribe %d %s %s" % (mid, ",".join(map(str, reasons)), props))
        c.on_unsubscribe = lambda c, u, mid, reasons, props: self.line(
            "unsubscribe %d %s %s" % (mid, ",".join(map(str, reasons)),
                                      props))
        c.on_message = lambda c, u, m: self.message("message", m)
        c.message_callback_add(
            "home/#", lambda c, u, m: self.message("home", m))
        add("session", version, int(clean), client_id,
            "\n".join(str(settings.get(k, "")) for k in
                      ("inflight", "queued", "manual", "bridge")),
            settings.get("user", ""), settings.get("password", ""),
            "\n".join(map(str, settings.get("will", ()))), will_spec)

    def create_socket(self):
        ours, self.peer = socket.socketpair()
        self.peer.setblocking(False)
        return ours

    def line(self, line):
        self.lines.append(line)

    def message(self, name, m):
        self.line("%s %s %s %d %d %d %d %s" % (
            name, m.topic, bytes(m.payload).hex(), m.qos, m.retain, m.dup,
            m.mid, props_text(m.properties)))

    def on_log(self, client, userdata, level, line):
        if line.startswith("Sending PUBLISH"):
            line = re.sub(r"'b(['\"])(.*?)\1'", r"'\2'", line, count=1)
        if line.startswith("Sending CONNECT"):
            line = re.sub(r"client_id=b'(.*?)'", r"client_id=\1", line)
        if "SUBSCRIBE" in line:
            line = re.sub(r"([\[( ])b'", r"\1'", line)
        self.line("log %d %s" % (level, line))

    def step(self, name, *args):
        """runs until nothing more happens, and adds the row"""
        c = self.client
        while c._sock is not None:
            if select.select([c._sock], [], [], 0)[0]:
                c.loop_read()
            elif c.want_write():
                c.loop_write()
            else:
                break
        sent = b""
        if self.peer is not None:
            try:
                while True:
                    more = self.peer.recv(65536)
                    if not more:
                        break
                    sent += more
            except BlockingIOError:
                pass
            except ConnectionResetError:
                pass
        add("step", name, "\n".join(map(str, args)), sent,
            "\n".join(self.lines))
        self.lines = []

    # ---- the steps ----
    def connect(self, keepalive, first):
        c = self.client
        spec = ""
        clean = 3
        if first:
            props = None
            if c.protocol == 5:
                props, spec = random_props(1)
                clean = rnd.choice([3, True, False])
            c.connect("broker", 1883, keepalive, clean_start=clean,
                      properties=props)
        else:
            c.reconnect()
        self.step("connect" if first else "reconnect", keepalive, int(clean),
                  spec.replace("\n", ";"))

    def feed(self, header, body):
        try:
            self.peer.sendall(bytes([header]) + VariableByteIntegers.encode(
                len(body)) + body)
        except BrokenPipeError:
            pass
        self.step("feed", (bytes([header]) + VariableByteIntegers.encode(
            len(body)) + body).hex())

    def connack(self, present, code=0):
        body = bytes([present, code])
        if self.client.protocol == 5:
            props, _ = random_props(2)
            if hasattr(props, "ServerKeepAlive"):
                del props.ServerKeepAlive
            body += bytes(props.pack())
        self.feed(0x20, body)

    def publish(self):
        c = self.client
        topic = rnd.choice(TOPICS).replace("ü", "u")
        payload = rnd.choice([b"", b"21.5", b"\x00\xff", b"q" * 200])
        qos = rnd.randint(0, 2)
        retain = rnd.random() < 0.3
        props, spec = None, ""
        if c.protocol == 5 and rnd.random() < 0.6:
            props, spec = random_props(3)
        info = c.publish(topic, payload, qos, retain, props)
        self.infos.append(info)
        self.line("info %d %d" % (info.mid, info.rc))
        self.step("publish", topic, payload.hex(), qos, int(retain),
                  int(props is not None), spec.replace("\n", ";"))

    def subscribe(self):
        c = self.client
        subs = rnd.sample(["a/#", "home/+/temp", "x", "$SYS/#", "+"],
                          rnd.randint(1, 3))
        qos = rnd.randint(0, 2)
        if c.protocol == 5:
            opts = SubscribeOptions(qos, rnd.random() < 0.3,
                                    rnd.random() < 0.3, rnd.randint(0, 2))
            byte = opts.pack()[0]
            props, spec = random_props(8)
            if len(subs) == 1:
                rc, mid = c.subscribe(subs[0], options=opts, properties=props)
            else:
                rc, mid = c.subscribe([(s, opts) for s in subs],
                                      properties=props)
        else:
            byte, spec = qos, ""
            rc, mid = c.subscribe([(s, qos) for s in subs])
        self.line("result %d %d" % (rc, mid or 0))
        self.step("subscribe", ",".join(subs), byte, spec.replace("\n", ";"))

    def unsubscribe(self):
        c = self.client
        subs = rnd.sample(["a/#", "home/+/temp", "x"], rnd.randint(1, 2))
        props, spec = None, ""
        if c.protocol == 5:
            props, spec = random_props(10)
        rc, mid = c.unsubscribe(subs, props)
        self.line("result %d %d" % (rc, mid or 0))
        self.step("unsubscribe", ",".join(subs), spec.replace("\n", ";"))

    def ack(self):
        """confirms a message that waits for it, or an unknown one"""
        c = self.client
        waiting = [m for m in c._out_messages.values()
                   if m.state in (2, 3, 7)]
        mid, kind = 60000, rnd.choice([4, 5, 7])
        if waiting and rnd.random() < 0.9:
            m = rnd.choice(waiting)
            mid = m.mid
            kind = {2: 4, 3: 5, 7: 7}[m.state]
        body = word(mid)
        if c.protocol == 5 and rnd.random() < 0.5:
            # a refused PUBREC is handled in another way than by paho
            codes = [0, 16] if kind == 5 else good_reasons(kind)
            body += bytes([rnd.choice(codes)])
            if rnd.random() < 0.5:
                body += bytes(random_props(kind)[0].pack())
        self.feed(kind << 4, body)

    def incoming(self):
        c = self.client
        kind = rnd.choice([3, 3, 3, 6, 9, 11, 12, 13])
        if kind == 6:
            mids = [m.mid for m in c._in_messages.values()] or [77]
            body = word(rnd.choice(mids))
            if c.protocol == 5 and rnd.random() < 0.5:
                body += b"\x00\x00"
            self.feed(0x62, body)
        elif kind in (12, 13):
            self.feed(kind << 4, b"")
        else:
            header, body = make_packet(kind, c.protocol)
            self.feed(header, body)

    def manual(self):
        mid, qos = rnd.choice([1, 2, 300]), rnd.randint(1, 2)
        self.line("result %d" % self.client.ack(mid, qos))
        self.step("ack", mid, qos)

    def broken(self):
        kind = rnd.randrange(4)
        if kind == 0:
            self.feed(0x40, b"\x01")
        elif kind == 1:
            self.feed(0xF0, b"")
        elif kind == 2:
            self.feed(0xD0, b"x")
        elif self.client.protocol == 5:
            header, body = make_packet(14, 5)
            self.feed(header, body)
        else:
            self.peer.close()
            self.peer = None
            self.step("hangup")

    def disconnect(self):
        c = self.client
        if c.protocol == 5 and rnd.random() < 0.7:
            reason = rnd.choice([-1, 0, 4, 128])
            props, spec = None, ""
            if rnd.random() < 0.5:
                props, spec = random_props(14)
            rc = c.disconnect(
                None if reason < 0 else ReasonCode(14, identifier=reason),
                props)
            self.line("result %d" % rc)
            self.step("disconnect", reason, int(props is not None),
                      spec.replace("\n", ";"))
        else:
            self.line("result %d" % c.disconnect())
            self.step("disconnect", -1, 0, "")


def play(version):
    clean = version == 5 or rnd.random() < 0.6
    settings = {"inflight": rnd.choice([0, 2, 20]),
                "queued": rnd.choice([0, 0, 4]),
                "manual": int(rnd.random() < 0.2),
                "bridge": int(rnd.random() < 0.1)}
    if rnd.random() < 0.5:
        settings["user"] = rnd.choice(["pump", "Jörg"])
        if rnd.random() < 0.7:
            settings["password"] = "secret"
    if rnd.random() < 0.5:
        settings["will"] = (rnd.choice(["state/pump", "w"]),
                            rnd.choice(["", "gone"]), rnd.randint(0, 2),
                            int(rnd.random() < 0.5))
    s = Session(version, clean, rnd.choice(["c1", "garden"]), settings)
    s.connect(rnd.choice([0, 60, 3600]), True)
    s.connack(0)
    c = s.client
    for _ in range(rnd.randint(8, 30)):
        roll = rnd.random()
        if c._sock is None:
            limit = c.max_inflight_messages
            # with more messages than that, paho sends all of them at once
            if limit and len(c._out_messages) > limit or \
                    c._state.name in ("MQTT_CS_DISCONNECTED",):
                break
            if roll < 0.5:
                s.publish()
            else:
                s.connect(0, False)
                s.connack(rnd.randint(0, 1))
        elif roll < 0.35:
            s.publish()
        elif roll < 0.6:
            s.ack()
        elif roll < 0.8:
            s.incoming()
        elif roll < 0.86:
            s.subscribe()
        elif roll < 0.9:
            s.unsubscribe()
        elif roll < 0.93:
            s.manual()
        elif roll < 0.97:
            s.broken()
        else:
            s.disconnect()
    if c._sock is not None:
        s.disconnect()
    add("infos", " ".join("%d:%d" % (i.mid, i._published) for i in s.infos))


for version in (3, 4, 5):
    for _ in range(25 if version == 5 else 15):
        play(version)
for code in range(1, 7):
    for version in (3, 4, 5):
        if version == 4 and code == 1:
            continue
        s = Session(version, True, "c1", {"inflight": 20, "queued": 0})
        s.connect(60, True)
        s.connack(0, {3: 136, 6: 151}.get(code, 129 + code)
                  if version == 5 else code)

with open(OUT, "w", encoding="ascii", newline="\n") as f:
    f.write("{ Generated by src/mqtt_goldens.py from paho-mqtt 2.2. Do not "
            "edit. }\n\nconst\n  GOLDENS: array[0..%d] of string = (\n"
            % (len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 200] for j in range(0, len(row), 200)]
        f.write("    " + " +\n    ".join("'%s'" % p for p in parts)
                + (",\n" if i < len(rows) - 1 else ");\n"))
print(len(rows), "rows")
