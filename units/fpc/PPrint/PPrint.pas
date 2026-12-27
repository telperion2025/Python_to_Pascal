unit PPrint;

{ PPrint - Free Pascal port of Python's pprint module.

  Translated from CPython Lib/pprint.py (3.12). Two value models:
  - TPickleValue (units/fpc/Pickle), the full Python value model:
    PpFormatValue/PpSafeReprValue/PpPrintValue transliterate
    _safe_repr (with underscore_numbers and depth), _format, the
    _dispatch entries for dict/list/tuple/set/frozenset/str/bytes/
    bytearray, _format_dict_items, _format_items (compact mode),
    _pprint_str (str.splitlines(True) and re's \S*\s* chunks over
    Unicode whitespace) and _wrap_bytes_repr. Other values (None,
    bool, float, datetime, timedelta, timezone) print with
    builtins.repr. Dict items and set members are sorted with
    _safe_key semantics through CPython 3.12's listsort
    (ReprLib.PyListSort): Python's <, else ordering by type name.
    The PrettyPrinter ValueErrors (negative indent or depth, zero
    width) are EPPrintError with CPython's text. Checked against
    2025 goldens recorded from CPython 3.12.13
    (src/pprint_goldens.py), the values passed pickled.
  - TJsonValue (the original API): PpSafeRepr/PpFormat/PpPrint over
    null/bool/int/float/string/array/object (arrays print as lists).

  Documented gaps and adaptations:
  - Two incomparable values of the same type (for example tuples
    whose elements compare int with str) are ordered by id() in
    CPython; a value tree has no ids, so they keep their order.
  - OrderedDict, defaultdict, Counter, ChainMap, deque, UserDict,
    UserList, UserString, SimpleNamespace, mappingproxy and
    dataclass instances are values that ReprLib makes
    (ReprLib.PyOrderedDict and so on). Recursion markers cannot
    arise (value trees are acyclic).
  - depth=None is Depth 0; CPython's depth=0 ValueError is
    therefore not representable (negative depths raise it).
  - PpFormat returns the text. PpPrint and PpPrintValue write it with
    WriteLn; with a third parameter, to a stream of PyIO or to
    Sys.SysStdout.
  - The TJsonValue formatter keeps its documented scope: no
    underscore_numbers, sort key approximated by (key, safe-repr). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyIO, Json, Pickle;

type
  EPPrintError = class(Exception);

  TPPrintOptions = record
    Width: Integer;
    Indent: Integer;
    Depth: Integer;      { 0 = unlimited }
    Compact: Boolean;
    SortDicts: Boolean;
    UnderscoreNumbers: Boolean;  { value-model formatter only }
  end;

function PpDefaultOptions: TPPrintOptions;
function PpReprStr(const S: string): string;
function PpSafeRepr(const V: TJsonValue; Depth: Integer = 0): string;
function PpFormat(const V: TJsonValue; const Opts: TPPrintOptions): string;
function PpFormatDefault(const V: TJsonValue): string;
procedure PpPrint(const V: TJsonValue; const Opts: TPPrintOptions);

{ pprint over the full Python value model (Pickle's TPickleValue):
  pformat, saferepr and pprint. EPPrintError carries CPython's
  ValueError text for a negative indent or depth and a zero width. }
function PpFormatValue(const V: TPickleValue;
  const Opts: TPPrintOptions): string;
function PpSafeReprValue(const V: TPickleValue): string;
procedure PpPrintValue(const V: TPickleValue; const Opts: TPPrintOptions);
{ into Stream; nil is sys.stdout }
procedure PpPrintValue(const V: TPickleValue; const Opts: TPPrintOptions;
  Stream: TTextIOBase); overload;
{ pp(): pprint with the dictionaries as they are }
procedure Pp(const V: TPickleValue; Stream: TTextIOBase = nil);
{ isreadable(): would eval() read saferepr() of it? The method of a
  PrettyPrinter gives the same, because it passes its depth over }
function PpIsReadable(const V: TPickleValue): Boolean;
{ isrecursive(): False, because a value cannot contain itself here }
function PpIsRecursive(const V: TPickleValue): Boolean;

implementation

uses
  StringX, BigNum, ReprLib, Sys;

type
  TSafeRepr = record
    Rep: string;
    Readable: Boolean;
    Recursive: Boolean;
  end;

function PpDefaultOptions: TPPrintOptions;
begin
  { the same as in Python }
  Result.Width := 80;
  Result.Indent := 1;
  Result.Depth := 0;
  { all levels }
  Result.Compact := False;
  Result.SortDicts := True;
  Result.UnderscoreNumbers := False;
end;

function PpReprStr(const S: string): string;
var
  I: Integer;
  Quote: Char;
  HasSingle, HasDouble: Boolean;
  C: Byte;
begin
  HasSingle := False;
  HasDouble := False;
  for I := 1 to Length(S) do
    if S[I] = '''' then
      HasSingle := True
    else if S[I] = '"' then
      HasDouble := True;
  { Python prefers the single quote, unless only that one is inside }
  if HasSingle and not HasDouble then
    Quote := '"'
  else
    Quote := '''';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    C := Byte(Ord(S[I]));
    if S[I] = Quote then
      Result := Result + '\' + Quote
    else if S[I] = '\' then
      Result := Result + '\\'
    else if S[I] = #10 then
      Result := Result + '\n'
    else if S[I] = #13 then
      Result := Result + '\r'
    else if S[I] = #9 then
      Result := Result + '\t'
    else if (C < $20) or (C = $7F) then
      Result := Result + Format('\x%.2x', [C])
    else
      Result := Result + S[I];
  end;
  Result := Result + Quote;
end;

function SafeRepr(const V: TJsonValue; const Opts: TPPrintOptions;
  Level: Integer): TSafeRepr; forward;

function SortedKeyIndices(const V: TJsonValue; const Opts: TPPrintOptions): TIntArray;
var
  I, J, Idx: Integer;
  KeyI, KeyJ: string;
  RepI, RepJ: string;
  Tmp: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Keys));
  { begin with the order in which they stand }
  for I := 0 to High(V.Keys) do
    Result[I] := I;
  { a simple exchange sort is enough here }
  for I := 0 to High(Result) do
    for J := I + 1 to High(Result) do
    begin
      KeyI := V.Keys[Result[I]];
      KeyJ := V.Keys[Result[J]];
      if (KeyJ < KeyI) then
      begin
        Tmp := Result[I];
        Result[I] := Result[J];
        Result[J] := Tmp;
      end
      else if (KeyJ = KeyI) then
      { the same key twice: go by the values }
      begin
        RepI := SafeRepr(V.Values[Result[I]], Opts, 0).Rep;
        RepJ := SafeRepr(V.Values[Result[J]], Opts, 0).Rep;
        if RepJ < RepI then
        begin
          Tmp := Result[I];
          Result[I] := Result[J];
          Result[J] := Tmp;
        end;
      end;
    end;
  { the compiler wants the variable to be used }
  Idx := Result[0] - Result[0];  { silence }
end;

function SafeRepr(const V: TJsonValue; const Opts: TPPrintOptions;
  Level: Integer): TSafeRepr;
var
  I, Idx: Integer;
  KRep, VRep: TSafeRepr;
  Parts: TStringArray;
  Order: TIntArray;
begin
  Result.Readable := True;
  Result.Recursive := False;
  case V.Kind of
    jkNull:
      Result.Rep := 'None';
    jkBool:
      if V.BoolValue then
        Result.Rep := 'True'
      else
        Result.Rep := 'False';
    jkNumber:
      if V.IsInt then
        Result.Rep := IntToStr(V.IntValue)
      else
        { the shortest text that gives the same number again }
        Result.Rep := PythonFloatRepr(V.NumberValue);
    jkString:
      Result.Rep := PpReprStr(V.StringValue);
    jkArray:
      begin
        if Length(V.Items) = 0 then
        begin
          Result.Rep := '[]';
          Exit;
        end;
        { too deep, so show only dots }
        if (Opts.Depth <> 0) and (Level >= Opts.Depth) then
        begin
          Result.Rep := '[...]';
          Result.Readable := False;
          Exit;
        end;
        { the text of each part, one level deeper }
        Parts := nil;
        for I := 0 to High(V.Items) do
        begin
          KRep := SafeRepr(V.Items[I], Opts, Level + 1);
          SetLength(Parts, Length(Parts) + 1);
          Parts[High(Parts)] := KRep.Rep;
          Result.Readable := Result.Readable and KRep.Readable;
          Result.Recursive := Result.Recursive or KRep.Recursive;
        end;
        Result.Rep := '[';
        for I := 0 to High(Parts) do
        { now all together in one line }
        begin
          if I > 0 then
            Result.Rep := Result.Rep + ', ';
          Result.Rep := Result.Rep + Parts[I];
        end;
        Result.Rep := Result.Rep + ']';
      end;
  else
    { jkObject }
    begin
      if Length(V.Keys) = 0 then
      begin
        Result.Rep := '{}';
        Exit;
      end;
      if (Opts.Depth <> 0) and (Level >= Opts.Depth) then
      begin
        Result.Rep := '{...}';
        Result.Readable := False;
        Exit;
      end;
      { the keys in order, or as they stand }
      if Opts.SortDicts then
        Order := SortedKeyIndices(V, Opts)
      else
      begin
        SetLength(Order, Length(V.Keys));
        for I := 0 to High(V.Keys) do
          Order[I] := I;
      end;
      Parts := nil;
      for I := 0 to High(Order) do
      begin
        { key and value with a colon }
        Idx := Order[I];
        KRep := SafeRepr(JsonString(V.Keys[Idx]), Opts, Level + 1);
        VRep := SafeRepr(V.Values[Idx], Opts, Level + 1);
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := KRep.Rep + ': ' + VRep.Rep;
        Result.Readable := Result.Readable and KRep.Readable and VRep.Readable;
        Result.Recursive := Result.Recursive or KRep.Recursive or VRep.Recursive;
      end;
      Result.Rep := '{';
      for I := 0 to High(Parts) do
      begin
        if I > 0 then
          Result.Rep := Result.Rep + ', ';
        Result.Rep := Result.Rep + Parts[I];
      end;
      Result.Rep := Result.Rep + '}';
    end;
  end;
end;

function PpSafeRepr(const V: TJsonValue; Depth: Integer): string;
var
  Opts: TPPrintOptions;
begin
  Opts := PpDefaultOptions;
  Opts.Depth := Depth;
  Result := SafeRepr(V, Opts, 0).Rep;
end;

{ ---- _format machinery (transliterated) ---- }

type
  TFormatter = class
  private
    Opts: TPPrintOptions;
    procedure FormatValue(const V: TJsonValue; var B: PyTypes.TStringBuilder;
      Indent, Allowance, Level: Integer);
    procedure FormatItems(const Items: array of TJsonValue;
      var B: PyTypes.TStringBuilder; Indent, Allowance, Level: Integer);
    procedure FormatDictItems(const V: TJsonValue;
      var B: PyTypes.TStringBuilder; Indent, Allowance, Level: Integer);
    procedure FormatStr(const S: string; var B: PyTypes.TStringBuilder;
      Indent, Allowance, Level: Integer);
  public
    constructor Create(const AOpts: TPPrintOptions); reintroduce;
    function Run(const V: TJsonValue): string;
  end;

constructor TFormatter.Create(const AOpts: TPPrintOptions);
begin
  inherited Create;
  Opts := AOpts;
end;

function TFormatter.Run(const V: TJsonValue): string;
var
  B: PyTypes.TStringBuilder;
begin
  { build the text in pieces }
  PyTypes.SBInit(B);
  FormatValue(V, B, 0, 0, 0);
  Result := PyTypes.SBToString(B);
end;

procedure TFormatter.FormatValue(const V: TJsonValue;
  var B: PyTypes.TStringBuilder; Indent, Allowance, Level: Integer);
var
  R: TSafeRepr;
  MaxWidth: Integer;
begin
  { first try to get it into one line }
  R := SafeRepr(V, Opts, Level);
  MaxWidth := Opts.Width - Indent - Allowance;
  { too long, so split it }
  if Length(R.Rep) > MaxWidth then
  begin
    case V.Kind of
      jkObject:
        begin
          SBAppend(B, '{');
          { the bracket takes one of the spaces }
          if Opts.Indent > 1 then
            SBAppend(B, StringOfChar(' ', Opts.Indent - 1));
          if Length(V.Keys) > 0 then
            { the closing bracket also needs room }
            FormatDictItems(V, B, Indent, Allowance + 1, Level + 1);
          SBAppend(B, '}');
          Exit;
        end;
      jkArray:
        begin
          SBAppend(B, '[');
          FormatItems(V.Items, B, Indent, Allowance + 1, Level + 1);
          SBAppend(B, ']');
          Exit;
        end;
      jkString:
        begin
          FormatStr(V.StringValue, B, Indent, Allowance, Level + 1);
          Exit;
        end;
    end;
  end;
  SBAppend(B, R.Rep);
end;

procedure TFormatter.FormatDictItems(const V: TJsonValue;
  var B: PyTypes.TStringBuilder; Indent, Allowance, Level: Integer);
var
  Ids: TIntArray;
  I, Idx, LastIndex: Integer;
  DelimNl: string;
  KRep: TSafeRepr;
begin
  { the lines below go in by this much }
  Indent := Indent + Opts.Indent;
  DelimNl := ',' + #10 + StringOfChar(' ', Indent);
  LastIndex := High(V.Keys);
  if Opts.SortDicts then
    Ids := SortedKeyIndices(V, Opts)
  else
  begin
    SetLength(Ids, Length(V.Keys));
    for I := 0 to High(V.Keys) do
      Ids[I] := I;
  end;
  for I := 0 to High(Ids) do
  begin
    Idx := Ids[I];
    KRep := SafeRepr(JsonString(V.Keys[Idx]), Opts, Level);
    SBAppend(B, KRep.Rep);
    SBAppend(B, ': ');
    { after the last one more brackets can follow }
    if I = LastIndex then
      FormatValue(V.Values[Idx], B, Indent + Length(KRep.Rep) + 2, Allowance, Level)
    else
      { else only a comma }
      FormatValue(V.Values[Idx], B, Indent + Length(KRep.Rep) + 2, 1, Level);
    if I < LastIndex then
      SBAppend(B, DelimNl);
  end;
end;

procedure TFormatter.FormatItems(const Items: array of TJsonValue;
  var B: PyTypes.TStringBuilder; Indent, Allowance, Level: Integer);
var
  I, Width, MaxWidth: Integer;
  Delim: string;
  Rep: string;
  SR: TSafeRepr;
  Last: Boolean;
begin
  Indent := Indent + Opts.Indent;
  if Opts.Indent > 1 then
    SBAppend(B, StringOfChar(' ', Opts.Indent - 1));
  Delim := '';
  { the first one stands behind the bracket }
  Width := Opts.Width - Indent + 1;
  MaxWidth := Width;
  I := 0;
  while I <= High(Items) do
  begin
    Last := I = High(Items);
    { leave room for what follows the last one }
    if Last then
    begin
      MaxWidth := MaxWidth - Allowance;
      Width := Width - Allowance;
    end;
    { as many as fit in one line }
    if Opts.Compact then
    begin
      SR := SafeRepr(Items[I], Opts, Level);
      Rep := SR.Rep;
      { this one needs a new line }
      if Width < Length(Rep) + 2 then
      begin
        Width := MaxWidth;
        if Delim <> '' then
          Delim := ',' + #10 + StringOfChar(' ', Indent);
      end;
      { it fits here }
      if Width >= Length(Rep) + 2 then
      begin
        Width := Width - (Length(Rep) + 2);
        SBAppend(B, Delim);
        Delim := ', ';
        SBAppend(B, Rep);
        Inc(I);
        Continue;
      end;
    end;
    { each one on its own line }
    SBAppend(B, Delim);
    Delim := ',' + #10 + StringOfChar(' ', Indent);
    if Last then
      FormatValue(Items[I], B, Indent, Allowance, Level)
    else
      FormatValue(Items[I], B, Indent, 1, Level);
    Inc(I);
  end;
  { Allowance handling for last item matches CPython (allowance if last) }
end;

function SplitLinesKeep(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = #10 then
    begin
      SetLength(Result, Length(Result) + 1);
      { the line end stays with its line }
      Result[High(Result)] := Copy(S, Start, I - Start + 1);
      Start := I + 1;
      Inc(I);
    end
    else if S[I] = #13 then
    begin
      SetLength(Result, Length(Result) + 1);
      if (I < Length(S)) and (S[I + 1] = #10) then
      begin
        Result[High(Result)] := Copy(S, Start, I - Start + 2);
        Inc(I, 2);
      end
      else
      begin
        Result[High(Result)] := Copy(S, Start, I - Start + 1);
        Inc(I);
      end;
      Start := I;
    end
    else
      Inc(I);
  end;
  { the last line may have no line end }
  if Start <= Length(S) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
  end;
end;

function FindParts(const Line: string): TStringArray;
{ re.findall(r'\S*\s*', line) without trailing empty part }
var
  I: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  I := 1;
  while I <= Length(Line) do
  begin
    if Line[I] in [' ', #9, #10, #13, #11, #12] then
    begin
      Cur := Cur + Line[I];
      Inc(I);
      { the white space has ended, so the part is complete }
      if (I > Length(Line)) or not (Line[I] in [' ', #9, #10, #13, #11, #12]) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Cur;
        Cur := '';
      end;
    end
    else
    begin
      Cur := Cur + Line[I];
      Inc(I);
    end;
  end;
  if Cur <> '' then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur;
  end;
end;

procedure TFormatter.FormatStr(const S: string;
  var B: PyTypes.TStringBuilder; Indent, Allowance, Level: Integer);
var
  Lines: TStringArray;
  Chunks: TStringArray;
  I, J, MaxWidth1, MaxWidth2: Integer;
  Line, Rep, Current, Candidate, Part: string;
  Parts: TStringArray;
  LvlIndent: Integer;
begin
  if S = '' then
  begin
    SBAppend(B, PpReprStr(S));
    Exit;
  end;
  { one piece for each line of the text }
  Lines := SplitLinesKeep(S);
  LvlIndent := Indent;
  { only the text itself: it gets parentheses around it }
  if Level = 1 then
  begin
    Inc(LvlIndent);
    Inc(Allowance);
  end;
  MaxWidth1 := Opts.Width - LvlIndent;
  Chunks := nil;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    Rep := PpReprStr(Line);
    { leave room for what follows }
    if I = High(Lines) then
      MaxWidth1 := MaxWidth1 - Allowance;
    { this line fits }
    if Length(Rep) <= MaxWidth1 then
    begin
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Rep;
    end
    else
    begin
      { else split it between words }
      Parts := FindParts(Line);
      MaxWidth2 := Opts.Width - LvlIndent;
      Current := '';
      for J := 0 to High(Parts) do
      begin
        Part := Parts[J];
        Candidate := Current + Part;
        if (J = High(Parts)) and (I = High(Lines)) then
          MaxWidth2 := MaxWidth2 - Allowance;
        { with this word it is too long }
        if Length(PpReprStr(Candidate)) > MaxWidth2 then
        begin
          if Current <> '' then
          begin
            SetLength(Chunks, Length(Chunks) + 1);
            Chunks[High(Chunks)] := PpReprStr(Current);
          end;
          { the word begins the next line }
          Current := Part;
        end
        else
          Current := Candidate;
      end;
      if Current <> '' then
      begin
        SetLength(Chunks, Length(Chunks) + 1);
        Chunks[High(Chunks)] := PpReprStr(Current);
      end;
    end;
  end;
  { one piece needs no parentheses }
  if Length(Chunks) = 1 then
  begin
    SBAppend(B, Chunks[0]);
    Exit;
  end;
  if Level = 1 then
    SBAppend(B, '(');
  for I := 0 to High(Chunks) do
  begin
    { the pieces stand below each other }
    if I > 0 then
      SBAppend(B, #10 + StringOfChar(' ', LvlIndent));
    SBAppend(B, Chunks[I]);
  end;
  if Level = 1 then
    SBAppend(B, ')');
end;

function PpFormat(const V: TJsonValue; const Opts: TPPrintOptions): string;
var
  Fmt: TFormatter;
begin
  Fmt := TFormatter.Create(Opts);
  try
    Result := Fmt.Run(V);
  finally
    Fmt.Free;
  end;
end;

function PpFormatDefault(const V: TJsonValue): string;
begin
  Result := PpFormat(V, PpDefaultOptions);
end;

procedure PpPrint(const V: TJsonValue; const Opts: TPPrintOptions);
begin
  WriteLn(PpFormat(V, Opts));
end;

{ ---- PrettyPrinter over the full Python value model (TPickleValue) ----

  Transliterates pprint.py's _safe_repr, _format, the _dispatch table
  entries for dict/list/tuple/set/frozenset/str/bytes/bytearray,
  _format_dict_items, _format_items and _wrap_bytes_repr. Everything
  else (None, bool, float, datetime, timedelta, timezone) is written
  with builtins.repr, as in CPython. }

{ codepoint helpers over UTF-8 }
function U8Len(B: Byte): Integer;
{ the first byte tells how many belong to a character }
begin
  if B < $80 then
    Result := 1
  else if (B >= $C0) and (B <= $DF) then
    Result := 2
  else if (B >= $E0) and (B <= $EF) then
    Result := 3
  else if (B >= $F0) and (B <= $F7) then
    Result := 4
  { a broken text: take the byte alone }
  else
    Result := 1;
end;

function CpCount(const S: string): Integer;
var
  I, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    L := U8Len(Byte(S[I]));
    { cut off at the end of the text }
    if I + L - 1 > Length(S) then
      L := Length(S) - I + 1;
    Inc(I, L);
    Inc(Result);
  end;
end;

function CpAt(const S: string; I: Integer; out L: Integer): Cardinal;
var
  K: Integer;
begin
  L := U8Len(Byte(S[I]));
  if I + L - 1 > Length(S) then
    L := Length(S) - I + 1;
  if L = 1 then
    Exit(Byte(S[I]));
  { the bits of the first byte }
  Result := Byte(S[I]) and ($FF shr (L + 1));
  for K := 1 to L - 1 do
    Result := (Result shl 6) or (Byte(S[I + K]) and $3F);
end;

function IsLineBreak(C: Cardinal): Boolean;
begin
  case C of
    { all signs that end a line in Python }
    $0A, $0B, $0C, $0D, $1C, $1D, $1E, $85, $2028, $2029: Result := True;
  else
    Result := False;
  end;
end;

{ str.isspace / re's \s for str patterns }
function IsPySpace(C: Cardinal): Boolean;
begin
  case C of
    $09..$0D, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029,
    $202F, $205F, $3000: Result := True;
  else
    Result := False;
  end;
end;

{ str.splitlines(True) }
function SplitLinesKeepU(const S: string): TStringArray;
var
  I, Start, L: Integer;
  C: Cardinal;
begin
  Result := nil;
  I := 1;
  Start := 1;
  while I <= Length(S) do
  begin
    C := CpAt(S, I, L);
    if IsLineBreak(C) then
    begin
      Inc(I, L);
      { both together are one line end }
      if (C = $0D) and (I <= Length(S)) and (S[I] = #10) then
        Inc(I);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I;
    end
    else
      Inc(I, L);
  end;
  if Start <= Length(S) then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
  end;
end;

{ re.findall(r'\S*\s*', line) without the final empty match }
function FindPartsU(const S: string): TStringArray;
var
  I, Start, L: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    { letters first, then the white space after them }
    Start := I;
    while (I <= Length(S)) and not IsPySpace(CpAt(S, I, L)) do
      Inc(I, L);
    while (I <= Length(S)) and IsPySpace(CpAt(S, I, L)) do
      Inc(I, L);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(S, Start, I - Start);
  end;
end;

function Spaces(N: Integer): string;
begin
  if N <= 0 then
    Result := ''
  else
    Result := StringOfChar(' ', N);
end;

{ format(x, "_d"): digit groups joined with underscores }
function UnderscoreDigits(const S: string): string;
var
  Sign, Digits: string;
  I, K: Integer;
begin
  if (S <> '') and (S[1] = '-') then
  begin
    Sign := '-';
    Digits := Copy(S, 2, Length(S) - 1);
  end
  else
  begin
    Sign := '';
    Digits := S;
  end;
  Result := '';
  K := 0;
  { from the end, as the groups are made from there }
  for I := Length(Digits) downto 1 do
  begin
    if (K > 0) and (K mod 3 = 0) then
      Result := '_' + Result;
    Result := Digits[I] + Result;
    Inc(K);
  end;
  Result := Sign + Result;
end;

{ pprint._safe_key.__lt__: Python's <, else (str(type), id) order.
  CPython orders two incomparable values of the same type by id(),
  which a value tree does not have: they keep their order (False). }
function SafeKeyLt(const A, B: TPickleValue): Boolean;
var
  TA, TB: string;
begin
  try
    Result := PyValueLt(A, B);
  { the two cannot be compared }
  except
    on EPyCompareError do
    begin
      TA := PyTypeStr(A);
      TB := PyTypeStr(B);
      if TA <> TB then
        Result := TA < TB
      else
        Result := False;
    end;
  end;
end;

function SafeTupleLt(const A, B: TPickleValue): Boolean;
begin
  Result := SafeKeyLt(A.Items[0], B.Items[0]);
end;

type
  TValFormatter = class
  private
    Opts: TPPrintOptions;
    Buf: PyTypes.TStringBuilder;
    procedure W(const S: string);
    function SortedIdx(const V: TPickleValue): TIntArray;
    function SortedItems(const Items: TPickleValueArray): TPickleValueArray;
    procedure FormatV(const V: TPickleValue; Indent, Allowance,
      Level: Integer);
    procedure PprintDict(const V: TPickleValue; Indent, Allowance,
      Level: Integer);
    procedure FormatDictItems(const V: TPickleValue; const Idx: TIntArray;
      Indent, Allowance, Level: Integer);
    procedure FormatItems(const Items: TPickleValueArray; Indent, Allowance,
      Level: Integer);
    function PprintObject(const V: TPickleValue; Indent, Allowance,
      Level: Integer): Boolean;
    procedure FormatNamespaceItems(const V: TPickleValue; Indent, Allowance,
      Level: Integer);
    procedure PprintStr(const S: string; Indent, Allowance, Level: Integer);
    procedure PprintBytes(const D: TByteArray; Indent, Allowance,
      Level: Integer);
  public
    constructor Create(const AOpts: TPPrintOptions);
    function SafeReprV(const V: TPickleValue; MaxLevels,
      Level: Integer): string;
    function Run(const V: TPickleValue): string;
  end;

constructor TValFormatter.Create(const AOpts: TPPrintOptions);
begin
  inherited Create;
  Opts := AOpts;
end;

procedure TValFormatter.W(const S: string);
begin
  SBAppend(Buf, S);
end;

{ dict items sorted with key=_safe_tuple: the (key, value) tuples
  differ at the key wrapper (no __eq__), so only keys are compared }
function TValFormatter.SortedIdx(const V: TPickleValue): TIntArray;
var
  Keys, Sorted: TPickleValueArray;
  I: Integer;
begin
  Keys := nil;
  SetLength(Keys, Length(V.Keys));
  { tag each key with its index through a wrapper tuple }
  { the key in front, its number behind }
  for I := 0 to High(V.Keys) do
  begin
    Keys[I] := PickleTuple;
    PickleListAppend(Keys[I], V.Keys[I]);
    PickleListAppend(Keys[I], PickleInt(I));
  end;
  Sorted := PyListSort(Keys, @SafeTupleLt);
  Result := nil;
  SetLength(Result, Length(Sorted));
  for I := 0 to High(Sorted) do
    Result[I] := Integer(BigToInt64(Sorted[I].Items[1].IntValue));
end;

function TValFormatter.SortedItems(
  const Items: TPickleValueArray): TPickleValueArray;
begin
  Result := PyListSort(Items, @SafeKeyLt);
end;

function TValFormatter.SafeReprV(const V: TPickleValue; MaxLevels,
  Level: Integer): string;
var
  I: Integer;
  Idx: TIntArray;
  Fmt: string;
begin
  { the same as SafeRepr above, but for all kinds of values }
  case V.Kind of
    pkInt:
      if Opts.UnderscoreNumbers then
        Result := UnderscoreDigits(BigToString(V.IntValue))
      else
        Result := BigToString(V.IntValue);
    pkDict:
      begin
        if Length(V.Keys) = 0 then
          Exit('{}');
        if (MaxLevels <> 0) and (Level >= MaxLevels) then
          Exit('{...}');
        if Opts.SortDicts then
          Idx := SortedIdx(V)
        else
        begin
          Idx := nil;
          SetLength(Idx, Length(V.Keys));
          for I := 0 to High(Idx) do
            Idx[I] := I;
        end;
        Result := '';
        for I := 0 to High(Idx) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + SafeReprV(V.Keys[Idx[I]], MaxLevels, Level + 1) +
            ': ' + SafeReprV(V.DictValues[Idx[I]], MaxLevels, Level + 1);
        end;
        Result := '{' + Result + '}';
      end;
    pkList, pkTuple:
      begin
        if V.Kind = pkList then
        begin
          if Length(V.Items) = 0 then
            Exit('[]');
          Fmt := '[%s]';
        end
        { one value alone needs a comma to be a tuple }
        else if Length(V.Items) = 1 then
          Fmt := '(%s,)'
        else
        begin
          if Length(V.Items) = 0 then
            Exit('()');
          Fmt := '(%s)';
        end;
        { too deep, so show only dots }
        if (MaxLevels <> 0) and (Level >= MaxLevels) then
          Exit(StringReplace(Fmt, '%s', '...', []));
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + SafeReprV(V.Items[I], MaxLevels, Level + 1);
        end;
        Result := StringReplace(Fmt, '%s', Result, []);
      end;
  else
    Result := PyValueRepr(V);
  end;
end;

function TValFormatter.Run(const V: TPickleValue): string;
begin
  SBInit(Buf);
  FormatV(V, 0, 0, 0);
  Result := SBToString(Buf);
end;

procedure TValFormatter.FormatV(const V: TPickleValue; Indent, Allowance,
  Level: Integer);
var
  Rep: string;
begin
  { first try to get it into one line }
  Rep := SafeReprV(V, Opts.Depth, Level);
  { too long, so split it, when the kind allows it }
  if CpCount(Rep) > Opts.Width - Indent - Allowance then
    case V.Kind of
      pkDict:
        begin
          PprintDict(V, Indent, Allowance, Level + 1);
          Exit;
        end;
      pkList:
        begin
          W('[');
          FormatItems(V.Items, Indent, Allowance + 1, Level + 1);
          W(']');
          Exit;
        end;
      pkTuple:
        begin
          W('(');
          { one value alone needs a comma, so leave more room }
          if Length(V.Items) = 1 then
          begin
            FormatItems(V.Items, Indent, Allowance + 2, Level + 1);
            W(',)');
          end
          else
          begin
            FormatItems(V.Items, Indent, Allowance + 1, Level + 1);
            W(')');
          end;
          Exit;
        end;
      { a set has no order, so sort it to get the same text each time }
      pkSet, pkFrozenSet:
        begin
          if Length(V.Items) = 0 then
            W(PyValueRepr(V))
          else if V.Kind = pkSet then
          begin
            W('{');
            FormatItems(SortedItems(V.Items), Indent, Allowance + 1,
              Level + 1);
            W('}');
          end
          else
          begin
            W('frozenset({');
            { the name in front moves all to the right }
            FormatItems(SortedItems(V.Items), Indent + 10, Allowance + 2,
              Level + 1);
            W('})');
          end;
          Exit;
        end;
      pkStr:
        begin
          PprintStr(V.StringValue, Indent, Allowance, Level + 1);
          Exit;
        end;
      pkBytes:
        begin
          PprintBytes(V.DataValue, Indent, Allowance, Level + 1);
          Exit;
        end;
      pkByteArray:
        begin
          W('bytearray(');
          PprintBytes(V.DataValue, Indent + 10, Allowance + 1, Level + 2);
          W(')');
          Exit;
        end;
      pkObject:
        { a class that knows how to split itself }
        if PprintObject(V, Indent, Allowance, Level + 1) then
          Exit;
    end;
  W(Rep);
end;

{ the _dispatch entries of the collection types and _pprint_dataclass;
  False where there is none and the repr is written }
function TValFormatter.PprintObject(const V: TPickleValue; Indent, Allowance,
  Level: Integer): Boolean;
var
  Kind, Name: string;
  I: Integer;
  List, Pair, D: TPickleValue;
begin
  Result := True;
  Kind := V.GlobalModule;
  Name := ReprLib.PyObjectClassName(V);
  { these look like the thing that is inside }
  if (Kind = OBJ_USERDICT) or (Kind = OBJ_USERLIST) or
    (Kind = OBJ_USERSTRING) then
    FormatV(V.Items[0], Indent, Allowance, Level - 1)
  else if Kind = OBJ_MAPPINGPROXY then
  begin
    W('mappingproxy(');
    FormatV(V.Items[0], Indent + 13, Allowance + 1, Level);
    W(')');
  end
  else if (Kind = OBJ_NAMESPACE) or (Kind = OBJ_DATACLASS) then
  begin
    { this class shows another name, as in Python }
    if (Kind = OBJ_NAMESPACE) and (Name = 'SimpleNamespace') then
      Name := 'namespace';
    W(Name + '(');
    FormatNamespaceItems(V, Indent + CpCount(Name) + 1, Allowance, Level);
    W(')');
  end
  { each map on its own line }
  else if Kind = OBJ_CHAINMAP then
  begin
    W(Name + '(');
    Indent := Indent + CpCount(Name) + 1;
    for I := 0 to High(V.Items) do
      if I = High(V.Items) then
      begin
        FormatV(V.Items[I], Indent, Allowance + 1, Level);
        W(')');
      end
      else
      begin
        FormatV(V.Items[I], Indent, 1, Level);
        W(',' + #10 + Spaces(Indent));
      end;
  end
  else if Kind = OBJ_DEQUE then
  begin
    if Length(V.Items) = 0 then
    begin
      W(ReprLib.PyValueRepr(V));
      Exit;
    end;
    W(Name + '(');
    Indent := Indent + CpCount(Name) + 1;
    W('[');
    { a queue without a limit does not show one }
    if ReprLib.PyDequeMaxLen(V) < 0 then
    begin
      FormatItems(V.Items, Indent, Allowance + 2, Level);
      W('])');
    end
    else
    begin
      FormatItems(V.Items, Indent, 2, Level);
      W('],' + #10 + Spaces(Indent) + 'maxlen=' +
        SafeReprV(Pickle.PickleInt(ReprLib.PyDequeMaxLen(V)), Opts.Depth,
        Level) + ')');
    end;
  end
  else if (Kind = OBJ_ORDEREDDICT) or (Kind = OBJ_DEFAULTDICT) or
    (Kind = OBJ_COUNTER) then
  begin
    if Length(V.Keys) = 0 then
    begin
      W(ReprLib.PyValueRepr(V));
      Exit;
    end;
    { shown as a list of pairs }
    if Kind = OBJ_ORDEREDDICT then
    begin
      W(Name + '(');
      List := Pickle.PickleList;
      { each entry as a pair }
      for I := 0 to High(V.Keys) do
      begin
        Pair := Pickle.PickleTuple;
        Pickle.PickleListAppend(Pair, V.Keys[I]);
        Pickle.PickleListAppend(Pair, V.DictValues[I]);
        Pickle.PickleListAppend(List, Pair);
      end;
      FormatV(List, Indent + CpCount(Name) + 1, Allowance + 1, Level);
      W(')');
    end
    else if Kind = OBJ_DEFAULTDICT then
    begin
      { the entries alone, to write them like a normal dict }
      D := Pickle.PickleDict;
      D.Keys := V.Keys;
      D.DictValues := V.DictValues;
      Indent := Indent + CpCount(Name) + 1;
      W(Name + '(' + ReprLib.PyClassRepr(V.Items[0]) + ',' + #10 +
        Spaces(Indent));
      PprintDict(D, Indent, Allowance + 1, Level);
      W(')');
    end
    else
    begin
      W(Name + '({');
      if Opts.Indent > 1 then
        W(Spaces(Opts.Indent - 1));
      { the most frequent ones first }
      FormatDictItems(V, ReprLib.PyMostCommon(V),
        Indent + CpCount(Name) + 1, Allowance + 2, Level);
      W('})');
    end;
  end
  else
    Result := False;
end;

{ _format_namespace_items }
procedure TValFormatter.FormatNamespaceItems(const V: TPickleValue;
  Indent, Allowance, Level: Integer);
var
  I, A: Integer;
begin
  for I := 0 to High(V.Keys) do
  begin
    W(V.Keys[I].StringValue);
    W('=');
    { after the last one more brackets can follow }
    if I = High(V.Keys) then
      A := Allowance
    else
      A := 1;
    FormatV(V.DictValues[I], Indent + CpCount(V.Keys[I].StringValue) + 1, A,
      Level);
    if I <> High(V.Keys) then
      W(',' + #10 + Spaces(Indent));
  end;
end;

procedure TValFormatter.PprintDict(const V: TPickleValue; Indent, Allowance,
  Level: Integer);
var
  Idx: TIntArray;
  I: Integer;
begin
  W('{');
  if Opts.Indent > 1 then
    W(Spaces(Opts.Indent - 1));
  if Length(V.Keys) > 0 then
  begin
    if Opts.SortDicts then
      Idx := SortedIdx(V)
    else
    begin
      Idx := nil;
      SetLength(Idx, Length(V.Keys));
      for I := 0 to High(Idx) do
        Idx[I] := I;
    end;
    FormatDictItems(V, Idx, Indent, Allowance + 1, Level);
  end;
  W('}');
end;

procedure TValFormatter.FormatDictItems(const V: TPickleValue;
  const Idx: TIntArray; Indent, Allowance, Level: Integer);
var
  DelimNl, Rep: string;
  I, A: Integer;
begin
  Indent := Indent + Opts.Indent;
  DelimNl := ',' + #10 + Spaces(Indent);
  for I := 0 to High(Idx) do
  begin
    Rep := SafeReprV(V.Keys[Idx[I]], Opts.Depth, Level);
    W(Rep);
    W(': ');
    { after the last one more brackets can follow }
    if I = High(Idx) then
      A := Allowance
    else
      A := 1;
    FormatV(V.DictValues[Idx[I]], Indent + CpCount(Rep) + 2, A, Level);
    if I <> High(Idx) then
      W(DelimNl);
  end;
end;

procedure TValFormatter.FormatItems(const Items: TPickleValueArray;
  Indent, Allowance, Level: Integer);
var
  DelimNl, Delim, Rep: string;
  Width, MaxWidth, I, Wd, A: Integer;
  Last: Boolean;
begin
  Indent := Indent + Opts.Indent;
  if Opts.Indent > 1 then
    W(Spaces(Opts.Indent - 1));
  DelimNl := ',' + #10 + Spaces(Indent);
  Delim := '';
  Width := Opts.Width - Indent + 1;
  MaxWidth := Width;
  for I := 0 to High(Items) do
  begin
    Last := I = High(Items);
    { leave room for what follows the last one }
    if Last then
    begin
      MaxWidth := MaxWidth - Allowance;
      Width := Width - Allowance;
    end;
    if Opts.Compact then
    begin
      Rep := SafeReprV(Items[I], Opts.Depth, Level);
      Wd := CpCount(Rep) + 2;
      { this one needs a new line }
      if Width < Wd then
      begin
        Width := MaxWidth;
        if Delim <> '' then
          Delim := DelimNl;
      end;
      { it fits here }
      if Width >= Wd then
      begin
        Width := Width - Wd;
        W(Delim);
        Delim := ', ';
        W(Rep);
        Continue;
      end;
    end;
    { each one on its own line }
    W(Delim);
    Delim := DelimNl;
    if Last then
      A := Allowance
    else
      A := 1;
    FormatV(Items[I], Indent, A, Level);
  end;
end;

procedure TValFormatter.PprintStr(const S: string; Indent, Allowance,
  Level: Integer);
var
  Lines, Parts, Chunks: TStringArray;
  MaxWidth1, MaxWidth, MaxWidth2, I, J: Integer;
  Rep, Current, Candidate: string;

  procedure AddChunk(const C: string);
  begin
    SetLength(Chunks, Length(Chunks) + 1);
    Chunks[High(Chunks)] := C;
  end;

begin
  if S = '' then
  begin
    W(PythonReprStr(S));
    Exit;
  end;
  Chunks := nil;
  Lines := SplitLinesKeepU(S);
  { only the text itself: it gets parentheses around it }
  if Level = 1 then
  begin
    Inc(Indent);
    Inc(Allowance);
  end;
  MaxWidth := Opts.Width - Indent;
  MaxWidth1 := MaxWidth;
  Rep := '';
  for I := 0 to High(Lines) do
  begin
    Rep := PythonReprStr(Lines[I]);
    { leave room for what follows }
    if I = High(Lines) then
      MaxWidth1 := MaxWidth1 - Allowance;
    if CpCount(Rep) <= MaxWidth1 then
      AddChunk(Rep)
    else
    begin
      { split the line between words }
      Parts := FindPartsU(Lines[I]);
      MaxWidth2 := MaxWidth;
      Current := '';
      for J := 0 to High(Parts) do
      begin
        Candidate := Current + Parts[J];
        if (J = High(Parts)) and (I = High(Lines)) then
          MaxWidth2 := MaxWidth2 - Allowance;
        { with this word it is too long }
        if CpCount(PythonReprStr(Candidate)) > MaxWidth2 then
        begin
          if Current <> '' then
            AddChunk(PythonReprStr(Current));
          Current := Parts[J];
        end
        else
          Current := Candidate;
      end;
      if Current <> '' then
        AddChunk(PythonReprStr(Current));
    end;
  end;
  { one piece needs no parentheses }
  if Length(Chunks) = 1 then
  begin
    W(Rep);
    Exit;
  end;
  if Level = 1 then
    W('(');
  for I := 0 to High(Chunks) do
  begin
    if I > 0 then
      W(#10 + Spaces(Indent));
    W(Chunks[I]);
  end;
  if Level = 1 then
    W(')');
end;

procedure TValFormatter.PprintBytes(const D: TByteArray; Indent, Allowance,
  Level: Integer);
var
  Parens: Boolean;
  Delim: string;
  Current, Part, Candidate: TByteArray;
  Width, LastI, I: Integer;

  procedure Emit(const Rep: string);
  begin
    W(Delim);
    W(Rep);
    { from the second piece on, each stands on a new line }
    if Delim = '' then
      Delim := #10 + Spaces(Indent);
  end;

begin
  { this short it is never split }
  if Length(D) <= 4 then
  begin
    W(PyValueRepr(PickleBytes(D)));
    Exit;
  end;
  { only the bytes themselves get parentheses }
  Parens := Level = 1;
  if Parens then
  begin
    Inc(Indent);
    Inc(Allowance);
    W('(');
  end;
  Delim := '';
  { _wrap_bytes_repr(object, self._width - indent, allowance) }
  Width := Opts.Width - Indent;
  Current := nil;
  { where the last block begins, unless all blocks are full }
  LastI := Length(D) div 4 * 4;
  I := 0;
  while I < Length(D) do
  begin
    { always four bytes together }
    Part := System.Copy(D, I, 4);
    Candidate := System.Concat(Current, Part);
    { leave room for what follows }
    if I = LastI then
      Width := Width - Allowance;
    { with this block it is too long }
    if Length(PyValueRepr(PickleBytes(Candidate))) > Width then
    begin
      if Length(Current) > 0 then
        Emit(PyValueRepr(PickleBytes(Current)));
      Current := Part;
    end
    else
      Current := Candidate;
    Inc(I, 4);
  end;
  if Length(Current) > 0 then
    Emit(PyValueRepr(PickleBytes(Current)));
  if Parens then
    W(')');
end;

procedure CheckValueOptions(const Opts: TPPrintOptions);
begin
  if Opts.Indent < 0 then
    raise EPPrintError.Create('indent must be >= 0');
  if Opts.Depth < 0 then
    raise EPPrintError.Create('depth must be > 0');
  if Opts.Width = 0 then
    raise EPPrintError.Create('width must be != 0');
end;

function PpFormatValue(const V: TPickleValue;
  const Opts: TPPrintOptions): string;
var
  F: TValFormatter;
begin
  CheckValueOptions(Opts);
  F := TValFormatter.Create(Opts);
  try
    Result := F.Run(V);
  finally
    F.Free;
  end;
end;

function PpSafeReprValue(const V: TPickleValue): string;
var
  F: TValFormatter;
begin
  F := TValFormatter.Create(PpDefaultOptions);
  try
    Result := F.SafeReprV(V, 0, 0);
  finally
    F.Free;
  end;
end;

procedure PpPrintValue(const V: TPickleValue; const Opts: TPPrintOptions);
begin
  WriteLn(PpFormatValue(V, Opts));
end;

procedure PpPrintValue(const V: TPickleValue; const Opts: TPPrintOptions;
  Stream: TTextIOBase);
begin
  if Stream = nil then
    Stream := Sys.SysStdout;
  Stream.Write(PpFormatValue(V, Opts) + #10);
end;

procedure Pp(const V: TPickleValue; Stream: TTextIOBase);
var
  Opts: TPPrintOptions;
begin
  Opts := PpDefaultOptions;
  Opts.SortDicts := False;
  PpPrintValue(V, Opts, Stream);
end;

{ the second value of _safe_repr }
function PpIsReadable(const V: TPickleValue): Boolean;
var
  I: Integer;
  Rep: string;
begin
  Result := True;
  case V.Kind of
    pkDict:
      for I := 0 to High(V.Keys) do
        Result := Result and PpIsReadable(V.Keys[I]) and
          PpIsReadable(V.DictValues[I]);
    pkList, pkTuple:
      for I := 0 to High(V.Items) do
        Result := Result and PpIsReadable(V.Items[I]);
  else
    { such as <object at 0x7f...> }
    Rep := ReprLib.PyValueRepr(V);
    Result := (Rep <> '') and (Rep[1] <> '<');
  end;
end;

function PpIsRecursive(const V: TPickleValue): Boolean;
begin
  { it is a tree }
  Result := False;
end;


end.
