program test_ReLocale;

{ Bytes patterns with the flag LOCALE in four locales, checked against CPython
  (src/re_locale_goldens.py). The tables of letters come with the results, so
  the test does not need the locales; those that the machine has are also set
  with Locale.SetLocale, which must give the same tables. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Re, ReVM, Locale;

{$I re_locale_goldens.inc}

var
  Passed, Failed: Integer;

procedure Check(const Name, Got, Want: string);
begin
  if Got = Want then
  begin
    Inc(Passed);
    Exit;
  end;
  Inc(Failed);
  WriteLn('FAIL ', Name, #10'  got  ', Got, #10'  want ', Want);
end;

function UnHex(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, System.Length(S) div 2);
  for I := 1 to System.Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

function TableHex(const T: TReByteTable): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to 255 do
    Result := Result + LowerCase(IntToHex(T[I], 2));
end;

function AlnumText: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to 255 do
    Result := Result + Chr(48 + Ord(I in ReLocaleAlnum));
end;

procedure SetTables(N: Integer);
var
  I: Integer;
  Lower, Upper: RawByteString;
begin
  Lower := UnHex(LOCALE_TABLES[N, 2]);
  Upper := UnHex(LOCALE_TABLES[N, 3]);
  ReLocaleAlnum := [];
  for I := 0 to 255 do
  begin
    if LOCALE_TABLES[N, 1][I + 1] = '1' then
      Include(ReLocaleAlnum, Byte(I));
    ReLocaleLower[I] := Ord(Lower[I + 1]);
    ReLocaleUpper[I] := Ord(Upper[I + 1]);
  end;
end;

{ the number of matches and a sum over their places }
function Matches(const Pattern, Subject: RawByteString;
  Flags: Integer): string;
var
  P: TRePattern;
  List: TReMatchList;
  I, G: Integer;
  Sum: Int64;

  procedure Add(V: Integer);
  begin
    Sum := (Sum * 31 + V + 2) mod 1000003;
  end;

begin
  P := Re.ReCompileBytes(Pattern, Flags);
  G := P.Groups;
  if G > 1 then
    G := 1;
  Sum := 0;
  List := P.FindIter(Subject);
  for I := 0 to High(List) do
  begin
    Add(List[I].Start);
    Add(List[I].EndOf);
    Add(List[I].Start(G));
    Add(List[I].EndOf(G));
  end;
  Result := Format('%d:%d', [System.Length(List), Sum]);
  for I := 0 to High(List) do
    List[I].Free;
end;

procedure TestCases;
var
  I, N, Flags: Integer;
  Subject: RawByteString;
  Want: TStringArray;
begin
  Subject := UnHex(LOCALE_SUBJECT);
  { the tables a program starts with }
  Check('alnum at the start', AlnumText, LOCALE_TABLES[0, 1]);
  Check('lower at the start', TableHex(ReLocaleLower), LOCALE_TABLES[0, 2]);
  Check('upper at the start', TableHex(ReLocaleUpper), LOCALE_TABLES[0, 3]);
  for N := 0 to High(LOCALE_TABLES) do
  begin
    SetTables(N);
    for I := 0 to High(LOCALE_CASES) do
    begin
      Flags := RE_LOCALE;
      if LOCALE_CASES[I, 1] = 'I' then
        Flags := Flags or RE_IGNORECASE;
      Want := LOCALE_CASES[I, 2].Split([' ']);
      Check(LOCALE_TABLES[N, 0] + ' ' + UnHex(LOCALE_CASES[I, 0]) + ' ' +
        LOCALE_CASES[I, 1],
        Matches(UnHex(LOCALE_CASES[I, 0]), Subject, Flags), Want[N]);
    end;
  end;
  ReVM.ReResetLocale;
  Check('alnum after the reset', AlnumText, LOCALE_TABLES[0, 1]);
end;

procedure TestSetLocale;
var
  N, Found: Integer;
begin
  Found := 0;
  for N := High(LOCALE_TABLES) downto 0 do
  begin
    try
      Locale.SetLocale(LC_ALL, LOCALE_TABLES[N, 0]);
    except
      on E: ELocaleError do
        Continue;
    end;
    Inc(Found);
    {$IFNDEF LINUX}
    { the tables of other systems have some more letters }
    if N > 0 then
      Continue;
    {$ENDIF}
    Check('alnum ' + LOCALE_TABLES[N, 0], AlnumText, LOCALE_TABLES[N, 1]);
    Check('lower ' + LOCALE_TABLES[N, 0], TableHex(ReLocaleLower),
      LOCALE_TABLES[N, 2]);
    Check('upper ' + LOCALE_TABLES[N, 0], TableHex(ReLocaleUpper),
      LOCALE_TABLES[N, 3]);
  end;
  WriteLn(Found, ' of ', System.Length(LOCALE_TABLES),
    ' locales are on this machine');
end;

begin
  TestCases;
  TestSetLocale;
  WriteLn('passed: ', Passed, ' failed: ', Failed);
  if Failed > 0 then
    Halt(1);
end.
