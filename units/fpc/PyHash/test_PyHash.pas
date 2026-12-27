program test_PyHash;

{ Console test runner for PyHash. The expected values are from CPython
  3.12.13 (src/pyhash_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, BigNum, PyHash;

{$I pyhash_goldens.inc}

function FromHex(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function HashOf(const Kind, Value: string): Int64;
var
  Data: TByteArray;
  Text: string;
  Parts: TStringArray;
  Hashes: array of Int64;
  I: Integer;
begin
  if Kind = 'int' then
    Exit(PyHash.HashBigInt(BigNum.BigFromString(Value)));
  if Kind = 'tuple' then
  begin
    Hashes := nil;
    if Value <> '' then
    begin
      Parts := Value.Split([',']);
      SetLength(Hashes, Length(Parts));
      for I := 0 to High(Parts) do
        Hashes[I] := PyHash.HashInt(StrToInt64(Parts[I]));
    end;
    Exit(PyHash.HashTuple(Hashes));
  end;
  Data := FromHex(Value);
  if Kind = 'bytes' then
    Exit(PyHash.HashBytes(Data));
  Text := '';
  for I := 0 to High(Data) do
    Text := Text + Chr(Data[I]);
  Result := PyHash.HashStr(Text);
end;

var
  I: Integer;
  F: TStringArray;
begin
  for I := 0 to High(cHashCases) do
  begin
    F := cHashCases[I].Split(['|']);
    PyHash.SetHashSeed(LongWord(StrToInt64(F[1])));
    TestKit.CheckStr(F[3], IntToStr(HashOf(F[0], F[2])),
      F[0] + ' ' + F[1] + ' ' + F[2]);
  end;
  PyHash.SetHashSeed(0);
  { a small number, once more without the big ones }
  TestKit.CheckStr('-2', IntToStr(PyHash.HashInt(-1)), 'hash(-1)');
  TestKit.CheckStr('-4', IntToStr(PyHash.HashInt(Low(Int64))),
    'hash(-2**63)');
  { bytes that are not UTF-8 still have a hash }
  TestKit.Check(PyHash.HashStr(#$E4 + 'x') <> PyHash.HashStr('x'),
    'a stray byte');
  Halt(TestKit.TestFinish);
end.
