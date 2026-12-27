program test_DbmLibs;

{ Test of DbmGnu, DbmNdbm and Dbm.DbmOpen over all three modules: 198 scripts
  recorded from CPython 3.12 (src/dbm_libs_goldens.py). Cases that need a
  library the machine lacks are left out, and the program says so. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, md5, StringX, Json, BigNum, Pickle, Dbm, DbmLib, DbmGnu,
  DbmNdbm;

{$I dbm_libs_goldens.inc}

var
  Passed, Failed, Skipped: Integer;
  DB: TDbmStore = nil;

procedure Check(const Name, Got, Want: string);
begin
  if Got = Want then
  begin
    Inc(Passed);
    Exit;
  end;
  Inc(Failed);
  WriteLn('FAIL ', Name);
  WriteLn('  got  ', Got);
  WriteLn('  want ', Want);
end;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

function UnHex(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to System.Length(S) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

{ a value of a script: HEX or HEX*COUNT }
function ValueOf(const S: string): string;
var
  P, I: Integer;
  Part: string;
begin
  P := Pos('*', S);
  if P = 0 then
    Exit(UnHex(S));
  Part := UnHex(Copy(S, 1, P - 1));
  Result := '';
  for I := 1 to StrToInt(Copy(S, P + 1, MaxInt)) do
    Result := Result + Part;
end;

function Show(const S: string): string;
begin
  if System.Length(S) <= 64 then
    Exit('x' + Hex(S));
  Result := Format('L%d:%s', [System.Length(S), MD5Print(MD5String(S))]);
end;

function BoolText(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function ModuleName(Store: TDbmStore): string;
begin
  if Store is TGnuDbm then
    Result := '_gdbm'
  else if Store is TNdbmDbm then
    Result := '_dbm'
  else
    Result := 'dbm.dumb';
end;

function OpenAs(const Module, FileName, Flag: string): TDbmStore;
begin
  case Module of
    'gnu': Result := DbmGnu.GnuOpen(FileName, Flag);
    'ndbm': Result := DbmNdbm.NdbmOpen(FileName, Flag);
    'dumb': Result := Dbm.DumbOpen(FileName, Flag);
  else
    Result := Dbm.DbmOpen(FileName, Flag);
  end;
end;

function FilesHere: string;
var
  Rec: TSearchRec;
  List: TStringList;
begin
  List := TStringList.Create;
  try
    if FindFirst('*', faAnyFile, Rec) = 0 then
      repeat
        if (Rec.Name <> '.') and (Rec.Name <> '..') then
          List.Add(Rec.Name);
      until FindNext(Rec) <> 0;
    FindClose(Rec);
    List.Sort;
    List.StrictDelimiter := True;
    List.Delimiter := ',';
    Result := List.DelimitedText;
  finally
    List.Free;
  end;
end;

procedure WriteJunk(const Name, Data: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate or fmShareDenyNone);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], System.Length(Data));
  finally
    F.Free;
  end;
end;

function ShelfStep(const Flag: string): string;
var
  Shelf: TShelf;
  N: Int64;
begin
  Shelf := Dbm.ShelfOpen('gdb', Flag);
  try
    N := 0;
    if Shelf.Contains('n') then
      N := BigNum.BigToInt64(Shelf.GetItem('n').IntValue);
    Shelf.SetItem('n', Pickle.PickleInt(N + 1));
    Result := Format('%d %d', [N + 1, Shelf.Count]);
  finally
    Shelf.Free;
  end;
end;

function KeysText: string;
var
  Key: string;
begin
  Result := '';
  for Key in DB.KeysList do
  begin
    if Result <> '' then
      Result := Result + ',';
    Result := Result + Show(Key);
  end;
end;

function RunOp(const Op: string): string;
var
  F: TStringArray;
  A, B, Value: string;
  Known, Found: Boolean;
begin
  F := Op.Split([' ']);
  A := '';
  B := '';
  if High(F) >= 1 then
    A := F[1];
  if High(F) >= 2 then
    B := F[2];
  Result := 'ok';
  case F[0] of
    'open':
      begin
        FreeAndNil(DB);
        DB := OpenAs(A, 'gdb', B);
        Exit(ModuleName(DB));
      end;
    'missing':
      begin
        OpenAs(A, 'no/such/gdb', B).Free;
        Exit;
      end;
    'junk':
      begin
        WriteJunk('gdb' + A, UnHex(B));
        Exit;
      end;
    'second':
      begin
        OpenAs(A, 'gdb', B).Free;
        Exit;
      end;
    'which':
      begin
        Result := Dbm.DbmWhichDb('gdb', Known);
        if not Known then
          Result := 'None';
        Exit;
      end;
    'files': Exit(FilesHere);
    'shelf': Exit(ShelfStep(A));
  end;
  if DB = nil then
    Exit('noopen');
  Value := '';
  case F[0] of
    'set': DB.SetItem(UnHex(A), ValueOf(B));
    'get': Result := Show(DB.GetItem(UnHex(A)));
    'getor':
      begin
        if DB is TGnuDbm then
          Found := TGnuDbm(DB).Get(UnHex(A), Value)
        else
          Found := (DB as TNdbmDbm).Get(UnHex(A), Value);
        if Found then
          Result := Show(Value)
        else
          Result := 'None';
      end;
    'del': DB.DelItem(UnHex(A));
    'default':
      if DB is TGnuDbm then
        Result := Show(TGnuDbm(DB).SetDefault(UnHex(A), ValueOf(B)))
      else
        Result := Show((DB as TNdbmDbm).SetDefault(UnHex(A), ValueOf(B)));
    'has': Result := BoolText(DB.Contains(UnHex(A)));
    'keys': Result := KeysText;
    'len': Result := IntToStr(DB.Count);
    'bool':
      if DB is TGnuDbm then
        Result := BoolText(TGnuDbm(DB).AsBoolean)
      else
        Result := BoolText((DB as TNdbmDbm).AsBoolean);
    'sync': DB.Sync;
    'reorganize': (DB as TGnuDbm).Reorganize;
    'first', 'next':
      begin
        if F[0] = 'first' then
          Found := (DB as TGnuDbm).FirstKey(Value)
        else
          Found := (DB as TGnuDbm).NextKey(UnHex(A), Value);
        if Found then
          Result := Show(Value)
        else
          Result := 'None';
      end;
    'close': DB.Close;
  else
    Result := 'unknown op ' + Op;
  end;
end;

function ErrorText(E: Exception): string;
var
  Errno: Integer;
begin
  if E is EDbmKeyError then
    Exit('KeyError ' + Show(EDbmKeyError(E).Key));
  Errno := 0;
  if E is EDbmLibError then
    Errno := EDbmLibError(E).Errno;
  if E is EDbmGnuError then
    Result := '_gdbm.error'
  else if E is EDbmNdbmError then
    Result := '_dbm.error'
  else if E is EDbmError then
    Result := 'dbm.error'
  else
    Result := E.ClassName;
  Result := Format('%s %d: %s', [Result, Errno, E.Message]);
end;

procedure RemoveFiles;
var
  Name: string;
begin
  for Name in FilesHere.Split([',']) do
    if Name <> '' then
      SysUtils.DeleteFile(Name);
end;

{ libgdbm takes the bytes of a key as the type char of C when it chooses a
  place for it. On ARM that type has no sign, so keys with bytes from 128 on
  come in another order there than on the machine of the recording. The keys
  must still be the same, and firstkey and nextkey must go through them in
  the order of keys. }
function OtherOrder(const Script, Op, Got, Want: string): Boolean;
{$IF defined(CPUAARCH64) or defined(CPUARM)}
var
  A, B: TStringList;
  Keys: TStringArray;
  I, Place: Integer;
{$ENDIF}
begin
  Result := False;
  {$IF defined(CPUAARCH64) or defined(CPUARM)}
  if not (DB is TGnuDbm) or ((Pos(' ff00', Script) = 0) and
    (Pos(' 636166c3a9', Script) = 0)) then
    Exit;
  if Op = 'keys' then
  begin
    A := TStringList.Create;
    B := TStringList.Create;
    try
      A.CommaText := Got;
      B.CommaText := Want;
      A.Sort;
      B.Sort;
      Result := A.Text = B.Text;
    finally
      A.Free;
      B.Free;
    end;
    Exit;
  end;
  if ((Op <> 'first') and (Pos('next ', Op) <> 1)) or ((Want <> 'None') and
    (Want[1] <> 'x') and (Want[1] <> 'L')) then
    Exit;
  Keys := KeysText.Split([',']);
  Place := 0;
  if Op <> 'first' then
  begin
    Place := -1;
    for I := 0 to High(Keys) do
      if Keys[I] = Show(UnHex(Copy(Op, 6, MaxInt))) then
        Place := I + 1;
    if Place < 0 then
      Exit;
  end;
  if Place > High(Keys) then
    Result := Got = 'None'
  else
    Result := Got = Keys[Place];
  {$ENDIF}
end;

procedure RunCases;
var
  I, J: Integer;
  Ops, Want: TStringArray;
  Got, Script: string;
begin
  for I := 0 to High(LIB_CASES) do
  begin
    Script := LIB_CASES[I, 0];
    { "any" takes GNU dbm for a new database }
    if ((not DbmGnu.GnuAvailable) and ((Pos('gnu', Script) > 0) or
      (Pos('any', Script) > 0) or (Pos('shelf', Script) > 0))) or
      ((DbmNdbm.NdbmLibrary <> 'Berkeley DB') and
      ((Pos('ndbm', Script) > 0) or (Pos('.db', Script) > 0))) then
    begin
      Inc(Skipped);
      Continue;
    end;
    Ops := Script.Split([';']);
    Want := LIB_CASES[I, 1].Split(['|']);
    Check(Format('case %d steps', [I]), IntToStr(High(Ops)),
      IntToStr(High(Want)));
    for J := 0 to High(Ops) do
    begin
      try
        Got := RunOp(Ops[J]);
      except
        on E: Exception do
          Got := ErrorText(E);
      end;
      if (Got <> Want[J]) and OtherOrder(Script, Ops[J], Got, Want[J]) then
        Got := Want[J];
      Check(Format('case %d step %d (%s)', [I, J, Ops[J]]), Got, Want[J]);
    end;
    FreeAndNil(DB);
    RemoveFiles;
  end;
end;

procedure TestMissing;
var
  Major, Minor, Patch: Integer;
  Text: string;
begin
  DbmGnu.GnuVersion(Major, Minor, Patch);
  Check('version', BoolText(Major > 0), BoolText(DbmGnu.GnuAvailable));
  Check('library', BoolText(DbmNdbm.NdbmLibrary <> ''),
    BoolText(DbmNdbm.NdbmAvailable));
  Text := '';
  if not DbmGnu.GnuAvailable then
  begin
    try
      DbmGnu.GnuOpen('gdb').Free;
    except
      on E: EDbmImportError do
        Text := E.Message;
    end;
    Check('no gnu', Text, 'No module named ''_gdbm''');
  end;
  Text := '';
  if not DbmNdbm.NdbmAvailable then
  begin
    try
      DbmNdbm.NdbmOpen('gdb').Free;
    except
      on E: EDbmImportError do
        Text := E.Message;
    end;
    Check('no ndbm', Text, 'No module named ''_dbm''');
  end;
  Text := '';
  try
    Dbm.DbmRegisterModule('dbm.other', nil);
  except
    on E: EDbmValueError do
      Text := E.Message;
  end;
  Check('unknown module', Text, 'unknown module dbm.other');
end;

var
  Home, Folder: string;
begin
  Home := GetCurrentDir;
  Folder := GetTempDir + 'dbmlibs_' + IntToStr(GetProcessID);
  CreateDir(Folder);
  SetCurrentDir(Folder);
  try
    TestMissing;
    RunCases;
    RemoveFiles;
  finally
    SetCurrentDir(Home);
    RemoveDir(Folder);
  end;
  if Skipped > 0 then
    WriteLn(Skipped, ' cases left out: the machine lacks libgdbm or libdb');
  WriteLn('passed: ', Passed, ' failed: ', Failed);
  if Failed > 0 then
    Halt(1);
end.
