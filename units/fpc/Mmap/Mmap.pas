unit Mmap;

{ Mmap - Pascal port of Python's mmap module.

  Translated from CPython Modules/mmapmodule.c (v3.12.13): the
  mmap object with both of its backends (the UNIX branch over
  mmap/munmap/msync/mremap/madvise and the MS_WINDOWS branch over
  CreateFileMappingW/MapViewOfFile), kept in the C source's order
  and with its argument checks, messages and error order.

  Python -> Pascal:
    mmap.mmap(fileno, length, flags, prot, access, offset) (POSIX)
        -> TMmap.Create(FileNo, Length, Flags, Prot, Access, Offset)
    mmap.mmap(fileno, length, tagname, access, offset) (Windows)
        -> TMmap.Create(FileNo, Length, TagName, Access, Offset)
    mmap.mmap(fileno, length, access=, offset=) (both)
        -> TMmap.CreateAccess(FileNo, Length, Access, Offset)
    close, closed, find, rfind, flush, madvise (POSIX), move, read,
    read_byte, readline, resize, seek, size, tell, write,
    write_byte -> methods of the same names in PascalCase
    __enter__/__exit__ -> EnterContext/ExitContext
    __repr__ -> Repr; len() -> Len
    m[i] (int) -> GetItem; m[a:b:c] -> GetSlice
    m[i] = v -> SetItem; m[a:b:c] = data -> SetSlice
    del m[i], del m[a:b] -> DelItem, DelSlice (always raise)
    iteration (sq_item, yields length-1 bytes) -> Item
    the buffer protocol (memoryview(m)) -> GetBuffer/ReleaseBuffer
    PAGESIZE, ALLOCATIONGRANULARITY -> functions
    mmap.error (OSError) -> EMmapError

  Adaptations:
  - fileno is a PtrInt: a POSIX file descriptor, or on Windows a
    file HANDLE (FileOpen's result) where CPython takes a CRT
    descriptor and calls _get_osfhandle. -1 (and on Windows 0)
    asks for anonymous memory, as in CPython.
  - Errors are exception classes named after the Python ones:
    EMmapError (OSError, with Errno/WinError; MmapExcName gives
    the errno subclass name such as PermissionError),
    EMmapValueError, EMmapTypeError, EMmapIndexError,
    EMmapOverflowError, EMmapBufferError, EMmapSystemError.
  - Optional arguments are overloads; a slice bound or step that is
    None is MmapNone (Low(Int64)), which a caller cannot otherwise
    pass (CPython clamps such a value to -PY_SSIZE_T_MAX).
  - Arguments are typed, so CPython's argument TypeErrors and
    "Python int too large" OverflowErrors have no counterpart.
  - The Windows tagname '' stands for None.
  - __sizeof__ (Windows only) and weak references are not ported.

  Pascal additions (no logic beyond the calls they make): the
  earlier entry points CreateFromFile, CreateFromStream,
  CreateAnonymous, CreateMapped (POSIX) and AccessCode, and the
  Memory property (the mapped address). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  { mmap.error is OSError }
  EMmapError = class(Exception)
  public
    Errno: Integer;
    WinError: Integer;
    constructor CreateErrno(AErrno: Integer);
    constructor CreateWin(AWinError: Integer);
  end;
  EMmapValueError = class(Exception);
  EMmapTypeError = class(Exception);
  EMmapIndexError = class(Exception);
  EMmapOverflowError = class(Exception);
  EMmapBufferError = class(Exception);
  EMmapSystemError = class(Exception);

const
  ACCESS_DEFAULT = 0;
  ACCESS_READ = 1;
  ACCESS_WRITE = 2;
  ACCESS_COPY = 3;

  MmapNone = Low(Int64);

{$IFDEF UNIX}
  PROT_READ = 1;
  PROT_WRITE = 2;
  PROT_EXEC = 4;

  MAP_SHARED = 1;
  MAP_PRIVATE = 2;
  {$IFDEF LINUX}
  MAP_DENYWRITE = $800;
  MAP_EXECUTABLE = $1000;
  MAP_ANONYMOUS = $20;
  MAP_ANON = MAP_ANONYMOUS;
  MAP_POPULATE = $8000;
  MAP_STACK = $20000;

  MADV_NORMAL = 0;
  MADV_RANDOM = 1;
  MADV_SEQUENTIAL = 2;
  MADV_WILLNEED = 3;
  MADV_DONTNEED = 4;
  MADV_REMOVE = 9;
  MADV_DONTFORK = 10;
  MADV_DOFORK = 11;
  MADV_MERGEABLE = 12;
  MADV_UNMERGEABLE = 13;
  MADV_HUGEPAGE = 14;
  MADV_NOHUGEPAGE = 15;
  MADV_DONTDUMP = 16;
  MADV_DODUMP = 17;
  MADV_HWPOISON = 100;
  {$ELSE}
  MAP_ANONYMOUS = $1000;
  MAP_ANON = MAP_ANONYMOUS;

  MADV_NORMAL = 0;
  MADV_RANDOM = 1;
  MADV_SEQUENTIAL = 2;
  MADV_WILLNEED = 3;
  MADV_DONTNEED = 4;
  {$ENDIF}
{$ELSE}
  { not in CPython's Windows module; kept for the earlier API }
  PROT_READ = 1;
  PROT_WRITE = 2;
  MAP_SHARED = 1;
  MAP_PRIVATE = 2;
{$ENDIF}

  SEEK_SET = 0;
  SEEK_CUR = 1;
  SEEK_END = 2;

type
  TMmap = class
  private
    FData: PByte;
    FSize: Int64;
    FPos: Int64;
    FOffset: Int64;
    FExports: Int64;
    FAccess: Integer;
    {$IFDEF WINDOWS}
    FMapHandle: THandle;
    FFileHandle: THandle;
    FTagName: UnicodeString;
    FHasTag: Boolean;
    procedure InitWindows(FileNo: PtrInt; MapSize: Int64;
      const TagName: UnicodeString; Access: Integer; Offset: Int64);
    {$ELSE}
    FFd: LongInt;
    procedure InitUnix(FileNo: PtrInt; MapSize: Int64;
      Flags, Prot, Access: Integer; Offset: Int64);
    {$ENDIF}
    procedure CheckValid;
    procedure IsWritable;
    procedure IsResizeable;
    function GFind(const Sub: TByteArray; Start, Stop: Int64;
      Reverse: Boolean): Int64;
  public
    {$IFDEF WINDOWS}
    constructor Create(FileNo: PtrInt; Length: Int64;
      const TagName: UnicodeString = ''; Access: Integer = ACCESS_DEFAULT;
      Offset: Int64 = 0);
    {$ELSE}
    constructor Create(FileNo: PtrInt; Length: Int64;
      Flags: Integer = MAP_SHARED;
      Prot: Integer = PROT_WRITE or PROT_READ;
      Access: Integer = ACCESS_DEFAULT; Offset: Int64 = 0);
    constructor CreateMapped(Stream: TStream; ALength: Int64;
      Prot: Integer; Flags: Integer; Offset: Int64 = 0);
    {$ENDIF}
    constructor CreateAccess(FileNo: PtrInt; Length: Int64;
      Access: Integer = ACCESS_DEFAULT; Offset: Int64 = 0);
    constructor CreateFromFile(const FileName: string;
      ALength: Int64 = 0; Access: Integer = ACCESS_READ;
      Offset: Int64 = 0);
    constructor CreateFromStream(Stream: TStream;
      ALength: Int64 = 0; Access: Integer = ACCESS_WRITE;
      Offset: Int64 = 0);
    constructor CreateAnonymous(ALength: Int64;
      Access: Integer = ACCESS_WRITE);
    destructor Destroy; override;

    procedure Close;
    function Closed: Boolean;
    function Find(const Sub: TByteArray): Int64; overload;
    function Find(const Sub: TByteArray; Start: Int64): Int64; overload;
    function Find(const Sub: TByteArray; Start, Stop: Int64): Int64;
      overload;
    function RFind(const Sub: TByteArray): Int64; overload;
    function RFind(const Sub: TByteArray; Start: Int64): Int64; overload;
    function RFind(const Sub: TByteArray; Start, Stop: Int64): Int64;
      overload;
    procedure Flush; overload;
    procedure Flush(Offset: Int64); overload;
    procedure Flush(Offset, Size: Int64); overload;
    {$IFDEF UNIX}
    procedure Madvise(Option: Integer); overload;
    procedure Madvise(Option: Integer; Start: Int64); overload;
    procedure Madvise(Option: Integer; Start, Length: Int64); overload;
    {$ENDIF}
    procedure Move(Dest, Src, Cnt: Int64);
    function Read: TByteArray; overload;
    function Read(NumBytes: Int64): TByteArray; overload;
    function ReadByte: Integer;
    function ReadLine: TByteArray;
    procedure Resize(NewSize: Int64);
    procedure Seek(Dist: Int64; How: Integer = 0);
    function Size: Int64;
    function Tell: Int64;
    function Write(const Data: TByteArray): Int64;
    procedure WriteByte(Value: Int64);
    function EnterContext: TMmap;
    procedure ExitContext;
    function Repr: string;
    function Len: Int64;
    function Item(I: Int64): TByteArray;
    function GetItem(I: Int64): Integer;
    function GetSlice(Start, Stop, Step: Int64): TByteArray;
    procedure SetItem(I: Int64; Value: Int64);
    procedure SetSlice(Start, Stop, Step: Int64; const Data: TByteArray);
    procedure DelItem(I: Int64);
    procedure DelSlice(Start, Stop, Step: Int64);
    function GetBuffer: PByte;
    procedure ReleaseBuffer;
    function AccessCode: Integer;
    property Memory: PByte read FData;
  end;

function PAGESIZE: Int64;
function ALLOCATIONGRANULARITY: Int64;

{ Python exception class name of E ('OSError', 'PermissionError',
  'ValueError', ...) }
function MmapExcName(E: Exception): string;

implementation

uses
  {$IFDEF WINDOWS}Windows{$ELSE}BaseUnix, UnixType{$ENDIF};

const
  PY_SSIZE_T_MAX = High(Int64);
  PY_SSIZE_T_MIN = Low(Int64);

{$IFDEF WINDOWS}
const
  W_NO_ERROR = 0;
  W_INVALID_FILE_SIZE = DWORD($FFFFFFFF);
  W_INVALID_SET_FILE_POINTER = DWORD($FFFFFFFF);
  W_ERROR_ALREADY_EXISTS = 183;
  W_ERROR_USER_MAPPED_FILE = 1224;
{$ENDIF}

{$IFDEF UNIX}
function libc_msync(Addr: Pointer; Length: size_t;
  Flags: LongInt): LongInt; cdecl; external 'c' name 'msync';
function libc_madvise(Addr: Pointer; Length: size_t;
  Advice: LongInt): LongInt; cdecl; external 'c' name 'madvise';
function libc_getpagesize: LongInt; cdecl;
  external 'c' name 'getpagesize';
{$IFDEF LINUX}
function libc_mremap(OldAddress: Pointer; OldSize, NewSize: size_t;
  Flags: LongInt): Pointer; cdecl; external 'c' name 'mremap';
function libc_errno_location: PLongInt; cdecl;
  external 'c' name '__errno_location';
{$ELSE}
function libc_errno_location: PLongInt; cdecl;
  external 'c' name '__error';
{$ENDIF}

const
  MS_SYNC = {$IFDEF LINUX}4{$ELSE}$10{$ENDIF};
  MREMAP_MAYMOVE = 1;

function LibcErrno: Integer;
begin
  { a pointer, as each thread has its own number }
  Result := libc_errno_location^;
end;
{$ENDIF}

{ ---- errors ---- }

function ErrnoText(Code: Integer): string;
begin
  { the texts that Python shows, the same on all systems }
  case Code of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    9: Result := 'Bad file descriptor';
    12: Result := 'Cannot allocate memory';
    13: Result := 'Permission denied';
    16: Result := 'Device or resource busy';
    19: Result := 'No such device';
    22: Result := 'Invalid argument';
    27: Result := 'File too large';
    28: Result := 'No space left on device';
  else
    Result := SysErrorMessage(Code);
  end;
end;

constructor EMmapError.CreateErrno(AErrno: Integer);
begin
  inherited CreateFmt('[Errno %d] %s', [AErrno, ErrnoText(AErrno)]);
  Errno := AErrno;
end;

constructor EMmapError.CreateWin(AWinError: Integer);
var
  S: string;
begin
  S := SysErrorMessage(AWinError);
  { CPython drops the trailing CR/LF and dots of FormatMessage }
  while (S <> '') and (S[Length(S)] in [#13, #10, '.', ' ']) do
    SetLength(S, Length(S) - 1);
  inherited CreateFmt('[WinError %d] %s', [AWinError, S]);
  WinError := AWinError;
end;

function MmapExcName(E: Exception): string;
begin
  if E is EMmapError then
  begin
    { some numbers have an error class of their own }
    case EMmapError(E).Errno of
      1, 13: Exit('PermissionError');
      2: Exit('FileNotFoundError');
      17: Exit('FileExistsError');
      20: Exit('NotADirectoryError');
      21: Exit('IsADirectoryError');
    end;
    Exit('OSError');
  end;
  if E is EMmapValueError then Exit('ValueError');
  if E is EMmapTypeError then Exit('TypeError');
  if E is EMmapIndexError then Exit('IndexError');
  if E is EMmapOverflowError then Exit('OverflowError');
  if E is EMmapBufferError then Exit('BufferError');
  if E is EMmapSystemError then Exit('SystemError');
  Result := E.ClassName;
end;

{ ---- page size ---- }

{$IFDEF WINDOWS}
function PAGESIZE: Int64;
var
  SI: TSystemInfo;
begin
  SI := Default(TSystemInfo);
  GetSystemInfo(SI);
  Result := SI.dwPageSize;
end;

function ALLOCATIONGRANULARITY: Int64;
var
  SI: TSystemInfo;
begin
  SI := Default(TSystemInfo);
  GetSystemInfo(SI);
  Result := SI.dwAllocationGranularity;
end;
{$ELSE}
function PAGESIZE: Int64;
begin
  Result := libc_getpagesize;
end;

function ALLOCATIONGRANULARITY: Int64;
begin
  Result := libc_getpagesize;
end;
{$ENDIF}

{ ---- object lifetime ---- }

destructor TMmap.Destroy;
begin
  {$IFDEF WINDOWS}
  if FData <> nil then
    UnmapViewOfFile(FData);
  if FMapHandle <> 0 then
    CloseHandle(FMapHandle);
  { this is a copy of the handle, so it is ours to close }
  if FFileHandle <> INVALID_HANDLE_VALUE then
    CloseHandle(FFileHandle);
  {$ELSE}
  if FFd >= 0 then
    FpClose(FFd);
  if FData <> nil then
    FpMunmap(FData, size_t(FSize));
  {$ENDIF}
  inherited Destroy;
end;

procedure TMmap.Close;
{$IFDEF WINDOWS}
var
  MapHandle, FileHandle: THandle;
  Data: PByte;
begin
  { somebody still holds a pointer into the memory }
  if FExports > 0 then
    raise EMmapBufferError.Create(
      'cannot close exported pointers exist');
  { first mark it as closed, then let go }
  MapHandle := FMapHandle;
  FileHandle := FFileHandle;
  Data := FData;
  FMapHandle := 0;
  FFileHandle := INVALID_HANDLE_VALUE;
  FData := nil;
  if Data <> nil then
    UnmapViewOfFile(Data);
  if MapHandle <> 0 then
    CloseHandle(MapHandle);
  if FileHandle <> INVALID_HANDLE_VALUE then
    CloseHandle(FileHandle);
end;
{$ELSE}
var
  Fd: LongInt;
  Data: PByte;
begin
  { somebody still holds a pointer into the memory }
  if FExports > 0 then
    raise EMmapBufferError.Create(
      'cannot close exported pointers exist');
  { first mark it as closed, then let go }
  Fd := FFd;
  Data := FData;
  FFd := -1;
  FData := nil;
  if 0 <= Fd then
    FpClose(Fd);
  if Data <> nil then
    FpMunmap(Data, size_t(FSize));
end;
{$ENDIF}

procedure TMmap.CheckValid;
begin
  {$IFDEF WINDOWS}
  if FMapHandle = 0 then
  {$ELSE}
  if FData = nil then
  {$ENDIF}
    raise EMmapValueError.Create('mmap closed or invalid');
end;

{ ---- reading ---- }

function TMmap.ReadByte: Integer;
begin
  CheckValid;
  if FPos >= FSize then
    raise EMmapValueError.Create('read byte out of range');
  Result := FData[FPos];
  Inc(FPos);
end;

function TMmap.ReadLine: TByteArray;
var
  Remaining, I, Eol: Int64;
begin
  CheckValid;
  Result := nil;
  { the place can lie behind the end after a change of size }
  if FPos < FSize then
    Remaining := FSize - FPos
  else
    Remaining := 0;
  if Remaining = 0 then
    Exit;
  Eol := -1;
  for I := FPos to FSize - 1 do
    { look for the end of the line }
    if FData[I] = 10 then
    begin
      Eol := I;
      Break;
    end;
  { the last line may have no end }
  if Eol < 0 then
    Eol := FSize
  else
    Inc(Eol); { advance past newline }
  SetLength(Result, Eol - FPos);
  if Eol > FPos then
    System.Move(FData[FPos], Result[0], Eol - FPos);
  FPos := FPos + (Eol - FPos);
end;

function TMmap.Read: TByteArray;
begin
  Result := Read(PY_SSIZE_T_MAX);
end;

function TMmap.Read(NumBytes: Int64): TByteArray;
var
  Remaining: Int64;
begin
  CheckValid;
  { silently 'adjust' out-of-range requests }
  if FPos < FSize then
    Remaining := FSize - FPos
  else
    Remaining := 0;
  if (NumBytes < 0) or (NumBytes > Remaining) then
    NumBytes := Remaining;
  Result := nil;
  SetLength(Result, NumBytes);
  if NumBytes > 0 then
    System.Move(FData[FPos], Result[0], NumBytes);
  FPos := FPos + NumBytes;
end;

{ _PyBytes_Find / _PyBytes_ReverseFind over data[start:end] }
function TMmap.GFind(const Sub: TByteArray; Start, Stop: Int64;
  Reverse: Boolean): Int64;
var
  N, M, I: Int64;
begin
  CheckValid;
  { negative places count from the end }
  if Start < 0 then
    Start := Start + FSize;
  if Start < 0 then
    Start := 0
  else if Start > FSize then
    Start := FSize;
  if Stop < 0 then
    Stop := Stop + FSize;
  if Stop < 0 then
    Stop := 0
  else if Stop > FSize then
    Stop := FSize;
  CheckValid;
  { an empty range holds nothing }
  if Stop < Start then
    Exit(-1);
  N := Stop - Start;
  { the text is longer than the range }
  M := Length(Sub);
  if M > N then
    Exit(-1);
  { the last place first }
  if Reverse then
  begin
    for I := N - M downto 0 do
      { an empty text is found at once }
      if (M = 0) or CompareMem(@FData[Start + I], @Sub[0], M) then
        Exit(Start + I);
  end
  else
    for I := 0 to N - M do
      if (M = 0) or CompareMem(@FData[Start + I], @Sub[0], M) then
        Exit(Start + I);
  Result := -1;
end;

function TMmap.Find(const Sub: TByteArray): Int64;
begin
  CheckValid;
  Result := GFind(Sub, FPos, FSize, False);
end;

function TMmap.Find(const Sub: TByteArray; Start: Int64): Int64;
begin
  CheckValid;
  Result := GFind(Sub, Start, FSize, False);
end;

function TMmap.Find(const Sub: TByteArray; Start, Stop: Int64): Int64;
begin
  Result := GFind(Sub, Start, Stop, False);
end;

function TMmap.RFind(const Sub: TByteArray): Int64;
begin
  CheckValid;
  Result := GFind(Sub, FPos, FSize, True);
end;

function TMmap.RFind(const Sub: TByteArray; Start: Int64): Int64;
begin
  CheckValid;
  Result := GFind(Sub, Start, FSize, True);
end;

function TMmap.RFind(const Sub: TByteArray; Start, Stop: Int64): Int64;
begin
  Result := GFind(Sub, Start, Stop, True);
end;

procedure TMmap.IsWritable;
begin
  { only this kind cannot be written }
  if FAccess <> ACCESS_READ then
    Exit;
  raise EMmapTypeError.Create('mmap can''t modify a readonly memory map.');
end;

procedure TMmap.IsResizeable;
begin
  if FExports > 0 then
    raise EMmapBufferError.Create(
      'mmap can''t resize with extant buffers exported.');
  { the other kinds do not belong to the size of the file }
  if (FAccess = ACCESS_WRITE) or (FAccess = ACCESS_DEFAULT) then
    Exit;
  raise EMmapTypeError.Create(
    'mmap can''t resize a readonly or copy-on-write memory map.');
end;

{ ---- writing ---- }

function TMmap.Write(const Data: TByteArray): Int64;
begin
  CheckValid;
  IsWritable;
  { it never grows by writing }
  if (FPos > FSize) or (FSize - FPos < Length(Data)) then
    raise EMmapValueError.Create('data out of range');
  CheckValid;
  if Length(Data) > 0 then
    System.Move(Data[0], FData[FPos], Length(Data));
  FPos := FPos + Length(Data);
  Result := Length(Data);
end;

procedure TMmap.WriteByte(Value: Int64);
begin
  CheckValid;
  { a value that does not fit is an error, it is not cut }
  { the "b" format: an unsigned char }
  if Value < 0 then
    raise EMmapOverflowError.Create(
      'unsigned byte integer is less than minimum');
  if Value > 255 then
    raise EMmapOverflowError.Create(
      'unsigned byte integer is greater than maximum');
  IsWritable;
  CheckValid;
  if FPos < FSize then
  begin
    FData[FPos] := Byte(Value);
    Inc(FPos);
  end
  else
    raise EMmapValueError.Create('write byte out of range');
end;

{ ---- size and resize ---- }

function TMmap.Size: Int64;
{$IFDEF WINDOWS}
var
  Low, High, Error: DWORD;
begin
  CheckValid;
  if FFileHandle <> INVALID_HANDLE_VALUE then
  begin
    High := 0;
    { the size comes in two halves }
    Low := GetFileSize(FFileHandle, @High);
    if Low = W_INVALID_FILE_SIZE then
    begin
      { this number is also a valid half, so ask for the error }
      Error := GetLastError;
      if Error <> W_NO_ERROR then
        raise EMmapError.CreateWin(Error);
    end;
    Result := (Int64(High) shl 32) + Low;
  end
  else
    { without a file only the memory counts }
    Result := FSize;
end;
{$ELSE}
var
  St: BaseUnix.Stat;
begin
  CheckValid;
  { the size of the file, not of the part in memory }
  St := Default(BaseUnix.Stat);
  if FpFstat(FFd, St) = -1 then
    raise EMmapError.CreateErrno(FpGetErrno);
  Result := St.st_size;
end;
{$ENDIF}

procedure TMmap.Resize(NewSize: Int64);
{$IFDEF WINDOWS}
var
  Error, FileResizeError: DWORD;
  OldData: PByte;
  Off, MaxSize: Int64;
  Tag: PWideChar;
  Lo: LongInt;
  Hi: LongInt;
begin
  CheckValid;
  IsResizeable;
  { the end must still fit into 64 bits }
  if (NewSize < 0) or (PY_SSIZE_T_MAX - NewSize < FOffset) then
    raise EMmapValueError.Create('new size out of range');
  Error := 0;
  FileResizeError := 0;
  OldData := FData;
  Off := FOffset;
  MaxSize := FOffset + NewSize;
  if FHasTag then
    Tag := PWideChar(FTagName)
  else
    Tag := nil;
  { close the file mapping }
  CloseHandle(FMapHandle);
  { if the file mapping still exists, it cannot be resized. }
  if FHasTag then
  begin
    FMapHandle := OpenFileMappingW(FILE_MAP_WRITE, False, Tag);
    if FMapHandle <> 0 then
      raise EMmapError.CreateWin(W_ERROR_USER_MAPPED_FILE);
  end
  else
    FMapHandle := 0;
  { if it's not the paging file, unmap the view and resize the file }
  if FFileHandle <> INVALID_HANDLE_VALUE then
  begin
    if not UnmapViewOfFile(FData) then
      raise EMmapError.CreateWin(GetLastError);
    FData := nil;
    { resize the file }
    Hi := LongInt(MaxSize shr 32);
    Lo := LongInt(MaxSize and $FFFFFFFF);
    if ((SetFilePointer(FFileHandle, Lo, @Hi, FILE_BEGIN) =
      W_INVALID_SET_FILE_POINTER) and (GetLastError <> W_NO_ERROR)) or
      not SetEndOfFile(FFileHandle) then
    begin
      { resizing failed. try to remap the file }
      FileResizeError := GetLastError;
      MaxSize := FSize;
      NewSize := FSize;
    end;
  end;
  { create a new file mapping and map a new view }
  FMapHandle := CreateFileMappingW(FFileHandle, nil, PAGE_READWRITE,
    DWORD(MaxSize shr 32), DWORD(MaxSize and $FFFFFFFF), Tag);
  { there can be news even when it worked }
  Error := GetLastError;
  if Error = W_ERROR_ALREADY_EXISTS then
  begin
    CloseHandle(FMapHandle);
    FMapHandle := 0;
  end
  { now show it in memory again }
  else if FMapHandle <> 0 then
  begin
    FData := MapViewOfFile(FMapHandle, FILE_MAP_WRITE,
      DWORD(Off shr 32), DWORD(Off and $FFFFFFFF), PtrUInt(NewSize));
    if FData <> nil then
    begin
      { copy the old view if using the paging file }
      if FFileHandle = INVALID_HANDLE_VALUE then
      begin
        if FSize < NewSize then
          System.Move(OldData^, FData^, FSize)
        else
          System.Move(OldData^, FData^, NewSize);
        if not UnmapViewOfFile(OldData) then
          Error := GetLastError;
      end;
      FSize := NewSize;
    end
    else
    begin
      Error := GetLastError;
      CloseHandle(FMapHandle);
      FMapHandle := 0;
    end;
  end;
  if Error <> 0 then
    raise EMmapError.CreateWin(Error);
  { the resize itself may have failed although a mapping is back }
  if FileResizeError <> 0 then
    raise EMmapError.CreateWin(FileResizeError);
end;
{$ELSE}
{$IFDEF LINUX}
var
  NewMap: Pointer;
{$ENDIF}
begin
  CheckValid;
  IsResizeable;
  { the end must still fit into 64 bits }
  if (NewSize < 0) or (PY_SSIZE_T_MAX - NewSize < FOffset) then
    raise EMmapValueError.Create('new size out of range');
  {$IFNDEF LINUX}
  raise EMmapSystemError.Create('mmap: resizing not available--no mremap()');
  {$ELSE}
  { first the file, then the memory }
  if (FFd <> -1) and (FpFtruncate(FFd, FOffset + NewSize) = -1) then
    raise EMmapError.CreateErrno(FpGetErrno);
  NewMap := libc_mremap(FData, size_t(FSize), size_t(NewSize),
    { the memory may move to another place }
    MREMAP_MAYMOVE);
  if NewMap = Pointer(PtrInt(-1)) then
    raise EMmapError.CreateErrno(LibcErrno);
  FData := NewMap;
  FSize := NewSize;
  {$ENDIF}
end;
{$ENDIF}

function TMmap.Tell: Int64;
begin
  CheckValid;
  Result := FPos;
end;

procedure TMmap.Flush;
begin
  Flush(0, FSize);
end;

procedure TMmap.Flush(Offset: Int64);
begin
  Flush(Offset, FSize);
end;

procedure TMmap.Flush(Offset, Size: Int64);
begin
  CheckValid;
  if (Size < 0) or (Offset < 0) or (FSize - Offset < Size) then
    raise EMmapValueError.Create('flush values out of range');
  { nothing to write back }
  if (FAccess = ACCESS_READ) or (FAccess = ACCESS_COPY) then
    Exit;
  {$IFDEF WINDOWS}
  if not FlushViewOfFile(FData + Offset, PtrUInt(Size)) then
    raise EMmapError.CreateWin(GetLastError);
  {$ELSE}
  if libc_msync(FData + Offset, size_t(Size), MS_SYNC) = -1 then
    raise EMmapError.CreateErrno(LibcErrno);
  {$ENDIF}
end;

procedure TMmap.Seek(Dist: Int64; How: Integer);
var
  Where: Int64;
begin
  CheckValid;
  case How of
    0: { relative to start }
      Where := Dist;
    1: { relative to current position }
      begin
        { the sum would not fit }
        if (Dist > 0) and (PY_SSIZE_T_MAX - FPos < Dist) then
          raise EMmapValueError.Create('seek out of range');
        Where := FPos + Dist;
      end;
    2: { relative to end }
      begin
        if (Dist > 0) and (PY_SSIZE_T_MAX - FSize < Dist) then
          raise EMmapValueError.Create('seek out of range');
        Where := FSize + Dist;
      end;
  else
    raise EMmapValueError.Create('unknown seek type');
  end;
  { the end itself is allowed }
  if (Where > FSize) or (Where < 0) then
    raise EMmapValueError.Create('seek out of range');
  FPos := Where;
end;

procedure TMmap.Move(Dest, Src, Cnt: Int64);
begin
  CheckValid;
  IsWritable;
  { bounds check the values }
  if (Dest < 0) or (Src < 0) or (Cnt < 0) or
    (FSize - Dest < Cnt) or (FSize - Src < Cnt) then
    raise EMmapValueError.Create(
      'source, destination, or count out of range');
  CheckValid;
  { source and goal may overlap }
  if Cnt > 0 then
    System.Move(FData[Src], FData[Dest], Cnt);
end;

function TMmap.Closed: Boolean;
begin
  {$IFDEF WINDOWS}
  Result := FMapHandle = 0;
  {$ELSE}
  Result := FData = nil;
  {$ENDIF}
end;

function TMmap.EnterContext: TMmap;
begin
  CheckValid;
  Result := Self;
end;

procedure TMmap.ExitContext;
begin
  Close;
end;

function TMmap.Repr: string;
var
  AccessStr: string;
begin
  if Closed then
    Exit('<mmap.mmap closed=True>');
  case FAccess of
    ACCESS_DEFAULT: AccessStr := 'ACCESS_DEFAULT';
    ACCESS_READ: AccessStr := 'ACCESS_READ';
    ACCESS_WRITE: AccessStr := 'ACCESS_WRITE';
  else
    AccessStr := 'ACCESS_COPY';
  end;
  Result := Format('<mmap.mmap closed=False, access=%s, length=%d, ' +
    'pos=%d, offset=%d>', [AccessStr, FSize, FPos, FOffset]);
end;

{$IFDEF UNIX}
procedure TMmap.Madvise(Option: Integer);
begin
  CheckValid;
  Madvise(Option, 0, FSize);
end;

procedure TMmap.Madvise(Option: Integer; Start: Int64);
begin
  CheckValid;
  Madvise(Option, Start, FSize);
end;

procedure TMmap.Madvise(Option: Integer; Start, Length: Int64);
begin
  CheckValid;
  if (Start < 0) or (Start >= FSize) then
    raise EMmapValueError.Create('madvise start out of bounds');
  if Length < 0 then
    raise EMmapValueError.Create('madvise length invalid');
  if PY_SSIZE_T_MAX - Start < Length then
    raise EMmapOverflowError.Create('madvise length too large');
  { never further than the end }
  if Start + Length > FSize then
    Length := FSize - Start;
  CheckValid;
  if libc_madvise(FData + Start, size_t(Length), Option) <> 0 then
    raise EMmapError.CreateErrno(LibcErrno);
end;
{$ENDIF}

{ ---- buffer and sequence protocols ---- }

function TMmap.GetBuffer: PByte;
begin
  CheckValid;
  { while this is above 0 it can neither close nor change its size }
  Inc(FExports);
  Result := FData;
end;

procedure TMmap.ReleaseBuffer;
begin
  Dec(FExports);
end;

function TMmap.Len: Int64;
begin
  CheckValid;
  Result := FSize;
end;

function TMmap.Item(I: Int64): TByteArray;
begin
  CheckValid;
  if (I < 0) or (I >= FSize) then
    raise EMmapIndexError.Create('mmap index out of range');
  Result := nil;
  SetLength(Result, 1);
  Result[0] := FData[I];
end;

function TMmap.GetItem(I: Int64): Integer;
begin
  CheckValid;
  { negative places count from the end }
  if I < 0 then
    I := I + FSize;
  if (I < 0) or (I >= FSize) then
    raise EMmapIndexError.Create('mmap index out of range');
  CheckValid;
  Result := FData[I];
end;

{ PySlice_Unpack: MmapNone stands for None }
procedure SliceUnpack(var Start, Stop, Step: Int64);
begin
  if Step = MmapNone then
    Step := 1
  else
  begin
    if Step = 0 then
      raise EMmapValueError.Create('slice step cannot be zero');
    { the smallest number has no positive partner }
    if Step < -PY_SSIZE_T_MAX then
      Step := -PY_SSIZE_T_MAX;
  end;
  if Start = MmapNone then
  { the end from which it starts depends on the direction }
  begin
    if Step < 0 then
      Start := PY_SSIZE_T_MAX
    else
      Start := 0;
  end;
  if Stop = MmapNone then
  begin
    if Step < 0 then
      Stop := PY_SSIZE_T_MIN
    else
      Stop := PY_SSIZE_T_MAX;
  end;
end;

{ PySlice_AdjustIndices }
function SliceAdjust(Length: Int64; var Start, Stop: Int64;
  Step: Int64): Int64;
begin
  if Start < 0 then
  begin
    Start := Start + Length;
    { still in front of the first byte }
    if Start < 0 then
      { going down it must stop before the first byte }
      if Step < 0 then Start := -1 else Start := 0;
  end
  else if Start >= Length then
    if Step < 0 then Start := Length - 1 else Start := Length;
  if Stop < 0 then
  begin
    Stop := Stop + Length;
    if Stop < 0 then
      if Step < 0 then Stop := -1 else Stop := 0;
  end
  else if Stop >= Length then
    if Step < 0 then Stop := Length - 1 else Stop := Length;
  if Step < 0 then
  begin
    { how many bytes the slice has }
    if Stop < Start then
      Exit((Start - Stop - 1) div (-Step) + 1);
  end
  else if Start < Stop then
    Exit((Stop - Start - 1) div Step + 1);
  Result := 0;
end;

function TMmap.GetSlice(Start, Stop, Step: Int64): TByteArray;
var
  SliceLen, Cur, I: Int64;
begin
  CheckValid;
  SliceUnpack(Start, Stop, Step);
  SliceLen := SliceAdjust(FSize, Start, Stop, Step);
  CheckValid;
  Result := nil;
  if SliceLen <= 0 then
    Exit;
  SetLength(Result, SliceLen);
  { bytes in a row can be copied at once }
  if Step = 1 then
    System.Move(FData[Start], Result[0], SliceLen)
  else
  begin
    Cur := Start;
    for I := 0 to SliceLen - 1 do
    begin
      Result[I] := FData[Cur];
      Cur := Cur + Step;
    end;
  end;
end;

procedure TMmap.SetItem(I: Int64; Value: Int64);
begin
  CheckValid;
  IsWritable;
  { negative places count from the end }
  if I < 0 then
    I := I + FSize;
  if (I < 0) or (I >= FSize) then
    raise EMmapIndexError.Create('mmap index out of range');
  if (Value < 0) or (Value > 255) then
    raise EMmapValueError.Create(
      'mmap item value must be in range(0, 256)');
  CheckValid;
  FData[I] := Byte(Value);
end;

procedure TMmap.SetSlice(Start, Stop, Step: Int64; const Data: TByteArray);
var
  SliceLen, Cur, I: Int64;
begin
  CheckValid;
  IsWritable;
  SliceUnpack(Start, Stop, Step);
  SliceLen := SliceAdjust(FSize, Start, Stop, Step);
  { the size cannot change, so both must be equal }
  if Length(Data) <> SliceLen then
    raise EMmapIndexError.Create('mmap slice assignment is wrong size');
  CheckValid;
  if SliceLen = 0 then
    Exit;
  { bytes in a row can be copied at once }
  if Step = 1 then
    System.Move(Data[0], FData[Start], SliceLen)
  else
  begin
    Cur := Start;
    for I := 0 to SliceLen - 1 do
    begin
      FData[Cur] := Data[I];
      Cur := Cur + Step;
    end;
  end;
end;

procedure TMmap.DelItem(I: Int64);
begin
  CheckValid;
  IsWritable;
  if I < 0 then
    I := I + FSize;
  { first the place, as Python does, then the real reason }
  if (I < 0) or (I >= FSize) then
    raise EMmapIndexError.Create('mmap index out of range');
  raise EMmapTypeError.Create('mmap doesn''t support item deletion');
end;

procedure TMmap.DelSlice(Start, Stop, Step: Int64);
begin
  CheckValid;
  IsWritable;
  SliceUnpack(Start, Stop, Step);
  { only for its errors }
  SliceAdjust(FSize, Start, Stop, Step);
  raise EMmapTypeError.Create('mmap object doesn''t support slice deletion');
end;

function TMmap.AccessCode: Integer;
begin
  Result := FAccess;
end;

{ ---- construction ---- }

{$IFDEF UNIX}
constructor TMmap.Create(FileNo: PtrInt; Length: Int64; Flags: Integer;
  Prot: Integer; Access: Integer; Offset: Int64);
begin
  { so that the destructor does not close file 0 after an error }
  FFd := -1;
  inherited Create;
  InitUnix(FileNo, Length, Flags, Prot, Access, Offset);
end;

constructor TMmap.CreateAccess(FileNo: PtrInt; Length: Int64;
  Access: Integer; Offset: Int64);
begin
  FFd := -1;
  inherited Create;
  InitUnix(FileNo, Length, MAP_SHARED, PROT_WRITE or PROT_READ, Access,
    Offset);
end;

procedure TMmap.InitUnix(FileNo: PtrInt; MapSize: Int64;
  Flags, Prot, Access: Integer; Offset: Int64);
var
  Status: BaseUnix.Stat;
  FstatResult: LongInt;
  Fd: LongInt;
  Data: Pointer;
begin
  Fd := LongInt(FileNo);
  { stays -1 when there is no file }
  FstatResult := -1;
  if MapSize < 0 then
    raise EMmapOverflowError.Create('memory mapped length must be positive');
  if Offset < 0 then
    raise EMmapOverflowError.Create('memory mapped offset must be positive');
  { one way to say it, or the other, but not both }
  if (Access <> ACCESS_DEFAULT) and
    ((Flags <> MAP_SHARED) or (Prot <> (PROT_WRITE or PROT_READ))) then
    raise EMmapValueError.Create(
      'mmap can''t specify both access and flags, prot.');
  case Access of
    ACCESS_READ:
      begin
        Flags := MAP_SHARED;
        Prot := PROT_READ;
      end;
    ACCESS_WRITE:
      begin
        Flags := MAP_SHARED;
        Prot := PROT_READ or PROT_WRITE;
      end;
    ACCESS_COPY:
      begin
        Flags := MAP_PRIVATE;
        Prot := PROT_READ or PROT_WRITE;
      end;
    ACCESS_DEFAULT:
      { map prot to access type }
      if ((Prot and PROT_READ) <> 0) and ((Prot and PROT_WRITE) <> 0) then
        { ACCESS_DEFAULT }
      else if (Prot and PROT_WRITE) <> 0 then
        Access := ACCESS_WRITE
      else
        Access := ACCESS_READ;
  else
    raise EMmapValueError.Create('mmap invalid access parameter.');
  end;

  Status := Default(BaseUnix.Stat);
  { -1 means no file }
  if Fd <> -1 then
    FstatResult := FpFstat(Fd, Status);

  { only a real file has a size that can be tested }
  if (Fd <> -1) and (FstatResult = 0) and fpS_ISREG(Status.st_mode) then
  begin
    { 0 means up to the end of the file }
    if MapSize = 0 then
    begin
      if Status.st_size = 0 then
        raise EMmapValueError.Create('cannot mmap an empty file');
      if Offset >= Status.st_size then
        raise EMmapValueError.Create('mmap offset is greater than file size');
      MapSize := Status.st_size - Offset;
    end
    else if (Offset > Status.st_size) or
      (Status.st_size - Offset < MapSize) then
      raise EMmapValueError.Create('mmap length is greater than file size');
  end;
  FData := nil;
  FSize := MapSize;
  FPos := 0;
  FExports := 0;
  FOffset := Offset;
  if Fd = -1 then
  begin
    FFd := -1;
    { Assume the caller wants to map anonymous memory. }
    Flags := Flags or MAP_ANONYMOUS;
  end
  else
  begin
    { a copy, so the caller may close the file }
    FFd := FpDup(Fd);
    if FFd = -1 then
      raise EMmapError.CreateErrno(FpGetErrno);
  end;

  Data := FpMmap(nil, size_t(MapSize), Prot, Flags, Fd, Offset);
  { -1 means an error }
  if Data = Pointer(PtrInt(-1)) then
    raise EMmapError.CreateErrno(FpGetErrno);
  FData := Data;
  FAccess := Access;
end;

constructor TMmap.CreateMapped(Stream: TStream; ALength: Int64;
  Prot: Integer; Flags: Integer; Offset: Int64);
var
  Fd: PtrInt;
begin
  { so that the destructor does not close file 0 after an error }
  FFd := -1;
  { no file wanted }
  if (Stream = nil) or ((Flags and MAP_ANONYMOUS) <> 0) then
    Fd := -1
  else if Stream is THandleStream then
    Fd := THandleStream(Stream).Handle
  else
    raise EMmapTypeError.Create('mmap requires a file stream (fileno)');
  Create(Fd, ALength, Flags, Prot, ACCESS_DEFAULT, Offset);
end;
{$ENDIF}

{$IFDEF WINDOWS}
constructor TMmap.Create(FileNo: PtrInt; Length: Int64;
  const TagName: UnicodeString; Access: Integer; Offset: Int64);
begin
  { so that the destructor closes nothing after an error }
  FFileHandle := INVALID_HANDLE_VALUE;
  inherited Create;
  InitWindows(FileNo, Length, TagName, Access, Offset);
end;

constructor TMmap.CreateAccess(FileNo: PtrInt; Length: Int64;
  Access: Integer; Offset: Int64);
begin
  FFileHandle := INVALID_HANDLE_VALUE;
  inherited Create;
  InitWindows(FileNo, Length, '', Access, Offset);
end;

procedure TMmap.InitWindows(FileNo: PtrInt; MapSize: Int64;
  const TagName: UnicodeString; Access: Integer; Offset: Int64);
var
  TotalSize: Int64;
  OffHi, OffLo, SizeHi, SizeLo: DWORD;
  DwErr: DWORD;
  Fh: THandle;
  FlProtect, DwDesiredAccess: DWORD;
  Low, High: DWORD;
  Tag: PWideChar;
begin
  Fh := 0;
  { what the memory allows, and what this view wants }
  case Access of
    ACCESS_READ:
      begin
        FlProtect := PAGE_READONLY;
        DwDesiredAccess := FILE_MAP_READ;
      end;
    ACCESS_DEFAULT, ACCESS_WRITE:
      begin
        FlProtect := PAGE_READWRITE;
        DwDesiredAccess := FILE_MAP_WRITE;
      end;
    ACCESS_COPY:
      begin
        FlProtect := PAGE_WRITECOPY;
        DwDesiredAccess := FILE_MAP_COPY;
      end;
  else
    raise EMmapValueError.Create('mmap invalid access parameter.');
  end;
  if MapSize < 0 then
    raise EMmapOverflowError.Create('memory mapped length must be positive');
  if Offset < 0 then
    raise EMmapOverflowError.Create('memory mapped offset must be positive');

  { -1 and 0 both mean an anonymous mapping }
  if (FileNo <> -1) and (FileNo <> 0) then
  begin
    Fh := THandle(FileNo);
    { Win9x appears to need us seeked to zero }
    SetFilePointer(Fh, 0, nil, FILE_BEGIN);
  end;

  FData := nil;
  FFileHandle := INVALID_HANDLE_VALUE;
  FMapHandle := 0;
  FHasTag := False;
  FOffset := Offset;

  if Fh <> 0 then
  begin
    { duplicate the handle, so the caller can close it on us }
    if not DuplicateHandle(GetCurrentProcess, Fh, GetCurrentProcess,
      @FFileHandle, 0, False, DUPLICATE_SAME_ACCESS) then
    begin
      DwErr := GetLastError;
      { nothing to close }
      FFileHandle := INVALID_HANDLE_VALUE;
      raise EMmapError.CreateWin(DwErr);
    end;
    { 0 means up to the end of the file }
    if MapSize = 0 then
    begin
      High := 0;
      Low := GetFileSize(Fh, @High);
      { this number is also a valid half, so ask for the error }
      if Low = W_INVALID_FILE_SIZE then
      begin
        DwErr := GetLastError;
        if DwErr <> W_NO_ERROR then
          raise EMmapError.CreateWin(DwErr);
      end;
      TotalSize := (Int64(High) shl 32) + Low;
      if TotalSize = 0 then
        raise EMmapValueError.Create('cannot mmap an empty file');
      if Offset >= TotalSize then
        raise EMmapValueError.Create('mmap offset is greater than file size');
      FSize := TotalSize - Offset;
    end
    else
    begin
      FSize := MapSize;
      TotalSize := Offset + MapSize;
    end;
  end
  else
  begin
    FSize := MapSize;
    TotalSize := Offset + MapSize;
  end;

  FPos := 0;
  FExports := 0;
  { a name lets other programs open the same memory }
  if TagName <> '' then
  begin
    FTagName := TagName;
    FHasTag := True;
    Tag := PWideChar(FTagName);
  end
  else
    Tag := nil;

  FAccess := Access;
  { the calls take 64 bits in two halves }
  SizeHi := DWORD(TotalSize shr 32);
  SizeLo := DWORD(TotalSize and $FFFFFFFF);
  OffHi := DWORD(Offset shr 32);
  OffLo := DWORD(Offset and $FFFFFFFF);
  FMapHandle := CreateFileMappingW(FFileHandle, nil, FlProtect, SizeHi,
    SizeLo, Tag);
  if FMapHandle <> 0 then
  begin
    FData := MapViewOfFile(FMapHandle, DwDesiredAccess, OffHi, OffLo,
      PtrUInt(FSize));
    if FData <> nil then
      Exit;
    DwErr := GetLastError;
    CloseHandle(FMapHandle);
    FMapHandle := 0;
  end
  else
    { ask at once, before another call changes it }
    DwErr := GetLastError;
  raise EMmapError.CreateWin(DwErr);
end;
{$ENDIF}

{ ---- earlier entry points ---- }

constructor TMmap.CreateFromFile(const FileName: string; ALength: Int64;
  Access: Integer; Offset: Int64);
var
  H: THandle;
  Err: Integer;
begin
  {$IFDEF UNIX}FFd := -1;{$ELSE}FFileHandle := INVALID_HANDLE_VALUE;{$ENDIF}
  { only ask for the rights that are needed }
  if Access = ACCESS_READ then
    H := FileOpen(FileName, fmOpenRead or fmShareDenyNone)
  else
    H := FileOpen(FileName, fmOpenReadWrite or fmShareDenyNone);
  if H = THandle(-1) then
  begin
    Err := GetLastOSError;
    {$IFDEF WINDOWS}
    raise EMmapError.CreateWin(Err);
    {$ELSE}
    raise EMmapError.CreateErrno(Err);
    {$ENDIF}
  end;
  { the map has a copy of the handle, so this one can go }
  try
    CreateAccess(PtrInt(H), ALength, Access, Offset);
  finally
    FileClose(H);
  end;
end;

constructor TMmap.CreateFromStream(Stream: TStream; ALength: Int64;
  Access: Integer; Offset: Int64);
begin
  if not (Stream is THandleStream) then
    raise EMmapTypeError.Create('mmap requires a file stream (fileno)');
  CreateAccess(PtrInt(THandleStream(Stream).Handle), ALength, Access,
    Offset);
end;

constructor TMmap.CreateAnonymous(ALength: Int64; Access: Integer);
begin
  {$IFDEF UNIX}FFd := -1;{$ELSE}FFileHandle := INVALID_HANDLE_VALUE;{$ENDIF}
  CreateAccess(-1, ALength, Access, 0);
end;

end.
