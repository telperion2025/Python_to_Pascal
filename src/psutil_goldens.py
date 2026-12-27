#!/usr/bin/env python3
"""What psutil 7.2.2 reads out of recorded /proc and /sys folders, for
units/fpc/PsUtil.

Writes units/fpc/PsUtil/psutil_goldens.inc: the files of each folder, and what
the package makes of them. The package is copied to a temporary folder, where
its fixed paths (/sys, /dev) are changed to the recorded ones; nothing else in
it is changed.

Run on Linux: python3 src/psutil_goldens.py
"""
import collections
import ntpath
import pathlib
import ctypes
import importlib.util
import os
import random
import re
import shutil
import struct
import sys
import tempfile
import warnings
from pathlib import Path

from pascal_literals import pas

OUT = Path(__file__).resolve().parents[1] / \
    "units/fpc/PsUtil/psutil_goldens.inc"
rnd = random.Random(20261227)
rows = []
warnings.simplefilter("ignore")

TMP = Path(tempfile.mkdtemp(prefix="pygold", dir="/tmp"))
# the first number in a path is the number of the processor for psutil
ROOT = Path("/tmp/psutilgoldens")
shutil.rmtree(ROOT, ignore_errors=True)
ROOT.mkdir()

spec = importlib.util.find_spec("psutil")
shutil.copytree(Path(spec.origin).parent, TMP / "psutil",
                ignore=shutil.ignore_patterns("tests", "__pycache__"))
for name in ("_pslinux.py", "_psposix.py"):
    p = TMP / "psutil" / name
    text = p.read_text()
    text = re.sub(r"""(['"])/sys/""", rf"\1{ROOT}/sys/", text)
    text = re.sub(r"""(['"])/sys(['"])""", rf"\1{ROOT}/sys\2", text)
    text = re.sub(r"""(['"])/dev/(\{name|tty|pts)""", rf"\1{ROOT}/dev/\2",
                  text)
    p.write_text(text)
sys.path.insert(0, str(TMP))
import psutil                                               # noqa: E402
from psutil import _common, _pslinux, _psposix              # noqa: E402

assert psutil.__version__ == "7.2.2"
assert str(TMP) in psutil.__file__


def row(*fields):
    rows.append("\t".join(str(f) for f in fields))


def esc(text):
    out = []
    for c in text:
        o = ord(c)
        if c == "\\" or o < 32 or o > 126:
            out += ["\\x%02x" % b for b in
                    c.encode("utf-8", "surrogateescape")]
        else:
            out.append(c)
    return "".join(out)


def show(v):
    """One value as text, the same as in test_PsUtil.pas"""
    if v is None:
        return "None"
    if isinstance(v, bool):
        return str(v)
    if isinstance(v, int):
        return str(int(v))
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, bytes):
        return esc(v.decode("utf-8", "surrogateescape"))
    if isinstance(v, str):
        return esc(v.replace(str(ROOT), "@"))
    if isinstance(v, dict):
        return "{" + ";".join(show(k) + "=" + show(x)
                              for k, x in v.items()) + "}"
    return "(" + ",".join(show(x) for x in v) + ")"


def ask(kind, fun, *args, order=False):
    try:
        r = fun(*args)
        if order:
            r = sorted(r, key=show)
        r = show(r)
    except (psutil.Error, OSError, ValueError, RuntimeError, KeyError,
            NotImplementedError, IndexError) as e:
        r = "error: " + type(e).__name__ + ": " + \
            esc(str(e).replace(str(ROOT), "@"))
    row(kind, r)


# ---- folders ----

def new_folder(name):
    shutil.rmtree(ROOT, ignore_errors=True)
    for d in ("proc", "sys", "dev"):
        (ROOT / d).mkdir(parents=True)
    psutil.PROCFS_PATH = str(ROOT / "proc")
    row("folder", name)


def put(path, text):
    p = ROOT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(text, str):
        text = text.encode("utf-8", "surrogateescape")
    p.write_bytes(text)
    row("file", path, esc(text.decode("utf-8", "surrogateescape")))


def link(path, target):
    p = ROOT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    p.symlink_to(target.replace("@", str(ROOT)))
    row("link", path, esc(target))


def drop(path):
    p = ROOT / path
    if p.is_dir() and not p.is_symlink():
        shutil.rmtree(p)
    else:
        p.unlink()
    row("drop", path)


def fields():
    """the fields of the times are fixed when psutil is imported"""
    _pslinux._scputimes_ntuple.cache_clear()
    _pslinux.ntp.scputimes = _pslinux._scputimes_ntuple(str(ROOT / "proc"))


# ---- the processors ----

STAT = """cpu  84173 1290 30211 9218412 5512 0 1201 77 310 12
cpu0 21000 300 7500 2304000 1300 0 900 20 100 3
cpu1 21073 330 7611 2304412 1412 0 101 17 80 4
cpu2 21050 330 7550 2305000 1400 0 100 20 70 5
cpu3 21050 330 7550 2305000 1400 0 100 20 60 0
intr 14093121 9 0 0 0 0 0 0 0 1 0 0
ctxt 28104532
btime 1766800000
processes 20812
procs_running 2
procs_blocked 0
softirq 7120031 3 2210034 11 812003 0 0 14 2210021 0 1887945
"""
CPUINFO = "".join(f"""processor\t: {i}
vendor_id\t: GenuineIntel
model name\t: Intel(R) Core(TM) i7
cpu MHz\t\t: {1200.5 + 100 * i}
physical id\t: {i // 4}
siblings\t: 4
core id\t\t: {i % 2}
cpu cores\t: 2

""" for i in range(8))


def cpu_questions():
    ask("cpu_times", _pslinux.cpu_times)
    ask("per_cpu_times", _pslinux.per_cpu_times)
    ask("cpu_cores", _pslinux.cpu_count_cores)
    ask("cpu_stats", _pslinux.cpu_stats)
    ask("boot_time", _pslinux.boot_time)
    real = os.sysconf

    def sysconf(n):
        raise ValueError
    os.sysconf = sysconf
    ask("cpu_count", _pslinux.cpu_count_logical)
    os.sysconf = real


def freq_questions():
    # which function there is is decided when psutil is imported
    importlib.reload(_pslinux)
    _pslinux.get_procfs_path = lambda: str(ROOT / "proc")
    fields()
    psutil._psplatform = _pslinux
    ask("cpu_freq", _pslinux.cpu_freq)
    ask("cpu_freq_mean", psutil.cpu_freq)


new_folder("eight processors")
put("proc/stat", STAT)
put("proc/cpuinfo", CPUINFO)
fields()
cpu_questions()
freq_questions()
for i in range(8):
    put(f"sys/devices/system/cpu/cpu{i}/topology/thread_siblings_list",
        f"{i % 4},{i % 4 + 4}\n")
ask("cpu_cores", _pslinux.cpu_count_cores)
for i in range(8):
    put(f"sys/devices/system/cpu/cpu{i}/topology/core_cpus_list",
        f"{i // 2 * 2}-{i // 2 * 2 + 1}\n" if i < 6 else f"{i}\n")
ask("cpu_cores", _pslinux.cpu_count_cores)
for i in range(12):
    base = f"sys/devices/system/cpu/cpufreq/policy{i}/"
    put(base + "scaling_cur_freq", f"{1000000 + 100 * i}\n")
    put(base + "scaling_max_freq", "3400000\n")
    put(base + "scaling_min_freq", f"{800000 + i}\n")
freq_questions()
for i in range(8, 12):
    drop(f"sys/devices/system/cpu/cpufreq/policy{i}")
freq_questions()

new_folder("old kernel")
put("proc/stat", """cpu  1000 20 300 40000 50 6 7
cpu0 500 10 150 20000 25 3 4
cpu1 500 10 150 20000 25 3 3
ctxt 99
intr 1234 1 2 3
""")
put("proc/cpuinfo", "Processor : one\nprocessor : 0\nBogoMIPS : 38.40\n")
fields()
cpu_questions()
base = "sys/devices/system/cpu/cpu%d/cpufreq/"
put(base % 0 + "cpuinfo_cur_freq", "1500000\n")
put(base % 0 + "scaling_max_freq", "1800000\n")
put(base % 0 + "scaling_min_freq", "600000\n")
put(base % 1 + "scaling_max_freq", "1800000\n")
put("sys/devices/system/cpu/cpu1/online", "0\n")
freq_questions()
put("sys/devices/system/cpu/cpu1/online", "1\n")
freq_questions()
put("proc/cpuinfo", "machine : none\n")
cpu_questions()
put("proc/cpuinfo", "physical id : 0\n")
ask("cpu_cores", _pslinux.cpu_count_cores)

T = _pslinux.ntp.scputimes
for _ in range(60):
    a = [rnd.randrange(0, 100000) / 100 for _ in range(10)]
    b = [x + rnd.choice([0, 0.01, 0.5, 3, 77.77, -5, 1000]) *
         rnd.random() for x in a]
    # the times are whole hundredths
    b = [round(x, 2) for x in b]
    new_folder("busy")
    put("proc/stat", "cpu  1 2 3 4 5 6 7 8 9 10\nbtime 1\n")
    fields()
    T = _pslinux.ntp.scputimes
    times = [T(*a), T(*b)]
    psutil._psplatform = type("P", (), {
        "cpu_times": staticmethod(lambda: times[-1]),
        "per_cpu_times": staticmethod(lambda: [times[-1]])})
    psutil._last_cpu_times[psutil.threading.current_thread().ident] = \
        times[0]
    psutil._last_cpu_times_2[psutil.threading.current_thread().ident] = \
        times[0]
    del rows[-2:]
    row("percent", show(a), show(b), show(psutil.cpu_percent()),
        show(psutil.cpu_times_percent()))

# the same with the fields of Windows
LT = psutil._ntp.scputimes
psutil._ntp.scputimes = collections.namedtuple(
    "scputimes", "user system idle interrupt dpc")
psutil.LINUX = False
for _ in range(40):
    a = [rnd.randrange(0, 100000) / 100 for _ in range(5)]
    b = [round(x + rnd.choice([0, 0.01, 0.5, 3, 77.77, -5, 1000]) *
               rnd.random(), 2) for x in a]
    times = [psutil._ntp.scputimes(*a), psutil._ntp.scputimes(*b)]
    for last in (psutil._last_cpu_times, psutil._last_cpu_times_2):
        last[psutil.threading.current_thread().ident] = times[0]
    row("percent_win", show(a), show(b), show(psutil.cpu_percent()),
        show(psutil.cpu_times_percent()))
psutil._ntp.scputimes = LT
psutil.LINUX = True
psutil._psplatform = _pslinux

# ---- convert_dos_path of _pswindows.py, which only Windows can import ----

with open(pathlib.Path(psutil.__file__).parent / "_pswindows.py") as f:
    text = f.read()
text = text[text.index("def convert_dos_path"):]
text = text[:text.index("@memoize")]
DRIVES = {"\\Device\\HarddiskVolume1": "C:",
          "\\Device\\HarddiskVolume12": "D:"}
space = {"os": type("os", (), {"path": ntpath}),
         "cext": type("cext", (), {"QueryDosDevice": staticmethod(
             lambda s: DRIVES.get(s, ""))})}
exec(text, space)
for path in (
        "\\Device\\HarddiskVolume1\\Windows\\systemew\\file.txt",
        "\\Device\\HarddiskVolume12\\a", "\\Device\\HarddiskVolume1",
        "\\Device\\HarddiskVolume1\\", "\\Device\\HarddiskVolume3\\x\\y",
        "\\??\\C:\\Windows\\Temp", "\\??\\C:", "\\\\server\\share\\f",
        "\\??\\UNC\\server\\share\\dir\\f.txt", "\\??\\UNC\\server\\share",
        "\\Device\\Mup\\server\\share\\dir\\f.txt", "\\Device\\Mup\\server",
        "\\Device\\NamedPipe\\abc", "\\Device", "\\", "Registry"):
    row("dos_path", path, space["convert_dos_path"](path))

# ---- memory ----

MEMINFO = """MemTotal:       16303428 kB
MemFree:         1203312 kB
MemAvailable:    9102344 kB
Buffers:          702120 kB
Cached:          7012088 kB
SwapCached:         1020 kB
Active:          6201200 kB
Inactive:        5210400 kB
Active(anon):    3120000 kB
Inactive(anon):   800000 kB
Active(file):    3081200 kB
Inactive(file):  4410400 kB
SwapTotal:       2097148 kB
SwapFree:        1897148 kB
Dirty:               300 kB
Shmem:            412000 kB
Slab:             902000 kB
SReclaimable:     702000 kB
SUnreclaim:       200000 kB
HugePages_Total:       0
"""
ZONEINFO = """Node 0, zone      DMA
  pages free     3840
        min      16
        low      20
        high     24
Node 0, zone   Normal
  pages free     290000
        min      14000
        low      21000
        high     28000
        low_wmark_x 5
"""
VMSTAT = "nr_free_pages 1\npswpin 1201\npswpout 80431\npgfault 5\n"


def memory(info, **changes):
    text = info
    for key, value in changes.items():
        key = key.replace("__", ":").replace("_file", "(file)")
        text = re.sub(rf"(?m)^{re.escape(key)}:.*\n",
                      "" if value is None else f"{key}:  {value} kB\n", text)
    put("proc/meminfo", text)
    ask("virtual_memory", _pslinux.virtual_memory)
    ask("missing", missing)
    ask("swap_memory", _pslinux.swap_memory)


def missing():
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter("always")
        _pslinux.virtual_memory()
    if not w:
        return ()
    return str(w[0].message).split(" memory stats")[0].split(", ")


new_folder("memory")
memory(MEMINFO)
put("proc/vmstat", VMSTAT)
memory(MEMINFO)
memory(MEMINFO, MemAvailable=None)
put("proc/zoneinfo", ZONEINFO)
memory(MEMINFO, MemAvailable=None)
memory(MEMINFO, MemAvailable=0)
memory(MEMINFO, MemAvailable=99999999)
memory(MEMINFO, MemAvailable=None, Active_file=None)
memory(MEMINFO, MemAvailable=None, SReclaimable=100, Active_file=3000,
       Inactive_file=1000)
memory(MEMINFO, MemAvailable=None, MemFree=10, SReclaimable=100,
       Active_file=3000, Inactive_file=1000)
memory(MEMINFO, Buffers=None)
memory(MEMINFO, Buffers=None, Cached=None, Shmem=None, Active=None,
       Inactive=None, Slab=None)
memory(MEMINFO.replace("Shmem", "MemShared"))
memory(MEMINFO, MemFree=None)
memory(MEMINFO, MemTotal=None)
memory(MEMINFO.replace("Inactive: ", "Inact_dirty: 10 kB\nInact_clean: 20 kB\n"
                       "Inact_laundry: "))
memory(MEMINFO, SwapTotal=0, SwapFree=0)
put("proc/vmstat", "pswpin 5\n")
memory(MEMINFO)
for _ in range(25):
    total = rnd.randrange(1000, 10 ** 8)
    free = rnd.randrange(total)
    memory(MEMINFO, MemTotal=total, MemFree=free,
           MemAvailable=rnd.choice([None, rnd.randrange(total)]),
           Active_file=rnd.randrange(total),
           Inactive_file=rnd.randrange(total),
           SReclaimable=rnd.randrange(total // 10 + 1),
           SwapFree=rnd.randrange(2097148))

# ---- disks ----


def disk_questions():
    ask("disk_io_all", lambda: psutil.disk_io_counters(True, False))
    ask("disk_io", lambda: psutil.disk_io_counters(False, False))
    ask("partitions", lambda: _pslinux.disk_partitions(False))
    ask("partitions_all", lambda: _pslinux.disk_partitions(True))


def root_device(major, minor):
    f = _pslinux.RootFsDeviceFinder()
    f.major, f.minor = major, minor
    try:
        r = show(f.find())
    except OSError as e:
        r = type(e).__name__
    row("root_device", major, minor, r)


new_folder("disks")
put("proc/diskstats",
    "   8       0 sda 101 5 2000 30 40 6 800 70 0 90 100 0 0 0 0 0 0\n"
    "   8       1 sda1 100 5 1990 30 40 6 800 70 0 90 100 0 0 0 0\n"
    " 259       0 nvme0n1 7 8 9 10 11 12 13 14 15 16 17\n"
    " 259       1 nvme0n1p1 1 2 3 4\n"
    " 104       0 cciss/c0d0 1 1 1 1 1 1 1 1 1 1 1\n"
    "   3     0   8 hda 2 3 4 5 6 7 8 9 10 11 12\n")
put("sys/block/sda/stat", "1\n")
put("sys/block/nvme0n1/stat", "1\n")
put("sys/block/cciss!c0d0/stat", "1\n")
put("proc/filesystems", "nodev\tsysfs\nnodev\ttmpfs\n\text4\nnodev\tzfs\n"
    "\tvfat\nnodev\tproc\n\tbtrfs\n")
put("proc/self/mounts",
    "sysfs /sys sysfs rw,nosuid 0 0\n"
    "# a comment\n"
    "/dev/sda1 / ext4 rw,relatime,errors=remount-ro 0 1\n"
    "/dev/sdb1 /media/my\\040disk\\011x vfat rw 0 0\n"
    "tank /tank zfs rw 0 0\n"
    "none /none ext4 rw 0 0\n"
    "tmpfs /run tmpfs rw,size=10% 0 0\n"
    "/dev/mapper/a\\134b /mnt/b btrfs ro 0 0\n"
    "/dev/short /mnt/short ext4\n")
disk_questions()
put("proc/diskstats", "   8       0 sda 1 2 3 4 5 6 7 8\n")
ask("disk_io_all", lambda: psutil.disk_io_counters(True, False))
put("proc/diskstats", "")
ask("disk_io_all", lambda: psutil.disk_io_counters(True, False))
ask("disk_io", lambda: psutil.disk_io_counters(False, False))
drop("proc/diskstats")
drop("sys/block")
ask("disk_io_all", lambda: psutil.disk_io_counters(True, False))
put("sys/block/vda/stat", " 1 2 3 4 5 6 7 8 9 10 11 0 0 0 0 0 0\n")
put("sys/block/vda/vda1/stat", " 11 12 13 14 15 16 17 18 19 20 21\n")
put("sys/block/vda/queue/depth", "2\n")
ask("disk_io_all", lambda: psutil.disk_io_counters(True, False))
ask("disk_io", lambda: psutil.disk_io_counters(False, False))

root_device(8, 1)
put("proc/partitions", "major minor  #blocks  name\n\n   8        0  1000 sda\n"
    "   8        1  900 sda1\n   x        1  900 sdx\n   8  2\n")
root_device(8, 1)
put("dev/sda1", "")
put("dev/dm-3", "")
put("dev/loop7", "")
root_device(8, 1)
root_device(8, 5)
put("sys/dev/block/253:3/uevent", "MAJOR=253\nMINOR=3\nDEVNAME=\n"
    "DEVNAME=dm-3\nDEVTYPE=disk\n")
root_device(253, 3)
put("sys/class/block/loop7/dev", "7:7\n")
put("sys/class/block/loop8/dev", "7:8\n")
root_device(7, 7)
root_device(7, 8)

for flags in (0, 1, 2, 0o100000, 0o100001, 0o100002, 0o102001, 0o102002,
              0o2000, 0o1101, 0o2101, 3):
    ask("mode\t%d" % flags, _pslinux.file_flags_to_mode, flags)

# ---- the network ----

DEV = """Inter-|   Receive                                                |  Transmit
 face |bytes    packets errs drop fifo frame compressed multicast|bytes    packets errs drop fifo colls carrier compressed
    lo: 1012345   10123    0    0    0     0          0         0  1012345   10123    0    0    0     0       0          0
  eth0:98765432100 7654321    1    2    3     4          5        66 1234567890 2345678    7    8    9    10      11         12
eth0:1: 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16
"""
HEAD = "  sl  local_address rem_address   st tx_queue rx_queue tr tm->when" \
    " retrnsmt   uid  timeout inode\n"


def sock(i, a, b, status, inode, tail=" 1 0000 100 0 0 10 0"):
    return f"{i:4d}: {a} {b} {status:02X} 00000000:00000000 00:00000000" \
        f" 00000000  1000        0 {inode}{tail}\n"


def ip4():
    return "%08X:%04X" % (rnd.choice([0, 0x0100007F, rnd.getrandbits(32)]),
                          rnd.choice([0, 22, 80, rnd.randrange(65536)]))


def ip6():
    return "%s:%04X" % (rnd.choice([
        "0" * 32, "0" * 24 + "01000000", "0000000000000000FFFF00000100007F",
        "%032X" % rnd.getrandbits(128), "B80D01200000000067452301EFCDAB89",
        "%08X" % rnd.getrandbits(32) + "0" * 24]),
        rnd.choice([0, 443, rnd.randrange(65536)]))


new_folder("network")
put("proc/net/dev", DEV)
ask("net_io_all", lambda: psutil.net_io_counters(True, False))
ask("net_io", lambda: psutil.net_io_counters(False, False))
put("proc/net/tcp", HEAD + "".join(
    sock(i, ip4(), ip4(), i % 11 + 1, 5000 + i) for i in range(22)))
put("proc/net/tcp6", HEAD + "".join(
    sock(i, ip6(), ip6(), i % 11 + 1, 6000 + i) for i in range(22)))
put("proc/net/udp", HEAD + "".join(
    sock(i, ip4(), ip4(), 7, 7000 + i) for i in range(8)))
put("proc/net/udp6", HEAD + "".join(
    sock(i, ip6(), ip6(), 7, 8000 + i) for i in range(8)))
put("proc/net/unix",
    "Num       RefCount Protocol Flags    Type St Inode Path\n"
    "ffff9f: 00000002 00000000 00010000 0001 01 9000 /run/dbus/socket\n"
    "ffff9e: 00000002 00000000 00000000 0002 01 9001\n"
    "ffff9d: 00000003 00000000 00000000 0001 03 9002 @/tmp/.X11-unix/X0\n"
    "ffff9c: 00000003 00000000 00000000 0001 03 9003 /a path\n"
    "junk\n"
    "ffff9b: 00000003 00000000 00000000 0005 03 9004\n")
for pid, fds in {10: {3: 5000, 4: 5001, 7: 6003, 9: 9000, 12: 9000},
                 11: {0: 7001, 1: 8002, 2: 9002, 30: 5009, 31: 6010},
                 12: {5: 1}}.items():
    put(f"proc/{pid}/stat", f"{pid} (net) S 1\n")
    for fd, inode in fds.items():
        link(f"proc/{pid}/fd/{fd}", f"socket:[{inode}]")
    link(f"proc/{pid}/fd/99", "/dev/null")
(ROOT / "proc/13/fd").mkdir(parents=True)
row("dir", "proc/13/fd")
KINDS = ["all", "tcp", "tcp4", "tcp6", "udp", "udp4", "udp6", "inet",
         "inet4", "inet6", "unix"]


def net(kind, pid=None):
    r = _pslinux._net_connections.retrieve(kind, pid)
    return [tuple(c)[:3] + (tuple(c.laddr) if c.family != 1 else
                            (c.laddr,), tuple(c.raddr), c.status,
                            pid if pid else c.pid) for c in r]


for kind in KINDS:
    ask("net\t" + kind, lambda: net(kind), order=True)
    for pid in (10, 11, 12, 13):
        ask(f"net_of\t{pid}\t{kind}", lambda: net(kind, pid), order=True)
drop("proc/net/tcp6")
ask("net\ttcp", lambda: net("tcp"), order=True)
put("proc/net/tcp", HEAD + "   0: 0100007F:0016 00000000:0000 0A\n")
ask("net\ttcp4", lambda: net("tcp4"), order=True)
put("proc/net/unix", "Num\nffff9f: 00000002 1 2\n")
ask("net\tunix", lambda: net("unix"), order=True)
psutil._psplatform = _pslinux

# ---- counters that wrap ----


def wrap_steps():
    w = _common._WrapNumbers()
    row("wrap_new")
    names = ["disk1", "disk2", "disk3"]
    values = {n: [rnd.randrange(100) for _ in range(3)] for n in names}
    for _ in range(12):
        for n in list(values):
            values[n] = [rnd.randrange(x + 1) if rnd.random() < 0.2
                         else x + rnd.randrange(30) for x in values[n]]
        if rnd.random() < 0.25 and len(values) > 1:
            del values[rnd.choice(list(values))]
        elif rnd.random() < 0.4:
            values.setdefault(rnd.choice(names),
                              [rnd.randrange(50) for _ in range(3)])
        given = {n: tuple(v) for n, v in values.items()}
        row("wrap", show(given), show(w.run(given, "x")))


for _ in range(20):
    wrap_steps()

# ---- sensors ----


def temps(fahrenheit=False):
    return [(k, *t) for k, ts in
            psutil.sensors_temperatures(fahrenheit).items() for t in ts]


def fans():
    return [(k, *t) for k, ts in psutil.sensors_fans().items() for t in ts]


def sensor_questions():
    ask("temperatures", temps)
    ask("fahrenheit", temps, True)
    ask("fans", fans)


new_folder("sensors")
sensor_questions()
H = "sys/class/hwmon/hwmon"
put(H + "0/name", "acpitz\n")
put(H + "0/temp1_input", "47000\n")
put(H + "0/temp1_crit", "103000\n")
put(H + "1/name", "coretemp\n")
for i, (label, cur, hi, crit) in enumerate([
        ("Physical id 0", "52000", "100000", "100000"),
        ("Core 0", "50500", "0", "100000"), ("Core 1", "49333", None, None),
        ("Core 2", "x", None, None), ("Core 10", "-1500", "bad", "90000"),
        (None, "51000", "80000", "0")], 1):
    put(H + f"1/temp{i}_input", cur + "\n")
    if label:
        put(H + f"1/temp{i}_label", label + "\n")
    if hi:
        put(H + f"1/temp{i}_max", hi + "\n")
    if crit:
        put(H + f"1/temp{i}_crit", crit + "\n")
put(H + "2/device/name", "nouveau\n")
put(H + "2/device/temp1_input", "38000\n")
put(H + "2/device/fan1_input", "900\n")
put(H + "3/temp1_input", "38000\n")
put(H + "4/name", "acpitz\n")
put(H + "4/temp1_input", "20000\n")
sensor_questions()
put(H + "5/name", "thinkpad\n")
put(H + "5/fan1_input", "3500\n")
put(H + "5/fan2_input", "0\n")
put(H + "5/fan2_label", "Rear fan\n")
put(H + "5/fan3_label", "gone\n")
sensor_questions()
put(H + "6/fan1_input", "1\n")
ask("fans", fans)

new_folder("coretemp only")
put("sys/devices/platform/coretemp.0/hwmon/hwmon0/temp1_input", "40000\n")
put("sys/devices/platform/coretemp.0/hwmon/hwmon0/name", "coretemp\n")
put("sys/class/thermal/thermal_zone0/temp", "40000\n")
put("sys/class/thermal/thermal_zone0/type", "zone\n")
sensor_questions()

new_folder("thermal")
Z = "sys/class/thermal/thermal_zone"
put(Z + "0/temp", "48312\n")
put(Z + "0/type", "cpu-thermal\n")
put(Z + "0/trip_point_0_type", "critical\n")
put(Z + "0/trip_point_0_temp", "110000\n")
put(Z + "0/trip_point_0_hyst", "0\n")
put(Z + "1/temp", "31000\n")
put(Z + "1/type", "gpu\n")
put(Z + "1/trip_point_0_type", "high\n")
put(Z + "1/trip_point_0_temp", "70000\n")
put(Z + "2/temp", "31000\n")
put(Z + "2/type", "gpu\n")
put(Z + "2/trip_point_0_type", "critical\n")
put(Z + "2/trip_point_0_temp", "none\n")
put(Z + "3/type", "no temp\n")
put(Z + "4/temp", "1000\n")
put(Z + "4/type", "other\n")
put(Z + "4/trip_point_0_type", "passive\n")
put(Z + "4/trip_point_0_temp", "5000\n")
sensor_questions()


def battery(**files):
    row("folder", "battery")
    shutil.rmtree(ROOT)
    for d in ("proc", "sys", "dev"):
        (ROOT / d).mkdir(parents=True)
    for name, text in files.items():
        put("sys/class/power_supply/" +
            name.replace("__", "/"), str(text) + "\n")
    ask("battery", psutil.sensors_battery)


battery()
battery(AC__online=1)
battery(BAT0__energy_now=30000, BAT0__energy_full=50000,
        BAT0__power_now=10000, AC0__online=0)
battery(BAT0__energy_now=30000, BAT0__energy_full=50000,
        BAT0__power_now=10000, AC__online=1)
battery(BAT0__energy_now=30000, BAT0__energy_full=0, BAT0__power_now=0,
        BAT0__status="Discharging")
battery(BAT1__charge_now=1234, BAT1__charge_full=4321, BAT1__current_now=-77,
        BAT1__status="Discharging", BAT2__charge_now=1)
battery(BAT0__capacity=77, BAT0__status="Charging")
battery(BAT0__capacity=100, BAT0__status="Full")
battery(BAT0__capacity=100, BAT0__status="Unknown")
battery(BAT0__capacity=50, BAT0__time_to_empty_now=30,
        BAT0__status="Discharging")
battery(BAT0__capacity=50, BAT0__time_to_empty_now=-3)
battery(BAT0__status="Charging")
battery(macsmc_battery__capacity=12)
battery(BAT0__energy_now=1, BAT0__energy_full=3, BAT0__power_now=7)

# ---- users ----


def users(entries):
    data = b""
    for kind, pid, line, user, host, sec in entries:
        data += struct.pack("<hxxi32s4s32s256shhiii16s20s", kind, pid,
                            line.encode(), b"x", user.encode(),
                            host.encode(), 0, 0, 0, sec, 5, b"", b"")
    put("proc/utmp", data)
    libc = ctypes.CDLL(None)
    libc.utmpxname(str(ROOT / "proc/utmp").encode())
    ask("users", _pslinux.users)
    libc.utmpxname(b"/var/run/utmp")


new_folder("users")
users([(2, 0, "~", "reboot", "6.8.0", 1766800000),
       (7, 812, "tty1", "anna", "", 1766800100),
       (7, 900, "tty7", "bert", ":0", 1766800200),
       (7, 901, "", "carl", ":0.0", 1766800201),
       (8, 902, "pts/0", "gone", "", 1766800202),
       (7, 2000, "pts/1", "dora", "192.168.1.20", 1766800300),
       (7, 2001, "p" * 31, "u" * 31, "h" * 255, 2147483647)])

# ---- processes ----

SMAPS = """00400000-0048b000 r-xp 00000000 fd:03 960637                             /bin/bash
Size:                556 kB
KernelPageSize:        4 kB
Rss:                 500 kB
Pss:                 250 kB
Pss_Dirty:             3 kB
Shared_Clean:        400 kB
Shared_Dirty:          8 kB
Private_Clean:        88 kB
Private_Dirty:         4 kB
Referenced:          500 kB
Anonymous:             4 kB
Swap:                 12 kB
SwapPss:               2 kB
VmFlags: rd ex mr mw me dw sd
0068a000-0068b000 r--p 0008a000 fd:03 960637                             /bin/bash
Size:                  4 kB
Rss:                   4 kB
Pss:                   4 kB
Private_Dirty:         4 kB
VmFlags:
7ffd1000-7ffd2000 rw-p 00000000 00:00 0
Size:                  4 kB
Rss:                   0 kB
7ffd3000-7ffd4000 rw-p 00000000 00:00 0                                  [stack]
Size:                136 kB
Rss:                  24 kB
Private_Hugetlb:       7 kB
Swap:                  1 kB
7fff0000-7fff1000 r--p 00000000 fd:03 77                 /tmp/my lib.so (deleted)
Size:                  8 kB
Rss:                   8 kB
Private_Clean:         8 kB
"""
ROLLUP = """00400000-7ffd2000 ---p 00000000 00:00 0                          [rollup]
Rss:                1884 kB
Pss:                 385 kB
Pss_Dirty:            68 kB
Shared_Clean:       1696 kB
Private_Clean:       120 kB
Private_Dirty:        68 kB
Private_Hugetlb:       0 kB
Swap:                  5 kB
SwapPss:               5 kB
"""
STATUS = """Name:\tbash
State:\tS (sleeping)
Tgid:\t%d
Pid:\t%d
PPid:\t1
Uid:\t0\t1001\t1002\t1003
Gid:\t2000\t2001\t2002\t2003
Threads:\t%d
Cpus_allowed_list:\t%s
voluntary_ctxt_switches:\t150
nonvoluntary_ctxt_switches:\t545
"""
IO = "rchar: 323934931\nwchar: 323929600\nsyscr: 632687\nsyscw: 632675\n" \
    "read_bytes: 4096\nwrite_bytes: 323932160\ncancelled_write_bytes: 0\n"


def stat_line(pid, name, state="S", ppid=1, tty=34816, short=False,
              start=7000):
    numbers = [ppid, pid, pid, tty, pid, 4194560, 1, 2, 3, 4,
               rnd.randrange(99999), rnd.randrange(99999), rnd.randrange(999),
               rnd.randrange(999), 20, 0, 1, 0, start] + \
        [rnd.randrange(9999) for _ in range(16)] + [3, 0, 0, 555, 0, 0]
    if short:
        numbers = numbers[:37]
    return f"{pid} ({name}) {state} " + " ".join(map(str, numbers)) + "\n"


METHODS = ["name", "exe", "cmdline", "environ", "terminal", "io_counters",
           "cpu_times", "cpu_num", "create_time", "memory_info",
           "memory_full_info", "maps", "cwd", "num_ctx_switches",
           "num_threads", "threads", "status", "open_files", "num_fds",
           "ppid", "uids", "gids", "eligible_cpus"]


def process_questions(pid):
    for name in METHODS:
        p = _pslinux.Process(pid)
        p._name = "shown"
        if name == "maps":
            ask(f"of\t{pid}\tmaps", p.memory_maps)
        elif name == "eligible_cpus":
            ask(f"of\t{pid}\t{name}", p._get_eligible_cpus)
        elif name in ("open_files",):
            ask(f"of\t{pid}\t{name}", getattr(p, name), order=True)
        else:
            ask(f"of\t{pid}\t{name}", getattr(p, name))


def full_name(pid):
    ask(f"full_name\t{pid}", lambda: psutil.Process(pid).name())
    ask(f"grouped\t{pid}",
        lambda: [tuple(m) for m in psutil.Process(pid).memory_maps()])


new_folder("processes")
put("proc/stat", STAT)
_psposix.get_terminal_map.cache_clear()


def process(pid, name, **kw):
    b = f"proc/{pid}/"
    put(b + "stat", stat_line(pid, name, **kw))
    put(b + "status", STATUS % (pid, pid, rnd.randrange(1, 40),
                                rnd.choice(["0-3", "0-255", "2", "0,4-7"])))
    put(b + "statm", " ".join(str(rnd.randrange(99999)) for _ in range(7)) +
        "\n")
    put(b + "io", IO)
    put(b + "smaps", SMAPS)
    put(b + "cmdline", name + "\0-x\0\0")
    put(b + "environ", "A=1\0B=two=2\0=C\0D\0A=3\0E=\0\0F=6\0")
    # psutil looks for the first ")" of a thread, the port for the last one
    put(b + f"task/{pid}/stat", stat_line(pid, name.replace(")", "]")))
    put(b + f"task/{pid + 9}/stat", stat_line(pid + 9, "a thread"))


put("proc/files/plain", "text")
process(50, "bash")
put("proc/50/smaps_rollup", ROLLUP)
link("proc/50/exe", "/usr/bin/some (deleted)")
link("proc/50/cwd", "@/proc/files")
for fd, (target, flags, pos) in {
        0: ("/dev/null", "02", 0), 1: ("pipe:[333]", "01", 0),
        3: ("@/proc/files/plain", "0100000", 17),
        4: ("@/proc/files/plain", "0102001", 0),
        5: ("@/proc/files/plain", "0102002", 99999999999),
        6: ("@/proc/files/plain", "0100002", 1),
        7: ("@/proc/files/gone (deleted)", "0100002", 1),
        8: ("@/proc/files", "0200000", 0),
        10: ("@/proc/files/plain (deleted)", "0100001", 5)}.items():
    link(f"proc/50/fd/{fd}", target)
    put(f"proc/50/fdinfo/{fd}", f"pos:\t{pos}\nflags:\t{flags}\nmnt_id:\t1\n")
process(51, "Web Content) (x", state="R", ppid=50, short=True)
put("proc/51/cmdline", "/usr/lib/firefox -content tab")
put("proc/51/environ", "")
put("proc/51/io", "rchar: 1\n\nnonsense\nwchar: 2\n")
process(52, "gnome-keyring-d", state="D", ppid=1)
put("proc/52/cmdline", "/usr/bin/gnome-keyring-daemon\0--start\0")
put("proc/52/io", "")
process(53, "kworker/0:1", state="I", ppid=2)
put("proc/53/cmdline", "")
put("proc/53/smaps", "")
process(54, "dead", state="Z", ppid=50)
put("proc/54/cmdline", "")
put("proc/54/smaps", "")
drop("proc/54/statm")
process(55, "gnome-keyring-d", state="t")
put("proc/55/cmdline", "other title\0")
put("proc/55/smaps", "00400000-0048b000 r-xp 0 fd:03 9 /bin/x\nRss: many\n")
process(56, "a-name-of-sixteen", state="?")
put("proc/56/status", "Name:\tx\n")
put("proc/56/statm", "1 2 3\n")
for pid in (50, 51, 52, 53, 54, 55, 56, 57):
    process_questions(pid)
    full_name(pid)
ask("pids", lambda: sorted(_pslinux.pids()))
ask("ppid_map", lambda: sorted(_pslinux.ppid_map().items()))

# ---- errors, and a few functions ----

for cls, *args in [
        (psutil.NoSuchProcess, 7), (psutil.NoSuchProcess, 7, "nm"),
        (psutil.NoSuchProcess, 0, "it's", "gone"),
        (psutil.ZombieProcess, 7), (psutil.ZombieProcess, 7, "nm", 3),
        (psutil.ZombieProcess, 7, None, 3, "text"),
        (psutil.AccessDenied, 7), (psutil.AccessDenied, 7, "nm"),
        (psutil.AccessDenied, 7, None, "no"),
        (psutil.TimeoutExpired, 2.5), (psutil.TimeoutExpired, 2.5, 7),
        (psutil.TimeoutExpired, 0.0, 7, "nm")]:
    e = cls(*args)
    a = (args + [None] * 4)[:4]
    row("exception", cls.__name__, *[show(x) for x in a], esc(str(e)),
        esc(repr(e)))
for block in ("", "\0", "A=1\0\0", "A=1", "A=1\0B", "=x\0Path=c:\\\0path=2\0",
              "a=b=c\0\0d=e\0", "\0A=1\0", "NO\0Y=1\0"):
    _common.WINDOWS = False
    a = show(_common.parse_environ_block(block))
    _common.WINDOWS = True
    row("environ", esc(block), a, show(_common.parse_environ_block(block)))
    _common.WINDOWS = False
for _ in range(40):
    a, b = rnd.randrange(10 ** rnd.randrange(1, 13)), \
        rnd.randrange(10 ** rnd.randrange(1, 13))
    row("usage_percent", a, b, show(_common.usage_percent(a, b, 1)))
row("usage_percent", 5, 0, show(_common.usage_percent(5, 0, 1)))

with open(OUT, "w", encoding="ascii", newline="\n") as f:
    f.write("{ made by src/psutil_goldens.py with psutil 7.2.2 }\n"
            f"  PsRowCount = {len(rows)};\n"
            f"  PsRows: array[0..{len(rows) - 1}] of string = (\n")
    f.write(",\n".join("    " + pas(r) for r in rows))
    f.write(");\n")
shutil.rmtree(TMP)
shutil.rmtree(ROOT)
print(len(rows), "rows")
