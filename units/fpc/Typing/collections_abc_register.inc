{ The registrations of built-in classes in Lib/_collections_abc.py of CPython 3.12.13, written by src/typing_goldens.py }

const
  COLLECTIONS_ABC_REGISTER =
    'Set.register(frozenset)'#10#10'MutableSet.register(set)'#10#10 +
    'MutableMapping.register(dict)'#10#10'Sequence.register(tuple)' +
    #10#10'Sequence.register(str)'#10#10'Sequence.register(range)' +
    #10#10'Sequence.register(memoryview)'#10#10 +
    'ByteString.register(bytes)'#10#10 +
    'ByteString.register(bytearray)'#10#10 +
    'MutableSequence.register(list)'#10#10 +
    'MutableSequence.register(bytearray)  # Multiply inheriting, s' +
    'ee ByteString'#10;
