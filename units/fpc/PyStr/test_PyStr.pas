program test_PyStr;

{ Console test runner for PyStr. The cases and the checksums of
  pystr_goldens.inc are from real CPython 3.12 (src/pystr_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, PyStr;

{$I pystr_goldens.inc}

function Bool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function List(const Items: TStringArray): string;
var
  I: Integer;
begin
  Result := IntToStr(Length(Items));
  for I := 0 to High(Items) do
    Result := Result + #2 + Items[I];
end;

{ the methods without an argument }
function Plain(const Name, S: string): string;
begin
  case Name of
    'lower': Result := PyStr.Lower(S);
    'upper': Result := PyStr.Upper(S);
    'title': Result := PyStr.Title(S);
    'capitalize': Result := PyStr.Capitalize(S);
    'swapcase': Result := PyStr.SwapCase(S);
    'casefold': Result := PyStr.CaseFold(S);
    'isalpha': Result := Bool(PyStr.IsAlpha(S));
    'isalnum': Result := Bool(PyStr.IsAlnum(S));
    'isascii': Result := Bool(PyStr.IsAscii(S));
    'isdecimal': Result := Bool(PyStr.IsDecimal(S));
    'isdigit': Result := Bool(PyStr.IsDigit(S));
    'isnumeric': Result := Bool(PyStr.IsNumeric(S));
    'islower': Result := Bool(PyStr.IsLower(S));
    'isupper': Result := Bool(PyStr.IsUpper(S));
    'istitle': Result := Bool(PyStr.IsTitle(S));
    'isprintable': Result := Bool(PyStr.IsPrintable(S));
    'isspace': Result := Bool(PyStr.IsSpace(S));
  else
    raise Exception.Create('no method ' + Name);
  end;
end;

{ A: the name, the text and the other arguments; the result is the last }
function Run(const A: TStringArray): string;
var
  S, X, Before, Middle, After: string;
  N, I: Integer;
  Items: TStringArray;

  function Num(Which, Default: Integer): Integer;
  begin
    if Which < N then
      Result := StrToInt(A[Which])
    else
      Result := Default;
  end;

begin
  S := A[1];
  { how many there are without the result }
  N := High(A);
  X := '';
  if N > 2 then
    X := A[2];
  case A[0] of
    'count': Result := IntToStr(PyStr.Count(S, X, Num(3, 0),
      Num(4, STR_END)));
    'find': Result := IntToStr(PyStr.Find(S, X, Num(3, 0),
      Num(4, STR_END)));
    'rfind': Result := IntToStr(PyStr.RFind(S, X, Num(3, 0),
      Num(4, STR_END)));
    'index': Result := IntToStr(PyStr.Index(S, X, Num(3, 0),
      Num(4, STR_END)));
    'rindex': Result := IntToStr(PyStr.RIndex(S, X, Num(3, 0),
      Num(4, STR_END)));
    'startswith': Result := Bool(PyStr.StartsWith(S, X, Num(3, 0),
      Num(4, STR_END)));
    'endswith': Result := Bool(PyStr.EndsWith(S, X, Num(3, 0),
      Num(4, STR_END)));
    'strip':
      if N = 2 then
        Result := PyStr.Strip(S)
      else
        Result := PyStr.Strip(S, X);
    'lstrip':
      if N = 2 then
        Result := PyStr.LStrip(S)
      else
        Result := PyStr.LStrip(S, X);
    'rstrip':
      if N = 2 then
        Result := PyStr.RStrip(S)
      else
        Result := PyStr.RStrip(S, X);
    'center':
      if N = 3 then
        Result := PyStr.Center(S, Num(2, 0))
      else
        Result := PyStr.Center(S, Num(2, 0), A[3]);
    'ljust':
      if N = 3 then
        Result := PyStr.LJust(S, Num(2, 0))
      else
        Result := PyStr.LJust(S, Num(2, 0), A[3]);
    'rjust':
      if N = 3 then
        Result := PyStr.RJust(S, Num(2, 0))
      else
        Result := PyStr.RJust(S, Num(2, 0), A[3]);
    'zfill': Result := PyStr.ZFill(S, Num(2, 0));
    'expandtabs': Result := PyStr.ExpandTabs(S, Num(2, 0));
    'replace': Result := PyStr.Replace(S, X, A[3], Num(4, -1));
    'split':
      if N = 3 then
        Result := List(PyStr.Split(S, Num(2, 0)))
      else
        Result := List(PyStr.Split(S, X, Num(3, 0)));
    'rsplit':
      if N = 3 then
        Result := List(PyStr.RSplit(S, Num(2, 0)))
      else
        Result := List(PyStr.RSplit(S, X, Num(3, 0)));
    'splitlines': Result := List(PyStr.SplitLines(S, X = 'True'));
    'removeprefix': Result := PyStr.RemovePrefix(S, X);
    'removesuffix': Result := PyStr.RemoveSuffix(S, X);
    'partition', 'rpartition':
      begin
        if A[0] = 'partition' then
          PyStr.Partition(S, X, Before, Middle, After)
        else
          PyStr.RPartition(S, X, Before, Middle, After);
        Result := '3'#2 + Before + #2 + Middle + #2 + After;
      end;
    'translate': Result := PyStr.Translate(S,
      PyStr.MakeTrans(X, A[3], A[4]));
    'join':
      begin
        Items := nil;
        SetLength(Items, N - 2);
        for I := 2 to N - 1 do
          Items[I - 2] := A[I];
        Result := PyStr.Join(S, Items);
      end;
    'item': Result := PyStr.CharAt(S, Num(2, 0));
    'slice': Result := PyStr.Slice(S, Num(2, 0), Num(3, 0));
  else
    Result := Plain(A[0], S);
  end;
end;

procedure TestCases;
var
  I: Integer;
  A: TStringArray;
  Got: string;
begin
  for I := 0 to High(CASES) do
  begin
    A := CASES[I].Split([#1]);
    try
      Got := Run(A);
    except
      on E: EPyError do
        Got := '!' + E.PyName + ': ' + E.Message;
    end;
    CheckStr(A[High(A)], Got, IntToStr(I) + ' ' + A[0]);
  end;
end;

{ every method on every character }
procedure TestDigests;
var
  I, J, Cp: Integer;
  Sum: LongWord;
  Got: string;
  One: TIntArray;
begin
  One := nil;
  SetLength(One, 1);
  for I := 0 to High(DIGESTS) do
  begin
    Sum := $811C9DC5;
    for Cp := 0 to $10FFFF do
    begin
      One[0] := Cp;
      Got := Plain(DIGESTS[I].Name, PyStr.FromCodePoints(One));
      for J := 1 to Length(Got) do
        Sum := LongWord((QWord(Sum xor Ord(Got[J])) * $01000193) and
          $FFFFFFFF);
    end;
    Check(Sum = DIGESTS[I].Sum, 'all characters: ' + DIGESTS[I].Name);
  end;
end;

{ what the cases do not have }
procedure TestOthers;
begin
  { bytes that are no UTF-8 stay, and count as a character each }
  CheckInt(4, PyStr.Len('a'#$C3'b'#$FF), 'length with wrong bytes');
  CheckStr('A'#$C3'B'#$FF, PyStr.Upper('a'#$C3'b'#$FF), 'upper of them');
  Check(not PyStr.IsAlpha(#$E9), 'a wrong byte is no letter');
  CheckInt(3, PyStr.Len(#$E0#$80#$80), 'too long a form');
  CheckInt(1, PyStr.Len(#$ED#$A0#$80), 'a surrogate');
  CheckInt(4, PyStr.Len(#$F4#$90#$80#$80), 'a number too large');
  Check(PyStr.StartsWith('abc', ['x', 'ab']), 'one of two prefixes');
  Check(not PyStr.EndsWith('abc', ['x', 'ab']), 'none of two suffixes');
  Check(PyStr.EndsWith('abc', ['x', 'ab'], 0, 2), 'a suffix in a range');
  CheckStr('3'#2'a'#2#$C3#$A9#2'b', List(PyStr.Chars('a'#$C3#$A9'b')),
    'list of a str');
end;

begin
  TestCases;
  TestDigests;
  TestOthers;
  Halt(TestFinish);
end.
