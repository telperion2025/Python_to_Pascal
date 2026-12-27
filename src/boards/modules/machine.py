# a made-up board: every pin keeps its level; pin 3 is wired to pin 2
_lv = {}
class Pin:
    IN = 0; OUT = 1; OPEN_DRAIN = 2; PULL_UP = 1; PULL_DOWN = 2
    def __init__(self, id, mode=-1, pull=-1, value=None):
        self.id = id; self.mode = mode; self.pull = pull
        if pull == 1: _lv.setdefault(id, 1)
        if value is not None: self.value(value)
    def value(self, v=None):
        if v is None: return _lv.get(2 if self.id == 3 else self.id, 0)
        _lv[self.id] = 1 if v else 0
class ADC:
    def __init__(self, p, **k): self.p = p
    def read_u16(self): return 32768
class PWM:
    def __init__(self, p, freq=0, duty_u16=0):
        self.p = p; self.f = freq; self.d = duty_u16
    def freq(self, f=None):
        if f is None: return self.f
        self.f = f
    def duty_u16(self, d=None):
        if d is None: return self.d
        self.d = d
    def deinit(self): pass
_mem = bytearray(range(256))
class _Bus:
    def __init__(self, *a, **k): self.at = 0
    def scan(self): return [80]
    def writeto(self, a, b, stop=True):
        if a != 80: raise OSError(19)
        self.at = b[0]
        for x in b[1:]: _mem[self.at] = x; self.at += 1
        return len(b)
    def readfrom(self, a, n):
        if a != 80: raise OSError(19)
        r = bytes(_mem[self.at:self.at + n]); self.at += n; return r
class I2C(_Bus): pass
class SoftI2C(_Bus): pass
class SPI:
    def __init__(self, *a, **k): pass
    def write_readinto(self, w, r):
        for i in range(len(w)): r[i] = w[i] ^ 255
def reset(): raise SystemExit
def unique_id(): return b'\x01\x02'
