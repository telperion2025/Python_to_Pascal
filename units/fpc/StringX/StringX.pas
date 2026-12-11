unit StringX;

{ StringX - Free Pascal port of Python's string module (subset).

  Translated from CPython Lib/string.py (3.12 branch,
  SHA 40533a4): the character-class constants, capwords(), and
  the Template class for $-substitutions. Template scanning
  transliterates the CPython pattern semantics (escaped $$,
  named, braced, and invalid placeholders, in that order) with
  the _invalid line/col formula reproduced codepoint-exactly.

  Documented gaps/adaptations:
    - Formatter (PEP 3101 format machinery) is not ported.
    - CPython Template subclasses customize delimiter/idpattern/
      braceidpattern/flags as class attributes with a compiled
      regex; here Delimiter is an instance property (any string)
      and identifier syntax is fixed to the CPython default
      idpattern (?a:[_a-z][_a-z0-9]* with IGNORECASE, i.e. ASCII
      letters, underscore, digits). Custom regex idpatterns are
      not supported.
    - Mappings are parallel TStringArray.of names/values instead of
      dicts; Substitute's mapping-then-kwargs form searches the
      kwargs arrays first (ChainMap order). Values are already
      strings (CPython applies str() to values).
    - static_order-style laziness does not arise here; an empty
      Delimiter raises EStringTemplateError (documented
      precondition, where CPython's compiled pattern degenerates).
    - capwords whitespace splitting/capitalization is ASCII-based
      (CPython str.split()/capitalize() are Unicode-aware).
    - Whitespace/Printable are module variables assigned once at
      initialization (typed string constants cannot be built by
      concatenation in FPC); treat them as constants. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

const
  AsciiLowercase: string = 'abcdefghijklmnopqrstuvwxyz';
  AsciiUppercase: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  AsciiLetters: string = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
  Digits: string = '0123456789';
  HexDigits: string = '0123456789abcdefABCDEF';
  OctDigits: string = '01234567';
  Punctuation: string = '!"#$%&''()*+,-./:;<=>?@[\]^_`{|}~';

var
  { CPython module constants (assigned at initialization; do not mutate). }
  Whitespace: string;
  Printable: string;

type
  EStringTemplateError = class(EArgumentException);

  EStringTemplateKeyError = class(EStringTemplateError)
  public
    KeyName: string;
  end;

  TTemplate = class
  private
    FTemplate: string;
    FDelimiter: string;
    type
      TMatchKind = (mkEscaped, mkNamed, mkBraced, mkInvalid);
    function ByteAt(Pos: Integer): Byte;
    function StartsWithAt(Pos: Integer; const Sub: string): Boolean;
    function IsIdStartAt(Pos: Integer): Boolean;
    function IsIdCharAt(Pos: Integer): Boolean;
    function NextMatch(var Cursor: Integer; out Kind: TMatchKind;
      out Name: string; out MatchStart, MatchEnd: Integer): Boolean;
    procedure ValidateDelimiter;
    function SubstituteCore(Safe: Boolean;
      const MapNames, MapValues, KwNames, KwValues: TStringArray): string;
  public
    constructor Create(const ATemplate: string);
    property TemplateText: string read FTemplate;
    property Delimiter: string read FDelimiter write FDelimiter;
    function Substitute(const Names, Values: TStringArray): string;
    function Substitute(const MapNames, MapValues, KwNames,
      KwValues: TStringArray): string;
    function SafeSubstitute(const Names, Values: TStringArray): string;
    function SafeSubstitute(const MapNames, MapValues, KwNames,
      KwValues: TStringArray): string;
    function IsValid: Boolean;
    function GetIdentifiers: TStringArray;
  end;

function Capwords(const S: string): string;
function Capwords(const S: string; const Sep: string): string;

implementation

function ReprStr(const S: string): string;
var
  I, B: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    case B of
      39: Result := Result + '\''';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

{ ---- capwords ---- }

function CapitalizeWord(const W: string): string;
var
  I, B: Integer;
begin
  Result := W;
  for I := 1 to Length(Result) do
  begin
    B := Byte(Ord(Result[I]));
    if I = 1 then
    begin
      if (B >= Ord('a')) and (B <= Ord('z')) then
        Result[I] := Chr(B - 32);
    end
    else if (B >= Ord('A')) and (B <= Ord('Z')) then
      Result[I] := Chr(B + 32);
  end;
end;

function IsAsciiSpaceByte(B: Byte): Boolean;
begin
  Result := (B = 32) or (B = 9) or (B = 10) or (B = 13) or (B = 11) or (B = 12);
end;

function Capwords(const S: string): string;
var
  Words: TStringArray;
  I, J: Integer;
begin
  Words := nil;
  I := 1;
  while I <= Length(S) do
  begin
    while (I <= Length(S)) and IsAsciiSpaceByte(Byte(Ord(S[I]))) do
      Inc(I);
    if I > Length(S) then
      Break;
    J := I;
    while (J <= Length(S)) and not IsAsciiSpaceByte(Byte(Ord(S[J]))) do
      Inc(J);
    SetLength(Words, Length(Words) + 1);
    Words[High(Words)] := Copy(S, I, J - I);
    I := J;
  end;
  Result := '';
  for I := 0 to High(Words) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + CapitalizeWord(Words[I]);
  end;
end;

function Capwords(const S: string; const Sep: string): string;
var
  Pieces: TStringArray;
  I, Start: Integer;
begin
  if Sep = '' then
    raise EStringTemplateError.Create('empty separator');
  Pieces := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) - Length(Sep) + 1 do
  begin
    if Copy(S, I, Length(Sep)) = Sep then
    begin
      SetLength(Pieces, Length(Pieces) + 1);
      Pieces[High(Pieces)] := Copy(S, Start, I - Start);
      I := I + Length(Sep);
      Start := I;
    end
    else
      Inc(I);
  end;
  SetLength(Pieces, Length(Pieces) + 1);
  Pieces[High(Pieces)] := Copy(S, Start, Length(S) - Start + 1);
  Result := '';
  for I := 0 to High(Pieces) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + CapitalizeWord(Pieces[I]);
  end;
end;

{ ---- Template ---- }

constructor TTemplate.Create(const ATemplate: string);
begin
  inherited Create;
  FTemplate := ATemplate;
  FDelimiter := '$';
end;

procedure TTemplate.ValidateDelimiter;
begin
  if FDelimiter = '' then
    raise EStringTemplateError.Create('delimiter must not be empty');
end;

function TTemplate.ByteAt(Pos: Integer): Byte;
begin
  if (Pos >= 1) and (Pos <= Length(FTemplate)) then
    Result := Byte(Ord(FTemplate[Pos]))
  else
    Result := 0;
end;

function TTemplate.StartsWithAt(Pos: Integer; const Sub: string): Boolean;
begin
  if Pos < 1 then
    Exit(False);
  Result := Copy(FTemplate, Pos, Length(Sub)) = Sub;
end;

function TTemplate.IsIdStartAt(Pos: Integer): Boolean;
var
  B: Byte;
begin
  B := ByteAt(Pos);
  Result := (B = Ord('_')) or ((B >= Ord('a')) and (B <= Ord('z'))) or
    ((B >= Ord('A')) and (B <= Ord('Z')));
end;

function TTemplate.IsIdCharAt(Pos: Integer): Boolean;
var
  B: Byte;
begin
  B := ByteAt(Pos);
  Result := IsIdStartAt(Pos) or ((B >= Ord('0')) and (B <= Ord('9')));
end;

function TTemplate.NextMatch(var Cursor: Integer; out Kind: TMatchKind;
  out Name: string; out MatchStart, MatchEnd: Integer): Boolean;
var
  DelimLen, AfterDelim, EndPos: Integer;
begin
  Result := False;
  Kind := mkInvalid;
  Name := '';
  MatchStart := 0;
  MatchEnd := 0;
  DelimLen := Length(FDelimiter);
  while Cursor <= Length(FTemplate) do
  begin
    if StartsWithAt(Cursor, FDelimiter) then
    begin
      MatchStart := Cursor;
      AfterDelim := Cursor + DelimLen;
      { escaped: two delimiters }
      if StartsWithAt(AfterDelim, FDelimiter) then
      begin
        Kind := mkEscaped;
        MatchEnd := AfterDelim + DelimLen - 1;
        Cursor := MatchEnd + 1;
        Result := True;
        Exit;
      end;
      { named: delimiter + identifier }
      if IsIdStartAt(AfterDelim) then
      begin
        EndPos := AfterDelim;
        while IsIdCharAt(EndPos) do
          Inc(EndPos);
        Kind := mkNamed;
        Name := Copy(FTemplate, AfterDelim, EndPos - AfterDelim);
        MatchEnd := EndPos - 1;
        Cursor := EndPos;
        Result := True;
        Exit;
      end;
      { braced: delimiter, brace, identifier, brace }
      if (ByteAt(AfterDelim) = Ord('{')) and IsIdStartAt(AfterDelim + 1) then
      begin
        EndPos := AfterDelim + 1;
        while IsIdCharAt(EndPos) do
          Inc(EndPos);
        if ByteAt(EndPos) = Ord('}') then
        begin
          Kind := mkBraced;
          Name := Copy(FTemplate, AfterDelim + 1, EndPos - (AfterDelim + 1));
          MatchEnd := EndPos;
          Cursor := EndPos + 1;
          Result := True;
          Exit;
        end;
      end;
      { invalid: bare delimiter }
      Kind := mkInvalid;
      MatchEnd := AfterDelim - 1;
      Cursor := AfterDelim;
      Result := True;
      Exit;
    end;
    Inc(Cursor);
  end;
end;

function DecodeCPsUpTo(const S: string; ByteCount: Integer): TIntArray;
{ Decode the first ByteCount bytes as UTF-8 codepoints (invalid bytes
  become their byte value). Used only for _invalid line/col math. }
var
  I, B, CP, Extra, J, N: Integer;
  Valid: Boolean;
begin
  Result := nil;
  SetLength(Result, ByteCount);
  N := 0;
  I := 1;
  while I <= ByteCount do
  begin
    B := Byte(Ord(S[I]));
    if B < $80 then
    begin
      CP := B;
      Extra := 0;
    end
    else if (B and $E0) = $C0 then
    begin
      CP := B and $1F;
      Extra := 1;
    end
    else if (B and $F0) = $E0 then
    begin
      CP := B and $0F;
      Extra := 2;
    end
    else if (B and $F8) = $F0 then
    begin
      CP := B and $07;
      Extra := 3;
    end
    else
    begin
      CP := B;
      Extra := 0;
    end;
    Valid := True;
    if Extra > 0 then
    begin
      if I + Extra > ByteCount then
        Valid := False
      else
        for J := 1 to Extra do
        begin
          if (Byte(Ord(S[I + J])) and $C0) <> $80 then
          begin
            Valid := False;
            Break;
          end;
          CP := (CP shl 6) or (Byte(Ord(S[I + J])) and $3F);
        end;
      if Valid then
      begin
        if (Extra = 1) and (CP < $80) then Valid := False
        else if (Extra = 2) and (CP < $800) then Valid := False
        else if (Extra = 3) and (CP < $10000) then Valid := False
        else if CP > $10FFFF then Valid := False
        else if (CP >= $D800) and (CP <= $DFFF) then Valid := False;
      end;
    end;
    if Valid then
    begin
      Result[N] := CP;
      Inc(N);
      Inc(I, Extra + 1);
    end
    else
    begin
      Result[N] := B;
      Inc(N);
      Inc(I);
    end;
  end;
  SetLength(Result, N);
end;

function IsLineBoundaryStart(const CPs: TIntArray; I: Integer): Boolean;
var
  CP: Integer;
begin
  CP := CPs[I];
  Result := (CP = 10) or (CP = 13) or (CP = 11) or (CP = 12) or
    (CP = 28) or (CP = 29) or (CP = 30) or (CP = 133) or
    (CP = 8232) or (CP = 8233);
end;

procedure InvalidLineCol(const S: string; InvalidBytePos: Integer;
  out LineNo, ColNo: Integer);
{ Transliteration of _invalid's line/col formula over the prefix
  before InvalidBytePos (1-based byte index just past the delimiter). }
var
  CPs: TIntArray;
  LineLens: TIntArray;
  I, Cur, Total, SumPrev: Integer;
begin
  CPs := DecodeCPsUpTo(S, InvalidBytePos - 1);
  LineLens := nil;
  Cur := 0;
  I := 0;
  while I < Length(CPs) do
  begin
    Inc(Cur);
    if IsLineBoundaryStart(CPs, I) then
    begin
      if (CPs[I] = 13) and (I + 1 < Length(CPs)) and (CPs[I + 1] = 10) then
      begin
        Inc(Cur);
        Inc(I);
      end;
      SetLength(LineLens, Length(LineLens) + 1);
      LineLens[High(LineLens)] := Cur;
      Cur := 0;
    end;
    Inc(I);
  end;
  if Cur > 0 then
  begin
    SetLength(LineLens, Length(LineLens) + 1);
    LineLens[High(LineLens)] := Cur;
  end;
  if Length(LineLens) = 0 then
  begin
    LineNo := 1;
    ColNo := 1;
    Exit;
  end;
  Total := Length(CPs);
  SumPrev := 0;
  for I := 0 to Length(LineLens) - 2 do
    SumPrev := SumPrev + LineLens[I];
  LineNo := Length(LineLens);
  ColNo := Total - SumPrev;
end;

function LookupPair(const Names, Values: TStringArray;
  const Key: string; out Value: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Value := '';
  for I := 0 to High(Names) do
    if Names[I] = Key then
    begin
      Value := Values[I];
      Result := True;
      Exit;
    end;
end;

function TTemplate.SubstituteCore(Safe: Boolean;
  const MapNames, MapValues, KwNames, KwValues: TStringArray): string;
var
  Cursor, SegStart, MatchStart, MatchEnd: Integer;
  Kind: TMatchKind;
  Name, Value: string;
  Found: Boolean;
  LineNo, ColNo: Integer;
  KeyErr: EStringTemplateKeyError;
begin
  ValidateDelimiter;
  if (Length(MapNames) <> Length(MapValues)) or
    (Length(KwNames) <> Length(KwValues)) then
    raise EStringTemplateError.Create(
      'mapping names/values length mismatch');
  Result := '';
  Cursor := 1;
  SegStart := 1;
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
  begin
    Result := Result + Copy(FTemplate, SegStart, MatchStart - SegStart);
    case Kind of
      mkEscaped:
        Result := Result + FDelimiter;
      mkNamed, mkBraced:
        begin
          Found := LookupPair(KwNames, KwValues, Name, Value) or
            LookupPair(MapNames, MapValues, Name, Value);
          if Found then
            Result := Result + Value
          else if Safe then
            Result := Result +
              Copy(FTemplate, MatchStart, MatchEnd - MatchStart + 1)
          else
          begin
            KeyErr := EStringTemplateKeyError.Create(ReprStr(Name));
            KeyErr.KeyName := Name;
            raise KeyErr;
          end;
        end;
    else { mkInvalid }
      if Safe then
        Result := Result +
          Copy(FTemplate, MatchStart, MatchEnd - MatchStart + 1)
      else
      begin
        InvalidLineCol(FTemplate, MatchEnd + 1, LineNo, ColNo);
        raise EStringTemplateError.Create(Format(
          'Invalid placeholder in string: line %d, col %d',
          [LineNo, ColNo]));
      end;
    end;
    SegStart := MatchEnd + 1;
  end;
  Result := Result + Copy(FTemplate, SegStart, Length(FTemplate) - SegStart + 1);
end;

function TTemplate.Substitute(const Names, Values: TStringArray): string;
begin
  Result := SubstituteCore(False, Names, Values, nil, nil);
end;

function TTemplate.Substitute(const MapNames, MapValues, KwNames,
  KwValues: TStringArray): string;
begin
  Result := SubstituteCore(False, MapNames, MapValues, KwNames, KwValues);
end;

function TTemplate.SafeSubstitute(const Names, Values: TStringArray): string;
begin
  Result := SubstituteCore(True, Names, Values, nil, nil);
end;

function TTemplate.SafeSubstitute(const MapNames, MapValues, KwNames,
  KwValues: TStringArray): string;
begin
  Result := SubstituteCore(True, MapNames, MapValues, KwNames, KwValues);
end;

function TTemplate.IsValid: Boolean;
var
  Cursor, MatchStart, MatchEnd: Integer;
  Kind: TMatchKind;
  Name: string;
begin
  ValidateDelimiter;
  Result := True;
  Cursor := 1;
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
    if Kind = mkInvalid then
      Exit(False);
end;

function TTemplate.GetIdentifiers: TStringArray;
var
  Cursor, MatchStart, MatchEnd, I: Integer;
  Kind: TMatchKind;
  Name: string;
  Seen: Boolean;
begin
  ValidateDelimiter;
  Result := nil;
  Cursor := 1;
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
  begin
    if (Kind = mkNamed) or (Kind = mkBraced) then
    begin
      Seen := False;
      for I := 0 to High(Result) do
        if Result[I] = Name then
          Seen := True;
      if not Seen then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Name;
      end;
    end;
  end;
end;

initialization
  Whitespace := ' ' + #9 + #10 + #13 + #11 + #12;
  Printable := Digits + AsciiLetters + Punctuation + Whitespace;

end.
