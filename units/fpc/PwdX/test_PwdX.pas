program test_PwdX;

{ Console test runner for PwdX: the users of this system, read again from
  /etc/passwd. The messages and the repr are CPython 3.12.13's. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, OsPath, TestKit, PwdX;

function ErrorOfUid(Uid: Int64): string;
begin
  Result := '';
  try
    PwdX.GetPwUid(Uid);
  except
    on E: EPyError do
      Result := E.ClassName + ' ' + E.Message;
  end;
end;

function ErrorOfName(const Name: string): string;
begin
  Result := '';
  try
    PwdX.GetPwNam(Name);
  except
    on E: EPyError do
      Result := E.ClassName + ' ' + E.Message;
  end;
end;

{$IFDEF UNIX}
procedure TestFile;
var
  Lines: TStringList;
  Line: string;
  P: TStringArray;
  U: TStructPasswd;
  All: TStructPasswdArray;
  I, Found: Integer;
begin
  U := PwdX.GetPwUid(0);
  TestKit.CheckInt64(0, U.PwUid, 'uid 0');
  TestKit.CheckStr(U.Repr, PwdX.GetPwNam(U.PwName).Repr, 'by its name');
  All := PwdX.GetPwAll;
  Lines := TStringList.Create;
  Lines.LoadFromFile('/etc/passwd');
  for Line in Lines do
  begin
    P := Line.Split([':']);
    if (Length(P) <> 7) or (P[0] = '') or (P[0][1] in ['#', '+', '-']) then
      Continue;
    U := PwdX.GetPwNam(P[0]);
    TestKit.CheckStr(Line, U.PwName + ':' + U.PwPasswd + ':' +
      IntToStr(U.PwUid) + ':' + IntToStr(U.PwGid) + ':' + U.PwGecos + ':' +
      U.PwDir + ':' + U.PwShell, 'getpwnam ' + P[0]);
    Found := 0;
    for I := 0 to High(All) do
      if All[I].Repr = U.Repr then
        Inc(Found);
    TestKit.Check(Found > 0, 'getpwall has ' + P[0]);
    { posixpath.expanduser }
    if (U.PwDir <> '') and (U.PwDir[Length(U.PwDir)] <> '/') then
      TestKit.CheckStr(U.PwDir + '/x',
        OsPath.PosixPathLib.ExpandUser('~' + P[0] + '/x'), '~' + P[0]);
  end;
  Lines.Free;
end;
{$ENDIF}

procedure TestText;
var
  U: TStructPasswd;
begin
  U.PwName := 'root';
  U.PwPasswd := 'x';
  U.PwUid := 0;
  U.PwGid := -1;
  U.PwGecos := 'it''s';
  U.PwDir := '/root';
  U.PwShell := '/bin/bash';
  TestKit.CheckStr('pwd.struct_passwd(pw_name=''root'', pw_passwd=''x'', ' +
    'pw_uid=0, pw_gid=-1, pw_gecos="it''s", pw_dir=''/root'', ' +
    'pw_shell=''/bin/bash'')', U.Repr, 'repr');
{$IFDEF UNIX}
  TestKit.CheckStr('EPyKeyError "getpwnam(): name not found: ''no-such ' +
    'user''"', ErrorOfName('no-such user'), 'no such name');
  TestKit.CheckStr('EPyKeyError ''getpwuid(): uid not found: 3999999999''',
    ErrorOfUid(3999999999), 'no such uid');
  TestKit.CheckStr('EPyKeyError ''getpwuid(): uid not found: -1''',
    ErrorOfUid(-1), 'uid -1');
  TestKit.CheckStr('EPyKeyError ''getpwuid(): uid not found: -1''',
    ErrorOfUid(4294967295), 'the largest uid');
  TestKit.CheckStr('EPyKeyError ''getpwuid(): uid not found''',
    ErrorOfUid(Int64(1) shl 40), 'a uid out of range');
  TestKit.CheckStr('~no-such user/x',
    OsPath.PosixPathLib.ExpandUser('~no-such user/x'), '~ of no user');
  TestKit.CheckStr('EPyValueError embedded null byte',
    ErrorOfName('a'#0'b'), 'a null byte');
{$ELSE}
  TestKit.CheckStr('EPyModuleNotFoundError No module named ''pwd''',
    ErrorOfName('root'), 'no module');
  TestKit.CheckStr('EPyModuleNotFoundError No module named ''pwd''',
    ErrorOfUid(0), 'no module');
{$ENDIF}
end;

begin
  TestText;
{$IFDEF UNIX}
  TestFile;
{$ENDIF}
  Halt(TestKit.TestFinish);
end.
