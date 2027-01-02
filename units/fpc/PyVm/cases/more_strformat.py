# nested format specs, fill/align, sign options
for w in range(0, 8):
    print('d width', w, '[' + format(42, str(w) + 'd') + ']')
for w in range(0, 8):
    print('s width', w, '[' + format('ab', str(w) + 's') + ']')
for fill in ['0', '*', '-', ' ']:
    for align in ['<', '>', '^']:
        print('fill', fill, align, '[' + format(42, fill + align + '5d') + ']')
for sign in ['+', '-', ' ']:
    print('sign', repr(sign), format(42, sign + 'd'), format(-42, sign + 'd'))
print('comma', format(1234567, ',d'))
print('underscore', format(1234567, '_d'))
print('b', format(42, 'b'), format(42, '#b'))
print('o', format(42, 'o'), format(42, '#o'))
print('x', format(42, 'x'), format(42, '#x'), format(42, 'X'), format(42, '#X'))
print('c', format(65, 'c'))
print('e', format(1234.5, 'e'), format(1234.5, '.2e'))
print('f', format(1234.5, 'f'), format(1234.5, '.2f'))
print('g', format(1234.5, 'g'), format(0.00001234, 'g'))
print('%', format(0.1234, '%'), format(0.1234, '.1%'))
print('n', format(1234, 'n'))
for p in range(0, 6):
    print('prec', p, format(3.14159, '.' + str(p) + 'f'))
print('nested', format(3.14159, format(10, 'd') + '.2f'))
print('nested2', format('abc', format(5, 'd') + 's'))
print('star', format(42, '*^10d'))
print('zero', format(42, '05d'), format(-42, '05d'))
print('plus zero', format(42, '+05d'))
print('space sign', format(42, ' 5d'), format(-42, ' 5d'))
for i in range(20):
    print('int fmt', i, format(i, '4d'), format(i, '04d'), format(i, '+4d'))
for i in range(10):
    print('float fmt', i, format(i * 1.5, '8.2f'), format(i * 1.5, '+8.2f'))
for s in ['a', 'ab', 'abc', 'abcd', 'abcde']:
    print('str fmt', s, '[' + format(s, '>10s') + ']', '[' + format(s, '.3s') + ']')
print('alt', format(42, '#x'), format(42, '#o'), format(42, '#b'))
print('alt float', format(1.5, '#.0f'), format(1.5, '#g'))
print('z', format(-0.0, 'z.1f'), format(0.0, 'z.1f'))
print('z2', format(-0.0, '.1f'), format(0.0, '.1f'))
for i in range(15):
    print('hex', i, format(i * 17, 'x'), format(i * 17, '04x'))
print('big', format(123456789012345, ','), format(123456789012345, '_'))
print('big hex', format(0xDEADBEEF, 'x'), format(0xDEADBEEF, '#X'))
print('neg hex', format(-42, 'x'), format(-42, '#x'))
print('float e', format(12345.6789, '.4e'), format(0.00001, '.2e'))
print('float g', format(123456.0, 'g'), format(0.000123, 'g'))
print('float g2', format(123456.0, '.3g'), format(0.000123, '.3g'))
print('percent', format(0.25, '.0%'), format(0.255, '.1%'))
print('align num', format(42, '<6d'), format(42, '>6d'), format(42, '^6d'))
print('align str', format('ab', '<6s'), format('ab', '>6s'), format('ab', '^6s'))
print('fill num', format(42, '0>6d'), format(42, '*<6d'))
print('sign aware', format(-42, '0=+6d'), format(42, '0=+6d'))
for i in range(10):
    print('combo', i, format(i, '+06d'), format(-i, '+06d'), format(i, ' 06d'))
print('str prec', format('abcdef', '.3s'), format('abcdef', '10.3s'))
print('empty', '[' + format('', '5s') + ']', '[' + format('', '>5s') + ']')
print('unicode', format('héllo', '>10s'))
print('num underscore', format(1000000, '_d'), format(1000000, ',d'))
print('float underscore', format(1234567.89, ',.2f'))
print('b alt', format(5, '#b'), format(5, 'b'))
print('o alt', format(8, '#o'), format(8, 'o'))
print('none type', format(None, '>10s') if False else 'skip')
print('bool fmt', format(True, 'd'), format(False, 'd'))
print('bool str', str(True), str(False))
for i in range(12):
    print('row', i, format(i, '3d'), format(i * i, '5d'), format(i * 1.1, '6.1f'))
