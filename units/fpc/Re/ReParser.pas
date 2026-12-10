unit ReParser;

{ ReParser - transliteration of CPython Lib/re/_parser.py (3.12 branch,
  SHA 40533a4) for the Re unit. Patterns are decoded from UTF-8 to
  codepoint arrays; strings in patterns/subjects are assumed UTF-8
  (invalid bytes decode as Latin-1 codepoints). Warnings emitted by
  CPython during parsing (nested-set FutureWarnings etc.) are not
  reproduced. Named unicode escapes (backslash-N) are supported only
  for the small built-in name table; other names raise the same
  undefined-character-name error as CPython. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes;

type
  EReError = class(EArgumentException)
  public
    MsgText: string;
    PatternText: string;
    ErrPos: Integer;
    LineNo: Integer;
    ColNo: Integer;
    constructor Create(const AMsg, APattern: string; APos: Integer);
  end;

  TReParseState = class
  public
    Flags: Integer;
    GroupDictNames: TStringArray;
    GroupDictIds: TIntArray;
    WidthLo: array of Int64;
    WidthHi: array of Int64;
    WidthSet: array of Boolean;
    LookbehindGroups: Integer;  { -1 = None }
    GroupRefPosNums: TIntArray;
    GroupRefPosVals: TIntArray;
    constructor Create;
    function GroupsCount: Integer;
    function OpenGroup(const Name: string): Integer;
    procedure CloseGroup(Gid: Integer; Sub: TObject);
    function CheckGroup(Gid: Integer): Boolean;
    function GroupDictGet(const Name: string): Integer;
  end;

  TReSubPattern = class;  { forward }

  TReNode = record
    Op: Integer;
    Code: Integer;
    Hi: Integer;
    Cat: Integer;
    AtCode: Integer;
    Group: Integer;
    AddFlags: Integer;
    DelFlags: Integer;
    Child: TReSubPattern;
    Branches: array of TReSubPattern;
    Items: array of TReNode;
    MinRep: Int64;
    MaxRep: Int64;
    Dir: Integer;
    YesSub: TReSubPattern;
    NoSub: TReSubPattern;
  end;

  TReSubPattern = class
  public
    State: TReParseState;
    Data: array of TReNode;
    constructor Create(AState: TReParseState);
    procedure Append(const Node: TReNode);
    function SliceFrom(StartIdx, Count: Integer): TReSubPattern;
    function GetWidth(out Lo, Hi: Int64): Boolean;
  end;

const
  { flags (values mirror _constants.py) }
  RE_FLAG_TEMPLATE = 1;
  RE_FLAG_IGNORECASE = 2;
  RE_FLAG_LOCALE = 4;
  RE_FLAG_MULTILINE = 8;
  RE_FLAG_DOTALL = 16;
  RE_FLAG_UNICODE = 32;
  RE_FLAG_VERBOSE = 64;
  RE_FLAG_DEBUG = 128;
  RE_FLAG_ASCII = 256;

  TYPE_FLAGS = RE_FLAG_ASCII or RE_FLAG_LOCALE or RE_FLAG_UNICODE;
  GLOBAL_FLAGS = RE_FLAG_DEBUG or RE_FLAG_TEMPLATE;

  MAXREPEAT_CONST = 4294967295;

  { AST opcodes (internal numbering) }
  OP_FAILURE = 0;
  OP_SUCCESS = 1;
  OP_ANY = 2;
  OP_ANY_ALL = 3;
  OP_ASSERT = 4;
  OP_ASSERT_NOT = 5;
  OP_AT = 6;
  OP_BRANCH = 7;
  OP_CATEGORY = 8;
  OP_IN = 9;
  OP_LITERAL = 10;
  OP_NOT_LITERAL = 11;
  OP_NEGATE = 12;
  OP_RANGE = 13;
  OP_GROUPREF = 14;
  OP_GROUPREF_EXISTS = 15;
  OP_SUBPATTERN = 16;
  OP_ATOMIC_GROUP = 17;
  OP_MIN_REPEAT = 18;
  OP_MAX_REPEAT = 19;
  OP_POSSESSIVE_REPEAT = 20;

  AT_BEGINNING = 0;
  AT_BEGINNING_LINE = 1;
  AT_BEGINNING_STRING = 2;
  AT_BOUNDARY = 3;
  AT_NON_BOUNDARY = 4;
  AT_END = 5;
  AT_END_LINE = 6;
  AT_END_STRING = 7;

  CAT_DIGIT = 0;
  CAT_NOT_DIGIT = 1;
  CAT_SPACE = 2;
  CAT_NOT_SPACE = 3;
  CAT_WORD = 4;
  CAT_NOT_WORD = 5;
  CAT_LINEBREAK = 6;
  CAT_NOT_LINEBREAK = 7;

function ReDecodeUTF8(const S: string): TIntArray;
function ReEncodeCP(CP: Integer): string;
function ReEncodeCPs(const CPs: array of Integer; StartIdx, Count: Integer): string;
function ReParsePattern(const Pattern: string; Flags: Integer;
  out State: TReParseState): TReSubPattern;
procedure ReFixFlags(Flags: Integer; var ResultFlags: Integer);

implementation

uses
  ReTables;

const
  WIDTH_CAP = Int64(4000000000000000000);
  MAXWIDTH_CONST = Int64(4000000000000000000);

type
  TTokenizer = class
  public
    PatternStr: string;
    CPs: TIntArray;
    FIndex: Integer;      { start index of current token }
    FNextCP: Integer;
    FNextCp2: Integer;
    FNextEsc: Boolean;
    FHasNext: Boolean;
    FTokLen: Integer;
    constructor Create(const APattern: string);
    procedure Advance;
    function AtEnd: Boolean;
    function Tell: Integer;
    function PeekCP: Integer;
    function GetToken(out CP: Integer; out IsEsc: Boolean;
      out CP2: Integer): Boolean;
    function MatchCP(CP: Integer): Boolean;
    function GetWhile(Count: Integer; Kind: Integer): TIntArray;
    function GetUntilCP(TerminatorCP: Integer;
      const Name: string): TIntArray;
    procedure SeekTo(Idx: Integer);
    function ErrorHere(const Msg: string; Offset: Integer): EReError;
    procedure CheckGroupName(const NameCPs: array of Integer;
      const NameStr: string; Offset: Integer);
  end;

{ ---- error ---- }

constructor EReError.Create(const AMsg, APattern: string; APos: Integer);
var
  CPs: TIntArray;
  J, L: Integer;
  MsgExt: string;
begin
  MsgText := AMsg;
  PatternText := APattern;
  ErrPos := APos;
  LineNo := 0;
  ColNo := 0;
  MsgExt := AMsg;
  if (APattern <> '') and (APos >= 0) then
  begin
    MsgExt := Format('%s at position %d', [AMsg, APos]);
    LineNo := 1;
    ColNo := APos + 1;
    CPs := ReDecodeUTF8(APattern);
    L := APos;
    if L > Length(CPs) then
      L := Length(CPs);
    for J := 0 to L - 1 do
      if CPs[J] = 10 then
      begin
        Inc(LineNo);
        ColNo := APos - J;
      end;
    if Pos(#10, APattern) > 0 then
      MsgExt := Format('%s (line %d, column %d)',
        [MsgExt, LineNo, ColNo]);
  end;
  inherited Create(MsgExt);
end;

{ ---- UTF-8 codec ---- }

function ReDecodeUTF8(const S: string): TIntArray;
var
  I, B, CP, Extra, J: Integer;
  Valid: Boolean;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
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
      if I + Extra > Length(S) then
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
    SetLength(Result, Length(Result) + 1);
    if Valid then
    begin
      Result[High(Result)] := CP;
      Inc(I, Extra + 1);
    end
    else
    begin
      Result[High(Result)] := B;
      Inc(I);
    end;
  end;
end;

function ReEncodeCP(CP: Integer): string;
begin
  if CP < 0 then
    CP := 0;
  if CP < $80 then
  begin
    SetLength(Result, 1);
    Result[1] := AnsiChar(CP);
  end
  else if CP < $800 then
  begin
    SetLength(Result, 2);
    Result[1] := AnsiChar($C0 or (CP shr 6));
    Result[2] := AnsiChar($80 or (CP and $3F));
  end
  else if CP < $10000 then
  begin
    SetLength(Result, 3);
    Result[1] := AnsiChar($E0 or (CP shr 12));
    Result[2] := AnsiChar($80 or ((CP shr 6) and $3F));
    Result[3] := AnsiChar($80 or (CP and $3F));
  end
  else
  begin
    SetLength(Result, 4);
    Result[1] := AnsiChar($F0 or (CP shr 18));
    Result[2] := AnsiChar($80 or ((CP shr 12) and $3F));
    Result[3] := AnsiChar($80 or ((CP shr 6) and $3F));
    Result[4] := AnsiChar($80 or (CP and $3F));
  end;
end;

function ReEncodeCPs(const CPs: array of Integer;
  StartIdx, Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := StartIdx to StartIdx + Count - 1 do
    if (I >= 0) and (I <= High(CPs)) then
      Result := Result + ReEncodeCP(CPs[I]);
end;

{ ---- parse state ---- }

constructor TReParseState.Create;
begin
  inherited Create;
  Flags := 0;
  GroupDictNames := nil;
  GroupDictIds := nil;
  SetLength(WidthLo, 1);
  SetLength(WidthHi, 1);
  SetLength(WidthSet, 1);
  WidthLo[0] := 0;
  WidthHi[0] := 0;
  WidthSet[0] := True;
  LookbehindGroups := -1;
  GroupRefPosNums := nil;
  GroupRefPosVals := nil;
end;

function TReParseState.GroupsCount: Integer;
begin
  Result := Length(WidthLo);
end;

function TReParseState.GroupDictGet(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GroupDictNames) do
    if GroupDictNames[I] = Name then
    begin
      Result := GroupDictIds[I];
      Exit;
    end;
end;

function TReParseState.OpenGroup(const Name: string): Integer;
var
  Ogid: Integer;
begin
  Result := GroupsCount;
  SetLength(WidthLo, Length(WidthLo) + 1);
  SetLength(WidthHi, Length(WidthHi) + 1);
  SetLength(WidthSet, Length(WidthSet) + 1);
  WidthSet[High(WidthSet)] := False;
  if GroupsCount > 2147483647 then
    raise EReError.Create('too many groups', '', -1);
  if Name <> '' then
  begin
    Ogid := GroupDictGet(Name);
    if Ogid >= 0 then
      raise EReError.CreateFmt(
        'redefinition of group name ''%s'' as group %d; was group %d',
        [Name, Result, Ogid], '', -1);
    SetLength(GroupDictNames, Length(GroupDictNames) + 1);
    GroupDictNames[High(GroupDictNames)] := Name;
    SetLength(GroupDictIds, Length(GroupDictIds) + 1);
    GroupDictIds[High(GroupDictIds)] := Result;
  end;
end;

procedure TReParseState.CloseGroup(Gid: Integer; Sub: TObject);
var
  Lo, Hi: Int64;
begin
  TReSubPattern(Sub).GetWidth(Lo, Hi);
  WidthLo[Gid] := Lo;
  WidthHi[Gid] := Hi;
  WidthSet[Gid] := True;
end;

function TReParseState.CheckGroup(Gid: Integer): Boolean;
begin
  Result := (Gid >= 0) and (Gid < GroupsCount) and WidthSet[Gid];
end;

{ ---- subpattern ---- }

constructor TReSubPattern.Create(AState: TReParseState);
begin
  inherited Create;
  State := AState;
  Data := nil;
end;

procedure TReSubPattern.Append(const Node: TReNode);
begin
  SetLength(Data, Length(Data) + 1);
  Data[High(Data)] := Node;
end;

function TReSubPattern.SliceFrom(StartIdx, Count: Integer): TReSubPattern;
var
  I: Integer;
begin
  Result := TReSubPattern.Create(State);
  for I := StartIdx to StartIdx + Count - 1 do
    Result.Append(Data[I]);
end;

function SatAdd(A, B: Int64): Int64;
begin
  if (A >= WIDTH_CAP) or (B >= WIDTH_CAP) then
    Exit(WIDTH_CAP);
  Result := A + B;
  if Result > WIDTH_CAP then
    Result := WIDTH_CAP;
  if Result < 0 then
    Result := WIDTH_CAP;
end;

function SatMul(A, B: Int64): Int64;
begin
  if (A = 0) or (B = 0) then
    Exit(0);
  if (A >= WIDTH_CAP) or (B >= WIDTH_CAP) then
    Exit(WIDTH_CAP);
  if A > WIDTH_CAP div B then
    Exit(WIDTH_CAP);
  Result := A * B;
end;

function TReSubPattern.GetWidth(out Lo, Hi: Int64): Boolean;
var
  I, J: Integer;
  Node: TReNode;
  ILo, IHi, BLo, BHi: Int64;
  FirstBranch: Boolean;
begin
  Result := True;
  Lo := 0;
  Hi := 0;
  for I := 0 to High(Data) do
  begin
    Node := Data[I];
    case Node.Op of
      OP_BRANCH:
        begin
          ILo := MAXWIDTH_CONST;
          IHi := 0;
          FirstBranch := True;
          for J := 0 to High(Node.Branches) do
          begin
            Node.Branches[J].GetWidth(BLo, BHi);
            if FirstBranch or (BLo < ILo) then
              ILo := BLo;
            if FirstBranch or (BHi > IHi) then
              IHi := BHi;
            FirstBranch := False;
          end;
          if FirstBranch then
          begin
            ILo := 0;
            IHi := 0;
          end;
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_ATOMIC_GROUP:
        begin
          Node.Child.GetWidth(ILo, IHi);
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_SUBPATTERN:
        begin
          Node.Child.GetWidth(ILo, IHi);
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_MIN_REPEAT, OP_MAX_REPEAT, OP_POSSESSIVE_REPEAT:
        begin
          Node.Child.GetWidth(ILo, IHi);
          Lo := SatAdd(Lo, SatMul(ILo, Node.MinRep));
          if (Node.MaxRep >= MAXREPEAT_CONST) and (IHi > 0) then
            Hi := WIDTH_CAP
          else
            Hi := SatAdd(Hi, SatMul(IHi, Node.MaxRep));
        end;
      OP_ANY, OP_ANY_ALL, OP_LITERAL, OP_NOT_LITERAL, OP_IN, OP_CATEGORY:
        begin
          Lo := SatAdd(Lo, 1);
          Hi := SatAdd(Hi, 1);
        end;
      OP_GROUPREF:
        begin
          if Node.Group <= High(State.WidthLo) then
          begin
            Lo := SatAdd(Lo, State.WidthLo[Node.Group]);
            Hi := SatAdd(Hi, State.WidthHi[Node.Group]);
          end;
        end;
      OP_GROUPREF_EXISTS:
        begin
          Node.YesSub.GetWidth(ILo, IHi);
          if Assigned(Node.NoSub) then
          begin
            Node.NoSub.GetWidth(BLo, BHi);
            if BLo < ILo then
              ILo := BLo;
            if BHi > IHi then
              IHi := BHi;
          end
          else
            ILo := 0;
          Lo := SatAdd(Lo, ILo);
          Hi := SatAdd(Hi, IHi);
        end;
      OP_SUCCESS:
        Break;
    end;
  end;
end;

{ ---- tokenizer ---- }

constructor TTokenizer.Create(const APattern: string);
begin
  inherited Create;
  PatternStr := APattern;
  CPs := ReDecodeUTF8(APattern);
  FIndex := 0;
  Advance;
end;

procedure TTokenizer.Advance;
var
  CP: Integer;
begin
  FHasNext := False;
  FNextEsc := False;
  FNextCP := -1;
  FNextCp2 := -1;
  FTokLen := 0;
  if FIndex >= Length(CPs) then
    Exit;
  CP := CPs[FIndex];
  if CP = 92 then
  begin
    if FIndex + 1 >= Length(CPs) then
      raise EReError.Create('bad escape (end of pattern)', PatternStr,
        Length(CPs) - 1);
    FNextCP := 92;
    FNextCp2 := CPs[FIndex + 1];
    FNextEsc := True;
    FTokLen := 2;
  end
  else
  begin
    FNextCP := CP;
    FTokLen := 1;
  end;
  FHasNext := True;
end;

function TTokenizer.AtEnd: Boolean;
begin
  Result := not FHasNext;
end;

function TTokenizer.Tell: Integer;
begin
  if FHasNext then
    Result := FIndex
  else
    Result := Length(CPs);
end;

function TTokenizer.PeekCP: Integer;
begin
  if FHasNext then
    Result := FNextCP
  else
    Result := -1;
end;

function TTokenizer.GetToken(out CP: Integer; out IsEsc: Boolean;
  out CP2: Integer): Boolean;
begin
  Result := FHasNext;
  if not Result then
  begin
    CP := -1;
    IsEsc := False;
    CP2 := -1;
    Exit;
  end;
  CP := FNextCP;
  IsEsc := FNextEsc;
  CP2 := FNextCp2;
  Inc(FIndex, FTokLen);
  Advance;
end;

function TTokenizer.MatchCP(CP: Integer): Boolean;
begin
  Result := FHasNext and not FNextEsc and (FNextCP = CP);
  if Result then
  begin
    Inc(FIndex);
    Advance;
  end;
end;

function CharInKind(CP: Integer; Kind: Integer): Boolean;
begin
  { Kind: 0 hex, 1 octal, 2 decimal }
  case Kind of
    0: Result := (CP in [48..57]) or (CP in [65..70]) or (CP in [97..102]);
    1: Result := CP in [48..55];
  else
    Result := CP in [48..57];
  end;
end;

function TTokenizer.GetWhile(Count: Integer; Kind: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 1 to Count do
  begin
    if FHasNext and not FNextEsc and CharInKind(FNextCP, Kind) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := FNextCP;
      Inc(FIndex);
      Advance;
    end
    else
      Break;
  end;
end;

function TTokenizer.GetUntilCP(TerminatorCP: Integer;
  const Name: string): TIntArray;
var
  CP, CP2, TotalChars: Integer;
  IsEsc: Boolean;
begin
  Result := nil;
  TotalChars := 0;
  while True do
  begin
    if not GetToken(CP, IsEsc, CP2) then
    begin
      if Length(Result) = 0 then
        raise ErrorHere('missing ' + Name, 0);
      raise ErrorHere(Format('missing %s, unterminated name',
        [ReEncodeCP(TerminatorCP)]), TotalChars);
    end;
    if not IsEsc and (CP = TerminatorCP) then
    begin
      if TotalChars = 0 then
        raise ErrorHere('missing ' + Name, 1);
      Break;
    end;
    if IsEsc then
    begin
      SetLength(Result, Length(Result) + 2);
      Result[High(Result) - 1] := CP;
      Result[High(Result)] := CP2;
      Inc(TotalChars, 2);
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := CP;
      Inc(TotalChars);
    end;
  end;
end;

procedure TTokenizer.SeekTo(Idx: Integer);
begin
  FIndex := Idx;
  Advance;
end;

function TTokenizer.ErrorHere(const Msg: string; Offset: Integer): EReError;
begin
  Result := EReError.Create(Msg, PatternStr, Tell - Offset);
end;

function InFlatRanges(const Flat: array of Integer; CP: Integer): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(Flat) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < Flat[Mid * 2] then
      Hi := Mid - 1
    else if CP > Flat[Mid * 2 + 1] then
      Lo := Mid + 1
    else
      Exit(True);
  end;
  Result := False;
end;

function ReIsAlphaCP(CP: Integer): Boolean;
begin
  Result := InFlatRanges(RE_WORD_RANGES, CP) and
    not InFlatRanges(RE_DIGIT_RANGES, CP);
end;

function ReIsWordCP(CP: Integer): Boolean;
begin
  Result := InFlatRanges(RE_WORD_RANGES, CP);
end;

function RePythonRepr(const S: string): string;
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

procedure TTokenizer.CheckGroupName(const NameCPs: array of Integer;
  const NameStr: string; Offset: Integer);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(NameCPs) > 0;
  if Ok then
    Ok := (NameCPs[0] = Ord('_')) or ReIsAlphaCP(NameCPs[0]);
  if Ok then
    for I := 1 to High(NameCPs) do
      if not ((NameCPs[I] = Ord('_')) or ReIsWordCP(NameCPs[I])) then
      begin
        Ok := False;
        Break;
      end;
  if not Ok then
    raise ErrorHere(
      Format('bad character in group name %s', [RePythonRepr(NameStr)]),
      Length(NameCPs) + Offset);
end;

{ ---- escapes ---- }

function NewNode(Op: Integer): TReNode;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Op := Op;
  Result.Group := 0;
  Result.Dir := 0;
end;

function CategoryNode(Cat: Integer): TReNode;
begin
  Result := NewNode(OP_CATEGORY);
  Result.Cat := Cat;
end;

function LiteralNode(CP: Integer): TReNode;
begin
  Result := NewNode(OP_LITERAL);
  Result.Code := CP;
end;

function InNodeWithCategory(Cat: Integer): TReNode;
begin
  Result := NewNode(OP_IN);
  SetLength(Result.Items, 1);
  Result.Items[0] := CategoryNode(Cat);
end;

function EscapeDisplay(CP1, CP2: Integer): string;
begin
  Result := ReEncodeCP(CP1) + ReEncodeCP(CP2);
end;

function DigitsToInt(const CPs: array of Integer; Base: Integer): Integer;
var
  I, V: Integer;
begin
  Result := 0;
  for I := 0 to High(CPs) do
  begin
    if CPs[I] in [48..57] then
      V := CPs[I] - 48
    else if CPs[I] in [65..70] then
      V := CPs[I] - 65 + 10
    else
      V := CPs[I] - 97 + 10;
    Result := Result * Base + V;
  end;
end;

function ClassEscape(Tok: TTokenizer; EscCP2: Integer;
  out Node: TReNode): Boolean;
var
  CPs: TIntArray;
  EscStr, DigStr: string;
  C, V: Integer;
  I: Integer;
begin
  Result := True;
  Node := NewNode(OP_LITERAL);
  case EscCP2 of
    Ord('a'): begin Node.Code := 7; Exit; end;
    Ord('b'): begin Node.Code := 8; Exit; end;
    Ord('f'): begin Node.Code := 12; Exit; end;
    Ord('n'): begin Node.Code := 10; Exit; end;
    Ord('r'): begin Node.Code := 13; Exit; end;
    Ord('t'): begin Node.Code := 9; Exit; end;
    Ord('v'): begin Node.Code := 11; Exit; end;
    Ord('\'): begin Node.Code := 92; Exit; end;
    Ord('d'): begin Node := InNodeWithCategory(CAT_DIGIT); Exit; end;
    Ord('D'): begin Node := InNodeWithCategory(CAT_NOT_DIGIT); Exit; end;
    Ord('s'): begin Node := InNodeWithCategory(CAT_SPACE); Exit; end;
    Ord('S'): begin Node := InNodeWithCategory(CAT_NOT_SPACE); Exit; end;
    Ord('w'): begin Node := InNodeWithCategory(CAT_WORD); Exit; end;
    Ord('W'): begin Node := InNodeWithCategory(CAT_NOT_WORD); Exit; end;
  end;
  C := EscCP2;
  EscStr := '\' + ReEncodeCP(C);
  if C = Ord('x') then
  begin
    CPs := Tok.GetWhile(2, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 2 then
      raise Tok.ErrorHere(
        Format('incomplete escape %s', [EscStr]), 2 + Length(CPs));
    Node.Code := DigitsToInt(CPs, 16);
    Exit;
  end
  else if C = Ord('u') then
  begin
    CPs := Tok.GetWhile(4, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 4 then
      raise Tok.ErrorHere(
        Format('incomplete escape %s', [EscStr]), 2 + Length(CPs));
    Node.Code := DigitsToInt(CPs, 16);
    Exit;
  end
  else if C = Ord('U') then
  begin
    CPs := Tok.GetWhile(8, 0);
    for I := 0 to High(CPs) do
      EscStr := EscStr + ReEncodeCP(CPs[I]);
    if Length(CPs) <> 8 then
      raise Tok.ErrorHere(
        Format('incomplete escape %s', [EscStr]), 2 + Length(CPs));
    V := DigitsToInt(CPs, 16);
    if V > $10FFFF then
      raise Tok.ErrorHere(
        Format('bad escape %s', [EscStr]), 2 + Length(CPs));
    Node.Code := V;
    Exit;
  end
  else if C = Ord('N') then
  begin
    if not Tok.MatchCP(Ord('{')) then
      raise Tok.ErrorHere('missing {', 0);
    CPs := Tok.GetUntilCP(Ord('}'), 'character name');
    DigStr := ReEncodeCPs(CPs, 0, Length(CPs));
    V := ReLookupUnicodeName(DigStr);
    if V < 0 then
      raise Tok.ErrorHere(
        Format('undefined character name %s', [RePythonRepr(DigStr)]),
        Length(CPs) + 4);
    Node.Code := V;
    Exit;
  end
  else if C in [48..55] then
  begin
    CPs := Tok.GetWhile(2, 1);
    EscStr := EscStr + ReEncodeCPs(CPs, 0, Length(CPs));
    V := C - 48;
    for I := 0 to High(CPs) do
      V := V * 8 + (CPs[I] - 48);
    if V > $FF then
      raise Tok.ErrorHere(
        Format('octal escape value %s outside of range 0-0o377', [EscStr]),
        1 + Length(CPs));
    Node.Code := V;
    Exit;
  end;
  if (C >= Ord('a')) and (C <= Ord('z')) then
    raise Tok.ErrorHere(
      Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  if (C >= Ord('A')) and (C <= Ord('Z')) then
    raise Tok.ErrorHere(
      Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  if C in [48..57] then
    raise Tok.ErrorHere(
      Format('bad escape %s', [EscapeDisplay(92, C)]), 2);
  Node.Code := C;
end;

function ReLookupUnicodeName(const Name: string): Integer;
var
  I: Integer;
  V: Integer;
begin
  Result := -1;
  for I := 0 to High(RE_UNICODE_NAMES) do
  begin
    { entries are 'NAME=CP' }
  end;
  I := 0;
  while I <= High(RE_UNICODE_NAMES) do
  begin
    V := StrToIntDef(Copy(RE_UNICODE_NAMES[I],
      Pos('=', RE_UNICODE_NAMES[I]) + 1, Length(RE_UNICODE_NAMES[I])), -1);
    if Copy(RE_UNICODE_NAMES[I], 1, Pos('=', RE_UNICODE_NAMES[I]) - 1) = Name then
    begin
      Result := V;
      Exit;
    end;
    Inc(I);
  end;
end;
