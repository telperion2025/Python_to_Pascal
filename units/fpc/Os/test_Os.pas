program test_Os;

{ Console test runner for Os. Expected values from
  real CPython 3.12 os probed 2026-12-13 over
  temporary-directory operation scripts.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, BaseUnix, PyTypes, StringX, Os, Stat;
var Acc, Summ: string;
var PassCount, FailCount: Integer;
var Fd: Integer;
var B: TByteArray;
var Entries: TScandirEntryArray;
var Names: TStringArray;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function ErrCat(E: Exception): string;
var En: Integer;
begin
  if E is EOsOSError then
  begin
    En := EOsOSError(E).ErrCode;
    case En of
      2: Result := 'FileNotFoundError ' + E.Message;
      17: Result := 'FileExistsError ' + E.Message;
      20: Result := 'NotADirectoryError ' + E.Message;
      21: Result := 'IsADirectoryError ' + E.Message;
      13, 1: Result := 'PermissionError ' + E.Message;
    else
      Result := 'OSError ' + E.Message;
    end;
  end
  else if E is EOsValueError then Result := 'ValueError ' + E.Message
  else if E is EOsKeyError then Result := 'KeyError ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;

function SortedStrs(const A: TStringArray): TStringArray;
var I, J: Integer; Tmp: string;
begin
  Result := System.Copy(A);
  for I := 1 to High(Result) do
  begin
    Tmp := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J] > Tmp) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := Tmp;
  end;
end;
function BoolDigit(B: Boolean): string;
begin if B then Result := '1' else Result := '0'; end;
function BoolI(B: Boolean): Integer;
begin if B then Result := 1 else Result := 0; end;
function EnvKeysFiltered: string;
var KS: TStringArray; I: Integer; Tmp: string;
begin
  KS := OsEnviron.Keys;
  Result := '';
  for I := 0 to High(KS) do
    if Copy(KS[I], 1, 5) = 'XYZZY' then
    begin
      if Result <> '' then Result := Result + '|';
      Result := Result + KS[I];
    end;
  { sort simple bubble }
  KS := SortedStrs(KS);
  Result := '';
  for I := 0 to High(KS) do
    if Copy(KS[I], 1, 5) = 'XYZZY' then
    begin
      if Result <> '' then Result := Result + '|';
      Result := Result + KS[I];
    end;
  Tmp := Result;
end;
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

function ScandirRepr(const EntriesIn: TScandirEntryArray): string;
var I, J: Integer; Tmp: TScandirEntry;
  Entries: TScandirEntryArray;
begin
  Entries := System.Copy(EntriesIn);
  for I := 1 to High(Entries) do
  begin
    Tmp := Entries[I];
    J := I - 1;
    while (J >= 0) and (Entries[J].Name > Tmp.Name) do
    begin
      Entries[J + 1] := Entries[J];
      Dec(J);
    end;
    Entries[J + 1] := Tmp;
  end;
  Result := '[';
  for I := 0 to High(Entries) do
  begin
    if I > 0 then Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Entries[I].Name) + ', ' +
      BoolStr(OsScandirIsFile(Entries[I])) + ', ' +
      BoolStr(OsScandirIsDir(Entries[I])) + ', ' +
      BoolStr(OsScandirIsSymlink(Entries[I])) + ', ' +
      BoolStr(Entries[I].Ino > 0) + ')';
  end;
  Result := Result + ']';
end;

procedure CleanWorkdir;
var Names: TStringArray; I: Integer;
begin
  Names := nil;
  SetLength(Names, 6);
  Names[0] := 'fdfile';
  Names[1] := 'sub/f.txt';
  Names[2] := 'sub/g.txt';
  Names[3] := 'sub/ln';
  Names[4] := 'sub/hard';
  Names[5] := 'sub/nope';
  for I := 0 to High(Names) do
    SysUtils.DeleteFile(Names[I]);
  try OsRmdir('sub'); except on E: Exception do ; end;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure ErrLog(E: Exception);
begin
  AddLog('ERR ' + ErrCat(E));
end;
procedure WriteFileBytes(const Name: string; const B: TByteArray);
var FS: TFileStream;
begin
  FS := TFileStream.Create(Name, fmCreate or fmShareDenyNone);
  try
    if System.Length(B) > 0 then FS.Write(B[0], System.Length(B));
  finally
    FS.Free;
  end;
end;
function ReadFileBytes(const Name: string): TByteArray;
var FS: TFileStream; N: Int64;
begin
  Result := nil;
  FS := TFileStream.Create(Name, fmOpenRead or fmShareDenyNone);
  try
    N := FS.Size;
    if N > 0 then
    begin
      SetLength(Result, N);
      FS.Read(Result[0], N);
    end;
  finally
    FS.Free;
  end;
end;
function ReprList(const A: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(A[J]);
  end;
  Result := Result + ']';
end;

begin
  CleanWorkdir;
  Acc := '';
  CleanWorkdir;
  Acc := '';
  try
    OsEnviron.SetEnv('XYZZY_A', 'one');
    AddLog('setenv ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsEnviron.SetEnv('XYZZY_B', 'two');
    AddLog('setenv ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    if OsEnviron.GetHas('XYZZY_A', Summ) then AddLog('getenv ' + PythonReprStr(Summ)) else AddLog('getenv None');
  except on E: Exception do ErrLog(E);
  end;
  try
    if OsEnviron.GetHas('XYZZY_MISSING', Summ) then AddLog('getenv ' + PythonReprStr(Summ)) else AddLog('getenv None');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('getenvd ' + PythonReprStr(OsGetenv('XYZZY_MISSING', 'dflt')));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('envcontains ' + BoolDigit(OsEnviron.Contains('XYZZY_B')));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('envkeys ' + EnvKeysFiltered);
  except on E: Exception do ErrLog(E);
  end;
  try
    OsEnviron.DelEnv('XYZZY_A');
    AddLog('delenv ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('envcontains ' + BoolDigit(OsEnviron.Contains('XYZZY_A')));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsEnviron.DelEnv('XYZZY_A');
    AddLog('delenv ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsEnviron.SetEnv('BAD=NAME', 'x');
    AddLog('setenv ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsEnviron.SetEnv('', 'x');
    AddLog('setenv ok');
  except on E: Exception do ErrLog(E);
  end;
  Chk(Acc, 'setenv ok' + Chr(10) + 'setenv ok' + Chr(10) + 'getenv ''one''' + Chr(10) + 'getenv None' + Chr(10) + 'getenvd ''dflt''' + Chr(10) + 'envcontains 1' + Chr(10) + 'envkeys XYZZY_A|XYZZY_B' + Chr(10) + 'delenv ok' + Chr(10) + 'envcontains 0' + Chr(10) + 'ERR KeyError ''XYZZY_A''' + Chr(10) + 'ERR ValueError illegal environment variable name' + Chr(10) + 'ERR OSError [Errno 22] Invalid argument');
  CleanWorkdir;
  Acc := '';
  try
    OsMkdir('sub');
    AddLog('mkdir ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsMkdir('sub');
    AddLog('mkdir ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    WriteFileBytes('sub/f.txt', StrBytesOf('hello'));
    AddLog('writefile ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('listdir ' + ReprList(SortedStrs(OsListdir('sub'))));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('scandir ' + ScandirRepr(OsScandir('sub')));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('access ' + BoolDigit(OsAccess('sub/f.txt', R_OK)));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('access ' + BoolDigit(OsAccess('sub/f.txt', F_OK)));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsSymlink('f.txt', 'sub/ln');
    AddLog('symlink ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('readlink ' + PythonReprStr(OsReadlink('sub/ln')));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('scandir ' + ScandirRepr(OsScandir('sub')));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsLink('sub/f.txt', 'sub/hard');
    AddLog('link ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsRename('sub/f.txt', 'sub/g.txt');
    AddLog('rename ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('readfile ' + HexOf(ReadFileBytes('sub/g.txt')));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsRemove('sub/hard');
    AddLog('remove ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsRemove('sub/g.txt');
    AddLog('remove ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsRemove('sub/ln');
    AddLog('remove ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    OsRmdir('sub');
    AddLog('rmdir ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('listdir ' + ReprList(SortedStrs(OsListdir('sub'))));
  except on E: Exception do ErrLog(E);
  end;
  Chk(Acc, 'mkdir ok' + Chr(10) + 'ERR FileExistsError [Errno 17] File exists: ''sub''' + Chr(10) + 'writefile ok' + Chr(10) + 'listdir [''f.txt'']' + Chr(10) + 'scandir [(''f.txt'', True, False, False, True)]' + Chr(10) + 'access 1' + Chr(10) + 'access 1' + Chr(10) + 'symlink ok' + Chr(10) + 'readlink ''f.txt''' + Chr(10) + 'scandir [(''f.txt'', True, False, False, True), (''ln'', True, False, True, True)]' + Chr(10) + 'link ok' + Chr(10) + 'rename ok' + Chr(10) + 'readfile 68656c6c6f' + Chr(10) + 'remove ok' + Chr(10) + 'remove ok' + Chr(10) + 'remove ok' + Chr(10) + 'rmdir ok' + Chr(10) + 'ERR FileNotFoundError [Errno 2] No such file or directory: ''sub''');
  CleanWorkdir;
  Acc := '';
  try OsMkdir('sub'); except on E: Exception do ; end;
  try
    OsChdir('sub');
    AddLog('chdir ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('cwdend ' + BoolDigit(Copy(OsGetcwd, Length(OsGetcwd) - 3, 4) = '/sub'));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsChdir('..');
    AddLog('chdirup ok');
  except on E: Exception do ErrLog(E);
  end;
  Chk(Acc, 'chdir ok' + Chr(10) + 'cwdend 1' + Chr(10) + 'chdirup ok');
  OsChdir('..');
  CleanWorkdir;
  Acc := '';
  try
    AddLog(Format('ids pid=%d ppid=%d uidok=%d gidok=%d cpuok=%d', [BoolI(OsGetpid > 0), BoolI(OsGetppid > 0), BoolI(OsGetuid = OsGeteuid), BoolI(OsGetgid = OsGetegid), BoolI(OsCpuCount >= 1)]));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('urandom ' + IntToStr(System.Length(OsUrandom(16))));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('times user>=0=' + BoolDigit(OsTimes.User >= 0) + ' elapsed>0=' + BoolDigit(OsTimes.Elapsed > 0));
  except on E: Exception do ErrLog(E);
  end;
  Chk(Acc, 'ids pid=1 ppid=1 uidok=1 gidok=1 cpuok=1' + Chr(10) + 'urandom 16' + Chr(10) + 'times user>=0=1 elapsed>0=1');
  CleanWorkdir;
  Acc := '';
  try
    Fd := OsOpen('fdfile', O_CREAT or O_WRONLY);
    AddLog('open fd>=0 ' + BoolDigit(Fd >= 0));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('write ' + IntToStr(OsWrite(Fd, StrBytesOf('abcdef'))));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsClose(Fd);
    Fd := -1;
    AddLog('close ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('readfile ' + HexOf(ReadFileBytes('fdfile')));
  except on E: Exception do ErrLog(E);
  end;
  try
    Fd := OsOpen('fdfile', O_RDONLY);
    AddLog('open fd>=0 ' + BoolDigit(Fd >= 0));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('read ' + HexOf(OsRead(Fd, 3)));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('lseek ' + IntToStr(OsLseek(Fd, 1, SEEK_CUR)));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('read ' + HexOf(OsRead(Fd, 2)));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('lseek ' + IntToStr(OsLseek(Fd, 0, SEEK_END)));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('read ' + HexOf(OsRead(Fd, 1)));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsClose(Fd);
    Fd := -1;
    AddLog('close ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    Fd := OsOpen('fdfile', O_APPEND or O_WRONLY);
    AddLog('open fd>=0 ' + BoolDigit(Fd >= 0));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('lseek ' + IntToStr(OsLseek(Fd, 0, SEEK_SET)));
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('write ' + IntToStr(OsWrite(Fd, StrBytesOf('XY'))));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsClose(Fd);
    Fd := -1;
    AddLog('close ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('readfile ' + HexOf(ReadFileBytes('fdfile')));
  except on E: Exception do ErrLog(E);
  end;
  try
    Fd := OsOpen('missing-xyz', O_RDONLY);
    AddLog('open fd>=0 ' + BoolDigit(Fd >= 0));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsRemove('missing-xyz');
    AddLog('remove ok');
  except on E: Exception do ErrLog(E);
  end;
  try
    AddLog('listdir ' + ReprList(SortedStrs(OsListdir('missing-xyz'))));
  except on E: Exception do ErrLog(E);
  end;
  try
    OsMkdir('fdfile');
    AddLog('mkdir ok');
  except on E: Exception do ErrLog(E);
  end;
  Chk(Acc, 'open fd>=0 1' + Chr(10) + 'write 6' + Chr(10) + 'close ok' + Chr(10) + 'readfile 616263646566' + Chr(10) + 'open fd>=0 1' + Chr(10) + 'read 616263' + Chr(10) + 'lseek 4' + Chr(10) + 'read 6566' + Chr(10) + 'lseek 6' + Chr(10) + 'read ' + Chr(10) + 'close ok' + Chr(10) + 'open fd>=0 1' + Chr(10) + 'lseek 0' + Chr(10) + 'write 2' + Chr(10) + 'close ok' + Chr(10) + 'readfile 6162636465665859' + Chr(10) + 'ERR FileNotFoundError [Errno 2] No such file or directory: ''missing-xyz''' + Chr(10) + 'ERR FileNotFoundError [Errno 2] No such file or directory: ''missing-xyz''' + Chr(10) + 'ERR FileNotFoundError [Errno 2] No such file or directory: ''missing-xyz''' + Chr(10) + 'ERR FileExistsError [Errno 17] File exists: ''fdfile''');
  CleanWorkdir;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
