program test_Opcode;

{ Console test runner for Opcode. The names, lists and stack effects in
  opcode_goldens.inc are those of CPython 3.12's opcode module
  (src/compiler_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, Opcode, TestKit;

{$I opcode_goldens.inc}

const
  ARGS: array[0..10] of Integer = (-1, 0, 1, 2, 3, 4, 5, 8, 15, 258, 1027);

{ one stack effect, or x for an error; an Arg of -1 stands for None }
function EffectOf(Op, Arg: Integer; Jump: TOpJump): string;
begin
  try
    if Arg < 0 then
      Result := IntToStr(Opcode.StackEffect(Op, Jump))
    else
      Result := IntToStr(Opcode.StackEffect(Op, Arg, Jump));
  except
    on EPyValueError do
      Result := 'x';
  end;
end;

function EffectsOf(Op: Integer): string;
var
  I: Integer;
  A, B, C: string;
begin
  Result := '';
  for I := 0 to High(ARGS) do
  begin
    A := EffectOf(Op, ARGS[I], ojNone);
    B := EffectOf(Op, ARGS[I], ojNo);
    C := EffectOf(Op, ARGS[I], ojYes);
    if (A <> B) or (B <> C) then
      A := A + '/' + B + '/' + C;
    if I > 0 then
      Result := Result + ' ';
    Result := Result + A;
  end;
end;

procedure TestTables;
var
  Op: Integer;
  Flag: TOpFlag;
  Lists: string;
begin
  for Op := 0 to High(OPCODES) do
  begin
    Lists := '';
    for Flag := Low(TOpFlag) to High(TOpFlag) do
      if (Op <= MAX_PSEUDO_OPCODE) and (Flag in OpFlags[Op]) then
        Lists := Lists + '1'
      else
        Lists := Lists + '0';
    TestKit.CheckStr(OPCODES[Op, 1], Lists, 'the lists of ' + IntToStr(Op));
    TestKit.CheckStr(OPCODES[Op, 2], EffectsOf(Op),
      'the stack effects of ' + IntToStr(Op));
    if OPCODES[Op, 0] = '' then
      Continue;
    TestKit.CheckStr(OPCODES[Op, 0], OpNames[Op], 'a name');
    if OPCODES[Op, 0][1] <> '<' then
      TestKit.CheckInt(Op, Opcode.OpMap(OPCODES[Op, 0]), OPCODES[Op, 0]);
    TestKit.CheckStr(OPCODES[Op, 3],
      string.Join(' ', Opcode.OpSpecializations(OPCODES[Op, 0])),
      'the specializations of ' + OPCODES[Op, 0]);
    TestKit.CheckStr(OPCODES[Op, 4],
      string.Join(' ', Opcode.OpCacheFormat(OPCODES[Op, 0])),
      'the cache of ' + OPCODES[Op, 0]);
  end;
end;

procedure TestRest;
var
  List: TIntegerArray;
  Text: string;
begin
  List := Opcode.OpHas(ofCompare);
  TestKit.CheckInt(1, Length(List), 'hascompare');
  TestKit.CheckInt(opCOMPARE_OP, List[0], 'hascompare[0]');
  TestKit.CheckBool(False, Opcode.OpIsPseudo(255), 'is_pseudo(255)');
  TestKit.CheckBool(True, Opcode.OpIsPseudo(256), 'is_pseudo(256)');
  TestKit.CheckBool(True, Opcode.OpIsPseudo(266), 'is_pseudo(266)');
  TestKit.CheckBool(False, Opcode.OpIsPseudo(267), 'is_pseudo(267)');
  Text := '';
  try
    Opcode.OpMap('NO_SUCH');
  except
    on E: EPyKeyError do
      Text := E.Message;
  end;
  TestKit.CheckStr('''NO_SUCH''', Text, 'opmap of an unknown name');
  Text := '';
  try
    Opcode.StackEffect(opLOAD_CONST);
  except
    on E: EPyValueError do
      Text := E.Message;
  end;
  TestKit.CheckStr('stack_effect: opcode requires oparg but oparg was not ' +
    'specified', Text, 'no argument');
  Text := '';
  try
    Opcode.StackEffect(opNOP, 1);
  except
    on E: EPyValueError do
      Text := E.Message;
  end;
  TestKit.CheckStr('stack_effect: opcode does not permit oparg but oparg ' +
    'was specified', Text, 'an argument too many');
  Text := '';
  try
    Opcode.StackEffect(6);
  except
    on E: EPyValueError do
      Text := E.Message;
  end;
  TestKit.CheckStr('invalid opcode or oparg', Text, 'an unused number');
end;

begin
  TestTables;
  TestRest;
  Halt(TestKit.TestFinish);
end.
