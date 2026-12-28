{ The classes in C of CPython 3.12.13 that typing.py has aliases of, with their
  attributes, written by src/typing_goldens.py }

type
  TCClassRow = record
    Path, Kind, TextSig, Module, Base: string;
  end;

const
  C_CLASS_ROWS: array[0..139] of TCClassRow = (
    (Path: 'deque'; Kind: 'class';
      TextSig: ''; Module: 'collections'; Base: 'object'),
    (Path: 'deque.__new__'; Kind: 'builtin_function_or_method';
      TextSig: '($type, *args, **kwargs)'; Module: ''; Base: ''),
    (Path: 'deque.__repr__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'deque.__hash__'; Kind: 'NoneType';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__getattribute__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, name, /)'; Module: ''; Base: ''),
    (Path: 'deque.__lt__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__le__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__eq__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__ne__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__gt__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__ge__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__iter__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'deque.__init__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /, *args, **kwargs)'; Module: ''; Base: ''),
    (Path: 'deque.__len__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'deque.__add__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__mul__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__rmul__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__getitem__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, /)'; Module: ''; Base: ''),
    (Path: 'deque.__setitem__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__delitem__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, /)'; Module: ''; Base: ''),
    (Path: 'deque.__contains__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, /)'; Module: ''; Base: ''),
    (Path: 'deque.__iadd__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.__imul__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'deque.append'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.appendleft'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.clear'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__copy__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.copy'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.count'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.extend'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.extendleft'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.index'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.insert'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.pop'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.popleft'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__reduce__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.remove'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__reversed__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.reverse'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.rotate'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__sizeof__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__class_getitem__'; Kind: 'classmethod_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.maxlen'; Kind: 'getset_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'deque.__doc__'; Kind: 'str';
      TextSig: 'deque([iterable[, maxlen]]) --> deque object'#10#10 +
    'A list-like sequence optimized for data accesses near its end' +
    'points.'; Module: ''; Base: ''),
    (Path: 'deque.__module__'; Kind: 'str';
      TextSig: 'collections'; Module: ''; Base: ''),
    (Path: 'defaultdict'; Kind: 'class';
      TextSig: ''; Module: 'collections'; Base: 'dict'),
    (Path: 'defaultdict.__repr__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'defaultdict.__getattribute__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, name, /)'; Module: ''; Base: ''),
    (Path: 'defaultdict.__init__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /, *args, **kwargs)'; Module: ''; Base: ''),
    (Path: 'defaultdict.__or__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'defaultdict.__ror__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'defaultdict.__missing__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'defaultdict.copy'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'defaultdict.__copy__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'defaultdict.__reduce__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'defaultdict.__class_getitem__'; Kind: 'classmethod_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'defaultdict.default_factory'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'defaultdict.__doc__'; Kind: 'str';
      TextSig: 'defaultdict(default_factory=None, /, [...]) --> dict with def' +
    'ault factory'#10#10 +
    'The default factory is called without arguments to produce'#10 +
    'a new value when a key is not present, in __getitem__ only.'#10 +
    'A defaultdict compares equal to a dict with the same items.'#10 +
    'All remaining arguments are treated the same as if they were' +
    #10 +
    'passed to the dict constructor, including keyword arguments.' +
    #10; Module: ''; Base: ''),
    (Path: 'defaultdict.__module__'; Kind: 'str';
      TextSig: 'collections'; Module: ''; Base: ''),
    (Path: 'OrderedDict'; Kind: 'class';
      TextSig: ''; Module: 'collections'; Base: 'dict'),
    (Path: 'OrderedDict.__repr__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__lt__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__le__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__eq__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__ne__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__gt__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__ge__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__iter__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__init__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /, *args, **kwargs)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__or__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__ror__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__ior__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__setitem__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, value, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__delitem__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, /)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.fromkeys'; Kind: 'classmethod_descriptor';
      TextSig: '($type, /, iterable, value=None)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__sizeof__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.__reduce__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.setdefault'; Kind: 'method_descriptor';
      TextSig: '($self, /, key, default=None)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.pop'; Kind: 'method_descriptor';
      TextSig: '($self, /, key, default=<unrepresentable>)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.popitem'; Kind: 'method_descriptor';
      TextSig: '($self, /, last=True)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.keys'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.values'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.items'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.update'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.clear'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.copy'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.__reversed__'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.move_to_end'; Kind: 'method_descriptor';
      TextSig: '($self, /, key, last=True)'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__dict__'; Kind: 'getset_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'OrderedDict.__doc__'; Kind: 'str';
      TextSig: 'Dictionary that remembers insertion order'; Module: ''; Base: ''),
    (Path: 'OrderedDict.__hash__'; Kind: 'NoneType';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Pattern'; Kind: 'class';
      TextSig: ''; Module: 're'; Base: 'object'),
    (Path: 'Pattern.__repr__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__hash__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__lt__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__le__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__eq__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__ne__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__gt__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__ge__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, value, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.match'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, pos=0, endpos=sys.maxsize)'; Module: ''; Base: ''),
    (Path: 'Pattern.fullmatch'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, pos=0, endpos=sys.maxsize)'; Module: ''; Base: ''),
    (Path: 'Pattern.search'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, pos=0, endpos=sys.maxsize)'; Module: ''; Base: ''),
    (Path: 'Pattern.sub'; Kind: 'method_descriptor';
      TextSig: '($self, /, repl, string, count=0)'; Module: ''; Base: ''),
    (Path: 'Pattern.subn'; Kind: 'method_descriptor';
      TextSig: '($self, /, repl, string, count=0)'; Module: ''; Base: ''),
    (Path: 'Pattern.findall'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, pos=0, endpos=sys.maxsize)'; Module: ''; Base: ''),
    (Path: 'Pattern.split'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, maxsplit=0)'; Module: ''; Base: ''),
    (Path: 'Pattern.finditer'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, pos=0, endpos=sys.maxsize)'; Module: ''; Base: ''),
    (Path: 'Pattern.scanner'; Kind: 'method_descriptor';
      TextSig: '($self, /, string, pos=0, endpos=sys.maxsize)'; Module: ''; Base: ''),
    (Path: 'Pattern.__copy__'; Kind: 'method_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__deepcopy__'; Kind: 'method_descriptor';
      TextSig: '($self, memo, /)'; Module: ''; Base: ''),
    (Path: 'Pattern.__class_getitem__'; Kind: 'classmethod_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Pattern.pattern'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Pattern.flags'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Pattern.groups'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Pattern.groupindex'; Kind: 'getset_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Pattern.__doc__'; Kind: 'str';
      TextSig: 'Compiled regular expression object.'; Module: ''; Base: ''),
    (Path: 'Pattern.__module__'; Kind: 'str';
      TextSig: 're'; Module: ''; Base: ''),
    (Path: 'Match'; Kind: 'class';
      TextSig: ''; Module: 're'; Base: 'object'),
    (Path: 'Match.__repr__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'Match.__getitem__'; Kind: 'wrapper_descriptor';
      TextSig: '($self, key, /)'; Module: ''; Base: ''),
    (Path: 'Match.group'; Kind: 'method_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.start'; Kind: 'method_descriptor';
      TextSig: '($self, group=0, /)'; Module: ''; Base: ''),
    (Path: 'Match.end'; Kind: 'method_descriptor';
      TextSig: '($self, group=0, /)'; Module: ''; Base: ''),
    (Path: 'Match.span'; Kind: 'method_descriptor';
      TextSig: '($self, group=0, /)'; Module: ''; Base: ''),
    (Path: 'Match.groups'; Kind: 'method_descriptor';
      TextSig: '($self, /, default=None)'; Module: ''; Base: ''),
    (Path: 'Match.groupdict'; Kind: 'method_descriptor';
      TextSig: '($self, /, default=None)'; Module: ''; Base: ''),
    (Path: 'Match.expand'; Kind: 'method_descriptor';
      TextSig: '($self, /, template)'; Module: ''; Base: ''),
    (Path: 'Match.__copy__'; Kind: 'method_descriptor';
      TextSig: '($self, /)'; Module: ''; Base: ''),
    (Path: 'Match.__deepcopy__'; Kind: 'method_descriptor';
      TextSig: '($self, memo, /)'; Module: ''; Base: ''),
    (Path: 'Match.__class_getitem__'; Kind: 'classmethod_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.string'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.re'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.pos'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.endpos'; Kind: 'member_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.lastindex'; Kind: 'getset_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.lastgroup'; Kind: 'getset_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.regs'; Kind: 'getset_descriptor';
      TextSig: ''; Module: ''; Base: ''),
    (Path: 'Match.__doc__'; Kind: 'str';
      TextSig: 'The result of re.match() and re.search().'#10 +
    'Match objects always have a boolean value of True.'; Module: ''; Base: ''),
    (Path: 'Match.__module__'; Kind: 'str';
      TextSig: 're'; Module: ''; Base: ''));
