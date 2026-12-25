program test_Exif;

{ Console test runner for Exif. The pictures were written by pillow and by
  hand, and their tags read by exifread (src/exif_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Exif;

{$I exif_goldens.inc}

function Bytes(const Hex: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Hex) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(Hex, 2 * I + 1, 2));
end;

function Picture(const Name: string): TByteArray;
var
  I: Integer;
begin
  for I := 0 to High(PICTURES) do
    if PICTURES[I].Name = Name then
      Exit(Bytes(PICTURES[I].Hex));
  Result := nil;
end;

function TextOf(const Info: TExif): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Info.Count - 1 do
    Result := Result + Info.Tags[I].Section + ' ' + Info.Tags[I].Name + '=' +
      Info.Tags[I].Text + '|';
end;

procedure TestTags;
var
  I: Integer;
begin
  for I := 0 to High(PICTURES) do
    TestKit.CheckStr(PICTURES[I].Tags,
      TextOf(Exif.ReadExifBytes(Bytes(PICTURES[I].Hex))), PICTURES[I].Name);
end;

procedure TestPlace;
var
  Info: TExif;
  Latitude, Longitude, Metres: Double;
  Time: TDateTime;
  Name: string;
  F: TFileStream;
  Data: TByteArray;
begin
  Name := GetTempFileName('', 'exif');
  Data := Picture('book.jpg');
  F := TFileStream.Create(Name, fmCreate);
  try
    F.WriteBuffer(Data[0], Length(Data));
  finally
    F.Free;
  end;
  Info := Exif.ReadExif(Name);
  DeleteFile(Name);
  { the numbers of the book }
  TestKit.Check(Info.Position(Latitude, Longitude), 'has a place');
  TestKit.CheckStr('32.078747 131.467578',
    Format('%.6f %.6f', [Latitude, Longitude]), 'place');
  TestKit.Check(Info.Altitude(Metres) and (Metres = 0), 'at the sea');
  TestKit.Check(Info.TakenAt(Time), 'has a time');
  TestKit.CheckStr('2002-10-28 11:05:09',
    FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss', Time), 'time');
  TestKit.CheckStr('Canon EOS-5', Info.Get('Image Model'), 'model');
  TestKit.CheckStr('none', Info.Get('Image Rating', 'none'), 'no such tag');
  TestKit.Check(Abs(Info.Tags[Info.IndexOf('EXIF ExposureTime')].Number -
    0.008) < 1E-12, 'number');

  Info := Exif.ReadExifBytes(Picture('lima.png'));
  TestKit.Check(Info.Position(Latitude, Longitude), 'south and west');
  TestKit.CheckStr('-12.043200 -77.028200',
    Format('%.6f %.6f', [Latitude, Longitude]), 'its place');
  TestKit.Check(Info.Altitude(Metres) and (Metres = -17.5), 'below the sea');
  Info := Exif.ReadExifBytes(Picture('plain.jpg'));
  TestKit.Check(not Info.Position(Latitude, Longitude), 'no place');
  TestKit.Check(not Info.Altitude(Metres), 'no altitude');
  TestKit.Check(not Info.TakenAt(Time), 'no time');
  Info := Exif.ReadExifBytes(nil);
  TestKit.CheckInt(0, Info.Count, 'nothing at all');
end;

{ a TIFF with one tag of 8 bytes or more }
function OneTag(const Id, Kind, Count, Data: string): TByteArray;
begin
  Result := Bytes('49492a00080000000100' + Id + Kind + Count + '1a000000' +
    '00000000' + Data);
end;

procedure TestAdditions;
var
  Info: TExif;
  Heic: TByteArray;
begin
  { XPTitle: 'Tür' in UTF-16 }
  Info := Exif.ReadExifBytes(OneTag('9b9c', '0100', '08000000',
    '5400fc0072000000'));
  TestKit.CheckStr('T'#$C3#$BC'r', Info.Get('Image XPTitle'),
    'title of Windows');
  Info := Exif.ReadExifBytes(OneTag('8692', '0700', '0c000000',
    '554e49434f444500' + '48006900'));
  TestKit.CheckStr('Hi', Info.Get('Image UserComment'), 'a comment');
  Info := Exif.ReadExifBytes(OneTag('7777', '0c00', '01000000',
    '000000000000f83f'));
  TestKit.CheckStr('1.5', Info.Get('Image Tag 0x7777'), 'a real number');
  TestKit.Check(Info.Tags[0].Number = 1.5, 'its value');
  Heic := Bytes('00000018667479706865696300000000' + '45786966' + '0000' +
    '49492a0008000000010012010300010000000300000000000000');
  TestKit.CheckStr('Rotated 180',
    Exif.ReadExifBytes(Heic).Get('Image Orientation'), 'HEIC');
end;

procedure TestClean;
var
  Data, Clean, Twice: TByteArray;
  I: Integer;
  Said: string;
  Same: Boolean;
begin
  Data := Picture('book.jpg');
  Clean := Exif.CleanJpeg(Data);
  TestKit.CheckInt(0, Exif.ReadExifBytes(Clean).Count, 'clean');
  { what is left is the picture as pillow writes it without EXIF }
  Twice := Exif.CleanJpeg(Picture('plain.jpg'));
  Same := Length(Clean) = Length(Twice);
  if Same then
    for I := 0 to High(Clean) do
      Same := Same and (Clean[I] = Twice[I]);
  TestKit.Check(Same, 'the picture is the same');
  { another picture behind the first }
  Twice := Copy(Clean);
  SetLength(Twice, Length(Clean) + Length(Data));
  Move(Data[0], Twice[Length(Clean)], Length(Data));
  TestKit.CheckInt(Length(Clean), Length(Exif.CleanJpeg(Twice)),
    'without the one behind it');
  Said := '';
  try
    Exif.CleanJpeg(Picture('lima.png'));
  except
    on E: EExif do
      Said := E.Message;
  end;
  TestKit.CheckStr('this is no JPEG', Said, 'another kind of file');
end;

procedure TestDamage;
var
  I, K: Integer;
  Data, Bad: TByteArray;
  Good: Boolean;
begin
  Good := True;
  for K := 0 to High(PICTURES) do
  begin
    Data := Bytes(PICTURES[K].Hex);
    for I := 0 to High(Data) do
    begin
      Bad := Copy(Data);
      Bad[I] := Bad[I] xor $FF;
      try
        Exif.ReadExifBytes(Bad);
        Exif.ReadExifBytes(Copy(Data, 0, I));
      except
        on E: Exception do
        begin
          if Good then
            WriteLn(PICTURES[K].Name, ' ', I, ' ', E.ClassName, ' ',
              E.Message);
          Good := False;
        end;
      end;
      if Data[0] = $FF then
        try
          Exif.CleanJpeg(Bad);
          Exif.CleanJpeg(Copy(Data, 0, I));
        except
          on E: EExif do
            ;
        end;
    end;
  end;
  TestKit.Check(Good, 'damaged files');
end;

begin
  TestTags;
  TestPlace;
  TestAdditions;
  TestClean;
  TestDamage;
  Halt(TestKit.TestFinish);
end.
