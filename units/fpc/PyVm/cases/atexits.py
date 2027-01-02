import atexit

print('main start')


def show(tag):
    print('exit func', tag)


def with_kwargs(a, b=0):
    print('exit kwargs', a, b)


def removed():
    print('exit removed NEVER')


atexit.register(show, 'first')
atexit.register(show, 'second')
atexit.register(with_kwargs, 1, b=2)
atexit.register(removed)
atexit.unregister(removed)

print('callbacks', atexit._ncallbacks())
print('main end')
