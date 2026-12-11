unit ConfigParserX;

{ ConfigParserX - Free Pascal port of Python's configparser
  module (subset).

  Translated from CPython Lib/configparser.py (3.12 branch,
  SHA 40533a4): the INI parser (_read transliteration: comments,
  inline comments, continuation lines, empty-lines-in-values,
  strict duplicate detection), defaults/DEFAULT handling,
  case-insensitive option names (lowercased on store), basic
  and extended interpolation with CPython error messages, and
  the writer format. Errors map to the EConfigParserError
  family (CPython raises builtin ValueError in a few of these
  spots - invalid section name, bad boolean, bad interpolation
  syntax on set(), int/float conversion failures - the messages
  match CPython's; the exception class is ours).

  Adaptations: read_dict is ReadDictSection (parallel name/value
  arrays instead of nested dicts); converters beyond
  int/float/boolean are not supported; SectionProxy objects are
  not ported (use the section methods); interpolation kind is
  chosen at construction (0 none, 1 basic, 2 extended). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EConfigParserError = class(Exception);
  ENoSectionError = class(EConfigParserError);
  ENoOptionError = class(EConfigParserError);
  EDuplicateSectionError = class(EConfigParserError);
  EDuplicateOptionError = class(EConfigParserError);
  EParsingError = class(EConfigParserError);
  EMissingSectionHeaderError = class(EParsingError);
  EInterpolationError = class(EConfigParserError);
  EInterpolationSyntaxError = class(EInterpolationError);
  EInterpolationMissingOptionError = class(EInterpolationError);
  EInterpolationDepthError = class(EInterpolationError);

  TConfigSection = record
    Name: string;
    Keys: TStringArray;
    Values: TStringArray;
  end;

const
  ciNone = 0;
  ciBasic = 1;
  ciExtended = 2;

type
  TConfigParser = class
  private
    FSections: array of TConfigSection;
    FDefaults: TConfigSection;
    FStrict: Boolean;
    FInterpKind: Integer;
    FInlinePrefixes: string;
    FCommentPrefixes: TStringArray;
    FEmptyLinesInValues: Boolean;
    function OptionXform(const S: string): string;
    function FindSectionIdx(const Name: string): Integer;
    function GetSectionData(const Section: string): Integer;
    { -1 = defaults, >=0 section index; raises NoSectionError }
    function RawLookup(const Section: string;
      const OptionLower: string; out Value: string): Boolean;
    function InterpolateBasic(const Section, Option: string;
      const Value: string; Depth: Integer): string;
    function InterpolateExtended(const Section, Option: string;
      const Value: string; Depth: Integer): string;
    function DoGet(const Section, Option: string;
      Raw: Boolean): string;
    procedure BeforeSetValidate(const Value: string);
    procedure ParseText(const Text, Source: string;
      IsFileSource: Boolean);
    function ReadFileContent(const Filename: string;
      out Content: string): Boolean;
    procedure JoinParsedValues;
  public
    constructor Create(InterpKind: Integer = 1);
    function ReadString(const S: string;
      const Source: string = '<string>'): Boolean;
    function ReadFiles(const Names: TStringArray): TStringArray;
    procedure ReadDictSection(const Section: string;
      const Keys, Values: TStringArray);
    procedure Sections(out Names: TStringArray);
    function HasSection(const Name: string): Boolean;
    procedure AddSection(const Name: string);
    function RemoveSection(const Name: string): Boolean;
    procedure Options(const Section: string;
      out Names: TStringArray);
    function HasOption(const Section, Option: string): Boolean;
    function Get(const Section, Option: string): string;
    function GetRaw(const Section, Option: string): string;
    function GetFallback(const Section, Option: string;
      const Fallback: string): string;
    function GetInt(const Section, Option: string): Int64;
    function GetIntFallback(const Section, Option: string;
      Fallback: Int64): Int64;
    function GetFloat(const Section, Option: string): Double;
    function GetFloatFallback(const Section, Option: string;
      Fallback: Double): Double;
    function GetBoolean(const Section, Option: string): Boolean;
    function GetBooleanFallback(const Section, Option: string;
      Fallback: Boolean): Boolean;
    procedure SetValue(const Section, Option, Value: string);
    function RemoveOption(const Section, Option: string): Boolean;
    procedure ItemsSection(const Section: string;
      out Keys, Values: TStringArray);
    procedure Defaults(out Keys, Values: TStringArray);
    function WriteToString: string;
    property StrictMode: Boolean read FStrict write FStrict;
    property EmptyLinesInValues: Boolean read FEmptyLinesInValues
      write FEmptyLinesInValues;
    property InlineCommentPrefixes: string read FInlinePrefixes
      write FInlinePrefixes;
    property InterpolationKind: Integer read FInterpKind;
  end;

implementation

{ ---- helpers ---- }

function PyReprStr(const S: string): string;
var
  I, B: Integer;
  Q: Char;
begin
  Q := Chr(39);
  if (Pos(Chr(39), S) > 0) and (Pos(Chr(34), S) = 0) then
    Q := Chr(34);
  Result := Q;
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    if S[I] = Q then
      Result := Result + Chr(92) + Q
    else if B = 92 then
      Result := Result + Chr(92) + Chr(92)
    else if B = 10 then
      Result := Result + Chr(92) + 'n'
    else if B = 13 then
      Result := Result + Chr(92) + 'r'
    else if B = 9 then
      Result := Result + Chr(92) + 't'
    else if (B < 32) or (B = 127) then
      Result := Result + Format('\x%.2x', [B])
    else
      Result := Result + S[I];
  end;
  Result := Result + Q;
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function IsSpaceCh(C: Char): Boolean;
begin
  Result := (C = ' ') or (C = Chr(9)) or (C = Chr(10)) or
    (C = Chr(11)) or (C = Chr(12)) or (C = Chr(13));
end;

function TrimWS(const S: string): string;
var
  Lo, Hi: Integer;
begin
  Lo := 1;
  Hi := Length(S);
  while (Lo <= Hi) and IsSpaceCh(S[Lo]) do
    Inc(Lo);
  while (Hi >= Lo) and IsSpaceCh(S[Hi]) do
    Dec(Hi);
  if Hi < Lo then
    Result := ''
  else
    Result := Copy(S, Lo, Hi - Lo + 1);
end;

function RTrimWS(const S: string): string;
var
  Hi: Integer;
begin
  Hi := Length(S);
  while (Hi >= 1) and IsSpaceCh(S[Hi]) do
    Dec(Hi);
  Result := Copy(S, 1, Hi);
end;

function LTrimWS(const S: string): string;
var
  Lo: Integer;
begin
  Lo := 1;
  while (Lo <= Length(S)) and IsSpaceCh(S[Lo]) do
    Inc(Lo);
  Result := Copy(S, Lo, Length(S) - Lo + 1);
end;

function ContainsStr(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
end;

function Sq(const S: string): string;
begin
  { CPython %r of a str in error messages }
  Result := PyReprStr(S);
end;

{ ---- construction / storage ---- }

constructor TConfigParser.Create(InterpKind: Integer = 1);
begin
  inherited Create;
  FSections := nil;
  FDefaults.Name := 'DEFAULT';
  FDefaults.Keys := nil;
  FDefaults.Values := nil;
  FStrict := True;
  FInterpKind := InterpKind;
  FInlinePrefixes := '';
  FCommentPrefixes := nil;
  SetLength(FCommentPrefixes, 2);
  FCommentPrefixes[0] := '#';
  FCommentPrefixes[1] := ';';
  FEmptyLinesInValues := True;
end;

function TConfigParser.OptionXform(const S: string): string;
begin
  Result := LowerAsciiStr(S);
end;

function TConfigParser.FindSectionIdx(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FSections) do
    if FSections[I].Name = Name then
      Exit(I);
end;

function TConfigParser.GetSectionData(const Section: string): Integer;
begin
  if Section = 'DEFAULT' then
    Exit(-1);
  Result := FindSectionIdx(Section);
  if Result < 0 then
    raise ENoSectionError.Create(Format(
      'No section: %s', [Sq(Section)]));
end;

function SectionFindKey(const Sec: TConfigSection;
  const KeyLower: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(Sec.Keys) do
    if Sec.Keys[I] = KeyLower then
      Exit(I);
end;

function TConfigParser.RawLookup(const Section: string;
  const OptionLower: string; out Value: string): Boolean;
var
  Idx, K: Integer;
begin
  Result := False;
  Value := '';
  if Section = 'DEFAULT' then
  begin
    Idx := SectionFindKey(FDefaults, OptionLower);
    if Idx >= 0 then
    begin
      Value := FDefaults.Values[Idx];
      Exit(True);
    end;
    Exit;
  end;
  Idx := FindSectionIdx(Section);
  if Idx >= 0 then
  begin
    K := SectionFindKey(FSections[Idx], OptionLower);
    if K >= 0 then
    begin
      Value := FSections[Idx].Values[K];
      Exit(True);
    end;
  end;
  Idx := SectionFindKey(FDefaults, OptionLower);
  if Idx >= 0 then
  begin
    Value := FDefaults.Values[Idx];
    Exit(True);
  end;
end;

{ ---- interpolation ---- }

function TConfigParser.InterpolateBasic(const Section,
  Option: string; const Value: string; Depth: Integer): string;
var
  Rest, Accum, RawVal, VarName, V: string;
  P, CloseParen: Integer;
  C: Char;
begin
  if not RawLookup(Section, Option, RawVal) then
    RawVal := Value;
  if Depth > 10 then
    raise EInterpolationDepthError.Create(Format(
      'Recursion limit exceeded in value substitution: option %s in section %s contains an interpolation key which cannot be substituted in 10 steps. Raw value: %s',
      [Sq(Option), Sq(Section), Sq(RawVal)]));
  Accum := '';
  Rest := Value;
  while Rest <> '' do
  begin
    P := Pos('%', Rest);
    if P = 0 then
    begin
      Accum := Accum + Rest;
      Break;
    end;
    if P > 1 then
    begin
      Accum := Accum + Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P, Length(Rest) - P + 1);
    end;
    if Length(Rest) >= 2 then
      C := Rest[2]
    else
      C := #0;
    if C = '%' then
    begin
      Accum := Accum + '%';
      Rest := Copy(Rest, 3, Length(Rest) - 2);
    end
    else if C = '(' then
    begin
      CloseParen := Pos(')', Rest);
      if (CloseParen <= 3) or (CloseParen + 1 > Length(Rest)) or
        (Rest[CloseParen + 1] <> 's') then
        raise EInterpolationSyntaxError.Create(Format(
          'bad interpolation variable reference %s', [Sq(Rest)]));
      VarName := OptionXform(Copy(Rest, 3, CloseParen - 3));
      Rest := Copy(Rest, CloseParen + 2, Length(Rest) - CloseParen - 1);
      if not RawLookup(Section, VarName, V) then
        raise EInterpolationMissingOptionError.Create(Format(
          'Bad value substitution: option %s in section %s contains an interpolation key %s which is not a valid option name. Raw value: %s',
          [Sq(Option), Sq(Section), Sq(VarName), Sq(RawVal)]));
      if Pos('%', V) > 0 then
        Accum := Accum + InterpolateBasic(Section, Option, V,
          Depth + 1)
      else
        Accum := Accum + V;
    end
    else
      raise EInterpolationSyntaxError.Create(
        Chr(39) + '%' + Chr(39) +
        ' must be followed by ' + Chr(39) + '%' + Chr(39) +
        ' or ' + Chr(39) + '(' + Chr(39) + ', found: ' + Sq(Rest));
  end;
  Result := Accum;
end;

procedure SplitColonPath(const S: string; out Parts: TStringArray);
var
  I, StartPos: Integer;
begin
  Parts := nil;
  StartPos := 1;
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = ':') then
    begin
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := Copy(S, StartPos, I - StartPos);
      StartPos := I + 1;
    end;
  end;
end;

function JoinColon(const Parts: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + ':';
    Result := Result + Parts[I];
  end;
end;

function TConfigParser.InterpolateExtended(const Section,
  Option: string; const Value: string; Depth: Integer): string;
var
  Rest, Accum, RawVal, V, Sect, Opt, RefName: string;
  P, CloseBrace: Integer;
  C: Char;
  Path: TStringArray;
begin
  if not RawLookup(Section, Option, RawVal) then
    RawVal := Value;
  if Depth > 10 then
    raise EInterpolationDepthError.Create(Format(
      'Recursion limit exceeded in value substitution: option %s in section %s contains an interpolation key which cannot be substituted in 10 steps. Raw value: %s',
      [Sq(Option), Sq(Section), Sq(RawVal)]));
  Accum := '';
  Rest := Value;
  while Rest <> '' do
  begin
    P := Pos('$', Rest);
    if P = 0 then
    begin
      Accum := Accum + Rest;
      Break;
    end;
    if P > 1 then
    begin
      Accum := Accum + Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P, Length(Rest) - P + 1);
    end;
    if Length(Rest) >= 2 then
      C := Rest[2]
    else
      C := #0;
    if C = '$' then
    begin
      Accum := Accum + '$';
      Rest := Copy(Rest, 3, Length(Rest) - 2);
    end
    else if C = '{' then
    begin
      CloseBrace := Pos('}', Rest);
      if CloseBrace <= 3 then
        raise EInterpolationSyntaxError.Create(Format(
          'bad interpolation variable reference %s', [Sq(Rest)]));
      SplitColonPath(Copy(Rest, 3, CloseBrace - 3), Path);
      Rest := Copy(Rest, CloseBrace + 1,
        Length(Rest) - CloseBrace);
      Sect := Section;
      Opt := Option;
      V := '';
      if Length(Path) = 1 then
      begin
        Opt := OptionXform(Path[0]);
        if not RawLookup(Section, Opt, V) then
          raise EInterpolationMissingOptionError.Create(Format(
            'Bad value substitution: option %s in section %s contains an interpolation key %s which is not a valid option name. Raw value: %s',
            [Sq(Option), Sq(Section), Sq(JoinColon(Path)),
             Sq(RawVal)]));
      end
      else if Length(Path) = 2 then
      begin
        Sect := Path[0];
        Opt := OptionXform(Path[1]);
        RefName := JoinColon(Path);
        if not RawLookup(Sect, Opt, V) then
          raise EInterpolationMissingOptionError.Create(Format(
            'Bad value substitution: option %s in section %s contains an interpolation key %s which is not a valid option name. Raw value: %s',
            [Sq(Option), Sq(Section), Sq(RefName), Sq(RawVal)]));
      end
      else
        raise EInterpolationSyntaxError.Create(Format(
          'More than one ' + Chr(39) + ':' + Chr(39) +
          ' found: %s', [Sq(Rest)]));
      if Pos('$', V) > 0 then
        Accum := Accum + InterpolateExtended(Sect, Opt, V, Depth + 1)
      else
        Accum := Accum + V;
    end
    else
      raise EInterpolationSyntaxError.Create(
        Chr(39) + '$' + Chr(39) +
        ' must be followed by ' + Chr(39) + '$' + Chr(39) +
        ' or ' + Chr(39) + '{' + Chr(39) + ', found: ' + Sq(Rest));
  end;
  Result := Accum;
end;

function TConfigParser.DoGet(const Section,
  Option: string; Raw: Boolean): string;
var
  OptLower, RawVal: string;
begin
  OptLower := OptionXform(Option);
  if (Section <> 'DEFAULT') and (FindSectionIdx(Section) < 0) then
    raise ENoSectionError.Create(Format(
      'No section: %s', [Sq(Section)]));
  if not RawLookup(Section, OptLower, RawVal) then
    raise ENoOptionError.Create(Format(
      'No option %s in section: %s',
      [Sq(OptLower), Sq(Section)]));
  if Raw or (FInterpKind = ciNone) then
    Exit(RawVal);
  if FInterpKind = ciExtended then
    Result := InterpolateExtended(Section, OptLower, RawVal, 1)
  else
    Result := InterpolateBasic(Section, OptLower, RawVal, 1);
end;

procedure TConfigParser.BeforeSetValidate(const Value: string);
var
  Tmp, Clean, Clean2: string;
  I, P: Integer;
begin
  Clean := '';
  Clean2 := '';
  if FInterpKind = ciBasic then
  begin
    Tmp := '';
    I := 1;
    while I <= Length(Value) do
    begin
      if (Value[I] = '%') and (I < Length(Value)) and
        (Value[I + 1] = '%') then
        Inc(I, 2)
      else
      begin
        Tmp := Tmp + Value[I];
        Inc(I);
      end;
    end;
    { remove valid %(name)s references }
    Clean := '';
    I := 1;
    while I <= Length(Tmp) do
    begin
      if (Tmp[I] = '%') and (I + 1 <= Length(Tmp)) and
        (Tmp[I + 1] = '(') then
      begin
        P := Pos(')', Copy(Tmp, I, Length(Tmp) - I + 1));
        if (P > 0) and (I + P < Length(Tmp)) and
          (Tmp[I + P + 1] = 's') then
        begin
          I := I + P + 2;
          Continue;
        end;
      end;
      Clean := Clean + Tmp[I];
      Inc(I);
    end;
    P := Pos('%', Clean);
    if P > 0 then
      raise EConfigParserError.Create(Format(
        'invalid interpolation syntax in %s at position %d',
        [Sq(Value), P - 1]));
  end
  else if FInterpKind = ciExtended then
  begin
    Tmp := '';
    I := 1;
    while I <= Length(Value) do
    begin
      if (Value[I] = '$') and (I < Length(Value)) and
        (Value[I + 1] = '$') then
        Inc(I, 2)
      else
      begin
        Tmp := Tmp + Value[I];
        Inc(I);
      end;
    end;
    Clean2 := '';
    I := 1;
    while I <= Length(Tmp) do
    begin
      if (Tmp[I] = '$') and (I + 1 <= Length(Tmp)) and
        (Tmp[I + 1] = '{') then
      begin
        P := Pos('}', Copy(Tmp, I, Length(Tmp) - I + 1));
        if P > 0 then
        begin
          I := I + P + 1;
          Continue;
        end;
      end;
      Clean2 := Clean2 + Tmp[I];
      Inc(I);
    end;
    P := Pos('$', Clean2);
    if P > 0 then
      raise EConfigParserError.Create(Format(
        'invalid interpolation syntax in %s at position %d',
        [Sq(Value), P - 1]));
  end;
end;

{ ---- parsing ---- }

procedure SplitLinesKeep(const Text: string;
  out Lines: TStringArray);
var
  Normalized: string;
  I, StartPos: Integer;
begin
  Normalized := '';
  I := 1;
  while I <= Length(Text) do
  begin
    if Text[I] = #13 then
    begin
      Normalized := Normalized + #10;
      if (I < Length(Text)) and (Text[I + 1] = #10) then
        Inc(I);
    end
    else
      Normalized := Normalized + Text[I];
    Inc(I);
  end;
  Lines := nil;
  StartPos := 1;
  for I := 1 to Length(Normalized) do
  begin
    if Normalized[I] = #10 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := Copy(Normalized, StartPos,
        I - StartPos + 1);
      StartPos := I + 1;
    end;
  end;
  if StartPos <= Length(Normalized) then
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := Copy(Normalized, StartPos,
      Length(Normalized) - StartPos + 1);
  end;
end;

procedure TConfigParser.ParseText(const Text, Source: string;
  IsFileSource: Boolean);
var
  Lines: TStringArray;
  Lineno, I, Idx: Integer;
  RawLine, LineNoNL, CommentStripped, StrippedVal: string;
  CommentStart: Integer;
  CurSectIdx: Integer;
  SectName: string;
  OptName: string;
  HasOpt: Boolean;
  IndentLevel, CurIndent: Integer;
  FirstNS: Integer;
  ParseErrMsg: string;
  HasParseErr: Boolean;
  AddedSections: TStringArray;
  AddedOptions: TStringArray;
  ClosePos, DelimPos, J: Integer;
  NewSectName, OptPart, ValPart: string;
  KeyLower: string;
  IsDefault: Boolean;
  TargetIdx: Integer;
begin
  SplitLinesKeep(Text, Lines);
  CurSectIdx := -2;
  SectName := '';
  OptName := '';
  HasOpt := False;
  IndentLevel := 0;
  ParseErrMsg := '';
  HasParseErr := False;
  AddedSections := nil;
  AddedOptions := nil;

  for Lineno := 1 to Length(Lines) do
  begin
    RawLine := Lines[Lineno - 1];
    LineNoNL := RawLine;
    if (Length(LineNoNL) > 0) and
      (LineNoNL[Length(LineNoNL)] = #10) then
      Delete(LineNoNL, Length(LineNoNL), 1);

    { inline comments }
    CommentStart := -1;
    if FInlinePrefixes <> '' then
      for I := 1 to Length(LineNoNL) do
      begin
        if Pos(LineNoNL[I], FInlinePrefixes) > 0 then
        begin
          if (I = 1) or IsSpaceCh(LineNoNL[I - 1]) then
          begin
            CommentStart := I;
            Break;
          end;
        end;
      end;
    { full-line comments }
    StrippedVal := TrimWS(LineNoNL);
    for I := 0 to High(FCommentPrefixes) do
      if (Length(StrippedVal) >= Length(FCommentPrefixes[I])) and
        (Copy(StrippedVal, 1, Length(FCommentPrefixes[I])) =
         FCommentPrefixes[I]) then
      begin
        CommentStart := 0;
        Break;
      end;

    if CommentStart = 0 then
      StrippedVal := ''
    else if CommentStart > 0 then
      StrippedVal := TrimWS(Copy(LineNoNL, 1, CommentStart - 1))
    else
      StrippedVal := TrimWS(LineNoNL);

    if StrippedVal = '' then
    begin
      if FEmptyLinesInValues then
      begin
        if (CommentStart < 0) and (CurSectIdx >= -1) and
          HasOpt then
        begin
          { append empty segment marker via a sentinel key store }
          if CurSectIdx = -1 then
          begin
            Idx := SectionFindKey(FDefaults, OptName);
            if Idx >= 0 then
              FDefaults.Values[Idx] :=
                FDefaults.Values[Idx] + #10;
          end
          else
          begin
            Idx := SectionFindKey(FSections[CurSectIdx], OptName);
            if Idx >= 0 then
              FSections[CurSectIdx].Values[Idx] :=
                FSections[CurSectIdx].Values[Idx] + #10;
          end;
        end;
      end
      else
        IndentLevel := 2147483647;
      Continue;
    end;

    { continuation? }
    FirstNS := 1;
    while (FirstNS <= Length(LineNoNL)) and
      IsSpaceCh(LineNoNL[FirstNS]) do
      Inc(FirstNS);
    if FirstNS > Length(LineNoNL) then
      CurIndent := 0
    else
      CurIndent := FirstNS - 1;

    if (CurSectIdx >= -1) and HasOpt and
      (CurIndent > IndentLevel) then
    begin
      if CurSectIdx = -1 then
      begin
        Idx := SectionFindKey(FDefaults, OptName);
        if Idx >= 0 then
          FDefaults.Values[Idx] :=
            FDefaults.Values[Idx] + #10 + StrippedVal;
      end
      else
      begin
        Idx := SectionFindKey(FSections[CurSectIdx], OptName);
        if Idx >= 0 then
          FSections[CurSectIdx].Values[Idx] :=
            FSections[CurSectIdx].Values[Idx] + #10 + StrippedVal;
      end;
      Continue;
    end;

    IndentLevel := CurIndent;

    { section header? }
    if (Length(StrippedVal) >= 2) and (StrippedVal[1] = '[') then
    begin
      ClosePos := 0;
      for J := Length(StrippedVal) downto 2 do
        if StrippedVal[J] = ']' then
        begin
          ClosePos := J;
          Break;
        end;
      if ClosePos > 2 then
      begin
        NewSectName := Copy(StrippedVal, 2, ClosePos - 2);
        SectName := NewSectName;
        if NewSectName = 'DEFAULT' then
        begin
          CurSectIdx := -1;
        end
        else
        begin
          Idx := FindSectionIdx(NewSectName);
          if Idx >= 0 then
          begin
            if FStrict and ContainsStr(AddedSections, NewSectName) then
              raise EDuplicateSectionError.Create(Format(
                'While reading from %s [line %2d]: section %s already exists',
                [Sq(Source), Lineno, Sq(NewSectName)]));
            CurSectIdx := Idx;
          end
          else
          begin
            SetLength(FSections, Length(FSections) + 1);
            CurSectIdx := High(FSections);
            FSections[CurSectIdx].Name := NewSectName;
            FSections[CurSectIdx].Keys := nil;
            FSections[CurSectIdx].Values := nil;
            SetLength(AddedSections, Length(AddedSections) + 1);
            AddedSections[High(AddedSections)] := NewSectName;
          end;
        end;
        HasOpt := False;
        OptName := '';
        Continue;
      end;
    end;

    { no section yet }
    if CurSectIdx = -2 then
      raise EMissingSectionHeaderError.Create(Format(
        'File contains no section headers.' + #10 +
        'file: %s, line: %d' + #10 + '%s',
        [Sq(Source), Lineno, Sq(RawLine)]));

    { option line: first = or : delimiter }
    DelimPos := 0;
    for J := 1 to Length(StrippedVal) do
      if (StrippedVal[J] = '=') or (StrippedVal[J] = ':') then
      begin
        DelimPos := J;
        Break;
      end;
    if DelimPos = 0 then
    begin
      if not HasParseErr then
      begin
        ParseErrMsg := Format(
          'Source contains parsing errors: %s',
          [Sq(Source)]);
        HasParseErr := True;
      end;
      ParseErrMsg := ParseErrMsg + Format(
        #10 + #9 + '[line %2d]: %s', [Lineno, Sq(RawLine)]);
      Continue;
    end;
    OptPart := Copy(StrippedVal, 1, DelimPos - 1);
    ValPart := TrimWS(Copy(StrippedVal, DelimPos + 1,
      Length(StrippedVal) - DelimPos));
    if TrimWS(OptPart) = '' then
    begin
      if not HasParseErr then
      begin
        ParseErrMsg := Format(
          'Source contains parsing errors: %s', [Sq(Source)]);
        HasParseErr := True;
      end;
      ParseErrMsg := ParseErrMsg + Format(
        #10 + #9 + '[line %2d]: %s', [Lineno, Sq(RawLine)]);
    end;
    KeyLower := OptionXform(RTrimWS(OptPart));
    IsDefault := CurSectIdx = -1;
    TargetIdx := CurSectIdx;
    if FStrict and ContainsStr(AddedOptions,
      SectName + #31 + KeyLower) then
      raise EDuplicateOptionError.Create(Format(
        'While reading from %s [line %2d]: option %s in section %s already exists',
        [Sq(Source), Lineno, Sq(KeyLower), Sq(SectName)]));
    SetLength(AddedOptions, Length(AddedOptions) + 1);
    AddedOptions[High(AddedOptions)] := SectName + #31 + KeyLower;
    OptName := KeyLower;
    HasOpt := True;
    if IsDefault then
    begin
      Idx := SectionFindKey(FDefaults, KeyLower);
      if Idx >= 0 then
        FDefaults.Values[Idx] := ValPart
      else
      begin
        SetLength(FDefaults.Keys, Length(FDefaults.Keys) + 1);
        SetLength(FDefaults.Values, Length(FDefaults.Values) + 1);
        FDefaults.Keys[High(FDefaults.Keys)] := KeyLower;
        FDefaults.Values[High(FDefaults.Values)] := ValPart;
      end;
    end
    else
    begin
      Idx := SectionFindKey(FSections[TargetIdx], KeyLower);
      if Idx >= 0 then
        FSections[TargetIdx].Values[Idx] := ValPart
      else
      begin
        SetLength(FSections[TargetIdx].Keys,
          Length(FSections[TargetIdx].Keys) + 1);
        SetLength(FSections[TargetIdx].Values,
          Length(FSections[TargetIdx].Values) + 1);
        FSections[TargetIdx].Keys[High(FSections[TargetIdx].Keys)] :=
          KeyLower;
        FSections[TargetIdx].Values[High(FSections[TargetIdx].Values)] :=
          ValPart;
      end;
    end;
  end;

  JoinParsedValues;
  if HasParseErr then
    raise EParsingError.Create(ParseErrMsg);
end;

procedure TConfigParser.JoinParsedValues;
var
  I, K: Integer;
begin
  for I := 0 to High(FDefaults.Values) do
    FDefaults.Values[I] := RTrimWS(FDefaults.Values[I]);
  for I := 0 to High(FSections) do
    for K := 0 to High(FSections[I].Values) do
      FSections[I].Values[K] :=
        RTrimWS(FSections[I].Values[K]);
end;

function TConfigParser.ReadFileContent(const Filename: string;
  out Content: string): Boolean;
var
  FS: TFileStream;
  Bytes: TByteArray;
  N: Integer;
begin
  Result := False;
  Content := '';
  try
    FS := TFileStream.Create(Filename, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Bytes, FS.Size);
      if FS.Size > 0 then
      begin
        N := FS.Read(Bytes[0], FS.Size);
        SetLength(Bytes, N);
      end;
    finally
      FS.Free;
    end;
  except
    on E: Exception do
      Exit(False);
  end;
  SetLength(Content, Length(Bytes));
  if Length(Bytes) > 0 then
    Move(Bytes[0], Content[1], Length(Bytes));
  Result := True;
end;

function TConfigParser.ReadString(const S: string;
  const Source: string = '<string>'): Boolean;
begin
  ParseText(S, Source, False);
  Result := True;
end;

function TConfigParser.ReadFiles(
  const Names: TStringArray): TStringArray;
var
  I: Integer;
  Content: string;
begin
  Result := nil;
  for I := 0 to High(Names) do
  begin
    if ReadFileContent(Names[I], Content) then
    begin
      ParseText(Content, Names[I], True);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Names[I];
    end;
  end;
end;

procedure TConfigParser.ReadDictSection(const Section: string;
  const Keys, Values: TStringArray);
var
  I: Integer;
begin
  if Length(Keys) <> Length(Values) then
    raise EConfigParserError.Create(
      'ReadDictSection keys/values length mismatch');
  if (Section <> 'DEFAULT') and (FindSectionIdx(Section) < 0) then
    AddSection(Section);
  for I := 0 to High(Keys) do
    SetValue(Section, Keys[I], Values[I]);
end;

{ ---- public section/option API ---- }

procedure TConfigParser.Sections(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FSections));
  for I := 0 to High(FSections) do
    Names[I] := FSections[I].Name;
end;

function TConfigParser.HasSection(const Name: string): Boolean;
begin
  Result := FindSectionIdx(Name) >= 0;
end;

procedure TConfigParser.AddSection(const Name: string);
begin
  if Name = 'DEFAULT' then
    raise EConfigParserError.Create(Format(
      'Invalid section name: %s', [Sq(Name)]));
  if FindSectionIdx(Name) >= 0 then
    raise EDuplicateSectionError.Create(Format(
      'Section %s already exists', [Sq(Name)]));
  SetLength(FSections, Length(FSections) + 1);
  FSections[High(FSections)].Name := Name;
  FSections[High(FSections)].Keys := nil;
  FSections[High(FSections)].Values := nil;
end;

function TConfigParser.RemoveSection(const Name: string): Boolean;
var
  Idx, I: Integer;
begin
  Result := False;
  Idx := FindSectionIdx(Name);
  if Idx < 0 then
    Exit;
  for I := Idx to Length(FSections) - 2 do
    FSections[I] := FSections[I + 1];
  SetLength(FSections, Length(FSections) - 1);
  Result := True;
end;

procedure TConfigParser.Options(const Section: string;
  out Names: TStringArray);
var
  Idx, I: Integer;
begin
  Names := nil;
  if Section = 'DEFAULT' then
  begin
    SetLength(Names, Length(FDefaults.Keys));
    for I := 0 to High(FDefaults.Keys) do
      Names[I] := FDefaults.Keys[I];
    Exit;
  end;
  Idx := FindSectionIdx(Section);
  if Idx < 0 then
    raise ENoSectionError.Create(Format(
      'No section: %s', [Sq(Section)]));
  SetLength(Names, Length(FSections[Idx].Keys));
  for I := 0 to High(FSections[Idx].Keys) do
    Names[I] := FSections[Idx].Keys[I];
  for I := 0 to High(FDefaults.Keys) do
    if SectionFindKey(FSections[Idx], FDefaults.Keys[I]) < 0 then
    begin
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := FDefaults.Keys[I];
    end;
end;

function TConfigParser.HasOption(const Section,
  Option: string): Boolean;
var
  Dummy: string;
begin
  if (Section <> 'DEFAULT') and (FindSectionIdx(Section) < 0) then
    Exit(False);
  Result := RawLookup(Section, OptionXform(Option), Dummy);
end;

function TConfigParser.Get(const Section, Option: string): string;
begin
  Result := DoGet(Section, Option, False);
end;

function TConfigParser.GetRaw(const Section, Option: string): string;
begin
  Result := DoGet(Section, Option, True);
end;

function TConfigParser.GetFallback(const Section, Option: string;
  const Fallback: string): string;
begin
  try
    Result := DoGet(Section, Option, False);
  except
    on E: ENoOptionError do
      Result := Fallback;
    on E: ENoSectionError do
      Result := Fallback;
  end;
end;

function ParseIntStrict(const S: string): Int64;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
  B: Byte;
begin
  T := TrimWS(S);
  Neg := False;
  I := 1;
  if (Length(T) >= 1) and ((T[1] = '+') or (T[1] = '-')) then
  begin
    Neg := T[1] = '-';
    I := 2;
  end;
  Acc := 0;
  if I > Length(T) then
    raise EConfigParserError.Create(Format(
      'invalid literal for int() with base 10: %s', [Sq(S)]));
  while I <= Length(T) do
  begin
    B := Byte(Ord(T[I]));
    if (B < 48) or (B > 57) then
      raise EConfigParserError.Create(Format(
        'invalid literal for int() with base 10: %s', [Sq(S)]));
    Acc := Acc * 10 + UInt64(B - 48);
    Inc(I);
  end;
  if Neg then
    Result := -Int64(Acc)
  else
    Result := Int64(Acc);
end;

function ParseFloatStrict(const S: string): Double;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := #0;
  if not TryStrToFloat(TrimWS(S), Result, FS) then
    raise EConfigParserError.Create(Format(
      'could not convert string to float: %s', [Sq(S)]));
end;

function TConfigParser.GetInt(const Section, Option: string): Int64;
begin
  Result := ParseIntStrict(Get(Section, Option));
end;

function TConfigParser.GetIntFallback(const Section, Option: string;
  Fallback: Int64): Int64;
var
  Dummy: string;
begin
  if (Section <> 'DEFAULT') and (FindSectionIdx(Section) < 0) then
    Exit(Fallback);
  if not RawLookup(Section, OptionXform(Option), Dummy) then
    Exit(Fallback);
  Result := ParseIntStrict(Get(Section, Option));
end;

function TConfigParser.GetFloat(const Section, Option: string): Double;
begin
  Result := ParseFloatStrict(Get(Section, Option));
end;

function TConfigParser.GetFloatFallback(const Section, Option: string;
  Fallback: Double): Double;
var
  V: string;
  Dummy: string;
begin
  if (Section <> 'DEFAULT') and (FindSectionIdx(Section) < 0) then
    Exit(Fallback);
  if not RawLookup(Section, OptionXform(Option), Dummy) then
    Exit(Fallback);
  V := Get(Section, Option);
  Result := ParseFloatStrict(V);
end;

function TConfigParser.GetBoolean(const Section, Option: string): Boolean;
var
  V: string;
begin
  V := Get(Section, Option);
  if LowerAsciiStr(V) = '1' then
    Exit(True);
  if LowerAsciiStr(V) = 'yes' then
    Exit(True);
  if LowerAsciiStr(V) = 'true' then
    Exit(True);
  if LowerAsciiStr(V) = 'on' then
    Exit(True);
  if LowerAsciiStr(V) = '0' then
    Exit(False);
  if LowerAsciiStr(V) = 'no' then
    Exit(False);
  if LowerAsciiStr(V) = 'false' then
    Exit(False);
  if LowerAsciiStr(V) = 'off' then
    Exit(False);
  raise EConfigParserError.Create(Format(
    'Not a boolean: %s', [V]));
end;

function TConfigParser.GetBooleanFallback(const Section,
  Option: string; Fallback: Boolean): Boolean;
var
  Dummy: string;
begin
  if (Section <> 'DEFAULT') and (FindSectionIdx(Section) < 0) then
    Exit(Fallback);
  if not RawLookup(Section, OptionXform(Option), Dummy) then
    Exit(Fallback);
  Result := GetBoolean(Section, Option);
end;

procedure TConfigParser.SetValue(const Section, Option,
  Value: string);
var
  Idx, K: Integer;
  KeyLower: string;
begin
  BeforeSetValidate(Value);
  KeyLower := OptionXform(Option);
  Idx := GetSectionData(Section);
  if Idx = -1 then
  begin
    K := SectionFindKey(FDefaults, KeyLower);
    if K >= 0 then
      FDefaults.Values[K] := Value
    else
    begin
      SetLength(FDefaults.Keys, Length(FDefaults.Keys) + 1);
      SetLength(FDefaults.Values, Length(FDefaults.Values) + 1);
      FDefaults.Keys[High(FDefaults.Keys)] := KeyLower;
      FDefaults.Values[High(FDefaults.Values)] := Value;
    end;
  end
  else
  begin
    K := SectionFindKey(FSections[Idx], KeyLower);
    if K >= 0 then
      FSections[Idx].Values[K] := Value
    else
    begin
      SetLength(FSections[Idx].Keys,
        Length(FSections[Idx].Keys) + 1);
      SetLength(FSections[Idx].Values,
        Length(FSections[Idx].Values) + 1);
      FSections[Idx].Keys[High(FSections[Idx].Keys)] := KeyLower;
      FSections[Idx].Values[High(FSections[Idx].Values)] := Value;
    end;
  end;
end;

function TConfigParser.RemoveOption(const Section,
  Option: string): Boolean;
var
  Idx, K, I: Integer;
  KeyLower: string;
begin
  Result := False;
  Idx := -1;
  if Section = 'DEFAULT' then
    Idx := -1
  else
  begin
    Idx := FindSectionIdx(Section);
    if Idx < 0 then
      raise ENoSectionError.Create(Format(
        'No section: %s', [Sq(Section)]));
  end;
  KeyLower := OptionXform(Option);
  if Idx = -1 then
  begin
    K := SectionFindKey(FDefaults, KeyLower);
    if K < 0 then
      Exit;
    for I := K to Length(FDefaults.Keys) - 2 do
    begin
      FDefaults.Keys[I] := FDefaults.Keys[I + 1];
      FDefaults.Values[I] := FDefaults.Values[I + 1];
    end;
    SetLength(FDefaults.Keys, Length(FDefaults.Keys) - 1);
    SetLength(FDefaults.Values, Length(FDefaults.Values) - 1);
    Result := True;
  end
  else
  begin
    K := SectionFindKey(FSections[Idx], KeyLower);
    if K < 0 then
      Exit;
    for I := K to Length(FSections[Idx].Keys) - 2 do
    begin
      FSections[Idx].Keys[I] := FSections[Idx].Keys[I + 1];
      FSections[Idx].Values[I] := FSections[Idx].Values[I + 1];
    end;
    SetLength(FSections[Idx].Keys,
      Length(FSections[Idx].Keys) - 1);
    SetLength(FSections[Idx].Values,
      Length(FSections[Idx].Values) - 1);
    Result := True;
  end;
end;

procedure TConfigParser.ItemsSection(const Section: string;
  out Keys, Values: TStringArray);
var
  I: Integer;
begin
  Options(Section, Keys);
  Values := nil;
  SetLength(Values, Length(Keys));
  for I := 0 to High(Keys) do
    Values[I] := Get(Section, Keys[I]);
end;

procedure TConfigParser.Defaults(out Keys, Values: TStringArray);
var
  I: Integer;
begin
  SetLength(Keys, Length(FDefaults.Keys));
  SetLength(Values, Length(FDefaults.Values));
  for I := 0 to High(FDefaults.Keys) do
  begin
    Keys[I] := FDefaults.Keys[I];
    Values[I] := FDefaults.Values[I];
  end;
end;

function TConfigParser.WriteToString: string;

  procedure WriteSection(const Name: string;
    const Sec: TConfigSection; var OutStr: string);
  var
    I, J: Integer;
    OutVal: string;
  begin
    OutStr := OutStr + '[' + Name + ']' + #10;
    for I := 0 to High(Sec.Keys) do
    begin
      OutVal := '';
      for J := 1 to Length(Sec.Values[I]) do
      begin
        OutVal := OutVal + Sec.Values[I][J];
        if (Sec.Values[I][J] = #10) and
          (J < Length(Sec.Values[I])) then
          OutVal := OutVal + #9;
      end;
      OutStr := OutStr + Sec.Keys[I] + ' = ' + OutVal + #10;
    end;
    OutStr := OutStr + #10;
  end;

var
  I: Integer;
begin
  Result := '';
  if Length(FDefaults.Keys) > 0 then
    WriteSection('DEFAULT', FDefaults, Result);
  for I := 0 to High(FSections) do
    WriteSection(FSections[I].Name, FSections[I], Result);
end;

end.
