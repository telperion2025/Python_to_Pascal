unit PyZipFileX;

{ PyZipFileX - PyZipFile of Python's zipfile module: makes archives of Python
  modules and packages, which Python can import (see the unit ZipImport).

  Translated from the class PyZipFile in CPython Lib/zipfile/__init__.py
  (v3.12.13), per the Python_to_Pascal doctrine. See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  It is apart from ZipFileX, because it needs the import system. A source
  without a .pyc file is compiled by the unit PyCompile, so that a program
  must set ImportCompile of Importlib.

  Adaptations:
  - The text that debug prints goes to Sys.SysStdout. debug is the property
    Debug, and only the messages of PyZipFile depend on it.
  - filterfunc is a method; nil is None. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, ZipFileX;

type
  { False leaves the file or the directory out }
  TPyZipFilter = function(const Path: string): Boolean of object;

  TPyZipFile = class(TZipFile)
  private
    FDebug: Integer;
    FOptimize: Integer;
    procedure GetCodeName(const PathName, BaseName: string;
      out DiskName, ArchiveName: string);
    procedure Say(const Text: string);
    procedure AddModule(const Path, BaseName, What: string);
    procedure AddModules(const Dir, BaseName: string; IsPackage: Boolean;
      Filter: TPyZipFilter);
  public
    { AOptimize -1 takes whatever .pyc file is there, 0 to 2 the one of that
      level }
    constructor CreatePy(const AFile: string; AMode: Char = 'r';
      ACompression: Integer = ZIP_STORED; AAllowZip64: Boolean = True;
      AOptimize: Integer = -1);
    { Add all files from PathName to the archive: all modules of a package
      and of the packages in it, all .py files of a plain directory, or one
      .py file. A module goes in as module.pyc, and is compiled if there is
      no .pyc file that is as new. The filter is asked for each path. }
    procedure WritePy(const PathName: string; const BaseName: string = '';
      Filter: TPyZipFilter = nil);
    property Debug: Integer read FDebug write FDebug;
  end;

implementation

uses
  PyErrors, PyTypes, GenericPath, Importlib, Os, OsPath, PyCompile, PyStr,
  StringX, Sys;

constructor TPyZipFile.CreatePy(const AFile: string; AMode: Char;
  ACompression: Integer; AAllowZip64: Boolean; AOptimize: Integer);
begin
  Create(AFile, AMode, ACompression, AAllowZip64);
  FOptimize := AOptimize;
end;

procedure TPyZipFile.Say(const Text: string);
begin
  if FDebug <> 0 then
    Sys.SysStdout.Write(Text + #10);
end;

function Skipped(const What, Path: string): string;
begin
  Result := What + ' ' + StringX.PythonReprStr(Path) +
    ' skipped by filterfunc';
end;

{ names in the order of their characters }
function SortedNames(const Dir: string): TStringArray;
var
  I, J: Integer;
  Name: string;
begin
  Result := Os.OsListdir(Dir);
  for I := 1 to High(Result) do
  begin
    Name := Result[I];
    J := I;
    { UTF-8 sorts as its characters do }
    while (J > 0) and (CompareStr(Result[J - 1], Name) > 0) do
    begin
      Result[J] := Result[J - 1];
      Dec(J);
    end;
    Result[J] := Name;
  end;
end;

procedure TPyZipFile.AddModule(const Path, BaseName, What: string);
var
  DiskName, ArchiveName: string;
begin
  { without the .py }
  GetCodeName(Copy(Path, 1, Length(Path) - 3), BaseName, DiskName,
    ArchiveName);
  Say(What + ' ' + ArchiveName);
  Write(DiskName, ArchiveName);
end;

procedure TPyZipFile.AddModules(const Dir, BaseName: string;
  IsPackage: Boolean; Filter: TPyZipFilter);
var
  Names: TStringArray;
  Path: string;
  I: Integer;
begin
  Names := SortedNames(Dir);
  { Add all *.py files and package subdirectories }
  for I := 0 to High(Names) do
  begin
    { it is in the archive already }
    if IsPackage and (Names[I] = '__init__.py') then
      Continue;
    Path := OsPath.HostPathLib.Join([Dir, Names[I]]);
    if IsPackage and GenericPath.GenericIsDir(Path) then
    begin
      if GenericPath.GenericIsFile(
        OsPath.HostPathLib.Join([Path, '__init__.py'])) then
        { This is a package directory, add it }
        WritePy(Path, BaseName, Filter);
    end
    else if OsPath.HostPathLib.SplitExt(Names[I]).Tail = '.py' then
    begin
      if Assigned(Filter) and not Filter(Path) then
      begin
        Say(Skipped('file', Path));
        Continue;
      end;
      AddModule(Path, BaseName, 'Adding');
    end;
  end;
end;

procedure TPyZipFile.WritePy(const PathName, BaseName: string;
  Filter: TPyZipFilter);
var
  Name, Base, InitName: string;
begin
  if Assigned(Filter) and not Filter(PathName) then
  begin
    if GenericPath.GenericIsDir(PathName) then
      Say(Skipped('path', PathName))
    else
      Say(Skipped('file', PathName));
    Exit;
  end;
  Name := OsPath.HostPathLib.Split(PathName).Tail;
  if GenericPath.GenericIsDir(PathName) then
  begin
    InitName := OsPath.HostPathLib.Join([PathName, '__init__.py']);
    if GenericPath.GenericIsFile(InitName) then
    begin
      { This is a package directory, add it }
      Base := Name;
      if BaseName <> '' then
        Base := BaseName + '/' + Name;
      Say('Adding package in ' + PathName + ' as ' + Base);
      AddModule(InitName, Base, 'Adding');
      AddModules(PathName, Base, True, Filter);
    end
    else
    begin
      { This is NOT a package directory, add its files at top level }
      Say('Adding files from directory ' + PathName);
      AddModules(PathName, BaseName, False, Filter);
    end;
  end
  else
  begin
    { DOWNPORT: raise -> error code }
    if Copy(PathName, Length(PathName) - 2, 3) <> '.py' then
      raise EZipRuntimeError.Create(
        'Files added with writepy() must end with ".py"');
    AddModule(PathName, BaseName, 'Adding file');
  end;
end;

{ Return the file and its name in the archive for a module path without
  .py, compiling if necessary. }
procedure TPyZipFile.GetCodeName(const PathName, BaseName: string;
  out DiskName, ArchiveName: string);
var
  FilePy, FilePyc, ArcName, Existing: string;
  Cached: array[0..2] of string;
  Opt: Integer;

  function IsCurrent(const Path: string): Boolean;
  begin
    Result := GenericPath.GenericIsFile(Path) and
      (Os.OsStat(Path).st_mtime >= Os.OsStat(FilePy).st_mtime);
  end;

  function Compile(Optimize: Integer): Boolean;
  begin
    Say('Compiling ' + FilePy);
    try
      PyCompile.CompileFile(FilePy, '', '', True, Optimize);
      Result := True;
    except
      on E: EPyCompileError do
      begin
        { this one is printed without debug too }
        Sys.SysStdout.Write(E.Message + #10);
        Result := False;
      end;
    end;
  end;

begin
  FilePy := PathName + '.py';
  FilePyc := PathName + '.pyc';
  Cached[0] := Importlib.CacheFromSource(FilePy, '');
  Cached[1] := Importlib.CacheFromSource(FilePy, '1');
  Cached[2] := Importlib.CacheFromSource(FilePy, '2');
  { a file of __pycache__ gets the legacy name in the archive }
  ArcName := FilePyc;
  if FOptimize = -1 then
  begin
    { legacy mode: use whatever file is present }
    Existing := '';
    if IsCurrent(FilePyc) then
      Existing := FilePyc;
    for Opt := 0 to 2 do
      if (Existing = '') and IsCurrent(Cached[Opt]) then
        Existing := Cached[Opt];
    DiskName := Existing;
    if Existing = '' then
    begin
      { Compile py into PEP 3147 pyc file. }
      if Compile(-1) then
      begin
        Opt := Importlib.SysOptimize;
        if (Opt < 0) or (Opt > 1) then
          Opt := 2;
        DiskName := Cached[Opt];
      end
      else
      begin
        DiskName := FilePy;
        ArcName := FilePy;
      end;
    end;
  end
  else
  begin
    { new mode: use given optimization level }
    if (FOptimize < 0) or (FOptimize > 2) then
      raise EZipValueError.Create('invalid value for ''optimize'': ' +
        IntToStr(FOptimize));
    DiskName := Cached[FOptimize];
    if not IsCurrent(DiskName) and not Compile(FOptimize) then
    begin
      DiskName := FilePy;
      ArcName := FilePy;
    end;
  end;
  ArchiveName := OsPath.HostPathLib.Split(ArcName).Tail;
  if BaseName <> '' then
    ArchiveName := BaseName + '/' + ArchiveName;
end;

end.
