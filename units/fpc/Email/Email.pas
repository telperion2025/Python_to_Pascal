
unit Email;

{ Email - Pascal port of Python's email package
  (subset, policy.default semantics).

  Ported from CPython 3.12 Lib/email/ documented
  behaviour: header parsing with RFC 2047 encoded-word
  decoding, address header parsing (display names,
  quoted strings, comments), IMF-fixdate parsing/
  formatting, Content-Type parameter parsing,
  multipart splitting, base64/quoted-printable
  content-transfer decoding, get_content() text
  decoding by charset, and EmailMessage-style building
  (set_content with base64 for non-ASCII, RFC 2047
  subject encoding, address formatting) with
  CPython-shaped serialization (LF line endings,
  78-column folding).

  Documented gaps:
  - Header defects (invalid addresses/dates) are not
    collected like CPython's policy defects; malformed
    values are parsed leniently instead.
  - RFC 2231 continuations collapse per CPython's
    MimeParameters algorithm (section sort, duplicate
    and gap handling, charset from the first extended
    segment) with one divergence: an extended first
    segment without charset''lang'' quotes followed by
    further segments is kept (CPython's defect path
    drops it). Group
    addresses (flattened to their members), and
    nested message/rfc822 parts (treated as opaque
    text) are not fully modeled.
  - Date parsing covers RFC 2822 forms (named zones,
    obsolete 2-digit years, comments stripped);
    exotic folding in dates is approximated.
  - Header folding on output is a simple greedy
    space fold at 78 columns.
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json;

type
  EEmailError = class(Exception);
  EEmailValueError = class(EEmailError);

  TEmailAddress = record
    DisplayName: string;
    Username: string;
    Domain: string;
  end;

  TEmailAddressArray = array of TEmailAddress;

  TEmailDateTime = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
    TzOffsetMinutes: Integer; { minutes east of UTC }
    HasTz: Boolean;
  end;

  THeaderEntry = record
    Name: string;
    Value: string; { unfolded raw value }
  end;

  TEmailMessage = class;

  TEmailMessageArray = array of TEmailMessage;

  TEmailMessage = class
  private
    FHeaders: array of THeaderEntry;
    FPayload: string; { raw body (latin-1 byte view) }
    FParts: array of TEmailMessage;
    FPartsParsed: Boolean;
    function FindHeaderIndex(const Name: string): Integer;
    procedure EnsureParts;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddHeader(const Name, Value: string);
    procedure SetHeader(const Name, Value: string);
    function GetHeaderRaw(const Name: string;
      out Value: string): Boolean;
    function HasHeader(const Name: string): Boolean;
    function HeaderCount: Integer;
    function HeaderNameAt(I: Integer): string;
    function HeaderValueAt(I: Integer): string;
    function GetSubject: string;
    procedure SetSubject(const Text: string);
    function GetAddresses(
      const Name: string): TEmailAddressArray;
    procedure SetAddresses(const Name: string;
      const Addrs: TEmailAddressArray);
    function GetMessageID: string;
    function GetDate(out DT: TEmailDateTime): Boolean;
    procedure SetDateHeader(DT: TEmailDateTime);
    function GetContentType: string;
    function GetContentDisposition: string;
    function GetParam(const PName: string;
      out Value: string): Boolean;
    function GetFilename: string;
    function IsMultipart: Boolean;
    function Parts: TEmailMessageArray;
    function Walk: TEmailMessageArray;
    function GetPayloadRaw: string;
    function GetContentText: string;
    function GetContentBytes: TByteArray;
    procedure SetContentText(const Text: string);
    function AsString: string;
    property Payload: string
      read FPayload write FPayload;
  end;

function ParseEmail(const Raw: string): TEmailMessage;
function ParseEmailBytes(const Raw: TByteArray): TEmailMessage;
function DecodeEncodedWords(const S: string): string;
function EncodeSubjectHeader(const Text: string): string;
function ParseAddressList(
  const S: string): TEmailAddressArray;
function FormatAddress(const A: TEmailAddress): string;
function ParseEmailDate(const S: string;
  out DT: TEmailDateTime): Boolean;
function FormatEmailDate(const DT: TEmailDateTime): string;
function EmailDateToUnix(DT: TEmailDateTime): Int64;
function QuopriDecode(const B: TByteArray): TByteArray;
function QuopriEncode(const B: TByteArray): string;

implementation

uses
  Codecs, StringX;

{ ---- small helpers ---- }

function StrBytesE(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrE(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function LowerAsciiE(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function TrimSpaces(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] in [' ', #9]) do
    Inc(A);
  while (B >= A) and (S[B] in [' ', #9, #13]) do
    Dec(B);
  if B < A then
    Result := ''
  else
    Result := Copy(S, A, B - A + 1);
end;

function SplitLinesE(const S: string): TStringArray;
var
  I, Start: Integer;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = #10 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
      Inc(I);
      Start := I;
    end
    else if S[I] = #13 then
    begin
      Inc(I);
    end
    else
    begin
      Cur := Cur + S[I];
      Inc(I);
    end;
  end;
  if Cur <> '' then
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur;
  end;
end;

function JoinLinesE(const Lines: TStringArray;
  const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Lines[I];
  end;
end;

{ ---- RFC 2047 encoded-words ---- }

function HexValE(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'f') then
    Result := Ord(C) - Ord('a') + 10
  else if (C >= 'A') and (C <= 'F') then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := -1;
end;

function QDecodeBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '_' then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := 32;
      Inc(I);
    end
    else if (S[I] = '=') and (I + 2 <= Length(S)) and
      (HexValE(S[I + 1]) >= 0) and
      (HexValE(S[I + 2]) >= 0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] :=
        Byte(HexValE(S[I + 1]) * 16 + HexValE(S[I + 2]));
      Inc(I, 3);
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(S[I]);
      Inc(I);
    end;
  end;
end;

function BDecodeBytesE(const S: string): TByteArray;
begin
  Result := CodecDecodeToBytes(StrBytesE(S), 'base64',
    'strict');
end;

function DecodeEncodedWords(const S: string): string;
var
  I, WordStart: Integer;
  Charset, Enc, Text, Decoded: string;
  Raw: TByteArray;
  PrevWasWord: Boolean;
  SpaceRun: string;
  Ch: Char;
begin
  Result := '';
  I := 1;
  PrevWasWord := False;
  SpaceRun := '';
  while I <= Length(S) do
  begin
    if (Copy(S, I, 2) = '=?') then
    begin
      { try parse encoded word }
      WordStart := I;
      Inc(I, 2);
      Charset := '';
      while (I <= Length(S)) and (S[I] <> '?') do
      begin
        Charset := Charset + S[I];
        Inc(I);
      end;
      if (I <= Length(S)) and (I + 2 <= Length(S)) and
        ((S[I + 1] = 'B') or (S[I + 1] = 'b') or
        (S[I + 1] = 'Q') or (S[I + 1] = 'q')) and
        (S[I + 2] = '?') then
      begin
        Enc := S[I + 1];
        Inc(I, 3);
        Text := '';
        while (I < Length(S)) and
          not ((S[I] = '?') and (S[I + 1] = '=')) do
        begin
          Text := Text + S[I];
          Inc(I);
        end;
        if (I < Length(S)) and (S[I] = '?') then
        begin
          Inc(I, 2);
          if (Enc = 'Q') or (Enc = 'q') then
            Raw := QDecodeBytes(Text)
          else
            Raw := BDecodeBytesE(Text);
          try
            Decoded := CodecDecodeBytes(Raw,
              Charset, 'replace');
          except
            Decoded := BytesToStrE(Raw);
          end;
          if not PrevWasWord then
            Result := Result + SpaceRun;
          Result := Result + Decoded;
          SpaceRun := '';
          PrevWasWord := True;
          Continue;
        end;
      end;
      { not a valid encoded word: emit literally }
      Result := Result + SpaceRun + '=?';
      SpaceRun := '';
      PrevWasWord := False;
      I := WordStart + 2;
      Continue;
    end;
    Ch := S[I];
    if (Ch = ' ') or (Ch = #9) then
    begin
      SpaceRun := SpaceRun + Ch;
      Inc(I);
      Continue;
    end;
    Result := Result + SpaceRun + Ch;
    SpaceRun := '';
    PrevWasWord := False;
    Inc(I);
  end;
  Result := Result + SpaceRun;
end;

function QEncodeBytes(const B: TByteArray): string;
const
  H: string = '0123456789ABCDEF';
var
  I, V: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
  begin
    V := B[I];
    if V = 32 then
      Result := Result + '_'
    else if ((V >= 33) and (V <= 126)) and
      (V <> 61) and (V <> 63) and (V <> 95) then
      Result := Result + Chr(V)
    else
      Result := Result + '=' + H[(V shr 4) + 1] +
        H[(V and 15) + 1];
  end;
end;

function EncodeSubjectHeader(const Text: string): string;
var
  I: Integer;
  AllAscii: Boolean;
begin
  AllAscii := True;
  for I := 1 to Length(Text) do
    if Byte(Text[I]) >= 128 then
      AllAscii := False;
  if AllAscii then
    Exit(Text);
  Result := '=?utf-8?q?' +
    QEncodeBytes(StrBytesE(Text)) + '?=';
end;

{ ---- address parsing ---- }

function StripComments(const S: string;
  out Clean: string): Boolean;
var
  I, Depth: Integer;
  InQuote: Boolean;
begin
  Result := True;
  Clean := '';
  Depth := 0;
  InQuote := False;
  I := 1;
  while I <= Length(S) do
  begin
    if InQuote then
    begin
      Clean := Clean + S[I];
      if S[I] = '\' then
      begin
        if I < Length(S) then
        begin
          Clean := Clean + S[I + 1];
          Inc(I);
        end;
      end
      else if S[I] = '"' then
        InQuote := False;
      Inc(I);
      Continue;
    end;
    if S[I] = '"' then
    begin
      InQuote := True;
      Clean := Clean + S[I];
    end
    else if S[I] = '(' then
      Inc(Depth)
    else if S[I] = ')' then
    begin
      if Depth > 0 then
        Dec(Depth);
    end
    else if Depth = 0 then
      Clean := Clean + S[I];
    Inc(I);
  end;
end;

function SplitAddressList(const S: string): TStringArray;
var
  I, Depth: Integer;
  InQuote: Boolean;
  Cur: string;
begin
  Result := nil;
  Cur := '';
  Depth := 0;
  InQuote := False;
  I := 1;
  while I <= Length(S) do
  begin
    if InQuote then
    begin
      Cur := Cur + S[I];
      if S[I] = '\' then
      begin
        if I < Length(S) then
        begin
          Cur := Cur + S[I + 1];
          Inc(I);
        end;
      end
      else if S[I] = '"' then
        InQuote := False;
      Inc(I);
      Continue;
    end;
    if S[I] = '"' then
    begin
      InQuote := True;
      Cur := Cur + S[I];
    end
    else if S[I] = '(' then
    begin
      Inc(Depth);
      Cur := Cur + S[I];
    end
    else if S[I] = ')' then
    begin
      if Depth > 0 then
        Dec(Depth);
      Cur := Cur + S[I];
    end
    else if (S[I] = ',') and (Depth = 0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else if (S[I] = ':') and (Depth = 0) then
    begin
      { group syntax: drop group display, keep members;
        the ':' separates group name from member list;
        treat colon as separator producing a part boundary
        handled by caller flattening: simply skip it }
      Cur := Cur;
    end
    else if (S[I] = ';') and (Depth = 0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + S[I];
    Inc(I);
  end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Cur;
end;

function UnquoteDisplay(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '\' then
    begin
      if I < Length(S) then
      begin
        Result := Result + S[I + 1];
        Inc(I, 2);
        Continue;
      end;
    end;
    if S[I] <> '"' then
      Result := Result + S[I];
    Inc(I);
  end;
end;

function ParseOneAddress(const RawPart: string;
  out Addr: TEmailAddress): Boolean;
var
  S, Clean, Before, Inside, After: string;
  LT, GT, AtPos, ColonPos, J: Integer;
  Disp: string;
begin
  Result := False;
  Addr.DisplayName := '';
  Addr.Username := '';
  Addr.Domain := '';
  StripComments(RawPart, Clean);
  S := TrimSpaces(Clean);
  if S = '' then
    Exit;
  { group: 'name: members' -> handled by caller splitting;
    here take text after last ':' outside quotes as the
    address part when '<' follows }
  LT := Pos('<', S);
  GT := Pos('>', S);
  if (LT > 0) and (GT > LT) then
  begin
    Disp := TrimSpaces(Copy(S, 1, LT - 1));
    { group prefix: drop everything up to last ':' }
    ColonPos := 0;
    for J := 1 to Length(Disp) do
      if Disp[J] = ':' then
        ColonPos := J;
    if ColonPos > 0 then
      Disp := TrimSpaces(Copy(Disp, ColonPos + 1,
        Length(Disp) - ColonPos));
    Inside := TrimSpaces(Copy(S, LT + 1, GT - LT - 1));
    Disp := DecodeEncodedWords(UnquoteDisplay(Disp));
    Addr.DisplayName := Disp;
    AtPos := Pos('@', Inside);
    if AtPos > 0 then
    begin
      Addr.Username := Copy(Inside, 1, AtPos - 1);
      Addr.Domain := Copy(Inside, AtPos + 1,
        Length(Inside) - AtPos);
    end
    else
      Addr.Username := Inside;
    Exit(True);
  end;
  { bare addr-spec possibly with display via route? plain }
  Before := S;
  After := '';
  AtPos := Pos('@', Before);
  if AtPos > 0 then
  begin
    Addr.Username := TrimSpaces(Copy(Before, 1, AtPos - 1));
    Addr.Domain := TrimSpaces(Copy(Before, AtPos + 1,
      Length(Before) - AtPos));
    Addr.Username := UnquoteDisplay(TrimSpaces(Addr.Username));
    Exit(True);
  end;
  { single atom: treat as username }
  Addr.Username := UnquoteDisplay(
    DecodeEncodedWords(TrimSpaces(S)));
  Result := True;
end;

function ParseAddressList(
  const S: string): TEmailAddressArray;
var
  Parts: TStringArray;
  I: Integer;
  A: TEmailAddress;
begin
  Result := nil;
  Parts := SplitAddressList(S);
  for I := 0 to High(Parts) do
    if ParseOneAddress(Parts[I], A) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := A;
    end;
end;

function NeedsQuoting(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S = '';
  for I := 1 to Length(S) do
    if not (((S[I] >= 'a') and (S[I] <= 'z')) or
      ((S[I] >= 'A') and (S[I] <= 'Z')) or
      ((S[I] >= '0') and (S[I] <= '9')) or
      (S[I] in [' ', '.', '-', '_', '+', ''''])) then
      Exit(True);
end;

function FormatAddress(const A: TEmailAddress): string;
var
  Disp, Q: string;
  I: Integer;
  AllAscii: Boolean;
begin
  Disp := A.DisplayName;
  AllAscii := True;
  for I := 1 to Length(Disp) do
    if Byte(Disp[I]) >= 128 then
      AllAscii := False;
  if Disp <> '' then
  begin
    if not AllAscii then
      Disp := EncodeSubjectHeader(Disp)
    else if NeedsQuoting(Disp) then
    begin
      Q := '';
      for I := 1 to Length(Disp) do
      begin
        if (Disp[I] = '"') or (Disp[I] = '\') then
          Q := Q + '\';
        Q := Q + Disp[I];
      end;
      Disp := '"' + Q + '"';
    end;
    Result := Disp + ' <' + A.Username + '@' +
      A.Domain + '>';
  end
  else
    Result := A.Username + '@' + A.Domain;
end;

{ ---- dates ---- }

function MonthNumber(const S: string): Integer;
var
  M: string;
begin
  M := LowerAsciiE(S);
  if M = 'jan' then Result := 1
  else if M = 'feb' then Result := 2
  else if M = 'mar' then Result := 3
  else if M = 'apr' then Result := 4
  else if M = 'may' then Result := 5
  else if M = 'jun' then Result := 6
  else if M = 'jul' then Result := 7
  else if M = 'aug' then Result := 8
  else if M = 'sep' then Result := 9
  else if M = 'oct' then Result := 10
  else if M = 'nov' then Result := 11
  else if M = 'dec' then Result := 12
  else Result := 0;
end;

function MonthName(M: Integer): string;
begin
  case M of
    1: Result := 'Jan'; 2: Result := 'Feb';
    3: Result := 'Mar'; 4: Result := 'Apr';
    5: Result := 'May'; 6: Result := 'Jun';
    7: Result := 'Jul'; 8: Result := 'Aug';
    9: Result := 'Sep'; 10: Result := 'Oct';
    11: Result := 'Nov'; 12: Result := 'Dec';
  else
    Result := 'Jan';
  end;
end;

function DayNameOf(Y, M, D: Integer): string;
var
  ZellerH: Integer;
  Months: array[1..12] of Integer;
  Names: array[0..6] of string;
  MM, YY: Integer;
begin
  Months[1] := 1; Months[2] := 4; Months[3] := 4;
  Months[4] := 0; Months[5] := 2; Months[6] := 5;
  Months[7] := 0; Months[8] := 3; Months[9] := 6;
  Months[10] := 1; Months[11] := 4; Months[12] := 6;
  Names[0] := 'Sat'; Names[1] := 'Sun';
  Names[2] := 'Mon'; Names[3] := 'Tue';
  Names[4] := 'Wed'; Names[5] := 'Thu';
  Names[6] := 'Fri';
  MM := M;
  YY := Y;
  if MM <= 2 then
  begin
    Inc(MM, 12);
    Dec(YY);
  end;
  ZellerH := (D + (26 * (MM + 1)) div 10 + YY +
    YY div 4 - YY div 100 + YY div 400) mod 7;
  Result := Names[ZellerH];
end;

function ParseIntToken(const S: string;
  out V: Integer): Boolean;
var
  I, Sign: Integer;
begin
  Result := False;
  V := 0;
  Sign := 1;
  I := 1;
  if (I <= Length(S)) and (S[I] = '-') then
  begin
    Sign := -1;
    Inc(I);
  end
  else if (I <= Length(S)) and (S[I] = '+') then
    Inc(I);
  if I > Length(S) then
    Exit;
  while I <= Length(S) do
  begin
    if not (S[I] in ['0'..'9']) then
      Exit;
    V := V * 10 + (Ord(S[I]) - Ord('0'));
    Inc(I);
  end;
  V := V * Sign;
  Result := True;
end;

function ZoneOffsetMinutes(const Zone: string): Integer;
var
  Z, Rest: string;
  Sign, H, M: Integer;
begin
  Z := UpperCase(Zone);
  Result := 0;
  if Z = 'UT' then Exit(0);
  if Z = 'GMT' then Exit(0);
  if Z = 'EST' then Exit(-5 * 60);
  if Z = 'EDT' then Exit(-4 * 60);
  if Z = 'CST' then Exit(-6 * 60);
  if Z = 'CDT' then Exit(-5 * 60);
  if Z = 'MST' then Exit(-7 * 60);
  if Z = 'MDT' then Exit(-6 * 60);
  if Z = 'PST' then Exit(-8 * 60);
  if Z = 'PDT' then Exit(-7 * 60);
  if (Length(Z) = 1) and (Z[1] >= 'A') and
    (Z[1] <= 'Z') then
    Exit(0); { military zones: CPython treats as -0000 }
  if (Length(Z) >= 3) and (Z[1] in ['+', '-']) then
  begin
    Rest := Copy(Z, 2, Length(Z) - 1);
    if Length(Rest) >= 2 then
    begin
      if not ParseIntToken(Copy(Rest, 1, 2), H) then
        Exit(0);
      M := 0;
      if Length(Rest) >= 4 then
        ParseIntToken(Copy(Rest, 3, 2), M);
      if Z[1] = '+' then
        Sign := 1
      else
        Sign := -1;
      Exit(Sign * (H * 60 + M));
    end;
  end;
  Result := 0;
end;

function IsDowName(const S: string): Boolean;
var
  L: string;
begin
  L := LowerAsciiE(S);
  Result := (L = 'mon') or (L = 'tue') or (L = 'wed') or
    (L = 'thu') or (L = 'fri') or (L = 'sat') or
    (L = 'sun');
end;

function ParseEmailDate(const S: string;
  out DT: TEmailDateTime): Boolean;
var
  Clean, Tok: string;
  I, TCount, DayV, YearV, HourV, MinV, SecV, Mon: Integer;
  P1, P2, D0: Integer;
  Parts: TStringArray;
  InTok: Boolean;
  Cur: string;
  TimePart: string;
begin
  Result := False;
  FillChar(DT, SizeOf(DT), 0);
  StripComments(S, Clean);
  { tokenize on whitespace and commas }
  Parts := nil;
  Cur := '';
  InTok := False;
  for I := 1 to Length(Clean) + 1 do
  begin
    if (I > Length(Clean)) or
      (Clean[I] in [' ', #9, ',']) then
    begin
      if InTok then
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := Cur;
        Cur := '';
        InTok := False;
      end;
    end
    else
    begin
      InTok := True;
      Cur := Cur + Clean[I];
    end;
  end;
  TCount := Length(Parts);
  if TCount < 5 then
    Exit;
  D0 := 0;
  { optional day-of-week name }
  if IsDowName(Parts[0]) then
    D0 := 1;
  if D0 + 4 > TCount - 1 then
    Exit;
  if not ParseIntToken(Parts[D0], DayV) then
    Exit;
  Mon := MonthNumber(Parts[D0 + 1]);
  if Mon = 0 then
    Exit;
  if not ParseIntToken(Parts[D0 + 2], YearV) then
    Exit;
  if YearV < 100 then
  begin
    if YearV <= 68 then
      Inc(YearV, 2000)
    else
      Inc(YearV, 1900);
  end;
  TimePart := Parts[D0 + 3];
  DT.Year := YearV;
  DT.Month := Mon;
  DT.Day := DayV;
  HourV := 0;
  MinV := 0;
  SecV := 0;
  Tok := TimePart;
  P1 := Pos(':', Tok);
  if P1 < 1 then
    Exit;
  if not ParseIntToken(Copy(Tok, 1, P1 - 1), HourV) then
    Exit;
  P2 := Pos(':', Copy(Tok, P1 + 1, Length(Tok) - P1));
  if P2 > 0 then
  begin
    Inc(P2, P1);
    if not ParseIntToken(
      Copy(Tok, P1 + 1, P2 - P1 - 1), MinV) then
      Exit;
    if not ParseIntToken(
      Copy(Tok, P2 + 1, Length(Tok) - P2), SecV) then
      Exit;
  end
  else
  begin
    if not ParseIntToken(
      Copy(Tok, P1 + 1, Length(Tok) - P1), MinV) then
      Exit;
  end;
  DT.Hour := HourV;
  DT.Minute := MinV;
  DT.Second := SecV;
  if D0 + 4 < TCount then
  begin
    DT.HasTz := True;
    DT.TzOffsetMinutes :=
      ZoneOffsetMinutes(Parts[D0 + 4]);
  end
  else
    DT.HasTz := False;
  Result := True;
end;

function Pad2(V: Integer): string;
begin
  if V < 10 then
    Result := '0' + IntToStr(V)
  else
    Result := IntToStr(V);
end;

function FormatEmailDate(const DT: TEmailDateTime): string;
var
  SignChar: string;
  TZ: Integer;
  HH, MM: Integer;
begin
  TZ := DT.TzOffsetMinutes;
  if TZ < 0 then
  begin
    SignChar := '-';
    TZ := -TZ;
  end
  else
    SignChar := '+';
  HH := TZ div 60;
  MM := TZ mod 60;
  Result := DayNameOf(DT.Year, DT.Month, DT.Day) +
    ', ' + Pad2(DT.Day) + ' ' + MonthName(DT.Month) +
    ' ' + IntToStr(DT.Year) + ' ' +
    Pad2(DT.Hour) + ':' + Pad2(DT.Minute) + ':' +
    Pad2(DT.Second) + ' ' + SignChar + Pad2(HH) +
    Pad2(MM);
end;

function DaysFromCivil(Y, M, D: Integer): Int64;
var
  Era, Yoe, Doy, Doe, Mp: Int64;
  YY: Int64;
begin
  YY := Y;
  if M <= 2 then
    Dec(YY);
  Era := YY div 400;
  if (YY < 0) and ((YY mod 400) <> 0) then
    Dec(Era);
  Yoe := YY - Era * 400;
  if M > 2 then
    Mp := M - 3
  else
    Mp := M + 9;
  Doy := (153 * Mp + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Result := Era * 146097 + Doe - 719468;
end;

function EmailDateToUnix(DT: TEmailDateTime): Int64;
begin
  Result := DaysFromCivil(DT.Year, DT.Month, DT.Day) *
    86400 + Int64(DT.Hour) * 3600 +
    Int64(DT.Minute) * 60 + DT.Second -
    Int64(DT.TzOffsetMinutes) * 60;
end;

{ ---- quoted-printable ---- }

function QuopriDecode(const B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  I := 0;
  while I <= High(B) do
  begin
    if (B[I] = 61) and (I + 2 <= High(B)) then
    begin
      if (B[I + 1] = 13) and (B[I + 2] = 10) then
      begin
        Inc(I, 3);
        Continue;
      end;
      if (B[I + 1] = 10) then
      begin
        Inc(I, 2);
        Continue;
      end;
      if (HexValE(Chr(B[I + 1])) >= 0) and
        (HexValE(Chr(B[I + 2])) >= 0) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Byte(
          HexValE(Chr(B[I + 1])) * 16 +
          HexValE(Chr(B[I + 2])));
        Inc(I, 3);
        Continue;
      end;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := B[I];
    Inc(I);
  end;
end;

function QuopriEncode(const B: TByteArray): string;
const
  H: string = '0123456789ABCDEF';
var
  I, V, Col: Integer;
begin
  Result := '';
  Col := 0;
  for I := 0 to High(B) do
  begin
    V := B[I];
    if (V = 61) or (V < 32) or (V > 126) then
    begin
      if Col >= 74 then
      begin
        Result := Result + '=' + #10;
        Col := 0;
      end;
      Result := Result + '=' + H[(V shr 4) + 1] +
        H[(V and 15) + 1];
      Inc(Col, 3);
    end
    else
    begin
      if V = 10 then
      begin
        Result := Result + #10;
        Col := 0;
      end
      else
      begin
        if Col >= 75 then
        begin
          Result := Result + '=' + #10;
          Col := 0;
        end;
        Result := Result + Chr(V);
        Inc(Col);
      end;
    end;
  end;
end;

{ ---- message ---- }

constructor TEmailMessage.Create;
begin
  inherited Create;
  FHeaders := nil;
  FPayload := '';
  FParts := nil;
  FPartsParsed := False;
end;

destructor TEmailMessage.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FParts) do
    FParts[I].Free;
  inherited Destroy;
end;

function TEmailMessage.FindHeaderIndex(
  const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FHeaders) do
    if LowerAsciiE(FHeaders[I].Name) =
      LowerAsciiE(Name) then
      Exit(I);
end;

procedure TEmailMessage.AddHeader(const Name,
  Value: string);
begin
  SetLength(FHeaders, Length(FHeaders) + 1);
  FHeaders[High(FHeaders)].Name := Name;
  FHeaders[High(FHeaders)].Value := Value;
end;

procedure TEmailMessage.SetHeader(const Name,
  Value: string);
var
  I: Integer;
begin
  I := FindHeaderIndex(Name);
  if I >= 0 then
    FHeaders[I].Value := Value
  else
    AddHeader(Name, Value);
end;

function TEmailMessage.GetHeaderRaw(const Name: string;
  out Value: string): Boolean;
var
  I: Integer;
begin
  I := FindHeaderIndex(Name);
  Result := I >= 0;
  if Result then
    Value := FHeaders[I].Value
  else
    Value := '';
end;

function TEmailMessage.HasHeader(const Name: string): Boolean;
begin
  Result := FindHeaderIndex(Name) >= 0;
end;

function TEmailMessage.HeaderCount: Integer;
begin
  Result := Length(FHeaders);
end;

function TEmailMessage.HeaderNameAt(I: Integer): string;
begin
  Result := FHeaders[I].Name;
end;

function TEmailMessage.HeaderValueAt(I: Integer): string;
begin
  Result := FHeaders[I].Value;
end;

function TEmailMessage.GetSubject: string;
var
  V: string;
begin
  if GetHeaderRaw('Subject', V) then
    Result := DecodeEncodedWords(V)
  else
    Result := '';
end;

procedure TEmailMessage.SetSubject(const Text: string);
begin
  SetHeader('Subject', EncodeSubjectHeader(Text));
end;

function TEmailMessage.GetAddresses(
  const Name: string): TEmailAddressArray;
var
  V: string;
begin
  if GetHeaderRaw(Name, V) then
    Result := ParseAddressList(V)
  else
    Result := nil;
end;

procedure TEmailMessage.SetAddresses(const Name: string;
  const Addrs: TEmailAddressArray);
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to High(Addrs) do
  begin
    if I > 0 then
      S := S + ', ';
    S := S + FormatAddress(Addrs[I]);
  end;
  SetHeader(Name, S);
end;

function TEmailMessage.GetMessageID: string;
var
  V, Clean: string;
  LT, GT: Integer;
begin
  if not GetHeaderRaw('Message-ID', V) then
    Exit('');
  StripComments(V, Clean);
  Clean := TrimSpaces(Clean);
  LT := Pos('<', Clean);
  GT := Pos('>', Clean);
  if (LT > 0) and (GT > LT) then
    Result := '<' + TrimSpaces(
      Copy(Clean, LT + 1, GT - LT - 1)) + '>'
  else
    Result := Clean;
end;

function TEmailMessage.GetDate(
  out DT: TEmailDateTime): Boolean;
var
  V: string;
begin
  Result := False;
  if GetHeaderRaw('Date', V) then
    Result := ParseEmailDate(V, DT);
end;

procedure TEmailMessage.SetDateHeader(DT: TEmailDateTime);
begin
  SetHeader('Date', FormatEmailDate(DT));
end;

function PercentDecodeBytesE(const S: string): TByteArray;
var
  J: Integer;
begin
  Result := nil;
  J := 1;
  while J <= Length(S) do
  begin
    if (S[J] = '%') and (J + 2 <= Length(S)) and
      (HexValE(S[J + 1]) >= 0) and
      (HexValE(S[J + 2]) >= 0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(
        HexValE(S[J + 1]) * 16 + HexValE(S[J + 2]));
      Inc(J, 3);
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(S[J]);
      Inc(J);
    end;
  end;
end;

function DecodeCharsetBytesE(const B: TByteArray;
  const Charset: string): string;
begin
  try
    Result := CodecDecodeBytes(B, Charset, 'replace');
  except
    try
      Result := CodecDecodeBytes(B, 'utf-8', 'replace');
    except
      Result := BytesToStrE(B);
    end;
  end;
end;

function Strip2231Charset(const V: string;
  out Eff, Charset: string): Boolean;
var
  P1, P2: Integer;
begin
  Result := False;
  Eff := V;
  Charset := '';
  P1 := Pos('''', V);
  if P1 < 1 then
    Exit;
  P2 := Pos('''', Copy(V, P1 + 1, Length(V) - P1));
  if P2 < 1 then
    Exit;
  Inc(P2, P1);
  Charset := Copy(V, 1, P1 - 1);
  Eff := Copy(V, P2 + 1, Length(V) - P2);
  Result := True;
end;

function ParamFromRawValue(const RawHeader: string;
  const PName: string; out Value: string): Boolean;
type
  TSeg = record
    SectionNum: Integer;
    Extended: Boolean;
    Val: string;
  end;
  TSegArray = array of TSeg;
var
  Segs: TSegArray;
  Chunks: TStringArray;
  Rest: string;
  CI, I, J, K, Semi, EqPos, StarPos, SecNum, Idx: Integer;
  Chunk, Key, ValRaw, LowerKey, BasePart, RestK, Target: string;
  InQuote: Boolean;
  Cur: string;
  AllDigits: Boolean;
  IsExt, Matches: Boolean;
  TmpSeg: TSeg;
  Charset, Eff, SegText, CharsetDummy: string;
  RawBytes: TByteArray;
  Expected: Integer;

  function Unq(const V: string): string;
  begin
    if (Length(V) >= 2) and (V[1] = '"') and
      (V[Length(V)] = '"') then
      Result := UnquoteDisplay(Copy(V, 2, Length(V) - 2))
    else
      Result := V;
  end;

begin
  Result := False;
  Value := '';
  Segs := nil;
  Chunks := nil;
  Target := LowerAsciiE(PName);
  { find first ';' outside quotes }
  Semi := 0;
  InQuote := False;
  I := 1;
  while I <= Length(RawHeader) do
  begin
    if InQuote then
    begin
      if RawHeader[I] = '\' then
        Inc(I);
      if (I <= Length(RawHeader)) and
        (RawHeader[I] = '"') then
        InQuote := False;
    end
    else if RawHeader[I] = '"' then
      InQuote := True
    else if RawHeader[I] = ';' then
    begin
      Semi := I;
      Break;
    end;
    Inc(I);
  end;
  if Semi < 1 then
    Exit;
  Rest := Copy(RawHeader, Semi + 1, Length(RawHeader) - Semi);
  { split on ';' outside quotes }
  Cur := '';
  InQuote := False;
  I := 1;
  while I <= Length(Rest) do
  begin
    if InQuote then
    begin
      Cur := Cur + Rest[I];
      if Rest[I] = '\' then
      begin
        if I < Length(Rest) then
        begin
          Cur := Cur + Rest[I + 1];
          Inc(I);
        end;
      end
      else if Rest[I] = '"' then
        InQuote := False;
      Inc(I);
      Continue;
    end;
    if Rest[I] = '"' then
    begin
      InQuote := True;
      Cur := Cur + Rest[I];
    end
    else if Rest[I] = ';' then
    begin
      SetLength(Chunks, Length(Chunks) + 1);
      Chunks[High(Chunks)] := Cur;
      Cur := '';
    end
    else
      Cur := Cur + Rest[I];
    Inc(I);
  end;
  SetLength(Chunks, Length(Chunks) + 1);
  Chunks[High(Chunks)] := Cur;

  for CI := 0 to High(Chunks) do
  begin
    Chunk := TrimSpaces(Chunks[CI]);
    if Chunk = '' then
      Continue;
    EqPos := Pos('=', Chunk);
    if EqPos > 0 then
    begin
      Key := TrimSpaces(Copy(Chunk, 1, EqPos - 1));
      ValRaw := TrimSpaces(Copy(Chunk, EqPos + 1,
        Length(Chunk) - EqPos));
    end
    else
    begin
      Key := Chunk;
      ValRaw := '';
    end;
    LowerKey := LowerAsciiE(Key);
    StarPos := Pos('*', LowerKey);
    Matches := False;
    SecNum := 0;
    IsExt := False;
    if StarPos < 1 then
    begin
      if LowerKey = Target then
        Matches := True;
    end
    else
    begin
      BasePart := Copy(LowerKey, 1, StarPos - 1);
      RestK := Copy(LowerKey, StarPos + 1,
        Length(LowerKey) - StarPos);
      if RestK = '' then
      begin
        if BasePart = Target then
        begin
          Matches := True;
          IsExt := True;
          SecNum := 0;
        end;
      end
      else
      begin
        AllDigits := True;
        for K := 1 to Length(RestK) do
          if (RestK[K] < '0') or (RestK[K] > '9') then
            AllDigits := False;
        if AllDigits and (BasePart = Target) then
        begin
          Matches := True;
          SecNum := 0;
          for K := 1 to Length(RestK) do
            SecNum := SecNum * 10 +
              (Ord(RestK[K]) - Ord('0'));
        end
        else if (Length(RestK) >= 2) and
          (RestK[Length(RestK)] = '*') then
        begin
          AllDigits := True;
          for K := 1 to Length(RestK) - 1 do
            if (RestK[K] < '0') or (RestK[K] > '9') then
              AllDigits := False;
          if AllDigits and (BasePart = Target) then
          begin
            Matches := True;
            IsExt := True;
            SecNum := 0;
            for K := 1 to Length(RestK) - 1 do
              SecNum := SecNum * 10 +
                (Ord(RestK[K]) - Ord('0'));
          end;
        end;
      end;
    end;
    if Matches then
    begin
      SetLength(Segs, Length(Segs) + 1);
      Idx := High(Segs);
      Segs[Idx].SectionNum := SecNum;
      Segs[Idx].Extended := IsExt;
      Segs[Idx].Val := Unq(ValRaw);
    end;
  end;
  if Length(Segs) < 1 then
    Exit;

  { stable sort by section number }
  for I := 1 to High(Segs) do
  begin
    TmpSeg := Segs[I];
    J := I - 1;
    while (J >= 0) and
      (Segs[J].SectionNum > TmpSeg.SectionNum) do
    begin
      Segs[J + 1] := Segs[J];
      Dec(J);
    end;
    Segs[J + 1] := TmpSeg;
  end;

  { charset from first segment when extended with pattern }
  Charset := 'utf-8';
  if Segs[0].Extended then
  begin
    if Strip2231Charset(Segs[0].Val, Eff, Charset) then
    begin
      if Charset = '' then
        Charset := 'utf-8';
    end
    else
      Charset := 'utf-8';
  end;

  { duplicate plain/single at section 0: first wins only }
  if (not Segs[0].Extended) and (Length(Segs) > 1) and
    (Segs[1].SectionNum = 0) then
    SetLength(Segs, 1);

  Result := True;
  Expected := 0;
  for I := 0 to High(Segs) do
  begin
    if Segs[I].SectionNum <> Expected then
    begin
      if not Segs[I].Extended then
        Continue;
    end;
    Inc(Expected);
    if Segs[I].Extended then
    begin
      Eff := Segs[I].Val;
      if Segs[I].SectionNum = 0 then
        Strip2231Charset(Segs[I].Val, Eff, CharsetDummy);
      RawBytes := PercentDecodeBytesE(Eff);
      SegText := DecodeCharsetBytesE(RawBytes, Charset);
      Value := Value + SegText;
    end
    else
      Value := Value + Segs[I].Val;
  end;
end;

function TEmailMessage.GetParam(const PName: string;
  out Value: string): Boolean;
var
  CT: string;
begin
  Result := False;
  Value := '';
  if not GetHeaderRaw('Content-Type', CT) then
    Exit;
  Result := ParamFromRawValue(CT, PName, Value);
  if not Result then
    Value := '';
end;


function TEmailMessage.GetContentType: string;
var
  CT, Main: string;
  I: Integer;
begin
  if not GetHeaderRaw('Content-Type', CT) then
    Exit('text/plain');
  I := Pos(';', CT);
  if I > 0 then
    Main := Copy(CT, 1, I - 1)
  else
    Main := CT;
  Main := LowerAsciiE(TrimSpaces(Main));
  if (Pos('/', Main) < 1) or (Main = '') then
    Exit('text/plain');
  Result := Main;
end;

function TEmailMessage.GetContentDisposition: string;
var
  CD: string;
  I: Integer;
begin
  if not GetHeaderRaw('Content-Disposition', CD) then
    Exit('');
  I := Pos(';', CD);
  if I > 0 then
    CD := Copy(CD, 1, I - 1);
  Result := LowerAsciiE(TrimSpaces(CD));
end;

function TEmailMessage.GetFilename: string;
var
  CD, FN: string;
begin
  Result := '';
  if GetHeaderRaw('Content-Disposition', CD) then
    if ParamFromRawValue(CD, 'filename', FN) then
      Exit(FN);
  if GetParam('name', FN) then
    Result := FN;
end;

function TEmailMessage.IsMultipart: Boolean;
var
  CT: string;
begin
  CT := GetContentType;
  Result := Copy(CT, 1, 10) = 'multipart/';
end;

procedure TEmailMessage.EnsureParts;
var
  Boundary, Body: string;
  Lines: TStringArray;
  I: Integer;
  Cur: TStringArray;
  Part: TEmailMessage;
  InPart: Boolean;

  procedure FlushPart;
  begin
    if InPart then
    begin
      Part := ParseEmail(JoinLinesE(Cur, #10));
      SetLength(FParts, Length(FParts) + 1);
      FParts[High(FParts)] := Part;
      Cur := nil;
      InPart := False;
    end;
  end;

var
  Marker, Line: string;
begin
  if FPartsParsed then
    Exit;
  FPartsParsed := True;
  FParts := nil;
  if not IsMultipart then
    Exit;
  if not GetParam('boundary', Boundary) then
    Exit;
  Body := FPayload;
  Lines := SplitLinesE(Body);
  Marker := '--' + Boundary;
  Cur := nil;
  InPart := False;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    if (Line = Marker) or (Line = Marker + '--') then
    begin
      FlushPart;
      if Line = Marker + '--' then
        Break;
      InPart := True;
      Cur := nil;
      Continue;
    end;
    if InPart then
    begin
      SetLength(Cur, Length(Cur) + 1);
      Cur[High(Cur)] := Line;
    end;
  end;
  FlushPart;
end;

function TEmailMessage.Parts: TEmailMessageArray;
begin
  EnsureParts;
  Result := FParts;
end;

function TEmailMessage.Walk: TEmailMessageArray;
var
  I, J: Integer;
  Sub: TEmailMessageArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Self;
  EnsureParts;
  for I := 0 to High(FParts) do
  begin
    Sub := FParts[I].Walk;
    for J := 0 to High(Sub) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Sub[J];
    end;
  end;
end;

function TEmailMessage.GetPayloadRaw: string;
begin
  Result := FPayload;
end;

function B64ValE(C: Char): Integer;
const
  Alpha: string =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
var
  I: Integer;
begin
  for I := 1 to Length(Alpha) do
    if Alpha[I] = C then
      Exit(I - 1);
  Result := -1;
end;

function LenientB64Decode(const B: TByteArray): TByteArray;
var
  Clean: TByteArray;
  I, V, Acc, AccBits: Integer;
begin
  Result := nil;
  Clean := nil;
  for I := 0 to High(B) do
    if (B64ValE(Chr(B[I])) >= 0) or (B[I] = 61) then
    begin
      SetLength(Clean, Length(Clean) + 1);
      Clean[High(Clean)] := B[I];
    end;
  Acc := 0;
  AccBits := 0;
  for I := 0 to High(Clean) do
  begin
    if Clean[I] = 61 then
      Break;
    V := B64ValE(Chr(Clean[I]));
    Acc := (Acc shl 6) or V;
    Inc(AccBits, 6);
    if AccBits >= 8 then
    begin
      Dec(AccBits, 8);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] :=
        Byte((Acc shr AccBits) and $FF);
      Acc := Acc and ((1 shl AccBits) - 1);
    end;
  end;
end;

function TEmailMessage.GetContentBytes: TByteArray;
var
  CTE, Charset: string;
  Raw: TByteArray;
begin
  Raw := StrBytesE(FPayload);
  if GetHeaderRaw('Content-Transfer-Encoding', CTE) then
    CTE := LowerAsciiE(TrimSpaces(CTE))
  else
    CTE := '';
  if CTE = 'base64' then
  begin
    Result := LenientB64Decode(Raw);
    Exit;
  end
  else if CTE = 'quoted-printable' then
  begin
    Result := QuopriDecode(Raw);
    Exit;
  end;
  Charset := '';
  GetParam('charset', Charset);
  Result := Raw;
end;

function TEmailMessage.GetContentText: string;
var
  CT, Charset: string;
  B: TByteArray;
begin
  CT := GetContentType;
  if Copy(CT, 1, 5) = 'text/' then
  begin
    if not GetParam('charset', Charset) then
      Charset := 'ascii';
    B := GetContentBytes;
    try
      Result := CodecDecodeBytes(B, Charset, 'replace');
    except
      Result := CodecDecodeBytes(B, 'utf-8', 'replace');
    end;
  end
  else
  begin
    B := GetContentBytes;
    Result := BytesToStrE(B);
  end;
end;

procedure TEmailMessage.SetContentText(const Text: string);
var
  AllAscii: Boolean;
  I: Integer;
  Encoded: TByteArray;
  B64: string;
begin
  AllAscii := True;
  for I := 1 to Length(Text) do
    if Byte(Text[I]) >= 128 then
      AllAscii := False;
  SetHeader('Content-Type', 'text/plain; charset="utf-8"');
  if AllAscii then
  begin
    SetHeader('Content-Transfer-Encoding', '7bit');
    FPayload := Text;
  end
  else
  begin
    SetHeader('Content-Transfer-Encoding', 'base64');
    Encoded := CodecEncodeText(Text, 'utf-8', 'strict');
    B64 := BytesToStrE(
      CodecEncodeBytes(Encoded, 'base64', 'strict'));
    FPayload := B64;
  end;
  SetHeader('MIME-Version', '1.0');
end;

function FoldHeaderLine(const Name, Value: string): string;
var
  Line, Rest: string;
  I, Limit, Cut, Cut2: Integer;
begin
  Line := Name + ': ' + Value;
  if Length(Line) <= 78 then
    Exit(Line);
  Result := '';
  Rest := Value;
  Limit := 78 - Length(Name) - 2;
  I := 0;
  while True do
  begin
    if (I = 0) and (Length(Name + ': ' + Rest) <= 78) then
    begin
      Result := Result + Name + ': ' + Rest;
      Break;
    end;
    if I = 0 then
    begin
      Cut := Limit;
      while (Cut > 0) and (Rest[Cut] <> ' ') do
        Dec(Cut);
      if Cut < 1 then
      begin
        Result := Result + Name + ': ' + Rest;
        Break;
      end;
      Result := Result + Name + ': ' +
        Copy(Rest, 1, Cut - 1) + #10;
      Rest := TrimSpaces(Copy(Rest, Cut + 1,
        Length(Rest) - Cut));
      Inc(I);
      Continue;
    end;
    if Length(' ' + Rest) <= 78 then
    begin
      Result := Result + ' ' + Rest;
      Break;
    end;
    Cut2 := 77;
    if Cut2 > Length(Rest) then
      Cut2 := Length(Rest);
    while (Cut2 > 0) and (Rest[Cut2] <> ' ') do
      Dec(Cut2);
    if Cut2 < 1 then
    begin
      Result := Result + ' ' + Rest;
      Break;
    end;
    Result := Result + ' ' + Copy(Rest, 1, Cut2 - 1) + #10;
    Rest := TrimSpaces(Copy(Rest, Cut2 + 1,
      Length(Rest) - Cut2));
  end;
end;

function TEmailMessage.AsString: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FHeaders) do
    Result := Result +
      FoldHeaderLine(FHeaders[I].Name,
        FHeaders[I].Value) + #10;
  Result := Result + #10 + FPayload;
  if not IsMultipart then
    Exit;
  EnsureParts;
  { multipart serialization is handled by payload as-is;
    parts were parsed from it, so payload already exact }
end;

function ParseEmail(const Raw: string): TEmailMessage;
var
  Msg: TEmailMessage;
  Lines: TStringArray;
  I, HeaderEnd, Colon: Integer;
  Line, CurName, CurValue: string;
  BodyStart: Integer;
begin
  Msg := TEmailMessage.Create;
  Lines := SplitLinesE(Raw);
  HeaderEnd := -1;
  for I := 0 to High(Lines) do
    if Lines[I] = '' then
    begin
      HeaderEnd := I;
      Break;
    end;
  if HeaderEnd < 0 then
    HeaderEnd := Length(Lines);
  CurName := '';
  CurValue := '';
  for I := 0 to HeaderEnd - 1 do
  begin
    Line := Lines[I];
    if (Length(Line) > 0) and
      ((Line[1] = ' ') or (Line[1] = #9)) then
    begin
      if CurName <> '' then
        CurValue := CurValue + ' ' + TrimSpaces(Line);
      Continue;
    end;
    if CurName <> '' then
      Msg.AddHeader(CurName, TrimSpaces(CurValue));
    Colon := Pos(':', Line);
    if Colon < 1 then
    begin
      CurName := '';
      CurValue := '';
      Continue;
    end;
    CurName := TrimSpaces(Copy(Line, 1, Colon - 1));
    CurValue := TrimSpaces(Copy(Line, Colon + 1,
      Length(Line) - Colon));
  end;
  if CurName <> '' then
    Msg.AddHeader(CurName, TrimSpaces(CurValue));
  BodyStart := HeaderEnd + 1;
  Msg.FPayload := '';
  for I := BodyStart to High(Lines) do
  begin
    if Msg.FPayload <> '' then
      Msg.FPayload := Msg.FPayload + #10;
    Msg.FPayload := Msg.FPayload + Lines[I];
  end;
  if (BodyStart <= High(Lines)) and
    (Length(Raw) > 0) and (Raw[Length(Raw)] = #10) then
    Msg.FPayload := Msg.FPayload + #10;
  Result := Msg;
end;

function ParseEmailBytes(const Raw: TByteArray): TEmailMessage;
begin
  Result := ParseEmail(BytesToStrE(Raw));
end;

end.
