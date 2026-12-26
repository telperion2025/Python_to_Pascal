program test_Netrc;

{ Console test runner for Netrc. Goldens from real
  CPython 3.12 (probed 2026-12-11). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Codecs, TestKit, Netrc, Tempfile
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

var
  N: TNetrc;
  Login, Account, Password: string;
  OK, Caught: Boolean;
  EMsg, EClass, Scratch, HomeDir, OldHome: string;
  E1: TStringArray;
  PE: ENetrcParseError;

{$IFDEF UNIX}
function libc_setenv(Name, Value: string;
  Overwrite: Integer): Integer; cdecl;
  external 'c' name 'setenv';

function libc_unsetenv(Name: string): Integer; cdecl;
  external 'c' name 'unsetenv';
{$ENDIF}

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

function WriteScratch(const Name, Text: string): string;
var
  SL: TStringList;
begin
  Result := IncludeTrailingPathDelimiter(Scratch) + Name;
  SL := TStringList.Create;
  try
    SL.Text := Text;
    SL.SaveToFile(Result);
  finally
    SL.Free;
  end;
end;

function WriteRawScratch(const Name, Bytes: string): string;
var
  FS: TFileStream;
begin
  Result := IncludeTrailingPathDelimiter(Scratch) + Name;
  FS := TFileStream.Create(Result, fmCreate);
  try
    if Length(Bytes) > 0 then
      FS.WriteBuffer(Bytes[1], Length(Bytes));
  finally
    FS.Free;
  end;
end;

procedure CheckAuth(const Host, ExpLogin, ExpAccount,
  ExpPassword: string; const What: string);
var
  L, A, P: string;
  Found: Boolean;
begin
  Found := N.Authenticators(Host, L, A, P);
  Check(Found, What + ' found');
  CheckStr(ExpLogin, L, What + ' login');
  CheckStr(ExpAccount, A, What + ' account');
  CheckStr(ExpPassword, P, What + ' password');
end;

{$IFDEF UNIX}
var
  { the environment after setenv, which may have moved it }
  c_environ: PPChar; external name 'environ';

{ A file in Latin-1: read in the encoding of the locale, and an error where
  that is UTF-8 too. The answers are CPython 3.12.13's. }
procedure TestLocale;
var
  Path, Old: string;
begin
  Old := GetEnvironmentVariable('LC_ALL');
  Path := WriteRawScratch('latin',
    'machine m login caf'#$E9' password p'#13#10);
  libc_setenv('LC_ALL', 'en_US.ISO-8859-1', 1);
  System.envp := c_environ;
  N := TNetrc.CreateFromFile(Path);
  CheckAuth('m', 'caf'#$C3#$A9, '', 'p', 'a file in the locale''s encoding');
  N.Free;
  libc_setenv('LC_ALL', 'en_US.UTF-8', 1);
  System.envp := c_environ;
  Caught := False;
  try
    N := TNetrc.CreateFromFile(Path);
  except
    on Ex: ECodecsUnicodeDecodeError do
    begin
      Caught := True;
      CheckStr('''utf-8'' codec can''t decode byte 0xe9 in position 19: ' +
        'invalid continuation byte', Ex.Message, 'the error');
    end;
  end;
  Check(Caught, 'neither UTF-8 nor the locale''s encoding');
  if Old <> '' then
    libc_setenv('LC_ALL', Old, 1)
  else
    libc_unsetenv('LC_ALL');
  System.envp := c_environ;
end;
{$ENDIF}

begin
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_netrc_test';
  ForceDirectories(Scratch);

  { basic parse + default fallback + repr (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('n1',
    '# comment line' + #10 +
    'machine alpha login alice account acct password secret' + #10 +
    'machine beta user bob password pw2' + #10 +
    'default login guest password gp' + #10));
  Check(N.HostCount = 3, 'host count golden');
  CheckStr('alpha', N.HostNameAt(0), 'host0 golden');
  CheckAuth('alpha', 'alice', 'acct', 'secret', 'alpha');
  CheckAuth('beta', 'bob', '', 'pw2', 'beta user alias');
  CheckAuth('zzz', 'guest', '', 'gp', 'default fallback');
  CheckStr('machine alpha' + #10 + #9 + 'login alice' + #10 +
    #9 + 'account acct' + #10 + #9 + 'password secret' + #10 +
    'machine beta' + #10 + #9 + 'login bob' + #10 +
    #9 + 'password pw2' + #10 +
    'machine default' + #10 + #9 + 'login guest' + #10 +
    #9 + 'password gp' + #10,
    N.ToNetrcText, 'repr golden');
  N.Free;

  { no default -> not found (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('n2',
    'machine only login u password p' + #10));
  OK := N.Authenticators('nope', Login, Account, Password);
  Check(not OK, 'missing host none golden');
  N.Free;

  { errors (probed messages) }
  ResetCatch;
  try
    N := TNetrc.CreateFromFile(
      WriteScratch('bad1', 'bogus token' + #10));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  Check(Caught, 'bad toplevel raises');
  CheckStr('ENetrcParseError', EClass, 'bad toplevel class');
  CheckStr(Format('bad toplevel token ''bogus'' (%s, line 1)',
    [IncludeTrailingPathDelimiter(Scratch) + 'bad1']),
    EMsg, 'bad toplevel msg golden');

  { a control character in the message }
  ResetCatch;
  try
    N := TNetrc.CreateFromFile(
      WriteScratch('bad4', 'bo'#1'gus' + #10));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr(Format('bad toplevel token ''bo\x01gus'' (%s, line 2)',
    [IncludeTrailingPathDelimiter(Scratch) + 'bad4']),
    EMsg, 'control character msg golden');

  ResetCatch;
  try
    N := TNetrc.CreateFromFile(
      WriteScratch('bad2', 'machine m bogus x' + #10));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr(Format('bad follower token ''bogus'' (%s, line 1)',
    [IncludeTrailingPathDelimiter(Scratch) + 'bad2']),
    EMsg, 'bad follower msg golden');

  ResetCatch;
  try
    N := TNetrc.CreateFromFile(
      WriteScratch('bad3', 'machine' + #10));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr(Format('missing ''machine'' name (%s, line 2)',
    [IncludeTrailingPathDelimiter(Scratch) + 'bad3']),
    EMsg, 'missing name msg golden');

  { macro (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('mac',
    'macdef init' + #10 + 'open host' + #10 +
    'send hello' + #10 + #10 +
    'machine m login u password p' + #10));
  Check(N.MacroCount = 1, 'macro count golden');
  CheckStr('init', N.MacroNameAt(0), 'macro name golden');
  E1 := N.MacroLinesAt(0);
  CheckStrArray(['open host' + #10, 'send hello' + #10], E1,
    'macro lines golden');
  CheckAuth('m', 'u', '', 'p', 'machine after macro');
  CheckStr('machine m' + #10 + #9 + 'login u' + #10 +
    #9 + 'password p' + #10 +
    'macdef init' + #10 + 'open host' + #10 +
    'send hello' + #10 + #10,
    N.ToNetrcText, 'macro repr golden');
  N.Free;

  { CRLF file, as saved on Windows: CPython's text mode reads it the same
    (written as raw bytes so the line endings are exact on every OS). }
  N := TNetrc.CreateFromFile(WriteRawScratch('maccrlf',
    'macdef init'#13#10'open host'#13#10#13#10 +
    'machine m login u password p'#13#10));
  Check(N.MacroCount = 1, 'crlf macro count golden');
  E1 := N.MacroLinesAt(0);
  CheckStrArray(['open host' + #10], E1, 'crlf macro lines golden');
  CheckAuth('m', 'u', '', 'p', 'crlf machine after macro');
  N.Free;

  { macro unterminated (probed) }
  ResetCatch;
  try
    N := TNetrc.CreateFromFile(
      WriteScratch('macbad', 'macdef x' + #10 + 'line1' + #10));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr(Format(
    'Macro definition missing null line terminator. (%s, line 2)',
    [IncludeTrailingPathDelimiter(Scratch) + 'macbad']),
    EMsg, 'macro terminator msg golden');

  { quoted token + escape (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('q1',
    'machine m login "us er" password "p\"w"' + #10));
  CheckAuth('m', 'us er', '', 'p"w', 'quoted tokens');
  N.Free;

  { escaped space (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('q2',
    'machine m login u password a\ b' + #10));
  CheckAuth('m', 'u', '', 'a b', 'escaped space');
  N.Free;

  { comment inside entry (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('q3',
    'machine m # mid comment' + #10 +
    ' login u password p' + #10));
  CheckAuth('m', 'u', '', 'p', 'comment in entry');
  N.Free;

  { duplicate machine overwrite (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('q4',
    'machine m login u1 password p1' + #10 +
    'machine m login u2 password p2' + #10));
  Check(N.HostCount = 1, 'duplicate replaces golden');
  CheckAuth('m', 'u2', '', 'p2', 'duplicate values');
  N.Free;

  { empty file (probed) }
  N := TNetrc.CreateFromFile(WriteScratch('empty', ''));
  Check(N.HostCount = 0, 'empty hosts golden');
  CheckStr('', N.ToNetrcText, 'empty repr golden');
  N.Free;

  { missing file (probed message) }
  ResetCatch;
  try
    N := TNetrc.CreateFromFile(
      IncludeTrailingPathDelimiter(Scratch) + 'nope');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('ENetrcError', EClass, 'missing file class');
  CheckStr(Format('[Errno 2] No such file or directory: ''%s''',
    [IncludeTrailingPathDelimiter(Scratch) + 'nope']),
    EMsg, 'missing file msg golden');

  { error object fields/str (probed) }
  PE := ENetrcParseError.Create('msg', 'file', 3);
  CheckStr('msg (file, line 3)', PE.Message, 'error str golden');
  CheckStr('msg', PE.Msg, 'error msg field');
  CheckStr('file', PE.FileName, 'error file field');
  Check(PE.LineNo = 3, 'error lineno field');
  PE.Free;
  PE := ENetrcParseError.Create('msg');
  CheckStr('msg (None, line None)', PE.Message,
    'error str none golden');
  PE.Free;

  { CreateFromText ergonomic addition }
  N := TNetrc.CreateFromText(
    'machine t login lu password lp' + #10);
  CheckAuth('t', 'lu', '', 'lp', 'from text');
  N.Free;
  ResetCatch;
  try
    N := TNetrc.CreateFromText('x' + #10);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('bad toplevel token ''x'' (None, line 2)', EMsg,
    'from text error golden');

  {$IFDEF UNIX}
  { security check on default ~/.netrc (probed) }
  OldHome := GetEnvironmentVariable('HOME');
  HomeDir := IncludeTrailingPathDelimiter(Scratch) + 'home';
  ForceDirectories(HomeDir);
  WriteScratch('home/.netrc',
    'machine m login u password p' + #10);
  FpChmod(IncludeTrailingPathDelimiter(HomeDir) + '.netrc', $1A4);
  libc_setenv('HOME', HomeDir, 1);
  ResetCatch;
  try
    N := TNetrc.CreateDefault;
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('ENetrcParseError', EClass, 'permissive class golden');
  CheckStr('~/.netrc access too permissive: access permissions ' +
    'must restrict access to only the owner (None, line None)',
    EMsg, 'permissive msg golden');
  FpChmod(IncludeTrailingPathDelimiter(HomeDir) + '.netrc', $180);
  N := nil;
  try
    N := TNetrc.CreateDefault;
    CheckAuth('m', 'u', '', 'p', 'secure default ok');
    N.Free;
  except
    on Ex: Exception do
      Check(False, 'secure default raised: ' + Ex.Message);
  end;
  WriteScratch('home/.netrc',
    'machine m login anonymous password p' + #10);
  FpChmod(IncludeTrailingPathDelimiter(HomeDir) + '.netrc', $1A4);
  N := TNetrc.CreateDefault;
  CheckAuth('m', 'anonymous', '', 'p', 'anonymous ok');
  N.Free;
  TestLocale;
  if OldHome <> '' then
    libc_setenv('HOME', OldHome, 1)
  else
    libc_unsetenv('HOME');
  {$ENDIF}

  if TestFinish <> 0 then
    Halt(1);
end.
