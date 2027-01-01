unit SourceText;

{ SourceText - the text of a Python source file from its bytes, as compile()
  reads them: the byte order mark, the encoding in a comment of the first two
  lines, and the errors for bytes that do not fit.

  A translation of the parts of Parser/tokenizer.c, Parser/pegen_errors.c and
  Parser/string_parser.c (CPython v3.12.13) that deal with bytes.

  Adaptations:
  - Python finds a byte that is not UTF-8 while it parses. The parser here
    works on text, so the place of such a byte is looked up first, and the
    error is raised if the parser has none before it. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Ast;

{ the source as UTF-8, for Code.CompileSource with the same Mode and Flags;
  ESyntaxError for a wrong encoding, and ECodecsUnicodeDecodeError for a
  wrong byte in the text of an f-string }
function ReadSource(const Source: RawByteString; const Filename: string;
  const Mode: string = 'exec'; Flags: Integer = 0): string;

{ PyErr_ProgramTextObject: a line of a source file with its end, for the text
  of an error; '' if there is no such file or line }
function LineOfFile(const Filename: string; LineNo: Integer): string;

implementation

uses
  Classes, PyErrors, PyIO, Codecs, Tokenize;

const
  BOM = #$EF#$BB#$BF;

{ an error without a place in the text }
procedure FailAtStart(const Msg, Filename: string);
var
  E: ESyntaxError;
begin
  E := ESyntaxError.Create(Msg);
  E.Msg := Msg;
  E.Filename := Filename;
  E.Lineno := 0;
  E.Offset := -1;
  raise E;
end;

{ get_normal_name: only the first 12 characters count }
function NormalName(const Name: string): string;
var
  S: string;

  function Starts(const What: string): Boolean;
  begin
    Result := (S = What) or (Copy(S, 1, Length(What) + 1) = What + '-');
  end;

begin
  S := StringReplace(LowerCase(Copy(Name, 1, 12)), '_', '-', [rfReplaceAll]);
  if Starts('utf-8') then
    Exit('utf-8');
  if Starts('latin-1') or Starts('iso-8859-1') or Starts('iso-latin-1') then
    Exit('iso-8859-1');
  Result := Name;
end;

{ get_coding_spec: the encoding that a comment names, or '' }
function CodingSpec(const Line: RawByteString): string;
var
  I, First: Integer;
begin
  Result := '';
  I := 1;
  { a coding spec must be in a comment, and the comment alone in its line }
  while (I <= Length(Line)) and (Line[I] in [' ', #9, #12]) do
    Inc(I);
  if (I > Length(Line)) or (Line[I] <> '#') then
    Exit;
  while I + 6 <= Length(Line) do
  begin
    if (Copy(Line, I, 6) = 'coding') and (Line[I + 6] in [':', '=']) then
    begin
      Inc(I, 7);
      while (I <= Length(Line)) and (Line[I] in [' ', #9]) do
        Inc(I);
      First := I;
      while (I <= Length(Line)) and
        (Line[I] in ['0'..'9', 'A'..'Z', 'a'..'z', '-', '_', '.']) do
        Inc(I);
      if I > First then
        Exit(NormalName(Copy(Line, First, I - First)));
    end;
    Inc(I);
  end;
end;

{ check_coding_spec for the first two lines }
function FindEncoding(const Text: RawByteString): string;
var
  Line: RawByteString;
  Start, Stop, N, I: Integer;
begin
  Result := '';
  Start := 1;
  for N := 1 to 2 do
  begin
    Stop := Start;
    while (Stop <= Length(Text)) and (Text[Stop] <> #10) do
      Inc(Stop);
    Line := Copy(Text, Start, Stop - Start);
    Result := CodingSpec(Line);
    if Result <> '' then
      Exit;
    { stop checking coding spec after a line containing anything except a
      comment }
    I := 1;
    while (I <= Length(Line)) and (Line[I] in [' ', #9, #12]) do
      Inc(I);
    if (I <= Length(Line)) and (Line[I] <> '#') then
      Exit;
    Start := Stop + 1;
  end;
end;

function Decode(const S: RawByteString; const Encoding, Errors: string):
  string;
begin
  if not (Codecs.LookupCodec(Encoding) is TTextCodec) or
    (Codecs.LookupCodec(Encoding).ClassName = 'TRot13Codec') then
    raise EPyLookupError.Create('''' + Encoding + ''' is not a text ' +
      'encoding; use codecs.decode() to handle arbitrary codecs');
  Result := Codecs.CodecDecodeBytes(PyIO.BytesOf(S), Encoding, Errors);
end;

{ ---- bytes that are not UTF-8 ---- }

type
  ESyntaxErrorClass = class of ESyntaxError;

  { Bad bytes stand in the text as letters that are not in it otherwise:
    byte B is the character Base + B, with four bytes of UTF-8. }
  TBadBytes = class
  private
    FBase: Cardinal;
    FFilename: string;
    function LetterOf(B: Byte): string;
    { the byte of the letter at I, or -1 }
    function ByteAt(const S: string; I: Integer): Integer;
  public
    constructor Create(const Source: RawByteString; const Filename: string);
    function Hide(const Source: RawByteString): string;
    function Restore(const S: string): RawByteString;
    { with U+FFFD for the bad bytes }
    function Shown(const S: string): string;
    function IsIn(const S: string): Boolean;
    { ESyntaxError for the token T; Col and EndCol count bytes }
    function ErrorOf(const Msg: string; const T: TTokenInfo; Col,
      EndCol: Integer): ESyntaxError;
  end;

{ one 1 for each start of a character }
function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

function FirstChars(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) and $C0 <> $80 then
    begin
      if Count = 0 then
        Exit(Copy(S, 1, I - 1));
      Dec(Count);
    end;
  Result := S;
end;

constructor TBadBytes.Create(const Source: RawByteString;
  const Filename: string);
begin
  inherited Create;
  FFilename := Filename;
  { the Chinese letters of plane 2 are good in names too }
  FBase := $20000;
  while Pos(Copy(LetterOf(0), 1, 3), Source) +
    Pos(Copy(LetterOf($40), 1, 3), Source) +
    Pos(Copy(LetterOf($80), 1, 3), Source) +
    Pos(Copy(LetterOf($C0), 1, 3), Source) > 0 do
    Inc(FBase, $100);
end;

function TBadBytes.LetterOf(B: Byte): string;
var
  C: Cardinal;
begin
  C := FBase + B;
  Result := Chr($F0 or (C shr 18)) + Chr($80 or ((C shr 12) and $3F)) +
    Chr($80 or ((C shr 6) and $3F)) + Chr($80 or (C and $3F));
end;

function TBadBytes.ByteAt(const S: string; I: Integer): Integer;
var
  C: Cardinal;
begin
  Result := -1;
  if (I + 3 > Length(S)) or (Ord(S[I]) and $F8 <> $F0) then
    Exit;
  C := (Cardinal(Ord(S[I]) and 7) shl 18) or
    (Cardinal(Ord(S[I + 1]) and $3F) shl 12) or
    (Cardinal(Ord(S[I + 2]) and $3F) shl 6) or
    Cardinal(Ord(S[I + 3]) and $3F);
  if (C >= FBase) and (C < FBase + $100) then
    Result := Integer(C - FBase);
end;

{ the length of the good character at I, or 0 }
function GoodLength(const S: RawByteString; I: Integer): Integer;
var
  B, Next, Low, High: Byte;
  K, J: Integer;
begin
  Result := 0;
  B := Ord(S[I]);
  Low := $80;
  High := $BF;
  case B of
    0..$7F: Exit(1);
    $C2..$DF: K := 2;
    $E0..$EF: K := 3;
    $F0..$F4: K := 4;
  else
    Exit;
  end;
  { no long forms, no surrogates, nothing above U+10FFFF }
  case B of
    $E0: Low := $A0;
    $ED: High := $9F;
    $F0: Low := $90;
    $F4: High := $8F;
  end;
  if I + K - 1 > Length(S) then
    Exit;
  for J := 1 to K - 1 do
  begin
    Next := Ord(S[I + J]);
    if (Next < Low) or (Next > High) then
      Exit;
    Low := $80;
    High := $BF;
  end;
  Result := K;
end;

function TBadBytes.Hide(const Source: RawByteString): string;
var
  I, N: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(Source) do
  begin
    N := GoodLength(Source, I);
    if N = 0 then
    begin
      Result := Result + LetterOf(Ord(Source[I]));
      N := 1;
    end
    else
      Result := Result + Copy(Source, I, N);
    Inc(I, N);
  end;
end;

function TBadBytes.Restore(const S: string): RawByteString;
var
  I, B: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    B := ByteAt(S, I);
    if B >= 0 then
    begin
      Result := Result + AnsiChar(Chr(B));
      Inc(I, 4);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function TBadBytes.Shown(const S: string): string;
begin
  Result := Decode(Restore(S), 'utf-8', 'replace');
end;

function TBadBytes.IsIn(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to Length(S) - 3 do
    if ByteAt(S, I) >= 0 then
      Exit(True);
end;

{ The columns are those of the bytes in the file, but Python counts the
  characters of the line that it shows, in which a bad byte has the three
  bytes of U+FFFD. }
function TBadBytes.ErrorOf(const Msg: string; const T: TTokenInfo; Col,
  EndCol: Integer): ESyntaxError;
var
  Line: string;
  P: Integer;

  function Column(Bytes: Integer): Integer;
  begin
    if Bytes > Length(Line) then
      Exit(CharCount(Line) + 1);
    Result := CharCount(Copy(Line, 1, Bytes));
  end;

begin
  Line := Shown(T.Line);
  P := Pos(#10, Line);
  { of a token with many lines only the first one is shown }
  if (P > 0) and (T.EndRow > T.StartRow) then
    SetLength(Line, P - 1);
  Result := ESyntaxError.Create(Msg);
  Result.Msg := Msg;
  Result.Filename := FFilename;
  Result.SourceText := Line;
  Result.Lineno := T.StartRow;
  Result.Offset := Column(Col);
  Result.EndLineno := T.EndRow;
  if EndCol < 0 then
    Result.EndOffset := EndCol
  else
    Result.EndOffset := Column(EndCol);
end;

{ the message of the decoder for the bytes, or '' }
function DecodeMessage(const S: RawByteString): string;
begin
  Result := '';
  try
    Decode(S, 'utf-8', 'strict');
  except
    on E: ECodecsUnicodeDecodeError do
      Result := E.Message;
  end;
end;

{ the error that the parser has for a name or a string with bad bytes; nil
  if there is none }
function TokenError(Bad: TBadBytes; const T: TTokenInfo): Exception;
var
  Raw, Before, Last, Run: RawByteString;
  Prefix, Msg: string;
  Quote, I, First: Integer;
begin
  Result := nil;
  Raw := Bad.Restore(T.Str);
  { what stands before the token in its line, in bytes }
  Before := Bad.Restore(FirstChars(T.Line, T.StartCol));
  case T.TokType of
    TOKEN_NAME:
      begin
        Msg := DecodeMessage(Raw);
        { the end of the name is where the tokenizer stands }
        Result := Bad.ErrorOf('(unicode error) ' + Msg, T,
          Length(Before) + Length(Raw), -1);
      end;
    TOKEN_FSTRING_MIDDLE:
      Result := ECodecsUnicodeDecodeError.Create(DecodeMessage(Raw));
    TOKEN_STRING:
      begin
        Quote := 1;
        while not (Raw[Quote] in ['''', '"']) do
          Inc(Quote);
        Prefix := LowerCase(Copy(Raw, 1, Quote - 1));
        I := 1;
        if (Copy(Raw, Quote, 3) = '''''''') or
          (Copy(Raw, Quote, 3) = '"""') then
          I := 3;
        Run := Copy(Raw, Quote + I, Length(Raw) - Quote + 1 - 2 * I);
        if Pos('b', Prefix) > 0 then
          Msg := 'bytes can only contain ASCII literal characters'
        else
        begin
          if (Pos('r', Prefix) = 0) and (Pos('\', Run) > 0) then
          begin
            { with escapes each run of bytes is decoded for itself }
            Last := Run;
            I := 1;
            Msg := '';
            while (Msg = '') and (I <= Length(Last)) do
            begin
              First := I;
              while (I <= Length(Last)) and (Last[I] >= #$80) do
                Inc(I);
              if I > First then
                Msg := DecodeMessage(Copy(Last, First, I - First))
              else
                Inc(I);
            end;
          end
          else
            Msg := DecodeMessage(Run);
          Msg := '(unicode error) ' + Msg;
        end;
        I := Length(Raw);
        while (I > 0) and (Raw[I] <> #10) do
          Dec(I);
        First := Length(Raw) - I;
        if I = 0 then
          Inc(First, Length(Before));
        Result := Bad.ErrorOf(Msg, T, Length(Before) + 1, First + 1);
      end;
  end;
end;

function OpenBracket(const Msg: string): Boolean;
begin
  Result := Copy(Msg, 4, MaxInt) = ' was never closed';
end;

{ raises the error of the first bad byte outside of the comments; the text
  if there is none }
function CheckBytes(const Source: RawByteString; const Filename,
  Mode: string; Flags: Integer): string;
var
  Bad: TBadBytes;
  Reader: TTokenizer;
  T: TTokenInfo;
  First: TTokenInfo;
  Found, Later, Other: Exception;
  E: ESyntaxError;
  Text: string;
  Before: Boolean;
begin
  Found := nil;
  Later := nil;
  First := Default(TTokenInfo);
  Bad := TBadBytes.Create(Source, Filename);
  Reader := nil;
  try
    Text := Bad.Hide(Source);
    Result := Bad.Shown(Text);
    Reader := TTokenizer.Create(Tokenize.SourceLinesOf(Text));
    try
      while (Later = nil) and Reader.Next(T) do
        if (T.TokType <> TOKEN_COMMENT) and Bad.IsIn(T.Str) then
          if Found = nil then
          begin
            Found := TokenError(Bad, T);
            First := T;
          end
          else if T.TokType <> TOKEN_STRING then
            { the tokenizer itself stops at it }
            Later := ECodecsUnicodeDecodeError.Create(
              DecodeMessage(Bad.Restore(T.Str)));
    except
      { the parser will find this error too }
      on Exception do ;
    end;
    { an error that stands before it comes first }
    Other := nil;
    try
      Ast.AstParse(Text, Mode, Flags, Filename);
    except
      on X: ESyntaxError do
      begin
        { the rest of the source is not read to find an open bracket, and an
          error over some tokens comes after the last one }
        Before := (Found = nil) or not OpenBracket(X.Msg) and
          ((X.EndOffset <= 0) or (X.EndLineno < First.StartRow) or
          (X.EndLineno = First.StartRow) and
          (X.EndOffset <= First.StartCol + 1)) and
          ((X.Lineno < First.StartRow) or
          (X.Lineno = First.StartRow) and (X.Offset <= First.StartCol));
        if Before then
        begin
          { neither this error nor one of the tokenizer, which shows the
            line without its end, lets the rest be read }
          if (X is EIndentationError) or (X.SourceText <> '') and
            (X.SourceText[Length(X.SourceText)] <> #10) then
            FreeAndNil(Later)
          else if (Found <> nil) and (First.TokType <> TOKEN_STRING) and
            (Later = nil) then
            Later := ECodecsUnicodeDecodeError.Create(
              DecodeMessage(Bad.Restore(First.Str)));
          X.SourceText := Bad.Shown(X.SourceText);
          E := ESyntaxErrorClass(X.ClassType).Create(Bad.Shown(X.Message));
          E.Msg := Bad.Shown(X.Msg);
          E.Lineno := X.Lineno;
          E.Offset := X.Offset;
          E.EndLineno := X.EndLineno;
          E.EndOffset := X.EndOffset;
          E.SourceText := X.SourceText;
          E.Filename := Filename;
          Other := E;
        end;
      end;
    end;
    { after an error of the parser the rest of the source is read, and a
      wrong byte in a name there is an error that takes its place }
    if (Later <> nil) and ((Other <> nil) or
      (First.TokType = TOKEN_STRING)) then
    begin
      Other.Free;
      Other := Later;
      Later := nil;
    end;
    Later.Free;
    if Other <> nil then
    begin
      Found.Free;
      Found := Other;
    end;
  finally
    Reader.Free;
    Bad.Free;
  end;
  if Found <> nil then
    raise Found;
end;

function LineOfFile(const Filename: string; LineNo: Integer): string;
const
  { Python reads no more of a line }
  MAX_LINE = 999;
var
  Stream: TBinaryIOBase;
  Data: TByteArray;
  Text: RawByteString;
  Encoding: string;
  Start, Stop: Integer;
begin
  Result := '';
  if (LineNo < 1) or (Filename = '') then
    Exit;
  Data := nil;
  try
    Stream := PyIO.OpenBinary(Filename);
    try
      Data := Stream.Read;
    finally
      Stream.Free;
    end;
  except
    on EPyError do ;
  end;
  if Data = nil then
    Exit;
  Text := '';
  SetString(Text, PAnsiChar(Data), Length(Data));
  Text := StringReplace(Text, #13#10, #10, [rfReplaceAll]);
  Text := StringReplace(Text, #13, #10, [rfReplaceAll]);
  if Copy(Text, 1, 3) = BOM then
    Delete(Text, 1, 3);
  Encoding := FindEncoding(Text);
  if Encoding = '' then
    Encoding := 'utf-8';
  Start := 1;
  while (LineNo > 1) and (Start <= Length(Text)) do
  begin
    if Text[Start] = #10 then
      Dec(LineNo);
    Inc(Start);
  end;
  Stop := Start;
  while (Stop < Length(Text)) and (Text[Stop] <> #10) do
    Inc(Stop);
  Text := Copy(Text, Start, Stop - Start + 1);
  try
    Result := Decode(Copy(Text, 1, MAX_LINE), Encoding, 'replace');
  except
    { an encoding that is not there }
    on Exception do ;
  end;
end;

function ReadSource(const Source: RawByteString; const Filename: string;
  const Mode: string; Flags: Integer): string;
var
  Text: RawByteString;
  Encoding: string;
  HasBom, Added: Boolean;
begin
  { Code.CompileSource has the error for it }
  if Pos(#0, Source) > 0 then
    Exit(#0);
  { translate_newlines }
  Text := StringReplace(Source, #13#10, #10, [rfReplaceAll]);
  Text := StringReplace(Text, #13, #10, [rfReplaceAll]);
  Added := (Mode = 'exec') and (Text <> '') and (Text[Length(Text)] <> #10);
  if Added then
    Text := Text + #10;
  HasBom := Copy(Text, 1, 3) = BOM;
  if HasBom then
    Delete(Text, 1, 3);
  Encoding := FindEncoding(Text);
  if HasBom and (Encoding <> '') and (Encoding <> 'utf-8') then
    FailAtStart('encoding problem: ' + Encoding + ' with BOM', Filename);
  if (Encoding <> '') and (Encoding <> 'utf-8') then
    try
      Result := Decode(Text, Encoding, 'strict');
      if Added then
        SetLength(Result, Length(Result) - 1);
      Exit;
    except
      on E: Exception do
        FailAtStart(E.Message, Filename);
    end;
  if DecodeMessage(Text) = '' then
  begin
    if Added then
      SetLength(Text, Length(Text) - 1);
    Exit(Text);
  end;
  Result := CheckBytes(Text, Filename, Mode, Flags);
end;

end.
