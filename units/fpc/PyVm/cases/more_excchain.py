# exception chaining: raise from, __cause__, __context__
for n in range(0, 6):
    try:
        try:
            raise ValueError('inner ' + str(n))
        except ValueError as e:
            raise KeyError('outer ' + str(n)) from e
    except KeyError as e:
        print('chain', n, type(e).__name__, str(e))
        print('cause', n, type(e.__cause__).__name__, str(e.__cause__))
        print('context', n, type(e.__context__).__name__)
        print('suppress', n, e.__suppress_context__)
for n in range(0, 6):
    try:
        try:
            raise ValueError('inner ' + str(n))
        except ValueError:
            raise KeyError('outer ' + str(n)) from None
    except KeyError as e:
        print('from none', n, e.__cause__, e.__suppress_context__)
for n in range(0, 6):
    try:
        try:
            raise ValueError('inner ' + str(n))
        except ValueError:
            raise KeyError('outer ' + str(n))
    except KeyError as e:
        print('implicit', n, e.__cause__, type(e.__context__).__name__, e.__suppress_context__)
for n in range(0, 6):
    try:
        raise ValueError('val ' + str(n))
    except ValueError as e:
        print('args', n, e.args)
        print('str', n, str(e))
        print('repr', n, repr(e)[:40])
for n in range(0, 6):
    e = ValueError('a', 'b', n)
    print('multi args', n, e.args, str(e))
for n in range(0, 6):
    e = KeyError(n)
    print('key str', n, str(e), repr(e))
for n in range(0, 6):
    try:
        raise IndexError('idx ' + str(n))
    except IndexError as e:
        print('idx', n, type(e).__name__, str(e))
for n in range(0, 6):
    try:
        raise TypeError('typ ' + str(n))
    except TypeError as e:
        print('typ', n, type(e).__name__, str(e))
for n in range(0, 6):
    try:
        raise AttributeError('attr ' + str(n))
    except AttributeError as e:
        print('attr', n, type(e).__name__, str(e))
for n in range(0, 6):
    try:
        raise RuntimeError('rt ' + str(n))
    except RuntimeError as e:
        print('rt', n, type(e).__name__, str(e))
for n in range(0, 6):
    try:
        raise StopIteration(n)
    except StopIteration as e:
        print('stop', n, e.value)
for n in range(0, 6):
    try:
        {}[n]
    except KeyError as e:
        print('keyerror', n, str(e), e.args)
for n in range(0, 6):
    try:
        [][n]
    except IndexError as e:
        print('indexerror', n, str(e))
for n in range(0, 6):
    try:
        int('x' * (n + 1))
    except ValueError as e:
        print('valueerror', n, str(e)[:30])
for n in range(0, 6):
    try:
        raise Exception('base ' + str(n))
    except Exception as e:
        print('base exc', n, type(e).__name__, str(e))
for n in range(0, 6):
    try:
        raise BaseException('base exc ' + str(n))
    except BaseException as e:
        print('baseexc', n, type(e).__name__, str(e))
for n in range(0, 6):
    try:
        try:
            raise ValueError(n)
        except ValueError:
            try:
                raise KeyError(n)
            except KeyError:
                raise TypeError(n)
    except TypeError as e:
        print('triple', n, type(e.__context__).__name__)
        print('triple2', n, type(e.__context__.__context__).__name__)
for n in range(0, 6):
    e = ValueError(n)
    print('traceback none', n, e.__traceback__)
for n in range(0, 6):
    try:
        raise ValueError(n)
    except ValueError as e:
        print('tb set', n, e.__traceback__ is not None)
for n in range(0, 6):
    print('exc eq', n, ValueError(n) == ValueError(n), ValueError(n) == ValueError(n + 1))
for n in range(0, 6):
    print('exc hash', n, end=' ')
    try:
        print("hashable")
    except TypeError:
        print('unhashable')
for n in range(0, 6):
    print('exc bool', n, bool(ValueError(n)))
for n in range(0, 6):
    print('exc class', n, ValueError.__name__, KeyError.__name__, TypeError.__name__)
for n in range(0, 6):
    print('exc mro', n, ValueError.__mro__[1].__name__, KeyError.__mro__[1].__name__)
for n in range(0, 6):
    print('issubclass', n, issubclass(ValueError, Exception), issubclass(KeyError, LookupError))
for n in range(0, 6):
    print('isinstance', n, isinstance(ValueError(n), Exception), isinstance(ValueError(n), ValueError))
for n in range(0, 6):
    try:
        raise ValueError(n)
    except (KeyError, TypeError):
        print('multi except', n, 'wrong')
    except ValueError:
        print('multi except', n, 'right')
for n in range(0, 6):
    try:
        raise ValueError(n)
    except Exception as e:
        print('catch all', n, type(e).__name__)
for n in range(0, 6):
    try:
        raise ValueError(n)
    except ValueError as e:
        print('as var', n, str(e))
        del e
        print('deleted', n)
for n in range(0, 6):
    try:
        raise ValueError(n)
    except ValueError:
        print('no var', n, 'caught')
for n in range(0, 6):
    try:
        raise ValueError(n)
    except ValueError:
        pass
    finally:
        print('finally', n)
for n in range(0, 6):
    try:
        raise ValueError(n)
    except ValueError:
        print('except', n)
    else:
        print('else', n)
for n in range(0, 6):
    try:
        x = n
    except ValueError:
        print('except', n)
    else:
        print('else ok', n, x)
