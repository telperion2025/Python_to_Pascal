_l = {}
class _P:
    def __init__(s, n): s.n = n
    def write_digital(s, v):
        if v not in (0, 1): raise ValueError('value must be 0 or 1')
        _l[s.n] = v
    def read_digital(s): return _l.get(s.n, 0)
    def read_analog(s): return 512
    def write_analog(s, v): _l[s.n] = v
    def set_analog_period_microseconds(s, u): pass
    def set_pull(s, p): pass
    PULL_UP = 1; PULL_DOWN = 2; NO_PULL = 0
for _i in list(range(17)) + [19, 20]: globals()['pin%d' % _i] = _P(_i)
class _D:
    def scroll(s, t, wait=True): pass
    def show(s, t): _l['show'] = str(t)
    def clear(s): _l['show'] = ''
display = _D()
class _B:
    def is_pressed(s): return False
    def was_pressed(s): return True
button_a = _B(); button_b = _B()
class _A:
    def get_values(s): return (12, -34, -1020)
accelerometer = _A()
def temperature(): return 23
from machine import _Bus
i2c = _Bus()
i2c.read = lambda a, n, repeat=False: i2c.readfrom(a, n)
i2c.write = lambda a, b, repeat=False: i2c.writeto(a, b) and None
