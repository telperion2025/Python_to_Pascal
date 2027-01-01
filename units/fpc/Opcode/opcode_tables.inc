{ made by src/opcode_tables.py from CPython 3.12's opcode module;
  do not edit }

const
  opCACHE = 0;
  opPOP_TOP = 1;
  opPUSH_NULL = 2;
  opINTERPRETER_EXIT = 3;
  opEND_FOR = 4;
  opEND_SEND = 5;
  opNOP = 9;
  opUNARY_NEGATIVE = 11;
  opUNARY_NOT = 12;
  opUNARY_INVERT = 15;
  opRESERVED = 17;
  opBINARY_SUBSCR = 25;
  opBINARY_SLICE = 26;
  opSTORE_SLICE = 27;
  opGET_LEN = 30;
  opMATCH_MAPPING = 31;
  opMATCH_SEQUENCE = 32;
  opMATCH_KEYS = 33;
  opPUSH_EXC_INFO = 35;
  opCHECK_EXC_MATCH = 36;
  opCHECK_EG_MATCH = 37;
  opWITH_EXCEPT_START = 49;
  opGET_AITER = 50;
  opGET_ANEXT = 51;
  opBEFORE_ASYNC_WITH = 52;
  opBEFORE_WITH = 53;
  opEND_ASYNC_FOR = 54;
  opCLEANUP_THROW = 55;
  opSTORE_SUBSCR = 60;
  opDELETE_SUBSCR = 61;
  opGET_ITER = 68;
  opGET_YIELD_FROM_ITER = 69;
  opLOAD_BUILD_CLASS = 71;
  opLOAD_ASSERTION_ERROR = 74;
  opRETURN_GENERATOR = 75;
  opRETURN_VALUE = 83;
  opSETUP_ANNOTATIONS = 85;
  opLOAD_LOCALS = 87;
  opPOP_EXCEPT = 89;
  opSTORE_NAME = 90;
  opDELETE_NAME = 91;
  opUNPACK_SEQUENCE = 92;
  opFOR_ITER = 93;
  opUNPACK_EX = 94;
  opSTORE_ATTR = 95;
  opDELETE_ATTR = 96;
  opSTORE_GLOBAL = 97;
  opDELETE_GLOBAL = 98;
  opSWAP = 99;
  opLOAD_CONST = 100;
  opLOAD_NAME = 101;
  opBUILD_TUPLE = 102;
  opBUILD_LIST = 103;
  opBUILD_SET = 104;
  opBUILD_MAP = 105;
  opLOAD_ATTR = 106;
  opCOMPARE_OP = 107;
  opIMPORT_NAME = 108;
  opIMPORT_FROM = 109;
  opJUMP_FORWARD = 110;
  opPOP_JUMP_IF_FALSE = 114;
  opPOP_JUMP_IF_TRUE = 115;
  opLOAD_GLOBAL = 116;
  opIS_OP = 117;
  opCONTAINS_OP = 118;
  opRERAISE = 119;
  opCOPY = 120;
  opRETURN_CONST = 121;
  opBINARY_OP = 122;
  opSEND = 123;
  opLOAD_FAST = 124;
  opSTORE_FAST = 125;
  opDELETE_FAST = 126;
  opLOAD_FAST_CHECK = 127;
  opPOP_JUMP_IF_NOT_NONE = 128;
  opPOP_JUMP_IF_NONE = 129;
  opRAISE_VARARGS = 130;
  opGET_AWAITABLE = 131;
  opMAKE_FUNCTION = 132;
  opBUILD_SLICE = 133;
  opJUMP_BACKWARD_NO_INTERRUPT = 134;
  opMAKE_CELL = 135;
  opLOAD_CLOSURE = 136;
  opLOAD_DEREF = 137;
  opSTORE_DEREF = 138;
  opDELETE_DEREF = 139;
  opJUMP_BACKWARD = 140;
  opLOAD_SUPER_ATTR = 141;
  opCALL_FUNCTION_EX = 142;
  opLOAD_FAST_AND_CLEAR = 143;
  opEXTENDED_ARG = 144;
  opLIST_APPEND = 145;
  opSET_ADD = 146;
  opMAP_ADD = 147;
  opCOPY_FREE_VARS = 149;
  opYIELD_VALUE = 150;
  opRESUME = 151;
  opMATCH_CLASS = 152;
  opFORMAT_VALUE = 155;
  opBUILD_CONST_KEY_MAP = 156;
  opBUILD_STRING = 157;
  opLIST_EXTEND = 162;
  opSET_UPDATE = 163;
  opDICT_MERGE = 164;
  opDICT_UPDATE = 165;
  opCALL = 171;
  opKW_NAMES = 172;
  opCALL_INTRINSIC_1 = 173;
  opCALL_INTRINSIC_2 = 174;
  opLOAD_FROM_DICT_OR_GLOBALS = 175;
  opLOAD_FROM_DICT_OR_DEREF = 176;
  opINSTRUMENTED_LOAD_SUPER_ATTR = 237;
  opINSTRUMENTED_POP_JUMP_IF_NONE = 238;
  opINSTRUMENTED_POP_JUMP_IF_NOT_NONE = 239;
  opINSTRUMENTED_RESUME = 240;
  opINSTRUMENTED_CALL = 241;
  opINSTRUMENTED_RETURN_VALUE = 242;
  opINSTRUMENTED_YIELD_VALUE = 243;
  opINSTRUMENTED_CALL_FUNCTION_EX = 244;
  opINSTRUMENTED_JUMP_FORWARD = 245;
  opINSTRUMENTED_JUMP_BACKWARD = 246;
  opINSTRUMENTED_RETURN_CONST = 247;
  opINSTRUMENTED_FOR_ITER = 248;
  opINSTRUMENTED_POP_JUMP_IF_FALSE = 249;
  opINSTRUMENTED_POP_JUMP_IF_TRUE = 250;
  opINSTRUMENTED_END_FOR = 251;
  opINSTRUMENTED_END_SEND = 252;
  opINSTRUMENTED_INSTRUCTION = 253;
  opINSTRUMENTED_LINE = 254;
  opSETUP_FINALLY = 256;
  opSETUP_CLEANUP = 257;
  opSETUP_WITH = 258;
  opPOP_BLOCK = 259;
  opJUMP = 260;
  opJUMP_NO_INTERRUPT = 261;
  opLOAD_METHOD = 262;
  opLOAD_SUPER_METHOD = 263;
  opLOAD_ZERO_SUPER_METHOD = 264;
  opLOAD_ZERO_SUPER_ATTR = 265;
  opSTORE_FAST_MAYBE_NULL = 266;

  OpNames: array[0..MAX_PSEUDO_OPCODE] of string = (
    'CACHE', 'POP_TOP', 'PUSH_NULL', 'INTERPRETER_EXIT', 'END_FOR',
    'END_SEND', '<6>', '<7>', '<8>', 'NOP', '<10>', 'UNARY_NEGATIVE',
    'UNARY_NOT', '<13>', '<14>', 'UNARY_INVERT', '<16>', 'RESERVED', '<18>',
    '<19>', '<20>', '<21>', '<22>', '<23>', '<24>', 'BINARY_SUBSCR',
    'BINARY_SLICE', 'STORE_SLICE', '<28>', '<29>', 'GET_LEN',
    'MATCH_MAPPING', 'MATCH_SEQUENCE', 'MATCH_KEYS', '<34>', 'PUSH_EXC_INFO',
    'CHECK_EXC_MATCH', 'CHECK_EG_MATCH', '<38>', '<39>', '<40>', '<41>',
    '<42>', '<43>', '<44>', '<45>', '<46>', '<47>', '<48>',
    'WITH_EXCEPT_START', 'GET_AITER', 'GET_ANEXT', 'BEFORE_ASYNC_WITH',
    'BEFORE_WITH', 'END_ASYNC_FOR', 'CLEANUP_THROW', '<56>', '<57>', '<58>',
    '<59>', 'STORE_SUBSCR', 'DELETE_SUBSCR', '<62>', '<63>', '<64>', '<65>',
    '<66>', '<67>', 'GET_ITER', 'GET_YIELD_FROM_ITER', '<70>',
    'LOAD_BUILD_CLASS', '<72>', '<73>', 'LOAD_ASSERTION_ERROR',
    'RETURN_GENERATOR', '<76>', '<77>', '<78>', '<79>', '<80>', '<81>',
    '<82>', 'RETURN_VALUE', '<84>', 'SETUP_ANNOTATIONS', '<86>',
    'LOAD_LOCALS', '<88>', 'POP_EXCEPT', 'STORE_NAME', 'DELETE_NAME',
    'UNPACK_SEQUENCE', 'FOR_ITER', 'UNPACK_EX', 'STORE_ATTR', 'DELETE_ATTR',
    'STORE_GLOBAL', 'DELETE_GLOBAL', 'SWAP', 'LOAD_CONST', 'LOAD_NAME',
    'BUILD_TUPLE', 'BUILD_LIST', 'BUILD_SET', 'BUILD_MAP', 'LOAD_ATTR',
    'COMPARE_OP', 'IMPORT_NAME', 'IMPORT_FROM', 'JUMP_FORWARD', '<111>',
    '<112>', '<113>', 'POP_JUMP_IF_FALSE', 'POP_JUMP_IF_TRUE', 'LOAD_GLOBAL',
    'IS_OP', 'CONTAINS_OP', 'RERAISE', 'COPY', 'RETURN_CONST', 'BINARY_OP',
    'SEND', 'LOAD_FAST', 'STORE_FAST', 'DELETE_FAST', 'LOAD_FAST_CHECK',
    'POP_JUMP_IF_NOT_NONE', 'POP_JUMP_IF_NONE', 'RAISE_VARARGS',
    'GET_AWAITABLE', 'MAKE_FUNCTION', 'BUILD_SLICE',
    'JUMP_BACKWARD_NO_INTERRUPT', 'MAKE_CELL', 'LOAD_CLOSURE', 'LOAD_DEREF',
    'STORE_DEREF', 'DELETE_DEREF', 'JUMP_BACKWARD', 'LOAD_SUPER_ATTR',
    'CALL_FUNCTION_EX', 'LOAD_FAST_AND_CLEAR', 'EXTENDED_ARG', 'LIST_APPEND',
    'SET_ADD', 'MAP_ADD', '<148>', 'COPY_FREE_VARS', 'YIELD_VALUE', 'RESUME',
    'MATCH_CLASS', '<153>', '<154>', 'FORMAT_VALUE', 'BUILD_CONST_KEY_MAP',
    'BUILD_STRING', '<158>', '<159>', '<160>', '<161>', 'LIST_EXTEND',
    'SET_UPDATE', 'DICT_MERGE', 'DICT_UPDATE', '<166>', '<167>', '<168>',
    '<169>', '<170>', 'CALL', 'KW_NAMES', 'CALL_INTRINSIC_1',
    'CALL_INTRINSIC_2', 'LOAD_FROM_DICT_OR_GLOBALS',
    'LOAD_FROM_DICT_OR_DEREF', '<177>', '<178>', '<179>', '<180>', '<181>',
    '<182>', '<183>', '<184>', '<185>', '<186>', '<187>', '<188>', '<189>',
    '<190>', '<191>', '<192>', '<193>', '<194>', '<195>', '<196>', '<197>',
    '<198>', '<199>', '<200>', '<201>', '<202>', '<203>', '<204>', '<205>',
    '<206>', '<207>', '<208>', '<209>', '<210>', '<211>', '<212>', '<213>',
    '<214>', '<215>', '<216>', '<217>', '<218>', '<219>', '<220>', '<221>',
    '<222>', '<223>', '<224>', '<225>', '<226>', '<227>', '<228>', '<229>',
    '<230>', '<231>', '<232>', '<233>', '<234>', '<235>', '<236>',
    'INSTRUMENTED_LOAD_SUPER_ATTR', 'INSTRUMENTED_POP_JUMP_IF_NONE',
    'INSTRUMENTED_POP_JUMP_IF_NOT_NONE', 'INSTRUMENTED_RESUME',
    'INSTRUMENTED_CALL', 'INSTRUMENTED_RETURN_VALUE',
    'INSTRUMENTED_YIELD_VALUE', 'INSTRUMENTED_CALL_FUNCTION_EX',
    'INSTRUMENTED_JUMP_FORWARD', 'INSTRUMENTED_JUMP_BACKWARD',
    'INSTRUMENTED_RETURN_CONST', 'INSTRUMENTED_FOR_ITER',
    'INSTRUMENTED_POP_JUMP_IF_FALSE', 'INSTRUMENTED_POP_JUMP_IF_TRUE',
    'INSTRUMENTED_END_FOR', 'INSTRUMENTED_END_SEND',
    'INSTRUMENTED_INSTRUCTION', 'INSTRUMENTED_LINE', '<255>',
    'SETUP_FINALLY', 'SETUP_CLEANUP', 'SETUP_WITH', 'POP_BLOCK', 'JUMP',
    'JUMP_NO_INTERRUPT', 'LOAD_METHOD', 'LOAD_SUPER_METHOD',
    'LOAD_ZERO_SUPER_METHOD', 'LOAD_ZERO_SUPER_ATTR', 'STORE_FAST_MAYBE_NULL');

  OpFlags: array[0..MAX_PSEUDO_OPCODE] of TOpFlags = (
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [ofArg, ofName], [ofArg, ofName], [ofArg], [ofArg, ofJRel], [ofArg],
    [ofArg, ofName], [ofArg, ofName], [ofArg, ofName], [ofArg, ofName],
    [ofArg], [ofArg, ofConst], [ofArg, ofName], [ofArg], [ofArg], [ofArg],
    [ofArg], [ofArg, ofName], [ofArg, ofCompare], [ofArg, ofName],
    [ofArg, ofName], [ofArg, ofJRel], [], [], [], [ofArg, ofJRel],
    [ofArg, ofJRel], [ofArg, ofName], [ofArg], [ofArg], [ofArg], [ofArg],
    [ofArg, ofConst], [ofArg], [ofArg, ofJRel], [ofArg, ofLocal],
    [ofArg, ofLocal], [ofArg, ofLocal], [ofArg, ofLocal], [ofArg, ofJRel],
    [ofArg, ofJRel], [ofArg], [ofArg], [ofArg], [ofArg], [ofArg, ofJRel],
    [ofArg, ofFree], [ofArg, ofFree], [ofArg, ofFree], [ofArg, ofFree],
    [ofArg, ofFree], [ofArg, ofJRel], [ofArg, ofName], [ofArg],
    [ofArg, ofLocal], [ofArg], [ofArg], [ofArg], [ofArg], [ofFree], [ofArg],
    [ofArg], [ofArg], [ofArg], [], [], [ofArg], [ofArg], [ofArg], [], [], [],
    [], [ofArg], [ofArg], [ofArg], [ofArg], [], [], [], [], [], [ofArg],
    [ofArg, ofConst], [ofArg], [ofArg], [ofArg, ofName], [ofArg, ofFree], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [], [],
    [], [], [], [], [], [ofArg], [ofArg], [ofArg], [ofArg], [ofArg], [ofArg],
    [ofArg], [ofArg], [ofArg], [ofArg], [ofArg], [ofArg], [ofArg], [ofArg],
    [ofArg], [ofArg], [ofArg], [ofArg], [], [ofExc], [ofExc], [ofExc], [],
    [ofArg, ofJRel], [ofArg, ofJRel], [ofArg, ofName], [ofArg, ofName],
    [ofArg, ofName], [ofArg, ofName], [ofArg, ofLocal]);

  { _inline_cache_entries }
  OpCaches: array[0..255] of Byte = (
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 4,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 1, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0,
    0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);

  { _nb_ops: what BINARY_OP does, by its argument }
  NbOpNames: array[0..25] of string = (
    'NB_ADD', 'NB_AND', 'NB_FLOOR_DIVIDE', 'NB_LSHIFT', 'NB_MATRIX_MULTIPLY',
    'NB_MULTIPLY', 'NB_REMAINDER', 'NB_OR', 'NB_POWER', 'NB_RSHIFT',
    'NB_SUBTRACT', 'NB_TRUE_DIVIDE', 'NB_XOR', 'NB_INPLACE_ADD',
    'NB_INPLACE_AND', 'NB_INPLACE_FLOOR_DIVIDE', 'NB_INPLACE_LSHIFT',
    'NB_INPLACE_MATRIX_MULTIPLY', 'NB_INPLACE_MULTIPLY',
    'NB_INPLACE_REMAINDER', 'NB_INPLACE_OR', 'NB_INPLACE_POWER',
    'NB_INPLACE_RSHIFT', 'NB_INPLACE_SUBTRACT', 'NB_INPLACE_TRUE_DIVIDE',
    'NB_INPLACE_XOR');
  NbOpSymbols: array[0..25] of string = (
    '+', '&', '//', '<<', '@', '*', '%', '|', '**', '>>', '-', '/', '^',
    '+=', '&=', '//=', '<<=', '@=', '*=', '%=', '|=', '**=', '>>=', '-=',
    '/=', '^=');
  NB_ADD = 0;
  NB_AND = 1;
  NB_FLOOR_DIVIDE = 2;
  NB_LSHIFT = 3;
  NB_MATRIX_MULTIPLY = 4;
  NB_MULTIPLY = 5;
  NB_REMAINDER = 6;
  NB_OR = 7;
  NB_POWER = 8;
  NB_RSHIFT = 9;
  NB_SUBTRACT = 10;
  NB_TRUE_DIVIDE = 11;
  NB_XOR = 12;
  NB_INPLACE_ADD = 13;
  NB_INPLACE_AND = 14;
  NB_INPLACE_FLOOR_DIVIDE = 15;
  NB_INPLACE_LSHIFT = 16;
  NB_INPLACE_MATRIX_MULTIPLY = 17;
  NB_INPLACE_MULTIPLY = 18;
  NB_INPLACE_REMAINDER = 19;
  NB_INPLACE_OR = 20;
  NB_INPLACE_POWER = 21;
  NB_INPLACE_RSHIFT = 22;
  NB_INPLACE_SUBTRACT = 23;
  NB_INPLACE_TRUE_DIVIDE = 24;
  NB_INPLACE_XOR = 25;

  { _intrinsic_1_descs }
  Intrinsic1Names: array[0..11] of string = (
    'INTRINSIC_1_INVALID', 'INTRINSIC_PRINT', 'INTRINSIC_IMPORT_STAR',
    'INTRINSIC_STOPITERATION_ERROR', 'INTRINSIC_ASYNC_GEN_WRAP',
    'INTRINSIC_UNARY_POSITIVE', 'INTRINSIC_LIST_TO_TUPLE',
    'INTRINSIC_TYPEVAR', 'INTRINSIC_PARAMSPEC', 'INTRINSIC_TYPEVARTUPLE',
    'INTRINSIC_SUBSCRIPT_GENERIC', 'INTRINSIC_TYPEALIAS');
  INTRINSIC_1_INVALID = 0;
  INTRINSIC_PRINT = 1;
  INTRINSIC_IMPORT_STAR = 2;
  INTRINSIC_STOPITERATION_ERROR = 3;
  INTRINSIC_ASYNC_GEN_WRAP = 4;
  INTRINSIC_UNARY_POSITIVE = 5;
  INTRINSIC_LIST_TO_TUPLE = 6;
  INTRINSIC_TYPEVAR = 7;
  INTRINSIC_PARAMSPEC = 8;
  INTRINSIC_TYPEVARTUPLE = 9;
  INTRINSIC_SUBSCRIPT_GENERIC = 10;
  INTRINSIC_TYPEALIAS = 11;

  { _intrinsic_2_descs }
  Intrinsic2Names: array[0..4] of string = (
    'INTRINSIC_2_INVALID', 'INTRINSIC_PREP_RERAISE_STAR',
    'INTRINSIC_TYPEVAR_WITH_BOUND', 'INTRINSIC_TYPEVAR_WITH_CONSTRAINTS',
    'INTRINSIC_SET_FUNCTION_TYPE_PARAMS');
  INTRINSIC_2_INVALID = 0;
  INTRINSIC_PREP_RERAISE_STAR = 1;
  INTRINSIC_TYPEVAR_WITH_BOUND = 2;
  INTRINSIC_TYPEVAR_WITH_CONSTRAINTS = 3;
  INTRINSIC_SET_FUNCTION_TYPE_PARAMS = 4;

  SpecializationsTable: array[0..14] of string = (
    'BINARY_OP=BINARY_OP_ADD_FLOAT BINARY_OP_ADD_INT ' +
      'BINARY_OP_ADD_UNICODE BINARY_OP_INPLACE_ADD_UNICODE ' +
      'BINARY_OP_MULTIPLY_FLOAT BINARY_OP_MULTIPLY_INT ' +
      'BINARY_OP_SUBTRACT_FLOAT BINARY_OP_SUBTRACT_INT',
    'BINARY_SUBSCR=BINARY_SUBSCR_DICT BINARY_SUBSCR_GETITEM ' +
      'BINARY_SUBSCR_LIST_INT BINARY_SUBSCR_TUPLE_INT',
    'CALL=CALL_PY_EXACT_ARGS CALL_PY_WITH_DEFAULTS ' +
      'CALL_BOUND_METHOD_EXACT_ARGS CALL_BUILTIN_CLASS ' +
      'CALL_BUILTIN_FAST_WITH_KEYWORDS ' +
      'CALL_METHOD_DESCRIPTOR_FAST_WITH_KEYWORDS ' +
      'CALL_NO_KW_BUILTIN_FAST CALL_NO_KW_BUILTIN_O ' +
      'CALL_NO_KW_ISINSTANCE CALL_NO_KW_LEN CALL_NO_KW_LIST_APPEND ' +
      'CALL_NO_KW_METHOD_DESCRIPTOR_FAST ' +
      'CALL_NO_KW_METHOD_DESCRIPTOR_NOARGS ' +
      'CALL_NO_KW_METHOD_DESCRIPTOR_O CALL_NO_KW_STR_1 ' +
      'CALL_NO_KW_TUPLE_1 CALL_NO_KW_TYPE_1',
    'COMPARE_OP=COMPARE_OP_FLOAT COMPARE_OP_INT COMPARE_OP_STR',
    'FOR_ITER=FOR_ITER_LIST FOR_ITER_TUPLE FOR_ITER_RANGE FOR_ITER_GEN',
    'LOAD_SUPER_ATTR=LOAD_SUPER_ATTR_ATTR LOAD_SUPER_ATTR_METHOD',
    'LOAD_ATTR=LOAD_ATTR_CLASS LOAD_ATTR_GETATTRIBUTE_OVERRIDDEN ' +
      'LOAD_ATTR_INSTANCE_VALUE LOAD_ATTR_MODULE LOAD_ATTR_PROPERTY ' +
      'LOAD_ATTR_SLOT LOAD_ATTR_WITH_HINT LOAD_ATTR_METHOD_LAZY_DICT ' +
      'LOAD_ATTR_METHOD_NO_DICT LOAD_ATTR_METHOD_WITH_VALUES',
    'LOAD_CONST=LOAD_CONST__LOAD_FAST',
    'LOAD_FAST=LOAD_FAST__LOAD_CONST LOAD_FAST__LOAD_FAST',
    'LOAD_GLOBAL=LOAD_GLOBAL_BUILTIN LOAD_GLOBAL_MODULE',
    'STORE_ATTR=STORE_ATTR_INSTANCE_VALUE STORE_ATTR_SLOT ' +
      'STORE_ATTR_WITH_HINT',
    'STORE_FAST=STORE_FAST__LOAD_FAST STORE_FAST__STORE_FAST',
    'STORE_SUBSCR=STORE_SUBSCR_DICT STORE_SUBSCR_LIST_INT',
    'UNPACK_SEQUENCE=UNPACK_SEQUENCE_LIST UNPACK_SEQUENCE_TUPLE ' +
      'UNPACK_SEQUENCE_TWO_TUPLE',
    'SEND=SEND_GEN');

  CacheFormatsTable: array[0..11] of string = (
    'LOAD_GLOBAL=counter:1 index:1 module_keys_version:1 ' +
      'builtin_keys_version:1',
    'BINARY_OP=counter:1',
    'UNPACK_SEQUENCE=counter:1',
    'COMPARE_OP=counter:1',
    'BINARY_SUBSCR=counter:1',
    'FOR_ITER=counter:1',
    'LOAD_SUPER_ATTR=counter:1',
    'LOAD_ATTR=counter:1 version:2 keys_version:2 descr:4',
    'STORE_ATTR=counter:1 version:2 index:1',
    'CALL=counter:1 func_version:2',
    'STORE_SUBSCR=counter:1',
    'SEND=counter:1');
