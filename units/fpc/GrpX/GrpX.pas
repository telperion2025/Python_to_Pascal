unit GrpX;

{ GrpX - Free Pascal port of Python's grp module, the groups of a Unix
  system.

  Translated from CPython 3.12.13 Modules/grpmodule.c: getgrgid, getgrnam,
  getgrall and struct_group. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  The unit is GrpX because Free Pascal has a unit Grp, the declarations of
  the C library. The adaptations are those of the PwdX unit. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

type
  { grp.struct_group }
  TStructGroup = record
    GrName, GrPasswd: string;
    GrGid: Int64;
    GrMem: TStringArray;
    function Repr: string;
  end;
  TStructGroupArray = array of TStructGroup;

{ The entry of a group, by number or by name; EPyKeyError without one }
function GetGrGid(Gid: Int64): TStructGroup;
function GetGrNam(const Name: string): TStructGroup;
{ All entries, in the order the system gives them }
function GetGrAll: TStructGroupArray;

implementation

uses
{$IFDEF UNIX}
  BaseUnix,
{$ENDIF}
  StringX;

function TStructGroup.Repr: string;
var
  I: Integer;
begin
  { the same text as the one of Python }
  Result := 'grp.struct_group(gr_name=' + StringX.PythonReprStr(GrName) +
    ', gr_passwd=' + StringX.PythonReprStr(GrPasswd) +
    ', gr_gid=' + IntToStr(GrGid) + ', gr_mem=[';
  for I := 0 to High(GrMem) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(GrMem[I]);
  end;
  Result := Result + '])';
end;

{$IFDEF UNIX}
type
  { struct group }
  TGroup = record
    Name, Passwd: PAnsiChar;
    Gid: UInt32;
    Mem: PPAnsiChar;
  end;
  PGroup = ^TGroup;

function c_getgrgid_r(Gid: UInt32; out Grp: TGroup; Buf: PAnsiChar;
  Size: SizeUInt; out Found: PGroup): LongInt; cdecl;
  external 'c' name 'getgrgid_r';
function c_getgrnam_r(Name: PAnsiChar; out Grp: TGroup; Buf: PAnsiChar;
  Size: SizeUInt; out Found: PGroup): LongInt; cdecl;
  external 'c' name 'getgrnam_r';
procedure c_setgrent; cdecl; external 'c' name 'setgrent';
function c_getgrent: PGroup; cdecl; external 'c' name 'getgrent';
procedure c_endgrent; cdecl; external 'c' name 'endgrent';

{ mkgrent }
function MkGrEnt(P: PGroup): TStructGroup;
var
  Member: PPAnsiChar;
begin
  Result.GrName := P^.Name;
  Result.GrPasswd := P^.Passwd;
  { _PyLong_FromGid }
  { the biggest number stands for -1 }
  if P^.Gid = High(UInt32) then
    Result.GrGid := -1
  else
    Result.GrGid := P^.Gid;
  Result.GrMem := nil;
  Member := P^.Mem;
  { the list of names ends with an empty pointer }
  while Member^ <> nil do
  begin
    SetLength(Result.GrMem, Length(Result.GrMem) + 1);
    Result.GrMem[High(Result.GrMem)] := Member^;
    Inc(Member);
  end;
end;

procedure RaiseKeyError(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create(StringX.PythonReprStr(Text));
end;

{ The entry of Name, or of Gid when Name is nil }
function Look(Name: PAnsiChar; Gid: UInt32;
  out Entry: TStructGroup): Boolean;
var
  Buf: array of AnsiChar;
  Grp: TGroup;
  Found: PGroup;
  Status: LongInt;
begin
  Buf := nil;
  { a first guess for the room that the names need }
  SetLength(Buf, 1024);
  repeat
    Found := nil;
    if Name <> nil then
      Status := c_getgrnam_r(Name, Grp, @Buf[0], Length(Buf), Found)
    else
      Status := c_getgrgid_r(Gid, Grp, @Buf[0], Length(Buf), Found);
    if Status <> 0 then
      Found := nil;
    { found, or a real answer; else the room was too small }
    if (Found <> nil) or (Status <> ESysERANGE) then
      Break;
    SetLength(Buf, Length(Buf) * 2);
  until False;
  Result := Found <> nil;
  if Result then
    Entry := MkGrEnt(Found)
  else
    Entry := Default(TStructGroup);
end;

function GetGrGid(Gid: Int64): TStructGroup;
begin
  { _Py_Gid_Converter; its message is the same for a number that is too
    large }
  if (Gid < -1) or (Gid > High(UInt32)) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create('gid is less than minimum');
  { -1 becomes the biggest number, and that one is shown as -1 }
  if Gid = High(UInt32) then
    Gid := -1;
  if not Look(nil, UInt32(Gid and $FFFFFFFF), Result) then
    RaiseKeyError('getgrgid(): gid not found: ' + IntToStr(Gid));
end;

function GetGrNam(const Name: string): TStructGroup;
begin
  { C would stop reading there }
  if Pos(#0, Name) > 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('embedded null byte');
  if not Look(PAnsiChar(Name), 0, Result) then
    RaiseKeyError('getgrnam(): name not found: ' +
      StringX.PythonReprStr(Name));
end;

function GetGrAll: TStructGroupArray;
var
  P: PGroup;
begin
  Result := nil;
  { go back to the first one }
  c_setgrent;
  P := c_getgrent;
  while P <> nil do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := MkGrEnt(P);
    P := c_getgrent;
  end;
  c_endgrent;
end;
{$ELSE}
procedure RaiseNoModule;
begin
  { DOWNPORT: raise -> error code }
  raise EPyModuleNotFoundError.Create('No module named ''grp''');
end;

function GetGrGid(Gid: Int64): TStructGroup;
begin
  Result := Default(TStructGroup);
  Result.GrGid := Gid;
  RaiseNoModule;
end;

function GetGrNam(const Name: string): TStructGroup;
begin
  Result := Default(TStructGroup);
  Result.GrName := Name;
  RaiseNoModule;
end;

function GetGrAll: TStructGroupArray;
begin
  Result := nil;
  RaiseNoModule;
end;
{$ENDIF}

end.
