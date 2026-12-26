{ The command lines of tarfile and zipfile, against
  src/archive_main_goldens.py. Used by the tests of TarFileX and ZipFileX;
  TestArchiveMain runs the cases of one Kind. }

type
  TArchiveCommand = function(const Args: array of string; var Text: string;
    out ErrorText: string): Integer;

function ArcLatin(const Bytes: string): string;
var
  Data: TByteArray;
  I: Integer;
begin
  { it has the time in it }
  if System.Copy(Bytes, 1, 2) = #$1F#$8B then
    Exit('<gzip>');
  if Length(Bytes) > 60 then
    Exit(Format('<%d>', [Length(Bytes)]));
  Data := nil;
  SetLength(Data, Length(Bytes));
  for I := 1 to Length(Bytes) do
    Data[I - 1] := Ord(Bytes[I]);
  Result := Codecs.CodecDecodeBytes(Data, 'latin-1');
end;

function ArcBytes(const Data: TByteArray): string;
begin
  SetString(Result, PChar(Data), Length(Data));
end;

function ArcRead(const Path: string): string;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(Path, fmOpenRead);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ show() of the generator }
function ArcShow(const Path: string): string;
var
  Tar: TTarFile;
  Zip: TZipFile;
  Infos: TTarInfoArray;
  Names: TStringArray;
  I: Integer;
begin
  if DirectoryExists(Path) then
    Exit(Path + '/');
  Result := Path + '[';
  if TarFileX.IsTarFile(Path) then
  begin
    Tar := TTarFile.Open(Path);
    try
      Infos := Tar.GetMembers;
      for I := 0 to High(Infos) do
      begin
        if I > 0 then
          Result := Result + ',';
        Result := Result + Infos[I].Name;
        if Infos[I].IsDir then
          Result := Result + '/'
        else
          Result := Result + '=' +
            ArcLatin(ArcBytes(Tar.ExtractFileBytesInfo(Infos[I])));
      end;
    finally
      Tar.Free;
    end;
    Exit(Result + ']');
  end;
  if ZipFileX.IsZipFile(Path) then
  begin
    Zip := TZipFile.Create(Path);
    try
      Zip.NameList(Names);
      for I := 0 to High(Names) do
      begin
        if I > 0 then
          Result := Result + ',';
        Result := Result + Names[I];
        if Names[I][Length(Names[I])] <> '/' then
          Result := Result + '=' + ArcLatin(ArcBytes(Zip.Read(Names[I])));
      end;
    finally
      Zip.Free;
    end;
    Exit(Result + ']');
  end;
  Result := Path + '=' + ArcLatin(ArcRead(Path));
end;

function ArcIsFixture(const Name: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(ArchiveFiles) do
    if ArchiveFiles[I, 0] = Name then
      Exit(True);
  Result := False;
end;

{ walk() of the generator, without the files of the fixture }
procedure ArcWalk(const Top: string; Names: TStrings; Outer: Boolean);
var
  Rec: TSearchRec;
  L: TStringList;
  Name: string;
begin
  L := TStringList.Create;
  try
    L.CaseSensitive := True;
    L.UseLocale := False;
    if FindFirst(Top + '*', faAnyFile, Rec) = 0 then
      repeat
        if (Rec.Name <> '.') and (Rec.Name <> '..') then
          L.Add(Rec.Name);
      until FindNext(Rec) <> 0;
    SysUtils.FindClose(Rec);
    L.Sort;
    for Name in L do
      if Outer and (Name = 'w') then
        Continue
      else if DirectoryExists(Top + Name) then
      begin
        if Outer or not ArcIsFixture(Top + Name + '/') then
          Names.Add(Top + Name);
        ArcWalk(Top + Name + '/', Names, False);
      end
      else if Outer or not ArcIsFixture(Top + Name) then
        Names.Add(Top + Name);
  finally
    L.Free;
  end;
end;

{ shutil.rmtree, of a directory of this test }
procedure ArcRemove(const Path: string);
var
  Rec: TSearchRec;
begin
  if FindFirst(Path + '/*', faAnyFile, Rec) = 0 then
    repeat
      if (Rec.Name = '.') or (Rec.Name = '..') then
        Continue;
      if (Rec.Attr and faDirectory) <> 0 then
        ArcRemove(Path + '/' + Rec.Name)
      else
        DeleteFile(Path + '/' + Rec.Name);
    until FindNext(Rec) <> 0;
  SysUtils.FindClose(Rec);
  RemoveDir(Path);
end;

function ArcUnhex(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(S) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + System.Copy(S, 2 * I - 1, 2)));
end;

{ str(type(e)) of an exception, without the module }
function ArcExcName(E: Exception): string;
begin
  if E is EPyError then
    Exit(EPyError(E).PyName);
  if E is EZipOSError then
    case System.Copy(E.Message, 1, 10) of
      '[Errno 2] ': Exit('FileNotFoundError');
      '[Errno 21]': Exit('IsADirectoryError');
    end;
  Result := TarFileX.TarExcName(E);
  if E is EZipError then
  begin
    Result := System.Copy(E.ClassName, 2, MaxInt);
    if System.Copy(Result, 1, 3) = 'Zip' then
      Delete(Result, 1, 3);
  end
  else if System.Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := System.Copy(E.ClassName, 8, MaxInt);
end;

{ the address of a TarInfo }
function ArcTidy(const S, Base: string): string;
var
  P, Q: Integer;
begin
  Result := StringReplace(S, Base, '<base>', [rfReplaceAll]);
  P := Pos(' at 0x', Result);
  while P > 0 do
  begin
    Q := P + 6;
    while (Q <= Length(Result)) and (Result[Q] <> '>') do
      Inc(Q);
    Result := System.Copy(Result, 1, P + 5) + '0' + System.Copy(Result, Q, MaxInt);
    P := Pos(' at 0x', Result, P + 6);
  end;
end;

procedure TestArchiveMain(const Kind: string; Command: TArchiveCommand);
var
  J, Made: TJsonValue;
  Args: TStringArray;
  Home, Base, Text, ErrorText, Data: string;
  F: TFileStream;
  Names: TStringList;
  I, K, Code: Integer;
begin
  Home := GetCurrentDir;
  Names := TStringList.Create;
  for I := 0 to ArchiveCount - 1 do
  begin
    J := Json.JsonParse(ArchiveCases[I]);
    if J.Items[0].StringValue <> Kind then
      Continue;
{$IFDEF WINDOWS}
    { opening a directory is another error there, and paths differ }
    if (Pos('IsADirectoryError', ArchiveExpected[I]) > 0) or
      (Pos('<base>', ArchiveExpected[I]) > 0) then
      Continue;
{$ENDIF}
    Base := Tempfile.Mkdtemp;
    CreateDir(Base + DirectorySeparator + 'w');
    SetCurrentDir(Base + DirectorySeparator + 'w');
    for K := 0 to High(ArchiveFiles) do
      if ArchiveFiles[K, 0][Length(ArchiveFiles[K, 0])] = '/' then
        CreateDir(System.Copy(ArchiveFiles[K, 0], 1,
          Length(ArchiveFiles[K, 0]) - 1))
      else
      begin
        Data := ArcUnhex(ArchiveFiles[K, 1]);
        F := TFileStream.Create(ArchiveFiles[K, 0], fmCreate);
        if Data <> '' then
          F.WriteBuffer(Data[1], Length(Data));
        F.Free;
      end;
    Args := nil;
    SetLength(Args, Length(J.Items[1].Items));
    for K := 0 to High(Args) do
      Args[K] := J.Items[1].Items[K].StringValue;
    Text := '';
    try
      Code := Command(Args, Text, ErrorText);
    except
      on E: EArgParseHelp do
      begin
        Text := E.Message;
        Code := 0;
      end;
      on E: EArgumentError do
      begin
        ErrorText := E.StderrText;
        Code := 2;
      end;
      on E: Exception do
      begin
        ErrorText := ArcExcName(E) + ': ' + E.Message + #10;
        Code := 1;
      end;
    end;
    Made := Json.JsonArray([]);
    Names.Clear;
    ArcWalk('', Names, False);
    for K := 0 to Names.Count - 1 do
      Made.Items := Concat(Made.Items, [Json.JsonString(ArcShow(Names[K]))]);
    Names.Clear;
    ArcWalk('../', Names, True);
    for K := 0 to Names.Count - 1 do
      Made.Items := Concat(Made.Items, [Json.JsonString(ArcShow(Names[K]))]);
    SetCurrentDir(Home);
    ArcRemove(Base);
    CheckStr(ArchiveExpected[I], Json.JsonDump(Json.JsonArray([
      Json.JsonInt(Code), Json.JsonString(Text),
      Json.JsonString(ArcTidy(ErrorText, Base)), Made])), ArchiveCases[I]);
  end;
  Names.Free;
end;
