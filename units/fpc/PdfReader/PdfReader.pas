unit PdfReader;

{ PdfReader - what is in a PDF file: who wrote it and when, its pages, their
  text and their pictures.

    Pdf := TPdfReader.Create('report.pdf');
    try
      WriteLn(Pdf.Info.Get('Author'), ', pages: ', Pdf.PageCount);
      WriteLn(Pdf.PageText(0));
    finally
      Pdf.Free;
    end;

  Does what chapter 12 of the book "Python for Security and Networking" does
  with PyPDF2 and PyMuPDF. Written in Pascal from ISO 32000-1; no code was
  translated. The names of the glyphs, the encodings and the widths of the
  standard fonts in pdf_tables.inc come from the package pypdf, which has
  them from Adobe: see NOTICE.md and LICENSE-pypdf.txt.

  Notes:
  - Reads cross-reference tables and streams, object streams, and files
    whose table is damaged. Filters: Flate, LZW, ASCII85, ASCIIHex and
    RunLength.
  - The text comes in the order in which the page draws it. Lines and blanks
    are guessed from the positions, so they may differ from other programs.
    Some fonts do not tell which letters their glyphs are; these are left
    out.
  - Pictures: JPEG and JPEG 2000 as they are, others as PNG. What a fax
    machine makes (CCITT, JBIG2) comes undecoded, with the extension fax or
    jb2.
  - Not here: files with a password (EPdf is raised; Encrypted tells it
    before), forms, signatures, and writing. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Math, PyTypes, GzipX, ElemTree;

type
  EPdf = class(Exception);

  TPdfKind = (pkNull, pkBool, pkInt, pkReal, pkText, pkName, pkArray,
    pkDict, pkStream, pkRef, pkWord, pkEnd);

  { any object of the file }
  TPdfValue = record
    Kind: TPdfKind;
    { a whole number, 1 for true, or the number of the object of a pkRef }
    Int: Int64;
    { also set for whole numbers }
    Num: Double;
    { a text, a name without its slash, or the coded data of a stream; all
      are bytes }
    Text: string;
    Items: array of TPdfValue;
    { of a dictionary or a stream }
    Keys: TStringArray;
    Values: array of TPdfValue;
    { the value of a key, or pkNull; a pkRef is not followed }
    function Item(const Key: string): TPdfValue;
  end;

  { names and values, both in UTF-8 }
  TPdfFacts = record
    Names, Values: TStringArray;
    function Get(const Name: string; const Default: string = ''): string;
    function Count: Integer;
  end;

  TPdfImage = record
    { as the page calls it }
    Name: string;
    Width, Height: Integer;
    { png, jpg, jp2, fax or jb2 }
    Extension: string;
    Data: TByteArray;
  end;
  TPdfImages = array of TPdfImage;

  TPdfFont = class;

  TPdfReader = class
  private type
    TPlace = record
      { 0 for none, 1 in the file, 2 in a stream of objects }
      How: Byte;
      { the offset, or the number of that stream }
      Where: Int64;
      Index: Integer;
    end;
    TMatrix = array[0..5] of Double;
  private
    FData: string;
    FVersion: string;
    FPlaces: array of TPlace;
    FObjects: array of TPdfValue;
    { 0 not read, 1 being read, 2 there }
    FState: array of Byte;
    FTrailer: TPdfValue;
    FRebuilt: Boolean;
    FPages: array of TPdfValue;
    FHavePages: Boolean;
    FFonts: array of TPdfFont;
    FFontOf: array of Int64;
    procedure Open;
    procedure Note(Number: Int64; How: Byte; Where: Int64; Index: Integer;
      Replace: Boolean);
    procedure MergeTrailer(const Dict: TPdfValue);
    procedure ReadXref(At: Int64);
    procedure ReadXrefStream(const Stream: TPdfValue);
    procedure Rebuild;
    function ObjectAt(var P: Integer; Expected: Int64): TPdfValue;
    function ReadObject(Number: Int64): TPdfValue;
    procedure NeedClear;
    procedure FindPages;
    procedure WalkPages(const Node: TPdfValue; const Inherited_: TPdfValue;
      Depth: Integer; var Seen: TInt64Array);
    function FontFor(const Resources: TPdfValue; const Name: string):
      TPdfFont;
    function Contents(const Page: TPdfValue): string;
    procedure Draw(const Code: string; const Resources: TPdfValue;
      const Start: TMatrix; Depth: Integer; Output: TObject);
    procedure CollectImages(const Resources: TPdfValue; Depth: Integer;
      var List: TPdfImages);
    function MakeImage(const Name: string; const Stream: TPdfValue):
      TPdfImage;
  public
    constructor Create(const FileName: string);
    constructor CreateFromBytes(const Data: TByteArray);
    destructor Destroy; override;
    { such as 1.7 }
    property Version: string read FVersion;
    function Encrypted: Boolean;
    { Title, Author, Subject, Keywords, Creator, Producer, CreationDate,
      ModDate and others }
    function Info: TPdfFacts;
    { the XML of the metadata, or '' }
    function XmpText: string;
    { its facts: dc:title, xmp:ModifyDate, pdf:Producer ...; several values
      of one name are joined by '; ' }
    function Xmp: TPdfFacts;
    { SinglePage, OneColumn, TwoColumnLeft ..., or '' }
    function PageLayout: string;
    function PageCount: Integer;
    { pages count from 0 }
    function PageText(Page: Integer): string;
    function PageImages(Page: Integer): TPdfImages;
    { width and height in points, 1/72 inch }
    procedure PageSize(Page: Integer; out Width, Height: Double);

    { ---- the objects themselves ---- }
    { follows a pkRef }
    function Resolve(const V: TPdfValue): TPdfValue;
    { the value of a key, followed }
    function Item(const Dict: TPdfValue; const Key: string): TPdfValue;
    { the data of a stream. Rest names the filter that is not known here,
      as in DCTDecode for a JPEG, or is '' }
    function Decode(const Stream: TPdfValue; out Rest: string): string;
    property Trailer: TPdfValue read FTrailer;
  end;

  { which letters the codes of a font are, and how wide }
  TPdfFont = class
  private
    FWide: Boolean;
    FLetters: TStringArray;
    FWidths: array of Double;
    procedure Load(Reader: TPdfReader; const Dict: TPdfValue);
    procedure LoadSimple(Reader: TPdfReader; const Dict: TPdfValue);
    procedure LoadWide(Reader: TPdfReader; const Dict: TPdfValue);
    procedure LoadToUnicode(const Code: string);
  end;

{ D:20080916084343-07'00' as a time in UTC; False if it is no date }
function PdfDate(const Text: string; out Time: TDateTime): Boolean;

implementation

uses
  ZlibCore;

{$I pdf_tables.inc}

{ limits that no honest file reaches }
const
  MAX_DEPTH = 200;
  { of one stream }
  MAX_SIZE = 512 * 1024 * 1024;
  MAX_NUMBER = 10000000;
  { what separates words, and what ends a word without a blank }
  SPACES = [#0, #9, #10, #12, #13, ' '];
  MARKS = ['(', ')', '<', '>', '[', ']', '{', '}', '/', '%'];

type
  { reads values one after another }
  TLexer = record
    Data: string;
    P: Integer;
    procedure Skip;
    function AtWord(const W: string): Boolean;
    function Next(Depth: Integer = 0): TPdfValue;
    function NextText: string;
    function NextHex: string;
    { a number, or nothing }
    function Whole(out N: Int64): Boolean;
  end;

  { gathers the text of a page }
  TTextOutput = class
    Text: string;
    HasLast: Boolean;
    LastX, LastY: Double;
    procedure Put(const S: string; X, Y, EndX, Size: Double);
  end;

{ ---- values ---- }

{ the value null, which also stands for everything that is missing }
function Nothing: TPdfValue;
begin
  Result := Default(TPdfValue);
end;

{ a member of a dictionary by its name }
function TPdfValue.Item(const Key: string): TPdfValue;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    if Keys[I] = Key then
      Exit(Values[I]);
  Result := Nothing;
end;

{ the facts are kept in the order of the file; the first of a name counts }
function TPdfFacts.Get(const Name: string; const Default: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I] = Name then
      Exit(Values[I]);
  Result := Default;
end;

function TPdfFacts.Count: Integer;
begin
  Result := Length(Names);
end;

procedure AddFact(var Facts: TPdfFacts; const Name, Value: string);
begin
  SetLength(Facts.Names, Length(Facts.Names) + 1);
  SetLength(Facts.Values, Length(Facts.Names));
  Facts.Names[High(Facts.Names)] := Name;
  Facts.Values[High(Facts.Names)] := Value;
end;

{ sets a member, or adds it if it is new }
procedure SetItem(var Dict: TPdfValue; const Key: string; const V:
  TPdfValue);
var
  I: Integer;
begin
  { the arrays of a record are shared until their length is set }
  SetLength(Dict.Keys, Length(Dict.Keys));
  SetLength(Dict.Values, Length(Dict.Values));
  for I := 0 to High(Dict.Keys) do
    if Dict.Keys[I] = Key then
    begin
      Dict.Values[I] := V;
      Exit;
    end;
  I := Length(Dict.Keys);
  SetLength(Dict.Keys, I + 1);
  SetLength(Dict.Values, I + 1);
  Dict.Keys[I] := Key;
  Dict.Values[I] := V;
end;

{ ---- TLexer ---- }

{ over blanks and comments; a comment goes from % to the end of its line }
procedure TLexer.Skip;
begin
  while P <= Length(Data) do
    if Data[P] in SPACES then
      Inc(P)
    else if Data[P] = '%' then
      while (P <= Length(Data)) and not (Data[P] in [#10, #13]) do
        Inc(P)
    else
      Break;
end;

{ whether the word W stands here; does not move on }
function TLexer.AtWord(const W: string): Boolean;
var
  I: Integer;
begin
  if P + Length(W) - 1 > Length(Data) then
    Exit(False);
  for I := 1 to Length(W) do
    if Data[P + I - 1] <> W[I] then
      Exit(False);
  Result := True;
end;

function HexDigit(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'f': Result := Ord(C) - Ord('a') + 10;
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
  else
    Result := -1;
  end;
end;

{ (text), after the bracket }
function TLexer.NextText: string;
var
  { parentheses inside of a text may be written as they are if they come in
    pairs, so they are counted }
  Open, Code, N: Integer;
  C: Char;
begin
  Result := '';
  Open := 1;
  while P <= Length(Data) do
  begin
    C := Data[P];
    Inc(P);
    case C of
      '(': Inc(Open);
      ')':
        begin
          Dec(Open);
          if Open = 0 then
            Exit;
        end;
      { every kind of line end in a text means one line feed }
      #13:
        begin
          if (P <= Length(Data)) and (Data[P] = #10) then
            Inc(P);
          C := #10;
        end;
      '\':
        begin
          if P > Length(Data) then
            Exit;
          C := Data[P];
          { what comes after the backslash: a letter with a meaning, up to
            three octal digits, or a character that stands for itself }
          Inc(P);
          case C of
            'n': C := #10;
            'r': C := #13;
            't': C := #9;
            'b': C := #8;
            'f': C := #12;
            '0'..'7':
              begin
                Code := Ord(C) - Ord('0');
                N := 1;
                while (N < 3) and (P <= Length(Data)) and
                  (Data[P] in ['0'..'7']) do
                begin
                  Code := Code * 8 + Ord(Data[P]) - Ord('0');
                  Inc(P);
                  Inc(N);
                end;
                C := Chr(Code and 255);
              end;
            #13:
              begin
                if (P <= Length(Data)) and (Data[P] = #10) then
                  Inc(P);
                { a backslash at the end of a line joins it with the next one
                  }
                Continue;
              end;
            #10: Continue;
          else
          end;
        end;
    else
    end;
    Result := Result + C;
  end;
end;

{ <68657861>, after the bracket }
function TLexer.NextHex: string;
var
  First, D: Integer;
begin
  Result := '';
  First := -1;
  while P <= Length(Data) do
  begin
    if Data[P] = '>' then
    begin
      Inc(P);
      Break;
    { the end of the text; everything that is no digit is passed over }
    end;
    D := HexDigit(Data[P]);
    Inc(P);
    { blanks may stand anywhere between the digits }
    if D < 0 then
      Continue;
    if First < 0 then
      First := D
    else
    begin
      Result := Result + Chr(First * 16 + D);
      First := -1;
    end;
  end;
  { a last digit alone counts as if a 0 followed }
  if First >= 0 then
    Result := Result + Chr(First * 16);
end;

{ a whole number without a sign, as in the tables of a file }
function TLexer.Whole(out N: Int64): Boolean;
var
  Digits: Integer;
begin
  Skip;
  N := 0;
  Digits := 0;
  { 18 digits always fit in Int64 }
  while (P <= Length(Data)) and (Data[P] in ['0'..'9']) and (Digits < 18) do
  begin
    N := N * 10 + Ord(Data[P]) - Ord('0');
    Inc(P);
    Inc(Digits);
  end;
  Result := Digits > 0;
end;

{ reads one value of any kind. Words such as obj or Tj come back as pkWord,
  and closing brackets as well, so that the caller sees them }
function TLexer.Next(Depth: Integer): TPdfValue;
var
  S: string;
  Start, Code, Back, D: Integer;
  Generation: Int64;
  Key, Value: TPdfValue;
  IsNumber: Boolean;
begin
  Result := Nothing;
  if Depth > MAX_DEPTH then
    raise EPdf.Create('the objects are nested too deeply');
  Skip;
  if P > Length(Data) then
  begin
    Result.Kind := pkEnd;
    Exit;
  end;
  case Data[P] of
    '(':
      begin
        Inc(P);
        Result.Kind := pkText;
        Result.Text := NextText;
        Exit;
      end;
    '/':
      begin
        Inc(P);
        Result.Kind := pkName;
        while (P <= Length(Data)) and not (Data[P] in SPACES + MARKS) do
        begin
          { #20 in a name is a character by its hexadecimal code }
          if (Data[P] = '#') and (P + 2 <= Length(Data)) and
            (HexDigit(Data[P + 1]) >= 0) and (HexDigit(Data[P + 2]) >= 0)
          then
          begin
            Result.Text := Result.Text + Chr(HexDigit(Data[P + 1]) * 16 +
              HexDigit(Data[P + 2]));
            Inc(P, 3);
          end
          else
          begin
            Result.Text := Result.Text + Data[P];
            Inc(P);
          end;
        end;
        Exit;
      end;
    '[':
      begin
        Inc(P);
        Result.Kind := pkArray;
        repeat
          { the closing bracket comes back as a word and ends the list; so
            does the end of the data }
          Value := Next(Depth + 1);
          if (Value.Kind = pkEnd) or
            ((Value.Kind = pkWord) and (Value.Text = ']')) then
            Exit;
          SetLength(Result.Items, Length(Result.Items) + 1);
          Result.Items[High(Result.Items)] := Value;
        until False;
      end;
    '<':
      begin
        { two angle brackets open a dictionary, a single one a text in
          hexadecimal }
        if (P < Length(Data)) and (Data[P + 1] = '<') then
        begin
          Inc(P, 2);
          Result.Kind := pkDict;
          repeat
            Key := Next(Depth + 1);
            if (Key.Kind = pkEnd) or
              ((Key.Kind = pkWord) and (Key.Text = '>>')) then
              Exit;
            { what is no name cannot be a key; a damaged file goes on with the
              next }
            if Key.Kind <> pkName then
              Continue;
            Value := Next(Depth + 1);
            { a key without a value at the end is left out }
            if (Value.Kind = pkEnd) or
              ((Value.Kind = pkWord) and (Value.Text = '>>')) then
              Exit;
            SetItem(Result, Key.Text, Value);
          until False;
        end;
        Inc(P);
        Result.Kind := pkText;
        Result.Text := NextHex;
        Exit;
      end;
    { brackets that close, and the braces of the small programs in a file }
    ']', '{', '}', ')':
      begin
        Result.Kind := pkWord;
        Result.Text := Data[P];
        Inc(P);
        Exit;
      end;
    '>':
      begin
        Result.Kind := pkWord;
        Result.Text := '>';
        Inc(P);
        if (P <= Length(Data)) and (Data[P] = '>') then
        begin
          Result.Text := '>>';
          Inc(P);
        end;
        Exit;
      end;
  else
  end;
  { everything else is a run of characters up to a blank or a bracket: a
    number or a word }
  Start := P;
  while (P <= Length(Data)) and not (Data[P] in SPACES + MARKS) do
    Inc(P);
  S := Copy(Data, Start, P - Start);
  IsNumber := True;
  for D := 1 to Length(S) do
    if not (S[D] in ['0'..'9', '+', '-', '.']) then
      IsNumber := False;
  if IsNumber then
  begin
    { so much for the standard: other readers accept both, and take the first
      number }
    { some write --5 or 1.2-3 }
    while (Length(S) > 1) and (S[1] in ['+', '-']) and
      (S[2] in ['+', '-']) do
      Delete(S, 1, 1);
    D := 2;
    while (D <= Length(S)) and not (S[D] in ['+', '-']) do
      Inc(D);
    SetLength(S, D - 1);
    Val(S, Result.Num, Code);
    { a lone sign or point counts as 0 }
    if Code <> 0 then
      Result.Num := 0;
    { larger ones cannot be held exactly, so they stay real }
    if (Pos('.', S) > 0) or (Abs(Result.Num) > 9E15) then
      Result.Kind := pkReal
    else
      Result.Kind := pkInt;
    if Abs(Result.Num) < 9E15 then
      Result.Int := Trunc(Result.Num);
    { a whole number may be the start of a reference to another object: 12 is
      its number, 0 its generation, and R the sign }
    { 12 0 R }
    if (Result.Kind = pkInt) and (Result.Int >= 0) and
      (S[1] in ['0'..'9']) then
    begin
      Back := P;
      if Whole(Generation) then
      begin
        Skip;
        if (P <= Length(Data)) and (Data[P] = 'R') and
          ((P = Length(Data)) or (Data[P + 1] in SPACES + MARKS)) then
        begin
          Inc(P);
          Result.Kind := pkRef;
          Exit;
        end;
      end;
      { no reference after all: back to behind the first number }
      P := Back;
    end;
    Exit;
  end;
  if (S = 'true') or (S = 'false') then
  begin
    Result.Kind := pkBool;
    Result.Int := Ord(S = 'true');
  end
  else if S <> 'null' then
  begin
    Result.Kind := pkWord;
    Result.Text := S;
  end;
end;

{ ---- filters ---- }

{ adds bytes to a text that grows by doubling, so that long streams do not
  copy themselves over and over. Used is how much of it counts }
procedure Append(var S: string; var Used: Integer; const Chunk;
  Size: Integer);
begin
  if Size <= 0 then
    Exit;
  { a few bytes can unpack to gigabytes, and this stops it }
  if Used + Size > MAX_SIZE then
    raise EPdf.Create('a stream is too large');
  if Used + Size > Length(S) then
    SetLength(S, 2 * Used + Size);
  Move(Chunk, S[Used + 1], Size);
  Inc(Used, Size);
end;

{ what comes before a mistake is kept }
function Inflated(const S: string): string;
var
  Z: ZlibCore.TZStream;
  Code, Used: Integer;
  Chunk: array[0..32767] of Byte;
begin
  Result := '';
  if S = '' then
    Exit;
  Used := 0;
  Z := Default(ZlibCore.TZStream);
  if ZlibCore.InflateInit(Z) <> Z_OK then
    raise EPdf.Create('zlib does not work');
  try
    Z.next_in := @S[1];
    Z.avail_in := Length(S);
    { one chunk after the other until zlib says that it is over, or finds a
      mistake }
    repeat
      Z.next_out := @Chunk[0];
      Z.avail_out := SizeOf(Chunk);
      Code := ZlibCore.Inflate(Z, Z_NO_FLUSH);
      Append(Result, Used, Chunk, SizeOf(Chunk) - Integer(Z.avail_out));
    until Code <> Z_OK;
  finally
    ZlibCore.InflateEnd(Z);
  end;
  SetLength(Result, Used);
end;

function Deflated(const S: string): string;
var
  Z: ZlibCore.TZStream;
  Code, Used: Integer;
  Chunk: array[0..32767] of Byte;
begin
  Result := '';
  Used := 0;
  Z := Default(ZlibCore.TZStream);
  if ZlibCore.DeflateInit(Z, 9) <> Z_OK then
    raise EPdf.Create('zlib does not work');
  try
    if S <> '' then
      Z.next_in := @S[1];
    Z.avail_in := Length(S);
    repeat
      Z.next_out := @Chunk[0];
      Z.avail_out := SizeOf(Chunk);
      { all the input is there from the start, so zlib is told to finish; it
        answers Z_OK as long as more output waits }
      Code := ZlibCore.Deflate(Z, Z_FINISH);
      Append(Result, Used, Chunk, SizeOf(Chunk) - Integer(Z.avail_out));
    until Code <> Z_OK;
  finally
    ZlibCore.DeflateEnd(Z);
  end;
  SetLength(Result, Used);
end;

{ LZW as in TIFF: codes of 9 to 12 bits, high bit first. 256 empties the
  table, 257 is the end. With Early = 1 the codes get longer one entry before
  they have to }
function UnLzw(const S: string; Early: Integer): string;
var
  Table: TStringArray;
  Bits, Have, Width, P, Code, Count, Used: Integer;
  Last, Entry: string;
begin
  Result := '';
  Used := 0;
  { the first 256 entries are the single bytes }
  Table := nil;
  SetLength(Table, 4096);
  for Code := 0 to 255 do
    Table[Code] := Chr(Code);
  Bits := 0;
  Have := 0;
  Width := 9;
  Count := 258;
  Last := '';
  P := 1;
  repeat
    { fills up the bits until there are enough for one code }
    while (Have < Width) and (P <= Length(S)) do
    begin
      { 24 bits are enough: at most 11 are left over, and 8 come in }
      Bits := (Bits shl 8 or Ord(S[P])) and $FFFFFF;
      Inc(Have, 8);
      Inc(P);
    end;
    if Have < Width then
      Break;
    Code := Bits shr (Have - Width) and (1 shl Width - 1);
    Dec(Have, Width);
    if Code = 257 then
      Break;
    if Code = 256 then
    { empty table: the codes are short again }
    begin
      Width := 9;
      Count := 258;
      Last := '';
      Continue;
    end;
    if Code < Count then
      Entry := Table[Code]
    { a code that is not in the table yet can only be the entry that is made
      right now: the last one and its own first byte }
    else if (Code = Count) and (Last <> '') then
      Entry := Last + Last[1]
    else
      { any other code is a mistake; what came before is kept }
      Break;
    if Entry = '' then
      Break;
    { a new entry for each code: the text before it and the first byte of this
      one }
    Append(Result, Used, Entry[1], Length(Entry));
    if (Last <> '') and (Count < 4096) then
    begin
      Table[Count] := Last + Entry[1];
      Inc(Count);
      { the table outgrows the length of the codes }
      if (Count + Early >= 1 shl Width) and (Width < 12) then
        Inc(Width);
    end;
    Last := Entry;
  until False;
  SetLength(Result, Used);
end;

{ five characters from ! to u are the digits of a number to the base 85, which
  holds four bytes }
function UnAscii85(const S: string): string;
var
  I, N, K: Integer;
  Value: Int64;
begin
  Result := '';
  N := 0;
  Value := 0;
  for I := 1 to Length(S) do
    case S[I] of
      '!'..'u':
        begin
          Value := Value * 85 + Ord(S[I]) - 33;
          Inc(N);
          if N = 5 then
          begin
            for K := 3 downto 0 do
              Result := Result + Chr(Value shr (8 * K) and 255);
            N := 0;
            Value := 0;
          end;
        end;
      'z':
        { z is short for four zeros }
        if N = 0 then
          Result := Result + #0#0#0#0;
      { the end mark is a tilde and an angle bracket }
      '~': Break;
    else
    end;
  { an incomplete group is filled up with the highest digit, and gives one
    byte less than it has characters }
  if N > 1 then
  begin
    for K := N to 4 do
      Value := Value * 85 + 84;
    for K := 3 downto 5 - N do
      Result := Result + Chr(Value shr (8 * K) and 255);
  end;
end;

{ a byte N below 128: the next N + 1 bytes as they are; above 128: the next
  one 257 - N times; 128 is the end }
function UnRunLength(const S: string): string;
var
  P, N: Integer;
begin
  Result := '';
  P := 1;
  while P <= Length(S) do
  begin
    N := Ord(S[P]);
    Inc(P);
    if N = 128 then
      Break;
    if N < 128 then
    begin
      Result := Result + Copy(S, P, N + 1);
      Inc(P, N + 1);
    end
    else if P <= Length(S) then
    begin
      Result := Result + StringOfChar(S[P], 257 - N);
      Inc(P);
    end;
  end;
end;

{ undoes the predictors of PNG and TIFF }
{ before packing, each byte was replaced by its difference to a neighbour,
  because small numbers pack better }
function UnPredict(const S: string; Predictor, Colors, Bits, Columns:
  Integer): string;
var
  Row, Pixel, Rows, R, I, P, Q, A, B, C, V, PA, PB, PC: Integer;
  Kind: Byte;
begin
  if (Colors < 1) or (Colors > 32) or not (Bits in [1, 2, 4, 8, 16]) or
    (Columns < 1) or (Columns > MAX_NUMBER) then
    raise EPdf.Create('wrong parameters of a filter');
  { bytes in a row, and bytes from one pixel to the one on its left }
  Row := (Colors * Bits * Columns + 7) div 8;
  Pixel := Max(1, Colors * Bits div 8);
  { 2 is that of TIFF: always the neighbour on the left }
  if Predictor = 2 then
  begin
    { only 8 bits per colour are undone; others come out as they are }
    Result := S;
    if Bits = 8 then
      for I := 0 to Length(S) - 1 do
        if I mod Row >= Pixel then
          Result[I + 1] := Chr((Ord(S[I + 1]) + Ord(Result[I + 1 - Pixel]))
            and 255);
    Exit;
  end;
  { with those of PNG, every row has one more byte in front, which names its
    rule }
  Rows := (Length(S) + Row) div (Row + 1);
  Result := StringOfChar(#0, Rows * Row);
  for R := 0 to Rows - 1 do
  begin
    { P is where the row starts in S, Q how much of the result is before it }
    P := R * (Row + 1) + 1;
    Q := R * Row;
    Kind := Ord(S[P]);
    for I := 1 to Row do
    begin
      if P + I > Length(S) then
        Break;
      { the neighbours on the left, above, and above on the left; 0 outside }
      A := 0;
      B := 0;
      C := 0;
      if I > Pixel then
        A := Ord(Result[Q + I - Pixel]);
      if R > 0 then
      begin
        B := Ord(Result[Q + I - Row]);
        if I > Pixel then
          C := Ord(Result[Q + I - Row - Pixel]);
      end;
      { the rules of PNG: left, above, the mean of both, and Paeth }
      case Kind of
        1: V := A;
        2: V := B;
        3: V := (A + B) div 2;
        4:
          begin
            { Paeth: left + above - corner is a guess, and the neighbour
              closest to it is taken }
            PA := Abs(B - C);
            PB := Abs(A - C);
            PC := Abs(A + B - 2 * C);
            if (PA <= PB) and (PA <= PC) then
              V := A
            else if PB <= PC then
              V := B
            else
              V := C;
          end;
      else
        V := 0;
      end;
      { the sum goes around at 256 }
      Result[Q + I] := Chr((Ord(S[P + I]) + V) and 255);
    end;
  end;
end;

{ undoes the filters of a stream, one after the other. Rest is the name of the
  first one that cannot be undone, such as that of a JPEG }
function TPdfReader.Decode(const Stream: TPdfValue; out Rest: string):
  string;
var
  Filters, Params, One, V: TPdfValue;
  I, N, Early: Integer;
  Name: string;
  L: TLexer;

  { a parameter of the filter in turn, if it is a sensible number }
  function Param(const Key: string; Default: Integer): Integer;
  begin
    V := Item(One, Key);
    Result := Default;
    if (V.Kind = pkInt) and (Abs(V.Int) <= MAX_NUMBER) then
      Result := V.Int;
  end;

begin
  Rest := '';
  Result := Stream.Text;
  Filters := Item(Stream, 'Filter');
  if Filters.Kind = pkNull then
    Exit;
  { the parameters are one dictionary for one filter, or a list beside the
    list of filters }
  Params := Item(Stream, 'DecodeParms');
  N := 1;
  if Filters.Kind = pkArray then
    N := Length(Filters.Items);
  for I := 0 to N - 1 do
  begin
    One := Params;
    if Filters.Kind = pkArray then
    begin
      Name := Resolve(Filters.Items[I]).Text;
      if Params.Kind = pkArray then
      begin
        One := Nothing;
        if I <= High(Params.Items) then
          One := Resolve(Params.Items[I]);
      end;
    end
    else
      Name := Filters.Text;
    { each filter also has a short name, for pictures inside of a page }
    if (Name = 'FlateDecode') or (Name = 'Fl') then
      Result := Inflated(Result)
    else if (Name = 'LZWDecode') or (Name = 'LZW') then
    begin
      Early := Param('EarlyChange', 1);
      Result := UnLzw(Result, Early);
    end
    else if (Name = 'ASCII85Decode') or (Name = 'A85') then
      Result := UnAscii85(Result)
    else if (Name = 'ASCIIHexDecode') or (Name = 'AHx') then
    { the lexer already reads hexadecimal text up to the closing bracket }
    begin
      L.Data := Result;
      L.P := 1;
      Result := L.NextHex;
    end
    else if (Name = 'RunLengthDecode') or (Name = 'RL') then
      Result := UnRunLength(Result)
    { Crypt without anything else changes nothing }
    else if Name <> 'Crypt' then
    begin
      { JPEG, fax and the like: the caller gets the data as they are }
      Rest := Name;
      Exit;
    end;
    { only Flate and LZW have a predictor }
    if ((Name[1] = 'F') or (Name[1] = 'L')) and
      (Param('Predictor', 1) > 1) then
      Result := UnPredict(Result, Param('Predictor', 1), Param('Colors', 1),
        Param('BitsPerComponent', 8), Param('Columns', 1));
  end;
end;

{ ---- the file and its objects ---- }

constructor TPdfReader.Create(const FileName: string);
var
  F: TFileStream;
begin
  inherited Create;
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    if F.Size > High(Integer) - 16 then
      raise EPdf.Create('the file is too large');
    SetLength(FData, F.Size);
    if FData <> '' then
      F.ReadBuffer(FData[1], Length(FData));
  finally
    F.Free;
  end;
  Open;
end;

constructor TPdfReader.CreateFromBytes(const Data: TByteArray);
begin
  inherited Create;
  SetLength(FData, Length(Data));
  if Data <> nil then
    Move(Data[0], FData[1], Length(Data));
  Open;
end;

destructor TPdfReader.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FFonts) do
    FFonts[I].Free;
  inherited Destroy;
end;

{ finds the table of objects and reads the trailer; when that does not work,
  all objects are looked for one by one }
procedure TPdfReader.Open;
var
  P, I: Integer;
  At: Int64;
  L: TLexer;
begin
  FTrailer.Kind := pkDict;
  { some programs write other things in front of the head }
  P := Pos('%PDF-', Copy(FData, 1, 4096));
  if P = 0 then
    raise EPdf.Create('this is no PDF');
  { the offsets count from here }
  if P > 1 then
    Delete(FData, 1, P - 1);
  { the version, such as 1.7 }
  FVersion := Trim(Copy(FData, 6, 3));
  P := 0;
  { the file ends with startxref and the offset of the newest table }
  for I := Length(FData) - 9 downto Max(1, Length(FData) - 4096) do
    if (FData[I] = 's') and (Copy(FData, I, 9) = 'startxref') then
    begin
      P := I;
      Break;
    end;
  try
    if P > 0 then
    begin
      L.Data := FData;
      L.P := P + 9;
      if L.Whole(At) then
        ReadXref(At);
    end;
    { without a catalog that leads to the pages, the table was wrong }
    if Item(Item(FTrailer, 'Root'), 'Pages').Kind <> pkDict then
      Rebuild;
  except
    on E: EPdf do
      Rebuild;
  end;
  { a newer version may stand in the catalog }
  if Item(Item(FTrailer, 'Root'), 'Version').Kind = pkName then
    FVersion := Item(Item(FTrailer, 'Root'), 'Version').Text;
end;

{ remembers where an object is. How: 1 for an offset in the file, 2 for a
  place in a stream that holds several objects (Where is the number of that
  stream, Index the place in it) }
procedure TPdfReader.Note(Number: Int64; How: Byte; Where: Int64;
  Index: Integer; Replace: Boolean);
var
  N: Integer;
begin
  if (Number < 0) or (Number > MAX_NUMBER) then
    Exit;
  { the list grows by doubling, up to the largest number allowed }
  N := Length(FPlaces);
  if Number >= N then
  begin
    N := Max(Number + 1, Min(2 * N, MAX_NUMBER + 1));
    SetLength(FPlaces, N);
    SetLength(FObjects, N);
    SetLength(FState, N);
  end;
  { the newest table comes first }
  if (FPlaces[Number].How <> 0) and not Replace then
    Exit;
  FPlaces[Number].How := How;
  FPlaces[Number].Where := Where;
  FPlaces[Number].Index := Index;
end;

{ the trailer of an older table only fills in what the newer ones lack }
procedure TPdfReader.MergeTrailer(const Dict: TPdfValue);
var
  I: Integer;
begin
  for I := 0 to High(Dict.Keys) do
    if FTrailer.Item(Dict.Keys[I]).Kind = pkNull then
      SetItem(FTrailer, Dict.Keys[I], Dict.Values[I]);
end;

{ reads the table at an offset, and then all older ones to which each table
  points as Prev }
procedure TPdfReader.ReadXref(At: Int64);
var
  L: TLexer;
  Seen: TInt64Array;
  First, Count, Offset, Generation: Int64;
  I: Integer;
  Dict, V: TPdfValue;
begin
  Seen := nil;
  repeat
    { a table that points back to a newer one would go on for ever }
    for I := 0 to High(Seen) do
      if Seen[I] = At then
        Exit;
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := At;
    if (At < 0) or (At >= Length(FData)) then
      raise EPdf.Create('the table is not where it should be');
    L.Data := FData;
    { offsets count from 0, the string from 1 }
    L.P := At + 1;
    L.Skip;
    { the old way: a table as text, in sections of first number and count,
      with ten digits of offset, five of generation, and n or f }
    if L.AtWord('xref') then
    begin
      Inc(L.P, 4);
      while L.Whole(First) do
      begin
        if not L.Whole(Count) then
          raise EPdf.Create('the table is damaged');
        while Count > 0 do
        begin
          if not (L.Whole(Offset) and L.Whole(Generation)) then
            raise EPdf.Create('the table is damaged');
          L.Skip;
          { f is an object that was deleted }
          if L.AtWord('n') then
            Note(First, 1, Offset, 0, False);
          { over the letter n or f }
          Inc(L.P);
          Inc(First);
          Dec(Count);
        end;
      end;
      L.Skip;
      if not L.AtWord('trailer') then
        raise EPdf.Create('there is no trailer');
      { behind the word trailer }
      Inc(L.P, 7);
      Dict := L.Next;
      { for programs that know the new way: a stream besides the table }
      V := Dict.Item('XRefStm');
      if (V.Kind = pkInt) and (V.Int > 0) and (V.Int < Length(FData)) then
      begin
        I := V.Int + 1;
        ReadXrefStream(ObjectAt(I, -1));
      end;
    end
    else
    begin
      { the new way: the table is a stream, and its dictionary is the trailer
        }
      I := At + 1;
      Dict := ObjectAt(I, -1);
      ReadXrefStream(Dict);
    end;
    MergeTrailer(Dict);
    V := Dict.Item('Prev');
    { without Prev this was the first version of the file }
    if V.Kind <> pkInt then
      Exit;
    At := V.Int;
  until False;
end;

{ a table in binary: three numbers for each object, whose widths in bytes are
  in W }
procedure TPdfReader.ReadXrefStream(const Stream: TPdfValue);
var
  Widths, Index, First: TPdfValue;
  W: array[0..2] of Integer;
  Data, Rest: string;
  I, K, B, P, Size: Integer;
  Number, Count: Int64;
  Fields: array[0..2] of Int64;
begin
  Widths := Stream.Item('W');
  if (Stream.Kind <> pkStream) or (Length(Widths.Items) < 3) then
    raise EPdf.Create('the table is damaged');
  Size := 0;
  for I := 0 to 2 do
  begin
    if (Widths.Items[I].Int < 0) or (Widths.Items[I].Int > 8) then
      raise EPdf.Create('the table is damaged');
    W[I] := Widths.Items[I].Int;
    Inc(Size, W[I]);
  end;
  if Size = 0 then
    raise EPdf.Create('the table is damaged');
  Data := Decode(Stream, Rest);
  { Index lists the sections as first number and count; without it there is
    one, from 0 to Size }
  Index := Stream.Item('Index');
  if Index.Kind <> pkArray then
  begin
    First := Nothing;
    First.Kind := pkInt;
    Index.Kind := pkArray;
    SetLength(Index.Items, 2);
    Index.Items[0] := First;
    Index.Items[1] := Stream.Item('Size');
  end;
  P := 1;
  for K := 0 to Length(Index.Items) div 2 - 1 do
  begin
    Number := Index.Items[2 * K].Int;
    Count := Index.Items[2 * K + 1].Int;
    while (Count > 0) and (P + Size - 1 <= Length(Data)) do
    begin
      for I := 0 to 2 do
      begin
        Fields[I] := 0;
        for B := 1 to W[I] do
        begin
          { the mask keeps wide fields from running over into the sign }
          Fields[I] := (Fields[I] and $7FFFFFFFFFFFFF) shl 8 or
            Ord(Data[P]);
          Inc(P);
        end;
      end;
      { a kind of width 0 is always 1, an ordinary object }
      if W[0] = 0 then
        Fields[0] := 1;
      { kind 0 is a deleted object; 1 has an offset; 2 the number of a stream
        and the place in it }
      if Fields[0] = 1 then
        Note(Number, 1, Fields[1], 0, False)
      else if (Fields[0] = 2) and (Fields[2] <= MAX_NUMBER) then
        Note(Number, 2, Fields[1], Fields[2], False);
      Inc(Number);
      Dec(Count);
    end;
  end;
end;

{ the last way out when the table is missing or wrong }
{ goes through the whole file and looks for 12 0 obj }
procedure TPdfReader.Rebuild;
var
  P, Q, I, K: Integer;
  Number, Count: Int64;
  L: TLexer;
  V: TPdfValue;
  Text, Rest: string;
begin
  { a second time would find the same again }
  if FRebuilt then
    raise EPdf.Create('the file is damaged');
  FRebuilt := True;
  FPlaces := nil;
  FObjects := nil;
  FState := nil;
  FTrailer := Nothing;
  FTrailer.Kind := pkDict;
  L.Data := FData;
  { the letters obj with a blank or a digit in front }
  for P := 4 to Length(FData) - 2 do
    if (FData[P] = 'o') and (FData[P + 1] = 'b') and
      (FData[P + 2] = 'j') and (FData[P - 1] in SPACES + ['0'..'9']) then
    begin
      { back over the generation and the number }
      Q := P - 1;
      while (Q > 1) and (FData[Q] in SPACES) do
        Dec(Q);
      if not (FData[Q] in ['0'..'9']) then
        Continue;
      while (Q > 1) and (FData[Q] in ['0'..'9']) do
        Dec(Q);
      if not (FData[Q] in SPACES) then
        Continue;
      while (Q > 1) and (FData[Q] in SPACES) do
        Dec(Q);
      if not (FData[Q] in ['0'..'9']) then
        Continue;
      while (Q > 1) and (FData[Q - 1] in ['0'..'9']) do
        Dec(Q);
      L.P := Q;
      if L.Whole(Number) then
        { a later object of the same number replaces the earlier one }
        Note(Number, 1, Q - 1, 0, True);
    end
    else if (FData[P] = 't') and (Copy(FData, P, 7) = 'trailer') then
    begin
      L.P := P + 7;
      V := L.Next;
      { the last one is the newest }
      for I := 0 to High(V.Keys) do
        SetItem(FTrailer, V.Keys[I], V.Values[I]);
    end;
  { objects inside of streams, and trailers that are streams }
  for I := 0 to High(FPlaces) do
    if FPlaces[I].How = 1 then
    begin
      { an object that cannot be read is passed over; the others may be fine }
      try
        V := ReadObject(I);
      except
        on E: EPdf do
          Continue;
      end;
      Text := V.Item('Type').Text;
      { where tables are streams, their dictionary is the trailer }
      if Text = 'XRef' then
        MergeTrailer(V)
      { without any trailer the catalog itself shows the way }
      else if Text = 'Catalog' then
      begin
        if FTrailer.Item('Root').Kind = pkNull then
          SetItem(FTrailer, 'Root', V);
      end
      { a stream full of objects begins with pairs of number and offset }
      else if Text = 'ObjStm' then
      begin
        L.Data := Decode(V, Rest);
        L.P := 1;
        Count := Min(Item(V, 'N').Int, MAX_NUMBER);
        for K := 0 to Count - 1 do
        begin
          if not L.Whole(Number) then
            Break;
          { these do not replace an object that stands in the file itself }
          Note(Number, 2, I, K, False);
          if not L.Whole(Number) then
            Break;
        end;
      end;
    end;
end;

{ 12 0 obj ... endobj at the place P; Expected is -1 for any number }
function TPdfReader.ObjectAt(var P: Integer; Expected: Int64): TPdfValue;
var
  L: TLexer;
  Number, Generation: Int64;
  Size: TPdfValue;
  Start, I: Integer;
begin
  L.Data := FData;
  L.P := P;
  if not (L.Whole(Number) and L.Whole(Generation)) then
    raise EPdf.Create('there is no object');
  L.Skip;
  { the table may point to a wrong place, so the number is checked }
  if not L.AtWord('obj') or ((Expected >= 0) and (Number <> Expected)) then
    raise EPdf.Create('there is another object');
  Inc(L.P, 3);
  { the value of the object; only a dictionary can have a stream behind it }
  Result := L.Next;
  if Result.Kind = pkDict then
  begin
    L.Skip;
    if L.AtWord('stream') then
    begin
      { a line feed, or a carriage return and a line feed, belongs to the word
        stream }
      Inc(L.P, 6);
      if (L.P <= Length(FData)) and (FData[L.P] = #13) then
        Inc(L.P);
      if (L.P <= Length(FData)) and (FData[L.P] = #10) then
        Inc(L.P);
      Start := L.P;
      Result.Kind := pkStream;
      { the length can itself be a reference to another object }
      Size := Resolve(Result.Item('Length'));
      if (Size.Kind = pkInt) and (Size.Int >= 0) and
        (Start + Size.Int <= Length(FData)) then
      begin
        L.P := Start + Size.Int;
        L.Skip;
        { the length counts only if endstream follows; otherwise it is not
          trusted }
        if L.AtWord('endstream') then
        begin
          Result.Text := Copy(FData, Start, Size.Int);
          P := L.P + 9;
          Exit;
        end;
      end;
      { the length is wrong: look for the end }
      I := Pos('endstream', FData, Start);
      if I = 0 then
        I := Length(FData) + 1;
      P := I + 9;
      { the line end in front of endstream is not part of the data }
      if (I > Start) and (FData[I - 1] = #10) then
        Dec(I);
      if (I > Start) and (FData[I - 1] = #13) then
        Dec(I);
      Result.Text := Copy(FData, Start, I - Start);
      Exit;
    end;
  end;
  P := L.P;
end;

{ an object by its number. FState: 0 not read, 1 being read now, 2 read;
  objects are kept, so that each is unpacked once }
function TPdfReader.ReadObject(Number: Int64): TPdfValue;
var
  P, K, Count: Integer;
  Stream: TPdfValue;
  L: TLexer;
  Rest: string;
  Found, Offset, First: Int64;
begin
  Result := Nothing;
  if (Number < 0) or (Number > High(FPlaces)) then
    Exit;
  if FState[Number] = 2 then
    Exit(FObjects[Number]);
  { for example a length that lies in the stream it belongs to }
  if FState[Number] = 1 then
    raise EPdf.Create('an object needs itself');
  FState[Number] := 1;
  try
    case FPlaces[Number].How of
      1:
        if FPlaces[Number].Where < Length(FData) then
        begin
          P := FPlaces[Number].Where + 1;
          Result := ObjectAt(P, Number);
        end;
      2:
        { packed with others: the stream is read first, then the object in it
          }
        begin
          Stream := ReadObject(FPlaces[Number].Where);
          if Stream.Kind <> pkStream then
            raise EPdf.Create('the stream of an object is missing');
          L.Data := Decode(Stream, Rest);
          L.P := 1;
          { First is where the objects begin, behind the list of numbers and
            offsets }
          First := Item(Stream, 'First').Int;
          Count := Min(Item(Stream, 'N').Int, MAX_NUMBER);
          { all of them at once, so that it is unpacked only once }
          for K := 0 to Count - 1 do
          begin
            if not (L.Whole(Found) and L.Whole(Offset)) then
              Break;
            P := L.P;
            { only those that this stream really holds; a newer version of an
              object may be somewhere else }
            if (Found <= High(FPlaces)) and (FPlaces[Found].How = 2) and
              (FPlaces[Found].Where = FPlaces[Number].Where) and
              (FState[Found] <> 2) and
              (First + Offset < Length(L.Data)) then
            begin
              L.P := First + Offset + 1;
              FObjects[Found] := L.Next;
              FState[Found] := 2;
            end;
            L.P := P;
          end;
          { null if the stream did not have it }
          Result := FObjects[Number];
        end;
    else
    end;
  except
    { so that a second try is not taken for a circle }
    FState[Number] := 0;
    raise;
  end;
  if High(FObjects) >= Number then
  begin
    FObjects[Number] := Result;
    FState[Number] := 2;
  end;
end;

{ follows references until there is a value; some point to another reference }
function TPdfReader.Resolve(const V: TPdfValue): TPdfValue;
var
  N: Integer;
begin
  Result := V;
  N := 0;
  while Result.Kind = pkRef do
  begin
    Inc(N);
    if N > 20 then
      raise EPdf.Create('an object needs itself');
    Result := ReadObject(Result.Int);
  end;
end;

{ a member with its references followed, both to the dictionary and to the
  value }
function TPdfReader.Item(const Dict: TPdfValue; const Key: string):
  TPdfValue;
begin
  Result := Resolve(Resolve(Dict).Item(Key));
end;

{ ---- texts ---- }

{ not UTF8Encode, which gives a text of another code page on Windows }
function Utf8Of(Code: Integer): string;
begin
  if Code < $80 then
    Result := Chr(Code)
  else if Code < $800 then
    Result := Chr($C0 or Code shr 6) + Chr($80 or Code and $3F)
  else if Code < $10000 then
    Result := Chr($E0 or Code shr 12) + Chr($80 or Code shr 6 and $3F) +
      Chr($80 or Code and $3F)
  else
    Result := Chr($F0 or Code shr 18) + Chr($80 or Code shr 12 and $3F) +
      Chr($80 or Code shr 6 and $3F) + Chr($80 or Code and $3F);
end;

{ from First on, two bytes for each half }
function OfUtf16(const S: string; First: Integer; Big: Boolean): string;
var
  I, Code, Before: Integer;
begin
  Result := '';
  Before := 0;
  I := First;
  while I < Length(S) do
  begin
    if Big then
      Code := Ord(S[I]) shl 8 or Ord(S[I + 1])
    else
      Code := Ord(S[I + 1]) shl 8 or Ord(S[I]);
    Inc(I, 2);
    { characters beyond $FFFF are written as two halves }
    if (Code >= $D800) and (Code < $DC00) then
    begin
      Before := Code;
      Continue;
    end;
    if (Code >= $DC00) and (Code < $E000) then
    begin
      if Before = 0 then
        Continue;
      Code := $10000 + (Before - $D800) shl 10 + Code - $DC00;
    end;
    Before := 0;
    Result := Result + Utf8Of(Code);
  end;
end;

{ a text of the metadata, in UTF-8 }
{ two bytes at the start tell the code: UTF-16 with the high or the low byte
  first, or UTF-8; without them it is the table of the standard }
function ReadableText(const S: string): string;
var
  I: Integer;
begin
  if Copy(S, 1, 2) = #$FE#$FF then
    Exit(OfUtf16(S, 3, True));
  if Copy(S, 1, 2) = #$FF#$FE then
    Exit(OfUtf16(S, 3, False));
  if Copy(S, 1, 3) = #$EF#$BB#$BF then
    Exit(Copy(S, 4, Length(S)));
  Result := '';
  for I := 1 to Length(S) do
    { codes without a character have 0 in the table }
    if (PDF_DOC[Ord(S[I])] <> 0) or (S[I] = #0) then
      Result := Result + Utf8Of(PDF_DOC[Ord(S[I])]);
end;

{ D:20240131120000+01'00' in UTC; everything behind the year may be missing }
function PdfDate(const Text: string; out Time: TDateTime): Boolean;
var
  Date, Clock, Zone: TDateTime;
  P: Integer;
  Sign: Char;

  { two digits, or Default at the end }
  function Two(Default: Integer): Integer;
  begin
    if (P > Length(Text)) or not (Text[P] in ['0'..'9']) then
      Exit(Default);
    Result := StrToIntDef(Copy(Text, P, 2), -1);
    Inc(P, 2);
  end;

var
  Year, Month, Day, Hour, Minute, Second: Integer;
begin
  Time := 0;
  P := 1;
  if Copy(Text, 1, 2) = 'D:' then
    P := 3;
  Year := StrToIntDef(Copy(Text, P, 4), -1);
  Inc(P, 4);
  { the first of January, and midnight, if nothing is said }
  Month := Two(1);
  Day := Two(1);
  Hour := Two(0);
  Minute := Two(0);
  Second := Two(0);
  Result := (Year > 0) and (Month > 0) and (Day > 0) and (Hour >= 0) and
    (Minute >= 0) and (Second >= 0);
  if Result then
    { this also refuses the 13th month }
    Result := TryEncodeDate(Year, Month, Day, Date) and
      TryEncodeTime(Hour, Minute, Second, 0, Clock);
  if not Result then
    Exit;
  { Z or nothing at all means UTC }
  Zone := 0;
  if P <= Length(Text) then
  begin
    Sign := Text[P];
    Inc(P);
    if Sign in ['+', '-'] then
    begin
      Hour := Two(0);
      { an apostrophe stands between hours and minutes of the zone }
      if (P <= Length(Text)) and (Text[P] = '''') then
        Inc(P);
      Minute := Two(0);
      if (Hour < 0) or (Minute < 0) then
        Exit(False);
      Zone := (Hour * 60 + Minute) / 1440;
      if Sign = '-' then
        Zone := -Zone;
    end;
  end;
  { the zone is ahead of UTC, so it is taken off }
  Time := Date + Clock - Zone;
end;

{ ---- what the file says about itself ---- }

{ encrypted files are recognized, but not read }
function TPdfReader.Encrypted: Boolean;
begin
  Result := Item(FTrailer, 'Encrypt').Kind = pkDict;
end;

procedure TPdfReader.NeedClear;
begin
  if Encrypted then
    raise EPdf.Create('the file is encrypted');
end;

{ what the author and the program wrote about the file, all as text }
function TPdfReader.Info: TPdfFacts;
var
  Dict, V: TPdfValue;
  I: Integer;
begin
  NeedClear;
  Result := Default(TPdfFacts);
  Dict := Item(FTrailer, 'Info');
  for I := 0 to High(Dict.Keys) do
  begin
    V := Resolve(Dict.Values[I]);
    case V.Kind of
      pkText: AddFact(Result, Dict.Keys[I], ReadableText(V.Text));
      pkName: AddFact(Result, Dict.Keys[I], V.Text);
      pkInt: AddFact(Result, Dict.Keys[I], IntToStr(V.Int));
      pkBool: AddFact(Result, Dict.Keys[I], BoolToStr(V.Int = 1, 'True',
        'False'));
    else
    end;
  end;
end;

{ the newer form of the same facts, as XML in a stream }
function TPdfReader.XmpText: string;
var
  V: TPdfValue;
  Rest: string;
begin
  NeedClear;
  V := Item(Item(FTrailer, 'Root'), 'Metadata');
  Result := '';
  if V.Kind = pkStream then
    Result := Decode(V, Rest);
end;

const
  SPACES_OF_NAMES: array[0..8, 0..1] of string = (
    ('http://purl.org/dc/elements/1.1/', 'dc'),
    ('http://ns.adobe.com/xap/1.0/', 'xmp'),
    ('http://ns.adobe.com/xap/1.0/mm/', 'xmpMM'),
    ('http://ns.adobe.com/xap/1.0/rights/', 'xmpRights'),
    ('http://ns.adobe.com/pdf/1.3/', 'pdf'),
    ('http://ns.adobe.com/pdfx/1.3/', 'pdfx'),
    ('http://www.aiim.org/pdfa/ns/id/', 'pdfaid'),
    ('http://ns.adobe.com/photoshop/1.0/', 'photoshop'),
    ('http://prismstandard.org/namespaces/basic/2.0/', 'prism'));
  RDF = '{http://www.w3.org/1999/02/22-rdf-syntax-ns#}';

{ programs may choose any prefix, so the address decides, not the prefix }
{ a name with the address of its space becomes a short one: dc:title }
function ShortName(const Tag: string): string;
var
  I, P: Integer;
  Space: string;
begin
  Result := Tag;
  P := Pos('}', Tag);
  if P = 0 then
    Exit;
  Space := Copy(Tag, 2, P - 2);
  for I := 0 to High(SPACES_OF_NAMES) do
    if SPACES_OF_NAMES[I, 0] = Space then
      Exit(SPACES_OF_NAMES[I, 1] + ':' + Copy(Tag, P + 1, Length(Tag)));
end;

{ the facts in the XMP as a list of short names and values }
function TPdfReader.Xmp: TPdfFacts;
var
  Text, Value: string;
  Root, Field: TElement;
  Blocks, Rows: TElementArray;
  I, K, N: Integer;
  Keys: TStringArray;
begin
  Result := Default(TPdfFacts);
  Text := XmpText;
  { packets are filled up with blanks and sometimes zeros }
  while (Text <> '') and (Text[Length(Text)] in SPACES) do
    SetLength(Text, Length(Text) - 1);
  if Text = '' then
    Exit;
  try
    Root := ElemTree.FromString(Text);
  except
    on E: Exception do
      raise EPdf.Create('the XMP is damaged: ' + E.Message);
  end;
  try
    { the facts stand in Description, as attributes or as elements }
    Blocks := Root.Iter(RDF + 'Description');
    for I := 0 to High(Blocks) do
    begin
      Keys := Blocks[I].Keys;
      for K := 0 to High(Keys) do
        { attributes of RDF itself, such as about, are no facts }
        if Copy(Keys[K], 1, Length(RDF)) <> RDF then
          AddFact(Result, ShortName(Keys[K]), Blocks[I].Get(Keys[K]));
      for K := 0 to Blocks[I].Len - 1 do
      begin
        Field := Blocks[I].Items[K];
        { lists of authors or keywords have an li for each entry }
        Rows := Field.Iter(RDF + 'li');
        Value := Field.Text;
        for N := 0 to High(Rows) do
          if N = 0 then
            Value := Rows[N].Text
          else
            Value := Value + '; ' + Rows[N].Text;
        AddFact(Result, ShortName(Field.Tag), Trim(Value));
      end;
    end;
  finally
    Root.Free;
  end;
end;

{ how the viewer should show the pages, such as TwoColumnLeft }
function TPdfReader.PageLayout: string;
begin
  Result := Item(Item(FTrailer, 'Root'), 'PageLayout').Text;
end;

{ ---- pages ---- }

{ goes through the tree of pages. Inherited_ holds what the nodes above hand
  down, Seen their numbers }
procedure TPdfReader.WalkPages(const Node: TPdfValue; const Inherited_:
  TPdfValue; Depth: Integer; var Seen: TInt64Array);
const
  PASSED_ON: array[0..3] of string = ('Resources', 'MediaBox', 'CropBox',
    'Rotate');
var
  Dict, Kids, Own: TPdfValue;
  I, N: Integer;
begin
  if Depth > MAX_DEPTH then
    raise EPdf.Create('the pages are nested too deeply');
  { a node that is among its own ancestors would never end }
  if Node.Kind = pkRef then
  begin
    for I := 0 to High(Seen) do
      if Seen[I] = Node.Int then
        Exit;
    SetLength(Seen, Depth + 1);
    Seen[Depth] := Node.Int;
  end;
  Dict := Resolve(Node);
  if Dict.Kind <> pkDict then
    Exit;
  { what this node says itself goes before what comes from above }
  Own := Inherited_;
  for I := 0 to High(PASSED_ON) do
    if Dict.Item(PASSED_ON[I]).Kind <> pkNull then
      SetItem(Own, PASSED_ON[I], Dict.Item(PASSED_ON[I]));
  Kids := Item(Dict, 'Kids');
  { a node with children is no page itself }
  if Kids.Kind = pkArray then
  begin
    for I := 0 to High(Kids.Items) do
    begin
      { only those above, so that a page may come twice }
      SetLength(Seen, Min(Length(Seen), Depth + 1));
      WalkPages(Kids.Items[I], Own, Depth + 1, Seen);
    end;
    Exit;
  end;
  { a page gets everything that was handed down, so later code need not look
    up }
  for I := 0 to High(Own.Keys) do
    SetItem(Dict, Own.Keys[I], Own.Values[I]);
  N := Length(FPages);
  if N >= MAX_NUMBER then
    raise EPdf.Create('there are too many pages');
  SetLength(FPages, N + 1);
  FPages[N] := Dict;
end;

{ the tree is read once, when the first page is asked for }
procedure TPdfReader.FindPages;
var
  Start: TPdfValue;
  Seen: TInt64Array;
begin
  if FHavePages then
    Exit;
  FPages := nil;
  Seen := nil;
  Start := Nothing;
  Start.Kind := pkDict;
  WalkPages(Item(FTrailer, 'Root').Item('Pages'), Start, 0, Seen);
  FHavePages := True;
end;

function TPdfReader.PageCount: Integer;
begin
  FindPages;
  Result := Length(FPages);
end;

procedure CheckPage(Reader: TPdfReader; Page: Integer);
begin
  if (Page < 0) or (Page >= Reader.PageCount) then
    raise EPdf.CreateFmt('there is no page %d', [Page]);
end;

{ the size in points, 72 to an inch, as the reader sees it }
procedure TPdfReader.PageSize(Page: Integer; out Width, Height: Double);
var
  Box: TPdfValue;
  Swap: Double;
begin
  CheckPage(Self, Page);
  Box := Item(FPages[Page], 'MediaBox');
  if Length(Box.Items) <> 4 then
    raise EPdf.Create('the page has no size');
  { the corners may be written in any order }
  Width := Abs(Resolve(Box.Items[2]).Num - Resolve(Box.Items[0]).Num);
  Height := Abs(Resolve(Box.Items[3]).Num - Resolve(Box.Items[1]).Num);
  { a page on its side has width and height swapped }
  if Item(FPages[Page], 'Rotate').Int mod 180 <> 0 then
  begin
    Swap := Width;
    Width := Height;
    Height := Swap;
  end;
end;

{ the drawing commands of a page; they may be spread over several streams, and
  a word never goes from one into the next }
function TPdfReader.Contents(const Page: TPdfValue): string;
var
  V: TPdfValue;
  I: Integer;
  Rest: string;
begin
  Result := '';
  V := Item(Page, 'Contents');
  if V.Kind = pkStream then
    Result := Decode(V, Rest)
  else
    for I := 0 to High(V.Items) do
      Result := Result + Decode(Resolve(V.Items[I]), Rest) + #10;
end;

{ ---- fonts ---- }

{ the character for the name of a glyph, such as eacute; 0 if unknown }
function GlyphCode(const Name: string): Integer;
var
  L, H, M, C: Integer;
  S: string;
begin
  { the table is sorted by name, so half of it is dropped at each step }
  L := 0;
  H := High(GLYPHS);
  while L <= H do
  begin
    M := (L + H) div 2;
    C := CompareStr(GLYPHS[M].Name, Name);
    if C = 0 then
      Exit(GLYPHS[M].Code);
    if C < 0 then
      L := M + 1
    else
      H := M - 1;
  end;
  { uni20AC, u1F600, or a name with an ending such as a.sc }
  Result := 0;
  { the ending only names a variant of the same letter }
  if Pos('.', Name) > 1 then
    Exit(GlyphCode(Copy(Name, 1, Pos('.', Name) - 1)));
  S := '';
  if (Copy(Name, 1, 3) = 'uni') and (Length(Name) >= 7) then
    S := Copy(Name, 4, 4)
  else if (Copy(Name, 1, 1) = 'u') and (Length(Name) in [5..7]) then
    S := Copy(Name, 2, 6);
  if S <> '' then
    Result := StrToIntDef('$' + S, 0);
  if Result > $10FFFF then
    Result := 0;
end;

{ a small program in the file says which text each code stands for. Only two
  of its commands matter }
procedure TPdfFont.LoadToUnicode(const Code: string);
var
  L: TLexer;
  A, B, C: TPdfValue;
  Text: string;

  { a code of one or two bytes as a number }
  function CodeOf(const S: string): Integer;
  var
    I: Integer;
  begin
    Result := 0;
    for I := 1 to Min(Length(S), 2) do
      Result := Result shl 8 or Ord(S[I]);
  end;

  { the text is in UTF-16 and may have several letters, as for the ligature fi
    }
  procedure Put(At: Integer; const S: string);
  begin
    if At <= High(FLetters) then
      FLetters[At] := OfUtf16(S, 1, True);
  end;

var
  I, First, Last: Integer;
begin
  L.Data := Code;
  L.P := 1;
  repeat
    A := L.Next;
    if A.Kind = pkEnd then
      Exit;
    if A.Kind <> pkWord then
      Continue;
    { single codes: pairs of code and text }
    if A.Text = 'beginbfchar' then
      repeat
        A := L.Next;
        if A.Kind <> pkText then
          Break;
        B := L.Next;
        if B.Kind = pkText then
          Put(CodeOf(A.Text), B.Text);
      until False
    { ranges: first code, last code, and the text of the first or a list }
    else if A.Text = 'beginbfrange' then
      repeat
        A := L.Next;
        if A.Kind <> pkText then
          Break;
        B := L.Next;
        C := L.Next;
        First := CodeOf(A.Text);
        Last := Min(CodeOf(B.Text), High(FLetters));
        if C.Kind = pkArray then
        begin
          for I := First to Last do
            if I - First <= High(C.Items) then
              Put(I, C.Items[I - First].Text);
        end
        else if (C.Kind = pkText) and (C.Text <> '') then
        begin
          Text := C.Text;
          for I := First to Last do
          begin
            Put(I, Text);
            { the last byte counts up }
            Text[Length(Text)] := Chr((Ord(Text[Length(Text)]) + 1) and
              255);
            if (Text[Length(Text)] = #0) and (Length(Text) > 1) then
              Text[Length(Text) - 1] :=
                Chr((Ord(Text[Length(Text) - 1]) + 1) and 255);
          end;
        end;
      until False;
  until False;
end;

{ a font with one byte for each letter: 256 letters and widths }
procedure TPdfFont.LoadSimple(Reader: TPdfReader; const Dict: TPdfValue);
var
  Encoding, V, One: TPdfValue;
  Base, Name: string;
  I, Code, First: Integer;
  Bold: Boolean;
begin
  SetLength(FLetters, 256);
  SetLength(FWidths, 256);
  { the encoding is a name, or a dictionary with a base and changes to it }
  Encoding := Reader.Item(Dict, 'Encoding');
  Base := Encoding.Text;
  if Encoding.Kind = pkDict then
    Base := Reader.Item(Encoding, 'BaseEncoding').Text;
  Name := Reader.Item(Dict, 'BaseFont').Text;
  { their codes are no letters }
  { Symbol and Dingbats have tables of their own, which are not here }
  if (Pos('Symbol', Name) = 0) and (Pos('Dingbats', Name) = 0) then
    for I := 0 to 255 do
    begin
      if Base = 'WinAnsiEncoding' then
        Code := WIN_ANSI[I]
      else if Base = 'MacRomanEncoding' then
        Code := MAC_ROMAN[I]
      else
        Code := STANDARD[I];
      if Code >= 32 then
        FLetters[I] := Utf8Of(Code);
    end;
  { the changes: a number sets the code, and each name after it takes the next
    }
  V := Reader.Item(Encoding, 'Differences');
  Code := 0;
  for I := 0 to High(V.Items) do
  begin
    One := Reader.Resolve(V.Items[I]);
    if One.Kind = pkInt then
      Code := One.Int and 255
    else if (One.Kind = pkName) and (Code <= 255) then
    begin
      First := GlyphCode(One.Text);
      { a glyph without a known name gives no text, rather than a wrong one }
      FLetters[Code] := '';
      if First > 0 then
        FLetters[Code] := Utf8Of(First);
      Inc(Code);
    end;
  end;
  { the widths }
  V := Reader.Item(Dict, 'Widths');
  { in thousandths of the size of the font }
  if V.Kind = pkArray then
  begin
    First := Reader.Item(Dict, 'FirstChar').Int and 255;
    for I := 0 to 255 do
      if (I >= First) and (I - First <= High(V.Items)) then
        FWidths[I] := Reader.Resolve(V.Items[I - First]).Num / 1000
      { codes outside of the list have the width that the font names for them
        }
      else
        FWidths[I] := Reader.Item(Reader.Item(Dict, 'FontDescriptor'),
          'MissingWidth').Num / 1000;
    { of a Type 3 font they are in units of its own }
    { the first number of its matrix turns them into the usual ones }
    if Reader.Item(Dict, 'Subtype').Text = 'Type3' then
    begin
      One := Reader.Item(Dict, 'FontMatrix');
      if Length(One.Items) = 6 then
        for I := 0 to 255 do
          FWidths[I] := FWidths[I] * 1000 *
            Abs(Reader.Resolve(One.Items[0]).Num);
    end;
    Exit;
  end;
  { one of the 14 fonts that every reader knows, so the file has no widths;
    the tables have those of Helvetica and Times }
  Bold := Pos('Bold', Name) > 0;
  for I := 0 to 255 do
  begin
    { 556 is that of most digits and letters of Helvetica }
    Code := 556;
    { every letter of Courier has the same width }
    if Pos('Courier', Name) > 0 then
      Code := 600
    else if I in [32..126] then
      if (Pos('Times', Name) > 0) and Bold then
        Code := TIMES_BOLD[I]
      else if Pos('Times', Name) > 0 then
        Code := TIMES[I]
      else if Bold then
        Code := HELVETICA_BOLD[I]
      else
        Code := HELVETICA[I];
    FWidths[I] := Code / 1000;
  end;
end;

{ a font with two bytes for each letter, as for Chinese, or for any font that
  was cut down to the letters in use }
procedure TPdfFont.LoadWide(Reader: TPdfReader; const Dict: TPdfValue);
var
  Below, V, Second: TPdfValue;
  I, K, First, Last: Integer;
  Default: Double;
begin
  FWide := True;
  { every code has a place; what no table names stays empty }
  SetLength(FLetters, 65536);
  SetLength(FWidths, 65536);
  Below := Reader.Item(Dict, 'DescendantFonts');
  if Below.Items <> nil then
    Below := Reader.Resolve(Below.Items[0]);
  { 1000 is the usual width when DW is missing }
  Default := 1;
  if Reader.Item(Below, 'DW').Kind in [pkInt, pkReal] then
    Default := Reader.Item(Below, 'DW').Num / 1000;
  for I := 0 to High(FWidths) do
    FWidths[I] := Default;
  { a first code with a list of widths, or first code, last code and one width
    for all }
  { 3 [500 600] or 5 9 500 }
  V := Reader.Item(Below, 'W');
  I := 0;
  while I + 1 <= High(V.Items) do
  begin
    First := Reader.Resolve(V.Items[I]).Int and $FFFF;
    Second := Reader.Resolve(V.Items[I + 1]);
    if Second.Kind = pkArray then
    begin
      for K := 0 to High(Second.Items) do
        if First + K <= $FFFF then
          FWidths[First + K] := Reader.Resolve(Second.Items[K]).Num / 1000;
      Inc(I, 2);
    end
    else
    begin
      if I + 2 > High(V.Items) then
        Break;
      Last := Second.Int and $FFFF;
      for K := First to Last do
        FWidths[K] := Reader.Resolve(V.Items[I + 2]).Num / 1000;
      Inc(I, 3);
    end;
  end;
end;

procedure TPdfFont.Load(Reader: TPdfReader; const Dict: TPdfValue);
var
  Map: TPdfValue;
  Rest: string;
begin
  if Reader.Item(Dict, 'Subtype').Text = 'Type0' then
    LoadWide(Reader, Dict)
  else
    LoadSimple(Reader, Dict);
  { the table with the texts goes before what the encoding says }
  Map := Reader.Item(Dict, 'ToUnicode');
  if Map.Kind = pkStream then
    LoadToUnicode(Reader.Decode(Map, Rest));
end;

{ the font of a name in the resources; those with a number are kept, since
  most pages use the same ones }
function TPdfReader.FontFor(const Resources: TPdfValue; const Name: string):
  TPdfFont;
var
  V: TPdfValue;
  Number: Int64;
  I: Integer;
begin
  { the reference itself is needed, so it is not followed yet }
  V := Item(Resources, 'Font').Item(Name);
  Number := -1;
  if V.Kind = pkRef then
  begin
    Number := V.Int;
    for I := 0 to High(FFonts) do
      if FFontOf[I] = Number then
        Exit(FFonts[I]);
  end;
  Result := TPdfFont.Create;
  { this list frees it }
  I := Length(FFonts);
  SetLength(FFonts, I + 1);
  SetLength(FFontOf, I + 1);
  FFonts[I] := Result;
  FFontOf[I] := Number;
  Result.Load(Self, Resolve(V));
end;

{ ---- the text of a page ---- }

{ adds a piece of text. The file has places, not lines and blanks, so these
  are worked out from the gaps }
procedure TTextOutput.Put(const S: string; X, Y, EndX, Size: Double);
begin
  if S = '' then
    Exit;
  if HasLast then
    { another height by more than half a letter, or a jump back to the left: a
      new line }
    if (Abs(Y - LastY) > 0.5 * Size) or (X < LastX - Size) then
    begin
      if (Text <> '') and (Text[Length(Text)] <> #10) then
        Text := Text + #10;
    end
    { a gap of more than a sixth of the size is a blank that was not written }
    else if (X > LastX + 0.17 * Size) and (Text <> '') and
      not (Text[Length(Text)] in [' ', #10]) and (S[1] <> ' ') then
      Text := Text + ' ';
  Text := Text + S;
  HasLast := True;
  LastX := EndX;
  LastY := Y;
end;

{ carries out the drawing commands, as far as they place text. Forms inside of
  a page come here again }
procedure TPdfReader.Draw(const Code: string; const Resources: TPdfValue;
  const Start: TMatrix; Depth: Integer; Output: TObject);
type
  { what q saves and Q brings back; M is the matrix from the drawing to the
    page }
  TState = record
    M: TMatrix;
    Font: TPdfFont;
    Size, Leading, CharGap, WordGap, Stretch, Rise: Double;
  end;
var
  S: TState;
  Saved: array of TState;
  Text, Line: TMatrix;
  Args: array of TPdfValue;
  L: TLexer;
  V, Form, Inner: TPdfValue;
  I, P: Integer;
  Rest: string;

  { the product of two matrices of six numbers: A first, then B. The last two
    are the shift }
  function Times(const A, B: TMatrix): TMatrix;
  begin
    Result[0] := A[0] * B[0] + A[1] * B[2];
    Result[1] := A[0] * B[1] + A[1] * B[3];
    Result[2] := A[2] * B[0] + A[3] * B[2];
    Result[3] := A[2] * B[1] + A[3] * B[3];
    Result[4] := A[4] * B[0] + A[5] * B[2] + B[4];
    Result[5] := A[4] * B[1] + A[5] * B[3] + B[5];
  end;

  { an argument of the command; 0 if it is missing }
  function Arg(N: Integer): Double;
  begin
    Result := 0;
    if N <= High(Args) then
      Result := Args[N].Num;
    { nobody means such places, and they would not fit }
    if Abs(Result) > 1E9 then
      Result := 0;
  end;

  { the matrix that only moves }
  function Shift(X, Y: Double): TMatrix;
  begin
    Result[0] := 1;
    Result[1] := 0;
    Result[2] := 0;
    Result[3] := 1;
    Result[4] := X;
    Result[5] := Y;
  end;

  function SixArgs: TMatrix;
  var
    K: Integer;
  begin
    for K := 0 to 5 do
      Result[K] := Arg(K);
  end;

  { shows a piece of text and moves on by its width }
  procedure Show(const Bytes: string);
  var
    K, Step, Letter: Integer;
    Words: string;
    Width, X, Y, EndX, Across, Scale, Height: Double;
    M: TMatrix;
  begin
    if S.Font = nil then
      Exit;
    Step := 1;
    if S.Font.FWide then
      Step := 2;
    Words := '';
    Width := 0;
    K := 1;
    { letters and widths are added up over the whole piece }
    while K + Step - 1 <= Length(Bytes) do
    begin
      Letter := Ord(Bytes[K]);
      if Step = 2 then
        Letter := Letter shl 8 or Ord(Bytes[K + 1]);
      Inc(K, Step);
      Words := Words + S.Font.FLetters[Letter];
      { each letter: its width, and the extra gap set by Tc }
      Width := Width + S.Font.FWidths[Letter] * S.Size + S.CharGap;
      { only the blank of one byte gets the gap between words }
      if (Step = 1) and (Letter = 32) then
        Width := Width + S.WordGap;
    end;
    Width := Width * S.Stretch;
    { where it stands, seen along the line of the text }
    M := Times(Text, S.M);
    { how much the matrix stretches along the line and across it }
    Scale := Sqrt(M[0] * M[0] + M[1] * M[1]);
    Height := Sqrt(M[2] * M[2] + M[3] * M[3]);
    if Scale > 1E-9 then
    begin
      X := M[4] + S.Rise * M[2];
      Y := M[5] + S.Rise * M[3];
      { the place in a system that is turned with the text, so that text on
        its side has lines, too }
      Across := (Y * M[0] - X * M[1]) / Scale;
      X := (X * M[0] + Y * M[1]) / Scale;
      EndX := X + Width * Scale;
      TTextOutput(Output).Put(Words, X, Across, EndX,
        Max(Abs(S.Size) * Height, 1E-3));
    end;
    { the next piece starts where this one ends }
    Text := Times(Shift(Width, 0), Text);
  end;

  { the start of a line counts from the start of the last one, not from the
    end of its text }
  procedure NewLine(X, Y: Double);
  begin
    Line := Times(Shift(X, Y), Line);
    Text := Line;
  end;

  { a picture inside of the commands; its bytes must not be read as commands }
  { BI ... ID data EI: over the data }
  procedure SkipImage;
  var
    K: Integer;
  begin
    repeat
      V := L.Next;
    until (V.Kind = pkEnd) or ((V.Kind = pkWord) and (V.Text = 'ID'));
    K := L.P;
    while K < Length(Code) do
    { EI only counts with blanks around it, because the two letters can be in
      the data }
    begin
      if (Code[K] = 'E') and (Code[K + 1] = 'I') and
        (Code[K - 1] in SPACES) and
        ((K + 2 > Length(Code)) or (Code[K + 2] in SPACES)) then
        Break;
      Inc(K);
    end;
    L.P := K + 2;
  end;

begin
  { a form that draws itself would never end }
  if Depth > 10 then
    Exit;
  S := Default(TState);
  S.M := Start;
  S.Stretch := 1;
  Text := Shift(0, 0);
  Line := Text;
  Saved := nil;
  Args := nil;
  L.Data := Code;
  L.P := 1;
  { values are gathered until a word comes: that is the command for them }
  repeat
    V := L.Next;
    if V.Kind = pkEnd then
      Break;
    { no command has more than 64 arguments that matter }
    if V.Kind <> pkWord then
    begin
      if Length(Args) < 64 then
      begin
        SetLength(Args, Length(Args) + 1);
        Args[High(Args)] := V;
      end;
      Continue;
    end;
    { the commands are in the standard under "Operator Summary"; those that
      draw lines or set colours have no text and are passed over }
    case V.Text of
      'q':
        if Length(Saved) < 1000 then
        begin
          SetLength(Saved, Length(Saved) + 1);
          Saved[High(Saved)] := S;
        end;
      'Q':
        if Saved <> nil then
        begin
          S := Saved[High(Saved)];
          SetLength(Saved, Length(Saved) - 1);
        end;
      'cm': S.M := Times(SixArgs, S.M);
      'BT':
        begin
          Text := Shift(0, 0);
          Line := Text;
        end;
      { name and size of the font }
      'Tf':
        if Length(Args) >= 2 then
        begin
          S.Font := FontFor(Resources, Args[0].Text);
          S.Size := Arg(1);
        end;
      { gaps, stretching in percent, height of a line, and raised text }
      'Tc': S.CharGap := Arg(0);
      'Tw': S.WordGap := Arg(0);
      'Tz': S.Stretch := Arg(0) / 100;
      'TL': S.Leading := Arg(0);
      'Ts': S.Rise := Arg(0);
      { sets the matrix of the text, and the start of the line with it }
      'Tm':
        begin
          Line := SixArgs;
          Text := Line;
        end;
      'Td': NewLine(Arg(0), Arg(1));
      { moves on, and takes the step as the height of a line }
      'TD':
        begin
          S.Leading := -Arg(1);
          NewLine(Arg(0), Arg(1));
        end;
      'T*': NewLine(0, -S.Leading);
      'Tj':
        if Args <> nil then
          Show(Args[0].Text);
      { the next line, and shows a text }
      '''':
        begin
          NewLine(0, -S.Leading);
          if Args <> nil then
            Show(Args[0].Text);
        end;
      { the same, and sets both gaps first }
      '"':
        if Length(Args) >= 3 then
        begin
          S.WordGap := Arg(0);
          S.CharGap := Arg(1);
          NewLine(0, -S.Leading);
          Show(Args[2].Text);
        end;
      { texts with corrections between them, in thousandths of the size; a
        positive one moves back }
      'TJ':
        if Args <> nil then
          for I := 0 to High(Args[0].Items) do
            if Args[0].Items[I].Kind = pkText then
              Show(Args[0].Items[I].Text)
            else if Abs(Args[0].Items[I].Num) < 1E9 then
              Text := Times(Shift(-Args[0].Items[I].Num / 1000 * S.Size *
                S.Stretch, 0), Text);
      { draws a form or a picture by name; only a form can have text }
      'Do':
        if Args <> nil then
        begin
          Form := Resolve(Item(Resources, 'XObject').Item(Args[0].Text));
          if Item(Form, 'Subtype').Text = 'Form' then
          begin
            { its matrix is applied before that of the page }
            V := Item(Form, 'Matrix');
            { SixArgs reads from Args, so the matrix goes there }
            Args := nil;
            for P := 0 to High(V.Items) do
            begin
              SetLength(Args, P + 1);
              Args[P] := Resolve(V.Items[P]);
            end;
            Inner := Item(Form, 'Resources');
            { old files leave them out and mean those of the page }
            if Inner.Kind <> pkDict then
              Inner := Resources;
            if Length(Args) = 6 then
              Draw(Decode(Form, Rest), Inner, Times(SixArgs, S.M),
                Depth + 1, Output)
            else
              Draw(Decode(Form, Rest), Inner, S.M, Depth + 1, Output);
          end;
        end;
      { pictures inside of the commands }
      'BI': SkipImage;
    else
    end;
    Args := nil;
  until False;
end;

function TPdfReader.PageText(Page: Integer): string;
const
  AS_IT_IS: TMatrix = (1, 0, 0, 1, 0, 0);
var
  Output: TTextOutput;
begin
  NeedClear;
  CheckPage(Self, Page);
  Output := TTextOutput.Create;
  try
    Draw(Contents(FPages[Page]), Item(FPages[Page], 'Resources'), AS_IT_IS,
      0, Output);
    Result := Output.Text;
  finally
    Output.Free;
  end;
end;

{ ---- the pictures of a page ---- }

{ four bytes, high byte first, as PNG wants them }
function BigEndian32(N: Int64): string;
begin
  Result := Chr(N shr 24 and 255) + Chr(N shr 16 and 255) +
    Chr(N shr 8 and 255) + Chr(N and 255);
end;

function ToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ Kind: 0 for grey, 2 for colours, 3 for a palette }
{ packs pixels as a PNG, which needs nothing but Deflate and a check sum }
function MakePng(Width, Height, Bits, Kind: Integer; const Palette, Pixels:
  string): TByteArray;

  { length, name, content, and the check sum over name and content }
  function Chunk(const Name, Data: string): string;
  begin
    Result := BigEndian32(Length(Data)) + Name + Data +
      BigEndian32(GzipX.Crc32Of(ToBytes(Name + Data)));
  end;

var
  Row, I, Colors: Integer;
  Size: Int64;
  Lines, S: string;
begin
  Colors := 1;
  if Kind = 2 then
    Colors := 3;
  { most of a picture has to be there, or its size is wrong }
  Size := Int64(Width) * Colors * Bits div 8 + 1;
  if (Width < 1) or (Height < 1) or (Size > MAX_SIZE) or
    (Size * Height > 16 * Int64(Length(Pixels)) + 65536) then
    raise EPdf.Create('a picture is damaged');
  { rows end at a full byte }
  Row := (Width * Colors * Bits + 7) div 8;
  { each row gets a 0 in front: no predictor }
  Lines := StringOfChar(#0, Height * (Row + 1));
  for I := 0 to Height - 1 do
    { rows that the file lacks stay black }
    if (I + 1) * Row <= Length(Pixels) then
      Move(Pixels[I * Row + 1], Lines[I * (Row + 1) + 2], Row);
  { the head: size, bits, kind, and zeros for packing, filter and interlacing
    }
  S := #$89'PNG'#13#10#26#10 + Chunk('IHDR', BigEndian32(Width) +
    BigEndian32(Height) + Chr(Bits) + Chr(Kind) + #0#0#0);
  if Kind = 3 then
    { at most 256 colours }
    S := S + Chunk('PLTE', Copy(Palette, 1, 768));
  Result := ToBytes(S + Chunk('IDAT', Deflated(Lines)) + Chunk('IEND', ''));
end;

{ a rough conversion without a colour profile: each ink takes away its light,
  and black takes from all of it }
{ four colours of ink as red, green and blue }
function InkToLight(const S: string): string;
var
  I, K, Left: Integer;
begin
  Result := StringOfChar(#0, Length(S) div 4 * 3);
  for I := 0 to Length(S) div 4 - 1 do
  begin
    Left := 255 - Ord(S[4 * I + 4]);
    for K := 1 to 3 do
      Result[3 * I + K] := Chr((255 - Ord(S[4 * I + K])) * Left div 255);
  end;
end;

{ a picture as a file: packed ones stay as they are, and all others become a
  PNG }
function TPdfReader.MakeImage(const Name: string; const Stream: TPdfValue):
  TPdfImage;
var
  Data, Rest, Palette, Space: string;
  V, Colors: TPdfValue;
  Bits, N, I: Integer;

  { how many numbers a colour has; 0 if it is not known }
  function Parts(const Space: TPdfValue; Depth: Integer): Integer;
  var
    Name: string;
  begin
    Result := 0;
    Name := Space.Text;
    if Space.Kind = pkArray then
    begin
      if Space.Items = nil then
        Exit;
      Name := Resolve(Space.Items[0]).Text;
      { a profile says how many colours it has }
      if (Name = 'ICCBased') and (Length(Space.Items) > 1) then
        Exit(Item(Space.Items[1], 'N').Int and 255);
    end;
    case Name of
      'DeviceGray', 'CalGray', 'G': Result := 1;
      'DeviceRGB', 'CalRGB', 'RGB': Result := 3;
      'DeviceCMYK', 'CMYK': Result := 4;
    else
    end;
  end;

begin
  Result := Default(TPdfImage);
  Result.Name := Name;
  Result.Width := Item(Stream, 'Width').Int and $FFFFFF;
  Result.Height := Item(Stream, 'Height').Int and $FFFFFF;
  Data := Decode(Stream, Rest);
  { what the filters left over is a format of its own, and only gets its
    ending }
  case Rest of
    'DCTDecode', 'DCT': Result.Extension := 'jpg';
    'JPXDecode': Result.Extension := 'jp2';
    'CCITTFaxDecode', 'CCF': Result.Extension := 'fax';
    'JBIG2Decode': Result.Extension := 'jb2';
  else
    if Rest <> '' then
      raise EPdf.Create('a filter that is not known: ' + Rest);
  end;
  if Rest <> '' then
  begin
    Result.Data := ToBytes(Data);
    Exit;
  end;
  Result.Extension := 'png';
  Bits := Item(Stream, 'BitsPerComponent').Int and 255;
  Colors := Item(Stream, 'ColorSpace');
  { a mask has one bit for each pixel and no colours }
  if Item(Stream, 'ImageMask').Int = 1 then
  begin
    Bits := 1;
    N := 1;
  end
  else
    N := Parts(Colors, 0);
  Palette := '';
  Space := '';
  { a palette: Indexed, the space of its colours, the last number, and the
    colours }
  if (Colors.Kind = pkArray) and (Length(Colors.Items) = 4) then
    Space := Resolve(Colors.Items[0]).Text;
  { the pixels are numbers in the palette, which PNG can do as well }
  if (Space = 'Indexed') or (Space = 'I') then
  begin
    N := Parts(Resolve(Colors.Items[1]), 0);
    V := Resolve(Colors.Items[3]);
    Palette := V.Text;
    if V.Kind = pkStream then
      Palette := Decode(V, Rest);
    { PNG only takes red, green and blue in a palette }
    if N = 4 then
      Palette := InkToLight(Palette)
    else if N = 1 then
    begin
      Space := Palette;
      Palette := '';
      for I := 1 to Length(Space) do
        Palette := Palette + StringOfChar(Space[I], 3);
    end;
    if (N = 0) or (Palette = '') or not (Bits in [1, 2, 4, 8]) then
      raise EPdf.Create('a palette that is not known');
    Result.Data := MakePng(Result.Width, Result.Height, Bits, 3, Palette,
      Data);
    Exit;
  end;
  { ink becomes light, because PNG has no ink }
  if (N = 4) and (Bits = 8) then
  begin
    Data := InkToLight(Data);
    N := 3;
  end;
  if not (Bits in [1, 2, 4, 8, 16]) or not (N in [1, 3]) or
    { PNG has no colours with less than 8 bits each }
    ((N = 3) and (Bits < 8)) then
    raise EPdf.Create('colours that are not known');
  { the range can be turned around }
  { 1 for black instead of white }
  V := Item(Stream, 'Decode');
  if (Length(V.Items) >= 2) and
    (Resolve(V.Items[0]).Num > Resolve(V.Items[1]).Num) then
    for I := 1 to Length(Data) do
      Data[I] := Chr(255 - Ord(Data[I]));
  if N = 3 then
    Result.Data := MakePng(Result.Width, Result.Height, Bits, 2, '', Data)
  else
    Result.Data := MakePng(Result.Width, Result.Height, Bits, 0, '', Data);
end;

{ gathers the pictures of a page, and of the forms on it }
procedure TPdfReader.CollectImages(const Resources: TPdfValue; Depth:
  Integer; var List: TPdfImages);
var
  Objects, V: TPdfValue;
  I: Integer;
  Kind: string;
begin
  if Depth > 10 then
    Exit;
  Objects := Item(Resources, 'XObject');
  for I := 0 to High(Objects.Keys) do
  begin
    V := Resolve(Objects.Values[I]);
    Kind := Item(V, 'Subtype').Text;
    if Kind = 'Image' then
    begin
      SetLength(List, Length(List) + 1);
      List[High(List)] := MakeImage(Objects.Keys[I], V);
    end
    else if Kind = 'Form' then
      CollectImages(Item(V, 'Resources'), Depth + 1, List);
  end;
end;

function TPdfReader.PageImages(Page: Integer): TPdfImages;
begin
  NeedClear;
  CheckPage(Self, Page);
  Result := nil;
  CollectImages(Item(FPages[Page], 'Resources'), 0, Result);
end;

end.
