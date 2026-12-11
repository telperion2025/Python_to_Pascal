unit PPrint;

{ PPrint - Free Pascal port of Python's pprint module (subset).

  Translated from CPython Lib/pprint.py (3.12 branch, SHA 40533a4).
  FPC adaptation (documented in NOTICE): values are Json.TJsonValue
  trees (null/bool/int/float/string/array/object) standing in for
  Python objects; sets/tuples/bytes/dataclasses have no analogue here
  (arrays always print with [] brackets). Recursion on cyclic objects
  cannot arise in a value tree.

  Implemented: PpSafeRepr (depth-limited, readability flags),
  PpFormat (pformat algorithm transliterated: _format, _format_items
  with compact mode, _format_dict_items, _pprint_str line chunking),
  Python string repr (PpReprStr). Options: width, indent, depth
  (0 = unlimited, as CPython depth=None), compact, sort_dicts
  (sorted by (key, safe-repr) approximation of _safe_tuple).

  Documented gaps: underscore_numbers option, bytes/tuple/set/
  OrderedDict/defaultdict/Counter/dataclass dispatch, stream output
  (PpFormat returns a string; PpPrint writes it), unicode
  nonprintable classification beyond ASCII controls (bytes >= $80
  pass through as UTF-8). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

type
  TPPrintOptions = record
    Width: Integer;
    Indent: Integer;
    Depth: Integer;      { 0 = unlimited }
    Compact: Boolean;
    SortDicts: Boolean;
  end;

function PpDefaultOptions: TPPrintOptions;
function PpReprStr(const S: string): string;
function PpSafeRepr(const V: TJsonValue; Depth: Integer = 0): string;
function PpFormat(const V: TJsonValue; const Opts: TPPrintOptions): string;
function PpFormatDefault(const V: TJsonValue): string;
procedure PpPrint(const V: TJsonValue; const Opts: TPPrintOptions);

implementation

type
  TSafeRepr = record
    Rep: string;
    Readable: Boolean;
    Recursive: Boolean;
  end;

function PpDefaultOptions: TPPrintOptions;
begin
  Result.Width := 80;
  Result.Indent := 1;
  Result.Depth := 0;
  Result.Compact := False;
  Result.SortDicts := True;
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
  for I := 0 to High(V.Keys) do
    Result[I] := I;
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
        if (Opts.Depth <> 0) and (Level >= Opts.Depth) then
        begin
          Result.Rep := '[...]';
          Result.Readable := False;
          Exit;
        end;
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
  R := SafeRepr(V, Opts, Level);
  MaxWidth := Opts.Width - Indent - Allowance;
  if Length(R.Rep) > MaxWidth then
  begin
    case V.Kind of
      jkObject:
        begin
          SBAppend(B, '{');
          if Opts.Indent > 1 then
            SBAppend(B, StringOfChar(' ', Opts.Indent - 1));
          if Length(V.Keys) > 0 then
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
    if I = LastIndex then
      FormatValue(V.Values[Idx], B, Indent + Length(KRep.Rep) + 2, Allowance, Level)
    else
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
  Width := Opts.Width - Indent + 1;
  MaxWidth := Width;
  I := 0;
  while I <= High(Items) do
  begin
    Last := I = High(Items);
    if Last then
    begin
      MaxWidth := MaxWidth - Allowance;
      Width := Width - Allowance;
    end;
    if Opts.Compact then
    begin
      SR := SafeRepr(Items[I], Opts, Level);
      Rep := SR.Rep;
      if Width < Length(Rep) + 2 then
      begin
        Width := MaxWidth;
        if Delim <> '' then
          Delim := ',' + #10 + StringOfChar(' ', Indent);
      end;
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
  Lines := SplitLinesKeep(S);
  LvlIndent := Indent;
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
    if I = High(Lines) then
      MaxWidth1 := MaxWidth1 - Allowance;
    if Length(Rep) <= MaxWidth1 then
    begin
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Rep;
    end
    else
    begin
      Parts := FindParts(Line);
      MaxWidth2 := Opts.Width - LvlIndent;
      Current := '';
      for J := 0 to High(Parts) do
      begin
        Part := Parts[J];
        Candidate := Current + Part;
        if (J = High(Parts)) and (I = High(Lines)) then
          MaxWidth2 := MaxWidth2 - Allowance;
        if Length(PpReprStr(Candidate)) > MaxWidth2 then
        begin
          if Current <> '' then
          begin
            SetLength(Chunks, Length(Chunks) + 1);
            Chunks[High(Chunks)] := PpReprStr(Current);
          end;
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
  if Length(Chunks) = 1 then
  begin
    SBAppend(B, Chunks[0]);
    Exit;
  end;
  if Level = 1 then
    SBAppend(B, '(');
  for I := 0 to High(Chunks) do
  begin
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

end.
