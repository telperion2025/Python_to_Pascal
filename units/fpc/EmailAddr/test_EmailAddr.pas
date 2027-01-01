program test_EmailAddr;

{ Console test runner for EmailAddr. The answers in emailaddr_goldens.inc
  are from the email package of CPython 3.12, see src/emailaddr_goldens.py.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, StringX, TestKit, EmailAddr;

type
  TCase = record
    What, A, R: string;        { the arguments are separated by #0 }
  end;

{$I emailaddr_goldens.inc}

function PairText(const P: TEmailPair): string;
begin
  Result := '(' + PythonReprStr(P.RealName) + ', ' +
    PythonReprStr(P.Address) + ')';
end;

function ListText(const L: TEmailPairs): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PairText(L[I]);
  end;
  Result := Result + ']';
end;

{ what an operator of AddressList gives }
function OperatorText(const What: string; const A: TStringArray): string;
var
  X, Y, Z: TAddressList;
begin
  X := TAddressList.Create(A[0]);
  Y := TAddressList.Create(A[1]);
  Z := nil;
  try
    case What of
      'union': Z := X.Union(Y);
      'difference': Z := X.Difference(Y);
      'iunion': X.UnionUpdate(Y);
      'idifference': X.DifferenceUpdate(Y);
      'itself': X.DifferenceUpdate(X);
    end;
    if Z <> nil then
      Result := ListText(Z.Addresses)
    else
      Result := ListText(X.Addresses);
  finally
    X.Free;
    Y.Free;
    Z.Free;
  end;
end;

procedure RunCase(const C: TCase);
var
  Args: TStringArray;
  Rest, Got: string;
  P: Integer;
begin
  Args := nil;
  Rest := C.A;
  repeat
    P := Pos(#0, Rest + #0);
    SetLength(Args, Length(Args) + 1);
    Args[High(Args)] := Copy(Rest, 1, P - 1);
    Delete(Rest, 1, P);
  until (Rest = '') and (P > Length(Rest));
  { an empty last argument leaves nothing to read }
  if (C.A <> '') and (C.A[Length(C.A)] = #0) then
  begin
    SetLength(Args, Length(Args) + 1);
    Args[High(Args)] := '';
  end;
  case C.What of
    'parse': Got := PairText(ParseAddr(Args[0]));
    'loose': Got := PairText(ParseAddr(Args[0], False));
    'get': Got := ListText(GetAddresses(Args));
    'getloose': Got := ListText(GetAddresses(Args, False));
    'format': Got := PythonReprStr(FormatAddr(Args[0], Args[1]));
    'union', 'difference', 'iunion', 'idifference', 'itself':
      Got := OperatorText(C.What, Args);
  else
    Got := 'unknown case';
  end;
  CheckStr(C.R, Got, C.What + ' ' + PythonReprStr(C.A));
end;

procedure TestOwn;
var
  L: TAddressList;
  Got: string;
begin
  CheckStr('[]', ListText(GetAddresses([])), 'no fields');
  L := TAddressList.Create('a@b, C <c@d>');
  try
    TestKit.CheckInt(2, L.Count, 'len');
    TestKit.CheckStr('C', L[-1].RealName, 'last');
    TestKit.Check(L.Contains(L[0]), 'in');
    Got := '';
    try
      L[2];
    except
      on E: EPyIndexError do
        Got := E.Message;
    end;
    TestKit.CheckStr('list index out of range', Got, 'index');
  finally
    L.Free;
  end;
  Got := '';
  try
    FormatAddr('a', 'a@'#$C3#$A9);
  except
    on E: EPyUnicodeError do
      Got := E.Message;
  end;
  CheckStr('the address is not ASCII: position 2', Got, 'address');
end;

var
  I: Integer;

begin
  for I := 0 to High(CASES) do
    RunCase(CASES[I]);
  TestOwn;
  if TestFinish <> 0 then
    Halt(1);
end.
