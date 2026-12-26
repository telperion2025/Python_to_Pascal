unit PwdX;

{ PwdX - Free Pascal port of Python's pwd module, the users of a Unix
  system.

  Translated from CPython 3.12.13 Modules/pwdmodule.c: getpwuid, getpwnam,
  getpwall and struct_passwd. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  The unit is PwdX because Free Pascal has a unit Pwd, the declarations of
  the C library.

  Adaptations:
    - struct_passwd is the record TStructPasswd, with Repr. Text is the
      bytes that the C library gives.
    - KeyError is EPyKeyError; its Message is what str() of it gives, the
      text in quotes.
    - Python has no module pwd on Windows. The unit compiles there, and its
      functions raise EPyModuleNotFoundError.
    - The unit sets UserHomeHook of OsPath, so that ExpandUser knows the
      homes of the users. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

type
  { pwd.struct_passwd }
  TStructPasswd = record
    PwName, PwPasswd: string;
    PwUid, PwGid: Int64;
    PwGecos, PwDir, PwShell: string;
    function Repr: string;
  end;
  TStructPasswdArray = array of TStructPasswd;

{ The entry of a user, by number or by name; EPyKeyError without one }
function GetPwUid(Uid: Int64): TStructPasswd;
function GetPwNam(const Name: string): TStructPasswd;
{ All entries, in the order the system gives them }
function GetPwAll: TStructPasswdArray;

implementation

uses
{$IFDEF UNIX}
  BaseUnix, OsPath,
{$ENDIF}
  StringX;

function TStructPasswd.Repr: string;
begin
  { the same text as the one of Python }
  Result := 'pwd.struct_passwd(pw_name=' + StringX.PythonReprStr(PwName) +
    ', pw_passwd=' + StringX.PythonReprStr(PwPasswd) +
    ', pw_uid=' + IntToStr(PwUid) + ', pw_gid=' + IntToStr(PwGid) +
    ', pw_gecos=' + StringX.PythonReprStr(PwGecos) +
    ', pw_dir=' + StringX.PythonReprStr(PwDir) +
    ', pw_shell=' + StringX.PythonReprStr(PwShell) + ')';
end;

{$IFDEF UNIX}
type
  { struct passwd }
  TPasswd = record
    Name, Passwd: PAnsiChar;
    Uid, Gid: UInt32;
{$IF defined(DARWIN) or defined(BSD)}
    Change: NativeInt;
    AccessClass: PAnsiChar;
{$ENDIF}
    Gecos, Dir, Shell: PAnsiChar;
{$IF defined(DARWIN) or defined(BSD)}
    Expire: NativeInt;
    { FreeBSD has a further field }
    Fields: NativeInt;
{$ENDIF}
  end;
  PPasswd = ^TPasswd;

function c_getpwuid_r(Uid: UInt32; out Pwd: TPasswd; Buf: PAnsiChar;
  Size: SizeUInt; out Found: PPasswd): LongInt; cdecl;
  external 'c' name 'getpwuid_r';
function c_getpwnam_r(Name: PAnsiChar; out Pwd: TPasswd; Buf: PAnsiChar;
  Size: SizeUInt; out Found: PPasswd): LongInt; cdecl;
  external 'c' name 'getpwnam_r';
procedure c_setpwent; cdecl; external 'c' name 'setpwent';
function c_getpwent: PPasswd; cdecl; external 'c' name 'getpwent';
procedure c_endpwent; cdecl; external 'c' name 'endpwent';

{ _PyLong_FromUid }
function FromId(Id: UInt32): Int64;
begin
  { the biggest number stands for -1 }
  if Id = High(UInt32) then
    Result := -1
  else
    Result := Id;
end;

function MkPwEnt(P: PPasswd): TStructPasswd;
begin
  Result.PwName := P^.Name;
  Result.PwPasswd := P^.Passwd;
  Result.PwUid := FromId(P^.Uid);
  Result.PwGid := FromId(P^.Gid);
  Result.PwGecos := P^.Gecos;
  Result.PwDir := P^.Dir;
  Result.PwShell := P^.Shell;
end;

procedure RaiseKeyError(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyKeyError.Create(StringX.PythonReprStr(Text));
end;

{ The entry of Name, or of Uid when Name is nil }
function Look(Name: PAnsiChar; Uid: UInt32;
  out Entry: TStructPasswd): Boolean;
var
  Buf: array of AnsiChar;
  Pwd: TPasswd;
  Found: PPasswd;
  Status: LongInt;
begin
  Buf := nil;
  { a first guess for the room that the names need }
  SetLength(Buf, 1024);
  repeat
    Found := nil;
    if Name <> nil then
      Status := c_getpwnam_r(Name, Pwd, @Buf[0], Length(Buf), Found)
    else
      Status := c_getpwuid_r(Uid, Pwd, @Buf[0], Length(Buf), Found);
    if Status <> 0 then
      Found := nil;
    { found, or a real answer; else the room was too small }
    if (Found <> nil) or (Status <> ESysERANGE) then
      Break;
    SetLength(Buf, Length(Buf) * 2);
  until False;
  Result := Found <> nil;
  if Result then
    Entry := MkPwEnt(Found)
  else
    Entry := Default(TStructPasswd);
end;

function GetPwUid(Uid: Int64): TStructPasswd;
begin
  if (Uid < -1) or (Uid > High(UInt32)) then
    RaiseKeyError('getpwuid(): uid not found');
  { the biggest number is -1, and is shown as such }
  if Uid = High(UInt32) then
    Uid := -1;
  if not Look(nil, UInt32(Uid and $FFFFFFFF), Result) then
    RaiseKeyError('getpwuid(): uid not found: ' + IntToStr(Uid));
end;

function GetPwNam(const Name: string): TStructPasswd;
begin
  { C would stop reading there }
  if Pos(#0, Name) > 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('embedded null byte');
  if not Look(PAnsiChar(Name), 0, Result) then
    RaiseKeyError('getpwnam(): name not found: ' +
      StringX.PythonReprStr(Name));
end;

function GetPwAll: TStructPasswdArray;
var
  P: PPasswd;
begin
  Result := nil;
  { go back to the first one }
  c_setpwent;
  P := c_getpwent;
  while P <> nil do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := MkPwEnt(P);
    P := c_getpwent;
  end;
  c_endpwent;
end;

{ What posixpath.expanduser asks of pwd }
function UserHome(const User: string; out Home: string): Boolean;
var
  Entry: TStructPasswd;
begin
  if Pos(#0, User) > 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('embedded null byte');
  { without a name it is the user of this program }
  if User = '' then
    Result := Look(nil, FpGetUid, Entry)
  else
    Result := Look(PAnsiChar(User), 0, Entry);
  Home := Entry.PwDir;
end;
{$ELSE}
procedure RaiseNoModule;
begin
  { DOWNPORT: raise -> error code }
  raise EPyModuleNotFoundError.Create('No module named ''pwd''');
end;

function GetPwUid(Uid: Int64): TStructPasswd;
begin
  Result := Default(TStructPasswd);
  Result.PwUid := Uid;
  RaiseNoModule;
end;

function GetPwNam(const Name: string): TStructPasswd;
begin
  Result := Default(TStructPasswd);
  Result.PwName := Name;
  RaiseNoModule;
end;

function GetPwAll: TStructPasswdArray;
begin
  Result := nil;
  RaiseNoModule;
end;
{$ENDIF}

{$IFDEF UNIX}
initialization
  { so that OsPath can find the home of a user }
  OsPath.UserHomeHook := @UserHome;
{$ENDIF}

end.
