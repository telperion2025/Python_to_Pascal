unit Exif;

{ Exif - what a camera wrote into a picture: its name, the time, the
  settings, and where it was.

    Info := Exif.ReadExif('image.jpg');
    WriteLn(Info.Get('Image Model'), ' ', Info.Get('EXIF ExposureTime'));
    if Info.Position(Latitude, Longitude) then
      WriteLn(Latitude:0:5, ' ', Longitude:0:5);

  Translated from the package ExifRead 3.5.1 (core/exif_header.py, tags and
  utils.py), BSD-3-Clause: see NOTICE.md and LICENSE-exifread.txt. It is
  what chapter 12 of the book "Python for Security and Networking" uses,
  next to pillow. The names of the tags are as they are there, a section and
  a name, and so is the text of the values.

  Adaptations:
  - Reads JPEG, TIFF, PNG, WebP and HEIC. In HEIC the data are found by the
    mark before them, not by the boxes of the file.
  - A number with a fraction is written as 1.5, where Python has (1.5,).
  - The tags of Windows, such as XPTitle, and a UserComment in Unicode are
    decoded to UTF-8 instead of being shown as bytes.
  - A file without EXIF gives a TExif without tags, and what is damaged is
    left out. Nothing is raised but by the file itself.
  - CleanJpeg, which removes all this before a picture is given away, is an
    addition.
  - Not here: the notes of the makers (MakerNote is there as bytes), the
    small picture inside, and XMP. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Math, PyTypes;

type
  EExif = class(Exception);

  TExifTag = record
    { Image, EXIF, GPS, Thumbnail, Interoperability }
    Section: string;
    { Make, DateTimeOriginal, or Tag 0x7777 if it has no name }
    Name: string;
    Id: Word;
    { the type of the field: 2 for a text, 5 for ratios and so on }
    Kind: Integer;
    { as a person wants to see it }
    Text: string;
    { the numbers, as fractions; Bottom is 1 for whole ones }
    Top, Bottom: TInt64Array;
    { for the types with fractions of their own, 11 and 12 }
    Floats: TDoubleArray;
    function Count: Integer;
    { NaN for a fraction with 0 at the bottom }
    function Number(I: Integer = 0): Double;
  end;

  TExif = record
    Tags: array of TExifTag;
    function Count: Integer;
    { the place of 'Image Make' in Tags, or -1 }
    function IndexOf(const FullName: string): Integer;
    { its Text }
    function Get(const FullName: string; const Default: string = ''):
      string;
    { in degrees, negative for south and west. False if it is not known }
    function Position(out Latitude, Longitude: Double): Boolean;
    { in metres above the sea }
    function Altitude(out Metres: Double): Boolean;
    { when the picture was taken, by the clock of the camera; False if it
      does not say }
    function TakenAt(out Time: TDateTime): Boolean;
  end;

function ReadExif(const FileName: string): TExif;
function ReadExifBytes(const Data: TByteArray): TExif;

{ a JPEG without EXIF, XMP, IPTC and comments; the picture itself and its
  colour profile stay as they are. Raises EExif if this is no JPEG }
function CleanJpeg(const Data: TByteArray): TByteArray;

implementation

{$I exif_tags.inc}

{ the mark in front of EXIF data in a JPEG }
const
  EXIF_MARK = 'Exif'#0#0;
  { a tag with more numbers than this is not read, as in exifread }
  MAX_NUMBERS = 1000;

type
  TReader = record
    Data: TByteArray;
    { where the TIFF inside begins, and the first byte after it }
    Start, Stop: Integer;
    Big: Boolean;
    { directories that were read, against going in circles }
    Seen: array of Int64;
    { whole numbers without and with a sign, and real ones, at an offset that
      counts from the start of the TIFF part }
    function U(Offset: Int64; Size: Integer): Int64;
    function S(Offset: Int64; Size: Integer): Int64;
    function F(Offset: Int64; Size: Integer): Double;
    function IsNew(Directory: Int64): Boolean;
  end;

{ ---- the bytes ---- }

{ whether the text S stands at the place P }
function MatchAt(const Data: TByteArray; P: Integer; const S: string):
  Boolean;
var
  I: Integer;
begin
  if (P < 0) or (P + Length(S) > Length(Data)) then
    Exit(False);
  for I := 1 to Length(S) do
    if Data[P + I - 1] <> Ord(S[I]) then
      Exit(False);
  Result := True;
end;

{ 0 outside of the file, as in exifread }
function TReader.U(Offset: Int64; Size: Integer): Int64;
var
  I: Integer;
begin
  Result := 0;
  { an offset from a damaged file can point anywhere }
  if (Offset < 0) or (Start + Offset + Size > Stop) then
    Exit;
  for I := 0 to Size - 1 do
    { cameras write either order; the header says which }
    if Big then
      Result := Result shl 8 or Data[Start + Offset + I]
    else
      Result := Result or Int64(Data[Start + Offset + I]) shl (8 * I);
end;

{ the same with a sign: from half of the range on it is negative }
function TReader.S(Offset: Int64; Size: Integer): Int64;
begin
  Result := U(Offset, Size);
  if (Size < 8) and (Result >= Int64(1) shl (8 * Size - 1)) then
    Result := Result - Int64(1) shl (8 * Size);
end;

{ a real number of 4 or 8 bytes; U has put the bytes in order }
function TReader.F(Offset: Int64; Size: Integer): Double;
var
  Bits: Int64;
  Low: UInt32;
  Small: Single;
begin
  { both sizes are copied bit by bit, not converted }
  Bits := U(Offset, Size);
  if Size = 8 then
    Move(Bits, Result, 8)
  else
  begin
    Low := UInt32(Bits);
    Move(Low, Small, 4);
    Result := Small;
  end;
end;

{ false when this directory was read before }
function TReader.IsNew(Directory: Int64): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Seen) do
    if Seen[I] = Directory then
      Exit(False);
  SetLength(Seen, Length(Seen) + 1);
  Seen[High(Seen)] := Directory;
  Result := True;
end;

{ ---- TExifTag and TExif ---- }

{ a tag has either fractions or real numbers, so one of the two is empty }
function TExifTag.Count: Integer;
begin
  Result := Max(Length(Top), Length(Floats));
end;

{ one value of a tag; a fraction is worked out here }
function TExifTag.Number(I: Integer): Double;
begin
  if (I < 0) or (I >= Count) then
    raise EExif.CreateFmt('%s has no number %d', [Name, I]);
  if Floats <> nil then
    Result := Floats[I]
  { 0/0 is what cameras write for "unknown" }
  else if Bottom[I] = 0 then
    Result := NaN
  else
    Result := Top[I] / Bottom[I];
end;

function TExif.Count: Integer;
begin
  Result := Length(Tags);
end;

{ FullName is the section, a blank and the name: Image Make }
function TExif.IndexOf(const FullName: string): Integer;
begin
  for Result := 0 to High(Tags) do
    if Tags[Result].Section + ' ' + Tags[Result].Name = FullName then
      Exit;
  Result := -1;
end;

function TExif.Get(const FullName: string; const Default: string): string;
var
  I: Integer;
begin
  I := IndexOf(FullName);
  if I < 0 then
    Result := Default
  else
    Result := Tags[I].Text;
end;

function TExif.Position(out Latitude, Longitude: Double): Boolean;

  { degrees, minutes and seconds as one number; Negative is the letter that
    stands for the south or the west }
  function Degrees(const What, Negative: string; out Value: Double):
    Boolean;
  var
    I, K: Integer;
    Part: Double;
  begin
    Value := 0;
    I := IndexOf('GPS ' + What);
    { without the reference one does not know which half of the world }
    if (I < 0) or (IndexOf('GPS ' + What + 'Ref') < 0) or
      (Tags[I].Count < 3) then
      Exit(False);
    { from the seconds up: each part is a sixtieth of the one before }
    for K := 2 downto 0 do
    begin
      Part := Tags[I].Number(K);
      if IsNan(Part) then
        Exit(False);
      Value := Value / 60 + Part;
    end;
    if Get('GPS ' + What + 'Ref') = Negative then
      Value := -Value;
    Result := True;
  end;

begin
  Longitude := 0;
  Result := Degrees('GPSLatitude', 'S', Latitude) and
    Degrees('GPSLongitude', 'W', Longitude);
end;

function TExif.Altitude(out Metres: Double): Boolean;
var
  I: Integer;
begin
  Metres := 0;
  I := IndexOf('GPS GPSAltitude');
  Result := (I >= 0) and (Tags[I].Count > 0);
  if Result then
    Result := not IsNan(Tags[I].Number);
  if not Result then
    Exit;
  { Ref 1 says that it is below the sea }
  Metres := Tags[I].Number;
  if Get('GPS GPSAltitudeRef') = '1' then
    Metres := -Metres;
end;

{ when the picture was taken, by the clock of the camera, so without a zone }
function TExif.TakenAt(out Time: TDateTime): Boolean;
var
  S: string;
  Date, Clock: TDateTime;

  function Part(P, Size: Integer): Integer;
  begin
    Result := StrToIntDef(Copy(S, P, Size), -1);
  end;

begin
  Time := 0;
  S := Get('EXIF DateTimeOriginal');
  { without the original time, the time of the last change is better than
    nothing }
  if S = '' then
    S := Get('Image DateTime');
  { 2002:10:28 11:05:09 }
  { cameras without a clock leave blanks or zeros here, which are no date }
  Result := (Length(S) >= 19) and (Part(1, 4) > 0) and (Part(6, 2) > 0) and
    (Part(9, 2) > 0) and (Part(12, 2) >= 0) and (Part(15, 2) >= 0) and
    (Part(18, 2) >= 0);
  if Result then
    { this also refuses the 30th of February }
    Result := TryEncodeDate(Part(1, 4), Part(6, 2), Part(9, 2), Date) and
      TryEncodeTime(Part(12, 2), Part(15, 2), Part(18, 2), 0, Clock);
  if Result then
    Time := Date + Clock;
end;

{ ---- the text of a value ---- }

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

{ texts of a fixed length are filled up with zeros or blanks }
function StripZeros(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] in [#0, ' ']) do
    Inc(A);
  while (B >= A) and (S[B] in [#0, ' ']) do
    Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

{ make_string }
function MakeString(const Values: TInt64Array; First: Integer): string;
var
  I: Integer;
  AllZero: Boolean;
begin
  Result := '';
  { only what can be printed, read as Latin-1 }
  for I := First to High(Values) do
    if (Values[I] >= 32) and (Values[I] < 256) then
      Result := Result + Utf8Of(Values[I]);
  { nothing to print: the numbers one after the other, or nothing if all are
    zero }
  if Result = '' then
  begin
    AllZero := True;
    for I := First to High(Values) do
    begin
      Result := Result + IntToStr(Values[I]);
      AllZero := AllZero and (Values[I] = 0);
    end;
    if AllZero then
      Result := '';
  end;
  Result := StripZeros(Result);
end;

{ the bytes come as numbers, two for each unit of UTF-16 }
function Utf16Text(const Values: TInt64Array; First: Integer; Big: Boolean):
  string;
var
  I, Code, High_: Integer;
begin
  Result := '';
  High_ := 0;
  I := First;
  while I + 1 <= High(Values) do
  begin
    if Big then
      Code := (Values[I] and 255) shl 8 or Values[I + 1] and 255
    else
      Code := (Values[I + 1] and 255) shl 8 or Values[I] and 255;
    Inc(I, 2);
    { two halves make one letter }
    if (Code >= $D800) and (Code < $DC00) then
    begin
      { the first half is kept until the second comes }
      High_ := Code;
      Continue;
    end;
    if (Code >= $DC00) and (Code < $E000) then
    begin
      { a second half without a first is left out }
      if High_ = 0 then
        Continue;
      Code := $10000 + (High_ - $D800) shl 10 + Code - $DC00;
    end;
    High_ := 0;
    Result := Result + Utf8Of(Code);
  end;
  Result := StripZeros(Result);
end;

{ make_string_uc: the first 8 bytes name the code }
function CommentText(const Values: TInt64Array; Big: Boolean): string;
var
  Code: string;
begin
  { the code is a name with zeros behind it: ASCII, JIS, UNICODE or nothing }
  Code := UpperCase(MakeString(Copy(Values, 0, 8), 0));
  if (Code = 'UNICODE') and (Length(Values) > 8) then
    Result := Utf16Text(Values, 8, Big)
  else if (Code = 'ASCII') or (Code = 'JIS') or (Code = '') or
    (Code = 'UNICODE') then
    Result := MakeString(Values, 8)
  else
    { no name that is known, so the first 8 bytes belong to the text }
    Result := MakeString(Values, 0);
end;

{ one value as text: a real number, a whole one, or a fraction such as 1/125 }
function NumberText(const Tag: TExifTag; I: Integer): string;
begin
  if Tag.Floats <> nil then
  begin
    { six digits, and then without the zeros at the end }
    Str(Tag.Floats[I]:0:6, Result);
    while Result[Length(Result)] = '0' do
      SetLength(Result, Length(Result) - 1);
    if Result[Length(Result)] = '.' then
      SetLength(Result, Length(Result) - 1);
  end
  else if Tag.Bottom[I] = 1 then
    Result := IntToStr(Tag.Top[I])
  else
    Result := IntToStr(Tag.Top[I]) + '/' + IntToStr(Tag.Bottom[I]);
end;

{ one value as it is, several in brackets as Python prints a list }
function PlainText(const Tag: TExifTag): string;
var
  I, N: Integer;
begin
  N := Tag.Count;
  if N = 1 then
    Exit(NumberText(Tag, 0));
  { of a long list only the first 20 are shown }
  if N > 50 then
    N := 20;
  Result := '[';
  for I := 0 to N - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + NumberText(Tag, I);
  end;
  if N < Tag.Count then
    Result := Result + ', ... ';
  Result := Result + ']';
end;

{ whether the numbers of this tag stand for words, such as 1 for "Horizontal
  (normal)" }
function HasMeaning(Id: Word): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(MEANINGS) do
    if MEANINGS[I].Id = Id then
      Exit(True);
  Result := False;
end;

{ the words for the numbers of a tag, one after the other }
function MeaningText(const Tag: TExifTag): string;
var
  I, K, Found: Integer;
begin
  Result := '';
  for K := 0 to Tag.Count - 1 do
  begin
    Found := -1;
    { only whole numbers have a meaning; a fraction is written as it is }
    if (Tag.Floats = nil) and (Tag.Bottom[K] = 1) then
      for I := 0 to High(MEANINGS) do
        if (MEANINGS[I].Id = Tag.Id) and (MEANINGS[I].Value = Tag.Top[K])
        then
          Found := I;
    if Found >= 0 then
      Result := Result + MEANINGS[Found].Text
    else
      Result := Result + NumberText(Tag, K);
  end;
end;

{ ---- directories ---- }

{ the name of a tag, or its number if the table does not have it }
function NameIn(const Names: array of TTagName; Id: Word): string;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I].Id = Id then
      Exit(Names[I].Name);
  Result := 'Tag 0x' + HexStr(Id, 4);
end;

{ makes a fraction as simple as possible; the sign ends up above the line }
procedure Reduce(var Top, Bottom: Int64);
var
  A, B, C: Int64;
begin
  if Bottom = 0 then
    Exit;
  A := Abs(Top);
  { the greatest common divisor, after Euclid }
  B := Abs(Bottom);
  while B <> 0 do
  begin
    C := A mod B;
    A := B;
    B := C;
  end;
  if Bottom < 0 then
    { dividing both by a negative number turns the signs around }
    A := -A;
  Top := Top div A;
  Bottom := Bottom div A;
end;

{ how many bytes one value of a kind takes; 0 for a kind that does not exist }
function SizeOfKind(Kind: Integer): Integer;
begin
  case Kind of
    { byte, text, signed byte, and raw bytes }
    1, 2, 6, 7: Result := 1;
    { short, with and without a sign }
    3, 8: Result := 2;
    { long with and without a sign, real of 4 bytes, and the offset of a
      directory }
    4, 9, 11, 13: Result := 4;
    { two longs as a fraction with and without a sign, and real of 8 bytes }
    5, 10, 12: Result := 8;
  else
    Result := 0;
  end;
end;

{ reads one directory: the number of entries, and 12 bytes for each of them }
procedure ReadDirectory(var R: TReader; At: Int64; const Section: string;
  var Info: TExif);
var
  I, K, Size, Kind, Entries, Last: Integer;
  Entry, Offset, N: Int64;
  Tag: TExifTag;
  Signed: Boolean;
begin
  { a directory that points to itself would never end }
  if not R.IsNew(At) then
    Exit;
  Entries := R.U(At, 2);
  for I := 0 to Entries - 1 do
  begin
    { number of the tag, kind, how many values, and the values or where they
      are }
    Entry := At + 2 + 12 * I;
    if R.Start + Entry + 12 > R.Stop then
      Exit;
    Kind := R.U(Entry + 2, 2);
    Size := SizeOfKind(Kind);
    { one entry of an unknown kind does not spoil the others }
    if Size = 0 then
      Continue;
    Tag := Default(TExifTag);
    Tag.Section := Section;
    Tag.Kind := Kind;
    Tag.Id := R.U(Entry, 2);
    { the same numbers have other names in these two sections }
    if Section = 'GPS' then
      Tag.Name := NameIn(GPS_NAMES, Tag.Id)
    else if Section = 'Interoperability' then
      Tag.Name := NameIn(INTEROP_NAMES, Tag.Id)
    else
      Tag.Name := NameIn(EXIF_NAMES, Tag.Id);
    N := R.U(Entry + 4, 4);
    Offset := Entry + 8;
    { up to four bytes stand in the entry itself; more are somewhere else }
    if N * Size > 4 then
      Offset := R.U(Offset, 4);
    { a text goes up to the first zero, whatever its length says }
    if Kind = 2 then
    begin
      if R.Start + Offset + N > R.Stop then
        N := Max(0, R.Stop - R.Start - Offset);
      for K := 0 to N - 1 do
      begin
        if R.Data[R.Start + Offset + K] = 0 then
          Break;
        Tag.Text := Tag.Text + Chr(R.Data[R.Start + Offset + K]);
      end;
    end
    else
    begin
      { what is longer is left out, but not notes }
      { $927C is the maker note, which is raw bytes and often long }
      if (N < MAX_NUMBERS) or (Tag.Id = $927C) or (Kind in [1, 7]) then
      begin
        { more values than there are bytes in the file: the entry is damaged }
        if N * Size > R.Stop - R.Start then
          N := 0;
        { the kinds with a sign }
        Signed := Kind in [6, 8, 9, 10];
        if Kind in [11, 12] then
        begin
          SetLength(Tag.Floats, N);
          for K := 0 to N - 1 do
            Tag.Floats[K] := R.F(Offset + K * Size, Size);
        end
        else
        begin
          SetLength(Tag.Top, N);
          SetLength(Tag.Bottom, N);
          for K := 0 to N - 1 do
          begin
            { whole numbers are fractions with 1 below the line }
            Tag.Bottom[K] := 1;
            if Size = 8 then
            begin
              if Signed then
              begin
                Tag.Top[K] := R.S(Offset + K * 8, 4);
                Tag.Bottom[K] := R.S(Offset + K * 8 + 4, 4);
              end
              else
              begin
                Tag.Top[K] := R.U(Offset + K * 8, 4);
                Tag.Bottom[K] := R.U(Offset + K * 8 + 4, 4);
              end;
              Reduce(Tag.Top[K], Tag.Bottom[K]);
            end
            else if Signed then
              Tag.Top[K] := R.S(Offset + K * Size, Size)
            else
              Tag.Top[K] := R.U(Offset + K * Size, Size);
          end;
        end;
      end;
      { the tags of these sections have no words for their numbers }
      if (Section = 'GPS') or (Section = 'Interoperability') then
        Tag.Text := PlainText(Tag)
      else
        case Tag.Id of
          { version numbers such as 0230, written as raw bytes but meant as
            text }
          $011D, $9000, $A000: Tag.Text := MakeString(Tag.Top, 0);
          { the comment of the user, with the name of its code in front }
          $9286: Tag.Text := CommentText(Tag.Top, R.Big);
          { the title, comment, author, keywords and subject from Windows, in
            UTF-16 }
          $9C9B..$9C9F: Tag.Text := Utf16Text(Tag.Top, 0, False);
        else
          if HasMeaning(Tag.Id) then
            Tag.Text := MeaningText(Tag)
          else
            Tag.Text := PlainText(Tag);
        end;
      { directories inside }
      { these tags hold the offset of another directory }
      if (Tag.Top <> nil) and (Section <> 'GPS') then
        if Tag.Id = $8825 then
          ReadDirectory(R, Tag.Top[0], 'GPS', Info)
        else if Tag.Id = $A005 then
          ReadDirectory(R, Tag.Top[0], 'Interoperability', Info);
    end;
    { a tag that comes twice counts as the last says }
    Last := Info.IndexOf(Section + ' ' + Tag.Name);
    if Last < 0 then
    begin
      Last := Info.Count;
      SetLength(Info.Tags, Last + 1);
    end;
    Info.Tags[Last] := Tag;
  end;
end;

function ReadTiff(const Data: TByteArray; Start, Stop: Integer): TExif;
var
  R: TReader;
  At: Int64;
  N, I, K: Integer;
  Section: string;
begin
  Result := Default(TExif);
  if Stop > Length(Data) then
    Stop := Length(Data);
  { the section EXIF comes later, from the tag that points to it }
  { some write the mark once more }
  if MatchAt(Data, Start, EXIF_MARK) then
    Inc(Start, 6);
  { II for the low byte first, MM for the high one, and then the number 42 }
  if not MatchAt(Data, Start, 'II*'#0) and
    not MatchAt(Data, Start, 'MM'#0'*') then
    Exit;
  { all offsets count from the letters II or MM }
  R := Default(TReader);
  R.Data := Data;
  R.Start := Start;
  R.Stop := Stop;
  R.Big := Data[Start] = Ord('M');
  { the first directory; each one ends with the offset of the next }
  At := R.U(4, 4);
  N := 0;
  while (At <> 0) and (Start + At + 2 <= Stop) and (N < 100) do
  begin
    { the first describes the picture, the second the small preview }
    case N of
      0: Section := 'Image';
      1: Section := 'Thumbnail';
    else
      Section := 'IFD ' + IntToStr(N);
    end;
    I := Length(R.Seen);
    ReadDirectory(R, At, Section, Result);
    { nothing new was read, so the chain goes in a circle }
    if Length(R.Seen) = I then
      Break;
    { behind the entries: two bytes for the count and 12 for each }
    At := R.U(At + 2 + 12 * R.U(At, 2), 4);
    Inc(N);
  end;
  { the settings of the camera have a directory of their own }
  I := Result.IndexOf('Image ExifOffset');
  if (I >= 0) and (Result.Tags[I].Top <> nil) then
    ReadDirectory(R, Result.Tags[I].Top[0], 'EXIF', Result);
  { raw formats keep the full pictures in further directories }
  I := Result.IndexOf('Image SubIFDs');
  if I >= 0 then
    for K := 0 to High(Result.Tags[I].Top) do
      ReadDirectory(R, Result.Tags[I].Top[K], 'EXIF SubIFD' + IntToStr(K),
        Result);
end;

{ ---- files ---- }

{ a whole number with the high byte first, as JPEG and PNG write it }
function BigEndian(const Data: TByteArray; P, Size: Integer): Int64;
var
  I: Integer;
begin
  Result := 0;
  for I := P to P + Size - 1 do
    Result := Result shl 8 or Data[I];
end;

{ the next part of a JPEG: its kind, where its content begins and where it
  ends. False at the picture itself, or if nothing sensible comes }
function NextSegment(const Data: TByteArray; P: Integer; out Kind: Byte;
  out Content, After: Integer): Boolean;
begin
  Kind := 0;
  Content := P;
  After := P;
  if (P + 2 > Length(Data)) or (Data[P] <> $FF) then
    Exit(False);
  { any number of $FF may stand before the kind }
  while (After + 3 <= Length(Data)) and (Data[After + 1] = $FF) do
    Inc(After);
  Kind := Data[After + 1];
  { $DA is where the picture begins, $D9 is the end }
  if Kind in [$D9, $DA] then
    Exit(False);
  { these marks stand alone, without a length }
  if (Kind = 1) or (Kind in [$D0..$D8]) then
    Inc(After, 2)
  else
  begin
    if After + 4 > Length(Data) then
      Exit(False);
    Content := After + 4;
    { the length counts its own two bytes, but not the mark }
    Inc(After, 2 + BigEndian(Data, After + 2, 2));
  end;
  Result := After <= Length(Data);
end;

{ finds the EXIF part by the kind of the file and reads it }
function ReadExifBytes(const Data: TByteArray): TExif;
var
  P, Content, After: Integer;
  Kind: Byte;
  Size: Int64;
begin
  Result := Default(TExif);
  { JPEG: one segment after the other; EXIF is in one called APP1, which XMP
    uses as well }
  if MatchAt(Data, 0, #$FF#$D8) then
  begin
    P := 2;
    while NextSegment(Data, P, Kind, Content, After) do
    begin
      if (Kind = $E1) and MatchAt(Data, Content, EXIF_MARK) then
        Exit(ReadTiff(Data, Content, After));
      P := After;
    end;
  end
  else if MatchAt(Data, 0, #$89'PNG'#13#10#26#10) then
  begin
    { PNG: blocks of length, name, content and check sum }
    P := 8;
    while P + 8 <= Length(Data) do
    begin
      Size := BigEndian(Data, P, 4);
      if P + 12 + Size > Length(Data) then
        Exit;
      if MatchAt(Data, P + 4, 'eXIf') then
        Exit(ReadTiff(Data, P + 8, P + 8 + Size));
      Inc(P, 12 + Size);
    end;
  end
  { WebP: a RIFF file with blocks of name, length and content }
  else if MatchAt(Data, 0, 'RIFF') and MatchAt(Data, 8, 'WEBP') then
  begin
    P := 12;
    while P + 8 <= Length(Data) do
    begin
      { the low byte is first here }
      Size := Data[P + 4] or Data[P + 5] shl 8 or Data[P + 6] shl 16 or
        Int64(Data[P + 7]) shl 24;
      if P + 8 + Size > Length(Data) then
        Exit;
      if MatchAt(Data, P, 'EXIF') then
        Exit(ReadTiff(Data, P + 8, P + 8 + Size));
      { the blocks begin at even places }
      Inc(P, 8 + Size + Size mod 2);
    end;
  end
  { HEIC and AVIF: finding the block takes several tables, so the mark is
    looked for, together with the header that has to follow it }
  else if MatchAt(Data, 4, 'ftyp') then
  begin
    for P := 8 to Length(Data) - 14 do
      if (Data[P] = Ord('E')) and MatchAt(Data, P, EXIF_MARK) and
        (MatchAt(Data, P + 6, 'II*'#0) or MatchAt(Data, P + 6, 'MM'#0'*'))
      then
        Exit(ReadTiff(Data, P + 6, Length(Data)));
  end
  { anything else can only be a TIFF or a raw file built like one }
  else
    Result := ReadTiff(Data, 0, Length(Data));
end;

function ReadExif(const FileName: string): TExif;
var
  F: TFileStream;
  Data: TByteArray;
begin
  Data := nil;
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Data, F.Size);
    if Data <> nil then
      F.ReadBuffer(Data[0], Length(Data));
  finally
    F.Free;
  end;
  Result := ReadExifBytes(Data);
end;

{ the same picture without what tells about the person: place, time, camera,
  comments. The picture itself is copied byte by byte, not packed again }
function CleanJpeg(const Data: TByteArray): TByteArray;
var
  P, Content, After, N: Integer;
  Kind: Byte;
  Keep: Boolean;

  { copies a part of the file to the result }
  procedure Take(First, Last: Integer);
  begin
    if Last > First then
      Move(Data[First], Result[N], Last - First);
    Inc(N, Last - First);
  end;

begin
  if not MatchAt(Data, 0, #$FF#$D8) then
    raise EExif.Create('this is no JPEG');
  Result := nil;
  { the result never gets longer than the file }
  SetLength(Result, Length(Data));
  N := 0;
  Take(0, 2);
  P := 2;
  repeat
    while NextSegment(Data, P, Kind, Content, After) do
    begin
      { APP1 has EXIF or XMP, APP13 has IPTC, $FE is a comment, and APP2
        has a colour profile or a list of further pictures }
      Keep := not (Kind in [$E1, $ED, $FE]);
      if Kind = $E2 then
        Keep := MatchAt(Data, Content, 'ICC_PROFILE');
      if Keep then
        Take(P, After);
      P := After;
    end;
    { the loop above ended at one of the two marks, or at damage }
    if Kind = $DA then
    { a progressive JPEG has several of these, with tables between them }
    begin
      { the picture itself, up to the next mark; $FF00 is a byte of it }
      After := P + 2;
      while (After + 1 < Length(Data)) and ((Data[After] <> $FF) or
        (Data[After + 1] in [0, $D0..$D7, $FF])) do
        Inc(After);
      if After + 1 >= Length(Data) then
        After := Length(Data);
      Take(P, After);
      P := After;
    end
    else if Kind = $D9 then
      { what stands behind the end may be another picture, with a place of
        its own }
      Take(P, After + 2)
    else if P < Length(Data) then
      raise EExif.Create('the JPEG is damaged');
  { Kind is still that of the end, or everything was copied }
  until (Kind = $D9) or (P >= Length(Data));
  SetLength(Result, N);
end;

end.
