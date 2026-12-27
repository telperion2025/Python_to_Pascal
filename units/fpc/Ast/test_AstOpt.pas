program test_AstOpt;

{ Console test runner for AstOpt. The answers in astopt_goldens.inc are
  what CPython 3.12 makes of constant expressions
  (src/compile_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, Ast, AstOpt;

{$I astopt_goldens.inc}

var
  PassCount, FailCount: Integer;

procedure Check(const What, Got, Want: string);
begin
  if Got = Want then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What, ' gives ', Got, ' and not ', Want);
  end;
end;

{ the value of the only statement of Source, "x = ..." }
function ValueOf(const Source: string): TJsonValue;
var
  Tree, Body: TJsonValue;
begin
  Tree := Ast.AstParse(Source);
  Tree := AstOpt.AstOptimize(Tree);
  Body := Ast.AstGetField(Tree, 'body');
  Result := Ast.AstGetField(Body.Items[0], 'value');
end;

function Folded(const Text: string): string;
var
  Value, Constant: TJsonValue;
begin
  Value := ValueOf('x = ' + Text);
  if Ast.AstNodeType(Value) <> 'Constant' then
    Exit('-');
  Constant := AstOpt.AstConstValue(Value);
  Result := AstOpt.AstConstRepr(Constant);
end;

{ the kinds of expression that are changed without being constant; the
  comparisons are ast.dump() of what the C code makes }
procedure TestShapes;

  procedure Shape(const Text, Want: string);
  var
    Value: TJsonValue;
  begin
    Value := ValueOf('x = ' + Text);
    Check(Text, Ast.AstNodeType(Value), Want);
  end;

begin
  Shape('not a is b', 'Compare');
  Shape('not a < b', 'UnaryOp');
  Shape('"%s" % (a,)', 'JoinedStr');
  Shape('"%s" % a', 'BinOp');
  Shape('"%d" % (a,)', 'BinOp');
  Shape('__debug__', 'Constant');
end;

var
  I: Integer;
begin
  for I := 0 to High(FOLDS) do
    Check(FOLDS[I, 0], Folded(FOLDS[I, 0]), FOLDS[I, 1]);
  TestShapes;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
