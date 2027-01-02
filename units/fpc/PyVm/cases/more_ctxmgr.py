# context managers: with statement edge cases
class CM:
    def __init__(self, n):
        self.n = n
    def __enter__(self):
        print('enter', self.n)
        return self.n * 10
    def __exit__(self, et, ev, tb):
        print('exit', self.n, et.__name__ if et else None)
        return False
for n in range(0, 6):
    with CM(n) as v:
        print('body', n, v)
for n in range(0, 6):
    try:
        with CM(n) as v:
            print('body', n, v)
            raise ValueError(n)
    except ValueError:
        print('caught', n)
class CMSuppress:
    def __init__(self, n):
        self.n = n
    def __enter__(self):
        return self.n
    def __exit__(self, et, ev, tb):
        print('suppress exit', self.n, et.__name__ if et else None)
        return True
for n in range(0, 6):
    with CMSuppress(n) as v:
        print('body', n, v)
        raise ValueError(n)
    print('after', n)
for n in range(0, 6):
    with CM(n) as a, CM(n + 100) as b:
        print('multi', n, a, b)
for n in range(0, 6):
    with CM(n) as f:
        print("file", n, "ok")
    print("closed", n, "ok")
for n in range(0, 6):
    print('ctx else', n, end=' ')
    with CM(n) as v:
        pass
    print('done', v)
