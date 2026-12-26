program test_ZipApp;

{ Console test runner for ZipApp. Expected values from
  real CPython 3.12 zipapp probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF}
  SysUtils, Classes, PyTypes, ZipFileX, ZipApp, Tempfile;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass, Scratch, Src, Target: string;
  Z: TZipFile;
  Names: TStringArray;
  Found: Boolean;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;

procedure WriteTextFile(const Path, Content: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Length(Content) > 0 then
      FS.Write(Content[1], Length(Content));
  finally
    FS.Free;
  end;
end;

function ReadAllBytes(const Path: string): TByteArray;
var
  FS: TFileStream;
  Raw: array of Byte;
  I: Integer;
begin
  Result := nil;
  FS := TFileStream.Create(Path, fmOpenRead);
  try
    SetLength(Raw, FS.Size);
    if FS.Size > 0 then
      FS.Read(Raw[0], FS.Size);
  finally
    FS.Free;
  end;
  SetLength(Result, Length(Raw));
  for I := 0 to High(Raw) do
    Result[I] := Raw[I];
end;

function BytesText(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I + 1] := Chr(Data[I]);
end;

function JoinNames(const Arr: TStringArray): string;

var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Arr) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + Arr[I];
  end;
end;

{$IFDEF UNIX}
{$I zipapp_goldens.inc}

function ZaSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

{$ENDIF}

procedure ZaDeleteTree(const Dir: string);
var
  SR: TSearchRec;
begin
  if FindFirst(Dir + '/*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        if (SR.Attr and faDirectory) <> 0 then
          ZaDeleteTree(Dir + '/' + SR.Name)
        else
          DeleteFile(Dir + '/' + SR.Name);
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(Dir);
end;

{$IFDEF UNIX}
{ links in the source, as CPython 3.12.13 treats them }
procedure TestLinks(const Dir: string);
var
  Z: TZipFile;
  Name, Names, Error: string;
  List: TStringArray;

  procedure Put(const FileName: string);
  begin
    FileClose(FileCreate(FileName));
  end;

begin
  ForceDirectories(Dir + '/src/sub');
  Put(Dir + '/src/__main__.py');
  Put(Dir + '/src/sub/a.py');
  FpSymlink('sub', PChar(Dir + '/src/link'));
  { its folder again, so going into it would never end }
  FpSymlink('.', PChar(Dir + '/src/loop'));
  FpSymlink('__main__.py', PChar(Dir + '/src/also'));
  ZipApp.CreateArchive(Dir + '/src', Dir + '/o.pyz');
  Names := '';
  Z := TZipFile.Create(Dir + '/o.pyz', 'r');
  try
    Z.NameList(List);
    for Name in List do
      Names := Names + ' ' + Name;
  finally
    Z.Free;
  end;
  CheckStr(' __main__.py also link/ loop/ sub/ sub/a.py', Names,
    'links in the source');
  { a link to nothing cannot be packed }
  FpSymlink('nowhere', PChar(Dir + '/src/dead'));
  Error := '';
  try
    ZipApp.CreateArchive(Dir + '/src', Dir + '/o.pyz');
  except
    on E: Exception do
      Error := E.Message;
  end;
  Check(Error <> '', 'a link to nothing in the source');
  for Name in TStringArray.Create('link', 'loop', 'also', 'dead') do
    FpUnlink(Dir + '/src/' + Name);
end;

{ CPython 3.12.13 goldens (src/zipapp_goldens.py): create_archive over
  random source trees, entry points, interpreters and compression;
  UNIX hosts. }
procedure TestGoldens;
var
  I, J, P: Integer;
  Root, Src, Target, Got, Main, Interp, Raw, Members: string;
  Lines, Parts, Names: TStringArray;
  Z: TZipFile;
begin
  Root := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_zipapp_goldens';
  for I := 0 to ZaGoldenCount - 1 do
  begin
    ZaDeleteTree(Root);
    Src := Root + '/src';
    ForceDirectories(Src);
    Lines := ZaSplit(ZaGoldenSpecs[I], #1);
    for J := 0 to High(Lines) do
    begin
      Parts := ZaSplit(Lines[J], #9);
      if (Length(Parts) = 1) and (Parts[0][Length(Parts[0])] = '/') then
        ForceDirectories(Src + '/' + Parts[0])
      else if Length(Parts) = 1 then
        WriteTextFile(Src + '/' + Parts[0], '')
      else
        WriteTextFile(Src + '/' + Parts[0], Parts[1]);
    end;
    Main := ZaGoldenMains[I];
    if Main = #0 then Main := '';
    Interp := ZaGoldenInterps[I];
    if Interp = #0 then Interp := '';
    Target := Root + '/out.pyz';
    try
      CreateArchive(Src, Target, Interp, Main, nil, ZaGoldenComp[I] = 'C');
      Raw := BytesText(ReadAllBytes(Target));
      P := Pos('PK'#3#4, Raw);
      Members := '';
      Z := TZipFile.CreateFromFile(Target, 'r');
      try
        Z.NameList(Names);
        for J := 0 to High(Names) do
        begin
          if J > 0 then
            Members := Members + #2;
          Members := Members + Names[J] + '=' +
            BytesText(Z.ReadBytes(Names[J]));
        end;
      finally
        Z.Close;
        Z.Free;
      end;
      Got := 'OK ' + Copy(Raw, 1, P - 1) + #1 + Members + #1;
      if GetInterpreterEx(Target, Found) <> '' then
        Got := Got + GetInterpreter(Target)
      else if Found then
        Got := Got
      else
        Got := Got + 'None';
    except
      on E: EZipAppError do
        Got := 'ZipAppError ' + E.Message;
    end;
    CheckStr(ZaGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
  ZaDeleteTree(Root);
end;

{$ENDIF}

{ values from Python 3.12 for faults that were found while commenting }
{ one line of commands, in the directory that TestCommands prepares }
procedure CommandGolden(const Args: array of string; Code: Integer;
  const Text, ErrorText: string);
var
  GotText, GotError, What, A: string;
begin
  What := 'zipapp';
  for A in Args do
    What := What + ' ' + A;
  Check(ZipApp.ZipAppCommand(Args, GotText, GotError) = Code,
    What + ': code');
  CheckStr(Text, GotText, What + ': output');
  CheckStr(ErrorText, GotError, What + ': errors');
end;

{$I command_goldens.inc}

procedure TestCommands(const Dir: string);
var
  Old: string;
begin
  Old := GetCurrentDir;
  { what an earlier run left }
  ZaDeleteTree(Dir);
  ForceDirectories(Dir + '/app');
  ForceDirectories(Dir + '/lib');
  ForceDirectories(Dir + '/dir/x');
  WriteTextFile(Dir + '/app/__main__.py', 'pass');
  WriteTextFile(Dir + '/lib/mod.py', 'pass');
  WriteTextFile(Dir + '/dir/x/y', 'pass');
  Check(SetCurrentDir(Dir), 'the directory for the commands');
  try
    RunCommandGoldens;
  finally
    SetCurrentDir(Old);
  end;
end;

procedure TestLaterFixes;
var
  Dir, Target: string;
  F: TextFile;
  Line: string;
  Caught: Boolean;
begin
  { an error found at the start leaves an existing target alone }
  Dir := SysUtils.GetTempDir(False) + 'zipapp_fix_' + IntToStr(GetProcessID);
  Target := Dir + '_target.pyz';
  MkDir(Dir);
  AssignFile(F, Target);
  Rewrite(F);
  WriteLn(F, 'keep');
  CloseFile(F);
  Caught := False;
  try
    ZipApp.CreateArchive(Dir, Target, '', '', nil, False);
  except
    on E: EZipAppError do
      Caught := E.Message = 'Archive has no entry point';
  end;
  Check(Caught, 'no entry point');
  Line := '';
  if FileExists(Target) then
  begin
    Reset(F);
    ReadLn(F, Line);
    CloseFile(F);
  end;
  CheckStr('keep', Line, 'target is kept');
  { the names of an entry point may have letters of every script }
  Check(ZipApp.CreateArchive(Dir, Target, '', 'prüfung.模块:ü'),
    'letters of Unicode');
  Caught := False;
  try
    ZipApp.CreateArchive(Dir, Target, '', '²:x');
  except
    on E: EZipAppError do
      Caught := E.Message = 'Invalid entry point: ²:x';
  end;
  Check(Caught, 'a digit is no name');
  DeleteFile(Target);
  RmDir(Dir);
end;

begin
  PassCount := 0;
  FailCount := 0;
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_zipapp_test';
  ForceDirectories(Scratch + '/src/pkg');
  Src := Scratch + '/src';
  DeleteFile(Scratch + '/src/pkg.pyz');
  WriteTextFile(Src + '/__main__.py',
    'import sys' + #10 + 'print(1)' + #10);
  WriteTextFile(Src + '/pkg/__init__.py', '');
  WriteTextFile(Src + '/pkg/mod.py', 'X = 1' + #10);
  WriteTextFile(Src + '/data.txt', 'payload');

  { basic archive }
  Target := Scratch + '/app.pyz';
  Check(CreateArchive(Src, Target), 'create golden');
  Z := TZipFile.CreateFromFile(Target, 'r');
  Z.NameList(Names);
  CheckStr('__main__.py,data.txt,pkg/,pkg/__init__.py,pkg/mod.py',
    JoinNames(Names), 'namelist golden');
  CheckStr('payload', BytesText(Z.ReadBytes('data.txt')),
    'data content golden');
  Z.Close;
  Z.Free;
  CheckStr('', GetInterpreter(Target), 'get_interp none golden');
  GetInterpreterEx(Target, Found);
  Check(not Found, 'get_interp ex none golden');

  { interpreter + shebang + chmod }
  Target := Scratch + '/app2.pyz';
  Check(CreateArchive(Src, Target, '/usr/bin/env python3'),
    'create interp golden');
  CheckStr('/usr/bin/env python3', GetInterpreter(Target),
    'get_interp shebang golden');
  Check(Pos('#!/usr/bin/env python3' + #10,
    Copy(BytesText(ReadAllBytes(Target)), 1, 23)) = 1,
    'shebang bytes golden');
  Z := TZipFile.CreateFromFile(Target, 'r');
  Z.NameList(Names);
  CheckStr('__main__.py,data.txt,pkg/,pkg/__init__.py,pkg/mod.py',
    JoinNames(Names), 'namelist interp golden');
  Z.Close;
  Z.Free;

  { generated __main__ from entry point }
  ForceDirectories(Scratch + '/src2');
  WriteTextFile(Scratch + '/src2/mod.py', 'def run():' + #10 + '    pass' + #10);
  Target := Scratch + '/app3.pyz';
  Check(CreateArchive(Scratch + '/src2', Target, '', 'mod:run'),
    'create main golden');
  Z := TZipFile.CreateFromFile(Target, 'r');
  Z.NameList(Names);
  CheckStr('mod.py,__main__.py', JoinNames(Names), 'main namelist golden');
  CheckStr('# -*- coding: utf-8 -*-' + #10 +
    'import mod' + #10 + 'mod.run()' + #10,
    BytesText(Z.ReadBytes('__main__.py')), 'main content golden');
  Z.Close;
  Z.Free;

  { errors }
  ResetCatch;
  try CreateArchive(Src, Scratch + '/x.pyz', '', 'mod:run');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EZipAppError', EClass, 'main conflict class golden');
  CheckStr('Cannot specify entry point if the source has __main__.py',
    EMsg, 'main conflict msg golden');

  ResetCatch;
  try CreateArchive(Scratch + '/src2', Scratch + '/x.pyz', '', 'nocolon');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Invalid entry point: nocolon', EMsg, 'bad main msg golden');

  ResetCatch;
  try CreateArchive(Scratch + '/nope', Scratch + '/x.pyz');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Source does not exist', EMsg, 'missing source msg golden');

  ForceDirectories(Scratch + '/empty');
  ResetCatch;
  try CreateArchive(Scratch + '/empty', Scratch + '/x.pyz');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Archive has no entry point', EMsg, 'no entry msg golden');

  { default target name }
  Check(CreateArchive(Src + '/pkg', '', '', 'mod:run'),
    'default target attempt golden');
  Check(FileExists(Scratch + '/src/pkg.pyz'),
    'default target exists golden');

  { get_interpreter on missing file }
  ResetCatch;
  try GetInterpreter(Scratch + '/nope.pyz');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'get_interp missing raises golden');
  CheckStr('EZipAppOSError', EClass, 'get_interp missing class golden');

  {$IFDEF UNIX}
  TestLinks(Scratch + '/linked');
  TestGoldens;
  {$ENDIF}

  TestLaterFixes;
  TestCommands(Scratch + '/commands');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
