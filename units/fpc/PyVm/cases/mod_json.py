import _json


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_json.__name__))
print('doc', repr(_json.__doc__))
print('attrs', sorted(x for x in dir(_json) if not x.startswith('__')))

# scanstring
print('ss1', _json.scanstring('"abc"', 1))
print('ss2', _json.scanstring('"a\\nb"', 1))
print('ss3', _json.scanstring('"\\u00e9"', 1))
print('ss4', _json.scanstring('"x"', 1, False))
print('ss5', _json.scanstring('""', 1))
print('ss6', _json.scanstring('"a\\tb"', 1, False))
print('ss7', _json.scanstring('"\\"q\\""', 1))
print('ss8', _json.scanstring('"\\\\"', 1))
print('ss9', _json.scanstring('"\\/"', 1))
print('ss10', _json.scanstring('"\\b\\f\\r"', 1))
print('ss11', _json.scanstring('"héllo"', 1))
print('ss12', _json.scanstring('"\\u20ac"', 1))
print('ss13', _json.scanstring('"a"', 1) [0])
t('ss end', _json.scanstring, '"abc"', 99)
t('ss neg', _json.scanstring, '"abc"', -1)
t('ss 0', _json.scanstring)
t('ss 1', _json.scanstring, '"abc"')
t('ss 4', _json.scanstring, '"abc"', 1, True, 2)
t('ss int', _json.scanstring, 1, 1)
t('ss end int', _json.scanstring, '"abc"', 'x')
# the error cases that raise JSONDecodeError import json.decoder,
# which needs re and _sre; they are reported with this run

# encode_basestring_ascii
print('ea1', _json.encode_basestring_ascii('abc'))
print('ea2', _json.encode_basestring_ascii('héllo€'))
print('ea3', _json.encode_basestring_ascii('a"b\\c\nd'))
print('ea4', _json.encode_basestring_ascii(''))
print('ea5', _json.encode_basestring_ascii('\t\r\b\f'))
print('ea6', _json.encode_basestring_ascii('\\u00e9'))
print('ea7', _json.encode_basestring_ascii('x' * 50))
print('ea8', _json.encode_basestring_ascii('\x00\x1f'))
t('ea int', _json.encode_basestring_ascii, 1)
t('ea 0', _json.encode_basestring_ascii)
t('ea 2', _json.encode_basestring_ascii, 'a', 'b')
t('ea none', _json.encode_basestring_ascii, None)

# encode_basestring
print('eb1', _json.encode_basestring('abc'))
print('eb2', _json.encode_basestring('héllo€'))
print('eb3', _json.encode_basestring('a"b\\c\nd'))
print('eb4', _json.encode_basestring(''))
print('eb5', _json.encode_basestring('\t\r\b\f'))
print('eb6', _json.encode_basestring('\x00\x1f'))
t('eb int', _json.encode_basestring, 1)
t('eb 0', _json.encode_basestring)
t('eb 2', _json.encode_basestring, 'a', 'b')

# a scanner over a small context, as Lib json builds it
class Ctx:
    strict = True
    object_hook = None
    object_pairs_hook = None
    parse_int = int
    parse_float = float
    parse_constant = None

    def parse_array(self, a):
        return list(a)

    def parse_object(self, pairs):
        return dict(pairs)


ctx = Ctx()
sc = _json.make_scanner(ctx)
print('scanner type', type(sc).__name__)
print('scanner module', type(sc).__module__)
print('sc str', sc('"abc"', 0))
print('sc str2', sc('"héllo"', 0))
print('sc num', sc('123', 0))
print('sc float', sc('1.5', 0))
print('sc neg', sc('-3', 0))
print('sc exp', sc('1e3', 0))
print('sc true', sc('true', 0))
print('sc false', sc('false', 0))
print('sc null', sc('null', 0))
print('sc arr', sc('[1, 2]', 0))
print('sc arr2', sc('[]', 0))
print('sc obj', sc('{"a": 1}', 0))
print('sc obj2', sc('{}', 0))
print('sc nested', sc('{"a": [1, {"b": null}]}', 0))
t('sc ws', sc, '  42', 0)
t('sc bad', sc, 'x', 0)
t('sc empty', sc, '', 0)
t('sc 0args', sc)
t('sc 1arg', sc, '1')
t('sc 3args', sc, '1', 0, 1)
t('sc badstr', sc, 1, 0)
t('sc badidx', sc, '1', 'x')

# a scanner with strict False
ctx2 = Ctx()
ctx2.strict = False
sc2 = _json.make_scanner(ctx2)
print('sc2 tab', sc2('"a\tb"', 0))

# make_scanner errors
t('ms 0', _json.make_scanner)
t('ms 2', _json.make_scanner, ctx, ctx)
t('ms none', _json.make_scanner, None)
t('ms int', _json.make_scanner, 1)

# an encoder, as Lib json builds it
enc = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                         None, ': ', ', ', False, False, True)
print('encoder type', type(enc).__name__)
print('encoder module', type(enc).__module__)
print('e str', enc('abc', 0))
print('e uni', enc('héllo', 0))
print('e int', enc(42, 0))
print('e bigint', enc(2 ** 100, 0))
print('e float', enc(1.5, 0))
print('e float2', enc(-0.0, 0))
print('e float3', enc(1e300, 0))
print('e bool', enc(True, 0))
print('e bool2', enc(False, 0))
print('e none', enc(None, 0))
print('e list', enc([1, 'a', 2.5], 0))
print('e list2', enc([], 0))
print('e tuple', enc((1, 2), 0))
print('e dict', enc({'a': 1, 'b': [2]}, 0))
print('e dict2', enc({}, 0))
print('e nested', enc({'k': [1, {'n': None}]}, 0))
print('e deep', enc([[[['x']]]], 0))

# an encoder with markers detects circles
encm = _json.make_encoder({}, None, _json.encode_basestring_ascii,
                          None, ': ', ', ', False, False, True)
l = []
l.append(l)
t('e circ', encm, l, 0)
d = {}
d['self'] = d
t('e circ dict', encm, d, 0)

# an encoder without markers recurses
enc2 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          None, ': ', ', ', False, False, True)
l2 = []
l2.append(l2)
t('e circ2', enc2, l2, 0)

# a default function is called for unknown objects
def defaultfn(o):
    return 'defaulted'

enc3 = _json.make_encoder(None, defaultfn, _json.encode_basestring_ascii,
                          None, ': ', ', ', False, False, True)
print('e default', enc3(object(), 0))

# separators and indent
enc4 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          None, '=', ';', False, False, True)
print('e sep', enc4({'a': 1, 'b': 2}, 0))
print('e sep list', enc4([1, 2], 0))
enc5 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          2, ': ', ', ', False, False, True)
print('e indent', enc5({'a': 1}, 0))
print('e indent list', enc5([1, 2], 0))

# sort_keys
enc6 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          None, ': ', ', ', True, False, True)
print('e sort', enc6({'b': 1, 'a': 2}, 0))
enc7 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          None, ': ', ', ', False, False, True)
print('e nosort', enc7({'b': 1, 'a': 2}, 0))

# allow_nan
enc8 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          None, ': ', ', ', False, False, False)
t('e nan', enc8, float('nan'), 0)
t('e inf', enc8, float('inf'), 0)
enc9 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                          None, ': ', ', ', False, False, True)
print('e nan ok', enc9(float('nan'), 0))
print('e inf ok', enc9(float('inf'), 0))
print('e ninf ok', enc9(float('-inf'), 0))

# skipkeys
enc10 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                           None, ': ', ', ', False, True, True)
print('e skipkeys', enc10({1: 'a', 'b': 2}, 0))
enc11 = _json.make_encoder(None, None, _json.encode_basestring_ascii,
                           None, ': ', ', ', False, False, True)
t('e noskip', enc11, {1: 'a'}, 0)

# make_encoder errors
t('me 0', _json.make_encoder)
t('me 8', _json.make_encoder, None, None, _json.encode_basestring_ascii,
  None, ': ', ', ', False, False)
t('me 10', _json.make_encoder, None, None, _json.encode_basestring_ascii,
  None, ': ', ', ', False, False, True, 1)
t('me markers', _json.make_encoder, 1, None,
  _json.encode_basestring_ascii, None, ': ', ', ', False, False, True)
def tname(label, f, *a):
    try:
        r = f(*a)
        print(label, type(r).__name__)
    except Exception as e:
        print(label, type(e).__name__, str(e))
tname('me indent', _json.make_encoder, None, None,
      _json.encode_basestring_ascii, 'x', ': ', ', ', False, False, True)
t('me keysep', _json.make_encoder, None, None,
  _json.encode_basestring_ascii, None, 1, ', ', False, False, True)
t('me call', enc, 'a')
t('enc 3args', enc, 'a', 0, 1)

# encoder and scanner attributes
print('enc attrs', sorted(x for x in dir(enc) if not x.startswith('__')))
print('sc attrs', sorted(x for x in dir(sc) if not x.startswith('__')))
print('done json', _json.encode_basestring_ascii('end'))

# final block
for i, s in enumerate(['"a"', '"ab"', '"abc"', '"\\u0041"', '"\\n"',
                       '"é"', '"€"', '"a b c"']):
    print('fss_%d' % i, _json.scanstring(s, 1))
for i, s in enumerate(['plain', 'with"quote', 'back\\slash', 'new\nline',
                       'tab\there', 'ünïcode', '']):
    print('fea_%d' % i, _json.encode_basestring_ascii(s))
    print('feb_%d' % i, _json.encode_basestring(s))
for i, v in enumerate([0, 1, -1, 100, 2 ** 60, 0.5, -2.25, 1e10,
                       True, False, None, 'x', [1], {'k': 'v'},
                       [1, [2, [3]]], {'a': {'b': {'c': 1}}}]):
    print('fenc_%d' % i, enc(v, 0))
for i, s in enumerate(['0', '42', '-7', '3.14', '1e2', 'true', 'false',
                       'null', '[1]', '{"k": 1}', '[[[]]]',
                       '{"a": {"b": {"c": []}}}']):
    print('fscan_%d' % i, sc(s, 0))
for i in range(5):
    print('fmul_%d' % i, enc([i, i * 2, 's%d' % i], 0))
print('fdone', _json.scanstring('"z"', 1), enc('z', 0))
