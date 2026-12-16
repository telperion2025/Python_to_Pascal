program test_Binascii;

{ Console test runner for Binascii. Expected values are recorded
  from real CPython 3.12 (C binascii module) by
  src/binascii_goldens.py into binascii_goldens.inc. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Binascii;

{$I binascii_goldens.inc}

var
  PassCount, FailCount: Integer;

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

procedure CheckStr(const Expected, Actual, What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function HexToBytes(const H: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(H, I * 2 + 1, 2));
end;

function HexToStr(const H: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(H, I * 2 - 1, 2)));
end;

function BytesToHex(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + LowerCase(IntToHex(B[I], 2));
end;

function StrToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Ord(S[I]);
end;

function ErrName(E: Exception): string;
begin
  if E is EBinasciiError then
    Result := 'Error'
  else if E is EBinasciiValueError then
    Result := 'ValueError'
  else
    Result := E.ClassName;
end;

function RunCase(const C: TBinasciiCase): string;
var
  Data: TByteArray;
  S: string;
begin
  Data := HexToBytes(C.Arg);
  S := HexToStr(C.Arg);
  try
    if C.Func = 'a2b_uu' then
    begin
      if C.IsStr then
        Result := BytesToHex(A2bUu(S))
      else
        Result := BytesToHex(A2bUu(Data));
    end
    else if C.Func = 'b2a_uu' then
      Result := BytesToHex(B2aUu(Data, C.F1 <> 0))
    else if C.Func = 'a2b_base64' then
    begin
      if C.IsStr then
        Result := BytesToHex(A2bBase64(S, C.F1 <> 0))
      else
        Result := BytesToHex(A2bBase64(Data, C.F1 <> 0));
    end
    else if C.Func = 'b2a_base64' then
      Result := BytesToHex(B2aBase64(Data, C.F1 <> 0))
    else if C.Func = 'crc_hqx' then
      Result := IntToStr(CrcHqx(Data, LongWord(C.F1)))
    else if C.Func = 'crc32' then
      Result := IntToStr(Crc32(Data, LongWord(C.F1)))
    else if (C.Func = 'b2a_hex') or (C.Func = 'hexlify') then
    begin
      if C.SepKind = 0 then
      begin
        if C.Func = 'b2a_hex' then
          Result := BytesToHex(B2aHex(Data))
        else
          Result := BytesToHex(Hexlify(Data));
      end
      else if C.SepKind = 1 then
      begin
        if C.Func = 'b2a_hex' then
          Result := BytesToHex(B2aHex(Data, HexToBytes(C.Sep), LongInt(C.F1)))
        else
          Result := BytesToHex(Hexlify(Data, HexToBytes(C.Sep), LongInt(C.F1)));
      end
      else
      begin
        if C.Func = 'b2a_hex' then
          Result := BytesToHex(B2aHex(Data, HexToStr(C.Sep), LongInt(C.F1)))
        else
          Result := BytesToHex(Hexlify(Data, HexToStr(C.Sep), LongInt(C.F1)));
      end;
    end
    else if C.Func = 'a2b_hex' then
    begin
      if C.IsStr then
        Result := BytesToHex(A2bHex(S))
      else
        Result := BytesToHex(A2bHex(Data));
    end
    else if C.Func = 'unhexlify' then
    begin
      if C.IsStr then
        Result := BytesToHex(Unhexlify(S))
      else
        Result := BytesToHex(Unhexlify(Data));
    end
    else if C.Func = 'a2b_qp' then
    begin
      if C.IsStr then
        Result := BytesToHex(A2bQp(S, C.F1 <> 0))
      else
        Result := BytesToHex(A2bQp(Data, C.F1 <> 0));
    end
    else if C.Func = 'b2a_qp' then
      Result := BytesToHex(B2aQp(Data, C.F1 <> 0, C.F2 <> 0, C.F3 <> 0))
    else
      Result := 'unknown function ' + C.Func;
  except
    on E: Exception do
      Result := 'E:' + ErrName(E) + ':' + E.Message;
  end;
end;

procedure CheckGoldens;
var
  I: Integer;
begin
  for I := 0 to BinasciiCaseCount - 1 do
    CheckStr(BinasciiCases[I].Expect, RunCase(BinasciiCases[I]),
      Format('case %d %s(%s)', [I, BinasciiCases[I].Func,
        Copy(BinasciiCases[I].Arg, 1, 40)]));
end;

{ Doc examples from CPython's binascii.b2a_hex docstring, and the
  exception hierarchy (binascii.Error subclasses ValueError). }
procedure CheckDocExamples;
var
  Raised: Boolean;
begin
  CheckStr(BytesToHex(StrToBytes('b901ef')),
    BytesToHex(B2aHex(HexToBytes('b901ef'))), 'b2a_hex doc');
  CheckStr(BytesToHex(StrToBytes('b9:01:ef')),
    BytesToHex(Hexlify(HexToBytes('b901ef'), ':')), 'hexlify doc sep');
  CheckStr(BytesToHex(StrToBytes('b9_01ef')),
    BytesToHex(B2aHex(HexToBytes('b901ef'), StrToBytes('_'), 2)),
    'b2a_hex doc bytes_per_sep');
  Raised := False;
  try
    A2bHex('0');
  except
    on E: EBinasciiValueError do
      Raised := E is EBinasciiError;
  end;
  Check(Raised, 'binascii.Error is caught as ValueError');
end;

begin
  PassCount := 0;
  FailCount := 0;
  CheckGoldens;
  CheckDocExamples;
  WriteLn(Format('%d passed, %d failed.', [PassCount, FailCount]));
  if FailCount > 0 then
    Halt(1);
end.
