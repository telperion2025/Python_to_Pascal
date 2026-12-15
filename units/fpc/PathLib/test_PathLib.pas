program test_PathLib;

{ Console test runner for PathLib. Pure-path expected values from
  real CPython 3.12 pathlib output on 2026-12-11; concrete-path
  checks are filesystem property checks in a scratch directory.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, PathLib
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

var
  EMsg: string;
  Caught: Boolean;
  RootDir: string;
  P1, P2: TPath;
  Names: TStringArray;
  I: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function StrToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(Result) do
    Result[I] := Byte(Ord(S[I + 1]));
end;

function Join31(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Chr(31);
    Result := Result + A[I];
  end;
end;

function JoinParents(const A: TPurePathArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := PurePathToString(A[I]);
end;

procedure RemoveTree(const S: string);
var
  SR: TSearchRec;
  Found: Integer;
  Sub: string;
begin
  Found := FindFirst(S + '/*', faAnyFile, SR);
  while Found = 0 do
  begin
    if (SR.Name <> '.') and (SR.Name <> '..') then
    begin
      Sub := S + '/' + SR.Name;
      if DirectoryExists(Sub) then
        RemoveTree(Sub)
      else
        DeleteFile(Sub);
    end;
    Found := FindNext(SR);
  end;
  FindClose(SR);
  RemoveDir(S);
end;

begin
  RootDir := IncludeTrailingPathDelimiter(GetTempDir) +
    'pathlibtest_scratch';
  if DirectoryExists(RootDir) then
    RemoveTree(RootDir);
  ForceDirectories(RootDir);

  CheckStr('/a/b/c/../d', PurePathToString(PurePosixPath('/a//b/./c/../d')), 'posix str 0 golden');
  CheckStr('/' + Chr(31) + 'a' + Chr(31) + 'b' + Chr(31) + 'c' + Chr(31) + '..' + Chr(31) + 'd', Join31(PurePathParts(PurePosixPath('/a//b/./c/../d'))), 'posix parts 0 golden');
  CheckStr('/', PurePathAnchor(PurePosixPath('/a//b/./c/../d')), 'posix anchor 0 golden');
  CheckStr('', PurePathDrive(PurePosixPath('/a//b/./c/../d')), 'posix drive 0 golden');
  CheckStr('/', PurePathRoot(PurePosixPath('/a//b/./c/../d')), 'posix root 0 golden');
  Check((PurePathIsAbsolute(PurePosixPath('/a//b/./c/../d'))) = True, 'posix isabs 0 golden');
  CheckStr('d', PurePathName(PurePosixPath('/a//b/./c/../d')), 'posix name 0 golden');
  CheckStr('d', PurePathStem(PurePosixPath('/a//b/./c/../d')), 'posix stem 0 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('/a//b/./c/../d')), 'posix suffix 0 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('/a//b/./c/../d'))), 'posix suffixes 0 golden');
  CheckStr('/a/b/c/..', PurePathToString(PurePathParent(PurePosixPath('/a//b/./c/../d'))), 'posix parent 0 golden');
  CheckStr('/a/b/c/..' + Chr(31) + '/a/b/c' + Chr(31) + '/a/b' + Chr(31) + '/a' + Chr(31) + '/', Join31(JoinParents(PurePathParents(PurePosixPath('/a//b/./c/../d')))), 'posix parents 0 golden');
  CheckStr('a/b', PurePathToString(PurePosixPath('a/b/')), 'posix str 1 golden');
  CheckStr('a' + Chr(31) + 'b', Join31(PurePathParts(PurePosixPath('a/b/'))), 'posix parts 1 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('a/b/')), 'posix anchor 1 golden');
  CheckStr('', PurePathDrive(PurePosixPath('a/b/')), 'posix drive 1 golden');
  CheckStr('', PurePathRoot(PurePosixPath('a/b/')), 'posix root 1 golden');
  Check((PurePathIsAbsolute(PurePosixPath('a/b/'))) = False, 'posix isabs 1 golden');
  CheckStr('b', PurePathName(PurePosixPath('a/b/')), 'posix name 1 golden');
  CheckStr('b', PurePathStem(PurePosixPath('a/b/')), 'posix stem 1 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('a/b/')), 'posix suffix 1 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('a/b/'))), 'posix suffixes 1 golden');
  CheckStr('a', PurePathToString(PurePathParent(PurePosixPath('a/b/'))), 'posix parent 1 golden');
  CheckStr('a' + Chr(31) + '.', Join31(JoinParents(PurePathParents(PurePosixPath('a/b/')))), 'posix parents 1 golden');
  CheckStr('.', PurePathToString(PurePosixPath('')), 'posix str 2 golden');
  CheckStr('', Join31(PurePathParts(PurePosixPath(''))), 'posix parts 2 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('')), 'posix anchor 2 golden');
  CheckStr('', PurePathDrive(PurePosixPath('')), 'posix drive 2 golden');
  CheckStr('', PurePathRoot(PurePosixPath('')), 'posix root 2 golden');
  Check((PurePathIsAbsolute(PurePosixPath(''))) = False, 'posix isabs 2 golden');
  CheckStr('', PurePathName(PurePosixPath('')), 'posix name 2 golden');
  CheckStr('', PurePathStem(PurePosixPath('')), 'posix stem 2 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('')), 'posix suffix 2 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath(''))), 'posix suffixes 2 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath(''))), 'posix parent 2 golden');
  CheckStr('', Join31(JoinParents(PurePathParents(PurePosixPath('')))), 'posix parents 2 golden');
  CheckStr('.', PurePathToString(PurePosixPath('.')), 'posix str 3 golden');
  CheckStr('', Join31(PurePathParts(PurePosixPath('.'))), 'posix parts 3 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('.')), 'posix anchor 3 golden');
  CheckStr('', PurePathDrive(PurePosixPath('.')), 'posix drive 3 golden');
  CheckStr('', PurePathRoot(PurePosixPath('.')), 'posix root 3 golden');
  Check((PurePathIsAbsolute(PurePosixPath('.'))) = False, 'posix isabs 3 golden');
  CheckStr('', PurePathName(PurePosixPath('.')), 'posix name 3 golden');
  CheckStr('', PurePathStem(PurePosixPath('.')), 'posix stem 3 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('.')), 'posix suffix 3 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('.'))), 'posix suffixes 3 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('.'))), 'posix parent 3 golden');
  CheckStr('', Join31(JoinParents(PurePathParents(PurePosixPath('.')))), 'posix parents 3 golden');
  CheckStr('//foo/bar', PurePathToString(PurePosixPath('//foo/bar')), 'posix str 4 golden');
  CheckStr('//' + Chr(31) + 'foo' + Chr(31) + 'bar', Join31(PurePathParts(PurePosixPath('//foo/bar'))), 'posix parts 4 golden');
  CheckStr('//', PurePathAnchor(PurePosixPath('//foo/bar')), 'posix anchor 4 golden');
  CheckStr('', PurePathDrive(PurePosixPath('//foo/bar')), 'posix drive 4 golden');
  CheckStr('//', PurePathRoot(PurePosixPath('//foo/bar')), 'posix root 4 golden');
  Check((PurePathIsAbsolute(PurePosixPath('//foo/bar'))) = True, 'posix isabs 4 golden');
  CheckStr('bar', PurePathName(PurePosixPath('//foo/bar')), 'posix name 4 golden');
  CheckStr('bar', PurePathStem(PurePosixPath('//foo/bar')), 'posix stem 4 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('//foo/bar')), 'posix suffix 4 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('//foo/bar'))), 'posix suffixes 4 golden');
  CheckStr('//foo', PurePathToString(PurePathParent(PurePosixPath('//foo/bar'))), 'posix parent 4 golden');
  CheckStr('//foo' + Chr(31) + '//', Join31(JoinParents(PurePathParents(PurePosixPath('//foo/bar')))), 'posix parents 4 golden');
  CheckStr('/foo', PurePathToString(PurePosixPath('///foo')), 'posix str 5 golden');
  CheckStr('/' + Chr(31) + 'foo', Join31(PurePathParts(PurePosixPath('///foo'))), 'posix parts 5 golden');
  CheckStr('/', PurePathAnchor(PurePosixPath('///foo')), 'posix anchor 5 golden');
  CheckStr('', PurePathDrive(PurePosixPath('///foo')), 'posix drive 5 golden');
  CheckStr('/', PurePathRoot(PurePosixPath('///foo')), 'posix root 5 golden');
  Check((PurePathIsAbsolute(PurePosixPath('///foo'))) = True, 'posix isabs 5 golden');
  CheckStr('foo', PurePathName(PurePosixPath('///foo')), 'posix name 5 golden');
  CheckStr('foo', PurePathStem(PurePosixPath('///foo')), 'posix stem 5 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('///foo')), 'posix suffix 5 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('///foo'))), 'posix suffixes 5 golden');
  CheckStr('/', PurePathToString(PurePathParent(PurePosixPath('///foo'))), 'posix parent 5 golden');
  CheckStr('/', Join31(JoinParents(PurePathParents(PurePosixPath('///foo')))), 'posix parents 5 golden');
  CheckStr('/', PurePathToString(PurePosixPath('/')), 'posix str 6 golden');
  CheckStr('/', Join31(PurePathParts(PurePosixPath('/'))), 'posix parts 6 golden');
  CheckStr('/', PurePathAnchor(PurePosixPath('/')), 'posix anchor 6 golden');
  CheckStr('', PurePathDrive(PurePosixPath('/')), 'posix drive 6 golden');
  CheckStr('/', PurePathRoot(PurePosixPath('/')), 'posix root 6 golden');
  Check((PurePathIsAbsolute(PurePosixPath('/'))) = True, 'posix isabs 6 golden');
  CheckStr('', PurePathName(PurePosixPath('/')), 'posix name 6 golden');
  CheckStr('', PurePathStem(PurePosixPath('/')), 'posix stem 6 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('/')), 'posix suffix 6 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('/'))), 'posix suffixes 6 golden');
  CheckStr('/', PurePathToString(PurePathParent(PurePosixPath('/'))), 'posix parent 6 golden');
  CheckStr('', Join31(JoinParents(PurePathParents(PurePosixPath('/')))), 'posix parents 6 golden');
  CheckStr('a/b.tar.gz', PurePathToString(PurePosixPath('a/b.tar.gz')), 'posix str 7 golden');
  CheckStr('a' + Chr(31) + 'b.tar.gz', Join31(PurePathParts(PurePosixPath('a/b.tar.gz'))), 'posix parts 7 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('a/b.tar.gz')), 'posix anchor 7 golden');
  CheckStr('', PurePathDrive(PurePosixPath('a/b.tar.gz')), 'posix drive 7 golden');
  CheckStr('', PurePathRoot(PurePosixPath('a/b.tar.gz')), 'posix root 7 golden');
  Check((PurePathIsAbsolute(PurePosixPath('a/b.tar.gz'))) = False, 'posix isabs 7 golden');
  CheckStr('b.tar.gz', PurePathName(PurePosixPath('a/b.tar.gz')), 'posix name 7 golden');
  CheckStr('b.tar', PurePathStem(PurePosixPath('a/b.tar.gz')), 'posix stem 7 golden');
  CheckStr('.gz', PurePathSuffix(PurePosixPath('a/b.tar.gz')), 'posix suffix 7 golden');
  CheckStr('.tar' + Chr(31) + '.gz', Join31(PurePathSuffixes(PurePosixPath('a/b.tar.gz'))), 'posix suffixes 7 golden');
  CheckStr('a', PurePathToString(PurePathParent(PurePosixPath('a/b.tar.gz'))), 'posix parent 7 golden');
  CheckStr('a' + Chr(31) + '.', Join31(JoinParents(PurePathParents(PurePosixPath('a/b.tar.gz')))), 'posix parents 7 golden');
  CheckStr('.gitignore', PurePathToString(PurePosixPath('.gitignore')), 'posix str 8 golden');
  CheckStr('.gitignore', Join31(PurePathParts(PurePosixPath('.gitignore'))), 'posix parts 8 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('.gitignore')), 'posix anchor 8 golden');
  CheckStr('', PurePathDrive(PurePosixPath('.gitignore')), 'posix drive 8 golden');
  CheckStr('', PurePathRoot(PurePosixPath('.gitignore')), 'posix root 8 golden');
  Check((PurePathIsAbsolute(PurePosixPath('.gitignore'))) = False, 'posix isabs 8 golden');
  CheckStr('.gitignore', PurePathName(PurePosixPath('.gitignore')), 'posix name 8 golden');
  CheckStr('.gitignore', PurePathStem(PurePosixPath('.gitignore')), 'posix stem 8 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('.gitignore')), 'posix suffix 8 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('.gitignore'))), 'posix suffixes 8 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('.gitignore'))), 'posix parent 8 golden');
  CheckStr('.', Join31(JoinParents(PurePathParents(PurePosixPath('.gitignore')))), 'posix parents 8 golden');
  CheckStr('foo.', PurePathToString(PurePosixPath('foo.')), 'posix str 9 golden');
  CheckStr('foo.', Join31(PurePathParts(PurePosixPath('foo.'))), 'posix parts 9 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('foo.')), 'posix anchor 9 golden');
  CheckStr('', PurePathDrive(PurePosixPath('foo.')), 'posix drive 9 golden');
  CheckStr('', PurePathRoot(PurePosixPath('foo.')), 'posix root 9 golden');
  Check((PurePathIsAbsolute(PurePosixPath('foo.'))) = False, 'posix isabs 9 golden');
  CheckStr('foo.', PurePathName(PurePosixPath('foo.')), 'posix name 9 golden');
  CheckStr('foo.', PurePathStem(PurePosixPath('foo.')), 'posix stem 9 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('foo.')), 'posix suffix 9 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('foo.'))), 'posix suffixes 9 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('foo.'))), 'posix parent 9 golden');
  CheckStr('.', Join31(JoinParents(PurePathParents(PurePosixPath('foo.')))), 'posix parents 9 golden');
  CheckStr('foo', PurePathToString(PurePosixPath('foo')), 'posix str 10 golden');
  CheckStr('foo', Join31(PurePathParts(PurePosixPath('foo'))), 'posix parts 10 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('foo')), 'posix anchor 10 golden');
  CheckStr('', PurePathDrive(PurePosixPath('foo')), 'posix drive 10 golden');
  CheckStr('', PurePathRoot(PurePosixPath('foo')), 'posix root 10 golden');
  Check((PurePathIsAbsolute(PurePosixPath('foo'))) = False, 'posix isabs 10 golden');
  CheckStr('foo', PurePathName(PurePosixPath('foo')), 'posix name 10 golden');
  CheckStr('foo', PurePathStem(PurePosixPath('foo')), 'posix stem 10 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('foo')), 'posix suffix 10 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('foo'))), 'posix suffixes 10 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('foo'))), 'posix parent 10 golden');
  CheckStr('.', Join31(JoinParents(PurePathParents(PurePosixPath('foo')))), 'posix parents 10 golden');
  CheckStr('..foo', PurePathToString(PurePosixPath('..foo')), 'posix str 11 golden');
  CheckStr('..foo', Join31(PurePathParts(PurePosixPath('..foo'))), 'posix parts 11 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('..foo')), 'posix anchor 11 golden');
  CheckStr('', PurePathDrive(PurePosixPath('..foo')), 'posix drive 11 golden');
  CheckStr('', PurePathRoot(PurePosixPath('..foo')), 'posix root 11 golden');
  Check((PurePathIsAbsolute(PurePosixPath('..foo'))) = False, 'posix isabs 11 golden');
  CheckStr('..foo', PurePathName(PurePosixPath('..foo')), 'posix name 11 golden');
  CheckStr('.', PurePathStem(PurePosixPath('..foo')), 'posix stem 11 golden');
  CheckStr('.foo', PurePathSuffix(PurePosixPath('..foo')), 'posix suffix 11 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('..foo'))), 'posix suffixes 11 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('..foo'))), 'posix parent 11 golden');
  CheckStr('.', Join31(JoinParents(PurePathParents(PurePosixPath('..foo')))), 'posix parents 11 golden');
  CheckStr('a.b/c.d.e', PurePathToString(PurePosixPath('a.b/c.d.e')), 'posix str 12 golden');
  CheckStr('a.b' + Chr(31) + 'c.d.e', Join31(PurePathParts(PurePosixPath('a.b/c.d.e'))), 'posix parts 12 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('a.b/c.d.e')), 'posix anchor 12 golden');
  CheckStr('', PurePathDrive(PurePosixPath('a.b/c.d.e')), 'posix drive 12 golden');
  CheckStr('', PurePathRoot(PurePosixPath('a.b/c.d.e')), 'posix root 12 golden');
  Check((PurePathIsAbsolute(PurePosixPath('a.b/c.d.e'))) = False, 'posix isabs 12 golden');
  CheckStr('c.d.e', PurePathName(PurePosixPath('a.b/c.d.e')), 'posix name 12 golden');
  CheckStr('c.d', PurePathStem(PurePosixPath('a.b/c.d.e')), 'posix stem 12 golden');
  CheckStr('.e', PurePathSuffix(PurePosixPath('a.b/c.d.e')), 'posix suffix 12 golden');
  CheckStr('.d' + Chr(31) + '.e', Join31(PurePathSuffixes(PurePosixPath('a.b/c.d.e'))), 'posix suffixes 12 golden');
  CheckStr('a.b', PurePathToString(PurePathParent(PurePosixPath('a.b/c.d.e'))), 'posix parent 12 golden');
  CheckStr('a.b' + Chr(31) + '.', Join31(JoinParents(PurePathParents(PurePosixPath('a.b/c.d.e')))), 'posix parents 12 golden');
  CheckStr('../a', PurePathToString(PurePosixPath('../a')), 'posix str 13 golden');
  CheckStr('..' + Chr(31) + 'a', Join31(PurePathParts(PurePosixPath('../a'))), 'posix parts 13 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('../a')), 'posix anchor 13 golden');
  CheckStr('', PurePathDrive(PurePosixPath('../a')), 'posix drive 13 golden');
  CheckStr('', PurePathRoot(PurePosixPath('../a')), 'posix root 13 golden');
  Check((PurePathIsAbsolute(PurePosixPath('../a'))) = False, 'posix isabs 13 golden');
  CheckStr('a', PurePathName(PurePosixPath('../a')), 'posix name 13 golden');
  CheckStr('a', PurePathStem(PurePosixPath('../a')), 'posix stem 13 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('../a')), 'posix suffix 13 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('../a'))), 'posix suffixes 13 golden');
  CheckStr('..', PurePathToString(PurePathParent(PurePosixPath('../a'))), 'posix parent 13 golden');
  CheckStr('..' + Chr(31) + '.', Join31(JoinParents(PurePathParents(PurePosixPath('../a')))), 'posix parents 13 golden');
  CheckStr('a/../../b', PurePathToString(PurePosixPath('a/../../b')), 'posix str 14 golden');
  CheckStr('a' + Chr(31) + '..' + Chr(31) + '..' + Chr(31) + 'b', Join31(PurePathParts(PurePosixPath('a/../../b'))), 'posix parts 14 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('a/../../b')), 'posix anchor 14 golden');
  CheckStr('', PurePathDrive(PurePosixPath('a/../../b')), 'posix drive 14 golden');
  CheckStr('', PurePathRoot(PurePosixPath('a/../../b')), 'posix root 14 golden');
  Check((PurePathIsAbsolute(PurePosixPath('a/../../b'))) = False, 'posix isabs 14 golden');
  CheckStr('b', PurePathName(PurePosixPath('a/../../b')), 'posix name 14 golden');
  CheckStr('b', PurePathStem(PurePosixPath('a/../../b')), 'posix stem 14 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('a/../../b')), 'posix suffix 14 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('a/../../b'))), 'posix suffixes 14 golden');
  CheckStr('a/../..', PurePathToString(PurePathParent(PurePosixPath('a/../../b'))), 'posix parent 14 golden');
  CheckStr('a/../..' + Chr(31) + 'a/..' + Chr(31) + 'a' + Chr(31) + '.', Join31(JoinParents(PurePathParents(PurePosixPath('a/../../b')))), 'posix parents 14 golden');
  CheckStr('x', PurePathToString(PurePosixPath('x')), 'posix str 15 golden');
  CheckStr('x', Join31(PurePathParts(PurePosixPath('x'))), 'posix parts 15 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('x')), 'posix anchor 15 golden');
  CheckStr('', PurePathDrive(PurePosixPath('x')), 'posix drive 15 golden');
  CheckStr('', PurePathRoot(PurePosixPath('x')), 'posix root 15 golden');
  Check((PurePathIsAbsolute(PurePosixPath('x'))) = False, 'posix isabs 15 golden');
  CheckStr('x', PurePathName(PurePosixPath('x')), 'posix name 15 golden');
  CheckStr('x', PurePathStem(PurePosixPath('x')), 'posix stem 15 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('x')), 'posix suffix 15 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('x'))), 'posix suffixes 15 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('x'))), 'posix parent 15 golden');
  CheckStr('.', Join31(JoinParents(PurePathParents(PurePosixPath('x')))), 'posix parents 15 golden');
  CheckStr('/a', PurePathToString(PurePosixPath('/a')), 'posix str 16 golden');
  CheckStr('/' + Chr(31) + 'a', Join31(PurePathParts(PurePosixPath('/a'))), 'posix parts 16 golden');
  CheckStr('/', PurePathAnchor(PurePosixPath('/a')), 'posix anchor 16 golden');
  CheckStr('', PurePathDrive(PurePosixPath('/a')), 'posix drive 16 golden');
  CheckStr('/', PurePathRoot(PurePosixPath('/a')), 'posix root 16 golden');
  Check((PurePathIsAbsolute(PurePosixPath('/a'))) = True, 'posix isabs 16 golden');
  CheckStr('a', PurePathName(PurePosixPath('/a')), 'posix name 16 golden');
  CheckStr('a', PurePathStem(PurePosixPath('/a')), 'posix stem 16 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('/a')), 'posix suffix 16 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('/a'))), 'posix suffixes 16 golden');
  CheckStr('/', PurePathToString(PurePathParent(PurePosixPath('/a'))), 'posix parent 16 golden');
  CheckStr('/', Join31(JoinParents(PurePathParents(PurePosixPath('/a')))), 'posix parents 16 golden');
  CheckStr('a', PurePathToString(PurePosixPath('a/')), 'posix str 17 golden');
  CheckStr('a', Join31(PurePathParts(PurePosixPath('a/'))), 'posix parts 17 golden');
  CheckStr('', PurePathAnchor(PurePosixPath('a/')), 'posix anchor 17 golden');
  CheckStr('', PurePathDrive(PurePosixPath('a/')), 'posix drive 17 golden');
  CheckStr('', PurePathRoot(PurePosixPath('a/')), 'posix root 17 golden');
  Check((PurePathIsAbsolute(PurePosixPath('a/'))) = False, 'posix isabs 17 golden');
  CheckStr('a', PurePathName(PurePosixPath('a/')), 'posix name 17 golden');
  CheckStr('a', PurePathStem(PurePosixPath('a/')), 'posix stem 17 golden');
  CheckStr('', PurePathSuffix(PurePosixPath('a/')), 'posix suffix 17 golden');
  CheckStr('', Join31(PurePathSuffixes(PurePosixPath('a/'))), 'posix suffixes 17 golden');
  CheckStr('.', PurePathToString(PurePathParent(PurePosixPath('a/'))), 'posix parent 17 golden');
  CheckStr('.', Join31(JoinParents(PurePathParents(PurePosixPath('a/')))), 'posix parents 17 golden');
  CheckStr('c:' + Chr(92) + 'a' + Chr(92) + 'b', PurePathToString(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b')), 'win str 0 golden');
  CheckStr('c:' + Chr(92) + Chr(31) + 'a' + Chr(31) + 'b', Join31(PurePathParts(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b'))), 'win parts 0 golden');
  CheckStr('c:' + Chr(92), PurePathAnchor(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b')), 'win anchor 0 golden');
  CheckStr('c:', PurePathDrive(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b')), 'win drive 0 golden');
  CheckStr(Chr(92), PurePathRoot(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b')), 'win root 0 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b'))) = True, 'win isabs 0 golden');
  CheckStr('c:/a/b', PurePathAsPosix(PureWindowsPath('c:' + Chr(92) + 'a' + Chr(92) + 'b')), 'win asposix 0 golden');
  CheckStr('c:a' + Chr(92) + 'b', PurePathToString(PureWindowsPath('c:a/b')), 'win str 1 golden');
  CheckStr('c:' + Chr(31) + 'a' + Chr(31) + 'b', Join31(PurePathParts(PureWindowsPath('c:a/b'))), 'win parts 1 golden');
  CheckStr('c:', PurePathAnchor(PureWindowsPath('c:a/b')), 'win anchor 1 golden');
  CheckStr('c:', PurePathDrive(PureWindowsPath('c:a/b')), 'win drive 1 golden');
  CheckStr('', PurePathRoot(PureWindowsPath('c:a/b')), 'win root 1 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('c:a/b'))) = False, 'win isabs 1 golden');
  CheckStr('c:a/b', PurePathAsPosix(PureWindowsPath('c:a/b')), 'win asposix 1 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x' + Chr(92) + 'y', PurePathToString(PureWindowsPath('//share/x/y')), 'win str 2 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x' + Chr(92) + Chr(31) + 'y', Join31(PurePathParts(PureWindowsPath('//share/x/y'))), 'win parts 2 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x' + Chr(92), PurePathAnchor(PureWindowsPath('//share/x/y')), 'win anchor 2 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x', PurePathDrive(PureWindowsPath('//share/x/y')), 'win drive 2 golden');
  CheckStr(Chr(92), PurePathRoot(PureWindowsPath('//share/x/y')), 'win root 2 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('//share/x/y'))) = True, 'win isabs 2 golden');
  CheckStr('//share/x/y', PurePathAsPosix(PureWindowsPath('//share/x/y')), 'win asposix 2 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x' + Chr(92), PurePathToString(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x')), 'win str 3 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x' + Chr(92), Join31(PurePathParts(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x'))), 'win parts 3 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x' + Chr(92), PurePathAnchor(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x')), 'win anchor 3 golden');
  CheckStr(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x', PurePathDrive(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x')), 'win drive 3 golden');
  CheckStr(Chr(92), PurePathRoot(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x')), 'win root 3 golden');
  Check((PurePathIsAbsolute(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x'))) = True, 'win isabs 3 golden');
  CheckStr('//share/x/', PurePathAsPosix(PureWindowsPath(Chr(92) + Chr(92) + 'share' + Chr(92) + 'x')), 'win asposix 3 golden');
  CheckStr(Chr(92) + 'a', PurePathToString(PureWindowsPath(Chr(92) + 'a')), 'win str 4 golden');
  CheckStr(Chr(92) + Chr(31) + 'a', Join31(PurePathParts(PureWindowsPath(Chr(92) + 'a'))), 'win parts 4 golden');
  CheckStr(Chr(92), PurePathAnchor(PureWindowsPath(Chr(92) + 'a')), 'win anchor 4 golden');
  CheckStr('', PurePathDrive(PureWindowsPath(Chr(92) + 'a')), 'win drive 4 golden');
  CheckStr(Chr(92), PurePathRoot(PureWindowsPath(Chr(92) + 'a')), 'win root 4 golden');
  Check((PurePathIsAbsolute(PureWindowsPath(Chr(92) + 'a'))) = False, 'win isabs 4 golden');
  CheckStr('/a', PurePathAsPosix(PureWindowsPath(Chr(92) + 'a')), 'win asposix 4 golden');
  CheckStr('a' + Chr(92) + 'b' + Chr(92) + 'c', PurePathToString(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c')), 'win str 5 golden');
  CheckStr('a' + Chr(31) + 'b' + Chr(31) + 'c', Join31(PurePathParts(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c'))), 'win parts 5 golden');
  CheckStr('', PurePathAnchor(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c')), 'win anchor 5 golden');
  CheckStr('', PurePathDrive(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c')), 'win drive 5 golden');
  CheckStr('', PurePathRoot(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c')), 'win root 5 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c'))) = False, 'win isabs 5 golden');
  CheckStr('a/b/c', PurePathAsPosix(PureWindowsPath('a//b' + Chr(92) + Chr(92) + 'c')), 'win asposix 5 golden');
  CheckStr('C:' + Chr(92), PurePathToString(PureWindowsPath('C:' + Chr(92))), 'win str 6 golden');
  CheckStr('C:' + Chr(92), Join31(PurePathParts(PureWindowsPath('C:' + Chr(92)))), 'win parts 6 golden');
  CheckStr('C:' + Chr(92), PurePathAnchor(PureWindowsPath('C:' + Chr(92))), 'win anchor 6 golden');
  CheckStr('C:', PurePathDrive(PureWindowsPath('C:' + Chr(92))), 'win drive 6 golden');
  CheckStr(Chr(92), PurePathRoot(PureWindowsPath('C:' + Chr(92))), 'win root 6 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('C:' + Chr(92)))) = True, 'win isabs 6 golden');
  CheckStr('C:/', PurePathAsPosix(PureWindowsPath('C:' + Chr(92))), 'win asposix 6 golden');
  CheckStr('c:', PurePathToString(PureWindowsPath('c:')), 'win str 7 golden');
  CheckStr('c:', Join31(PurePathParts(PureWindowsPath('c:'))), 'win parts 7 golden');
  CheckStr('c:', PurePathAnchor(PureWindowsPath('c:')), 'win anchor 7 golden');
  CheckStr('c:', PurePathDrive(PureWindowsPath('c:')), 'win drive 7 golden');
  CheckStr('', PurePathRoot(PureWindowsPath('c:')), 'win root 7 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('c:'))) = False, 'win isabs 7 golden');
  CheckStr('c:', PurePathAsPosix(PureWindowsPath('c:')), 'win asposix 7 golden');
  CheckStr(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share' + Chr(92), PurePathToString(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share')), 'win str 8 golden');
  CheckStr(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share' + Chr(92), Join31(PurePathParts(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share'))), 'win parts 8 golden');
  CheckStr(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share' + Chr(92), PurePathAnchor(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share')), 'win anchor 8 golden');
  CheckStr(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share', PurePathDrive(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share')), 'win drive 8 golden');
  CheckStr(Chr(92), PurePathRoot(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share')), 'win root 8 golden');
  Check((PurePathIsAbsolute(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share'))) = True, 'win isabs 8 golden');
  CheckStr('//srv/share/', PurePathAsPosix(PureWindowsPath(Chr(92) + Chr(92) + 'srv' + Chr(92) + 'share')), 'win asposix 8 golden');
  CheckStr('x' + Chr(92) + 'y.txt', PurePathToString(PureWindowsPath('x' + Chr(92) + 'y.txt')), 'win str 9 golden');
  CheckStr('x' + Chr(31) + 'y.txt', Join31(PurePathParts(PureWindowsPath('x' + Chr(92) + 'y.txt'))), 'win parts 9 golden');
  CheckStr('', PurePathAnchor(PureWindowsPath('x' + Chr(92) + 'y.txt')), 'win anchor 9 golden');
  CheckStr('', PurePathDrive(PureWindowsPath('x' + Chr(92) + 'y.txt')), 'win drive 9 golden');
  CheckStr('', PurePathRoot(PureWindowsPath('x' + Chr(92) + 'y.txt')), 'win root 9 golden');
  Check((PurePathIsAbsolute(PureWindowsPath('x' + Chr(92) + 'y.txt'))) = False, 'win isabs 9 golden');
  CheckStr('x/y.txt', PurePathAsPosix(PureWindowsPath('x' + Chr(92) + 'y.txt')), 'win asposix 9 golden');
  CheckStr('/a/c.txt', PurePathToString(PurePathWithName(PurePosixPath('/a/b.txt'), 'c.txt')), 'with_name golden');
  CheckStr('/a/x.txt', PurePathToString(PurePathWithStem(PurePosixPath('/a/b.txt'), 'x')), 'with_stem golden');
  CheckStr('/a/b.md', PurePathToString(PurePathWithSuffix(PurePosixPath('/a/b.txt'), '.md')), 'with_suffix golden');
  CheckStr('/a/b', PurePathToString(PurePathWithSuffix(PurePosixPath('/a/b.txt'), '')), 'with_suffix empty golden');
  ResetCatch;
  try PurePathWithName(PurePosixPath('/'), 'x'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'with_name empty path raises golden');
  CheckStr('EPathLibError:PurePosixPath(''/'') has an empty name', EMsg, 'with_name empty path msg golden');
  ResetCatch;
  try PurePathWithName(PurePosixPath('/a/b'), ''); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'with_name empty name raises golden');
  CheckStr('EPathLibError:Invalid name ''''', EMsg, 'with_name empty name msg golden');
  ResetCatch;
  try PurePathWithName(PurePosixPath('/a/b'), 'x/y'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'with_name slash raises golden');
  CheckStr('EPathLibError:Invalid name ''x/y''', EMsg, 'with_name slash msg golden');
  ResetCatch;
  try PurePathWithSuffix(PurePosixPath('/a/b.txt'), 'txt'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'with_suffix nodot raises golden');
  CheckStr('EPathLibError:Invalid suffix ''txt''', EMsg, 'with_suffix nodot msg golden');
  ResetCatch;
  try PurePathWithSuffix(PurePosixPath('/a/b.txt'), '.x/y'); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'with_suffix slash raises golden');
  CheckStr('EPathLibError:Invalid suffix ''.x/y''', EMsg, 'with_suffix slash msg golden');
  CheckStr('/b/c', PurePathToString(PurePathJoin(PurePosixPath('/a'), '/b/c')), 'join abs reset golden');
  CheckStr('/a/b/c', PurePathToString(PurePathJoin(PurePosixPath('/a/b'), 'c')), 'join rel golden');
  CheckStr('c:' + Chr(92) + 'a' + Chr(92) + 'b', PurePathToString(PurePathJoin(PureWindowsPath('c:\a'), 'b')), 'join win drive golden');
  CheckStr('b/c', PurePathToString(PurePathRelativeTo(PurePosixPath('a/b/c'), PurePosixPath('a'))), 'relative 0 golden');
  ResetCatch;
  try PurePathRelativeTo(PurePosixPath('a/b'), PurePosixPath('x/y')); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'relative 1 raises golden');
  CheckStr('EPathLibError:''a/b'' is not in the subpath of ''x/y''', EMsg, 'relative 1 msg golden');
  CheckStr('a/b', PurePathToString(PurePathRelativeTo(PurePosixPath('/a/b'), PurePosixPath('/'))), 'relative 2 golden');
  ResetCatch;
  try PurePathRelativeTo(PurePosixPath('a/b'), PurePosixPath('a/b/c')); except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'relative 3 raises golden');
  CheckStr('EPathLibError:''a/b'' is not in the subpath of ''a/b/c''', EMsg, 'relative 3 msg golden');
  CheckStr('../a/b/c', PurePathToString(PurePathRelativeTo(PurePosixPath('a/b/c'), PurePosixPath('x'), True)), 'relative 4 golden');
  CheckStr('c', PurePathToString(PurePathRelativeTo(PurePosixPath('a/b/c'), PurePosixPath('a/b'))), 'relative 5 golden');
  CheckStr('b', PurePathToString(PurePathRelativeTo(PurePosixPath('/a/b'), PurePosixPath('/a'))), 'relative 6 golden');
  Check((PurePathIsRelativeTo(PurePosixPath('a/b'), PurePosixPath('a'))) = True, 'is_relative true golden');
  Check((PurePathIsRelativeTo(PurePosixPath('a/b'), PurePosixPath('x'))) = False, 'is_relative false golden');
  Check((PurePathMatch(PurePosixPath('a/b.py'), '*.py')) = True, 'match 0 golden');
  Check((PurePathMatch(PurePosixPath('b.py'), '*.py')) = True, 'match 1 golden');
  Check((PurePathMatch(PurePosixPath('a/b.py'), 'a/*.py')) = True, 'match 2 golden');
  Check((PurePathMatch(PurePosixPath('x/a/b.py'), 'a/*.py')) = True, 'match 3 golden');
  Check((PurePathMatch(PurePosixPath('x/y/b.py'), '**/*.py')) = True, 'match 4 golden');
  Check((PurePathMatch(PurePosixPath('a/b.py'), 'b.py')) = True, 'match 5 golden');
  Check((PurePathMatch(PurePosixPath('a/b.py'), 'A.PY')) = False, 'match 6 golden');
  Check((PurePathMatch(PurePosixPath('a/b.py'), '*.PY')) = False, 'match 7 golden');
  Check((PurePathMatch(PurePosixPath('/a/b.py'), '/a/*.py')) = True, 'match 8 golden');
  Check((PurePathMatch(PurePosixPath('a/b/c.py'), 'a/**/c.py')) = True, 'match 9 golden');
  Check((PurePathMatch(PurePosixPath('a/c.py'), 'a/**/c.py')) = False, 'match 10 golden');
  Check((PurePathMatch(PurePosixPath('a/b.txt'), '*.py')) = False, 'match 11 golden');
  Check((PurePathMatch(PureWindowsPath('A.PY'), '*.py')) = True, 'match win case golden');
  Check((PurePathEqual(PurePosixPath('a//b'), PurePosixPath('a/b'))) = True, 'eq posix same golden');
  Check((PurePathEqual(PureWindowsPath('A/B'), PureWindowsPath('a/b'))) = True, 'eq win case golden');
  Check((PurePathEqual(PureWindowsPath('a'), PurePosixPath('a'))) = False, 'eq cross kind golden');

  { concrete paths in the scratch directory }
  P1 := PathCreate(RootDir + '/sub');
  PathMkDir(P1, True, False);
  Check(PathIsDir(P1), 'mkdir parents golden');
  P2 := PathJoin(P1, 'file.txt');
  PathWriteText(P2, 'hello');
  CheckStr('hello', PathReadText(P2), 'write/read text golden');
  Check(PathIsFile(P2), 'is_file golden');
  CheckInt(5, Integer(PathStatSize(P2)), 'stat size golden');
  PathWriteBytes(P2, StrToBytes('xy'));
  CheckInt(2, Length(PathReadBytes(P2)), 'write bytes len golden');
  P2 := PathJoin(P1, 'other.log');
  PathWriteText(P2, 'log');
  Names := PathIterDir(P1);
  CheckInt(2, Length(Names), 'iterdir count golden');
  Names := PathGlob(P1, '*.txt');
  CheckInt(1, Length(Names), 'glob count golden');
  CheckStr(RootDir + DirectorySeparator + 'sub' + DirectorySeparator +
    'file.txt', Names[0], 'glob path golden');
  Names := PathRGlob(P1, '*.txt');
  CheckInt(1, Length(Names), 'rglob count golden');
  P2 := PathRename(P1, 'renamed');
  Check(PathIsDir(P2), 'rename dir golden');
  CheckStr(RootDir + DirectorySeparator + 'renamed', PathStr(P2),
    'rename target golden');
  PathUnlink(PathJoin(P2, 'file.txt'));
  Check(not PathExists(PathJoin(P2, 'file.txt')), 'unlink golden');
  PathMkDir(PathJoin(P2, 'empty'));
  PathRmDir(PathJoin(P2, 'empty'));
  Check(not PathExists(PathJoin(P2, 'empty')), 'rmdir golden');
  Check(PathIsDir(P2), 'rmdir subdir golden');
  {$IFNDEF WINDOWS}
  PathWriteText(PathJoin(P2, 'dangle_target.txt'), 'x');
  Check(BaseUnix.FpSymlink(PChar('dangle_target.txt'),
    PChar(RootDir + '/renamed/dangle_link')) = 0, 'symlink create golden');
  PathUnlink(PathJoin(P2, 'dangle_target.txt'));
  Check(PathIsSymlink(PathJoin(P2, 'dangle_link')), 'dangling is_symlink golden');
  Check(not PathExists(PathJoin(P2, 'dangle_link')), 'dangling exists false golden');
  PathUnlink(PathJoin(P2, 'dangle_link'));
  Check(not PathIsSymlink(PathJoin(P2, 'dangle_link')), 'dangling unlink golden');
  {$ENDIF}
  RemoveTree(RootDir);
  Check(not DirectoryExists(RootDir), 'cleanup golden');

  if TestFinish <> 0 then
    Halt(1);
end.
