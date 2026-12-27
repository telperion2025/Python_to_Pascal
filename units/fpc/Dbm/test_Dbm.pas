program test_Dbm;

{ Console test runner for Dbm. Expected values from
  real CPython 3.12 dbm.dumb/shelve probed 2026-12-13
  (file formats compared byte-exactly).
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, md5, PyTypes, PyErrors, StringX, Json, Ast, Codecs,
  Pickle, Dbm;

{$I dbm_goldens.inc}

var Total, Bad, CaseNo: Integer;
var DB: TDumbDbm;
var SH: TShelf;
var Acc: string;
var PV0, PV1, PV2, PV3, PV4, PV5, PV6, PV7, PV8, PV9, PV10, PV11, PV12, PV13, PV14, PV15: TPickleValue;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + H[(B[I] shr 4) + 1] + H[(B[I] and 15) + 1];
end;
function StrBytesOf(const S: string): TByteArray;
var I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do Result[I-1] := Byte(S[I]);
end;
function ErrCat(E: Exception): string;
begin
  if E is EDbmKeyError then Result := 'KeyError'
  else if E is EDbmValueError then Result := 'ValueError'
  else if E is EDbmError then Result := 'error'
  else if E is EDbmOSError then
  begin
    if Copy(E.Message, 1, 8) = '[Errno 2' then Result := 'FileNotFoundError' else Result := 'OSError';
  end
  else if E is EPickleError then Result := 'EPickleError'
  else Result := E.ClassName;
end;
procedure Chk(const Got, Exp: string);
begin Inc(Total);
  if Got <> Exp then begin Inc(Bad); WriteLn('MISMATCH case=', CaseNo, #10, ' exp=[', Exp, ']', #10, ' got=[', Got, ']'); end;
end;
function FileHex(const Name: string): string;
var FS: TFileStream; B: TByteArray; N: Int64;
begin
  if not FileExists(Name) then Exit('NONE');
  FS := TFileStream.Create(Name, fmOpenRead or fmShareDenyNone);
  try
    N := FS.Size;
    B := nil;
    if N > 0 then begin SetLength(B, N); FS.Read(B[0], N); end;
    Result := HexOf(B);
  finally FS.Free; end;
end;
procedure CleanFiles;
var Suf: TStringArray; I: Integer;
begin
  Suf := nil;
  SetLength(Suf, 6);
  Suf[0] := ''; Suf[1] := '.dat'; Suf[2] := '.dir'; Suf[3] := '.bak'; Suf[4] := '.pag'; Suf[5] := '.db';
  for I := 0 to High(Suf) do SysUtils.DeleteFile('dbtest' + Suf[I]);
  SysUtils.DeleteFile('junkfile');
  SysUtils.DeleteFile('gnufile');
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;


function JoinHexKeys(const Keys: TStringArray): string;
var I: Integer;
begin
  Result := '';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then Result := Result + '|';
    Result := Result + HexOf(StrBytesOf(Keys[I]));
  end;
end;
function JoinHexItems(D: TDumbDbm): string;
var Items: TDbmItemArray; I: Integer;
begin
  Items := D.ItemsList;
  Result := '';
  for I := 0 to High(Items) do
  begin
    if I > 0 then Result := Result + '|';
    Result := Result + HexOf(StrBytesOf(Items[I].Key)) + '=' + HexOf(StrBytesOf(Items[I].Value));
  end;
end;
function BoolDigit(B: Boolean): string;
begin if B then Result := '1' else Result := '0'; end;
procedure WriteBytesToFile(const Name: string; const B: TByteArray);
var FS: TFileStream;
begin
  FS := TFileStream.Create(Name, fmCreate or fmShareDenyNone);
  try
    if System.Length(B) > 0 then FS.Write(B[0], System.Length(B));
  finally FS.Free; end;
end;
function WhichDbText(const Name: string): string;
var Known: Boolean; R: string;
begin
  R := DbmWhichDb(Name, Known);
  if Known then Result := R else Result := 'None';
end;

procedure Chunk0;
begin
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('key1', 'value1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('key2', 'textval');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('keys ' + JoinHexKeys(DB.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('key1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('len ' + IntToStr(DB.Count));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('contains ' + BoolDigit(DB.Contains('key2')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('contains ' + BoolDigit(DB.Contains('nope')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('key1', 'v2-longer-value');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.bak ' + FileHex('dbtest.bak'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dat ' + FileHex('dbtest.dat'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('whichdb ' + WhichDbText('dbtest'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB := DumbOpen('dbtest', 'r');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('key1'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('key2'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'set ok' + Chr(10) + 'keys 6b657931|6b657932' + Chr(10) + 'get 76616c756531' + Chr(10) + 'len 2' + Chr(10) + 'contains 1' + Chr(10) + 'contains 0' + Chr(10) + 'file.dir 276b657931272c2028302c2036290a276b657932272c20283531322c2037290a' + Chr(10) + 'set ok' + Chr(10) + 'file.dir 276b657931272c2028302c2036290a276b657932272c20283531322c2037290a' + Chr(10) + 'close ok' + Chr(10) + 'file.dir 276b657931272c2028302c203135290a276b657932272c20283531322c2037290a' + Chr(10) + 'file.bak 276b657931272c2028302c2036290a276b657932272c20283531322c2037290a' + Chr(10) + 'file.dat 76322d6c6f6e6765722d76616c756500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000007465787476616c' + Chr(10) + 'whichdb dbm.dumb' + Chr(10) + 'open ok' + Chr(10) + 'get 76322d6c6f6e6765722d76616c7565' + Chr(10) + 'get 7465787476616c' + Chr(10) + 'close ok');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', 'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', 'short');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('a'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', 'yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('a'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dat ' + FileHex('dbtest.dat'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'set ok' + Chr(10) + 'get 73686f7274' + Chr(10) + 'set ok' + Chr(10) + 'get 797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979' + Chr(10) + 'close ok' + Chr(10) + 'file.dir 2761272c20283531322c20363030290a' + Chr(10) + 'file.dat 73686f7274787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787878787800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979797979');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
end;

procedure Chunk1;
begin
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', '1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('b', '2');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.DelItem('a');
    AddLog('del ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('keys ' + JoinHexKeys(DB.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.bak ' + FileHex('dbtest.bak'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'set ok' + Chr(10) + 'del ok' + Chr(10) + 'keys 62' + Chr(10) + 'file.dir 2762272c20283531322c2031290a' + Chr(10) + 'close ok' + Chr(10) + 'file.dir 2762272c20283531322c2031290a' + Chr(10) + 'file.bak 2762272c20283531322c2031290a');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', '1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB := DumbOpen('dbtest', 'r');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('x', 'y');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.DelItem('a');
    AddLog('del ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('a'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'close ok' + Chr(10) + 'open ok' + Chr(10) + 'ERR OSError The database is opened for reading only' + Chr(10) + 'ERR OSError The database is opened for reading only' + Chr(10) + 'get 31' + Chr(10) + 'close ok');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', '1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB := DumbOpen('dbtest', 'n');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('keys ' + JoinHexKeys(DB.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('len ' + IntToStr(DB.Count));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'close ok' + Chr(10) + 'open ok' + Chr(10) + 'keys ' + Chr(10) + 'len 0' + Chr(10) + 'close ok' + Chr(10) + 'file.dir ');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'w');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'ERR FileNotFoundError [Errno 2] No such file or directory: b''dbtest.dat''');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
end;

procedure Chunk2;
begin
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', '1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SysUtils.DeleteFile('dbtest.dir');
    AddLog('delfile ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB := DumbOpen('dbtest', 'r');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'close ok' + Chr(10) + 'delfile ok' + Chr(10) + 'ERR FileNotFoundError [Errno 2] No such file or directory: b''dbtest.dir''');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'x');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'ERR ValueError Flag must be one of ''r'', ''w'', ''c'', or ''n''');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('missing'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.DelItem('missing');
    AddLog('del ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('', 'emptykey');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem(''))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('keys ' + JoinHexKeys(DB.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'ERR KeyError b''missing''' + Chr(10) + 'ERR KeyError b''missing''' + Chr(10) + 'set ok' + Chr(10) + 'get 656d7074796b6579' + Chr(10) + 'keys ' + Chr(10) + 'close ok');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('' + Chr(255) + '' + Chr(254) + '', '' + Chr(0) + '' + Chr(1) + '' + Chr(255) + '');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a''b' + Chr(92) + 'c' + Chr(10) + 'd', 'v');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('' + Chr(128) + '' + Chr(173) + '', 'w');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dat ' + FileHex('dbtest.dat'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB := DumbOpen('dbtest', 'r');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('' + Chr(255) + '' + Chr(254) + ''))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('a''b' + Chr(92) + 'c' + Chr(10) + 'd'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('' + Chr(128) + '' + Chr(173) + ''))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('keys ' + JoinHexKeys(DB.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'set ok' + Chr(10) + 'set ok' + Chr(10) + 'close ok' + Chr(10) + 'file.dir 27fffe272c2028302c2033290a226127625c5c635c6e64222c20283531322c2031290a275c7838305c786164272c2028313032342c2031290a' + Chr(10) + 'file.dat 0001ff0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000760000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000077' + Chr(10) + 'open ok' + Chr(10) + 'get 0001ff' + Chr(10) + 'get 76' + Chr(10) + 'get 77' + Chr(10) + 'keys fffe|6127625c630a64|80ad' + Chr(10) + 'close ok');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
end;

procedure Chunk3;
begin
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', '1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('keys ' + JoinHexKeys(DB.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('get ' + HexOf(StrBytesOf(DB.GetItem('a'))));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('b', '2');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.DelItem('a');
    AddLog('del ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('contains ' + BoolDigit(DB.Contains('a')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('len ' + IntToStr(DB.Count));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Sync;
    AddLog('sync ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'close ok' + Chr(10) + 'ERR OSError DBM object has already been closed' + Chr(10) + 'ERR OSError DBM object has already been closed' + Chr(10) + 'ERR OSError DBM object has already been closed' + Chr(10) + 'ERR OSError DBM object has already been closed' + Chr(10) + 'ERR OSError DBM object has already been closed' + Chr(10) + 'ERR OSError DBM object has already been closed' + Chr(10) + 'sync ok');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DumbOpen('dbtest', 'c');
    AddLog('open ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', '1');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Sync;
    AddLog('sync ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.SetItem('a', 'longer-value');
    AddLog('set ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB.Close;
    AddLog('close ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'open ok' + Chr(10) + 'set ok' + Chr(10) + 'sync ok' + Chr(10) + 'file.dir 2761272c2028302c2031290a' + Chr(10) + 'set ok' + Chr(10) + 'file.dir 2761272c2028302c2031290a' + Chr(10) + 'close ok' + Chr(10) + 'file.dir 2761272c2028302c203132290a');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    DB := DbmOpenFile('dbtest', 'r');
    AddLog('gopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'ERR error db file doesn''t exist; use ''c'' or ''n'' flag to create a new db');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    WriteBytesToFile('junkfile', StrBytesOf('hello world not a db'));
    AddLog('writefile ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('whichdb ' + WhichDbText('junkfile'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('whichdb ' + WhichDbText('no-such-file-xyz'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    WriteBytesToFile('gnufile', StrBytesOf('' + Chr(206) + 'y5' + Chr(19) + 'rest'));
    AddLog('writefile ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('whichdb ' + WhichDbText('gnufile'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    DB := DbmOpenFile('gnufile', 'r');
    AddLog('gopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'writefile ok' + Chr(10) + 'whichdb ' + Chr(10) + 'whichdb None' + Chr(10) + 'writefile ok' + Chr(10) + 'whichdb ' + Chr(10) + 'ERR error db type could not be determined');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
end;

procedure Chunk4;
begin
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    SH := ShelfOpen('dbtest', 'c', 4, False);
    AddLog('sopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleList;
    PV1 := PickleInt(1);
    PickleListAppend(PV0, PV1);
    PV2 := PickleInt(2);
    PickleListAppend(PV0, PV2);
    PV3 := PickleInt(3);
    PickleListAppend(PV0, PV3);
    SH.SetItem('nums', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleStr('test');
    SH.SetItem('name', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleDict;
    PV1 := PickleStr('a');
    PV2 := PickleTuple;
    PV3 := PickleInt(1);
    PickleListAppend(PV2, PV3);
    PV4 := PickleFloat(2.5);
    PickleListAppend(PV2, PV4);
    PV5 := PickleStr('x');
    PickleListAppend(PV2, PV5);
    PickleDictSet(PV0, PV1, PV2);
    SH.SetItem('nested', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('nums'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('name'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('nested'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('skeys ' + JoinHexKeys(SH.KeysList));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('scontains ' + BoolDigit(SH.Contains('nums')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('scontains ' + BoolDigit(SH.Contains('nope')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.Close;
    AddLog('sclose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dat ' + FileHex('dbtest.dat'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH := ShelfOpen('dbtest', 'r', 5, False);
    AddLog('sopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('nums'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('missing'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.Close;
    AddLog('sclose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('nums'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'sopen ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sget 8004950b000000000000005d94284b014b024b03652e' + Chr(10) + 'sget 80049508000000000000008c0474657374942e' + Chr(10) + 'sget 80049519000000000000007d948c0161944b014740040000000000008c0178948794732e' + Chr(10) + 'skeys 6e756d73|6e616d65|6e6573746564' + Chr(10) + 'scontains 1' + Chr(10) + 'scontains 0' + Chr(10) + 'sclose ok' + Chr(10) + 'file.dir 276e756d73272c2028302c203232290a276e616d65272c20283531322c203139290a276e6573746564272c2028313032342c203336290a' + Chr(10) + 'file.dat 8004950b000000000000005d94284b014b024b03652e0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000080049508000000000000008c0474657374942e0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000080049519000000000000007d948c0161944b014740040000000000008c0178948794732e' + Chr(10) + 'sopen ok' + Chr(10) + 'sget 8004950b000000000000005d94284b014b024b03652e' + Chr(10) + 'ERR KeyError b''missing''' + Chr(10) + 'sclose ok' + Chr(10) + 'ERR ValueError invalid operation on closed shelf');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    SH := ShelfOpen('dbtest', 'c', 0, False);
    AddLog('sopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleInt(42);
    SH.SetItem('i', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleStr('hello');
    SH.SetItem('s', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.Close;
    AddLog('sclose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dat ' + FileHex('dbtest.dat'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'sopen ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sclose ok' + Chr(10) + 'file.dat 4934320a2e0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000005668656c6c6f0a70300a2e');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    SH := ShelfOpen('dbtest', 'c', 4, True);
    AddLog('sopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleList;
    PV1 := PickleInt(1);
    PickleListAppend(PV0, PV1);
    SH.SetItem('a', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('a'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleList;
    PV1 := PickleInt(1);
    PickleListAppend(PV0, PV1);
    PV2 := PickleInt(2);
    PickleListAppend(PV0, PV2);
    SH.SetItem('a', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.Sync;
    AddLog('ssync ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('a'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.DelItem('a');
    AddLog('sdel ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('scontains ' + BoolDigit(SH.Contains('a')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.Close;
    AddLog('sclose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'sopen ok' + Chr(10) + 'sset ok' + Chr(10) + 'sget 80049506000000000000005d944b01612e' + Chr(10) + 'sset ok' + Chr(10) + 'ssync ok' + Chr(10) + 'sget 80049509000000000000005d94284b014b02652e' + Chr(10) + 'sdel ok' + Chr(10) + 'scontains 0' + Chr(10) + 'sclose ok');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
end;

procedure Chunk5;
begin
  Inc(CaseNo);
  CleanFiles;
  Acc := '';
  DB := nil; SH := nil;
  try
    SH := ShelfOpen('dbtest', 'c', 4, False);
    AddLog('sopen ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleFloat(3.25);
    SH.SetItem('f', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleBool(True);
    SH.SetItem('b', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleNone;
    SH.SetItem('n', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleBytes(StrBytesOf('bytes' + Chr(0) + 'here'));
    SH.SetItem('by', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    PV0 := PickleTuple;
    PV1 := PickleInt(1);
    PickleListAppend(PV0, PV1);
    PV2 := PickleStr('two');
    PickleListAppend(PV0, PV2);
    SH.SetItem('tup', PV0);
    AddLog('sset ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('f'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('b'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('n'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('by'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('sget ' + HexOf(PickleDumps(SH.GetItem('tup'), 4)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    SH.Close;
    AddLog('sclose ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dat ' + FileHex('dbtest.dat'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  try
    AddLog('file.dir ' + FileHex('dbtest.dir'));
  except on E: Exception do AddLog('ERR ' + ErrCat(E) + ' ' + E.Message);
  end;
  Chk(Acc, 'sopen ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sset ok' + Chr(10) + 'sget 8004950a0000000000000047400a0000000000002e' + Chr(10) + 'sget 8004882e' + Chr(10) + 'sget 80044e2e' + Chr(10) + 'sget 8004950e00000000000000430a62797465730068657265942e' + Chr(10) + 'sget 8004950b000000000000004b018c0374776f9486942e' + Chr(10) + 'sclose ok' + Chr(10) + 'file.dat 8004950a0000000000000047400a0000000000002e00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000008004882e0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000080044e2e000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000008004950e00000000000000430a62797465730068657265942e000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000008004950b000000000000004b018c0374776f9486942e' + Chr(10) + 'file.dir 2766272c2028302c203231290a2762272c20283531322c2034290a276e272c2028313032342c2034290a276279272c2028313533362c203235290a27747570272c2028323034382c203232290a');
  if DB <> nil then begin DB.Close; DB.Free; DB := nil; end;
  if SH <> nil then begin SH.Close; SH.Free; SH := nil; end;
end;

{ ---- CPython dbm.dumb/shelve goldens (src/dbm_goldens.py) ---- }

function DbUnhex(const H: string): string;
var I: Integer;
begin
  Result := '';
  SetLength(Result, Length(H) div 2);
  for I := 1 to Length(H) div 2 do
    Result[I] := Chr(StrToInt('$' + Copy(H, 2 * I - 1, 2)));
end;

function DbHexStr(const S: string): string;
begin
  Result := HexOf(StrBytesOf(S));
end;

function DbBytesStr(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then Move(B[0], Result[1], Length(B));
end;

function DbShow(const S: string): string;
begin
  if Length(S) <= 64 then
    Result := DbHexStr(S)
  else
    Result := 'L' + IntToStr(Length(S)) + ':' + MD5Print(MD5String(S));
end;

function DbFileInfo(const Name: string; Full: Boolean): string;
var FS: TFileStream; S: string;
begin
  if not FileExists(Name) then Exit('NONE');
  FS := TFileStream.Create(Name, fmOpenRead or fmShareDenyNone);
  try
    S := '';
    SetLength(S, FS.Size);
    if FS.Size > 0 then FS.Read(S[1], FS.Size);
  finally FS.Free; end;
  if Full then
    Result := DbHexStr(S)
  else
    Result := IntToStr(Length(S)) + ':' + MD5Print(MD5String(S));
end;

function DbSnap: string;
begin
  Result := DbFileInfo('gdb.dir', True) + ',' + DbFileInfo('gdb.dat', False) +
    ',' + DbFileInfo('gdb.bak', False);
end;

{ dbm.dumb.error is OSError; the port's exception classes map onto the
  CPython types the goldens name }
function DbErrName(E: Exception): string;
begin
  if E is EDbmKeyError then Result := 'KeyError'
  else if E is EDbmValueError then Result := 'ValueError'
  else if E is EDbmError then Result := 'OSError'
  else if E is EDbmOSError then
  begin
    if Copy(E.Message, 1, 8) = '[Errno 2' then Result := 'FileNotFoundError'
    else Result := 'OSError';
  end
  else Result := E.ClassName;
end;

function DbSplit(const S: string; Sep: Char): TStringArray;
var I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function DbRunScript(const Script: string): string;
var
  Ops, F, Keys: TStringArray;
  Items: TDbmItemArray;
  D: TDumbDbm;
  Sh: TShelf;
  I, J: Integer;
  R: string;
  Known: Boolean;

  procedure CloseAll;
  begin
    if Sh <> nil then
    begin
      try Sh.Close; except end;
      try Sh.Free; except end;
    end;
    if D <> nil then
    begin
      try D.Close; except end;
      try D.Free; except end;
    end;
    Sh := nil;
    D := nil;
  end;

  function IsShelfOp(const N: string): Boolean;
  begin
    Result := (N = 'sset') or (N = 'sget') or (N = 'sdel') or (N = 'shas') or
      (N = 'skeys') or (N = 'slen') or (N = 'ssync') or (N = 'sclose');
  end;

begin
  D := nil;
  Sh := nil;
  Result := '';
  Ops := DbSplit(Script, ';');
  for I := 0 to High(Ops) do
  begin
    F := DbSplit(Ops[I], ' ');
    try
      if F[0] = 'open' then
      begin
        CloseAll;
        D := DumbOpen('gdb', F[1]);
        R := 'ok';
      end
      else if F[0] = 'sopen' then
      begin
        CloseAll;
        Sh := TShelf.Create(DumbOpen('gdb', F[1]), 4, F[2] = '1');
        R := 'ok';
      end
      else if F[0] = 'snap' then
        R := DbSnap
      else if F[0] = 'whichdb' then
      begin
        R := DbmWhichDb('gdb', Known);
        if not Known then R := 'None'
        else if R = '' then R := '''''';
      end
      else if IsShelfOp(F[0]) then
      begin
        if Sh = nil then
          R := 'ERR noopen'
        else if F[0] = 'sset' then
        begin
          Sh.SetItem(DbUnhex(F[1]), PickleLoads(StrBytesOf(DbUnhex(F[2]))));
          R := 'ok';
        end
        else if F[0] = 'sget' then
          R := DbShow(DbBytesStr(PickleDumps(Sh.GetItem(DbUnhex(F[1])), 4)))
        else if F[0] = 'sdel' then
        begin
          Sh.DelItem(DbUnhex(F[1]));
          R := 'ok';
        end
        else if F[0] = 'shas' then
          R := BoolToStr(Sh.Contains(DbUnhex(F[1])), 'True', 'False')
        else if F[0] = 'skeys' then
        begin
          Keys := Sh.KeysList;
          R := '';
          for J := 0 to High(Keys) do
          begin
            if J > 0 then R := R + ',';
            R := R + DbHexStr(Keys[J]);
          end;
        end
        else if F[0] = 'slen' then
          R := IntToStr(Sh.Count)
        else if F[0] = 'ssync' then
        begin
          Sh.Sync;
          R := 'ok';
        end
        else
        begin
          Sh.Close;
          R := 'ok';
        end;
      end
      else if D = nil then
        R := 'ERR noopen'
      else if F[0] = 'set' then
      begin
        D.SetItem(DbUnhex(F[1]), DbUnhex(F[2]));
        R := 'ok';
      end
      else if F[0] = 'get' then
        R := DbShow(D.GetItem(DbUnhex(F[1])))
      else if F[0] = 'del' then
      begin
        D.DelItem(DbUnhex(F[1]));
        R := 'ok';
      end
      else if F[0] = 'has' then
        R := BoolToStr(D.Contains(DbUnhex(F[1])), 'True', 'False')
      else if F[0] = 'keys' then
      begin
        Keys := D.KeysList;
        R := '';
        for J := 0 to High(Keys) do
        begin
          if J > 0 then R := R + ',';
          R := R + DbHexStr(Keys[J]);
        end;
      end
      else if F[0] = 'items' then
      begin
        Items := D.ItemsList;
        R := '';
        for J := 0 to High(Items) do
        begin
          if J > 0 then R := R + ',';
          R := R + DbHexStr(Items[J].Key) + '=' + DbShow(Items[J].Value);
        end;
      end
      else if F[0] = 'len' then
        R := IntToStr(D.Count)
      else if F[0] = 'sync' then
      begin
        D.Sync;
        R := 'ok';
      end
      else if F[0] = 'close' then
      begin
        D.Close;
        R := 'ok';
      end
      else
        R := 'ERR unknown op ' + F[0];
    except
      on E: Exception do
        R := 'ERR ' + DbErrName(E) + ': ' + E.Message;
    end;
    if I > 0 then Result := Result + ';';
    Result := Result + R;
  end;
  CloseAll;
end;

procedure DbClean;
begin
  SysUtils.DeleteFile('gdb.dir');
  SysUtils.DeleteFile('gdb.dat');
  SysUtils.DeleteFile('gdb.bak');
end;

procedure TestGoldens;
var
  I: Integer;
  OldDir, Work, Got: string;
begin
  OldDir := GetCurrentDir;
  Work := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'dbm_goldens_' +
    IntToStr(GetProcessID);
  ForceDirectories(Work);
  SetCurrentDir(Work);
  try
    for I := 0 to DbGoldenCount - 1 do
    begin
      DbClean;
      Got := DbRunScript(DbGoldenOps[I]);
      Inc(Total);
      if Got <> DbGoldenExpected[I] then
      begin
        Inc(Bad);
        WriteLn('FAIL: golden ', I, ' ', Copy(DbGoldenOps[I], 1, 300));
        WriteLn('  exp=[', Copy(DbGoldenExpected[I], 1, 600), ']');
        WriteLn('  got=[', Copy(Got, 1, 600), ']');
      end;
    end;
    DbClean;
  finally
    SetCurrentDir(OldDir);
    RemoveDir(Work);
  end;
end;

type
  { the class Cursor of src/shelf_goldens.py: a sorted database }
  TSortedStore = class(TBsdStore)
  private
    FItems: TDbmItemArray;
    FPlace: Integer;
    function At(Place: Integer): TDbmItem;
    function Find(const Key: string): Integer;
  public
    function GetItem(const Key: string): string; override;
    procedure SetItem(const Key, Val: string); override;
    procedure DelItem(const Key: string); override;
    function Contains(const Key: string): Boolean; override;
    function KeysList: TStringArray; override;
    function Count: Integer; override;
    function SetLocation(const Key: string): TDbmItem; override;
    function First: TDbmItem; override;
    function Last: TDbmItem; override;
    function Next: TDbmItem; override;
    function Previous: TDbmItem; override;
  end;

{ the first place whose key is not below Key }
function TSortedStore.Find(const Key: string): Integer;
begin
  Result := 0;
  while (Result < Length(FItems)) and (FItems[Result].Key < Key) do
    Inc(Result);
end;

function TSortedStore.At(Place: Integer): TDbmItem;
begin
  if (Place < 0) or (Place >= Length(FItems)) then
    raise EDbmKeyError.CreateKey('end');
  FPlace := Place;
  Result := FItems[Place];
end;

function TSortedStore.Contains(const Key: string): Boolean;
var
  I: Integer;
begin
  I := Find(Key);
  Result := (I < Length(FItems)) and (FItems[I].Key = Key);
end;

function TSortedStore.GetItem(const Key: string): string;
begin
  if not Contains(Key) then
    raise EDbmKeyError.CreateKey(Key);
  Result := FItems[Find(Key)].Value;
end;

procedure TSortedStore.SetItem(const Key, Val: string);
var
  Item: TDbmItem;
begin
  Item.Key := Key;
  Item.Value := Val;
  if Contains(Key) then
    FItems[Find(Key)] := Item
  else
    Insert(Item, FItems, Find(Key));
end;

procedure TSortedStore.DelItem(const Key: string);
begin
  if not Contains(Key) then
    raise EDbmKeyError.CreateKey(Key);
  Delete(FItems, Find(Key), 1);
end;

function TSortedStore.KeysList: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  for I := 0 to High(FItems) do
    Result[I] := FItems[I].Key;
end;

function TSortedStore.Count: Integer;
begin
  Result := Length(FItems);
end;

function TSortedStore.SetLocation(const Key: string): TDbmItem;
begin
  Result := At(Find(Key));
end;

function TSortedStore.First: TDbmItem;
begin
  Result := At(0);
end;

function TSortedStore.Last: TDbmItem;
begin
  Result := At(High(FItems));
end;

function TSortedStore.Next: TDbmItem;
begin
  Result := At(FPlace + 1);
end;

function TSortedStore.Previous: TDbmItem;
begin
  Result := At(FPlace - 1);
end;

{$I shelf_goldens.inc}

{ src/shelf_goldens.py: scripts over shelves of a dict and of the class
  above }
function ShelfRunScript(const Script: string): string;
var
  Ops, F, Keys: TStringArray;
  Store: TDbmStore;
  Shelf: TShelf;
  Bsd: TBsdDbShelf;
  V: TPickleValue;
  All: TShelfItemArray;
  I, J: Integer;
  R: string;

  function Shown(const Value: TPickleValue): string;
  begin
    Result := DbHexStr(DbBytesStr(Pickle.PickleDumps(Value, 2)));
  end;

  function ShownItem(const Item: TShelfItem): string;
  begin
    Result := DbHexStr(Item.Key) + '=' + Shown(Item.Value);
  end;

  function ValueOf(N: Integer): TPickleValue;
  begin
    Result := Pickle.PickleInt(StrToInt64(F[N]));
  end;

begin
  Result := '';
  Shelf := nil;
  Bsd := nil;
  Store := nil;
  Ops := DbSplit(Script, ';');
  for I := 0 to High(Ops) do
  begin
    F := DbSplit(Ops[I], ' ');
    R := 'ok';
    try
      case F[0] of
        'mem':
          begin
            Store := TMemoryStore.Create;
            Shelf := TShelf.Create(Store, StrToInt(F[1]), F[2] = '1', F[3]);
          end;
        'bsd':
          begin
            Store := TSortedStore.Create;
            Bsd := TBsdDbShelf.Create(TSortedStore(Store), StrToInt(F[1]),
              F[2] = '1', F[3]);
            Shelf := Bsd;
          end;
        'set': Shelf.SetItem(DbUnhex(F[1]), ValueOf(2));
        'get': R := Shown(Shelf.GetItem(DbUnhex(F[1])));
        'getor':
          begin
            Shelf.GetOr(DbUnhex(F[1]), ValueOf(2), V);
            R := Shown(V);
          end;
        'del': Shelf.DelItem(DbUnhex(F[1]));
        'has': R := BoolToStr(Shelf.Contains(DbUnhex(F[1])), 'True', 'False');
        'pop': R := Shown(Shelf.Pop(DbUnhex(F[1])));
        'popor': R := Shown(Shelf.Pop(DbUnhex(F[1]), ValueOf(2)));
        'popitem': R := ShownItem(Shelf.PopItem);
        'clear': Shelf.Clear;
        'default': R := Shown(Shelf.SetDefault(DbUnhex(F[1]), ValueOf(2)));
        'update':
          begin
            All := nil;
            SetLength(All, 2);
            for J := 0 to 1 do
            begin
              All[J].Key := DbUnhex(F[1 + 2 * J]);
              All[J].Value := ValueOf(2 + 2 * J);
            end;
            Shelf.Update(All);
          end;
        'items':
          begin
            R := '';
            All := Shelf.Items;
            for J := 0 to High(All) do
              R := R + ShownItem(All[J]) + ',';
          end;
        'keys':
          begin
            R := '';
            Keys := Shelf.KeysList;
            for J := 0 to High(Keys) do
              R := R + DbHexStr(Keys[J]) + ',';
          end;
        'len': R := IntToStr(Shelf.Count);
        'sync': Shelf.Sync;
        'close':
          begin
            Shelf.Close;
            Store := nil;
          end;
        'raw':
          begin
            R := '';
            if Store <> nil then
            begin
              Keys := Store.KeysList;
              for J := 0 to High(Keys) do
                R := R + DbHexStr(Keys[J]) + '=' +
                  DbHexStr(Store.GetItem(Keys[J])) + ',';
            end;
          end;
        'location': R := ShownItem(Bsd.SetLocation(DbUnhex(F[1])));
        'first': R := ShownItem(Bsd.First);
        'last': R := ShownItem(Bsd.Last);
        'next': R := ShownItem(Bsd.Next);
        'previous': R := ShownItem(Bsd.Previous);
      end;
    except
      on E: EPyError do
        R := 'ERR ' + E.PyName + ': ' + E.Message;
      on E: ECodecsUnicodeEncodeError do
        R := 'ERR UnicodeEncodeError: ' + E.Message;
      on E: Exception do
        R := 'ERR ' + DbErrName(E) + ': ' + E.Message;
    end;
    Result := Result + R + ';';
  end;
  Shelf.Free;
end;

procedure TestShelves;
var
  I: Integer;
  Got: string;
begin
  for I := 0 to High(SHELF_GOLDENS) do
  begin
    Got := ShelfRunScript(SHELF_GOLDENS[I, 0]);
    Inc(Total);
    if Got <> SHELF_GOLDENS[I, 1] then
    begin
      Inc(Bad);
      WriteLn('FAIL: shelf ', I, ' ', SHELF_GOLDENS[I, 0]);
      WriteLn('  exp=[', SHELF_GOLDENS[I, 1], ']');
      WriteLn('  got=[', Got, ']');
    end;
  end;
end;

begin
  Total := 0; Bad := 0; CaseNo := 0;
  Chunk0;
  Chunk1;
  Chunk2;
  Chunk3;
  Chunk4;
  Chunk5;
  CleanFiles;
  TestGoldens;
  TestShelves;
  WriteLn('passed: ', Total - Bad, ' failed: ', Bad);
  if Bad > 0 then Halt(1);
end.
