unit lisa_json;

{ lisa_json - Lisa Pascal (Clascal-era) dialect json subset (M9).

  Down-port subset of units/fpc/Json/Json.pas (itself a port of
  CPython Lib/json decoder/encoder semantics): node-pool document
  (recursive records are not expressible in this dialect subset),
  parse/dump core with CPython-style error positions, numbers as
  Double or Int64 (integer tokens that fit), strings held as
  UTF-8 bytes in short strings, ensure_ascii dump escaping, and
  the three dump spacing modes (default separators, compact via
  Indent = -2, pretty via Indent >= 0 spaces). Float formatting
  searches for the shortest digit string that round-trips
  (documented deviation from CPython's correctly-rounded
  shortest representation in rare halfway cases).

  Errors set lisa_JLastError (1 = syntax at lisa_JErrorPos,
  2 = capacity, 3 = trailing data).

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_json (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxNodes = 256;
  lisa_JErrNone = 0;
  lisa_JErrSyntax = 1;
  lisa_JErrCapacity = 2;
  lisa_JErrTrailing = 3;

  lisa_JNull = 0;
  lisa_JBool = 1;
  lisa_JNumber = 2;
  lisa_JInt = 3;
  lisa_JString = 4;
  lisa_JArray = 5;
  lisa_JObject = 6;

type
  lisa_JsonNode = record
    Kind: Integer;
    BoolValue: Boolean;
    NumValue: Double;
    IntValue: Int64;
    StrValue: string[255];
    ChildStart: Integer;
    ChildCount: Integer;
  end;

  lisa_JsonDoc = record
    Nodes: array[0..lisa_MaxNodes - 1] of lisa_JsonNode;
    Keys: array[0..lisa_MaxNodes - 1] of string[255];
    Count: Integer;
  end;

  lisa_IntList = record
    Values: array[0..255] of Integer;
    Count: Integer;
  end;

  lisa_StrList = record
    Items: array[0..63] of string[255];
    Count: Integer;
  end;

var
  lisa_JLastError: Integer;
  lisa_JErrorPos: Integer;

procedure lisa_JsonInit(var D: lisa_JsonDoc);
function lisa_JsonAddNull(var D: lisa_JsonDoc): Integer;
function lisa_JsonAddBool(var D: lisa_JsonDoc; B: Boolean): Integer;
function lisa_JsonAddNumber(var D: lisa_JsonDoc; V: Double): Integer;
function lisa_JsonAddInt(var D: lisa_JsonDoc; V: Int64): Integer;
function lisa_JsonAddString(var D: lisa_JsonDoc; S: string): Integer;
function lisa_JsonAddArray(var D: lisa_JsonDoc;
  var Children: lisa_IntList): Integer;
function lisa_JsonAddObject(var D: lisa_JsonDoc;
  var Children: lisa_IntList; var Keys: lisa_StrList): Integer;
function lisa_JsonParse(var D: lisa_JsonDoc; Text: string;
  var Root: Integer): Boolean;
function lisa_JsonGet(var D: lisa_JsonDoc; ObjIdx: Integer;
  Key: string; var OutIdx: Integer): Boolean;
function lisa_JsonKindOf(var D: lisa_JsonDoc; Idx: Integer): Integer;
function lisa_JsonDump(var D: lisa_JsonDoc; Root: Integer;
  Indent: Integer; EnsureAscii: Boolean;
  var OutStr: string): Boolean;

implementation

procedure lisa_JsonInit(var D: lisa_JsonDoc);
begin
  D.Count := 0;
  lisa_JLastError := lisa_JErrNone;
  lisa_JErrorPos := 0;
end;

function AppendNode(var D: lisa_JsonDoc; Kind: Integer): Integer;
var
  Idx: Integer;
begin
  lisa_JLastError := lisa_JErrNone;
  if D.Count >= lisa_MaxNodes then
  begin
    lisa_JLastError := lisa_JErrCapacity;
    AppendNode := -1;
    Exit;
  end;
  Idx := D.Count;
  D.Nodes[Idx].Kind := Kind;
  D.Nodes[Idx].BoolValue := False;
  D.Nodes[Idx].NumValue := 0.0;
  D.Nodes[Idx].IntValue := 0;
  D.Nodes[Idx].StrValue := '';
  D.Nodes[Idx].ChildStart := -1;
  D.Nodes[Idx].ChildCount := 0;
  Inc(D.Count);
  AppendNode := Idx;
end;

function lisa_JsonAddNull(var D: lisa_JsonDoc): Integer;
begin
  lisa_JsonAddNull := AppendNode(D, lisa_JNull);
end;

function lisa_JsonAddBool(var D: lisa_JsonDoc; B: Boolean): Integer;
var
  Idx: Integer;
begin
  Idx := AppendNode(D, lisa_JBool);
  if Idx >= 0 then
    D.Nodes[Idx].BoolValue := B;
  lisa_JsonAddBool := Idx;
end;

function lisa_JsonAddNumber(var D: lisa_JsonDoc; V: Double): Integer;
var
  Idx: Integer;
begin
  Idx := AppendNode(D, lisa_JNumber);
  if Idx >= 0 then
    D.Nodes[Idx].NumValue := V;
  lisa_JsonAddNumber := Idx;
end;

function lisa_JsonAddInt(var D: lisa_JsonDoc; V: Int64): Integer;
var
  Idx: Integer;
begin
  Idx := AppendNode(D, lisa_JInt);
  if Idx >= 0 then
    D.Nodes[Idx].IntValue := V;
  lisa_JsonAddInt := Idx;
end;

function lisa_JsonAddString(var D: lisa_JsonDoc; S: string): Integer;
var
  Idx: Integer;
begin
  Idx := AppendNode(D, lisa_JString);
  if Idx >= 0 then
    D.Nodes[Idx].StrValue := S;
  lisa_JsonAddString := Idx;
end;

function lisa_JsonAddArray(var D: lisa_JsonDoc;
  var Children: lisa_IntList): Integer;
var
  Idx: Integer;
begin
  Idx := AppendNode(D, lisa_JArray);
  if Idx >= 0 then
  begin
    if Children.Count > 0 then
      D.Nodes[Idx].ChildStart := Children.Values[0]
    else
      D.Nodes[Idx].ChildStart := -1;
    D.Nodes[Idx].ChildCount := Children.Count;
  end;
  lisa_JsonAddArray := Idx;
end;

function lisa_JsonAddObject(var D: lisa_JsonDoc;
  var Children: lisa_IntList; var Keys: lisa_StrList): Integer;
var
  Idx, I: Integer;
begin
  Idx := AppendNode(D, lisa_JObject);
  if Idx >= 0 then
  begin
    if Children.Count > 0 then
      D.Nodes[Idx].ChildStart := Children.Values[0]
    else
      D.Nodes[Idx].ChildStart := -1;
    D.Nodes[Idx].ChildCount := Children.Count;
    for I := 0 to Children.Count - 1 do
      if Children.Values[I] >= 0 then
        D.Keys[Children.Values[I]] := Keys.Items[I];
  end;
  lisa_JsonAddObject := Idx;
end;

function lisa_JsonKindOf(var D: lisa_JsonDoc; Idx: Integer): Integer;
begin
  if (Idx < 0) or (Idx >= D.Count) then
    lisa_JsonKindOf := -1
  else
    lisa_JsonKindOf := D.Nodes[Idx].Kind;
end;

function lisa_JsonGet(var D: lisa_JsonDoc; ObjIdx: Integer;
  Key: string; var OutIdx: Integer): Boolean;
var
  I, Child: Integer;
begin
  lisa_JLastError := lisa_JErrNone;
  lisa_JsonGet := False;
  OutIdx := -1;
  if (ObjIdx < 0) or (ObjIdx >= D.Count) then
    Exit;
  if D.Nodes[ObjIdx].Kind <> lisa_JObject then
    Exit;
  for I := 0 to D.Nodes[ObjIdx].ChildCount - 1 do
  begin
    Child := D.Nodes[ObjIdx].ChildStart + I;
    if (Child >= 0) and (Child < D.Count) and
        (D.Keys[Child] = Key) then
    begin
      OutIdx := Child;
      lisa_JsonGet := True;
      Exit;
    end;
  end;
end;

{ ---- Float formatting (shortest round-trip search) ---- }

function ZerosStr(Count: Integer): string;
var
  S: string;
  I: Integer;
begin
  S := '';
  for I := 1 to Count do
    S := S + '0';
  ZerosStr := S;
end;

function IntToStrHelper(V: LongInt): string;
var
  S: string;
  X: LongInt;
  Neg: Boolean;
begin
  if V = 0 then
  begin
    IntToStrHelper := '0';
    Exit;
  end;
  Neg := V < 0;
  X := V;
  if Neg then
    X := -X;
  S := '';
  while X > 0 do
  begin
    S := Chr(Ord('0') + Integer(X mod 10)) + S;
    X := X div 10;
  end;
  if Neg then
    S := '-' + S;
  IntToStrHelper := S;
end;

procedure SplitStrFloat(const S: string; var Neg: Boolean;
  var Digits: string; var Exp10: Integer);
var
  I, EPos, ESign: Integer;
  Mant: string;
begin
  Neg := False;
  EPos := 0;
  for I := 1 to Length(S) do
    if (S[I] = 'E') or (S[I] = 'e') then
      EPos := I;
  if EPos > 0 then
  begin
    Mant := Copy(S, 1, EPos - 1);
    ESign := 1;
    Exp10 := 0;
    for I := EPos + 1 to Length(S) do
    begin
      if S[I] = '-' then
        ESign := -1
      else if (S[I] >= '0') and (S[I] <= '9') then
        Exp10 := Exp10 * 10 + (Ord(S[I]) - Ord('0'));
    end;
    Exp10 := Exp10 * ESign;
  end
  else
  begin
    Mant := S;
    Exp10 := 0;
  end;
  Digits := '';
  Neg := False;
  for I := 1 to Length(Mant) do
  begin
    if Mant[I] = '-' then
      Neg := True
    else if (Mant[I] >= '0') and (Mant[I] <= '9') then
      Digits := Digits + Mant[I];
  end;
  while (Length(Digits) > 1) and (Digits[1] = '0') do
  begin
    Delete(Digits, 1, 1);
    Dec(Exp10);
  end;
  while (Length(Digits) > 1) and
      (Digits[Length(Digits)] = '0') do
    Delete(Digits, Length(Digits), 1);
end;

function FormatFloatJson(V: Double): string;
var
  S, Digits, FullDigits, Cand, ParsedStr: string;
  Neg: Boolean;
  Exp10, Decpt, K, I: Integer;
  Parsed: Double;
  Code: Integer;
  RawVal: Double;
  Found: Boolean;
begin
  if V = 0.0 then
  begin
    FormatFloatJson := '0.0';
    Exit;
  end;
  Str(V, S);
  SplitStrFloat(S, Neg, FullDigits, Exp10);
  Decpt := Exp10 + 1;
  Digits := FullDigits;
  Found := False;
  K := 1;
  while (K <= Length(FullDigits)) and not Found do
  begin
    Cand := Copy(FullDigits, 1, K);
    ParsedStr := Cand + 'E' + IntToStrHelper(Exp10 - K + 1);
    Code := 0;
    Parsed := 0.0;
    Val(ParsedStr, Parsed, Code);
    if Code = 0 then
    begin
      RawVal := Parsed;
      if Neg then
        RawVal := -RawVal;
      if RawVal = V then
      begin
        Digits := Cand;
        Found := True;
      end;
    end;
    Inc(K);
  end;
  S := '';
  if Neg then
    S := '-';
  if (Decpt >= -3) and (Decpt <= 16) then
  begin
    if Decpt <= 0 then
      S := S + '0.' + ZerosStr(-Decpt) + Digits
    else if Decpt >= Length(Digits) then
      S := S + Digits + ZerosStr(Decpt - Length(Digits)) + '.0'
    else
      S := S + Copy(Digits, 1, Decpt) + '.' +
        Copy(Digits, Decpt + 1, Length(Digits));
  end
  else
  begin
    S := S + Copy(Digits, 1, 1);
    if Length(Digits) > 1 then
      S := S + '.' + Copy(Digits, 2, Length(Digits));
    S := S + 'E';
    if (Decpt - 1) >= 0 then
      S := S + '+'
    else
      S := S + '-';
    I := Decpt - 1;
    if I < 0 then
      I := -I;
    if I < 10 then
      S := S + '0';
    S := S + IntToStrHelper(I);
  end;
  FormatFloatJson := S;
end;

{ ---- Parser ---- }

procedure SkipWs(const Text: string; var Pos: Integer);
begin
  while (Pos <= Length(Text)) and
      ((Text[Pos] = ' ') or (Text[Pos] = #9) or
      (Text[Pos] = #10) or (Text[Pos] = #13)) do
    Inc(Pos);
end;

procedure AppendUtf8(var S: string; CP: LongWord);
begin
  if CP < $80 then
    S := S + Chr(CP)
  else if CP < $800 then
  begin
    S := S + Chr($C0 or (CP shr 6));
    S := S + Chr($80 or (CP and $3F));
  end
  else
  begin
    S := S + Chr($E0 or (CP shr 12));
    S := S + Chr($80 or ((CP shr 6) and $3F));
    S := S + Chr($80 or (CP and $3F));
  end;
end;

function HexVal(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    HexVal := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'f') then
    HexVal := Ord(C) - Ord('a') + 10
  else if (C >= 'A') and (C <= 'F') then
    HexVal := Ord(C) - Ord('A') + 10
  else
    HexVal := -1;
end;

function ParseHex4(const Text: string; var Pos: Integer;
  var Value: LongWord): Boolean;
var
  I, H: Integer;
begin
  Value := 0;
  ParseHex4 := False;
  for I := 1 to 4 do
  begin
    if Pos > Length(Text) then
      Exit;
    H := HexVal(Text[Pos]);
    if H < 0 then
      Exit;
    Value := (Value shl 4) or LongWord(H);
    Inc(Pos);
  end;
  ParseHex4 := True;
end;

function ParseStringRaw(const Text: string; var Pos: Integer;
  var S: string): Boolean;
var
  CP, CP2: LongWord;
begin
  S := '';
  ParseStringRaw := False;
  if (Pos > Length(Text)) or (Text[Pos] <> '"') then
    Exit;
  Inc(Pos);
  while Pos <= Length(Text) do
  begin
    if Text[Pos] = '"' then
    begin
      Inc(Pos);
      ParseStringRaw := True;
      Exit;
    end
    else if Text[Pos] = '\' then
    begin
      Inc(Pos);
      if Pos > Length(Text) then
        Exit;
      case Text[Pos] of
        '"': S := S + '"';
        '\': S := S + '\';
        '/': S := S + '/';
        'b': S := S + #8;
        'f': S := S + #12;
        'n': S := S + #10;
        'r': S := S + #13;
        't': S := S + #9;
        'u':
          begin
            Inc(Pos);
            if not ParseHex4(Text, Pos, CP) then
              Exit;
            if (CP >= $D800) and (CP <= $DBFF) and
                (Pos + 1 <= Length(Text)) and
                (Text[Pos] = '\') and (Text[Pos + 1] = 'u') then
            begin
              Inc(Pos);
              Inc(Pos);
              if ParseHex4(Text, Pos, CP2) and
                  (CP2 >= $DC00) and (CP2 <= $DFFF) then
                CP := $10000 + ((CP - $D800) shl 10) +
                  (CP2 - $DC00)
              else
              begin
                { lone surrogate: CESU-8 (as FPC unit) then apply
                  the second unit separately on next loop pass is
                  complex; emit first unit now }
                AppendUtf8(S, CP);
                { CP2 path: emit second unit if it parsed }
                AppendUtf8(S, CP2);
                CP := $110000;
              end;
            end;
            if CP < $110000 then
              AppendUtf8(S, CP);
          end
          else
            Exit;
      end;
      Inc(Pos);
    end
    else if Ord(Text[Pos]) < 32 then
      Exit
    else
    begin
      S := S + Text[Pos];
      Inc(Pos);
    end;
  end;
end;

function ParseStringValue(var D: lisa_JsonDoc;
  const Text: string; var Pos: Integer): Integer;
var
  S: string;
begin
  if not ParseStringRaw(Text, Pos, S) then
  begin
    lisa_JLastError := lisa_JErrSyntax;
    lisa_JErrorPos := Pos - 1;
    ParseStringValue := -1;
    Exit;
  end;
  ParseStringValue := lisa_JsonAddString(D, S);
end;

function ParseValue(var D: lisa_JsonDoc; const Text: string;
  var Pos: Integer; Depth: Integer): Integer; forward;

function ParseNumberValue(var D: lisa_JsonDoc;
  const Text: string; var Pos: Integer): Integer;
var
  Start, Code: Integer;
  Tok: string;
  V: Double;
  IV: Int64;
  IsIntTok: Boolean;
  DigitsOnly: Boolean;
  J, DigitsLen: Integer;
begin
  Start := Pos;
  if (Pos <= Length(Text)) and (Text[Pos] = '-') then
    Inc(Pos);
  DigitsOnly := True;
  while (Pos <= Length(Text)) and
      ((Text[Pos] >= '0') and (Text[Pos] <= '9')) do
    Inc(Pos);
  if (Pos <= Length(Text)) and (Text[Pos] = '.') then
  begin
    DigitsOnly := False;
    Inc(Pos);
    while (Pos <= Length(Text)) and
        ((Text[Pos] >= '0') and (Text[Pos] <= '9')) do
      Inc(Pos);
  end;
  if (Pos <= Length(Text)) and
      ((Text[Pos] = 'e') or (Text[Pos] = 'E')) then
  begin
    DigitsOnly := False;
    Inc(Pos);
    if (Pos <= Length(Text)) and
        ((Text[Pos] = '+') or (Text[Pos] = '-')) then
      Inc(Pos);
    while (Pos <= Length(Text)) and
        ((Text[Pos] >= '0') and (Text[Pos] <= '9')) do
      Inc(Pos);
  end;
  Tok := Copy(Text, Start, Pos - Start);
  IsIntTok := DigitsOnly;
  Code := 0;
  V := 0.0;
  Val(Tok, V, Code);
  if Code <> 0 then
  begin
    lisa_JLastError := lisa_JErrSyntax;
    lisa_JErrorPos := Start - 1;
    ParseNumberValue := -1;
    Exit;
  end;
  if IsIntTok then
  begin
    IV := 0;
    J := 1;
    if Tok[1] = '-' then
      J := 2;
    while J <= Length(Tok) do
    begin
      IV := IV * 10 + (Ord(Tok[J]) - Ord('0'));
      Inc(J);
    end;
    if Tok[1] = '-' then
      IV := -IV;
    { overflow guard: more than 18 digits falls back to Double }
    DigitsLen := Length(Tok);
    if Tok[1] = '-' then
      Dec(DigitsLen);
    if DigitsLen > 18 then
      IsIntTok := False;
    if IsIntTok then
    begin
      ParseNumberValue := lisa_JsonAddInt(D, IV);
      Exit;
    end;
  end;
  ParseNumberValue := lisa_JsonAddNumber(D, V);
end;

function MatchLiteral(const Text: string; var Pos: Integer;
  const Lit: string): Boolean;
var
  Res: Boolean;
begin
  Res := Copy(Text, Pos, Length(Lit)) = Lit;
  if Res then
    Inc(Pos, Length(Lit));
  MatchLiteral := Res;
end;

function ParseArrayValue(var D: lisa_JsonDoc;
  const Text: string; var Pos: Integer;
  Depth: Integer): Integer;
var
  Children: lisa_IntList;
  Idx: Integer;
begin
  ParseArrayValue := -1;
  Children.Count := 0;
  Inc(Pos);
  SkipWs(Text, Pos);
  if (Pos <= Length(Text)) and (Text[Pos] = ']') then
  begin
    Inc(Pos);
    ParseArrayValue := lisa_JsonAddArray(D, Children);
    Exit;
  end;
  while Pos <= Length(Text) do
  begin
    Idx := ParseValue(D, Text, Pos, Depth + 1);
    if Idx < 0 then
      Exit;
    if Children.Count < 256 then
    begin
      Children.Values[Children.Count] := Idx;
      Inc(Children.Count);
    end;
    SkipWs(Text, Pos);
    if (Pos <= Length(Text)) and (Text[Pos] = ',') then
    begin
      Inc(Pos);
      SkipWs(Text, Pos);
    end
    else if (Pos <= Length(Text)) and (Text[Pos] = ']') then
    begin
      Inc(Pos);
      ParseArrayValue := lisa_JsonAddArray(D, Children);
      Exit;
    end
    else
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
      Exit;
    end;
  end;
  lisa_JLastError := lisa_JErrSyntax;
  lisa_JErrorPos := Pos - 1;
end;

function ParseObjectValue(var D: lisa_JsonDoc;
  const Text: string; var Pos: Integer;
  Depth: Integer): Integer;
var
  Children: lisa_IntList;
  Keys: lisa_StrList;
  Key: string;
  Idx: Integer;
begin
  ParseObjectValue := -1;
  Children.Count := 0;
  Keys.Count := 0;
  Inc(Pos);
  SkipWs(Text, Pos);
  if (Pos <= Length(Text)) and (Text[Pos] = '}') then
  begin
    Inc(Pos);
    ParseObjectValue := lisa_JsonAddObject(D, Children, Keys);
    Exit;
  end;
  while Pos <= Length(Text) do
  begin
    SkipWs(Text, Pos);
    if not ParseStringRaw(Text, Pos, Key) then
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
      Exit;
    end;
    SkipWs(Text, Pos);
    if (Pos > Length(Text)) or (Text[Pos] <> ':') then
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
      Exit;
    end;
    Inc(Pos);
    Idx := ParseValue(D, Text, Pos, Depth + 1);
    if Idx < 0 then
      Exit;
    if Children.Count < 256 then
    begin
      Children.Values[Children.Count] := Idx;
      Inc(Children.Count);
    end;
    if Keys.Count < 64 then
    begin
      Keys.Items[Keys.Count] := Key;
      Inc(Keys.Count);
    end;
    SkipWs(Text, Pos);
    if (Pos <= Length(Text)) and (Text[Pos] = ',') then
      Inc(Pos)
    else if (Pos <= Length(Text)) and (Text[Pos] = '}') then
    begin
      Inc(Pos);
      ParseObjectValue := lisa_JsonAddObject(D, Children, Keys);
      Exit;
    end
    else
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
      Exit;
    end;
  end;
  lisa_JLastError := lisa_JErrSyntax;
  lisa_JErrorPos := Pos - 1;
end;

function ParseValue(var D: lisa_JsonDoc; const Text: string;
  var Pos: Integer; Depth: Integer): Integer;
begin
  ParseValue := -1;
  if Depth > 100 then
  begin
    lisa_JLastError := lisa_JErrSyntax;
    lisa_JErrorPos := Pos - 1;
    Exit;
  end;
  SkipWs(Text, Pos);
  if Pos > Length(Text) then
  begin
    lisa_JLastError := lisa_JErrSyntax;
    lisa_JErrorPos := Pos - 1;
    Exit;
  end;
  if Text[Pos] = 'n' then
  begin
    if MatchLiteral(Text, Pos, 'null') then
      ParseValue := lisa_JsonAddNull(D)
    else
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
    end;
  end
  else if Text[Pos] = 't' then
  begin
    if MatchLiteral(Text, Pos, 'true') then
      ParseValue := lisa_JsonAddBool(D, True)
    else
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
    end;
  end
  else if Text[Pos] = 'f' then
  begin
    if MatchLiteral(Text, Pos, 'false') then
      ParseValue := lisa_JsonAddBool(D, False)
    else
    begin
      lisa_JLastError := lisa_JErrSyntax;
      lisa_JErrorPos := Pos - 1;
    end;
  end
  else if Text[Pos] = '"' then
  begin
    { string: parse raw into temp then add }
    ParseValue := -2;
    { handled below via sentinel pattern }
    ParseValue := ParseStringValue(D, Text, Pos);
  end
  else if Text[Pos] = '[' then
    ParseValue := ParseArrayValue(D, Text, Pos, Depth)
  else if Text[Pos] = '{' then
    ParseValue := ParseObjectValue(D, Text, Pos, Depth)
  else if (Text[Pos] = '-') or
      ((Text[Pos] >= '0') and (Text[Pos] <= '9')) then
    ParseValue := ParseNumberValue(D, Text, Pos)
  else
  begin
    lisa_JLastError := lisa_JErrSyntax;
    lisa_JErrorPos := Pos - 1;
  end;
end;

{ ---- Dump ---- }

function Int64ToStrHelper(V: Int64): string;
var
  S: string;
  Mag: UInt64;
  Neg: Boolean;
begin
  if V = 0 then
  begin
    Int64ToStrHelper := '0';
    Exit;
  end;
  Neg := V < 0;
  if Neg then
    Mag := UInt64(-(V + 1)) + 1
  else
    Mag := UInt64(V);
  S := '';
  while Mag > 0 do
  begin
    S := Chr(Ord('0') + Integer(Mag mod 10)) + S;
    Mag := Mag div 10;
  end;
  if Neg then
    S := '-' + S;
  Int64ToStrHelper := S;
end;

function Hex4Lower(V: LongWord): string;
var
  S: string;
  I: Integer;
  D: LongWord;
begin
  S := '';
  for I := 1 to 4 do
  begin
    D := (V shr ((4 - I) * 4)) and $F;
    if D < 10 then
      S := S + Chr(Ord('0') + Integer(D))
    else
      S := S + Chr(Ord('a') + Integer(D) - 10);
  end;
  Hex4Lower := S;
end;

procedure OutAppend(var OutStr: string; const Piece: string;
  var Ok: Boolean);
begin
  if Length(OutStr) + Length(Piece) > 255 then
  begin
    lisa_JLastError := lisa_JErrCapacity;
    Ok := False;
    Exit;
  end;
  OutStr := OutStr + Piece;
end;

function DecodeUtf8At(const S: string; Pos: Integer;
  var CP: LongWord; var Advance: Integer): Boolean;
var
  B0, B1, B2, B3: Integer;
begin
  CP := 0;
  Advance := 1;
  DecodeUtf8At := False;
  if Pos > Length(S) then
    Exit;
  B0 := Ord(S[Pos]);
  if B0 < $80 then
  begin
    CP := LongWord(B0);
    DecodeUtf8At := True;
    Exit;
  end;
  if (B0 >= $C2) and (B0 <= $DF) and (Pos + 1 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    if (B1 and $C0) <> $80 then
      Exit;
    CP := LongWord((B0 and $1F) shl 6) or LongWord(B1 and $3F);
    Advance := 2;
    DecodeUtf8At := True;
    Exit;
  end;
  if (B0 >= $E0) and (B0 <= $EF) and (Pos + 2 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    B2 := Ord(S[Pos + 2]);
    if ((B1 and $C0) <> $80) or ((B2 and $C0) <> $80) then
      Exit;
    CP := LongWord((B0 and $0F) shl 12) or
      LongWord((B1 and $3F) shl 6) or LongWord(B2 and $3F);
    Advance := 3;
    DecodeUtf8At := True;
    Exit;
  end;
  if (B0 >= $F0) and (B0 <= $F4) and (Pos + 3 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    B2 := Ord(S[Pos + 2]);
    B3 := Ord(S[Pos + 3]);
    if ((B1 and $C0) <> $80) or ((B2 and $C0) <> $80) or
        ((B3 and $C0) <> $80) then
      Exit;
    CP := LongWord((B0 and $07) shl 18) or
      LongWord((B1 and $3F) shl 12) or
      LongWord((B2 and $3F) shl 6) or LongWord(B3 and $3F);
    Advance := 4;
    DecodeUtf8At := True;
    Exit;
  end;
end;

procedure AppendEscapedString(var OutStr: string;
  const S: string; EnsureAscii: Boolean; var Ok: Boolean);
var
  I: Integer;
  B: Integer;
  CP: LongWord;
  Advance: Integer;
  Decoded: Boolean;
begin
  OutAppend(OutStr, '"', Ok);
  I := 1;
  while (I <= Length(S)) and Ok do
  begin
    B := Ord(S[I]);
    if B = 34 then
      OutAppend(OutStr, '\"', Ok)
    else if B = 92 then
      OutAppend(OutStr, '\\', Ok)
    else if B = 8 then
      OutAppend(OutStr, '\b', Ok)
    else if B = 12 then
      OutAppend(OutStr, '\f', Ok)
    else if B = 10 then
      OutAppend(OutStr, '\n', Ok)
    else if B = 13 then
      OutAppend(OutStr, '\r', Ok)
    else if B = 9 then
      OutAppend(OutStr, '\t', Ok)
    else if B < 32 then
      OutAppend(OutStr, '\u' + Hex4Lower(LongWord(B)), Ok)
    else if EnsureAscii and (B >= 128) then
    begin
      Decoded := DecodeUtf8At(S, I, CP, Advance);
      if not Decoded then
      begin
        CP := $FFFD;
        Advance := 1;
      end;
      if CP <= $FFFF then
        OutAppend(OutStr, '\u' + Hex4Lower(CP), Ok)
      else
      begin
        OutAppend(OutStr, '\u' +
          Hex4Lower($D800 + ((CP - $10000) shr 10)), Ok);
        OutAppend(OutStr, '\u' +
          Hex4Lower($DC00 + ((CP - $10000) and $3FF)), Ok);
      end;
      Inc(I, Advance - 1);
    end
    else
      OutAppend(OutStr, Chr(B), Ok);
    Inc(I);
  end;
  OutAppend(OutStr, '"', Ok);
end;

procedure AppendJsonValue(var D: lisa_JsonDoc; Idx: Integer;
  Level: Integer; Indent: Integer; EnsureAscii: Boolean;
  var OutStr: string; var Ok: Boolean);

  function IndentStr(N: Integer): string;
  var
    S: string;
    I: Integer;
  begin
    S := '';
    if Indent > 0 then
      for I := 1 to N * Indent do
        S := S + ' ';
    IndentStr := S;
  end;

var
  I, Child: Integer;
  ItemSep, KeySep: string;
begin
  if (Idx < 0) or (Idx >= D.Count) then
  begin
    lisa_JLastError := lisa_JErrCapacity;
    Ok := False;
    Exit;
  end;
  case D.Nodes[Idx].Kind of
    lisa_JNull: OutAppend(OutStr, 'null', Ok);
    lisa_JBool:
      if D.Nodes[Idx].BoolValue then
        OutAppend(OutStr, 'true', Ok)
      else
        OutAppend(OutStr, 'false', Ok);
    lisa_JInt:
      OutAppend(OutStr, Int64ToStrHelper(D.Nodes[Idx].IntValue), Ok);
    lisa_JNumber:
      OutAppend(OutStr, FormatFloatJson(D.Nodes[Idx].NumValue), Ok);
    lisa_JString:
      AppendEscapedString(OutStr, D.Nodes[Idx].StrValue,
        EnsureAscii, Ok);
    lisa_JArray:
      begin
        if D.Nodes[Idx].ChildCount = 0 then
          OutAppend(OutStr, '[]', Ok)
        else if Indent >= 0 then
        begin
          OutAppend(OutStr, '[' + #10, Ok);
          for I := 0 to D.Nodes[Idx].ChildCount - 1 do
          begin
            if I > 0 then
              OutAppend(OutStr, ',' + #10, Ok);
            Child := D.Nodes[Idx].ChildStart + I;
            OutAppend(OutStr, IndentStr(Level + 1), Ok);
            AppendJsonValue(D, Child, Level + 1, Indent,
              EnsureAscii, OutStr, Ok);
          end;
          OutAppend(OutStr, #10 + IndentStr(Level) + ']', Ok);
        end
        else
        begin
          if Indent = -2 then
            ItemSep := ','
          else
            ItemSep := ', ';
          OutAppend(OutStr, '[', Ok);
          for I := 0 to D.Nodes[Idx].ChildCount - 1 do
          begin
            if I > 0 then
              OutAppend(OutStr, ItemSep, Ok);
            Child := D.Nodes[Idx].ChildStart + I;
            AppendJsonValue(D, Child, Level + 1, Indent,
              EnsureAscii, OutStr, Ok);
          end;
          OutAppend(OutStr, ']', Ok);
        end;
      end;
    lisa_JObject:
      begin
        if D.Nodes[Idx].ChildCount = 0 then
          OutAppend(OutStr, '{}', Ok)
        else if Indent >= 0 then
        begin
          OutAppend(OutStr, '{' + #10, Ok);
          for I := 0 to D.Nodes[Idx].ChildCount - 1 do
          begin
            if I > 0 then
              OutAppend(OutStr, ',' + #10, Ok);
            Child := D.Nodes[Idx].ChildStart + I;
            OutAppend(OutStr, IndentStr(Level + 1), Ok);
            AppendEscapedString(OutStr, D.Keys[Child],
              EnsureAscii, Ok);
            OutAppend(OutStr, ': ', Ok);
            AppendJsonValue(D, Child, Level + 1, Indent,
              EnsureAscii, OutStr, Ok);
          end;
          OutAppend(OutStr, #10 + IndentStr(Level) + '}', Ok);
        end
        else
        begin
          if Indent = -2 then
          begin
            ItemSep := ',';
            KeySep := ':';
          end
          else
          begin
            ItemSep := ', ';
            KeySep := ': ';
          end;
          OutAppend(OutStr, '{', Ok);
          for I := 0 to D.Nodes[Idx].ChildCount - 1 do
          begin
            if I > 0 then
              OutAppend(OutStr, ItemSep, Ok);
            Child := D.Nodes[Idx].ChildStart + I;
            AppendEscapedString(OutStr, D.Keys[Child],
              EnsureAscii, Ok);
            OutAppend(OutStr, KeySep, Ok);
            AppendJsonValue(D, Child, Level + 1, Indent,
              EnsureAscii, OutStr, Ok);
          end;
          OutAppend(OutStr, '}', Ok);
        end;
      end;
  end;
end;

function lisa_JsonDump(var D: lisa_JsonDoc; Root: Integer;
  Indent: Integer; EnsureAscii: Boolean;
  var OutStr: string): Boolean;
var
  Ok: Boolean;
begin
  lisa_JLastError := lisa_JErrNone;
  OutStr := '';
  Ok := True;
  AppendJsonValue(D, Root, 0, Indent, EnsureAscii, OutStr, Ok);
  lisa_JsonDump := Ok;
end;

function lisa_JsonParse(var D: lisa_JsonDoc; Text: string;
  var Root: Integer): Boolean;
var
  Pos: Integer;
begin
  lisa_JsonInit(D);
  Pos := 1;
  Root := ParseValue(D, Text, Pos, 0);
  if Root < 0 then
  begin
    if lisa_JLastError = lisa_JErrNone then
      lisa_JLastError := lisa_JErrSyntax;
    lisa_JsonParse := False;
    Exit;
  end;
  SkipWs(Text, Pos);
  if Pos <= Length(Text) then
  begin
    lisa_JLastError := lisa_JErrTrailing;
    lisa_JErrorPos := Pos - 1;
    lisa_JsonParse := False;
    Exit;
  end;
  lisa_JsonParse := True;
end;

end.
