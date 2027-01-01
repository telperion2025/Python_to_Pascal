unit Opcode;

{ Opcode - Free Pascal port of Python's opcode module.

  The numbers of the bytecode instructions of CPython 3.12 (v3.12.13), what
  their argument means, how many cache entries follow each of them, and what
  they do to the stack (stack_effect, which opcode takes from _opcode).

  The tables come from Python's own module: src/opcode_tables.py writes
  opcode_tables.inc.

  Adaptations:
  - An instruction's number is a constant with "op" in front, such as
    opLOAD_FAST: COPY on its own would hide Pascal's Copy. opmap is OpMap
    and opname is OpNames.
  - hasarg, hasconst, hasname and the other lists are sets in OpFlags, one
    for each instruction; OpHas gives such a list.
  - _specializations and _cache_format are read with OpSpecializations and
    OpCacheFormat.
  - The ValueError of stack_effect is EPyValueError. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

const
  MIN_PSEUDO_OPCODE = 256;
  MAX_PSEUDO_OPCODE = 266;
  { the first instruction that has an argument }
  HAVE_ARGUMENT = 90;
  { nothing of the specializing interpreter is in this library, but the
    constant has Python's value }
  ENABLE_SPECIALIZATION = True;

  cmp_op: array[0..5] of string = ('<', '<=', '==', '!=', '>', '>=');

type
  { the lists that an instruction is in }
  TOpFlag = (ofArg, ofConst, ofName, ofJRel, ofJAbs, ofLocal, ofCompare,
    ofFree, ofExc);
  TOpFlags = set of TOpFlag;
  TIntegerArray = array of Integer;

{$I opcode_tables.inc}

{ is_pseudo }
function OpIsPseudo(Op: Integer): Boolean;
{ opmap[Name]; a KeyError if there is none }
function OpMap(const Name: string): Integer;
{ one of the lists hasarg, hasconst, ... }
function OpHas(Flag: TOpFlag): TIntegerArray;
{ _specializations[Name]; empty where there are none }
function OpSpecializations(const Name: string): TStringArray;
{ _cache_format[Name], as "name:count" }
function OpCacheFormat(const Name: string): TStringArray;

const
  { what OpStackEffect gives for an instruction it does not know }
  INVALID_STACK_EFFECT = MaxInt;

{ compile.c's stack_effect: Jump is 1 if the instruction jumps, 0 if it does
  not, and -1 for the larger of the two }
function OpStackEffect(Op, Arg, Jump: Integer): Integer;

type
  { None, False and True }
  TOpJump = (ojNone, ojNo, ojYes);

{ opcode.stack_effect(Op, jump=Jump) and, with the argument Arg,
  opcode.stack_effect(Op, Arg, jump=Jump) }
function StackEffect(Op: Integer; Jump: TOpJump = ojNone): Integer;
  overload;
function StackEffect(Op, Arg: Integer; Jump: TOpJump = ojNone): Integer;
  overload;

implementation

function OpIsPseudo(Op: Integer): Boolean;
begin
  Result := (Op >= MIN_PSEUDO_OPCODE) and (Op <= MAX_PSEUDO_OPCODE);
end;

function OpMap(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(OpNames) do
    { an unused number has a name such as '<6>' }
    if (OpNames[I] = Name) and (Name[1] <> '<') then
      Exit(I);
  raise EPyKeyError.Create('''' + Name + '''');
end;

function OpHas(Flag: TOpFlag): TIntegerArray;
var
  I, N: Integer;
begin
  Result := nil;
  N := 0;
  for I := 0 to High(OpFlags) do
    if Flag in OpFlags[I] then
      Inc(N);
  SetLength(Result, N);
  N := 0;
  for I := 0 to High(OpFlags) do
    if Flag in OpFlags[I] then
    begin
      Result[N] := I;
      Inc(N);
    end;
end;

{ the words after "Name=" in a table }
function WordsOf(const Table: array of string;
  const Name: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Table) do
    if Pos(Name + '=', Table[I]) = 1 then
      Exit(Copy(Table[I], Length(Name) + 2, MaxInt).Split([' ']));
end;

function OpSpecializations(const Name: string): TStringArray;
begin
  Result := WordsOf(SpecializationsTable, Name);
end;

function OpCacheFormat(const Name: string): TStringArray;
begin
  Result := WordsOf(CacheFormatsTable, Name);
end;

{ what an instruction pushes less what it pops: _PyOpcode_num_pushed and
  _PyOpcode_num_popped }
function OpStackEffect(Op, Arg, Jump: Integer): Integer;
begin
  case Op of
    opNOP, opRESUME, opCACHE, opRESERVED, opEXTENDED_ARG, opRETURN_CONST,
    opUNARY_NEGATIVE, opUNARY_NOT, opUNARY_INVERT, opCALL_INTRINSIC_1,
    opGET_AITER, opGET_AWAITABLE, opSEND, opYIELD_VALUE, opDELETE_NAME,
    opDELETE_GLOBAL, opLOAD_FROM_DICT_OR_GLOBALS, opDELETE_FAST,
    opMAKE_CELL, opDELETE_DEREF, opLOAD_FROM_DICT_OR_DEREF,
    opCOPY_FREE_VARS, opSETUP_ANNOTATIONS, opCHECK_EG_MATCH,
    opCHECK_EXC_MATCH, opJUMP_FORWARD, opJUMP_BACKWARD,
    opJUMP_BACKWARD_NO_INTERRUPT, opGET_ITER, opGET_YIELD_FROM_ITER,
    opKW_NAMES, opRETURN_GENERATOR, opSWAP:
      Result := 0;
    opLOAD_CLOSURE, opLOAD_FAST_CHECK, opLOAD_FAST, opLOAD_FAST_AND_CLEAR,
    opLOAD_CONST, opPUSH_NULL, opGET_ANEXT, opLOAD_ASSERTION_ERROR,
    opLOAD_BUILD_CLASS, opLOAD_LOCALS, opLOAD_NAME, opLOAD_DEREF,
    opIMPORT_FROM, opGET_LEN, opMATCH_MAPPING, opMATCH_SEQUENCE,
    opMATCH_KEYS, opFOR_ITER, opBEFORE_ASYNC_WITH, opBEFORE_WITH,
    opWITH_EXCEPT_START, opPUSH_EXC_INFO, opCOPY:
      Result := 1;
    opSTORE_FAST, opPOP_TOP, opEND_SEND, opBINARY_SUBSCR, opLIST_APPEND,
    opSET_ADD, opCALL_INTRINSIC_2, opINTERPRETER_EXIT, opRETURN_VALUE,
    opPOP_EXCEPT, opRERAISE, opCLEANUP_THROW, opSTORE_NAME, opDELETE_ATTR,
    opSTORE_GLOBAL, opSTORE_DEREF, opLIST_EXTEND, opSET_UPDATE,
    opDICT_UPDATE, opDICT_MERGE, opCOMPARE_OP, opIS_OP, opCONTAINS_OP,
    opIMPORT_NAME, opPOP_JUMP_IF_FALSE, opPOP_JUMP_IF_TRUE,
    opPOP_JUMP_IF_NOT_NONE, opPOP_JUMP_IF_NONE, opBINARY_OP:
      Result := -1;
    opEND_FOR, opBINARY_SLICE, opDELETE_SUBSCR, opEND_ASYNC_FOR,
    opSTORE_ATTR, opMAP_ADD, opMATCH_CLASS:
      Result := -2;
    opSTORE_SUBSCR:
      Result := -3;
    opSTORE_SLICE:
      Result := -4;
    opRAISE_VARARGS:
      Result := -Arg;
    opUNPACK_SEQUENCE:
      Result := Arg - 1;
    opUNPACK_EX:
      Result := (Arg and $FF) + (Arg shr 8);
    opLOAD_GLOBAL:
      Result := 1 + (Arg and 1);
    opBUILD_STRING, opBUILD_TUPLE, opBUILD_LIST, opBUILD_SET:
      Result := 1 - Arg;
    opBUILD_MAP:
      Result := 1 - 2 * Arg;
    opBUILD_CONST_KEY_MAP:
      Result := -Arg;
    opLOAD_SUPER_ATTR:
      Result := (Arg and 1) - 2;
    opLOAD_ATTR:
      Result := Arg and 1;
    opCALL:
      Result := -1 - Arg;
    opCALL_FUNCTION_EX:
      Result := -2 - (Arg and 1);
    opMAKE_FUNCTION:
      { one for each of the four things that may come with a function }
      Result := -(Arg and 1) - (Arg shr 1 and 1) - (Arg shr 2 and 1) -
        (Arg shr 3 and 1);
    opBUILD_SLICE:
      Result := -1 - Ord(Arg = 3);
    opFORMAT_VALUE:
      { with the format on the stack }
      Result := -Ord((Arg and $04) = $04);
    { the instructions that exist only inside of the compiler }
    opPOP_BLOCK, opJUMP, opJUMP_NO_INTERRUPT:
      Result := 0;
    opSETUP_FINALLY, opSETUP_WITH:
      Result := Ord(Jump <> 0);
    opSETUP_CLEANUP:
      Result := 2 * Ord(Jump <> 0);
    opSTORE_FAST_MAYBE_NULL, opLOAD_SUPER_METHOD, opLOAD_ZERO_SUPER_METHOD,
    opLOAD_ZERO_SUPER_ATTR:
      Result := -1;
    opLOAD_METHOD:
      Result := 1;
  else
    { the instructions that a tool puts in have no effect of their own in
      the tables of CPython, apart from a few }
    if (Op >= MIN_PSEUDO_OPCODE) or (Op < 0) then
      Result := INVALID_STACK_EFFECT
    else
      case Op of
        opINSTRUMENTED_END_FOR:
          Result := -2;
        opINSTRUMENTED_END_SEND, opINSTRUMENTED_RETURN_VALUE:
          Result := -1;
        opINSTRUMENTED_LOAD_SUPER_ATTR:
          Result := (Arg and 1) - 2;
        opINSTRUMENTED_RESUME, opINSTRUMENTED_RETURN_CONST,
        opINSTRUMENTED_YIELD_VALUE, opINSTRUMENTED_FOR_ITER,
        opINSTRUMENTED_CALL, opINSTRUMENTED_CALL_FUNCTION_EX,
        opINSTRUMENTED_INSTRUCTION, opINSTRUMENTED_JUMP_FORWARD,
        opINSTRUMENTED_JUMP_BACKWARD, opINSTRUMENTED_POP_JUMP_IF_TRUE,
        opINSTRUMENTED_POP_JUMP_IF_FALSE, opINSTRUMENTED_POP_JUMP_IF_NONE,
        opINSTRUMENTED_POP_JUMP_IF_NOT_NONE:
          Result := 0;
      else
        Result := INVALID_STACK_EFFECT;
      end;
  end;
end;

function DoStackEffect(Op, Arg: Integer; Jump: TOpJump): Integer;
const
  J: array[TOpJump] of Integer = (-1, 0, 1);
begin
  Result := OpStackEffect(Op, Arg, J[Jump]);
  if Result = INVALID_STACK_EFFECT then
    raise EPyValueError.Create('invalid opcode or oparg');
end;

function HasArg(Op: Integer): Boolean;
begin
  Result := (Op >= 0) and (Op <= High(OpFlags)) and (ofArg in OpFlags[Op]);
end;

function StackEffect(Op: Integer; Jump: TOpJump): Integer;
begin
  { _opcode_stack_effect_impl }
  if HasArg(Op) then
    raise EPyValueError.Create('stack_effect: opcode requires oparg but ' +
      'oparg was not specified');
  Result := DoStackEffect(Op, 0, Jump);
end;

function StackEffect(Op, Arg: Integer; Jump: TOpJump): Integer;
begin
  if not HasArg(Op) then
    raise EPyValueError.Create('stack_effect: opcode does not permit ' +
      'oparg but oparg was specified');
  Result := DoStackEffect(Op, Arg, Jump);
end;

end.
