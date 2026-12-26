program metadata_demo;

{ What files tell about the one who made them, as chapter 12 of the book
  "Python for Security and Networking" shows it: a photo with the camera,
  the time and the place, a PDF with its author, and the history of a
  browser. The files are made here, in a folder that is removed again.
  At the end the photo is cleaned, so that it can be given away.
  Needs libsqlite3. Prints the same on every run. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Exif, PdfReader, Sqlite3, Charts;

{ a text, byte by byte, as a file }
procedure Save(const Name, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate);
  try
    F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

{ ---- a photo ---- }

{ the numbers of EXIF, the low byte first }
{ 16 bits }
function W(N: Integer): string;
begin
  Result := Chr(N and 255) + Chr(N shr 8);
end;

{ 32 bits }
function L(N: Integer): string;
begin
  Result := W(N and $FFFF) + W(N shr 16);
end;

{ an entry of 12 bytes: the number of the tag, the kind of its value, how many
  there are, and the value itself or, if it is longer than 4 bytes, where it
  stands }
function Entry(Tag, Kind, Count: Integer; const Data: string): string;
begin
  Result := W(Tag) + W(Kind) + L(Count) + Data;
end;

{ a JPEG with nothing in it but EXIF: a camera, a time, and the harbour of
  Hamburg }
function Photo: string;
var
  Tiff, Far: string;
begin
  { 5 entries begin at 8 and 4 of GPS at 74; at 128 come the long values }
  Far := 'Canon'#0 + '2002:10:28 11:05:09'#0 +
    { 53, 32 and 43.2: degrees, minutes and seconds, each as a fraction }
    L(53) + L(1) + L(32) + L(1) + L(4320) + L(100) +
    L(9) + L(1) + L(58) + L(1) + L(1200) + L(100);
  { II: the low byte first. The table begins at 8 }
  Tiff := 'II*'#0 + L(8) + W(5) +
    { the maker of the camera }
    Entry($010F, 2, 6, L(128)) +
    { how the picture has to be turned }
    Entry($0112, 3, 1, L(6)) +
    { when it was taken }
    Entry($0132, 2, 20, L(134)) +
    { the rights, short enough to stand in the entry }
    Entry($8298, 2, 4, 'Ann'#0) +
    { where the table of GPS begins; the 0 says that there is no further table
      }
    Entry($8825, 4, 1, L(74)) + L(0) +
    W(4) +
    { north, the latitude, east, the longitude }
    Entry(1, 2, 2, 'N'#0#0#0) +
    Entry(2, 5, 3, L(154)) +
    Entry(3, 2, 2, 'E'#0#0#0) +
    Entry(4, 5, 3, L(178)) + L(0) + Far;
  Tiff := 'Exif'#0#0 + Tiff;
  { the start of a JPEG, the segment for EXIF with its length, and the end of
    the JPEG }
  Result := #$FF#$D8#$FF#$E1 + Chr((Length(Tiff) + 2) div 256) +
    Chr((Length(Tiff) + 2) mod 256) + Tiff + #$FF#$D9;
end;

{ prints all tags, and the place and the time in a usable form }
procedure ShowPhoto(const Name: string);
var
  Info: TExif;
  Latitude, Longitude: Double;
  Time: TDateTime;
  I: Integer;
begin
  Info := Exif.ReadExif(Name);
  for I := 0 to Info.Count - 1 do
    WriteLn('  ', Info.Tags[I].Section, ' ', Info.Tags[I].Name, ' = ',
      Info.Tags[I].Text);
  { False if the photo has no place }
  if Info.Position(Latitude, Longitude) then
    WriteLn('  taken at ', Latitude:0:5, ' ', Longitude:0:5);
  if Info.TakenAt(Time) then
    WriteLn('  on ', FormatDateTime('yyyy"-"mm"-"dd', Time));
end;

{ the cleaned photo stays in memory }
procedure CleanPhoto(const Name: string);
var
  F: TFileStream;
  Data: TByteArray;
begin
  Data := nil;
  F := TFileStream.Create(Name, fmOpenRead);
  try
    SetLength(Data, F.Size);
    F.ReadBuffer(Data[0], Length(Data));
  finally
    F.Free;
  end;
  Data := Exif.CleanJpeg(Data);
  WriteLn('  cleaned: ', Exif.ReadExifBytes(Data).Count, ' tags left');
end;

{ ---- a PDF ---- }

{ a PDF is mostly text: numbered objects that refer to each other }
const
  { without a table: a reader has to find the objects by itself }
  REPORT = '%PDF-1.4'#10 +
    '1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj'#10 +
    '2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj'#10 +
    '3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] ' +
    '/Contents 4 0 R /Resources <</Font <</F1 5 0 R>>>>>> endobj'#10 +
    '4 0 obj <</Length 85>> stream'#10 +
    'BT /F1 12 Tf 20 150 Td (Traffic of the week) Tj ' +
    '0 -20 Td (TCP) Tj 80 0 Td (15%) Tj ET'#10 +
    'endstream endobj'#10 +
    '5 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj' +
    #10'6 0 obj <</Author (Ann) /Producer (by hand) ' +
    '/CreationDate (D:20240506070809+02''00'')>> endobj'#10 +
    'trailer <</Root 1 0 R /Info 6 0 R>>'#10;

{ the facts from the Info object, and the text of the page }
procedure ShowPdf(const Name: string);
var
  Pdf: TPdfReader;
  Facts: TPdfFacts;
  Time: TDateTime;
  I: Integer;
begin
  Pdf := TPdfReader.Create(Name);
  try
    Facts := Pdf.Info;
    for I := 0 to Facts.Count - 1 do
      WriteLn('  ', Facts.Names[I], ' = ', Facts.Values[I]);
    { the date has its own form, with a time zone at the end }
    if PdfReader.PdfDate(Facts.Get('CreationDate'), Time) then
      WriteLn('  in UTC: ', FormatDateTime('yyyy"-"mm"-"dd hh":"nn', Time));
    WriteLn('  pages: ', Pdf.PageCount);
    { pages count from 0 }
    WriteLn('  text: ', StringReplace(Pdf.PageText(0), #10, ' | ',
      [rfReplaceAll]));
  finally
    Pdf.Free;
  end;
end;

{ a file such as Firefox keeps }
{ ---- the history of a browser ---- }

procedure MakeHistory(const Name: string);
var
  Con: TSqliteConnection;
  Cur: TSqliteCursor;
begin
  Con := Sqlite3.SqliteConnect(Name);
  Cur := Con.Cursor;
  try
    { those columns of Firefox that are needed; the times are microseconds
      since 1970 }
    Cur.Execute('CREATE TABLE moz_places (id INTEGER PRIMARY KEY, ' +
      'url TEXT, title TEXT, visit_count INTEGER)');
    Cur.Execute('CREATE TABLE moz_historyvisits (id INTEGER PRIMARY KEY, ' +
      'place_id INTEGER, visit_date INTEGER)');
    Cur.Execute('INSERT INTO moz_places VALUES ' +
      '(1, ''https://www.freepascal.org/'', ''Free Pascal'', 2), ' +
      '(2, ''https://www.python.org/'', ''Python'', 1)');
    Cur.Execute('INSERT INTO moz_historyvisits VALUES ' +
      { one page was visited twice }
      '(1, 1, 1340160772000000), (2, 2, 1340160778000000), ' +
      '(3, 1, 1340247189000000)');
    Con.Commit;
  finally
    Cur.Free;
    Con.Close;
    Con.Free;
  end;
end;

procedure ShowHistory(const Name: string);
var
  Con: TSqliteConnection;
  Cur: TSqliteCursor;
  { the two tables are joined by the number of the page }
  Row: TSqlValue;
begin
  Con := Sqlite3.SqliteConnect(Name);
  Cur := Con.Cursor;
  try
    { the question of the book. Chrome counts from 1601 instead: there it is
      datetime(last_visit_time / 1000000 - 11644473600, 'unixepoch') }
    Cur.Execute('SELECT datetime(visit_date / 1000000, ''unixepoch''), ' +
      'url FROM moz_places, moz_historyvisits WHERE visit_count > 0 AND ' +
      'moz_places.id = moz_historyvisits.place_id ORDER BY visit_date');
    while Cur.FetchOne(Row) do
      WriteLn('  ', Row.Items[0].S, '  ', Row.Items[1].S);
  finally
    Cur.Free;
    Con.Close;
    Con.Free;
  end;
end;

var
  { a folder of its own, named after the process, so that two runs do not meet
    }
  Folder: string;
begin
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'metadata_demo_' +
    IntToStr(GetProcessID) + PathDelim;
  if not CreateDir(Folder) then
    raise Exception.Create('no folder for the files');
  try
    Save(Folder + 'photo.jpg', Photo);
    WriteLn('photo.jpg');
    ShowPhoto(Folder + 'photo.jpg');
    CleanPhoto(Folder + 'photo.jpg');
    Save(Folder + 'report.pdf', REPORT);
    WriteLn('report.pdf');
    ShowPdf(Folder + 'report.pdf');
    MakeHistory(Folder + 'places.sqlite');
    WriteLn('places.sqlite');
    ShowHistory(Folder + 'places.sqlite');
    { the traffic as a pie, for a report }
    { a picture in the form SVG, which is text and needs no library }
    Charts.SaveChart(Folder + 'traffic.svg', Charts.PieChart('Traffic',
      PyTypes.TStringArray.Create('TCP', 'UDP', 'ICMP', 'Others'),
      PyTypes.TDoubleArray.Create(15, 30, 45, 10)));
    WriteLn('traffic.svg is there: ', FileExists(Folder + 'traffic.svg'));
  { also after an error nothing is left behind }
  finally
    DeleteFile(Folder + 'photo.jpg');
    DeleteFile(Folder + 'report.pdf');
    DeleteFile(Folder + 'places.sqlite');
    DeleteFile(Folder + 'traffic.svg');
    RemoveDir(Folder);
  end;
end.
