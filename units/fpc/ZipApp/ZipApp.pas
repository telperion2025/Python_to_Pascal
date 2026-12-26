unit ZipApp;

{ ZipApp - Pascal port of Python's zipapp module
  (subset).

  Ported from CPython 3.12 Lib/zipapp.py:
  create_archive() from a directory source (sorted
  recursive entries, optional filter predicate over
  archive names, optional generated __main__.py from a
  'module:function' entry point, optional shebang line
  and executable-bit chmod), file-source archive copying
  with shebang replacement (_copy_archive),
  get_interpreter(), and the command line: ZipAppMain does
  what `python -m zipapp` does.

  Documented gaps and adaptations:
  - The zip payload is built in memory with ZipFileX in
    write mode, then shebang-prefixed with the central
    directory offsets patched by the prefix length
    (CPython's zipfile writes the prefix first and
    records absolute offsets directly; the resulting
    archives are equivalent and readable by both).
  - The filter predicate receives the archive name
    (posix relative path string) instead of a
    pathlib.Path.
  - Targets are file paths (CreateArchive) or a target
    stream (CreateArchiveToStream, documented addition);
    chmod +x applies only to path targets.
  - Errors raise EZipAppError (ValueError subclass in
    CPython) with CPython message text; missing sources
    for get_interpreter raise EZipAppOSError with
    '[Errno 2] ...' text.
  - The command line shows an error that Python would show
    with a traceback as the last line of it. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EZipAppError = class(Exception);
  EZipAppOSError = class(EZipAppError);

  TZipAppFilter = function(const ArcName: string): Boolean
    of object;

function CreateArchive(const Source: string;
  const Target: string = '';
  const Interpreter: string = '';
  const Main: string = '';
  Filter: TZipAppFilter = nil;
  Compressed: Boolean = False): Boolean;
function CreateArchiveToStream(const Source: string;
  Target: TStream;
  const Interpreter: string = '';
  const Main: string = '';
  Filter: TZipAppFilter = nil;
  Compressed: Boolean = False): Boolean;
function GetInterpreter(const Archive: string): string;
function GetInterpreterEx(const Archive: string;
  out Found: Boolean): string;

{ the command line, with the arguments after the name of the program: the
  exit code, and the texts for the output and for the errors, with LF }
function ZipAppCommand(const Args: array of string;
  out Text, ErrorText: string): Integer;
{ main() itself; it ends the program after an error }
procedure ZipAppMain;

implementation

uses
  StringX, ZipFileX, ArgParse, GenericPath{$IFDEF UNIX}, BaseUnix{$ENDIF};

function StatFileMode(const Path: string): Cardinal; forward;
function StringToBytes(const S: string): TByteArray; forward;

{ numbers in a zip file have the low byte first }
function Le16At(const B: TByteArray; P: Integer): Integer;
begin
  Result := B[P] or (B[P + 1] shl 8);
end;

function Le32At(const B: TByteArray; P: Integer): UInt32;
begin
  Result := UInt32(B[P]) or (UInt32(B[P + 1]) shl 8) or
    (UInt32(B[P + 2]) shl 16) or (UInt32(B[P + 3]) shl 24);
end;

procedure PutLe32(var B: TByteArray; P: Integer;
  V: UInt32);
begin
  B[P] := Byte(V);
  B[P + 1] := Byte(V shr 8);
  B[P + 2] := Byte(V shr 16);
  B[P + 3] := Byte(V shr 24);
end;

{ a line in front of the archive moves everything back by Delta bytes, so }
procedure PatchOffsets(var Data: TByteArray;
  { the positions stored in it must grow by as much }
  Delta: Integer);
var
  I, Eocd, CdOffset, CdSize, Count, P, NameLen,
  ExtraLen, CommentLen: Integer;
begin
  if Delta = 0 then
    Exit;
  { look from the end for the record that closes the archive }
  Eocd := -1;
  for I := Length(Data) - 22 downto 0 do
  begin
    if (Data[I] = $50) and (Data[I + 1] = $4B) and
      (Data[I + 2] = $05) and (Data[I + 3] = $06) then
    begin
      { the right one has a comment that reaches just to the end of the file }
      if I + 22 + Le16At(Data, I + 20) = Length(Data) then
      begin
        Eocd := I;
        Break;
      end;
    end;
  end;
  if Eocd < 0 then
    Exit;
  CdOffset := Integer(Le32At(Data, Eocd + 16));
  CdSize := Integer(Le32At(Data, Eocd + 12));
  Count := Le16At(Data, Eocd + 10);
  { the position of the directory, then that of each file in it }
  PutLe32(Data, Eocd + 16, UInt32(CdOffset + Delta));
  P := CdOffset;
  while P + 46 <= CdOffset + CdSize do
  { each entry must begin with its own mark }
  begin
    if (Data[P] <> $50) or (Data[P + 1] <> $4B) or
      (Data[P + 2] <> $01) or (Data[P + 3] <> $02) then
      Break;
    PutLe32(Data, P + 42,
      Le32At(Data, P + 42) + UInt32(UInt64(Delta)));
    { the entry is followed by name, extra field and comment }
    NameLen := Le16At(Data, P + 28);
    ExtraLen := Le16At(Data, P + 30);
    CommentLen := Le16At(Data, P + 32);
    Inc(P, 46 + NameLen + ExtraLen + CommentLen);
    Dec(Count);
    if Count <= 0 then
      Break;
  end;
end;

{ names with dots between them, none of them empty }
function DottedIdentsOk(const S: string): Boolean;
var
  Start, I: Integer;
begin
  Result := False;
  if S = '' then
    Exit;
  Start := 1;
  { one step past the end, to check the last name too }
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = '.') then
    begin
      if not StringX.PythonIsIdentifier(Copy(S, Start, I - Start)) then
        Exit;
      Start := I + 1;
    end;
  end;
  Result := True;
end;

{ the suffix is replaced, or added when there is none }
function WithPyzSuffix(const Source: string): string;
var
  Slash, Dot, I: Integer;
begin
  Slash := 0;
  Dot := 0;
  for I := 1 to Length(Source) do
    if Source[I] = '/' then
      Slash := I
    else if Source[I] = '.' then
      Dot := I;
  { a dot in a folder's name or at the start is no suffix }
  if (Dot > Slash) and (Dot > 1) then
    Result := Copy(Source, 1, Dot - 1) + '.pyz'
  else
    Result := Source + '.pyz';
end;

{ sorted(source.rglob('*')): PurePath order compares the list of
  path components (lowercased on Windows), not the joined string, so
  'pkg/x' sorts before 'pkg.txt' and 'B' before 'a' on POSIX. }
function PathLess(const A, B: string): Boolean;
var
  X, Y: string;
  I, J, IA, JA: Integer;
  CA, CB: string;
begin
  {$IFDEF WINDOWS}
  X := LowerCase(A);
  Y := LowerCase(B);
  {$ELSE}
  X := A;
  Y := B;
  {$ENDIF}
  I := 1;
  J := 1;
  while True do
  begin
    { A has no more parts: it comes first, for it is the folder of B }
    if I > Length(X) + 1 then
      Exit(J <= Length(Y) + 1);
    if J > Length(Y) + 1 then
      Exit(False);
    { the next part of each path }
    IA := I;
    while (I <= Length(X)) and (X[I] <> '/') do
      Inc(I);
    JA := J;
    while (J <= Length(Y)) and (Y[J] <> '/') do
      Inc(J);
    CA := Copy(X, IA, I - IA);
    CB := Copy(Y, JA, J - JA);
    { the first difference decides }
    if CA <> CB then
      Exit(CA < CB);
    Inc(I);
    Inc(J);
  end;
end;

{ insertion sort by that order }
procedure SortPathOrder(L: TStringList);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to L.Count - 1 do
  begin
    T := L[I];
    J := I - 1;
    while (J >= 0) and PathLess(T, L[J]) do
    begin
      L[J + 1] := L[J];
      Dec(J);
    end;
    L[J + 1] := T;
  end;
end;

{$PUSH}{$WARN SYMBOL_PLATFORM OFF}
{ all files and folders below Dir, with their paths from the source }
procedure CollectEntries(const Dir: string;
  const Prefix: string;
  List: TStringList);
var
  SR: TSearchRec;
  Full, Rel: string;
begin
  { also links to nothing, for which there is an error later }
  if FindFirst(Dir + '/*', faAnyFile or faSymLink, SR) <> 0 then
    Exit;
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then
        Continue;
      Full := Dir + '/' + SR.Name;
      Rel := Prefix + SR.Name;
      { folders are entries too, as with rglob, which does not go into a
        link to a folder }
      List.Add(Rel);
      if (SR.Attr and (faDirectory or faSymLink)) = faDirectory then
        CollectEntries(Full, Rel + '/', List);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
end;
{$POP}

{ the text of __main__.py that calls Main, which is "module:function" }
function MainPyText(const Main: string;
  out ModName, FnName: string): string;
var
  Colon: Integer;
begin
  Colon := Pos(':', Main);
  ModName := Copy(Main, 1, Colon - 1);
  FnName := Copy(Main, Colon + 1, Length(Main) - Colon);
  Result := '# -*- coding: utf-8 -*-' + #10 +
    'import ' + ModName + #10 +
    ModName + '.' + FnName + '()' + #10;
end;

{ everything that can be wrong before the target is opened, so that an error
  leaves an existing target alone. MainText gets the text for __main__.py, or
  nothing }
procedure CheckArchiveSource(const Source, Main: string;
  out IsFileSource: Boolean; out MainText: string);
var
  HasMain, MainOk: Boolean;
  ModName, FnName: string;
  Colon: Integer;
begin
  MainText := '';
  IsFileSource := FileExists(Source);
  { an archive is only copied }
  if IsFileSource then
    Exit;
  if not DirectoryExists(Source) then
    raise EZipAppError.Create('Source does not exist');
  { there must be exactly one way to start the program }
  HasMain := FileExists(Source + '/__main__.py');
  if (Main <> '') and HasMain then
    raise EZipAppError.Create(
      'Cannot specify entry point if the source has __main__.py');
  if (Main = '') and (not HasMain) then
    raise EZipAppError.Create('Archive has no entry point');
  if Main <> '' then
  begin
    Colon := Pos(':', Main);
    { one colon, with proper names on both sides }
    MainOk := (Colon > 0) and
      (Pos(':', Copy(Main, Colon + 1,
        Length(Main) - Colon)) = 0) and
      DottedIdentsOk(Copy(Main, 1, Colon - 1)) and
      DottedIdentsOk(Copy(Main, Colon + 1,
        Length(Main) - Colon));
    if not MainOk then
      raise EZipAppError.Create('Invalid entry point: ' + Main);
    MainText := MainPyText(Main, ModName, FnName);
  end;
end;

{ create_archive: Source is an archive to copy or a folder to pack }
function DoCreateArchive(const Source: string;
  TargetStream: TStream;
  const TargetPath: string;
  const Interpreter: string;
  const Main: string;
  Filter: TZipAppFilter;
  Compressed: Boolean): Boolean;
var
  IsFileSource: Boolean;
  SrcStream: TFileStream;
  First2: array[0..1] of Byte;
  N: Integer;
  Rest: TByteArray;
  Shebang: string;
  MainText: string;
  Entries: TStringList;
  MemStream: TMemoryStream;
  ZF: TZipFile;
  Data: TByteArray;
  I: Integer;
  ArcName, RealPath: string;
  CompType: Integer;
begin
  Result := False;
  CheckArchiveSource(Source, Main, IsFileSource, MainText);
  { an archive is copied with another first line, or without one }
  if IsFileSource then
  begin
    SrcStream := TFileStream.Create(Source, fmOpenRead
      or fmShareDenyNone);
    try
      N := SrcStream.Read(First2, 2);
      if (N = 2) and (First2[0] = Ord('#')) and
        (First2[1] = Ord('!')) then
      begin
        { discard rest of shebang line }
        while True do
        begin
          N := SrcStream.Read(First2[0], 1);
          if (N = 0) or (First2[0] = 10) then
            Break;
        end;
        { the old line is gone, nothing to put back }
        SetLength(Rest, 0);
      end
      else
      { these two bytes belong to the archive already }
      begin
        SetLength(Rest, N);
        if N >= 2 then
        begin
          Rest[0] := First2[0];
          Rest[1] := First2[1];
        end
        else if N = 1 then
          Rest[0] := First2[0];
      end;
      if Interpreter <> '' then
      begin
        Shebang := '#!' + Interpreter + #10;
        TargetStream.Write(Shebang[1], Length(Shebang));
      end;
      if Length(Rest) > 0 then
        TargetStream.Write(Rest[0], Length(Rest));
      TargetStream.CopyFrom(SrcStream, SrcStream.Size -
        SrcStream.Position);
    finally
      SrcStream.Free;
    end;
    {$IFDEF UNIX}
    { executable bit for a shebang archive; no such bit on Windows }
    if (Interpreter <> '') and (TargetPath <> '') then
      { executable for all, in addition to the rights it has }
      FpChmod(TargetPath,
        Integer(StatFileMode(TargetPath)) or $49);
    {$ENDIF}
    Exit(True);
  end;
  Entries := TStringList.Create;
  { pack into memory first, for the first line needs its length }
  try
    CollectEntries(Source, '', Entries);
    SortPathOrder(Entries);
    MemStream := TMemoryStream.Create;
    try
      if Compressed then
        CompType := ZIP_DEFLATED
      else
        CompType := ZIP_STORED;
      ZF := TZipFile.CreateFromStream(MemStream, 'w',
        CompType);
      try
        for I := 0 to Entries.Count - 1 do
        begin
          ArcName := Entries[I];
          { the caller can leave out files }
          if (Filter <> nil) and
            (not Filter(ArcName)) then
            Continue;
          RealPath := Source + '/' + ArcName;
          ZF.WriteFile(RealPath, ArcName);
        end;
        if MainText <> '' then
        begin
          ZF.WriteStr('__main__.py',
            StringToBytes(MainText), ZIP_STORED);
        end;
      finally
        ZF.Close;
        ZF.Free;
      end;
      { take the finished archive out of the stream }
      SetLength(Data, MemStream.Size);
      if MemStream.Size > 0 then
      begin
        MemStream.Position := 0;
        MemStream.Read(Data[0], MemStream.Size);
      end;
    finally
      MemStream.Free;
    end;
  finally
    Entries.Free;
  end;
  if Interpreter <> '' then
  begin
    Shebang := '#!' + Interpreter + #10;
    TargetStream.Write(Shebang[1], Length(Shebang));
    PatchOffsets(Data, Length(Shebang));
  end;
  if Length(Data) > 0 then
    TargetStream.Write(Data[0], Length(Data));
  {$IFDEF UNIX}
  { executable bit for a shebang archive; no such bit on Windows }
  if (Interpreter <> '') and (TargetPath <> '') then
    FpChmod(TargetPath,
      Integer(StatFileMode(TargetPath)) or $49);
  {$ENDIF}
  Result := True;
end;

{ the rights of the file; rw for all when they can't be read }
function StatFileMode(const Path: string): Cardinal;
{$IFDEF UNIX}
var
  St: Stat;
{$ENDIF}
begin
  Result := $1B6;
  {$IFDEF UNIX}
  if FpStat(Path, St) = 0 then
    Result := St.st_mode;
  {$ENDIF}
end;

function StringToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

{ the archive goes to a file; an unfinished one is deleted }
function CreateArchive(const Source: string;
  const Target: string;
  const Interpreter: string;
  const Main: string;
  Filter: TZipAppFilter;
  Compressed: Boolean): Boolean;
var
  FS: TFileStream;
  TargetPath, MainText: string;
  IsFileSource: Boolean;
begin
  CheckArchiveSource(Source, Main, IsFileSource, MainText);
  if Target = '' then
    TargetPath := WithPyzSuffix(Source)
  else
    TargetPath := Target;
  FS := TFileStream.Create(TargetPath, fmCreate);
  try
    try
      Result := DoCreateArchive(Source, FS, TargetPath,
        Interpreter, Main, Filter, Compressed);
    except
      FS.Free;
      FS := nil;
      DeleteFile(TargetPath);
      raise;
    end;
  finally
    FS.Free;
  end;
end;

{ the archive goes to a stream, which has no rights to change }
function CreateArchiveToStream(const Source: string;
  Target: TStream;
  const Interpreter: string;
  const Main: string;
  Filter: TZipAppFilter;
  Compressed: Boolean): Boolean;
begin
  Result := DoCreateArchive(Source, Target, '',
    Interpreter, Main, Filter, Compressed);
end;

{ get_interpreter: the first line without its mark, if there is one }
function GetInterpreterEx(const Archive: string;
  out Found: Boolean): string;
var
  FS: TFileStream;
  B: array[0..8191] of Byte;
  N, I: Integer;
  Line: string;
begin
  Result := '';
  Found := False;
  if not FileExists(Archive) then
    raise EZipAppOSError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [Archive]));
  FS := TFileStream.Create(Archive, fmOpenRead);
  try
    N := FS.Read(B, 2);
    { the mark of such a line }
    if (N = 2) and (B[0] = Ord('#')) and (B[1] = Ord('!')) then
    begin
      Found := True;
      Line := '';
      { read up to the line feed or the end of the file }
      while True do
      begin
        N := FS.Read(B, SizeOf(B));
        if N = 0 then
          Break;
        for I := 0 to N - 1 do
        begin
          if B[I] = 10 then
          begin
            Result := Trim(Line);
            Exit;
          end;
          Line := Line + Chr(B[I]);
        end;
      end;
      Result := Trim(Line);
    end;
  finally
    FS.Free;
  end;
end;

function GetInterpreter(const Archive: string): string;
var
  Found: Boolean;
begin
  Result := GetInterpreterEx(Archive, Found);
  if not Found then
    Result := '';
end;

{ the options of main() }
procedure AddOptions(Parser: TArgumentParser);
var
  A: TArgument;
begin
  A := Parser.AddArgument(['--output', '-o']);
  A.HelpText := 'The name of the output archive. ' +
    'Required if SOURCE is an archive.';
  A := Parser.AddArgument(['--python', '-p']);
  A.HelpText := 'The name of the Python interpreter to use ' +
    '(default: no shebang line).';
  A := Parser.AddArgument(['--main', '-m']);
  A.HelpText := 'The main function of the application ' +
    '(default: use an existing __main__.py).';
  A := Parser.AddArgument(['--compress', '-c']);
  A.Action := aaStoreTrue;
  A.HelpText := 'Compress files with the deflate method. ' +
    'Files are stored uncompressed by default.';
  A := Parser.AddArgument('--info');
  A.Action := aaStoreTrue;
  A.HelpText := 'Display the interpreter from the archive.';
  A := Parser.AddArgument('source');
  A.HelpText := 'Source directory (or existing archive).';
end;

{ main() without the errors that have a traceback }
function RunCommand(const Args: TStringArray;
  out Text, ErrorText: string): Integer;
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  Source, Output, Line: string;

  { raise SystemExit(Message) }
  function Refuse(const Message: string): Integer;
  begin
    ErrorText := Message + #10;
    Result := 1;
  end;

begin
  Result := 0;
  Text := '';
  ErrorText := '';
  Options := nil;
  Parser := TArgumentParser.Create('zipapp.py');
  try
    AddOptions(Parser);
    Options := Parser.ParseArgs(Args);
    Source := Options.GetString('source');
    Output := Options.GetString('output');
    if Options.GetBoolean('info') then
    begin
      if not FileExists(Source) then
        Exit(Refuse('Can only get info for an archive file'));
      Line := GetInterpreter(Source);
      if Line = '' then
        Line := '<none>';
      Text := 'Interpreter: ' + Line + #10;
      Exit;
    end;
    if FileExists(Source) then
    begin
      if (Output = '') or ((FileExists(Output) or DirectoryExists(Output))
        and GenericPath.GenericSameFile(Source, Output)) then
        Exit(Refuse('In-place editing of archives is not supported'));
      if Options.GetString('main') <> '' then
        Exit(Refuse('Cannot change the main function when copying'));
    end;
    CreateArchive(Source, Output, Options.GetString('python'),
      Options.GetString('main'), nil, Options.GetBoolean('compress'));
  finally
    Options.Free;
    Parser.Free;
  end;
end;

function ZipAppCommand(const Args: array of string;
  out Text, ErrorText: string): Integer;
var
  List: TStringArray;
  I: Integer;
begin
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  try
    Result := RunCommand(List, Text, ErrorText);
  except
    { -h: the help is the output }
    on E: EArgParseHelp do
    begin
      Text := E.Message;
      Result := 0;
    end;
    { wrong options }
    on E: EArgumentError do
    begin
      ErrorText := E.StderrText;
      Result := 2;
    end;
    on E: EZipAppOSError do
    begin
      ErrorText := 'FileNotFoundError: ' + E.Message + #10;
      Result := 1;
    end;
    on E: EZipAppError do
    begin
      ErrorText := 'ZipAppError: ' + E.Message + #10;
      Result := 1;
    end;
    on E: Exception do
    begin
      ErrorText := E.ClassName + ': ' + E.Message + #10;
      Result := 1;
    end;
  end;
end;

procedure ZipAppMain;
var
  Args: TStringArray;
  Text, ErrorText: string;
  I, Code: Integer;
begin
  Args := nil;
  { the parameters without the name of the program }
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  Code := ZipAppCommand(Args, Text, ErrorText);
  { print() has the line ends of the system }
  Write(StringReplace(Text, #10, LineEnding, [rfReplaceAll]));
  Flush(Output);
  Write(ErrOutput, StringReplace(ErrorText, #10, LineEnding,
    [rfReplaceAll]));
  if Code <> 0 then
    Halt(Code);
end;

end.
