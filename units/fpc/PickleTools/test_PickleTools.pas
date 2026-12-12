program test_PickleTools;

{ Console test runner for PickleTools. Expected values
  from real CPython 3.12 pickletools probed 2026-12-12.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, PickleTools;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Items: TOpItemArray;
  DisTests: TStringArray;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function B(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function HexOf(const Data: TByteArray): string;
const
  H: string = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + H[(Data[I] shr 4) + 1] +
      H[(Data[I] and 15) + 1];
end;

function GenNames: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + OpcodeNameOf(Items[I]);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  { genops over protocol 0 pickle of [1, 'hello', None, True] }
  Items := GenOps(B('(lp0' + #10 + 'I1' + #10 + 'aVhello' + #10 + 'p1' + #10 +
    'aNaI01' + #10 + 'a.'));
  CheckStr('MARK,LIST,PUT,INT,APPEND,UNICODE,PUT,APPEND,NONE,APPEND,INT,APPEND,STOP',
    GenNames, 'genops proto0 names golden');
  Check(Items[0].Pos = 0, 'genops pos0 golden');
  Check(Items[3].Arg.IntValue = 1, 'genops int arg golden');
  Check(Items[5].Arg.StringValue = 'hello', 'genops unicode arg golden');
  Check(Items[8].Arg.Kind = jkNull, 'genops none arg golden');
  Check(Items[10].Arg.Kind = jkBool, 'genops bool arg golden');

  { handcrafted opcodes }
  Items := GenOps(B('cos' + #10 + 'system' + #10 + '.'));
  CheckStr('GLOBAL,STOP', GenNames, 'genops global golden');
  CheckStr('os system', Items[0].Arg.StringValue, 'genops global arg golden');
  Items := GenOps(B('F-1.25' + #10 + '.'));
  CheckStr('FLOAT,STOP', GenNames, 'genops float golden');
  Check(Abs(Items[0].Arg.NumberValue + 1.25) < 0.0000001,
    'genops float arg golden');

  { disassembly (CPython 3.12 probed format) }
  CheckStr('    0: (    MARK' + #10 +
    '    1: l        LIST       (MARK at 0)' + #10 +
    '    2: p    PUT        0' + #10 +
    '    5: I    INT        1' + #10 +
    '    8: a    APPEND' + #10 +
    '    9: V    UNICODE    ' + #39 + 'hello' + #39 + #10 +
    '   16: p    PUT        1' + #10 +
    '   19: a    APPEND' + #10 +
    '   20: N    NONE' + #10 +
    '   21: a    APPEND' + #10 +
    '   22: I    INT        True' + #10 +
    '   26: a    APPEND' + #10 +
    '   27: .    STOP' + #10 +
    'highest protocol among opcodes = 0' + #10,
    Disassemble(B('(lp0' + #10 + 'I1' + #10 + 'aVhello' + #10 + 'p1' + #10 +
      'aNaI01' + #10 + 'a.')),
    'dis proto0 golden');

  { optimize removes unused PUTs (CPython probed bytes) }
  CheckStr('286c49310a615668656c6c6f0a614e614930310a612e',
    HexOf(Optimize(B('(lp0' + #10 + 'I1' + #10 + 'aVhello' + #10 + 'p1' + #10 +
      'aNaI01' + #10 + 'a.'))),
    'optimize proto0 golden');

  { errors }
  Caught := False; EMsg := ''; EClass := '';
  try GenOps(B(#$80 + #$04 + 'garbage'));
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'genops bad raises golden');
  CheckStr('EPickleToolsError', EClass, 'genops bad class golden');
  Caught := False; EMsg := '';
  try GenOps(B(''));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('pickle exhausted before seeing STOP', EMsg,
    'genops empty msg golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
