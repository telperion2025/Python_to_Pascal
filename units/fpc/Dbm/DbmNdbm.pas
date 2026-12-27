unit DbmNdbm;

{ DbmNdbm - dbm.ndbm: Free Pascal translation of CPython 3.12
  Modules/_dbmmodule.c over the routines dbm_open, dbm_fetch and so on.

  Which library has them is decided when Python is compiled, and the files
  of the libraries differ. NdbmLibrary names the one in use, as the constant
  dbm.ndbm.library: on Linux 'Berkeley DB' (libdb, the choice of Debian and
  Ubuntu, one file NAME.db) if there is one, or else 'GNU gdbm' (NAME.pag
  and NAME.dir); on macOS and the BSDs 'ndbm' of the system (NAME.db).

  A program that has this unit in its uses clause and finds a library has
  the module, as one that could import dbm.ndbm: Dbm.DbmOpen then opens the
  databases of this kind. Without a library NdbmOpen raises EDbmImportError.

  Adaptations:
  - Keys and values are strings of bytes. The None of Get is the result
    False.
  - bool(db) is AsBoolean.
  - There is no library for Windows, as in Python.

  PSF-2.0; see NOTICE.md and LICENSE-PSF.txt. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Dbm, DbmLib;

type
  EDbmNdbmError = class(EDbmLibError);

  TNdbmDbm = class(TDbmStore)
  private
    FHandle: Pointer;
    FFlags: Integer;
    { -1: to be counted again }
    FSize: Integer;
    procedure CheckOpen;
    procedure CheckError;
  public
    { AFlags: O_RDONLY and its kin, see NdbmOpen for the ones of Python }
    constructor Create(const Filename: string; AFlags, Mode: Integer);
    destructor Destroy; override;
    procedure Close; override;
    function GetItem(const Key: string): string; override;
    procedure SetItem(const Key, Val: string); override;
    procedure DelItem(const Key: string); override;
    function Contains(const Key: string): Boolean; override;
    function KeysList: TStringArray; override;
    function Count: Integer; override;
    function Get(const Key: string; out Value: string): Boolean;
    function SetDefault(const Key: string; const Default: string = ''): string;
    function AsBoolean: Boolean;
  end;

function NdbmAvailable: Boolean;
{ the constant library, '' without one }
function NdbmLibrary: string;
{ dbm.ndbm.open. The flag is 'r', 'w', 'c' or 'n' }
function NdbmOpen(const Filename: string; const Flag: string = 'r';
  Mode: Integer = &666): TNdbmDbm;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF} dynlibs, StringX;

const
  DBM_INSERT = 0;
  DBM_REPLACE = 1;
  CLOSED_MSG = 'DBM object has already been closed';
  {$IFNDEF UNIX}
  O_RDONLY = 0;
  O_RDWR = 2;
  O_CREAT = &100;
  O_TRUNC = &1000;
  {$ENDIF}

type
  TNdbmOpen = function(Name: PAnsiChar; Flags, Mode: LongInt): Pointer; cdecl;
  TNdbmClose = procedure(D: Pointer); cdecl;
  TNdbmFetch = function(D: Pointer; Key: TDatum): TDatum; cdecl;
  TNdbmKey = function(D: Pointer): TDatum; cdecl;
  TNdbmDelete = function(D: Pointer; Key: TDatum): LongInt; cdecl;
  TNdbmStore = function(D: Pointer; Key, Content: TDatum;
    Flag: LongInt): LongInt; cdecl;
  TNdbmState = function(D: Pointer): LongInt; cdecl;

var
  LibHandle: TLibHandle = NilHandle;
  LibName: string = '';
  n_open: TNdbmOpen;
  n_close: TNdbmClose;
  n_fetch: TNdbmFetch;
  n_firstkey, n_nextkey: TNdbmKey;
  n_delete: TNdbmDelete;
  n_store: TNdbmStore;
  n_error, n_clearerr: TNdbmState;

function LoadAll(const Prefix: string): Boolean;

  function Get(out Target; const Name: string): Boolean;
  begin
    Pointer(Target) := dynlibs.GetProcAddress(LibHandle, Prefix + Name);
    Result := Pointer(Target) <> nil;
  end;

begin
  Result := Get(n_open, 'open') and Get(n_close, 'close') and
    Get(n_fetch, 'fetch') and Get(n_firstkey, 'firstkey') and
    Get(n_nextkey, 'nextkey') and Get(n_delete, 'delete') and
    Get(n_store, 'store') and Get(n_error, 'error') and
    Get(n_clearerr, 'clearerr');
end;

{$IFDEF UNIX}
{ takes the first of Names if it has all routines }
function Choose(const Names: array of string;
  const Prefix, Name: string): Boolean;
begin
  LibHandle := DbmLib.LoadFirst(Names, Prefix + 'open');
  Result := (LibHandle <> NilHandle) and LoadAll(Prefix);
  if Result then
    LibName := Name
  else if LibHandle <> NilHandle then
  begin
    dynlibs.UnloadLibrary(LibHandle);
    LibHandle := NilHandle;
  end;
end;
{$ENDIF}

function NdbmAvailable: Boolean;
begin
  Result := LibHandle <> NilHandle;
end;

function NdbmLibrary: string;
begin
  Result := LibName;
end;

constructor TNdbmDbm.Create(const Filename: string; AFlags, Mode: Integer);
begin
  inherited Create;
  FSize := -1;
  FFlags := AFlags;
  FHandle := n_open(PAnsiChar(Filename), AFlags, Mode);
  { DOWNPORT: raise -> error code }
  if FHandle = nil then
    raise EDbmNdbmError.CreateErrno(DbmLib.GetErrno, Filename);
end;

destructor TNdbmDbm.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TNdbmDbm.Close;
begin
  if FHandle <> nil then
    n_close(FHandle);
  FHandle := nil;
end;

procedure TNdbmDbm.CheckOpen;
begin
  { DOWNPORT: raise -> error code }
  if FHandle = nil then
    raise EDbmNdbmError.Create(CLOSED_MSG);
end;

procedure TNdbmDbm.CheckError;
begin
  if n_error(FHandle) = 0 then
    Exit;
  n_clearerr(FHandle);
  { DOWNPORT: raise -> error code }
  raise EDbmNdbmError.Create('');
end;

function TNdbmDbm.Count: Integer;
var
  Key: TDatum;
begin
  CheckOpen;
  if FSize < 0 then
  begin
    FSize := 0;
    Key := n_firstkey(FHandle);
    while Key.Data <> nil do
    begin
      Inc(FSize);
      Key := n_nextkey(FHandle);
    end;
  end;
  Result := FSize;
end;

function TNdbmDbm.AsBoolean: Boolean;
var
  Key: TDatum;
begin
  CheckOpen;
  if FSize >= 0 then
    Exit(FSize > 0);
  Key := n_firstkey(FHandle);
  Result := Key.Data <> nil;
  if not Result then
    FSize := 0;
end;

function TNdbmDbm.Get(const Key: string; out Value: string): Boolean;
var
  D: TDatum;
begin
  CheckOpen;
  D := n_fetch(FHandle, DbmLib.DatumOf(Key));
  Result := D.Data <> nil;
  if Result then
    { a copy: the memory belongs to the library }
    Value := DbmLib.DatumText(D)
  else
    Value := '';
end;

function TNdbmDbm.GetItem(const Key: string): string;
begin
  { DOWNPORT: raise -> error code }
  if not Get(Key, Result) then
    raise EDbmKeyError.CreateKey(Key);
  CheckError;
end;

procedure TNdbmDbm.SetItem(const Key, Val: string);
begin
  CheckOpen;
  FSize := -1;
  if n_store(FHandle, DbmLib.DatumOf(Key), DbmLib.DatumOf(Val),
    DBM_REPLACE) < 0 then
  begin
    n_clearerr(FHandle);
    { DOWNPORT: raise -> error code }
    raise EDbmNdbmError.Create('cannot add item to database');
  end;
  CheckError;
end;

procedure TNdbmDbm.DelItem(const Key: string);
begin
  CheckOpen;
  FSize := -1;
  if n_delete(FHandle, DbmLib.DatumOf(Key)) < 0 then
  begin
    n_clearerr(FHandle);
    { the key may be missing, or the library may have failed: there is no
      way to tell }
    { DOWNPORT: raise -> error code }
    if (FFlags and O_RDWR) <> 0 then
      raise EDbmKeyError.CreateKey(Key);
    raise EDbmNdbmError.Create('cannot delete item from database');
  end;
  CheckError;
end;

function TNdbmDbm.SetDefault(const Key, Default: string): string;
begin
  if Get(Key, Result) then
    Exit;
  if n_store(FHandle, DbmLib.DatumOf(Key), DbmLib.DatumOf(Default),
    DBM_INSERT) < 0 then
  begin
    n_clearerr(FHandle);
    { DOWNPORT: raise -> error code }
    raise EDbmNdbmError.Create('cannot add item to database');
  end;
  Result := Default;
end;

function TNdbmDbm.Contains(const Key: string): Boolean;
var
  D: TDatum;
begin
  CheckOpen;
  D := n_fetch(FHandle, DbmLib.DatumOf(Key));
  Result := D.Data <> nil;
end;

function TNdbmDbm.KeysList: TStringArray;
var
  Key: TDatum;
  N: Integer;
begin
  CheckOpen;
  Result := nil;
  N := 0;
  Key := n_firstkey(FHandle);
  while Key.Data <> nil do
  begin
    if N = System.Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N] := DbmLib.DatumText(Key);
    Inc(N);
    Key := n_nextkey(FHandle);
  end;
  SetLength(Result, N);
end;

function NdbmOpen(const Filename: string; const Flag: string;
  Mode: Integer): TNdbmDbm;
var
  Flags: Integer;
begin
  { DOWNPORT: raise -> error code }
  if not NdbmAvailable then
    raise EDbmImportError.Create('No module named ''_dbm''');
  case Flag of
    'r': Flags := O_RDONLY;
    'w': Flags := O_RDWR;
    'rw', 'c': Flags := O_RDWR or O_CREAT;
    'n': Flags := O_RDWR or O_CREAT or O_TRUNC;
  else
    raise EDbmNdbmError.Create(
      'arg 2 to open should be ''r'', ''w'', ''c'', or ''n''');
  end;
  if Pos(#0, Filename) > 0 then
    raise EDbmValueError.Create('embedded null character');
  Result := TNdbmDbm.Create(Filename, Flags, Mode);
end;

function OpenStore(const Filename, Flag: string; Mode: Integer): TDbmStore;
begin
  Result := NdbmOpen(Filename, Flag, Mode);
end;

initialization
  {$IF DEFINED(DARWIN)}
  Choose(['/usr/lib/libSystem.B.dylib'], 'dbm_', 'ndbm');
  {$ELSEIF DEFINED(BSD)}
  Choose(['libc.so.7', 'libc.so'], 'dbm_', 'ndbm');
  {$ELSEIF DEFINED(UNIX)}
  if not Choose(['libdb-5.3.so', 'libdb-5.so', 'libdb.so'], '__db_ndbm_',
    'Berkeley DB') then
    Choose(['libgdbm_compat.so.4', 'libgdbm_compat.so.3',
      'libgdbm_compat.so'], 'dbm_', 'GNU gdbm');
  {$ENDIF}
  if NdbmAvailable then
    Dbm.DbmRegisterModule('dbm.ndbm', @OpenStore);
end.
