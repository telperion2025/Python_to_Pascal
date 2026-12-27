unit DbmGnu;

{ DbmGnu - dbm.gnu: Free Pascal translation of CPython 3.12
  Modules/_gdbmmodule.c over the library libgdbm of the system.

  A program that has this unit in its uses clause and finds the library has
  the module, as one that could import dbm.gnu: Dbm.DbmOpen then opens the
  databases of this kind, and makes new ones of it. GnuAvailable tells
  whether the library is there; without it GnuOpen raises EDbmImportError.

  Adaptations:
  - Keys and values are strings of bytes. The None of FirstKey, NextKey and
    Get is the result False.
  - bool(db) is AsBoolean.
  - GnuVersion is that of the library in use, where Python's _GDBM_VERSION
    is that of the header it was compiled with.
  - There is no library for Windows that Python uses, so the unit has none
    there either.

  PSF-2.0; see NOTICE.md and LICENSE-PSF.txt. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Dbm, DbmLib;

const
  { the characters that a flag may have }
  GNU_OPEN_FLAGS = 'rwcnfsu';

type
  EDbmGnuError = class(EDbmLibError);

  TGnuDbm = class(TDbmStore)
  private
    FHandle: Pointer;
    { -1: to be counted again }
    FSize: Int64;
    procedure CheckOpen;
  public
    { AFlags: those of the library, see GnuOpen for the ones of Python }
    constructor Create(const Filename: string; AFlags, Mode: Integer);
    destructor Destroy; override;
    procedure Close; override;
    procedure Sync; override;
    function GetItem(const Key: string): string; override;
    procedure SetItem(const Key, Val: string); override;
    procedure DelItem(const Key: string); override;
    function Contains(const Key: string): Boolean; override;
    function KeysList: TStringArray; override;
    function Count: Integer; override;
    function Get(const Key: string; out Value: string): Boolean;
    function SetDefault(const Key, Default: string): string;
    { all keys in the order of the library; False after the last one }
    function FirstKey(out Key: string): Boolean;
    function NextKey(const Key: string; out Next: string): Boolean;
    { makes the file as small as what is in it }
    procedure Reorganize;
    function AsBoolean: Boolean;
  end;

function GnuAvailable: Boolean;
{ dbm.gnu.open. The flag is 'r', 'w', 'c' or 'n', then any of 'f' (fast),
  's' (synchronized) and 'u' (no lock) }
function GnuOpen(const Filename: string; const Flag: string = 'r';
  Mode: Integer = &666): TGnuDbm;
{ the three numbers of the library's version, 0 without the library }
procedure GnuVersion(out Major, Minor, Patch: Integer);

implementation

uses
  dynlibs, StringX;

const
  GDBM_READER = 0;
  GDBM_WRITER = 1;
  GDBM_WRCREAT = 2;
  GDBM_NEWDB = 3;
  GDBM_FAST = $10;
  GDBM_SYNC = $20;
  GDBM_NOLOCK = $40;
  GDBM_REPLACE = 1;
  GDBM_ITEM_NOT_FOUND = 15;
  CLOSED_MSG = 'GDBM object has already been closed';

type
  TGdbmOpen = function(Name: PAnsiChar; BlockSize, Flags, Mode: LongInt;
    Fatal: Pointer): Pointer; cdecl;
  TGdbmClose = function(Dbf: Pointer): LongInt; cdecl;
  TGdbmStore = function(Dbf: Pointer; Key, Content: TDatum;
    Flag: LongInt): LongInt; cdecl;
  TGdbmFetch = function(Dbf: Pointer; Key: TDatum): TDatum; cdecl;
  TGdbmFirstKey = function(Dbf: Pointer): TDatum; cdecl;
  TGdbmKeyAction = function(Dbf: Pointer; Key: TDatum): LongInt; cdecl;
  TGdbmAction = function(Dbf: Pointer): LongInt; cdecl;
  TGdbmCount = function(Dbf: Pointer; out ACount: QWord): LongInt; cdecl;
  TGdbmStrError = function(Code: LongInt): PAnsiChar; cdecl;
  TGdbmErrno = function: PLongInt; cdecl;

var
  LibHandle: TLibHandle = NilHandle;
  g_open: TGdbmOpen;
  g_close: TGdbmClose;
  g_store: TGdbmStore;
  g_fetch, g_nextkey: TGdbmFetch;
  g_firstkey: TGdbmFirstKey;
  g_delete, g_exists: TGdbmKeyAction;
  g_reorganize, g_sync: TGdbmAction;
  { since version 1.11 }
  g_count: TGdbmCount;
  g_strerror: TGdbmStrError;
  { a function since version 1.13, a variable before }
  g_errno_location: TGdbmErrno;
  g_errno_var: PLongInt;
  g_version: PLongInt;

function LoadAll: Boolean;

  function Get(out Target; const Name: string): Boolean;
  begin
    Pointer(Target) := dynlibs.GetProcAddress(LibHandle, Name);
    Result := Pointer(Target) <> nil;
  end;

begin
  Result := Get(g_open, 'gdbm_open') and Get(g_close, 'gdbm_close') and
    Get(g_store, 'gdbm_store') and Get(g_fetch, 'gdbm_fetch') and
    Get(g_nextkey, 'gdbm_nextkey') and Get(g_firstkey, 'gdbm_firstkey') and
    Get(g_delete, 'gdbm_delete') and Get(g_exists, 'gdbm_exists') and
    Get(g_reorganize, 'gdbm_reorganize') and Get(g_sync, 'gdbm_sync') and
    Get(g_strerror, 'gdbm_strerror') and
    (Get(g_errno_location, 'gdbm_errno_location') or
     Get(g_errno_var, 'gdbm_errno'));
  if not Get(g_count, 'gdbm_count') then
    g_count := nil;
  if not Get(g_version, 'gdbm_version_number') then
    g_version := nil;
end;

function GnuAvailable: Boolean;
begin
  Result := LibHandle <> NilHandle;
end;

procedure GnuVersion(out Major, Minor, Patch: Integer);
begin
  Major := 0;
  Minor := 0;
  Patch := 0;
  if g_version = nil then
    Exit;
  Major := g_version[0];
  Minor := g_version[1];
  Patch := g_version[2];
end;

function LibErrno: Integer;
begin
  if g_errno_location <> nil then
    Result := g_errno_location()^
  else
    Result := g_errno_var^;
end;

{ set_gdbm_error }
function GdbmError(const Generic: string): EDbmGnuError;
var
  P: PAnsiChar;
begin
  P := g_strerror(LibErrno);
  if P <> nil then
    Result := EDbmGnuError.Create(string(P))
  else
    Result := EDbmGnuError.Create(Generic);
end;

{ the error of the system if there is one, or else that of the library }
function AnyError(const Generic: string): EDbmGnuError;
var
  Code: Integer;
begin
  Code := DbmLib.GetErrno;
  if Code <> 0 then
    Result := EDbmGnuError.CreateErrno(Code)
  else
    Result := GdbmError(Generic);
end;

constructor TGnuDbm.Create(const Filename: string; AFlags, Mode: Integer);
var
  Code: Integer;
begin
  inherited Create;
  FSize := -1;
  DbmLib.ClearErrno;
  FHandle := g_open(PAnsiChar(Filename), 0, AFlags, Mode, nil);
  if FHandle <> nil then
    Exit;
  Code := DbmLib.GetErrno;
  { DOWNPORT: raise -> error code }
  if Code <> 0 then
    raise EDbmGnuError.CreateErrno(Code, Filename);
  raise GdbmError('gdbm_open() error');
end;

destructor TGnuDbm.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TGnuDbm.Close;
begin
  if FHandle <> nil then
    g_close(FHandle);
  FHandle := nil;
end;

procedure TGnuDbm.CheckOpen;
begin
  { DOWNPORT: raise -> error code }
  if FHandle = nil then
    raise EDbmGnuError.Create(CLOSED_MSG);
end;

procedure TGnuDbm.Sync;
begin
  CheckOpen;
  g_sync(FHandle);
end;

function TGnuDbm.Count: Integer;
var
  N: QWord;
  Key, Next: TDatum;
begin
  CheckOpen;
  if FSize >= 0 then
    Exit(Integer(FSize));
  if g_count <> nil then
  begin
    DbmLib.ClearErrno;
    { DOWNPORT: raise -> error code }
    if g_count(FHandle, N) = -1 then
      raise AnyError('gdbm_count() error');
    FSize := Int64(N);
  end
  else
  begin
    FSize := 0;
    Key := g_firstkey(FHandle);
    while Key.Data <> nil do
    begin
      Inc(FSize);
      Next := g_nextkey(FHandle, Key);
      DbmLib.FreeDatum(Key);
      Key := Next;
    end;
  end;
  Result := Integer(FSize);
end;

function TGnuDbm.AsBoolean: Boolean;
var
  Key: TDatum;
begin
  CheckOpen;
  if FSize >= 0 then
    Exit(FSize > 0);
  Key := g_firstkey(FHandle);
  Result := Key.Data <> nil;
  if Result then
    DbmLib.FreeDatum(Key)
  else
    FSize := 0;
end;

function TGnuDbm.Get(const Key: string; out Value: string): Boolean;
var
  D: TDatum;
begin
  CheckOpen;
  D := g_fetch(FHandle, DbmLib.DatumOf(Key));
  Result := D.Data <> nil;
  if Result then
  begin
    Value := DbmLib.DatumText(D);
    DbmLib.FreeDatum(D);
  end
  else
    Value := '';
end;

function TGnuDbm.GetItem(const Key: string): string;
begin
  { DOWNPORT: raise -> error code }
  if not Get(Key, Result) then
    raise EDbmKeyError.CreateKey(Key);
end;

procedure TGnuDbm.SetItem(const Key, Val: string);
begin
  CheckOpen;
  FSize := -1;
  DbmLib.ClearErrno;
  { DOWNPORT: raise -> error code }
  if g_store(FHandle, DbmLib.DatumOf(Key), DbmLib.DatumOf(Val),
    GDBM_REPLACE) < 0 then
    raise AnyError('gdbm_store() error');
end;

procedure TGnuDbm.DelItem(const Key: string);
begin
  CheckOpen;
  FSize := -1;
  if g_delete(FHandle, DbmLib.DatumOf(Key)) >= 0 then
    Exit;
  { DOWNPORT: raise -> error code }
  if LibErrno = GDBM_ITEM_NOT_FOUND then
    raise EDbmKeyError.CreateKey(Key);
  raise GdbmError('gdbm_delete() error');
end;

function TGnuDbm.SetDefault(const Key, Default: string): string;
begin
  if Get(Key, Result) then
    Exit;
  SetItem(Key, Default);
  Result := GetItem(Key);
end;

function TGnuDbm.Contains(const Key: string): Boolean;
begin
  CheckOpen;
  Result := g_exists(FHandle, DbmLib.DatumOf(Key)) <> 0;
end;

function TGnuDbm.KeysList: TStringArray;
var
  Key, Next: TDatum;
  N: Integer;
begin
  CheckOpen;
  Result := nil;
  N := 0;
  Key := g_firstkey(FHandle);
  while Key.Data <> nil do
  begin
    if N = System.Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N] := DbmLib.DatumText(Key);
    Inc(N);
    Next := g_nextkey(FHandle, Key);
    DbmLib.FreeDatum(Key);
    Key := Next;
  end;
  SetLength(Result, N);
end;

function TGnuDbm.FirstKey(out Key: string): Boolean;
var
  D: TDatum;
begin
  CheckOpen;
  Key := '';
  D := g_firstkey(FHandle);
  Result := D.Data <> nil;
  if Result then
  begin
    Key := DbmLib.DatumText(D);
    DbmLib.FreeDatum(D);
  end;
end;

function TGnuDbm.NextKey(const Key: string; out Next: string): Boolean;
var
  D: TDatum;
  Wanted: string;
begin
  CheckOpen;
  { Next may be the same variable as Key }
  Wanted := Key;
  Next := '';
  D := g_nextkey(FHandle, DbmLib.DatumOf(Wanted));
  Result := D.Data <> nil;
  if Result then
  begin
    Next := DbmLib.DatumText(D);
    DbmLib.FreeDatum(D);
  end;
end;

procedure TGnuDbm.Reorganize;
begin
  CheckOpen;
  DbmLib.ClearErrno;
  { DOWNPORT: raise -> error code }
  if g_reorganize(FHandle) < 0 then
    raise AnyError('gdbm_reorganize() error');
end;

function GnuOpen(const Filename: string; const Flag: string;
  Mode: Integer): TGnuDbm;
var
  Flags, I: Integer;
begin
  { DOWNPORT: raise -> error code }
  if not GnuAvailable then
    raise EDbmImportError.Create('No module named ''_gdbm''');
  case Copy(Flag, 1, 1) of
    'r': Flags := GDBM_READER;
    'w': Flags := GDBM_WRITER;
    'c': Flags := GDBM_WRCREAT;
    'n': Flags := GDBM_NEWDB;
  else
    raise EDbmGnuError.Create(
      'First flag must be one of ''r'', ''w'', ''c'' or ''n''');
  end;
  for I := 2 to System.Length(Flag) do
    case Flag[I] of
      'f': Flags := Flags or GDBM_FAST;
      's': Flags := Flags or GDBM_SYNC;
      'u': Flags := Flags or GDBM_NOLOCK;
    else
      raise EDbmGnuError.CreateFmt('Flag ''%s'' is not supported.',
        [Flag[I]]);
    end;
  if Pos(#0, Filename) > 0 then
    raise EDbmValueError.Create('embedded null character');
  Result := TGnuDbm.Create(Filename, Flags, Mode);
end;

function OpenStore(const Filename, Flag: string; Mode: Integer): TDbmStore;
begin
  Result := GnuOpen(Filename, Flag, Mode);
end;

initialization
  {$IFDEF UNIX}
  LibHandle := DbmLib.LoadFirst([{$IFDEF DARWIN}
    'libgdbm.6.dylib', 'libgdbm.dylib',
    '/opt/homebrew/lib/libgdbm.dylib', '/usr/local/lib/libgdbm.dylib'
    {$ELSE}
    'libgdbm.so.6', 'libgdbm.so.5', 'libgdbm.so.4', 'libgdbm.so'
    {$ENDIF}], 'gdbm_open');
  if (LibHandle <> NilHandle) and not LoadAll then
  begin
    dynlibs.UnloadLibrary(LibHandle);
    LibHandle := NilHandle;
  end;
  {$ENDIF}
  if GnuAvailable then
    Dbm.DbmRegisterModule('dbm.gnu', @OpenStore);
end.
