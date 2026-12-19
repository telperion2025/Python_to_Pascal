program test_PickleTools;

{ Console test runner for PickleTools. Expected values
  from real CPython 3.12 pickletools probed 2026-12-12, and
  pickletools_goldens.inc recorded from CPython 3.12.13 by
  src/pickletools_goldens.py.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, Codecs, PickleTools;

{$I pickletools_goldens.inc}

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

function FromHex(const H: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(H, 2 * I + 1, 2));
end;

function PyExcName(E: Exception): string;
begin
  if E is EPickleToolsIndexError then
    Result := 'IndexError'
  else if E is EPickleToolsTypeError then
    Result := 'TypeError'
  else if E is ECodecsUnicodeDecodeError then
    Result := 'UnicodeDecodeError'
  else if E is EPickleToolsError then
    Result := 'ValueError'
  else
    Result := E.ClassName;
end;

function Field(const C: string; N: Integer): string;
var
  I, K, P: Integer;
begin
  P := 1;
  for I := 1 to N do
    P := Pos('`', C, P) + 1;
  K := Pos('`', C, P);
  if K = 0 then
    Result := Copy(C, P, MaxInt)
  else
    Result := Copy(C, P, K - P);
end;

function RunPtCase(const C: string): string;
var
  Data: TByteArray;
  It: TGenOpsIterator;
  Item: TOpItem;
  Arr: TJsonValue;
  MS: TStringStream;
begin
  case C[1] of
    'g':
      begin
        Data := FromHex(Field(C, 1));
        Arr := JsonArray([]);
        It := TGenOpsIterator.Create(Data);
        try
          try
            while It.Next(Item) do
            begin
              SetLength(Arr.Items, Length(Arr.Items) + 1);
              Arr.Items[High(Arr.Items)] := JsonArray([
                JsonString(OpcodeNameOf(Item)), JsonString(ArgRepr(Item)),
                JsonInt(Item.Pos)]);
            end;
            Result := JsonDump(Arr, -1, False, False);
          except
            on E: Exception do
              Result := JsonDump(Arr, -1, False, False) + #10 + 'E:' +
                PyExcName(E) + ':' + E.Message;
          end;
        finally
          It.Free;
        end;
      end;
    'd':
      begin
        Data := FromHex(Field(C, 3));
        MS := TStringStream.Create('');
        try
          try
            DisToStream(Data, MS, StrToInt(Field(C, 1)),
              StrToInt(Field(C, 2)));
            Result := MS.DataString;
          except
            on E: Exception do
              Result := MS.DataString + #10 + 'E:' + PyExcName(E) + ':' +
                E.Message;
          end;
        finally
          MS.Free;
        end;
      end;
    'o':
      begin
        Data := FromHex(Field(C, 1));
        try
          Result := HexOf(Optimize(Data));
        except
          on E: Exception do
            Result := 'E:' + PyExcName(E) + ':' + E.Message;
        end;
      end;
  else
    Result := '?';
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to PtCaseCount - 1 do
  begin
    Got := RunPtCase(PtCases[I]);
    if Got <> PtExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 40 then
        WriteLn('golden ', I, ': ', Copy(PtCases[I], 1, 160), LineEnding,
          '  got      ', Copy(Got, 1, 700), LineEnding,
          '  expected ', Copy(PtExpected[I], 1, 700));
    end;
    Check(Got = PtExpected[I], 'pickletools golden ' + IntToStr(I));
  end;
  WriteLn('pickletools goldens: ', Bad, ' mismatches');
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

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
