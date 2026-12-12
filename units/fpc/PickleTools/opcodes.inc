{ Generated from CPython 3.12 Lib/pickletools.py opcode table
  (PSF license) by a one-off generator script on 2026-12-12.
  Regenerate by dumping pickletools.opcodes (name, code, proto,
  arg reader name, stack_before/after shape, doc first line) in
  the same format. }
const
  PT_OPCODE_COUNT = 68;

type
  TPTArgKind = (akNone, akDecimalShort, akDecimalLong, akLong1, akLong4,
    akStringNL, akStringNLNoEscape, akStringNLPair, akString1, akString4,
    akBytes1, akBytes4, akBytes8, akByteArray8, akUnicodeNL, akUnicode1,
    akUnicode4, akUnicode8, akFloatNL, akFloat8, akUint1, akUint2,
    akInt4, akUint4, akUint8);

  TOpcodeInfo = record
    Name: string;
    Code: Byte;
    Proto: Integer;
    ArgKind: TPTArgKind;
    BeforeLen: Integer;
    BeforeMarkIndex: Integer; { -1 none }
    BeforeLastSlice: Boolean;
    AfterLen: Integer;
    AfterMark: Boolean;
    Doc: string;
  end;

const PT_OPCODES: array[0..PT_OPCODE_COUNT-1] of TOpcodeInfo = (
  (Name: 'INT'; Code: 73; Proto: 0; ArgKind: akDecimalShort; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an integer or bool.'),
  (Name: 'BININT'; Code: 74; Proto: 1; ArgKind: akInt4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a four-byte signed integer.'),
  (Name: 'BININT1'; Code: 75; Proto: 1; ArgKind: akUint1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a one-byte unsigned integer.'),
  (Name: 'BININT2'; Code: 77; Proto: 1; ArgKind: akUint2; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a two-byte unsigned integer.'),
  (Name: 'LONG'; Code: 76; Proto: 0; ArgKind: akDecimalLong; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a long integer.'),
  (Name: 'LONG1'; Code: 138; Proto: 2; ArgKind: akLong1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Long integer using one-byte length.'),
  (Name: 'LONG4'; Code: 139; Proto: 2; ArgKind: akLong4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Long integer using four-byte length.'),
  (Name: 'STRING'; Code: 83; Proto: 0; ArgKind: akStringNL; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python string object.'),
  (Name: 'BINSTRING'; Code: 84; Proto: 1; ArgKind: akString4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python string object.'),
  (Name: 'SHORT_BINSTRING'; Code: 85; Proto: 1; ArgKind: akString1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python string object.'),
  (Name: 'BINBYTES'; Code: 66; Proto: 3; ArgKind: akBytes4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python bytes object.'),
  (Name: 'SHORT_BINBYTES'; Code: 67; Proto: 3; ArgKind: akBytes1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python bytes object.'),
  (Name: 'BINBYTES8'; Code: 142; Proto: 4; ArgKind: akBytes8; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python bytes object.'),
  (Name: 'BYTEARRAY8'; Code: 150; Proto: 5; ArgKind: akByteArray8; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python bytearray object.'),
  (Name: 'NEXT_BUFFER'; Code: 151; Proto: 5; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an out-of-band buffer object.'),
  (Name: 'READONLY_BUFFER'; Code: 152; Proto: 5; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Make an out-of-band buffer object read-only.'),
  (Name: 'NONE'; Code: 78; Proto: 0; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push None on the stack.'),
  (Name: 'NEWTRUE'; Code: 136; Proto: 2; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push True onto the stack.'),
  (Name: 'NEWFALSE'; Code: 137; Proto: 2; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push False onto the stack.'),
  (Name: 'UNICODE'; Code: 86; Proto: 0; ArgKind: akUnicodeNL; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python Unicode string object.'),
  (Name: 'SHORT_BINUNICODE'; Code: 140; Proto: 4; ArgKind: akUnicode1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python Unicode string object.'),
  (Name: 'BINUNICODE'; Code: 88; Proto: 1; ArgKind: akUnicode4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python Unicode string object.'),
  (Name: 'BINUNICODE8'; Code: 141; Proto: 4; ArgKind: akUnicode8; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a Python Unicode string object.'),
  (Name: 'FLOAT'; Code: 70; Proto: 0; ArgKind: akFloatNL; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Newline-terminated decimal float literal.'),
  (Name: 'BINFLOAT'; Code: 71; Proto: 1; ArgKind: akFloat8; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Float stored in binary form, with 8 bytes of data.'),
  (Name: 'EMPTY_LIST'; Code: 93; Proto: 1; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an empty list.'),
  (Name: 'APPEND'; Code: 97; Proto: 0; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Append an object to a list.'),
  (Name: 'APPENDS'; Code: 101; Proto: 1; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: 1; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Extend a list by a slice of stack objects.'),
  (Name: 'LIST'; Code: 108; Proto: 0; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Build a list out of the topmost stack slice, after markobject.'),
  (Name: 'EMPTY_TUPLE'; Code: 41; Proto: 1; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an empty tuple.'),
  (Name: 'TUPLE'; Code: 116; Proto: 0; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Build a tuple out of the topmost stack slice, after markobject.'),
  (Name: 'TUPLE1'; Code: 133; Proto: 2; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Build a one-tuple out of the topmost item on the stack.'),
  (Name: 'TUPLE2'; Code: 134; Proto: 2; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Build a two-tuple out of the top two items on the stack.'),
  (Name: 'TUPLE3'; Code: 135; Proto: 2; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Build a three-tuple out of the top three items on the stack.'),
  (Name: 'EMPTY_DICT'; Code: 125; Proto: 1; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an empty dict.'),
  (Name: 'DICT'; Code: 100; Proto: 0; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Build a dict out of the topmost stack slice, after markobject.'),
  (Name: 'SETITEM'; Code: 115; Proto: 0; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Add a key+value pair to an existing dict.'),
  (Name: 'SETITEMS'; Code: 117; Proto: 1; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: 1; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Add an arbitrary number of key+value pairs to an existing dict.'),
  (Name: 'EMPTY_SET'; Code: 143; Proto: 4; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an empty set.'),
  (Name: 'ADDITEMS'; Code: 144; Proto: 4; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: 1; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Add an arbitrary number of items to an existing set.'),
  (Name: 'FROZENSET'; Code: 145; Proto: 4; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Build a frozenset out of the topmost slice, after markobject.'),
  (Name: 'POP'; Code: 48; Proto: 0; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Discard the top stack item, shrinking the stack by one item.'),
  (Name: 'DUP'; Code: 50; Proto: 0; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 2; AfterMark: False; Doc: 'Push the top stack item onto the stack again, duplicating it.'),
  (Name: 'MARK'; Code: 40; Proto: 0; ArgKind: akNone; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: True; Doc: 'Push markobject onto the stack.'),
  (Name: 'POP_MARK'; Code: 49; Proto: 1; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 0; AfterMark: False; Doc: 'Pop all the stack objects at and above the topmost markobject.'),
  (Name: 'GET'; Code: 103; Proto: 0; ArgKind: akDecimalShort; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Read an object from the memo and push it on the stack.'),
  (Name: 'BINGET'; Code: 104; Proto: 1; ArgKind: akUint1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Read an object from the memo and push it on the stack.'),
  (Name: 'LONG_BINGET'; Code: 106; Proto: 1; ArgKind: akUint4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Read an object from the memo and push it on the stack.'),
  (Name: 'PUT'; Code: 112; Proto: 0; ArgKind: akDecimalShort; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Store the stack top into the memo.  The stack is not popped.'),
  (Name: 'BINPUT'; Code: 113; Proto: 1; ArgKind: akUint1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Store the stack top into the memo.  The stack is not popped.'),
  (Name: 'LONG_BINPUT'; Code: 114; Proto: 1; ArgKind: akUint4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Store the stack top into the memo.  The stack is not popped.'),
  (Name: 'MEMOIZE'; Code: 148; Proto: 4; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Store the stack top into the memo.  The stack is not popped.'),
  (Name: 'EXT1'; Code: 130; Proto: 2; ArgKind: akUint1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Extension code.'),
  (Name: 'EXT2'; Code: 131; Proto: 2; ArgKind: akUint2; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Extension code.'),
  (Name: 'EXT4'; Code: 132; Proto: 2; ArgKind: akInt4; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Extension code.'),
  (Name: 'GLOBAL'; Code: 99; Proto: 0; ArgKind: akStringNLPair; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a global object (module.attr) on the stack.'),
  (Name: 'STACK_GLOBAL'; Code: 147; Proto: 4; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push a global object (module.attr) on the stack.'),
  (Name: 'REDUCE'; Code: 82; Proto: 0; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an object built from a callable and an argument tuple.'),
  (Name: 'BUILD'; Code: 98; Proto: 0; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Finish building an object, via __setstate__ or dict update.'),
  (Name: 'INST'; Code: 105; Proto: 0; ArgKind: akStringNLPair; BeforeLen: 2; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Build a class instance.'),
  (Name: 'OBJ'; Code: 111; Proto: 1; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: 0; BeforeLastSlice: True; AfterLen: 1; AfterMark: False; Doc: 'Build a class instance.'),
  (Name: 'NEWOBJ'; Code: 129; Proto: 2; ArgKind: akNone; BeforeLen: 2; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Build an object instance.'),
  (Name: 'NEWOBJ_EX'; Code: 146; Proto: 4; ArgKind: akNone; BeforeLen: 3; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Build an object instance.'),
  (Name: 'PROTO'; Code: 128; Proto: 2; ArgKind: akUint1; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Protocol version indicator.'),
  (Name: 'STOP'; Code: 46; Proto: 0; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Stop the unpickling machine.'),
  (Name: 'FRAME'; Code: 149; Proto: 4; ArgKind: akUint8; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 0; AfterMark: False; Doc: 'Indicate the beginning of a new frame.'),
  (Name: 'PERSID'; Code: 80; Proto: 0; ArgKind: akStringNLNoEscape; BeforeLen: 0; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an object identified by a persistent ID.'),
  (Name: 'BINPERSID'; Code: 81; Proto: 1; ArgKind: akNone; BeforeLen: 1; BeforeMarkIndex: -1; BeforeLastSlice: False; AfterLen: 1; AfterMark: False; Doc: 'Push an object identified by a persistent ID.')
);
