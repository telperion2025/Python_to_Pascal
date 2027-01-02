import contextlib
@contextlib.contextmanager
def cm(x):
    try: yield x
    except KeyError as e: print('caught', e)
    finally: print('fin')
with cm(3) as q: print(q); raise KeyError('k')
with contextlib.suppress(ValueError), contextlib.nullcontext(4) as z: print(z); int('x')
import io
b=io.StringIO()
with contextlib.redirect_stdout(b): print('hid')
print(repr(b.getvalue()))
with contextlib.ExitStack() as st: st.callback(print,'cb'); st.enter_context(cm(1))
