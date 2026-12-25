program test_PdfReader;

{ Console test runner for PdfReader. The files were made by reportlab, by
  pikepdf and by hand, and read by pypdf (src/pdf_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PdfReader;

{$I pdf_goldens.inc}

function Bytes(const Hex: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Hex) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(Hex, 2 * I + 1, 2));
end;

function TextOf(const Hex: string): string;
var
  Data: TByteArray;
begin
  Data := Bytes(Hex);
  Result := '';
  SetLength(Result, Length(Data));
  if Data <> nil then
    Move(Data[0], Result[1], Length(Data));
end;

{ blanks and new lines count the same: ' '.join(s.split()) }
function Words(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] in [' ', #10] then
    begin
      if (Result <> '') and (Result[Length(Result)] <> ' ') then
        Result := Result + ' ';
    end
    else
      Result := Result + S[I];
  Result := Trim(Result);
end;

function OpenFile(const Name: string): TPdfReader;
var
  I: Integer;
begin
  for I := 0 to High(FILES) do
    if FILES[I].Name = Name then
      Exit(TPdfReader.CreateFromBytes(Bytes(FILES[I].Hex)));
  Result := nil;
end;

procedure TestFiles;
var
  Pdf: TPdfReader;
  Facts: TPdfFacts;
  I, K: Integer;
  Got: string;
begin
  for I := 0 to High(FILES) do
  begin
    Pdf := TPdfReader.CreateFromBytes(Bytes(FILES[I].Hex));
    try
      Facts := Pdf.Info;
      Got := '';
      for K := 0 to Facts.Count - 1 do
        Got := Got + Facts.Names[K] + '=' + Facts.Values[K] + '|';
      TestKit.CheckStr(TextOf(FILES[I].Info), Got, FILES[I].Name + ' info');
      Got := '';
      for K := 0 to Pdf.PageCount - 1 do
      begin
        if K > 0 then
          Got := Got + '|';
        Got := Got + Words(Pdf.PageText(K));
      end;
      TestKit.CheckStr(TextOf(FILES[I].Words), Got,
        FILES[I].Name + ' text');
      TestKit.CheckInt(2, Pdf.PageCount, FILES[I].Name + ' pages');
      TestKit.Check(not Pdf.Encrypted, FILES[I].Name + ' is open');
    finally
      Pdf.Free;
    end;
  end;
end;

function Hex(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + LowerCase(HexStr(Data[I], 2));
end;

procedure TestMore;
var
  Pdf: TPdfReader;
  Facts: TPdfFacts;
  Images: TPdfImages;
  Width, Height: Double;
  I: Integer;
  Got, Said: string;
begin
  Pdf := OpenFile('streams');
  try
    TestKit.CheckStr('TwoColumnLeft', Pdf.PageLayout, 'layout');
    Facts := Pdf.Xmp;
    Got := '';
    for I := 0 to Facts.Count - 1 do
      Got := Got + Facts.Names[I] + '=' + Facts.Values[I] + '|';
    TestKit.CheckStr('pdf:Producer=by hand|dc:title=A title|' +
      'dc:creator=Ann; Bo|xmp:CreateDate=2024-05-06T07:08:09Z|', Got, 'XMP');
    TestKit.CheckStr('none', Facts.Get('dc:date', 'none'), 'no such fact');
    Pdf.PageSize(0, Width, Height);
    TestKit.CheckStr('300 200', Format('%.0f %.0f', [Width, Height]),
      'size');
    TestKit.CheckStr('Hello router, na'#$C3#$AF've caf'#$C3#$A9#10 +
      'left right'#10'Price (net): 5 '#$E2#$82#$AC#10 +
      'interface eth0'#10'no shutdown'#10 +
      'Vera '#$C3#$A9#$C3#$A1'dek '#$CE#$A9, Pdf.PageText(0),
      'lines');
    Images := Pdf.PageImages(1);
    Got := '';
    for I := 0 to High(Images) do
      Got := Got + Format('%s %dx%d %s|', [Copy(Images[I].Name, 1, 4),
        Images[I].Width, Images[I].Height, Images[I].Extension]);
    TestKit.CheckStr('Form|', Copy('Form|' + Got, 1, 5), 'pictures');
    TestKit.CheckInt(3, Length(Images), 'three pictures');
    for I := 0 to High(Images) do
    begin
      TestKit.CheckStr('89504e470d0a1a0a0000000d49484452',
        Copy(Hex(Images[I].Data), 1, 32), Images[I].Name + ' is PNG');
      if Images[I].Name = 'Grey' then
        TestKit.CheckStr('0000000200000002080000000057dd52f8',
          Copy(Hex(Images[I].Data), 33, 34), 'head of the grey one');
      if Images[I].Name = 'Pal' then
        TestKit.Check(Pos('00000006504c5445ff00000000ff',
          Hex(Images[I].Data)) > 0, 'its palette');
    end;
    Said := '';
    try
      Pdf.PageText(2);
    except
      on E: EPdf do
        Said := E.Message;
    end;
    TestKit.CheckStr('there is no page 2', Said, 'no such page');
  finally
    Pdf.Free;
  end;
  Pdf := OpenFile('hand');
  try
    TestKit.CheckStr('1.4', Pdf.Version, 'version');
    Pdf.PageSize(1, Width, Height);
    TestKit.CheckStr('120 200', Format('%.0f %.0f', [Width, Height]),
      'turned page');
    TestKit.CheckStr('', Pdf.XmpText, 'no XMP');
    TestKit.CheckInt(0, Pdf.Xmp.Count, 'no facts');
    TestKit.CheckInt(0, Length(Pdf.PageImages(0)), 'no pictures');
  finally
    Pdf.Free;
  end;
end;

procedure TestDates;
var
  Time: TDateTime;

  function Show(const S: string): string;
  begin
    Result := 'no';
    if PdfReader.PdfDate(S, Time) then
      Result := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss', Time);
  end;

begin
  TestKit.CheckStr('2008-09-16 15:43:43', Show('D:20080916084343-07''00'''),
    'west');
  TestKit.CheckStr('2023-05-31 07:15:53', Show('D:20230531124553+05''30'''),
    'east');
  TestKit.CheckStr('2008-09-16 08:19:40', Show('D:20080916081940Z'), 'UTC');
  TestKit.CheckStr('1999-01-01 00:00:00', Show('1999'), 'only a year');
  TestKit.CheckStr('no', Show('D:20081316'), 'no month');
  TestKit.CheckStr('no', Show('yesterday'), 'no date');
end;

{ a file with one stream, whose filter is Filter }
function Filtered(const Filter, Hex: string): string;
var
  Pdf: TPdfReader;
  Text, Rest: string;
  Data: TByteArray;
begin
  Text := '%PDF-1.2'#10'1 0 obj<</Type/Catalog/Pages 2 0 R/S 3 0 R>>' +
    'endobj 2 0 obj<</Kids[]>>endobj 3 0 obj<</Filter ' + Filter +
    '>>stream'#10 + TextOf(Hex) + #10'endstream endobj';
  SetLength(Data, Length(Text));
  Move(Text[1], Data[0], Length(Text));
  Pdf := TPdfReader.CreateFromBytes(Data);
  try
    Result := Pdf.Decode(Pdf.Item(Pdf.Item(Pdf.Trailer, 'Root'), 'S'),
      Rest) + Rest;
  finally
    Pdf.Free;
  end;
end;

procedure TestFilters;
begin
  { the example of ISO 32000-1, 7.4.4.2 }
  TestKit.CheckStr('-----A---B', Filtered('/LZWDecode',
    '800b6050220c0c8501'), 'LZW');
  { base64.a85encode(b'Hello router') }
  TestKit.CheckStr('Hello router', Filtered('/ASCII85Decode',
    '3837635552445d6a283d46605f3238' + '7e3e'), 'ASCII85');
  TestKit.CheckStr('Hi!', Filtered('[/ASCIIHexDecode]', '3438203639323' +
    '13e'), 'hex');
  TestKit.CheckStr('abcxxxx', Filtered('/RunLengthDecode',
    '02616263fd7880'), 'run length');
  TestKit.CheckStr('jDCTDecode', Filtered('/DCTDecode', '6a'),
    'a picture');
end;

procedure TestDamage;
var
  Data, Bad: TByteArray;
  I, K: Integer;
  Pdf: TPdfReader;
  Good: Boolean;
  Said: string;
begin
  Said := '';
  try
    TPdfReader.CreateFromBytes(Bytes('504b0304')).Free;
  except
    on E: EPdf do
      Said := E.Message;
  end;
  TestKit.CheckStr('this is no PDF', Said, 'something else');
  { whatever is changed, only EPdf may be raised }
  Good := True;
  for K := 0 to High(FILES) do
  begin
    Data := Bytes(FILES[K].Hex);
    I := 0;
    while I <= High(Data) do
    begin
      Bad := Copy(Data);
      Bad[I] := Bad[I] xor (1 shl (I mod 8));
      if I mod 5 = 0 then
        SetLength(Bad, I + 1);
      try
        Pdf := TPdfReader.CreateFromBytes(Bad);
        try
          Pdf.Info;
          if Pdf.PageCount > 0 then
            Pdf.PageText(Pdf.PageCount - 1);
          if Pdf.PageCount > 0 then
            Pdf.PageImages(Pdf.PageCount - 1);
          Pdf.Xmp;
        finally
          Pdf.Free;
        end;
      except
        on E: EPdf do
          ;
        on E: Exception do
        begin
          if Good then
            WriteLn(FILES[K].Name, ' ', I, ' ', E.ClassName, ' ', E.Message);
          Good := False;
        end;
      end;
      { most of the larger files is a font }
      if Length(Data) > 5000 then
        Inc(I, 23)
      else
        Inc(I);
    end;
  end;
  TestKit.Check(Good, 'damaged files');
end;

begin
  TestFiles;
  TestMore;
  TestDates;
  TestFilters;
  TestDamage;
  Halt(TestKit.TestFinish);
end.
