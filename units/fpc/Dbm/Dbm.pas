unit Dbm;

{ Dbm - Pascal port of CPython 3.12 Lib/dbm/dumb.py (the
  dumbdbm format: .dir text index of "%r, (pos, siz)" lines
  plus .dat data at _BLOCKSIZE-aligned offsets), the generic
  dbm.open/whichdb dispatch of Lib/dbm/__init__.py, and
  Lib/shelve.py Shelf over them (values via the Pickle
  unit). dbm.gnu and dbm.ndbm are the units DbmGnu and
  DbmNdbm, over the libraries of the system.

  Documented gaps:
  - A program has the modules dbm.gnu and dbm.ndbm when the
    units DbmGnu and DbmNdbm are in its uses clause and find
    their libraries. DbmOpen chooses among the modules that
    are there, as CPython: gnu, ndbm, dumb for a new
    database. Without them a new database is dumb, and
    opening one of the other kinds raises EDbmError.
  - DbmOpenFile knows only the dumb kind.
  - Keys/values are byte strings (Pascal string); the
    TypeError paths for non-string keys/values in
    dbm.dumb are unreachable through this API.
  - A corrupt .dir line raises ESyntaxError from the Ast
    literal_eval transliteration (CPython raises SyntaxError
    with its own message rendering).
  - Shelf is over any TDbmStore: TDumbDbm, the dict TMemoryStore or one of
    the program. For BsdDbShelf the program brings a TBsdStore, as Python
    has no package bsddb any more.
  - Text is byte strings (UTF-8 assumed for str keys).
  Checked against 900 CPython 3.12.13 scripted sessions
  (dbm_goldens.inc from src/dbm_goldens.py), including the
  closed-shelf and writeback-cache paths of shelve.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, Ast, Pickle;

type
  EDbmError = class(Exception);
  EDbmOSError = class(Exception);
  EDbmValueError = class(Exception);
  { DbmGnu or DbmNdbm without its library }
  EDbmImportError = class(Exception);
  EDbmKeyError = class(Exception)
  public
    Key: string;
    constructor CreateKey(const K: string);
  end;

function DbmWhichDb(const Filename: string;
  out Known: Boolean): string;

type
  TDbmItem = record
    Key: string;
    Value: string;
  end;
  TDbmItemArray = array of TDbmItem;

  { a database of byte strings, what a shelf keeps its pickles in }
  TDbmStore = class
  public
    function GetItem(const Key: string): string; virtual; abstract;
    procedure SetItem(const Key, Val: string); virtual; abstract;
    procedure DelItem(const Key: string); virtual; abstract;
    function Contains(const Key: string): Boolean; virtual; abstract;
    function KeysList: TStringArray; virtual; abstract;
    function Count: Integer; virtual; abstract;
    { these need not do anything }
    procedure Sync; virtual;
    procedure Close; virtual;
  end;

  { a dict, for a shelf in memory }
  TMemoryStore = class(TDbmStore)
  private
    FItems: TDbmItemArray;
    function Find(const Key: string): Integer;
  public
    function GetItem(const Key: string): string; override;
    procedure SetItem(const Key, Val: string); override;
    procedure DelItem(const Key: string); override;
    function Contains(const Key: string): Boolean; override;
    function KeysList: TStringArray; override;
    function Count: Integer; override;
  end;

  { a database with a place in it, like those of the package bsddb }
  TBsdStore = class(TDbmStore)
  public
    function SetLocation(const Key: string): TDbmItem; virtual; abstract;
    function First: TDbmItem; virtual; abstract;
    function Last: TDbmItem; virtual; abstract;
    function Next: TDbmItem; virtual; abstract;
    function Previous: TDbmItem; virtual; abstract;
  end;

  TDumbDbm = class(TDbmStore)
  private
    FMode: Integer;
    FReadOnly: Boolean;
    FDirFile, FDatFile, FBakFile: string;
    FIndexKeys: TStringArray;
    FIndexPos: array of Int64;
    FIndexSiz: array of Int64;
    FModified: Boolean;
    FClosed: Boolean;
    function FindIndex(const Key: string): Integer;
    procedure VerifyOpen;
    procedure CreateFiles(const Flag: string);
    procedure UpdateIndex(const Flag: string);
    procedure CommitInternal;
    procedure AddVal(const Val: string;
      out Pos, Siz: Int64);
    procedure SetVal(Pos: Int64; const Val: string;
      out Siz: Int64);
    procedure AddKey(const Key: string; Pos, Siz: Int64);
    procedure ChmodFile(const Path: string);
  public
    constructor Create(const FileBasename: string;
      Mode: Integer; const Flag: string);
    destructor Destroy; override;
    procedure Close; override;
    procedure Sync; override;
    function IsClosed: Boolean;
    function GetItem(const Key: string): string; override;
    procedure SetItem(const Key, Val: string); override;
    procedure DelItem(const Key: string); override;
    function Contains(const Key: string): Boolean; override;
    function KeysList: TStringArray; override;
    function ItemsList: TDbmItemArray;
    function Count: Integer; override;
  end;

  { the function open of a module of the package }
  TDbmOpener = function(const Filename, Flag: string;
    Mode: Integer): TDbmStore;

function DumbOpen(const Filename: string;
  const Flag: string = 'c';
  Mode: Integer = $1B6): TDumbDbm;
{ dbm.open: a database of the kind that is there, a new one of
  the first kind that the program has }
function DbmOpen(const Filename: string;
  const Flag: string = 'r';
  Mode: Integer = $1B6): TDbmStore;
{ tells DbmOpen of a module, 'dbm.gnu' or 'dbm.ndbm' }
procedure DbmRegisterModule(const Name: string;
  Opener: TDbmOpener);
{ dbm.open for a program that has only dbm.dumb }
function DbmOpenFile(const Filename: string;
  const Flag: string = 'r';
  Mode: Integer = $1B6): TDumbDbm;

type
  { an entry of a shelf }
  TShelfItem = record
    Key: string;
    Value: TPickleValue;
  end;
  TShelfItemArray = array of TShelfItem;

  { Shelf: a dict of values, which are kept as pickles }
  TShelf = class
  private
    FDict: TDbmStore;
    FClosed: Boolean;
    FProtocol: Integer;
    FWriteback: Boolean;
    FKeyEncoding: string;
    FCacheKeys: TStringArray;
    FCacheVals: array of TPickleValue;
    procedure CheckOpen;
    function EncodeKey(const Key: string): string;
    function DecodeKey(const Key: string): string;
    function CacheFind(const Key: string): Integer;
    procedure CacheSet(const Key: string;
      const V: TPickleValue);
    procedure CacheRemove(const Key: string);
  public
    { the shelf frees D }
    constructor Create(D: TDbmStore;
      Protocol: Integer = 4;
      Writeback: Boolean = False;
      const KeyEncoding: string = 'utf-8');
    destructor Destroy; override;
    function GetItem(const Key: string): TPickleValue;
    procedure SetItem(const Key: string;
      const V: TPickleValue);
    procedure DelItem(const Key: string);
    function Contains(const Key: string): Boolean;
    function GetOr(const Key: string;
      const Default: TPickleValue;
      out V: TPickleValue): Boolean;
    function KeysList: TStringArray;
    function Count: Integer;
    { the rest of a dict; without a default Pop raises EDbmKeyError }
    function Items: TShelfItemArray;
    function Pop(const Key: string): TPickleValue; overload;
    function Pop(const Key: string; const Default: TPickleValue):
      TPickleValue; overload;
    function PopItem: TShelfItem;
    procedure Clear;
    function SetDefault(const Key: string; const Default: TPickleValue):
      TPickleValue;
    procedure Update(const Entries: array of TShelfItem);
    procedure Sync;
    procedure Close;
  end;

  { BsdDbShelf: a shelf over a database with a place in it }
  TBsdDbShelf = class(TShelf)
  private
    function Store(const Method: string): TBsdStore;
    function Entry(const Item: TDbmItem): TShelfItem;
  public
    constructor Create(D: TBsdStore;
      Protocol: Integer = 4;
      Writeback: Boolean = False;
      const KeyEncoding: string = 'utf-8');
    function SetLocation(const Key: string): TShelfItem;
    function First: TShelfItem;
    function Last: TShelfItem;
    function Next: TShelfItem;
    function Previous: TShelfItem;
  end;

function ShelfOpen(const Filename: string;
  const Flag: string = 'c';
  Protocol: Integer = 4;
  Writeback: Boolean = False): TShelf;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF} Codecs, PyErrors, StringX;

const
  { values begin at a multiple of this size, as in dumb.py }
  DBM_BLOCKSIZE = 512;

{ ---- byte helpers ---- }

function StrToBytesDbm(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  { every character of a string is one byte here }
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrDbm(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function BytesReprDbm(const B: string): string; forward;

function OSErrorText(ErrNo: Integer;
  const Msg, Path: string): string;
begin
  { the same text as str() of an OSError, with and without a file }
  if Path = '' then
    Result := Format('[Errno %d] %s', [ErrNo, Msg])
  else
    Result := Format('[Errno %d] %s: %s',
      [ErrNo, Msg, BytesReprDbm(Path)]);
end;

function Hex2Lower(V: Integer): string;
begin
  { the high four bits first }
  Result := '0123456789abcdef'[(V shr 4) + 1] +
    '0123456789abcdef'[(V and 15) + 1];
end;

function BytesReprDbm(const B: string): string;
var
  I, V: Integer;
  Q: Char;
  HasSq, HasDq: Boolean;
begin
  HasSq := False;
  HasDq := False;
  { look which quotes occur in the text }
  for I := 1 to System.Length(B) do
  begin
    if B[I] = Chr(39) then
      HasSq := True;
    if B[I] = '"' then
      HasDq := True;
  end;
  { double quotes only if that saves escaping, as Python does }
  if HasSq and (not HasDq) then
    Q := '"'
  else
    Q := Chr(39);
  Result := 'b' + Q;
  for I := 1 to System.Length(B) do
  begin
    V := Byte(B[I]);
    { the quote itself, the backslash and three control characters }
    if (V = Byte(Q)) then
      Result := Result + '\' + Q
    else if V = 92 then
      Result := Result + '\\'
    else if V = 10 then
      Result := Result + '\n'
    else if V = 13 then
      Result := Result + '\r'
    else if V = 9 then
      Result := Result + '\t'
    { what can be printed in ASCII stands for itself }
    else if (V >= 32) and (V < 127) then
      Result := Result + Chr(V)
    else
      Result := Result + '\x' + Hex2Lower(V);
  end;
  Result := Result + Q;
end;

constructor EDbmKeyError.CreateKey(const K: string);
begin
  { the key is kept for the caller, the message shows it as bytes }
  Key := K;
  inherited Create(BytesReprDbm(K));
end;

function Latin1ToUtf8Dbm(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to System.Length(S) do
    { ASCII stays as it is, the rest takes two bytes in UTF-8 }
    if Byte(S[I]) < $80 then
      Result := Result + S[I]
    else
      Result := Result + Chr($C0 or (Byte(S[I]) shr 6)) +
        Chr($80 or (Byte(S[I]) and $3F));
end;

{ the code points of UTF-8 text as bytes; a key holds no code point
  beyond U+00FF, which is what Latin-1 encodes }
function Utf8ToLatin1Dbm(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= System.Length(S) do
  begin
    { two bytes make one code point up to U+00FF }
    if (Byte(S[I]) and $E0 = $C0) and (I < System.Length(S)) then
    begin
      Result := Result + Chr(((Byte(S[I]) and $1F) shl 6) or
        (Byte(S[I + 1]) and $3F));
      Inc(I, 2);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function Latin1Repr(const B: string): string;
var
  I, V: Integer;
  Q: Char;
  HasSq, HasDq: Boolean;
begin
  HasSq := False;
  HasDq := False;
  { look which quotes occur in the text }
  for I := 1 to System.Length(B) do
  begin
    if B[I] = Chr(39) then
      HasSq := True;
    if B[I] = '"' then
      HasDq := True;
  end;
  { double quotes only if that saves escaping, as Python does }
  if HasSq and (not HasDq) then
    Q := '"'
  else
    Q := Chr(39);
  Result := Q;
  for I := 1 to System.Length(B) do
  begin
    V := Byte(B[I]);
    { the quote itself, the backslash and three control characters }
    if (V = Byte(Q)) then
      Result := Result + '\' + Q
    else if V = 92 then
      Result := Result + '\\'
    else if V = 10 then
      Result := Result + '\n'
    else if V = 13 then
      Result := Result + '\r'
    else if V = 9 then
      Result := Result + '\t'
    else if (V >= 32) and (V < 127) and (V <> 173) then
      Result := Result + Chr(V)
    { Latin-1 letters and signs; U+00AD, the soft hyphen, is escaped }
    else if (V >= 160) and (V <> 173) then
      Result := Result + Chr(V)
    else
      Result := Result + '\x' + Hex2Lower(V);
  end;
  Result := Result + Q;
end;

function ReadAllBytes(const Path: string): TByteArray;
var
  FS: TFileStream;
  N: Int64;
begin
  Result := nil;
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    N := FS.Size;
    { an empty file gives an empty array }
    if N > 0 then
    begin
      SetLength(Result, N);
      FS.Read(Result[0], N);
    end;
  finally
    FS.Free;
  end;
end;

{ the first Count bytes of a file, less if it is shorter. The
  RTL's TFileStream asks for a lock, which it does not get when
  a program has the file open as a database of GNU dbm }
function ReadStart(const Path: string;
  Count: Integer): TByteArray;
var
  {$IFDEF UNIX}
  Handle: cint;
  {$ELSE}
  FS: TFileStream;
  {$ENDIF}
begin
  Result := nil;
  SetLength(Result, Count);
  {$IFDEF UNIX}
  Handle := BaseUnix.fpOpen(Path, O_RDONLY);
  { DOWNPORT: raise -> error code }
  if Handle < 0 then
    raise EDbmOSError.Create('cannot open ' + Path);
  Count := BaseUnix.fpRead(Handle, Result[0], Count);
  BaseUnix.fpClose(Handle);
  if Count < 0 then
    raise EDbmOSError.Create('cannot read ' + Path);
  {$ELSE}
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Count := FS.Read(Result[0], Count);
  finally
    FS.Free;
  end;
  {$ENDIF}
  SetLength(Result, Count);
end;

function FileSizeDbm(const Path: string;
  out Size: Int64): Boolean;
var
  FS: TFileStream;
begin
  Result := False;
  Size := 0;
  { no exception for a missing file }
  if not SysUtils.FileExists(Path) then
    Exit;
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Size := FS.Size;
    Result := True;
  finally
    FS.Free;
  end;
end;

{$IFDEF UNIX}
procedure ChmodRaise(const Path: string; Mode: Integer);
begin
  if FpChmod(PChar(Path), Mode) <> 0 then
    raise EDbmOSError.Create(OSErrorText(1,
      'Operation not permitted', Path));
end;

function libc_umask_h(NewMask: Integer): Integer; cdecl;
  external 'c' name 'umask';

function AdjustedMode(Mode: Integer): Integer;
var
  Um: Integer;
begin
  { the mask can only be read by setting it, so set it back at once }
  Um := libc_umask_h(0);
  libc_umask_h(Um);
  Result := Mode and (not Um);
end;
{$ELSE}
{ CPython's os.chmod on Windows only sets or clears the read-only
  attribute: read-only when the owner-write bit (0o200) is clear. }
procedure ChmodRaise(const Path: string; Mode: Integer);
var
  Attr: LongInt;
begin
  { -1: there is no such file }
  Attr := FileGetAttr(Path);
  if Attr = -1 then
    raise EDbmOSError.Create(OSErrorText(2,
      'No such file or directory', Path));
  if (Mode and $80) = 0 then
    Attr := Attr or faReadOnly
  else
    Attr := Attr and not faReadOnly;
  if FileSetAttr(Path, Attr) <> 0 then
    raise EDbmOSError.Create(OSErrorText(13, 'Permission denied', Path));
end;

{ The MSVC runtime's umask starts at 0, so the mode is used as given. }
function AdjustedMode(Mode: Integer): Integer;
begin
  Result := Mode;
end;
{$ENDIF}

{ ---- whichdb ---- }

var
  { the modules that a unit of the program has registered }
  OpenGnu: TDbmOpener = nil;
  OpenNdbm: TDbmOpener = nil;

procedure DbmRegisterModule(const Name: string;
  Opener: TDbmOpener);
begin
  { DOWNPORT: raise -> error code }
  case Name of
    'dbm.gnu': OpenGnu := Opener;
    'dbm.ndbm': OpenNdbm := Opener;
  else
    raise EDbmValueError.Create('unknown module ' + Name);
  end;
end;

function DbmWhichDb(const Filename: string;
  out Known: Boolean): string;
var
  FDat, FDir, FPag, FDb: string;
  Data: TByteArray;
  Sz: Int64;
  Magic: UInt32;
  I: Integer;
begin
  { '' with Known = True: a file is there, but its kind is unknown }
  Result := '';
  Known := True;
  { the names that the different kinds of databases use }
  FDat := Filename + '.dat';
  FDir := Filename + '.dir';
  FPag := Filename + '.pag';
  FDb := Filename + '.db';
  if SysUtils.FileExists(FPag) and
    SysUtils.FileExists(FDir) then
    Exit('dbm.ndbm');
  { a file .db may be of ndbm over Berkeley DB: to be sure,
    open it }
  if Assigned(OpenNdbm) and SysUtils.FileExists(FDb) then
    try
      OpenNdbm(Filename, 'r', $1B6).Free;
      Exit('dbm.ndbm');
    except
      on E: EDbmOSError do
        ;
    end;
  if SysUtils.FileExists(FDat) then
  begin
    { the dumb kind has an index next to the data }
    if FileSizeDbm(FDir, Sz) then
    begin
      { a new database without any key }
      if Sz = 0 then
        Exit('dbm.dumb');
      try
        { each line of the index begins with the repr of a key }
        Data := ReadStart(FDir, 1);
      except
        Data := nil;
      end;
      if (System.Length(Data) >= 1) and
        ((Data[0] = 39) or (Data[0] = 34)) then
        Exit('dbm.dumb');
    end;
  end;
  if not SysUtils.FileExists(Filename) then
  begin
    Known := False;
    Exit('');
  end;
  { one file with exactly this name: look at its first bytes }
  try
    Data := ReadStart(Filename, 16);
  except
    Known := False;
    Exit('');
  end;
  { too short to tell }
  if System.Length(Data) < 4 then
    Exit('');
  { the first four bytes as a number, lowest byte first }
  Magic := UInt32(Data[0]) or
    (UInt32(Data[1]) shl 8) or
    (UInt32(Data[2]) shl 16) or
    (UInt32(Data[3]) shl 24);
  { the three magic numbers of GNU dbm }
  if (Magic = $13579ACE) or (Magic = $13579ACD) or
    (Magic = $13579ACF) then
    Exit('dbm.gnu');
  { CPython unpacks bytes 12..15 (Berkeley pad check is a
    no-op returning "" in 3.12) }
  if System.Length(Data) >= 16 then
  begin
    { the place where Berkeley DB has its magic number }
    Magic := UInt32(Data[12]) or
      (UInt32(Data[13]) shl 8) or
      (UInt32(Data[14]) shl 16) or
      (UInt32(Data[15]) shl 24);
    I := Integer(Magic);
    if I = 0 then
      ;
  end;
  Result := '';
end;

{ ---- TDumbDbm ---- }

constructor TDumbDbm.Create(const FileBasename: string;
  Mode: Integer; const Flag: string);
begin
  inherited Create;
  { the rights for new files, already without those of the umask }
  FMode := Mode;
  FReadOnly := Flag = 'r';
  { the index, the data and the last copy of the index }
  FDirFile := FileBasename + '.dir';
  FDatFile := FileBasename + '.dat';
  FBakFile := FileBasename + '.bak';
  FIndexKeys := nil;
  FIndexPos := nil;
  FIndexSiz := nil;
  FModified := False;
  FClosed := False;
  { the data file must be there before the index is read }
  CreateFiles(Flag);
  UpdateIndex(Flag);
end;

destructor TDumbDbm.Destroy;
begin
  { writes the index if something was changed }
  Close;
  inherited Destroy;
end;

function TDumbDbm.IsClosed: Boolean;
begin
  Result := FClosed;
end;

procedure TDumbDbm.ChmodFile(const Path: string);
begin
  ChmodRaise(Path, FMode);
end;

procedure TDumbDbm.CreateFiles(const Flag: string);
var
  FS: TFileStream;
  P: string;
begin
  if Flag = 'n' then
  begin
    { 'n' always begins with an empty database }
    for P in [FDatFile, FBakFile, FDirFile] do
      SysUtils.DeleteFile(P);
  end;
  if not SysUtils.FileExists(FDatFile) then
  begin
    { only 'c' and 'n' may create the files }
    if (Flag <> 'c') and (Flag <> 'n') then
      raise EDbmOSError.Create(OSErrorText(2,
        'No such file or directory', FDatFile));
    { an empty file with the right permissions }
    FS := TFileStream.Create(FDatFile,
      fmCreate or fmShareDenyNone);
    FS.Free;
    ChmodFile(FDatFile);
  end;
end;

procedure TDumbDbm.UpdateIndex(const Flag: string);
var
  Data: TByteArray;
  Text, Line, Rest: string;
  K, P2: Integer;
  Node, Elts, PairNode, KeyNode, PosNode, SizNode: TJsonValue;
  KeyStr: string;
  PosV, SizV: Int64;
begin
  FModified := False;
  FIndexKeys := nil;
  FIndexPos := nil;
  FIndexSiz := nil;
  { no index yet }
  if not SysUtils.FileExists(FDirFile) then
  begin
    if (Flag <> 'c') and (Flag <> 'n') then
      raise EDbmOSError.Create(OSErrorText(2,
        'No such file or directory', FDirFile));
    { so the index is written when the database is closed }
    FModified := True;
    Exit;
  end;
  Data := ReadAllBytes(FDirFile);
  Text := BytesToStrDbm(Data);
  Rest := Text;
  { one line for each key }
  while Rest <> '' do
  begin
    { the last line may lack its line feed }
    K := Pos(#10, Rest);
    if K < 1 then
    begin
      Line := Rest;
      Rest := '';
    end
    else
    begin
      Line := Copy(Rest, 1, K - 1);
      Rest := Copy(Rest, K + 1, System.Length(Rest) - K);
    end;
    { rstrip() of Python }
    while (System.Length(Line) > 0) and
      (Line[System.Length(Line)] in [' ', #9, #13]) do
      SetLength(Line, System.Length(Line) - 1);
    if Line = '' then
      Continue;
    { dumb.py reads the index as Latin-1 text and encodes each key back
      with Latin-1; the Ast parser takes UTF-8 source }
    Node := AstParse(Latin1ToUtf8Dbm(Line));
    { the line is a tuple: a key, and a pair of position and size }
    Elts := JsonGet(JsonGet(JsonGet(Node, 'body').Items[0],
      'value'), 'elts');
    KeyNode := Elts.Items[0];
    PairNode := Elts.Items[1];
    { back to one byte for each character }
    KeyStr := Utf8ToLatin1Dbm(JsonGet(KeyNode, 'value').StringValue);
    PosNode := JsonGet(PairNode, 'elts').Items[0];
    SizNode := JsonGet(PairNode, 'elts').Items[1];
    PosV := JsonGet(PosNode, 'value').IntValue;
    SizV := JsonGet(SizNode, 'value').IntValue;
    { a key that was written again: the later line counts }
    P2 := FindIndex(KeyStr);
    if P2 >= 0 then
    begin
      FIndexPos[P2] := PosV;
      FIndexSiz[P2] := SizV;
    end
    else
    begin
      SetLength(FIndexKeys, System.Length(FIndexKeys) + 1);
      SetLength(FIndexPos, System.Length(FIndexPos) + 1);
      SetLength(FIndexSiz, System.Length(FIndexSiz) + 1);
      FIndexKeys[High(FIndexKeys)] := KeyStr;
      FIndexPos[High(FIndexPos)] := PosV;
      FIndexSiz[High(FIndexSiz)] := SizV;
    end;
  end;
end;

{ writes the whole index anew }
procedure TDumbDbm.CommitInternal;
var
  FS: TFileStream;
  I: Integer;
  Entry: string;
  Data: TByteArray;
begin
  { nothing to do, or no longer allowed }
  if FClosed or (not FModified) then
    Exit;
  { the old index is kept as a copy with the ending .bak }
  SysUtils.DeleteFile(FBakFile);
  SysUtils.RenameFile(FDirFile, FBakFile);
  FS := TFileStream.Create(FDirFile,
    fmCreate or fmShareDenyNone);
  try
    ChmodFile(FDirFile);
    for I := 0 to High(FIndexKeys) do
    begin
      { for example 'key', (512, 20) }
      Entry := Format('%s, (%d, %d)' + #10,
        [Latin1Repr(FIndexKeys[I]),
        FIndexPos[I], FIndexSiz[I]]);
      Data := StrToBytesDbm(Entry);
      FS.Write(Data[0], System.Length(Data));
    end;
  finally
    FS.Free;
  end;
end;

procedure TDumbDbm.Sync;
begin
  CommitInternal;
end;

procedure TDumbDbm.Close;
begin
  if FClosed then
    Exit;
  try
    CommitInternal;
  { closed in any case, even if writing failed }
  finally
    FClosed := True;
    FIndexKeys := nil;
    FIndexPos := nil;
    FIndexSiz := nil;
  end;
end;

procedure TDumbDbm.VerifyOpen;
begin
  if FClosed then
    raise EDbmOSError.Create(
      'DBM object has already been closed');
end;

function TDumbDbm.FindIndex(const Key: string): Integer;
var
  I: Integer;
begin
  { -1: no such key; a plain search from the front }
  Result := -1;
  for I := 0 to High(FIndexKeys) do
    if FIndexKeys[I] = Key then
      Exit(I);
end;

function TDumbDbm.GetItem(const Key: string): string;
var
  Idx: Integer;
  FS: TFileStream;
  Buf: TByteArray;
  Got: Int64;
begin
  VerifyOpen;
  Idx := FindIndex(Key);
  if Idx < 0 then
    raise EDbmKeyError.CreateKey(Key);
  { the data file is opened for each access, as in dumb.py }
  FS := TFileStream.Create(FDatFile,
    fmOpenRead or fmShareDenyNone);
  try
    { the index knows where the value begins and how long it is }
    FS.Seek(FIndexPos[Idx], soFromBeginning);
    SetLength(Buf, FIndexSiz[Idx]);
    if FIndexSiz[Idx] > 0 then
    begin
      Got := FS.Read(Buf[0], FIndexSiz[Idx]);
      { a damaged file may be shorter than the index says }
      SetLength(Buf, Got);
    end;
  finally
    FS.Free;
  end;
  Result := BytesToStrDbm(Buf);
end;

procedure TDumbDbm.AddVal(const Val: string;
  out Pos, Siz: Int64);
var
  FS: TFileStream;
  Cur, NPos, Pad: Int64;
  VB: TByteArray;
  Zeros: TByteArray;
begin
  FS := TFileStream.Create(FDatFile,
    fmOpenReadWrite or fmShareDenyNone);
  try
    { a new value goes to the end of the file }
    Cur := FS.Seek(0, soFromEnd);
    { round up to the next full block }
    NPos := ((Cur + DBM_BLOCKSIZE - 1) div
      DBM_BLOCKSIZE) * DBM_BLOCKSIZE;
    Pad := NPos - Cur;
    { fill up the gap with zeros }
    if Pad > 0 then
    begin
      { a new array is filled with zeros already }
      SetLength(Zeros, Pad);
      FS.Write(Zeros[0], Pad);
    end;
    Pos := NPos;
    VB := StrToBytesDbm(Val);
    if System.Length(VB) > 0 then
      FS.Write(VB[0], System.Length(VB));
    Siz := System.Length(VB);
  finally
    FS.Free;
  end;
end;

procedure TDumbDbm.SetVal(Pos: Int64; const Val: string;
  out Siz: Int64);
var
  FS: TFileStream;
  VB: TByteArray;
begin
  FS := TFileStream.Create(FDatFile,
    fmOpenReadWrite or fmShareDenyNone);
  try
    { overwrite the old value; the rest of its last block stays }
    FS.Seek(Pos, soFromBeginning);
    VB := StrToBytesDbm(Val);
    if System.Length(VB) > 0 then
      FS.Write(VB[0], System.Length(VB));
    Siz := System.Length(VB);
  finally
    FS.Free;
  end;
end;

procedure TDumbDbm.AddKey(const Key: string;
  Pos, Siz: Int64);
var
  FS: TFileStream;
  Entry: string;
  Data: TByteArray;
  Idx: Integer;
begin
  { the index in memory first }
  Idx := FindIndex(Key);
  if Idx >= 0 then
  begin
    FIndexPos[Idx] := Pos;
    FIndexSiz[Idx] := Siz;
  end
  else
  begin
    SetLength(FIndexKeys, System.Length(FIndexKeys) + 1);
    SetLength(FIndexPos, System.Length(FIndexPos) + 1);
    SetLength(FIndexSiz, System.Length(FIndexSiz) + 1);
    FIndexKeys[High(FIndexKeys)] := Key;
    FIndexPos[High(FIndexPos)] := Pos;
    FIndexSiz[High(FIndexSiz)] := Siz;
  end;
  { then one line at the end of the index file }
  if SysUtils.FileExists(FDirFile) then
    FS := TFileStream.Create(FDirFile,
      fmOpenWrite or fmShareDenyNone)
  else
    FS := TFileStream.Create(FDirFile,
      fmCreate or fmShareDenyNone);
  try
    FS.Seek(0, soFromEnd);
    ChmodFile(FDirFile);
    Entry := Format('%s, (%d, %d)' + #10,
      [Latin1Repr(Key), Pos, Siz]);
    Data := StrToBytesDbm(Entry);
    FS.Write(Data[0], System.Length(Data));
  finally
    FS.Free;
  end;
end;

procedure TDumbDbm.SetItem(const Key, Val: string);
var
  Idx: Integer;
  Pos, Siz, OldBlocks, NewBlocks, NewPos, NewSiz: Int64;
begin
  if FReadOnly then
    raise EDbmOSError.Create(
      'The database is opened for reading only');
  VerifyOpen;
  { the index on disk is out of date until the next commit }
  FModified := True;
  Idx := FindIndex(Key);
  { a new key }
  if Idx < 0 then
  begin
    AddVal(Val, Pos, Siz);
    AddKey(Key, Pos, Siz);
  end
  else
  begin
    Pos := FIndexPos[Idx];
    Siz := FIndexSiz[Idx];
    { the number of blocks of the old and of the new value }
    OldBlocks := (Siz + DBM_BLOCKSIZE - 1) div DBM_BLOCKSIZE;
    NewBlocks := (System.Length(Val) + DBM_BLOCKSIZE - 1) div
      DBM_BLOCKSIZE;
    { fits into the old place }
    if NewBlocks <= OldBlocks then
    begin
      SetVal(Pos, Val, NewSiz);
      FIndexPos[Idx] := Pos;
      FIndexSiz[Idx] := NewSiz;
    end
    { too long: put it at the end; the old place is lost }
    else
    begin
      AddVal(Val, NewPos, NewSiz);
      FIndexPos[Idx] := NewPos;
      FIndexSiz[Idx] := NewSiz;
    end;
  end;
end;

procedure TDumbDbm.DelItem(const Key: string);
var
  Idx, I: Integer;
begin
  if FReadOnly then
    raise EDbmOSError.Create(
      'The database is opened for reading only');
  VerifyOpen;
  FModified := True;
  Idx := FindIndex(Key);
  if Idx < 0 then
    raise EDbmKeyError.CreateKey(Key);
  { close the gap in the three lists }
  for I := Idx to System.Length(FIndexKeys) - 2 do
  begin
    FIndexKeys[I] := FIndexKeys[I + 1];
    FIndexPos[I] := FIndexPos[I + 1];
    FIndexSiz[I] := FIndexSiz[I + 1];
  end;
  SetLength(FIndexKeys, System.Length(FIndexKeys) - 1);
  SetLength(FIndexPos, System.Length(FIndexPos) - 1);
  SetLength(FIndexSiz, System.Length(FIndexSiz) - 1);
  { written at once, as in dumb.py }
  CommitInternal;
end;

function TDumbDbm.Contains(const Key: string): Boolean;
begin
  VerifyOpen;
  Result := FindIndex(Key) >= 0;
end;

function TDumbDbm.KeysList: TStringArray;
begin
  if FClosed then
    raise EDbmOSError.Create(
      'DBM object has already been closed');
  { a copy, since the list may change while the caller uses it }
  Result := System.Copy(FIndexKeys);
end;

function TDumbDbm.ItemsList: TDbmItemArray;
var
  I: Integer;
begin
  VerifyOpen;
  Result := nil;
  SetLength(Result, System.Length(FIndexKeys));
  for I := 0 to High(FIndexKeys) do
  begin
    Result[I].Key := FIndexKeys[I];
    { reads each value from the file }
    Result[I].Value := GetItem(FIndexKeys[I]);
  end;
end;

function TDumbDbm.Count: Integer;
begin
  if FClosed then
    raise EDbmOSError.Create(
      'DBM object has already been closed');
  Result := System.Length(FIndexKeys);
end;

function DumbOpen(const Filename: string;
  const Flag: string = 'c';
  Mode: Integer = $1B6): TDumbDbm;
begin
  { only the first letter would count elsewhere; here it must be exact }
  if (Flag <> 'r') and (Flag <> 'w') and
    (Flag <> 'c') and (Flag <> 'n') then
    raise EDbmValueError.Create(
      'Flag must be one of ''r'', ''w'', ''c'', or ''n''');
  Result := TDumbDbm.Create(Filename,
    AdjustedMode(Mode), Flag);
end;

{ the kind of the database, checked as in dbm.open; '' for a new
  one of the default kind }
function KindToOpen(const Filename, Flag: string): string;
var
  Known: Boolean;
begin
  { 'n' does not look at what is there }
  if Pos('n', Flag) > 0 then
    Exit('');
  Result := DbmWhichDb(Filename, Known);
  { DOWNPORT: raise -> error code }
  if not Known then
  begin
    { no database under this name }
    if Pos('c', Flag) > 0 then
      Exit('');
    raise EDbmError.Create(
      'db file doesn''t exist; use ''c'' or ''n'' flag to create a new db');
  end;
  { there is a file, but of no known kind }
  if Result = '' then
    raise EDbmError.Create(
      'db type could not be determined');
end;

function MissingModule(const Kind: string): EDbmError;
begin
  Result := EDbmError.Create(Format(
    'db type is %s, but the module is not available', [Kind]));
end;

function DbmOpen(const Filename: string;
  const Flag: string = 'r';
  Mode: Integer = $1B6): TDbmStore;
var
  Kind: string;
  Opener: TDbmOpener;
begin
  Kind := KindToOpen(Filename, Flag);
  if Kind = '' then
  begin
    { the first module that there is }
    if Assigned(OpenGnu) then
      Kind := 'dbm.gnu'
    else if Assigned(OpenNdbm) then
      Kind := 'dbm.ndbm'
    else
      Kind := 'dbm.dumb';
  end;
  if Kind = 'dbm.dumb' then
    Exit(DumbOpen(Filename, Flag, Mode));
  if Kind = 'dbm.gnu' then
    Opener := OpenGnu
  else
    Opener := OpenNdbm;
  { DOWNPORT: raise -> error code }
  if not Assigned(Opener) then
    raise MissingModule(Kind);
  Result := Opener(Filename, Flag, Mode);
end;

function DbmOpenFile(const Filename: string;
  const Flag: string = 'r';
  Mode: Integer = $1B6): TDumbDbm;
var
  Kind: string;
begin
  Kind := KindToOpen(Filename, Flag);
  { DOWNPORT: raise -> error code }
  if (Kind <> '') and (Kind <> 'dbm.dumb') then
    raise MissingModule(Kind);
  Result := DumbOpen(Filename, Flag, Mode);
end;

{ ---- the kinds of databases ---- }

procedure TDbmStore.Sync;
begin
end;

procedure TDbmStore.Close;
begin
end;

function TMemoryStore.Find(const Key: string): Integer;
begin
  Result := High(FItems);
  while (Result >= 0) and (FItems[Result].Key <> Key) do
    Dec(Result);
end;

function TMemoryStore.GetItem(const Key: string): string;
var
  I: Integer;
begin
  I := Find(Key);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EDbmKeyError.CreateKey(Key);
  Result := FItems[I].Value;
end;

procedure TMemoryStore.SetItem(const Key, Val: string);
var
  I: Integer;
begin
  I := Find(Key);
  if I < 0 then
  begin
    I := Length(FItems);
    SetLength(FItems, I + 1);
    FItems[I].Key := Key;
  end;
  FItems[I].Value := Val;
end;

procedure TMemoryStore.DelItem(const Key: string);
var
  I: Integer;
begin
  I := Find(Key);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EDbmKeyError.CreateKey(Key);
  Delete(FItems, I, 1);
end;

function TMemoryStore.Contains(const Key: string): Boolean;
begin
  Result := Find(Key) >= 0;
end;

function TMemoryStore.KeysList: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FItems));
  for I := 0 to High(FItems) do
    Result[I] := FItems[I].Key;
end;

function TMemoryStore.Count: Integer;
begin
  Result := Length(FItems);
end;

{ ---- shelve ---- }

constructor TShelf.Create(D: TDbmStore; Protocol: Integer;
  Writeback: Boolean; const KeyEncoding: string);
begin
  inherited Create;
  { the shelf owns the database from now on }
  FDict := D;
  FClosed := False;
  FProtocol := Protocol;
  { with writeback, values that were read are written again on closing }
  FWriteback := Writeback;
  FKeyEncoding := KeyEncoding;
  FCacheKeys := nil;
  FCacheVals := nil;
end;

{ the bytes of a key; a string is UTF-8 already }
function TShelf.EncodeKey(const Key: string): string;
begin
  Result := Key;
  if FKeyEncoding <> 'utf-8' then
    Result := BytesToStrDbm(Codecs.CodecEncodeText(Key, FKeyEncoding));
  { the methods of _ClosedDict come after the encoding }
  CheckOpen;
end;

function TShelf.DecodeKey(const Key: string): string;
begin
  Result := Codecs.CodecDecodeBytes(StrToBytesDbm(Key), FKeyEncoding);
end;

destructor TShelf.Destroy;
begin
  try
    Close;
  except
    { like Shelf.__del__ during shutdown: errors are dropped }
  end;
  { only when Close did not get as far as freeing it }
  if FDict <> nil then
    FDict.Free;
  inherited Destroy;
end;

procedure TShelf.CheckOpen;
begin
  if FClosed then
    raise EDbmValueError.Create(
      'invalid operation on closed shelf');
end;

function TShelf.CacheFind(const Key: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FCacheKeys) do
    if FCacheKeys[I] = Key then
      Exit(I);
end;

procedure TShelf.CacheSet(const Key: string;
  const V: TPickleValue);
var
  Idx: Integer;
begin
  { replace the value of a known key }
  Idx := CacheFind(Key);
  if Idx >= 0 then
  begin
    FCacheVals[Idx] := V;
    Exit;
  end;
  SetLength(FCacheKeys, System.Length(FCacheKeys) + 1);
  SetLength(FCacheVals, System.Length(FCacheVals) + 1);
  FCacheKeys[High(FCacheKeys)] := Key;
  FCacheVals[High(FCacheVals)] := V;
end;

procedure TShelf.CacheRemove(const Key: string);
var
  Idx, I: Integer;
begin
  Idx := CacheFind(Key);
  if Idx < 0 then
    Exit;
  { close the gap in both lists }
  for I := Idx to System.Length(FCacheKeys) - 2 do
  begin
    FCacheKeys[I] := FCacheKeys[I + 1];
    FCacheVals[I] := FCacheVals[I + 1];
  end;
  SetLength(FCacheKeys, System.Length(FCacheKeys) - 1);
  SetLength(FCacheVals, System.Length(FCacheVals) - 1);
end;

function TShelf.GetItem(const Key: string): TPickleValue;
var
  Idx: Integer;
  Raw: string;
begin
  { without writeback the cache is always empty }
  Idx := CacheFind(Key);
  if Idx >= 0 then
    Exit(FCacheVals[Idx]);
  { the value is the text of a pickle }
  Raw := EncodeKey(Key);
  Raw := FDict.GetItem(Raw);
  Result := PickleLoads(StrToBytesDbm(Raw));
  if FWriteback then
    CacheSet(Key, Result);
end;

procedure TShelf.SetItem(const Key: string;
  const V: TPickleValue);
var
  Raw: string;
  Data: TByteArray;
begin
  { the cache gets the value too, as the caller may change it later }
  if FWriteback then
    CacheSet(Key, V);
  { pickled before the check, so its error comes first }
  Data := PickleDumps(V, FProtocol);
  Raw := EncodeKey(Key);
  FDict.SetItem(Raw, BytesToStrDbm(Data));
end;

procedure TShelf.DelItem(const Key: string);
var
  Raw: string;
begin
  { raises when the key is missing, then the cache stays as it was }
  Raw := EncodeKey(Key);
  FDict.DelItem(Raw);
  CacheRemove(Key);
end;

function TShelf.Contains(const Key: string): Boolean;
var
  Raw: string;
begin
  Raw := EncodeKey(Key);
  Result := FDict.Contains(Raw);
end;

function TShelf.GetOr(const Key: string;
  const Default: TPickleValue;
  out V: TPickleValue): Boolean;
begin
  { no exception for a missing key }
  if Contains(Key) then
  begin
    V := GetItem(Key);
    Result := True;
  end
  else
  begin
    V := Default;
    Result := False;
  end;
end;

function TShelf.KeysList: TStringArray;
var
  I: Integer;
begin
  CheckOpen;
  Result := FDict.KeysList;
  for I := 0 to High(Result) do
    Result[I] := DecodeKey(Result[I]);
end;

function TShelf.Count: Integer;
begin
  CheckOpen;
  Result := FDict.Count;
end;

{ the methods that Shelf has from MutableMapping }

function TShelf.Items: TShelfItemArray;
var
  Keys: TStringArray;
  I: Integer;
begin
  Keys := KeysList;
  Result := nil;
  SetLength(Result, Length(Keys));
  for I := 0 to High(Keys) do
  begin
    Result[I].Key := Keys[I];
    Result[I].Value := GetItem(Keys[I]);
  end;
end;

function TShelf.Pop(const Key: string): TPickleValue;
begin
  Result := GetItem(Key);
  DelItem(Key);
end;

function TShelf.Pop(const Key: string; const Default: TPickleValue):
  TPickleValue;
begin
  try
    Result := GetItem(Key);
  except
    on EDbmKeyError do
      Exit(Default);
  end;
  DelItem(Key);
end;

function TShelf.PopItem: TShelfItem;
var
  Keys: TStringArray;
begin
  Keys := KeysList;
  if Length(Keys) = 0 then
    { DOWNPORT: raise -> error code }
    raise EDbmKeyError.Create('');
  Result.Key := Keys[0];
  Result.Value := GetItem(Result.Key);
  DelItem(Result.Key);
end;

procedure TShelf.Clear;
begin
  while Count > 0 do
    PopItem;
end;

function TShelf.SetDefault(const Key: string; const Default: TPickleValue):
  TPickleValue;
begin
  try
    Result := GetItem(Key);
  except
    on EDbmKeyError do
    begin
      SetItem(Key, Default);
      Result := Default;
    end;
  end;
end;

procedure TShelf.Update(const Entries: array of TShelfItem);
var
  I: Integer;
begin
  for I := 0 to High(Entries) do
    SetItem(Entries[I].Key, Entries[I].Value);
end;

procedure TShelf.Sync;
var
  I: Integer;
  SavedKeys: TStringArray;
  SavedVals: array of TPickleValue;
begin
  { Shelf.sync: an error while writing the cache back leaves writeback
    off and the cache in place, as in CPython }
  if FWriteback and (System.Length(FCacheKeys) > 0) then
  begin
    { copies, because SetItem works on the same lists }
    SavedKeys := System.Copy(FCacheKeys);
    SavedVals := Copy(FCacheVals);
    { otherwise SetItem would fill the cache again }
    FWriteback := False;
    for I := 0 to High(SavedKeys) do
      SetItem(SavedKeys[I], SavedVals[I]);
    FWriteback := True;
    { everything is on disk now }
    FCacheKeys := nil;
    FCacheVals := nil;
  end;
  { the database writes its index }
  if not FClosed then
    FDict.Sync;
end;

procedure TShelf.Close;
begin
  { Shelf.close: a closed shelf holds a _ClosedDict, so closing again
    still runs sync (which fails only when a writeback cache is left) }
  try
    Sync;
    if not FClosed then
      FDict.Close;
  finally
    { also after an error, so that the files are released }
    if not FClosed then
    begin
      FDict.Free;
      FDict := nil;
      FClosed := True;
    end;
  end;
end;

{ ---- BsdDbShelf ---- }

constructor TBsdDbShelf.Create(D: TBsdStore; Protocol: Integer;
  Writeback: Boolean; const KeyEncoding: string);
begin
  inherited Create(D, Protocol, Writeback, KeyEncoding);
end;

function TBsdDbShelf.Store(const Method: string): TBsdStore;
begin
  { _ClosedDict has none of these methods }
  if FClosed then
    { DOWNPORT: raise -> error code }
    if Method = 'next' then
      raise EPyTypeError.Create('''_ClosedDict'' object is not an iterator')
    else
      raise EPyAttributeError.Create('''_ClosedDict'' object has no ' +
        'attribute ''' + Method + '''');
  Result := FDict as TBsdStore;
end;

function TBsdDbShelf.Entry(const Item: TDbmItem): TShelfItem;
begin
  Result.Key := DecodeKey(Item.Key);
  Result.Value := Pickle.PickleLoads(StrToBytesDbm(Item.Value));
end;

{ as in Python, Key goes to the database as it is, without the encoding }
function TBsdDbShelf.SetLocation(const Key: string): TShelfItem;
begin
  Result := Entry(Store('set_location').SetLocation(Key));
end;

function TBsdDbShelf.First: TShelfItem;
begin
  Result := Entry(Store('first').First);
end;

function TBsdDbShelf.Last: TShelfItem;
begin
  Result := Entry(Store('last').Last);
end;

function TBsdDbShelf.Next: TShelfItem;
begin
  Result := Entry(Store('next').Next);
end;

function TBsdDbShelf.Previous: TShelfItem;
begin
  Result := Entry(Store('previous').Previous);
end;

function ShelfOpen(const Filename: string;
  const Flag: string = 'c';
  Protocol: Integer = 4;
  Writeback: Boolean = False): TShelf;
var
  D: TDbmStore;
begin
  { finds out the kind of the database, or makes a new one }
  D := DbmOpen(Filename, Flag);
  Result := TShelf.Create(D, Protocol, Writeback);
end;

end.
