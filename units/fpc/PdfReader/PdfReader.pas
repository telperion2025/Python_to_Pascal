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
  zlib;

{$I pdf_tables.inc}

const
  MAX_DEPTH = 200;
  { of one stream }
  MAX_SIZE = 512 * 1024 * 1024;
  MAX_NUMBER = 10000000;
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

function Nothing: TPdfValue;
begin
  Result := Default(TPdfValue);
end;

function TPdfValue.Item(const Key: string): TPdfValue;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    if Keys[I] = Key then
      Exit(Values[I]);
  Result := Nothing;
end;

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
    end;
    D := HexDigit(Data[P]);
    Inc(P);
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
  if First >= 0 then
    Result := Result + Chr(First * 16);
end;

function TLexer.Whole(out N: Int64): Boolean;
var
  Digits: Integer;
begin
  Skip;
  N := 0;
  Digits := 0;
  while (P <= Length(Data)) and (Data[P] in ['0'..'9']) and (Digits < 18) do
  begin
    N := N * 10 + Ord(Data[P]) - Ord('0');
    Inc(P);
    Inc(Digits);
  end;
  Result := Digits > 0;
end;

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
        if (P < Length(Data)) and (Data[P + 1] = '<') then
        begin
          Inc(P, 2);
          Result.Kind := pkDict;
          repeat
            Key := Next(Depth + 1);
            if (Key.Kind = pkEnd) or
              ((Key.Kind = pkWord) and (Key.Text = '>>')) then
              Exit;
            if Key.Kind <> pkName then
              Continue;
            Value := Next(Depth + 1);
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
    { some write --5 or 1.2-3 }
    while (Length(S) > 1) and (S[1] in ['+', '-']) and
      (S[2] in ['+', '-']) do
      Delete(S, 1, 1);
    D := 2;
    while (D <= Length(S)) and not (S[D] in ['+', '-']) do
      Inc(D);
    SetLength(S, D - 1);
    Val(S, Result.Num, Code);
    if Code <> 0 then
      Result.Num := 0;
    if (Pos('.', S) > 0) or (Abs(Result.Num) > 9E15) then
      Result.Kind := pkReal
    else
      Result.Kind := pkInt;
    if Abs(Result.Num) < 9E15 then
      Result.Int := Trunc(Result.Num);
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

procedure Append(var S: string; var Used: Integer; const Chunk;
  Size: Integer);
begin
  if Size <= 0 then
    Exit;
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
  Z: z_stream;
  Code, Used: Integer;
  Chunk: array[0..32767] of Byte;
begin
  Result := '';
  if S = '' then
    Exit;
  Used := 0;
  Z := Default(z_stream);
  if inflateInit(Z) <> Z_OK then
    raise EPdf.Create('zlib does not work');
  try
    Z.next_in := @S[1];
    Z.avail_in := Length(S);
    repeat
      Z.next_out := @Chunk[0];
      Z.avail_out := SizeOf(Chunk);
      Code := inflate(Z, Z_NO_FLUSH);
      Append(Result, Used, Chunk, SizeOf(Chunk) - Integer(Z.avail_out));
    until Code <> Z_OK;
  finally
    inflateEnd(Z);
  end;
  SetLength(Result, Used);
end;

function Deflated(const S: string): string;
var
  Z: z_stream;
  Code, Used: Integer;
  Chunk: array[0..32767] of Byte;
begin
  Result := '';
  Used := 0;
  Z := Default(z_stream);
  if deflateInit(Z, 9) <> Z_OK then
    raise EPdf.Create('zlib does not work');
  try
    if S <> '' then
      Z.next_in := @S[1];
    Z.avail_in := Length(S);
    repeat
      Z.next_out := @Chunk[0];
      Z.avail_out := SizeOf(Chunk);
      Code := deflate(Z, Z_FINISH);
      Append(Result, Used, Chunk, SizeOf(Chunk) - Integer(Z.avail_out));
    until Code <> Z_OK;
  finally
    deflateEnd(Z);
  end;
  SetLength(Result, Used);
end;

function UnLzw(const S: string; Early: Integer): string;
var
  Table: TStringArray;
  Bits, Have, Width, P, Code, Count, Used: Integer;
  Last, Entry: string;
begin
  Result := '';
  Used := 0;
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
    while (Have < Width) and (P <= Length(S)) do
    begin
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
    begin
      Width := 9;
      Count := 258;
      Last := '';
      Continue;
    end;
    if Code < Count then
      Entry := Table[Code]
    else if (Code = Count) and (Last <> '') then
      Entry := Last + Last[1]
    else
      Break;
    if Entry = '' then
      Break;
    Append(Result, Used, Entry[1], Length(Entry));
    if (Last <> '') and (Count < 4096) then
    begin
      Table[Count] := Last + Entry[1];
      Inc(Count);
      if (Count + Early >= 1 shl Width) and (Width < 12) then
        Inc(Width);
    end;
    Last := Entry;
  until False;
  SetLength(Result, Used);
end;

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
        if N = 0 then
          Result := Result + #0#0#0#0;
      '~': Break;
    else
    end;
  if N > 1 then
  begin
    for K := N to 4 do
      Value := Value * 85 + 84;
    for K := 3 downto 5 - N do
      Result := Result + Chr(Value shr (8 * K) and 255);
  end;
end;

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
function UnPredict(const S: string; Predictor, Colors, Bits, Columns:
  Integer): string;
var
  Row, Pixel, Rows, R, I, P, Q, A, B, C, V, PA, PB, PC: Integer;
  Kind: Byte;
begin
  if (Colors < 1) or (Colors > 32) or not (Bits in [1, 2, 4, 8, 16]) or
    (Columns < 1) or (Columns > MAX_NUMBER) then
    raise EPdf.Create('wrong parameters of a filter');
  Row := (Colors * Bits * Columns + 7) div 8;
  Pixel := Max(1, Colors * Bits div 8);
  if Predictor = 2 then
  begin
    Result := S;
    if Bits = 8 then
      for I := 0 to Length(S) - 1 do
        if I mod Row >= Pixel then
          Result[I + 1] := Chr((Ord(S[I + 1]) + Ord(Result[I + 1 - Pixel]))
            and 255);
    Exit;
  end;
  Rows := (Length(S) + Row) div (Row + 1);
  Result := StringOfChar(#0, Rows * Row);
  for R := 0 to Rows - 1 do
  begin
    P := R * (Row + 1) + 1;
    Q := R * Row;
    Kind := Ord(S[P]);
    for I := 1 to Row do
    begin
      if P + I > Length(S) then
        Break;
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
      case Kind of
        1: V := A;
        2: V := B;
        3: V := (A + B) div 2;
        4:
          begin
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
      Result[Q + I] := Chr((Ord(S[P + I]) + V) and 255);
    end;
  end;
end;

function TPdfReader.Decode(const Stream: TPdfValue; out Rest: string):
  string;
var
  Filters, Params, One, V: TPdfValue;
  I, N, Early: Integer;
  Name: string;
  L: TLexer;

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
    begin
      L.Data := Result;
      L.P := 1;
      Result := L.NextHex;
    end
    else if (Name = 'RunLengthDecode') or (Name = 'RL') then
      Result := UnRunLength(Result)
    else if Name <> 'Crypt' then
    begin
      Rest := Name;
      Exit;
    end;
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

procedure TPdfReader.Open;
var
  P, I: Integer;
  At: Int64;
  L: TLexer;
begin
  FTrailer.Kind := pkDict;
  P := Pos('%PDF-', Copy(FData, 1, 4096));
  if P = 0 then
    raise EPdf.Create('this is no PDF');
  { the offsets count from here }
  if P > 1 then
    Delete(FData, 1, P - 1);
  FVersion := Trim(Copy(FData, 6, 3));
  P := 0;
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

procedure TPdfReader.Note(Number: Int64; How: Byte; Where: Int64;
  Index: Integer; Replace: Boolean);
var
  N: Integer;
begin
  if (Number < 0) or (Number > MAX_NUMBER) then
    Exit;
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

procedure TPdfReader.MergeTrailer(const Dict: TPdfValue);
var
  I: Integer;
begin
  for I := 0 to High(Dict.Keys) do
    if FTrailer.Item(Dict.Keys[I]).Kind = pkNull then
      SetItem(FTrailer, Dict.Keys[I], Dict.Values[I]);
end;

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
    for I := 0 to High(Seen) do
      if Seen[I] = At then
        Exit;
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := At;
    if (At < 0) or (At >= Length(FData)) then
      raise EPdf.Create('the table is not where it should be');
    L.Data := FData;
    L.P := At + 1;
    L.Skip;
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
          if L.AtWord('n') then
            Note(First, 1, Offset, 0, False);
          Inc(L.P);
          Inc(First);
          Dec(Count);
        end;
      end;
      L.Skip;
      if not L.AtWord('trailer') then
        raise EPdf.Create('there is no trailer');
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
      I := At + 1;
      Dict := ObjectAt(I, -1);
      ReadXrefStream(Dict);
    end;
    MergeTrailer(Dict);
    V := Dict.Item('Prev');
    if V.Kind <> pkInt then
      Exit;
    At := V.Int;
  until False;
end;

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
          Fields[I] := (Fields[I] and $7FFFFFFFFFFFFF) shl 8 or
            Ord(Data[P]);
          Inc(P);
        end;
      end;
      if W[0] = 0 then
        Fields[0] := 1;
      if Fields[0] = 1 then
        Note(Number, 1, Fields[1], 0, False)
      else if (Fields[0] = 2) and (Fields[2] <= MAX_NUMBER) then
        Note(Number, 2, Fields[1], Fields[2], False);
      Inc(Number);
      Dec(Count);
    end;
  end;
end;

{ goes through the whole file and looks for 12 0 obj }
procedure TPdfReader.Rebuild;
var
  P, Q, I, K: Integer;
  Number, Count: Int64;
  L: TLexer;
  V: TPdfValue;
  Text, Rest: string;
begin
  if FRebuilt then
    raise EPdf.Create('the file is damaged');
  FRebuilt := True;
  FPlaces := nil;
  FObjects := nil;
  FState := nil;
  FTrailer := Nothing;
  FTrailer.Kind := pkDict;
  L.Data := FData;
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
      try
        V := ReadObject(I);
      except
        on E: EPdf do
          Continue;
      end;
      Text := V.Item('Type').Text;
      if Text = 'XRef' then
        MergeTrailer(V)
      else if Text = 'Catalog' then
      begin
        if FTrailer.Item('Root').Kind = pkNull then
          SetItem(FTrailer, 'Root', V);
      end
      else if Text = 'ObjStm' then
      begin
        L.Data := Decode(V, Rest);
        L.P := 1;
        Count := Min(Item(V, 'N').Int, MAX_NUMBER);
        for K := 0 to Count - 1 do
        begin
          if not L.Whole(Number) then
            Break;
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
  if not L.AtWord('obj') or ((Expected >= 0) and (Number <> Expected)) then
    raise EPdf.Create('there is another object');
  Inc(L.P, 3);
  Result := L.Next;
  if Result.Kind = pkDict then
  begin
    L.Skip;
    if L.AtWord('stream') then
    begin
      Inc(L.P, 6);
      if (L.P <= Length(FData)) and (FData[L.P] = #13) then
        Inc(L.P);
      if (L.P <= Length(FData)) and (FData[L.P] = #10) then
        Inc(L.P);
      Start := L.P;
      Result.Kind := pkStream;
      Size := Resolve(Result.Item('Length'));
      if (Size.Kind = pkInt) and (Size.Int >= 0) and
        (Start + Size.Int <= Length(FData)) then
      begin
        L.P := Start + Size.Int;
        L.Skip;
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
        begin
          Stream := ReadObject(FPlaces[Number].Where);
          if Stream.Kind <> pkStream then
            raise EPdf.Create('the stream of an object is missing');
          L.Data := Decode(Stream, Rest);
          L.P := 1;
          First := Item(Stream, 'First').Int;
          Count := Min(Item(Stream, 'N').Int, MAX_NUMBER);
          { all of them at once, so that it is unpacked only once }
          for K := 0 to Count - 1 do
          begin
            if not (L.Whole(Found) and L.Whole(Offset)) then
              Break;
            P := L.P;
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
          Result := FObjects[Number];
        end;
    else
    end;
  except
    FState[Number] := 0;
    raise;
  end;
  if High(FObjects) >= Number then
  begin
    FObjects[Number] := Result;
    FState[Number] := 2;
  end;
end;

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
    if (PDF_DOC[Ord(S[I])] <> 0) or (S[I] = #0) then
      Result := Result + Utf8Of(PDF_DOC[Ord(S[I])]);
end;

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
  Month := Two(1);
  Day := Two(1);
  Hour := Two(0);
  Minute := Two(0);
  Second := Two(0);
  Result := (Year > 0) and (Month > 0) and (Day > 0) and (Hour >= 0) and
    (Minute >= 0) and (Second >= 0);
  if Result then
    Result := TryEncodeDate(Year, Month, Day, Date) and
      TryEncodeTime(Hour, Minute, Second, 0, Clock);
  if not Result then
    Exit;
  Zone := 0;
  if P <= Length(Text) then
  begin
    Sign := Text[P];
    Inc(P);
    if Sign in ['+', '-'] then
    begin
      Hour := Two(0);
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
  Time := Date + Clock - Zone;
end;

{ ---- what the file says about itself ---- }

function TPdfReader.Encrypted: Boolean;
begin
  Result := Item(FTrailer, 'Encrypt').Kind = pkDict;
end;

procedure TPdfReader.NeedClear;
begin
  if Encrypted then
    raise EPdf.Create('the file is encrypted');
end;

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
    Blocks := Root.Iter(RDF + 'Description');
    for I := 0 to High(Blocks) do
    begin
      Keys := Blocks[I].Keys;
      for K := 0 to High(Keys) do
        if Copy(Keys[K], 1, Length(RDF)) <> RDF then
          AddFact(Result, ShortName(Keys[K]), Blocks[I].Get(Keys[K]));
      for K := 0 to Blocks[I].Len - 1 do
      begin
        Field := Blocks[I].Items[K];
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

function TPdfReader.PageLayout: string;
begin
  Result := Item(Item(FTrailer, 'Root'), 'PageLayout').Text;
end;

{ ---- pages ---- }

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
  Own := Inherited_;
  for I := 0 to High(PASSED_ON) do
    if Dict.Item(PASSED_ON[I]).Kind <> pkNull then
      SetItem(Own, PASSED_ON[I], Dict.Item(PASSED_ON[I]));
  Kids := Item(Dict, 'Kids');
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
  for I := 0 to High(Own.Keys) do
    SetItem(Dict, Own.Keys[I], Own.Values[I]);
  N := Length(FPages);
  if N >= MAX_NUMBER then
    raise EPdf.Create('there are too many pages');
  SetLength(FPages, N + 1);
  FPages[N] := Dict;
end;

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

procedure TPdfReader.PageSize(Page: Integer; out Width, Height: Double);
var
  Box: TPdfValue;
  Swap: Double;
begin
  CheckPage(Self, Page);
  Box := Item(FPages[Page], 'MediaBox');
  if Length(Box.Items) <> 4 then
    raise EPdf.Create('the page has no size');
  Width := Abs(Resolve(Box.Items[2]).Num - Resolve(Box.Items[0]).Num);
  Height := Abs(Resolve(Box.Items[3]).Num - Resolve(Box.Items[1]).Num);
  if Item(FPages[Page], 'Rotate').Int mod 180 <> 0 then
  begin
    Swap := Width;
    Width := Height;
    Height := Swap;
  end;
end;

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

function GlyphCode(const Name: string): Integer;
var
  L, H, M, C: Integer;
  S: string;
begin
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

procedure TPdfFont.LoadToUnicode(const Code: string);
var
  L: TLexer;
  A, B, C: TPdfValue;
  Text: string;

  function CodeOf(const S: string): Integer;
  var
    I: Integer;
  begin
    Result := 0;
    for I := 1 to Min(Length(S), 2) do
      Result := Result shl 8 or Ord(S[I]);
  end;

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
    if A.Text = 'beginbfchar' then
      repeat
        A := L.Next;
        if A.Kind <> pkText then
          Break;
        B := L.Next;
        if B.Kind = pkText then
          Put(CodeOf(A.Text), B.Text);
      until False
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

procedure TPdfFont.LoadSimple(Reader: TPdfReader; const Dict: TPdfValue);
var
  Encoding, V, One: TPdfValue;
  Base, Name: string;
  I, Code, First: Integer;
  Bold: Boolean;
begin
  SetLength(FLetters, 256);
  SetLength(FWidths, 256);
  Encoding := Reader.Item(Dict, 'Encoding');
  Base := Encoding.Text;
  if Encoding.Kind = pkDict then
    Base := Reader.Item(Encoding, 'BaseEncoding').Text;
  Name := Reader.Item(Dict, 'BaseFont').Text;
  { their codes are no letters }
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
      FLetters[Code] := '';
      if First > 0 then
        FLetters[Code] := Utf8Of(First);
      Inc(Code);
    end;
  end;
  { the widths }
  V := Reader.Item(Dict, 'Widths');
  if V.Kind = pkArray then
  begin
    First := Reader.Item(Dict, 'FirstChar').Int and 255;
    for I := 0 to 255 do
      if (I >= First) and (I - First <= High(V.Items)) then
        FWidths[I] := Reader.Resolve(V.Items[I - First]).Num / 1000
      else
        FWidths[I] := Reader.Item(Reader.Item(Dict, 'FontDescriptor'),
          'MissingWidth').Num / 1000;
    { of a Type 3 font they are in units of its own }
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
  Bold := Pos('Bold', Name) > 0;
  for I := 0 to 255 do
  begin
    Code := 556;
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

procedure TPdfFont.LoadWide(Reader: TPdfReader; const Dict: TPdfValue);
var
  Below, V, Second: TPdfValue;
  I, K, First, Last: Integer;
  Default: Double;
begin
  FWide := True;
  SetLength(FLetters, 65536);
  SetLength(FWidths, 65536);
  Below := Reader.Item(Dict, 'DescendantFonts');
  if Below.Items <> nil then
    Below := Reader.Resolve(Below.Items[0]);
  Default := 1;
  if Reader.Item(Below, 'DW').Kind in [pkInt, pkReal] then
    Default := Reader.Item(Below, 'DW').Num / 1000;
  for I := 0 to High(FWidths) do
    FWidths[I] := Default;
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
  Map := Reader.Item(Dict, 'ToUnicode');
  if Map.Kind = pkStream then
    LoadToUnicode(Reader.Decode(Map, Rest));
end;

function TPdfReader.FontFor(const Resources: TPdfValue; const Name: string):
  TPdfFont;
var
  V: TPdfValue;
  Number: Int64;
  I: Integer;
begin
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

procedure TTextOutput.Put(const S: string; X, Y, EndX, Size: Double);
begin
  if S = '' then
    Exit;
  if HasLast then
    if (Abs(Y - LastY) > 0.5 * Size) or (X < LastX - Size) then
    begin
      if (Text <> '') and (Text[Length(Text)] <> #10) then
        Text := Text + #10;
    end
    else if (X > LastX + 0.17 * Size) and (Text <> '') and
      not (Text[Length(Text)] in [' ', #10]) and (S[1] <> ' ') then
      Text := Text + ' ';
  Text := Text + S;
  HasLast := True;
  LastX := EndX;
  LastY := Y;
end;

procedure TPdfReader.Draw(const Code: string; const Resources: TPdfValue;
  const Start: TMatrix; Depth: Integer; Output: TObject);
type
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

  function Times(const A, B: TMatrix): TMatrix;
  begin
    Result[0] := A[0] * B[0] + A[1] * B[2];
    Result[1] := A[0] * B[1] + A[1] * B[3];
    Result[2] := A[2] * B[0] + A[3] * B[2];
    Result[3] := A[2] * B[1] + A[3] * B[3];
    Result[4] := A[4] * B[0] + A[5] * B[2] + B[4];
    Result[5] := A[4] * B[1] + A[5] * B[3] + B[5];
  end;

  function Arg(N: Integer): Double;
  begin
    Result := 0;
    if N <= High(Args) then
      Result := Args[N].Num;
    { nobody means such places, and they would not fit }
    if Abs(Result) > 1E9 then
      Result := 0;
  end;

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
    while K + Step - 1 <= Length(Bytes) do
    begin
      Letter := Ord(Bytes[K]);
      if Step = 2 then
        Letter := Letter shl 8 or Ord(Bytes[K + 1]);
      Inc(K, Step);
      Words := Words + S.Font.FLetters[Letter];
      Width := Width + S.Font.FWidths[Letter] * S.Size + S.CharGap;
      if (Step = 1) and (Letter = 32) then
        Width := Width + S.WordGap;
    end;
    Width := Width * S.Stretch;
    { where it stands, seen along the line of the text }
    M := Times(Text, S.M);
    Scale := Sqrt(M[0] * M[0] + M[1] * M[1]);
    Height := Sqrt(M[2] * M[2] + M[3] * M[3]);
    if Scale > 1E-9 then
    begin
      X := M[4] + S.Rise * M[2];
      Y := M[5] + S.Rise * M[3];
      Across := (Y * M[0] - X * M[1]) / Scale;
      X := (X * M[0] + Y * M[1]) / Scale;
      EndX := X + Width * Scale;
      TTextOutput(Output).Put(Words, X, Across, EndX,
        Max(Abs(S.Size) * Height, 1E-3));
    end;
    Text := Times(Shift(Width, 0), Text);
  end;

  procedure NewLine(X, Y: Double);
  begin
    Line := Times(Shift(X, Y), Line);
    Text := Line;
  end;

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
  repeat
    V := L.Next;
    if V.Kind = pkEnd then
      Break;
    if V.Kind <> pkWord then
    begin
      if Length(Args) < 64 then
      begin
        SetLength(Args, Length(Args) + 1);
        Args[High(Args)] := V;
      end;
      Continue;
    end;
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
      'Tf':
        if Length(Args) >= 2 then
        begin
          S.Font := FontFor(Resources, Args[0].Text);
          S.Size := Arg(1);
        end;
      'Tc': S.CharGap := Arg(0);
      'Tw': S.WordGap := Arg(0);
      'Tz': S.Stretch := Arg(0) / 100;
      'TL': S.Leading := Arg(0);
      'Ts': S.Rise := Arg(0);
      'Tm':
        begin
          Line := SixArgs;
          Text := Line;
        end;
      'Td': NewLine(Arg(0), Arg(1));
      'TD':
        begin
          S.Leading := -Arg(1);
          NewLine(Arg(0), Arg(1));
        end;
      'T*': NewLine(0, -S.Leading);
      'Tj':
        if Args <> nil then
          Show(Args[0].Text);
      '''':
        begin
          NewLine(0, -S.Leading);
          if Args <> nil then
            Show(Args[0].Text);
        end;
      '"':
        if Length(Args) >= 3 then
        begin
          S.WordGap := Arg(0);
          S.CharGap := Arg(1);
          NewLine(0, -S.Leading);
          Show(Args[2].Text);
        end;
      'TJ':
        if Args <> nil then
          for I := 0 to High(Args[0].Items) do
            if Args[0].Items[I].Kind = pkText then
              Show(Args[0].Items[I].Text)
            else if Abs(Args[0].Items[I].Num) < 1E9 then
              Text := Times(Shift(-Args[0].Items[I].Num / 1000 * S.Size *
                S.Stretch, 0), Text);
      'Do':
        if Args <> nil then
        begin
          Form := Resolve(Item(Resources, 'XObject').Item(Args[0].Text));
          if Item(Form, 'Subtype').Text = 'Form' then
          begin
            V := Item(Form, 'Matrix');
            Args := nil;
            for P := 0 to High(V.Items) do
            begin
              SetLength(Args, P + 1);
              Args[P] := Resolve(V.Items[P]);
            end;
            Inner := Item(Form, 'Resources');
            if Inner.Kind <> pkDict then
              Inner := Resources;
            if Length(Args) = 6 then
              Draw(Decode(Form, Rest), Inner, Times(SixArgs, S.M),
                Depth + 1, Output)
            else
              Draw(Decode(Form, Rest), Inner, S.M, Depth + 1, Output);
          end;
        end;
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
function MakePng(Width, Height, Bits, Kind: Integer; const Palette, Pixels:
  string): TByteArray;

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
  Row := (Width * Colors * Bits + 7) div 8;
  Lines := StringOfChar(#0, Height * (Row + 1));
  for I := 0 to Height - 1 do
    if (I + 1) * Row <= Length(Pixels) then
      Move(Pixels[I * Row + 1], Lines[I * (Row + 1) + 2], Row);
  S := #$89'PNG'#13#10#26#10 + Chunk('IHDR', BigEndian32(Width) +
    BigEndian32(Height) + Chr(Bits) + Chr(Kind) + #0#0#0);
  if Kind = 3 then
    S := S + Chunk('PLTE', Copy(Palette, 1, 768));
  Result := ToBytes(S + Chunk('IDAT', Deflated(Lines)) + Chunk('IEND', ''));
end;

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
  if Item(Stream, 'ImageMask').Int = 1 then
  begin
    Bits := 1;
    N := 1;
  end
  else
    N := Parts(Colors, 0);
  Palette := '';
  Space := '';
  if (Colors.Kind = pkArray) and (Length(Colors.Items) = 4) then
    Space := Resolve(Colors.Items[0]).Text;
  if (Space = 'Indexed') or (Space = 'I') then
  begin
    N := Parts(Resolve(Colors.Items[1]), 0);
    V := Resolve(Colors.Items[3]);
    Palette := V.Text;
    if V.Kind = pkStream then
      Palette := Decode(V, Rest);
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
  if (N = 4) and (Bits = 8) then
  begin
    Data := InkToLight(Data);
    N := 3;
  end;
  if not (Bits in [1, 2, 4, 8, 16]) or not (N in [1, 3]) or
    ((N = 3) and (Bits < 8)) then
    raise EPdf.Create('colours that are not known');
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
