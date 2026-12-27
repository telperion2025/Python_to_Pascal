program test_Locale;

{ Console test runner for Locale. The steps in locale_goldens.inc ran in real
  CPython 3.12 first; src/locale_goldens.py explains them. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, BaseUnix, {$ENDIF} SysUtils, PyTypes, PyErrors,
  Json, StringX, TestKit, ServerKit, ContextLib, Warnings, Locale;

{$I locale_goldens.inc}

var
  { _override_localeconv }
  Overrides: TStringArray;
  Directory: string = '';

{ ---- literals of Python ---- }

type
  TLiteral = class
  private
    FText: string;
    FPos: Integer;
    procedure Skip;
    function Take(C: Char): Boolean;
    function Items(Stop: Char): TJsonValue;
  public
    function Value: TJsonValue;
  end;

procedure TLiteral.Skip;
begin
  while (FPos <= Length(FText)) and (FText[FPos] = ' ') do
    Inc(FPos);
end;

function TLiteral.Take(C: Char): Boolean;
begin
  Skip;
  Result := (FPos <= Length(FText)) and (FText[FPos] = C);
  if Result then
    Inc(FPos);
end;

function TLiteral.Items(Stop: Char): TJsonValue;
var
  List: array of TJsonValue;
begin
  List := nil;
  while not Take(Stop) do
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := Value();
    Take(',');
  end;
  if Stop = ')' then
    Result := PyTuple(List)
  else
    Result := JsonArray(List);
end;

function TLiteral.Value: TJsonValue;
var
  Start: Integer;
  S: string;
begin
  if Take('(') then
    Exit(Items(')'));
  if Take('[') then
    Exit(Items(']'));
  if Take('{') then
  begin
    Result := JsonNull;
    Result.Kind := jkObject;
    while not Take('}') do
    begin
      SetLength(Result.Keys, Length(Result.Keys) + 1);
      SetLength(Result.Values, Length(Result.Keys));
      Result.Keys[High(Result.Keys)] := Value().StringValue;
      Take(':');
      Result.Values[High(Result.Keys)] := Value();
      Take(',');
    end;
    Exit;
  end;
  Start := FPos;
  if Take('''') then
  begin
    Start := FPos;
    while FText[FPos] <> '''' do
      Inc(FPos);
    Result := JsonString(Copy(FText, Start, FPos - Start));
    Inc(FPos);
    Exit;
  end;
  while (FPos <= Length(FText)) and not (FText[FPos] in [',', ')', ']', '}'])
  do
    Inc(FPos);
  S := Copy(FText, Start, FPos - Start);
  case S of
    'None': Result := JsonNull;
    'True': Result := JsonBool(True);
  else
    if Pos('.', S) + Pos('e', S) > 0 then
      Result := JsonNumber(StrToFloat(S))
    else
      Result := JsonInt(StrToInt64(S));
  end;
end;

function Literal(const S: string): TJsonValue;
var
  L: TLiteral;
begin
  L := TLiteral.Create;
  L.FText := S;
  L.FPos := 1;
  Result := L.Value;
  L.Free;
end;

{ ---- helpers ---- }

procedure Override(var Conv: TLocaleConv);
var
  Item: string;
  V: TJsonValue;
  Numbers: TIntArray;
  I, P: Integer;
begin
  for Item in Overrides do
  begin
    P := Pos('=', Item);
    V := Literal(Copy(Item, P + 1, MaxInt));
    Numbers := nil;
    SetLength(Numbers, Length(V.Items));
    for I := 0 to High(Numbers) do
      Numbers[I] := V.Items[I].IntValue;
    case Copy(Item, 1, P - 1) of
      'decimal_point': Conv.DecimalPoint := V.StringValue;
      'thousands_sep': Conv.ThousandsSep := V.StringValue;
      'grouping': Conv.Grouping := Numbers;
      'mon_decimal_point': Conv.MonDecimalPoint := V.StringValue;
      'mon_thousands_sep': Conv.MonThousandsSep := V.StringValue;
      'mon_grouping': Conv.MonGrouping := Numbers;
      'currency_symbol': Conv.CurrencySymbol := V.StringValue;
      'int_curr_symbol': Conv.IntCurrSymbol := V.StringValue;
      'positive_sign': Conv.PositiveSign := V.StringValue;
      'negative_sign': Conv.NegativeSign := V.StringValue;
      'frac_digits': Conv.FracDigits := V.IntValue;
      'int_frac_digits': Conv.IntFracDigits := V.IntValue;
      'p_cs_precedes': Conv.PCsPrecedes := V.IntValue;
      'n_cs_precedes': Conv.NCsPrecedes := V.IntValue;
      'p_sep_by_space': Conv.PSepBySpace := V.IntValue;
      'n_sep_by_space': Conv.NSepBySpace := V.IntValue;
      'p_sign_posn': Conv.PSignPosn := V.IntValue;
      'n_sign_posn': Conv.NSignPosn := V.IntValue;
    end;
  end;
end;

function IntList(const A: TIntArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(A[I]);
  end;
  Result := '[' + Result + ']';
end;

function ConvText(const C: TLocaleConv): string;
begin
  Result := 'currency_symbol=' + PythonReprStr(C.CurrencySymbol) +
    #10'decimal_point=' + PythonReprStr(C.DecimalPoint) +
    #10'frac_digits=' + IntToStr(C.FracDigits) +
    #10'grouping=' + IntList(C.Grouping) +
    #10'int_curr_symbol=' + PythonReprStr(C.IntCurrSymbol) +
    #10'int_frac_digits=' + IntToStr(C.IntFracDigits) +
    #10'mon_decimal_point=' + PythonReprStr(C.MonDecimalPoint) +
    #10'mon_grouping=' + IntList(C.MonGrouping) +
    #10'mon_thousands_sep=' + PythonReprStr(C.MonThousandsSep) +
    #10'n_cs_precedes=' + IntToStr(C.NCsPrecedes) +
    #10'n_sep_by_space=' + IntToStr(C.NSepBySpace) +
    #10'n_sign_posn=' + IntToStr(C.NSignPosn) +
    #10'negative_sign=' + PythonReprStr(C.NegativeSign) +
    #10'p_cs_precedes=' + IntToStr(C.PCsPrecedes) +
    #10'p_sep_by_space=' + IntToStr(C.PSepBySpace) +
    #10'p_sign_posn=' + IntToStr(C.PSignPosn) +
    #10'positive_sign=' + PythonReprStr(C.PositiveSign) +
    #10'thousands_sep=' + PythonReprStr(C.ThousandsSep);
end;

function CategoryOf(const Name: string): Integer;
begin
  case Name of
    'ALL': Result := LC_ALL;
    'CTYPE', '': Result := LC_CTYPE;
    'NUMERIC': Result := LC_NUMERIC;
    'TIME': Result := LC_TIME;
    {$IFDEF UNIX}
    'MESSAGES': Result := LC_MESSAGES;
    {$ENDIF}
  else
    raise Exception.Create('no category ' + Name);
  end;
end;

function NameText(const N: TLocaleName): string;

  function One(const S: string): string;
  begin
    Result := 'None';
    if S <> '' then
      Result := PythonReprStr(S);
  end;

begin
  Result := '(' + One(N.Language) + ', ' + One(N.Encoding) + ')';
end;

function FloatText(const V: Double): string;
begin
  Result := FloatToStr(V);
  if Pos('.', Result) = 0 then
    Result := Result + '.0';
end;

function Sorted(A: TStringArray): string;
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
    for J := I downto 1 do
      if CompareStr(StrXfrm(A[J]), StrXfrm(A[J - 1])) < 0 then
      begin
        T := A[J];
        A[J] := A[J - 1];
        A[J - 1] := T;
      end;
  for I := 1 to High(A) do
    Check(StrColl(A[I - 1], A[I]) <= 0, 'StrColl like StrXfrm');
  Result := string.Join(' ', A);
end;

{$IFDEF UNIX}
var
  { what GetEnvironmentVariable of FPC reads }
  Env: array of string;
  EnvPointers: array of PChar;

function c_setenv(Name, Value: PChar; Overwrite: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';
function c_unsetenv(Name: PChar): LongInt; cdecl;
  external 'c' name 'unsetenv';

procedure SetEnv(const Name, Value: string);
var
  I: Integer;
begin
  c_setenv(PChar(Name), PChar(Value), 1);
  for I := 0 to High(Env) do
    if Pos(Name + '=', Env[I]) = 1 then
      Env[I] := '_=';
  SetLength(Env, Length(Env) + 1);
  Env[High(Env)] := Name + '=' + Value;
  SetLength(EnvPointers, Length(Env) + 1);
  for I := 0 to High(Env) do
    EnvPointers[I] := PChar(Env[I]);
  EnvPointers[High(EnvPointers)] := nil;
  envp := @EnvPointers[0];
end;

procedure ClearEnv;
const
  NAMES: array[0..4] of string = ('LC_ALL', 'LC_CTYPE', 'LANG', 'LANGUAGE',
    'LOCPATH');
var
  Name: string;
begin
  for Name in NAMES do
    c_unsetenv(PChar(Name));
  Env := nil;
  SetEnv('PATH', '/usr/bin:/bin');
end;

{ removes the directory of a script }
procedure RemoveTree(const Dir: string);
var
  R: TSearchRec;
begin
  if FindFirst(Dir + '/*', faAnyFile, R) = 0 then
  begin
    repeat
      if (R.Name = '.') or (R.Name = '..') then
        Continue;
      if (R.Attr and faDirectory) <> 0 then
        RemoveTree(Dir + '/' + R.Name)
      else
        DeleteFile(Dir + '/' + R.Name);
    until FindNext(R) <> 0;
    FindClose(R);
  end;
  RemoveDir(Dir);
end;

const
  LOCALEDEF = '/usr/bin/localedef';

{ makes the locale NAME.CHARMAP@MODIFIER in Directory }
function Compile(const Name: string): Boolean;
var
  Source, Charmap, Modifier: string;
  P: Integer;
begin
  P := Pos('.', Name);
  Source := Copy(Name, 1, P - 1);
  Charmap := Copy(Name, P + 1, MaxInt);
  Modifier := '';
  P := Pos('@', Charmap);
  if P > 0 then
  begin
    Modifier := Copy(Charmap, P, MaxInt);
    Charmap := Copy(Charmap, 1, P - 1);
  end;
  Result := ExecuteProcess(LOCALEDEF, ['-i', Source + Modifier, '-f',
    Charmap, Directory + '/' + Source + '.' + LowerCase(StringReplace(
    Charmap, '-', '', [rfReplaceAll])) + Modifier]) <= 1;
end;

procedure NewDirectory;
begin
  Directory := GetTempFileName('', 'locale');
  CreateDir(Directory);
end;

{ whether the files that localedef needs are here }
function CanCompile: Boolean;
begin
  if not FileExists(LOCALEDEF) then
    Exit(False);
  NewDirectory;
  Result := Compile('de_DE.UTF-8') and
    DirectoryExists(Directory + '/de_DE.utf8');
  RemoveTree(Directory);
  Directory := '';
end;

procedure WriteCatalog(const Path, Hex: string);
var
  F: File;
  I: Integer;
  B: Byte;
begin
  ForceDirectories(ExtractFileDir(Directory + '/' + Path));
  Assign(F, Directory + '/' + Path);
  Rewrite(F, 1);
  for I := 0 to Length(Hex) div 2 - 1 do
  begin
    B := StrToInt('$' + Copy(Hex, 2 * I + 1, 2));
    BlockWrite(F, B, 1);
  end;
  Close(F);
end;

function InfoItem(const Name: string): Integer;
begin
  case Name of
    'CODESET': Result := CODESET;
    'RADIXCHAR': Result := RADIXCHAR;
    'THOUSEP': Result := THOUSEP;
    'CRNCYSTR': Result := CRNCYSTR;
    'YESEXPR': Result := YESEXPR;
    'NOEXPR': Result := NOEXPR;
    'DAY_1': Result := DAY_1;
    'DAY_2': Result := DAY_2;
    'DAY_7': Result := DAY_7;
    'ABDAY_1': Result := ABDAY_1;
    'ABDAY_7': Result := ABDAY_7;
    'MON_1': Result := MON_1;
    'MON_3': Result := MON_3;
    'MON_12': Result := MON_12;
    'ABMON_1': Result := ABMON_1;
    'ABMON_3': Result := ABMON_3;
    'ABMON_12': Result := ABMON_12;
    'AM_STR': Result := AM_STR;
    'PM_STR': Result := PM_STR;
    'D_T_FMT': Result := D_T_FMT;
    'D_FMT': Result := D_FMT;
    'T_FMT': Result := T_FMT;
    'T_FMT_AMPM': Result := T_FMT_AMPM;
    'ERA': Result := ERA;
    'ERA_D_FMT': Result := ERA_D_FMT;
    'ERA_D_T_FMT': Result := ERA_D_T_FMT;
    'ERA_T_FMT': Result := ERA_T_FMT;
    'ALT_DIGITS': Result := ALT_DIGITS;
  else
    Result := StrToInt(Name);
  end;
end;

function DoUnixStep(const Verb: string; const A: TStringArray): string;
var
  Name, Dir: string;
begin
  Result := '';
  case Verb of
    'env': SetEnv(A[0], KitArg(A, 1));
    'default':
      if A = nil then
        Result := NameText(GetDefaultLocale)
      else
        Result := NameText(GetDefaultLocale(A));
    'reset': ResetLocale(CategoryOf(KitArg(A, 0, 'ALL')));
    'encoding': Result := GetEncoding;
    'preferred': Result := GetPreferredEncoding(KitArg(A, 0, '1') = '1');
    'info':
      for Name in A do
      begin
        if Result <> '' then
          Result := Result + #10;
        Result := Result + Name + '=' + NlLangInfo(InfoItem(Name));
      end;
    'gettext': Result := LibcGettext(KitArg(A, 0));
    'dgettext': Result := LibcDGettext(A[0], A[1]);
    'dcgettext': Result := LibcDCGettext(A[0], A[1], CategoryOf(A[2]));
    'textdomain': Result := LibcTextDomain(KitArg(A, 0));
    'bind':
      begin
        Dir := '';
        if KitArg(A, 1) <> '' then
          Dir := Directory;
        Result := StringReplace(LibcBindTextDomain(KitArg(A, 0), Dir),
          Directory, '<dir>', []);
      end;
    'codeset':
      begin
        Result := LibcBindTextDomainCodeset(A[0], KitArg(A, 1));
        if Result = '' then
          Result := 'None';
      end;
    'compile':
      begin
        NewDirectory;
        SetEnv('LOCPATH', Directory);
        for Name in A do
          Check(Compile(Name), 'localedef ' + Name);
      end;
    'mo': WriteCatalog(A[0], A[1]);
  else
    Result := 'unknown verb ' + Verb;
  end;
end;
{$ENDIF}

procedure EndAll;
begin
  Overrides := nil;
  SetLocale(LC_ALL, 'C');
  {$IFDEF UNIX}
  ClearEnv;
  LibcTextDomain('messages');
  if Directory <> '' then
    RemoveTree(Directory);
  {$ENDIF}
  Directory := '';
end;

function DoStep(const Verb: string; const A: TStringArray): string;
var
  Order: Integer;
  Text, Name: string;
begin
  Result := '';
  Text := KitArg(A, 0);
  case Verb of
    '': EndAll;
    'set':
      if Length(A) = 1 then
        Result := SetLocale(CategoryOf(Text))
      else
        Result := SetLocale(CategoryOf(Text), A[1]);
    'setnumber': Result := SetLocale(StrToInt(Text));
    'tuple':
      Result := SetLocale(CategoryOf(Text), LocaleName(KitArg(A, 1),
        KitArg(A, 2)));
    'get': Result := NameText(GetLocale(CategoryOf(Text)));
    'localeconv': Result := ConvText(LocaleConv);
    'conv': Overrides := A;
    'format':
      Result := FormatString(A[1], Literal(A[2]), Pos('g', Text) > 0,
        Pos('m', Text) > 0);
    'currency':
      Result := Currency(StrToFloat(A[1]), Pos('n', Text) = 0,
        Pos('g', Text) > 0, Pos('i', Text) > 0);
    'str': Result := LocaleStr(StrToFloat(Text));
    'atof': Result := FloatText(LocaleAtoF(Text));
    'atoi': Result := IntToStr(LocaleAtoI(Text));
    'delocalize': Result := Delocalize(Text);
    'localize':
      Result := Localize(A[1], Pos('g', Text) > 0, Pos('m', Text) > 0);
    'normalize':
      for Name in A do
      begin
        if Name <> A[0] then
          Result := Result + #10;
        Result := Result + Normalize(Name);
      end;
    'parse': Result := NameText(ParseLocaleName(Text));
    'build': Result := BuildLocaleName(LocaleName(Text, KitArg(A, 1)));
    'windows': Result := WindowsLocale(StrToInt('$' + Text));
    'coll':
      begin
        { not "case" with these wide ranges, which FPC 3.2.2 gets wrong on
          64-bit ARM }
        Order := StrColl(Text, KitArg(A, 1));
        Result := IntToStr(Ord(Order > 0) - Ord(Order < 0));
      end;
    'sort': Result := Sorted(Copy(A));
    'xfrm': Result := StrXfrm(Text);
  else
    {$IFDEF UNIX}
    Result := DoUnixStep(Verb, A);
    {$ELSE}
    Result := 'unknown verb ' + Verb;
    {$ENDIF}
  end;
end;

{$IFDEF UNIX}
{ lists that CPython 3.12 decodes only since a later release than the one
  of the goldens }
procedure CheckLists;
var
  S: string;
begin
  NewDirectory;
  SetEnv('LOCPATH', Directory);
  Compile('fa_IR.UTF-8');
  Compile('ja_JP.UTF-8');
  SetLocale(LC_ALL, 'fa_IR.UTF-8');
  S := NlLangInfo(ALT_DIGITS);
  CheckInt(100, Length(S.Split(';')), 'ALT_DIGITS');
  CheckStr(';'#$DB#$B9#$DB#$B9, Copy(S, Length(S) - 4, 5),
    'the last of ALT_DIGITS');
  SetLocale(LC_ALL, 'ja_JP.UTF-8');
  S := NlLangInfo(ERA);
  Check(Length(S.Split(';')) > 5, 'ERA');
  CheckStr('+:', Copy(S, 1, 2), 'the first of ERA');
  EndAll;
end;
{$ENDIF}

{ both routines are deprecated in Python 3.12 }
procedure CheckWarnings;
var
  Log: TCatchWarnings;
begin
  Log := TCatchWarnings.Create(Warnings.DefaultWarnings, True);
  Log.Enter;
  Warnings.SimpleFilter(waAlways);
  GetDefaultLocale;
  { the default locale need not exist here }
  try
    ResetLocale(LC_CTYPE);
  except
    on ELocaleError do;
  end;
  SetLocale(LC_ALL, 'C');
  Check(Log.RecordCount = 2, 'a warning each');
  if Log.RecordCount = 2 then
  begin
    CheckStr('''locale.getdefaultlocale'' is deprecated and slated for ' +
      'removal in Python 3.15. Use setlocale(), getencoding() and ' +
      'getlocale() instead.', Log.GetRecord(0).Message, 'GetDefaultLocale');
    CheckStr('Use locale.setlocale(locale.LC_ALL, "") instead',
      Log.GetRecord(1).Message, 'ResetLocale');
    Check((Log.GetRecord(0).Category = EDeprecationWarning) and
      (Log.GetRecord(1).Category = EDeprecationWarning), 'their category');
  end;
  Warnings.SimpleFilter(waError);
  try
    GetDefaultLocale;
    Check(False, 'the warning as an error');
  except
    on EDeprecationWarning do
      Check(True, 'the warning as an error');
  end;
  { the filters from before }
  Log.Exit(ContextLib.EmptyExcInfo);
  Log.Free;
end;

{$IFDEF WINDOWS}
{ what Lib/test/test__locale.py and test_locale.py of CPython expect }
procedure CheckWindows;
var
  C: TLocaleConv;
begin
  SetLocale(LC_ALL, 'de_DE');
  C := LocaleConv;
  CheckStr(',', C.DecimalPoint, 'German decimal point');
  CheckStr('.', C.ThousandsSep, 'German thousands separator');
  CheckStr('1.234.567,5', FormatString('%.1f', [1234567.5], True), 'German');
  SetLocale(LC_ALL, 'en_US');
  C := LocaleConv;
  CheckStr('.', C.DecimalPoint, 'American decimal point');
  CheckStr(',', C.ThousandsSep, 'American thousands separator');
  CheckStr('$1,234.50', Currency(1234.5, True, True), 'dollars');
  SetLocale(LC_ALL, '');
  Check(SetLocale(LC_ALL) <> 'C', 'the locale of the user');
  SetLocale(LC_ALL, 'C');
  Check(Pos('_', GetDefaultLocale.Language) = 3, 'GetDefaultLocale');
  CheckStr('cp', Copy(GetDefaultLocale.Encoding, 1, 2), 'its encoding');
  CheckStr(GetDefaultLocale.Encoding, GetEncoding, 'GetEncoding');
  CheckStr(GetEncoding, GetPreferredEncoding, 'GetPreferredEncoding');
  try
    SetLocale(99);
    Check(False, 'a wrong category');
  except
    on E: ELocaleError do
      CheckStr('invalid locale category', E.Message, 'a wrong category');
  end;
end;
{$ENDIF}

var
  Count: Integer;
begin
  PassCount := 0;
  FailCount := 0;
  { the calls below would show the warnings of deprecated routines }
  Warnings.SimpleFilter(waIgnore);
  DefaultFormatSettings.DecimalSeparator := '.';
  LocaleConvHook := @Override;
  EndAll;
  Count := Length(STEPS);
  {$IFDEF UNIX}
  if CanCompile then
    CheckLists
  else
  begin
    WriteLn('no localedef: the scripts with compiled locales are left out');
    Count := 0;
    while (STEPS[Count].C <> '') or (Pos('Compiled', STEPS[Count].R) = 0) do
      Inc(Count);
  end;
  {$ENDIF}
  KitRun(STEPS[0..Count - 1], @DoStep);
  CheckWarnings;
  {$IFDEF WINDOWS}
  CheckWindows;
  {$ENDIF}
  Halt(TestFinish);
end.
