program test_Mimetypes;

{ Console test runner for Mimetypes. Goldens from real
  CPython 3.12 (probed 2026-12-11) against a fresh
  MimeTypes() instance (built-in tables only, so results
  do not depend on any host /etc/mime.types). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Json, Mimetypes, Tempfile;

{$I mimetypes_goldens.inc}

var
  DB, DB2: TMimeTypes;
  T, E: string;
  OK: Boolean;
  All: TStringArray;
  EMsg, EClass, ScratchFile: string;
  Caught: Boolean;
  SL: TStringList;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

procedure CheckGuess(const Url: string; Strict: Boolean;
  const ExpType, ExpEnc: string; const What: string);
var
  MT, EN: string;
  Found: Boolean;
begin
  Found := DB.GuessType(Url, Strict, MT, EN);
  CheckStr(ExpType, MT, What + ' type');
  CheckStr(ExpEnc, EN, What + ' encoding');
  CheckBool(ExpType <> '', Found, What + ' found flag');
end;

procedure CheckAll(const Typ: string; Strict: Boolean;
  const Expected: TStringArray; const What: string);
begin
  All := DB.GuessAllExtensions(Typ, Strict);
  CheckStrArray(Expected, All, What);
end;

function StrOrNone(const S: string): TJsonValue;
begin
  if S = '' then
    Result := Json.JsonNull
  else
    Result := Json.JsonString(S);
end;

{ src/mimetypes_goldens.py }
function RunCase(const C: string): string;
var
  J, R: TJsonValue;
  Kind, Enc: string;
  Args: TStringArray;
  I, Code: Integer;
begin
  J := Json.JsonParse(C);
  if J.Items[0].StringValue = 'type' then
  begin
    DB.GuessType(J.Items[1].StringValue, J.Items[2].BoolValue, Kind, Enc);
    Exit(Json.JsonDump(Json.JsonArray([StrOrNone(Kind), StrOrNone(Enc)])));
  end;
  Args := nil;
  if J.Items[0].StringValue = 'ext' then
  begin
    Args := DB.GuessAllExtensions(J.Items[1].StringValue,
      J.Items[2].BoolValue);
    R := Json.JsonArray([]);
    SetLength(R.Items, Length(Args));
    for I := 0 to High(Args) do
      R.Items[I] := Json.JsonString(Args[I]);
    Exit(Json.JsonDump(R));
  end;
  SetLength(Args, Length(J.Items[1].Items));
  for I := 0 to High(Args) do
    Args[I] := J.Items[1].Items[I].StringValue;
  Kind := Mimetypes.MimetypesOutput(Args, Code);
  Result := Json.JsonDump(Json.JsonArray([Json.JsonInt(Code),
    Json.JsonString(Kind)]));
end;

procedure TestGoldens;
var
  I: Integer;
begin
  DB := TMimeTypes.Create;
  Mimetypes.KnownFiles := nil;
  Mimetypes.MimetypesInit;
  for I := 0 to MimeCount - 1 do
  begin
{$IFDEF WINDOWS}
    { the registry has a say there, and a drive is no part of a name }
    if (Pos('["main"', MimeCases[I]) = 1) or (Pos('"C:', MimeCases[I]) > 0) or
      (Pos('"//h/', MimeCases[I]) > 0) then
      Continue;
{$ENDIF}
    CheckStr(MimeExpected[I], RunCase(MimeCases[I]), MimeCases[I]);
  end;
  DB.Free;
end;

{ init(files) adds to what is there; the registry of Windows has types }
procedure TestInit;
var
  Lines: TStringList;
  FileName, Kind, Enc: string;
begin
  Mimetypes.MimetypesInit;
  Mimetypes.MimetypesAddType('text/x-kept', '.keptx');
  FileName := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_mimetypes_init.types';
  Lines := TStringList.Create;
  Lines.Add('text/x-added addedx');
  Lines.SaveToFile(FileName);
  Lines.Free;
  Mimetypes.MimetypesInit([FileName]);
  Mimetypes.MimetypesGuessType('a.addedx', True, Kind, Enc);
  CheckStr('text/x-added', Kind, 'init(files) reads the file');
  Mimetypes.MimetypesGuessType('a.keptx', True, Kind, Enc);
  CheckStr('text/x-kept', Kind, 'init(files) keeps the database');
  Mimetypes.MimetypesInit;
  Mimetypes.MimetypesGuessType('a.keptx', True, Kind, Enc);
  CheckStr('', Kind, 'init() starts again');
  SysUtils.DeleteFile(FileName);
{$IFDEF WINDOWS}
  { every Windows has these there }
  Mimetypes.MimetypesGuessType('a.txt', True, Kind, Enc);
  CheckStr('text/plain', Kind, '.txt in the registry');
{$ENDIF}
end;

begin
  DB := TMimeTypes.Create;

  CheckGuess('x.html', True, 'text/html', '', 'html strict');
  CheckGuess('x.HTML', True, 'text/html', '', 'HTML upper');
  CheckGuess('x.tgz', True, 'application/x-tar', 'gzip', 'tgz');
  CheckGuess('x.tar.gz', True, 'application/x-tar', 'gzip', 'tar.gz');
  CheckGuess('x.svgz', True, 'image/svg+xml', 'gzip', 'svgz');
  CheckGuess('x.TGZ', True, 'application/x-tar', 'gzip', 'TGZ upper');
  CheckGuess('x.gz', True, '', 'gzip', 'gz only');
  CheckGuess('x.Z', True, '', 'compress', 'Z only');
  CheckGuess('x.unknown', True, '', '', 'unknown');
  CheckGuess('noext', True, '', '', 'noext');
  CheckGuess('http://example.com/a/b.png?q=1', True,
    'image/png', '', 'url with query');
  CheckGuess('https://x/y/', True, '', '', 'url trailing slash');
  CheckGuess('data:text/plain,hello', True, 'text/plain', '',
    'data plain');
  CheckGuess('data:image/png;base64,xxx', True, 'image/png', '',
    'data png');
  CheckGuess('data:,x', True, 'text/plain', '', 'data empty type');
  CheckGuess('data:bad=x,text', True, 'text/plain', '',
    'data equals type');
  CheckGuess('data:text/plain', True, '', '', 'data no comma');
  CheckGuess('file.md', True, 'text/markdown', '', 'md');
  CheckGuess('x.rtf', True, '', '', 'rtf strict none');
  CheckGuess('x.rtf', False, 'application/rtf', '', 'rtf nonstrict');
  CheckGuess('x.jpg', False, 'image/jpeg', '',
    'jpg nonstrict prefers strict map');
  CheckGuess('a/b/c.JSON', True, 'application/json', '', 'JSON path');
  CheckGuess('.hidden', True, '', '', 'hidden file');
  CheckGuess('..txt', True, '', '', 'dotdot file');
  CheckGuess('x.tar.bz2', True, 'application/x-tar', 'bzip2', 'tar.bz2');
  CheckGuess('x.tbz2', True, 'application/x-tar', 'bzip2', 'tbz2');
  CheckGuess('x.br', True, '', 'br', 'br only');
  CheckGuess('x.txt?q=1', True, '', '',
    'schemeless query quirk');
  CheckGuess('a:b.txt', True, 'text/plain', '', 'one-letter scheme');
  CheckGuess('http://h/x.txt?q=1', True, 'text/plain', '',
    'scheme query stripped');

  CheckStr('.html', DB.GuessExtension('text/html', True),
    'ext text/html');
  CheckStr('.html', DB.GuessExtension('TEXT/HTML', True),
    'ext upper type');
  CheckStr('.jpg', DB.GuessExtension('image/jpeg', True),
    'ext image/jpeg');
  CheckStr('', DB.GuessExtension('application/rtf', True),
    'ext rtf strict none');
  CheckStr('.rtf', DB.GuessExtension('application/rtf', False),
    'ext rtf nonstrict');
  CheckStr('', DB.GuessExtension('unknown/x', True),
    'ext unknown none');
  CheckStr('.js', DB.GuessExtension('text/javascript', True),
    'ext javascript');
  CheckStr('.midi', DB.GuessExtension('audio/midi', False),
    'ext midi nonstrict');
  CheckStr('', DB.GuessExtension('audio/midi', True),
    'ext midi strict none');

  CheckAll('text/html', True, [
    '.html', '.htm'], 'all text/html');
  CheckAll('image/jpeg', True, [
    '.jpg', '.jpe', '.jpeg'], 'all image/jpeg');
  CheckAll('application/rtf', True, TStringArray(nil),
    'all rtf strict empty');
  CheckAll('application/rtf', False, [
    '.rtf'], 'all rtf nonstrict');
  CheckAll('audio/midi', False, [
    '.midi', '.mid'], 'all midi nonstrict');
  CheckAll('text/javascript', False, [
    '.js', '.mjs'], 'all javascript');

  { add_type: append-only inverse lists (CPython quirk) }
  DB.AddType('text/e1', '.html', True);
  OK := DB.GuessType('x.html', True, T, E);
  CheckStr('text/e1', T, 'add_type replaces type');
  CheckAll('text/html', True, [
    '.html', '.htm'], 'inv list keeps replaced ext');
  CheckAll('text/e1', True, [
    '.html'], 'inv list new type');
  DB.AddType('text/e1', '.svg', True);
  CheckStr('.html', DB.GuessExtension('text/e1', True),
    'ext first after append');
  CheckAll('text/e1', True, [
    '.html', '.svg'], 'inv list appended');
  DB.AddType('', '.zzz', True);
  OK := DB.GuessType('x.zzz', True, T, E);
  Check(not OK, 'add_type empty type ignored');
  DB.Free;

  { custom type on fresh db }
  DB := TMimeTypes.Create;
  DB.AddType('text/x-custom', '.foo');
  CheckGuess('a.foo', True, 'text/x-custom', '', 'custom guess');
  CheckStr('.foo', DB.GuessExtension('text/x-custom', True),
    'custom ext');
  DB.Free;

  { read_mime_types / ReadFile / ReadLines }
  DB2 := ReadMimeTypesFile(
    '/nonexistent-probe/mime.types');
  Check(DB2 = nil, 'read_mime_types missing nil');
  ScratchFile := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_mimetypes_probe.types';
  SL := TStringList.Create;
  SL.Add('# comment');
  SL.Add('text/x-filedetected foo bar # trailing');
  SL.Add('');
  SL.Add('application/zip zip');
  SL.SaveToFile(ScratchFile);
  SL.Free;
  DB2 := ReadMimeTypesFile(ScratchFile);
  Check(DB2 <> nil, 'read_mime_types creates db');
  OK := DB2.GuessType('x.foo', True, T, E);
  CheckStr('text/x-filedetected', T, 'read foo type');
  OK := DB2.GuessType('x.bar', True, T, E);
  CheckStr('text/x-filedetected', T, 'read bar type');
  CheckStr('.zip', DB2.GuessExtension('application/zip', True),
    'read zip ext');
  DB2.Free;
  DeleteFile(ScratchFile);

  { ReadFile missing raises EMimetypesError }
  DB := TMimeTypes.Create;
  ResetCatch;
  try DB.ReadFile('/nonexistent-probe/mime.types');
  except on Ex: Exception do
    begin
      Caught := True;
      EMsg := Ex.Message;
      EClass := Ex.ClassName;
    end; end;
  Check(Caught, 'readfile missing raises golden');
  CheckStr('EMimetypesError', EClass, 'readfile error class');
  DB.Free;

  { module-level functions (built-in db path; common types
    are stable across host mime.types files) }
  OK := MimetypesGuessType('x.html', True, T, E);
  CheckStr('text/html', T, 'module guess html');
  CheckStr('.html', MimetypesGuessExtension('text/html', True),
    'module ext html');
  CheckStr('image/png', GuessTypeOnly('x.png'),
    'module guess png only-type');
  MimetypesAddType('text/x-mod', '.modx', True);
  OK := MimetypesGuessType('a.modx', True, T, E);
  CheckStr('text/x-mod', T, 'module add_type');

  TestGoldens;
  TestInit;

  if TestFinish <> 0 then
    Halt(1);
end.
