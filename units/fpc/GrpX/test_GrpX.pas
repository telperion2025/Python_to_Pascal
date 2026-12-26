program test_GrpX;

{ Console test runner for GrpX: the groups of this system, read again from
  /etc/group. The messages and the repr are CPython 3.12.13's. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, TestKit, GrpX;

function ErrorOfGid(Gid: Int64): string;
begin
  Result := '';
  try
    GrpX.GetGrGid(Gid);
  except
    on E: EPyError do
      Result := E.ClassName + ' ' + E.Message;
  end;
end;

function ErrorOfName(const Name: string): string;
begin
  Result := '';
  try
    GrpX.GetGrNam(Name);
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
  G: TStructGroup;
  All: TStructGroupArray;
  I, Found: Integer;
begin
  G := GrpX.GetGrGid(0);
  TestKit.CheckInt64(0, G.GrGid, 'gid 0');
  TestKit.CheckStr(G.Repr, GrpX.GetGrNam(G.GrName).Repr, 'by its name');
  All := GrpX.GetGrAll;
  Lines := TStringList.Create;
  Lines.LoadFromFile('/etc/group');
  for Line in Lines do
  begin
    P := Line.Split([':']);
    if (Length(P) <> 4) or (P[0] = '') or (P[0][1] in ['#', '+', '-']) then
      Continue;
    G := GrpX.GetGrNam(P[0]);
    TestKit.CheckStr(Line, G.GrName + ':' + G.GrPasswd + ':' +
      IntToStr(G.GrGid) + ':' + string.Join(',', G.GrMem),
      'getgrnam ' + P[0]);
    Found := 0;
    for I := 0 to High(All) do
      if All[I].Repr = G.Repr then
        Inc(Found);
    TestKit.Check(Found > 0, 'getgrall has ' + P[0]);
  end;
  Lines.Free;
end;
{$ENDIF}

procedure TestText;
var
  G: TStructGroup;
begin
  G.GrName := 'adm';
  G.GrPasswd := 'x';
  G.GrGid := 4;
  G.GrMem := nil;
  TestKit.CheckStr('grp.struct_group(gr_name=''adm'', gr_passwd=''x'', ' +
    'gr_gid=4, gr_mem=[])', G.Repr, 'repr');
  SetLength(G.GrMem, 2);
  G.GrMem[0] := 'a';
  G.GrMem[1] := 'b';
  TestKit.CheckStr('grp.struct_group(gr_name=''adm'', gr_passwd=''x'', ' +
    'gr_gid=4, gr_mem=[''a'', ''b''])', G.Repr, 'repr with members');
{$IFDEF UNIX}
  TestKit.CheckStr('EPyKeyError "getgrnam(): name not found: ''nogrp!''"',
    ErrorOfName('nogrp!'), 'no such name');
  TestKit.CheckStr('EPyKeyError ''getgrgid(): gid not found: 3999999999''',
    ErrorOfGid(3999999999), 'no such gid');
  TestKit.CheckStr('EPyOverflowError gid is less than minimum',
    ErrorOfGid(-2), 'a gid too small');
  TestKit.CheckStr('EPyOverflowError gid is less than minimum',
    ErrorOfGid(Int64(1) shl 40), 'a gid too large');
  TestKit.CheckStr('EPyKeyError ''getgrgid(): gid not found: -1''',
    ErrorOfGid(4294967295), 'the largest gid');
  TestKit.CheckStr('EPyValueError embedded null byte',
    ErrorOfName('a'#0'b'), 'a null byte');
{$ELSE}
  TestKit.CheckStr('EPyModuleNotFoundError No module named ''grp''',
    ErrorOfName('root'), 'no module');
  TestKit.CheckStr('EPyModuleNotFoundError No module named ''grp''',
    ErrorOfGid(0), 'no module');
{$ENDIF}
end;

begin
  TestText;
{$IFDEF UNIX}
  TestFile;
{$ENDIF}
  Halt(TestKit.TestFinish);
end.
