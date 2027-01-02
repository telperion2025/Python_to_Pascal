def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# eval basics
print('eval basic', eval('1 + 1'))
print('eval expr', eval('2 * 3 + 4'))
print('eval string', eval("'hello' + ' ' + 'world'"))
print('eval list', eval('[1, 2, 3]'))
print('eval dict', eval("{'a': 1}"))
print('eval tuple', eval('(1, 2, 3)'))
print('eval with vars', eval('x + y', {'x': 10, 'y': 20}))
print('eval builtin', eval('len([1, 2, 3])'))

# eval errors
err('eval syntax', lambda: eval('1 +'))
err('eval name', lambda: eval('undefined_var'))
err('eval type', lambda: eval('1 + "a"'))

# eval with globals and locals
g = {'a': 10}
l = {'b': 20}
print('eval globals locals', eval('a + b', g, l))

# exec basics
exec('x = 42')
print('exec basic', x)

exec('y = 10\nz = 20\nresult = y + z')
print('exec multi', result)

# exec with globals
g2 = {}
exec('val = 99', g2)
print('exec globals', g2['val'])

# exec with locals
g3 = {}
l3 = {}
exec('local_val = 77', g3, l3)
print('exec locals', l3['local_val'])
print('exec locals not in globals', 'local_val' in g3)

# exec errors
err('exec syntax', lambda: exec('1 +'))

# compile basics
code = compile('1 + 2', '<string>', 'eval')
print('compile eval', eval(code))

code2 = compile('a = 42', '<string>', 'exec')
g4 = {}
exec(code2, g4)
print('compile exec', g4['a'])

# compile errors
err('compile syntax', lambda: compile('1 +', '<string>', 'eval'))

# eval with function definition
exec('def foo():\n    return 42')
print('exec func def', foo())

# eval with class definition
exec('class Bar:\n    x = 42')
print('exec class def', Bar.x)

# eval with import (simulated - no actual import)
# eval('__import__("math")')  # Would work but we avoid imports

# eval with lambda
f = eval('lambda x: x * 2')
print('eval lambda', f(21))

# exec with loop
exec('total = 0\nfor i in range(5):\n    total += i')
print('exec loop', total)

# eval with comprehension
print('eval comprehension', eval('[x * 2 for x in range(5)]'))

# exec with try/except
exec('try:\n    1/0\nexcept ZeroDivisionError:\n    err = "caught"')
print('exec try except', err)

# eval with conditional
print('eval conditional', eval('1 if True else 2'))

# exec with function call
exec('def add(a, b):\n    return a + b\nresult = add(3, 4)')
print('exec func call', result)

# eval with attribute access
class Obj:
    x = 42
print('eval attr', eval('Obj.x', {'Obj': Obj}))

# eval with method call
print('eval method', eval("'hello'.upper()"))

# eval with subscript
print('eval subscript', eval('[1, 2, 3][1]'))

# eval with slice
print('eval slice', eval('[1, 2, 3, 4, 5][1:4]'))

# exec with del
exec('temp = 1\ndel temp')
print('exec del', 'temp' not in dir())

# eval with comparison
print('eval comparison', eval('1 < 2 < 3'))

# eval with boolean ops
print('eval bool and', eval('True and False'))
print('eval bool or', eval('True or False'))
print('eval bool not', eval('not True'))

# eval with arithmetic
print('eval arith', eval('2 ** 10'))
print('eval arith mod', eval('17 % 5'))
print('eval arith floordiv', eval('17 // 5'))

# eval with bitwise
print('eval bitwise and', eval('12 & 10'))
print('eval bitwise or', eval('12 | 10'))
print('eval bitwise xor', eval('12 ^ 10'))
print('eval bitwise not', eval('~12'))
print('eval bitwise lshift', eval('1 << 4'))
print('eval bitwise rshift', eval('16 >> 2'))

# exec with global statement
g5 = {'counter': 0}
exec('global counter\ncounter += 1', g5)
print('exec global', g5['counter'])

# eval with string methods
print('eval str upper', eval("'hello'.upper()"))
print('eval str split', eval("'a,b,c'.split(',')"))
print('eval str join', eval("','.join(['a', 'b'])"))

# eval with list methods
exec('lst = [1, 2, 3]\nlst.append(4)')
print('eval list append', lst)

# eval with dict methods
exec('d = {"a": 1}\nd["b"] = 2')
print('eval dict setitem', d)

# eval final comprehensive
result = eval('sum(x * 2 for x in range(5) if x % 2 == 0)')
print('eval final', result)

# more eval/exec tests
print('eval arithmetic', eval('2 + 3 * 4'))
print('eval comparison', eval('5 > 3'))
print('eval logical', eval('True and False'))
print('eval conditional', eval('"yes" if True else "no"'))
print('eval lambda', eval('(lambda x: x * 2)(5)'))
print('eval list comp', eval('[x for x in range(3)]'))
print('eval dict comp', eval('{x: x for x in range(3)}'))
print('eval set comp', eval('{x for x in range(3)}'))
print('eval gen exp', eval('list(x for x in range(3))'))
print('eval str methods', eval("'hello'.upper()"))
print('eval list methods', eval('[3, 1, 2].sort() or [3, 1, 2]'))
print('eval with builtins', eval('abs(-5)'))
print('eval with len', eval('len("hello")'))
print('eval with range', eval('list(range(5))'))
print('eval with enumerate', eval('list(enumerate("ab"))'))
print('eval with zip', eval('list(zip([1], ["a"]))'))

exec('a = 1\nb = 2\nc = a + b')
print('exec multi assign', c)

exec('def my_func(x):\n    return x * 2\nmy_result = my_func(21)')
print('exec func', my_result)

exec('class MyClass:\n    x = 42\nmc = MyClass()')
print('exec class', mc.x)

exec('for i in range(3):\n    print("exec loop", i)')

exec('while False:\n    pass\nwhile_done = True')
print('exec while', while_done)

exec('try:\n    raise ValueError("test")\nexcept ValueError:\n    caught = True')
print('exec try', caught)

exec('with open("/dev/null") as f:\n    pass' if False else 'with_val = 42')
print('exec with', with_val)

# eval with custom globals
g = {'x': 10, 'y': 20}
print('eval custom globals', eval('x + y', g))

# eval with custom locals
g2 = {'x': 10}
l2 = {'y': 20}
print('eval custom locals', eval('x + y', g2, l2))

# exec with custom globals
g3 = {}
exec('z = 30', g3)
print('exec custom globals', g3['z'])

# compile with different modes
code_eval = compile('42', '<test>', 'eval')
print('compile eval mode', eval(code_eval))

code_exec = compile('comp_var = 99', '<test>', 'exec')
g4 = {}
exec(code_exec, g4)
print('compile exec mode', g4['comp_var'])

code_single = compile('single_var = 77', '<test>', 'single')
g5 = {}
exec(code_single, g5)
print('compile single mode', g5['single_var'])

# eval final
print('eval final', eval('sum(range(10))'))

# === More eval/exec tests ===
print('eval nested list', eval('[[1, 2], [3, 4]]'))
print('eval dict literal', eval("{'x': 1, 'y': 2}"))
print('eval set literal', eval('{1, 2, 3}'))
print('eval tuple literal', eval('(1, 2, 3)'))
print('eval string concat', eval("'a' + 'b'"))
print('eval string multiply', eval("'ab' * 3"))
print('eval list multiply', eval('[0] * 5'))
print('eval list concat', eval('[1] + [2]'))
print('eval comparison chain', eval('1 < 2 < 3'))
print('eval identity', eval('a is a', {'a': 42}))
print('eval membership', eval('1 in [1, 2, 3]'))
print('eval not membership', eval('5 not in [1, 2, 3]'))
print('eval bitwise', eval('5 & 3'))
print('eval bitwise or', eval('5 | 3'))
print('eval bitwise xor', eval('5 ^ 3'))
print('eval shift left', eval('1 << 4'))
print('eval shift right', eval('16 >> 2'))
print('eval floor div', eval('7 // 2'))
print('eval modulo', eval('7 % 3'))
print('eval power', eval('2 ** 10'))
print('eval unary minus', eval('-5'))
print('eval unary plus', eval('+5'))
print('eval not', eval('not True'))
print('eval and short circuit', eval('False and (1/0)'))
print('eval or short circuit', eval('True or (1/0)'))
print('eval ternary', eval('1 if True else 2'))
print('eval lambda call', eval('(lambda x, y: x + y)(3, 4)'))
print('eval list comp nested', eval('[[x, y] for x in range(2) for y in range(2)]'))
print('eval dict comp', eval('{x: x**2 for x in range(3)}'))
print('eval set comp', eval('{x % 2 for x in range(5)}'))
print('eval genexp sum', eval('sum(x for x in range(5))'))
print('eval slice', eval('[1, 2, 3, 4, 5][1:3]'))
print('eval slice step', eval('[1, 2, 3, 4, 5][::2]'))
print('eval slice neg', eval('[1, 2, 3, 4, 5][::-1]'))
print('eval method call', eval("'hello'.upper()"))
print('eval attribute', eval('(1).real'))
print('eval subscript', eval("{'a': 1}['a']"))
print('eval fstring', eval("f'{1 + 1}'"))
print('eval starred', eval('[*range(3)]'))
print('eval dict unpack', eval("{**{'a': 1}, 'b': 2}"))

exec('x_exec = 1\ny_exec = 2\nz_exec = x_exec + y_exec')
print('exec vars', z_exec)

exec('def exec_fn(a, b=0, *args, **kwargs):\n    return (a, b, args, sorted(kwargs.items()))\nexec_result = exec_fn(1, 2, 3, x=4)')
print('exec fn result', exec_result)

exec('class ExecClass:\n    attr = 42\n    def method(self):\n        return self.attr\nexec_obj = ExecClass()')
print('exec class attr', exec_obj.attr)
print('exec class method', exec_obj.method())

exec('exec_list = [i for i in range(5)]')
print('exec list comp', exec_list)

exec('exec_dict = {k: v for k, v in [("a", 1), ("b", 2)]}')
print('exec dict comp', exec_dict)

exec('if True:\n    exec_if = "yes"\nelse:\n    exec_if = "no"')
print('exec if', exec_if)

exec('for i in range(3):\n    pass\nexec_for = "done"')
print('exec for', exec_for)

exec('while False:\n    pass\nexec_while = "done"')
print('exec while', exec_while)

exec('try:\n    exec_try = 1/0\nexcept ZeroDivisionError:\n    exec_try = "caught"')
print('exec try', exec_try)

exec('def exec_outer():\n    x = 1\n    def exec_inner():\n        return x\n    return exec_inner\nexec_closure = exec_outer()')
print('exec closure', exec_closure())

# eval with custom builtins
g_custom = {'__builtins__': {'len': len, 'range': range, 'list': list}}
print('eval custom builtins', eval('len(list(range(3)))', g_custom))

# compile with flags
code_flags = compile('x = 1', '<test>', 'exec', dont_inherit=True)
print('compile dont_inherit', code_flags.co_flags)

# compile with optimize
code_opt = compile('assert True, "msg"', '<test>', 'exec', optimize=1)
print('compile optimize type', type(code_opt).__name__)

print('evalexec final2 done')
