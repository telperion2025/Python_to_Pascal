#!/usr/bin/env python3
"""Messages, frames and answers of pymodbus 3.17, for units/fpc/Modbus.

Writes units/fpc/Modbus/modbus_goldens.inc.
Run: python3 src/modbus_goldens.py
"""
import asyncio
import random
import struct
from pathlib import Path
from types import SimpleNamespace

from pymodbus import FramerType
from pymodbus.client.mixin import ModbusClientMixin
from pymodbus.constants import DeviceInformation, ExcCodes
from pymodbus.exceptions import ModbusException, ModbusIOException
from pymodbus.framer import FRAMER_NAME_TO_CLASS
from pymodbus.pdu import ModbusPdu, PDUexception
from pymodbus.pdu.device import (ModbusControlBlock,
                                 ModbusDeviceIdentification,
                                 RemoteReceiveEvent, RemoteSendEvent)
from pymodbus.pdu.other_message import FileRecord
from pymodbus.pdu.pdu import DefinePDU
from pymodbus.server.requesthandler import ServerRequestHandler
from pymodbus.simulator import DataType, SimData, SimDevice
from pymodbus.simulator.simcore import SimCore

OUT = Path(__file__).resolve().parents[1] / "units/fpc/Modbus/modbus_goldens.inc"
random.seed(20261228)
rows = []


def add(kind, *fields):
    rows.append(" ".join([kind] + [
        "x" + (f if isinstance(f, bytes) else str(f).encode()).hex()
        for f in fields]))


# ---- what the methods of the client send ----
class Recorder(ModbusClientMixin):
    def execute(self, no_response_expected, request):
        self.sent = request
        return request


client = Recorder()
requests = []


def ask(name, make):
    """name is what the test calls, by the same number"""
    try:
        pdu = make()
        data = pdu.to_bytes()
    except (ModbusException, struct.error) as exc:
        add("bad", name, exc)
        return
    requests.append(data)
    add("ask", name, data, pdu)


R = client
ask("coils", lambda: R.read_coils(5, count=3, device_id=17))
ask("inputs", lambda: R.read_discrete_inputs(65535, count=2000))
ask("holding", lambda: R.read_holding_registers(107, count=125))
ask("inputregs", lambda: R.read_input_registers(8, count=1, device_id=255))
ask("coil1", lambda: R.write_coil(172, True))
ask("coil0", lambda: R.write_coil(172, False))
ask("multicoils", lambda: R.write_coils(
    19, [True, False, True, True, False, False, True, True, True, False]))
ask("reg", lambda: R.write_register(1, 0x1234))
ask("regs", lambda: R.write_registers(1, [10, 258, 65535]))
ask("mask", lambda: R.mask_write_register(address=4, and_mask=0xF2,
                                          or_mask=0x25))
ask("rw", lambda: R.readwrite_registers(
    read_address=3, read_count=6, write_address=14, values=[255, 256, 7]))
ask("fifo", lambda: R.read_fifo_queue(address=1246))
ask("readfile", lambda: R.read_file_record(
    [FileRecord(file_number=4, record_number=1, record_length=2),
     FileRecord(file_number=3, record_number=9, record_length=2)]))
ask("writefile", lambda: R.write_file_record(
    [FileRecord(file_number=4, record_number=7,
                record_data=b"\x06\xaf\x04\xbe\x10\x0d")]))
ask("status", lambda: R.read_exception_status())
ask("deviceid", lambda: R.report_device_id())
ask("info", lambda: R.read_device_information(
    read_code=DeviceInformation.EXTENDED, object_id=0x80))
ask("query", lambda: R.diag_query_data(b"\xa5\x37\x01"))
ask("restart1", lambda: R.diag_restart_communication(True))
ask("restart0", lambda: R.diag_restart_communication(False))
ask("diagreg", lambda: R.diag_read_diagnostic_register())
ask("delimiter", lambda: R.diag_change_ascii_input_delimeter(delimiter=0x3B))
ask("listen", lambda: R.diag_force_listen_only())
ask("clear", lambda: R.diag_clear_counters())
ask("busmsg", lambda: R.diag_read_bus_message_count())
ask("buserr", lambda: R.diag_read_bus_comm_error_count())
ask("busexc", lambda: R.diag_read_bus_exception_error_count())
ask("devmsg", lambda: R.diag_read_device_message_count())
ask("devno", lambda: R.diag_read_device_no_response_count())
ask("devnak", lambda: R.diag_read_device_nak_count())
ask("devbusy", lambda: R.diag_read_device_busy_count())
ask("overrun", lambda: R.diag_read_bus_char_overrun_count())
ask("iop", lambda: R.diag_read_iop_overrun_count())
ask("clearoverrun", lambda: R.diag_clear_overrun_counter())
ask("plus", lambda: R.diag_getclear_modbus_response())
ask("plusclear", lambda: R.diag_getclear_modbus_response(
    getclear=b"\x00\x04"))
ask("eventcounter", lambda: R.diag_get_comm_event_counter())
ask("eventlog", lambda: R.diag_get_comm_event_log())
ask("coils0", lambda: R.read_coils(0, count=0))
ask("coils2001", lambda: R.read_coils(0, count=2001))
ask("coilsaddr", lambda: R.read_coils(65536, count=1))
ask("holding126", lambda: R.read_holding_registers(0, count=126))
ask("holdingneg", lambda: R.read_holding_registers(-1, count=1))
ask("coils1969", lambda: R.write_coils(0, [True] * 1969))
ask("regs124", lambda: R.write_registers(0, [1] * 124))
ask("device256", lambda: R.read_coils(0, count=1, device_id=256))
ask("rwaddr", lambda: R.readwrite_registers(
    read_address=0, read_count=1, write_address=70000, values=[1]))
ask("rw122", lambda: R.readwrite_registers(
    read_address=0, read_count=1, write_address=0, values=[1] * 122))

# ---- a server ----


def identity():
    return ModbusDeviceIdentification(info_name={
        "VendorName": "Acme", "ProductCode": "A1",
        "MajorMinorRevision": "2.7"})


def devices():
    """the same as MakeDevices of the test"""
    mcb = ModbusControlBlock(identity=identity())
    mcb.identity[0x80] = "own"
    mcb.identity[0xFF] = "x" * 200
    mcb.Counter.BusMessage = 11
    mcb.Counter.BusCommunicationError = 12
    mcb.Counter.BusExceptionError = 13
    mcb.Counter.DeviceMessage = 14
    mcb.Counter.DeviceNoResponse = 0
    mcb.Counter.DeviceNAK = 16
    mcb.Counter.DEVICE_BUSY = 17
    mcb.Counter.BusCharacterOverrun = 18
    mcb.setDiagnostic({0: True, 9: True})
    mcb.addEvent(RemoteReceiveEvent(overrun=True))
    mcb.addEvent(RemoteSendEvent(read=True, device_nak=True))
    four = SimDevice(
        1,
        simdata=(
            [SimData(3, values=[True, False, True], datatype=DataType.BITS),
             SimData(20, values=[0x1234], datatype=DataType.BITS)],
            [SimData(100, count=20, values=True, datatype=DataType.BITS)],
            [SimData(100, values=[1, -2], datatype=DataType.INT16),
             SimData(102, values=21.5, datatype=DataType.FLOAT32),
             SimData(104, count=2, values=[-3, 70000],
                     datatype=DataType.INT32),
             SimData(112, count=2, datatype=DataType.INVALID),
             SimData(120, values="Hello", datatype=DataType.STRING),
             SimData(123, count=3, values=9, datatype=DataType.REGISTERS,
                     readonly=True)],
            [SimData(0, count=125, values=0xABCD,
                     datatype=DataType.REGISTERS)],
        ), mcb=mcb)
    data = [SimData(10, count=4, values=0x8001,
                    datatype=DataType.REGISTERS),
            SimData(14, values=[True] * 5 + [False] * 11,
                    datatype=DataType.BITS)]
    return [four,
            SimDevice(2, simdata=list(data),
                      mcb=ModbusControlBlock(identity=identity())),
            SimDevice(3, simdata=list(data), use_bit_addressing=True,
                      mcb=ModbusControlBlock(identity=identity()))]


class Handler:
    """what ServerRequestHandler needs, without a connection"""

    def __init__(self, core, broadcast, ignore):
        self.server = SimpleNamespace(
            context=core, broadcast_enable=broadcast,
            ignore_missing_devices=ignore)
        self.framer = FRAMER_NAME_TO_CLASS[FramerType.SOCKET](
            True, core.getMCB)
        self.out = b""

    def server_send(self, pdu, addr):
        if pdu:
            self.out += self.framer.buildFrame(pdu)

    def feed(self, data):
        self.out = b""
        try:
            _, pdu = self.framer.handleFrame(data, 0, 0)
        except ModbusIOException as exc:
            self.server_send(PDUexception(
                exc.dev_id, exc.fcode, ExcCodes.ILLEGAL_FUNCTION,
                transaction_id=exc.transaction_id), None)
            return self.out
        if pdu:
            asyncio.run(ServerRequestHandler.handle_request(self, pdu))
        return self.out


responses = []


def serve(name, broadcast, ignore, payloads):
    add("server", name, int(broadcast), int(ignore))
    handler = Handler(SimCore(devices()), broadcast, ignore)
    for tid, payload in enumerate(payloads):
        frame = (struct.pack(">HHH", tid, 0, len(payload)) + payload)
        answer = handler.feed(frame)
        if len(answer) > 7:
            responses.append(answer[6:])
        add("serve", frame, answer)


def made(make):
    return make().to_bytes()


def usual(dev):
    k = {"device_id": dev}
    return [made(m) for m in (
        lambda: R.read_coils(3, count=3, **k),
        lambda: R.read_coils(0, count=48, **k),
        lambda: R.read_coils(0, count=49, **k),
        lambda: R.read_coils(10, count=16, **k),
        lambda: R.read_coils(160, count=80, **k),
        lambda: R.read_coils(165, count=9, **k),
        lambda: R.read_discrete_inputs(100, count=20, **k),
        lambda: R.read_discrete_inputs(14, count=5, **k),
        lambda: R.write_coil(4, True, **k),
        lambda: R.write_coil(163, True, **k),
        lambda: R.write_coil(12, True, **k),
        lambda: R.write_coils(5, [False] * 3 + [True] * 9, **k),
        lambda: R.write_coils(170, [True] * 12, **k),
        lambda: R.write_coils(13, [False, True] * 12, **k),
        lambda: R.write_coils(40, [True] * 12, **k),
        lambda: R.read_coils(0, count=48, **k),
        lambda: R.read_coils(160, count=80, **k),
        lambda: R.read_coils(10, count=80, **k),
        lambda: R.read_holding_registers(100, count=12, **k),
        lambda: R.read_holding_registers(100, count=13, **k),
        lambda: R.read_holding_registers(112, count=1, **k),
        lambda: R.read_holding_registers(114, count=1, **k),
        lambda: R.read_holding_registers(120, count=6, **k),
        lambda: R.read_holding_registers(120, count=7, **k),
        lambda: R.read_holding_registers(99, count=2, **k),
        lambda: R.read_holding_registers(10, count=5, **k),
        lambda: R.read_input_registers(0, count=125, **k),
        lambda: R.read_input_registers(1, count=125, **k),
        lambda: R.write_register(100, 0xFFEE, **k),
        lambda: R.write_register(123, 1, **k),
        lambda: R.write_register(14, 0xFFEE, **k),
        lambda: R.write_registers(103, [1, 2, 3], **k),
        lambda: R.write_registers(122, [1, 2], **k),
        lambda: R.mask_write_register(address=101, and_mask=0xF2,
                                      or_mask=0x25, **k),
        lambda: R.mask_write_register(address=11, and_mask=0xF2,
                                      or_mask=0x25, **k),
        lambda: R.readwrite_registers(read_address=100, read_count=4,
                                      write_address=101, values=[7, 8], **k),
        lambda: R.readwrite_registers(read_address=11, read_count=2,
                                      write_address=11, values=[7, 8], **k),
        lambda: R.readwrite_registers(read_address=100, read_count=4,
                                      write_address=300, values=[7, 8], **k),
        lambda: R.read_fifo_queue(address=3, **k),
        lambda: R.read_file_record(
            [FileRecord(file_number=4, record_number=1, record_length=2)],
            **k),
        lambda: R.write_file_record(
            [FileRecord(file_number=4, record_number=7,
                        record_data=b"\x06\xaf\x04\xbe")], **k),
        lambda: R.read_exception_status(**k),
        lambda: R.report_device_id(**k),
        lambda: R.read_device_information(read_code=1, object_id=0, **k),
        lambda: R.read_device_information(read_code=1, object_id=2, **k),
        lambda: R.read_device_information(read_code=1, object_id=9, **k),
        lambda: R.read_device_information(read_code=2, object_id=0, **k),
        lambda: R.read_device_information(read_code=2, object_id=3, **k),
        lambda: R.read_device_information(read_code=3, object_id=0, **k),
        lambda: R.read_device_information(read_code=3, object_id=0x80, **k),
        lambda: R.read_device_information(read_code=4, object_id=1, **k),
        lambda: R.read_device_information(read_code=4, object_id=5, **k),
        lambda: R.read_device_information(read_code=4, object_id=9, **k),
        lambda: R.diag_query_data(b"\x01\x02", **k),
        lambda: R.diag_query_data(b"\x01\x02\x03\x04\x05", **k),
        lambda: R.diag_restart_communication(True, **k),
        lambda: R.diag_read_diagnostic_register(**k),
        lambda: R.diag_read_bus_message_count(**k),
        lambda: R.diag_read_bus_comm_error_count(**k),
        lambda: R.diag_read_bus_exception_error_count(**k),
        lambda: R.diag_read_device_message_count(**k),
        lambda: R.diag_read_device_no_response_count(**k),
        lambda: R.diag_read_device_nak_count(**k),
        lambda: R.diag_read_device_busy_count(**k),
        lambda: R.diag_read_bus_char_overrun_count(**k),
        lambda: R.diag_read_iop_overrun_count(**k),
        lambda: R.diag_get_comm_event_counter(**k),
        lambda: R.diag_get_comm_event_log(**k),
        lambda: R.diag_clear_overrun_counter(**k),
        lambda: R.diag_read_bus_char_overrun_count(**k),
        lambda: R.diag_getclear_modbus_response(**k),
        lambda: R.diag_getclear_modbus_response(getclear=b"\0\4", **k),
        lambda: R.diag_clear_counters(**k),
        lambda: R.diag_read_bus_message_count(**k),
        lambda: R.diag_get_comm_event_log(**k),
        lambda: R.read_exception_status(**k),
        lambda: R.diag_change_ascii_input_delimeter(delimiter=0x0A, **k),
        lambda: R.diag_force_listen_only(**k),
    )]


serve("plain", False, False,
      usual(1) + usual(2) + usual(3)
      + [made(lambda: R.read_coils(3, count=3, device_id=9)),
         made(lambda: R.read_coils(3, count=3, device_id=0)),
         b"\x01\x63\x00", b"\x01\x83\x02", b"\x01\x03\x00\x00\x00\x00",
         b"\x01\x05\x00\x04\x12\x34", b"\x01\x08\x00\x09\x00\x00",
         b"\x01\x10\x00\x64\x00\x02\x02\x00\x01", b"\x01\x2b\x0d\x01\x00",
         b"\x01\x2b\x0e\x05\x00"])
serve("broadcast", True, True,
      [made(lambda: R.write_register(100, 77, device_id=0)),
       made(lambda: R.write_register(12, 78, device_id=0)),
       made(lambda: R.write_coil(162, True, device_id=0)),
       made(lambda: R.read_holding_registers(100, count=1)),
       made(lambda: R.read_holding_registers(10, count=5, device_id=2)),
       made(lambda: R.read_holding_registers(10, count=5, device_id=3)),
       made(lambda: R.read_coils(3, count=3, device_id=9))])

# ---- messages ----
more = [
    (False, b"\x01\x05\xff\x00\xff\x00"), (False, b"\x01\x05\xff\x00\x00\x01"),
    (False, b"\x01\x0c\x08\x00\x00\x00\x02\x00\x03\xc1\x04"),
    (False, b"\x01\x0c\x06\xff\xff\x00\x02\x00\x03"),
    (False, b"\x01\x0b\xff\xff\x01\x08"),
    (False, b"\x01\x11\x05a\n\\'\xff"), (False, b"\x01\x11\x02'\x00"),
    (False, b"\x01\x14\x0c\x05\x06\x0d\xfe\x00\x20\x05\x06\x33\xcd\x00\x40"),
    (False, b"\x01\x18\x00\x06\x00\x02\x01\xb8\x12\x84"),
    (False, b"\x01\x2b\x0e\x01\x83\xff\x02\x03\x00\x02ab\x01\x01c\x00\x01d"),
    (False, b"\x01\x83\x02"), (False, b"\x01\xab\x0b"),
    (False, b"\x01\x08\x00\x15\x00\x03\x00\x04\x00\x01\x00\x02"),
    (False, b"\x01\x02\x03\xac\xdb\x35"),
    (True, b"\x01\x08\x00\x15\x00\x05"),
]
messages = ([(True, r) for r in requests] + [(False, r) for r in responses]
            + more)


seen = set()


def message(is_request, data):
    if (is_request, data) in seen or len(data) < 2:
        return
    seen.add((is_request, data))
    cls = DefinePDU.lookupPduClass(data)
    if not cls:
        add("message", int(is_request), data, "", "")
        return
    try:
        size = cls.calculatePduSize(is_request, data)
    except (struct.error, IndexError):
        return
    if size != len(data):
        add("message", int(is_request), data, cls.__name__, size)
        return
    if cls is PDUexception:
        pdu = PDUexception(data[0], data[1], ExcCodes.ILLEGAL_FUNCTION)
    else:
        pdu = cls(is_request, 0)
    try:
        wrong = pdu.from_bytes(data)
    except (struct.error, IndexError, ModbusException):
        return
    if wrong:
        add("message", int(is_request), data, cls.__name__, size, wrong)
        return
    pdu.dev_id = data[0]
    if getattr(pdu, "more_follows", 0) not in (0, 255):
        return
    text = str(pdu)
    if hasattr(pdu, "number_of_objects"):
        pdu.number_of_objects = 0  # to_bytes() counts on from it
    try:
        back = pdu.to_bytes()
    except (struct.error, IndexError, ModbusException):
        back = b""
    if any(isinstance(v, list)
           for v in (getattr(pdu, "information", None) or {}).values()):
        back = data  # pymodbus puts the objects with the same id together
    add("message", int(is_request), data, cls.__name__, size, "", text, back)


for is_request, data in messages:
    message(is_request, data)
short = [m for m in messages if len(m[1]) < 40]
for is_request, data in short:
    message(not is_request, data)
    for cut in (2, 3, 5, len(data) - 1):
        message(is_request, data[:cut])
for _ in range(700):
    is_request, data = random.choice(short)
    data = bytearray(data)
    for _ in range(random.choice((1, 1, 2))):
        data[random.randrange(2, len(data)) if len(data) > 2 else 0] = \
            random.choice((0, 1, 2, 4, 255, random.randrange(256)))
    if random.random() < 0.3:
        data += bytes(random.randrange(256)
                      for _ in range(random.randrange(1, 5)))
    message(is_request, bytes(data))

# ---- frames ----
KINDS = {"socket": FramerType.SOCKET, "rtu": FramerType.RTU,
         "ascii": FramerType.ASCII}


def frame(kind, is_request, data, dev=0, tid=0):
    framer = FRAMER_NAME_TO_CLASS[KINDS[kind]](is_request, None)
    try:
        used, pdu = framer.handleFrame(data, dev, tid)
        result = [used, pdu if pdu else ""]
    except ModbusIOException as exc:
        result = [exc.used_len, "", exc.fcode, exc.transaction_id, exc.dev_id,
                  exc]
    except (struct.error, IndexError, ModbusException):
        return
    add("frame", kind, int(is_request), data, dev, tid, *result)


for kind in KINDS:
    framer = FRAMER_NAME_TO_CLASS[KINDS[kind]](True, None)
    for is_request, data in short[:60] + short[-70:]:
        whole = framer.intern_encode(data, 258)
        add("build", kind, data, whole)
        frame(kind, is_request, whole)
    for n in range(330):
        is_request = random.random() < 0.5
        pool = [d for r, d in short if r == is_request]
        parts = []
        for _ in range(random.randrange(1, 4)):
            tid = random.choice((0, 1, 2, 258))
            parts.append(framer.intern_encode(random.choice(pool), tid))
            if random.random() < 0.25:
                parts.append(bytes(random.randrange(256) for _ in
                                   range(random.randrange(1, 6))))
        data = bytearray(b"".join(parts))
        how = random.randrange(5)
        if how == 0:
            data = data[:random.randrange(1, len(data) + 1)]
        elif how == 1:
            data = data[random.randrange(len(data)):]
        elif how == 2:
            data[random.randrange(len(data))] = random.randrange(256)
        frame(kind, is_request, bytes(data), random.choice((0, 0, 1, 2)),
              random.choice((0, 0, 1, 258)))

# ---- values ----
T = ModbusClientMixin.DATATYPE


def convert(kind, value, shown):
    for order in ("big", "little"):
        regs = ModbusClientMixin.convert_to_registers(value, T[kind], order)
        add("convert", kind, order, shown,
            struct.pack(">%dH" % len(regs), *regs))


def bits_of(values):
    return b"".join(struct.pack(">d", v) for v in values)


for kind, values in (
        ("INT16", [0, 1, -1, 32767, -32768]), ("UINT16", [0, 1, 65535]),
        ("INT32", [0, 70000, -70000, 2**31 - 1, -2**31]),
        ("UINT32", [0, 70000, 2**32 - 1]),
        ("INT64", [0, 2**40 + 3, -2**40 - 3, 2**63 - 1, -2**63]),
        ("UINT64", [0, 2**40 + 3, 2**63 - 1])):
    for v in values:
        convert(kind, v, v)
    convert(kind, values, " ".join(str(v) for v in values))
for kind in ("FLOAT32", "FLOAT64"):
    values = [0.0, -0.0, 1.5, -21.7, 3.14159265358979, 1e-30, 3.4e38, 1e-45,
              1.401298464324817e-45, 7e-46, 1e-60, 1.1754943508222875e-38,
              3.4028235e38, float("inf"), float("-inf")]
    convert(kind, values, bits_of(values))
for text in ("abcd", "abc", "a", "zero\0", "caf\u00e9"):
    convert("STRING", text, text)
for n in (1, 8, 16, 17, 40):
    values = [random.random() < 0.5 for _ in range(n)]
    convert("BITS", values, "".join("01"[v] for v in values))
for regs in ([1, 0x8000], [0x1234, 0xFFFF, 0]):
    for order in ("big", "little"):
        back = ModbusClientMixin.convert_from_registers(
            list(regs), T.BITS, order)
        add("frombits", order, struct.pack(">%dH" % len(regs), *regs),
            "".join("01"[v] for v in back))

with OUT.open("w", encoding="ascii", newline="\n") as f:
    f.write("{ Recorded by src/modbus_goldens.py from pymodbus; do not edit. }"
            "\nconst\n  GOLDENS: array[0..%d] of string = (\n"
            % (len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 200] for j in range(0, len(row), 200)]
        f.write("    " + " +\n    ".join("'%s'" % p for p in parts)
                + (",\n" if i < len(rows) - 1 else ");\n"))
print(len(rows), "rows")
