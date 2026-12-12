unit Mmap;

{ Mmap - Pascal port of Python's mmap module (subset).

  Behaviour follows the CPython 3.12 mmap module (C
  implementation; semantics and messages probed from real
  CPython 3.12 on 2026-12-11), backed by the operating
  system's mmap/munmap/msync syscalls via BaseUnix.

  Scope: file mappings (read/write/copy access), anonymous
  mappings, raw prot/flags construction, read/readbyte/
  readline/write, seek/tell, slicing, find, flush (msync),
  resize (Linux via mremap; other platforms raise like
  CPython builds without mremap), and close.

  Documented deviations:
  - CPython ValueError/TypeError/OSError/OverflowError
    conditions raise EMmapError with the CPython message
    text (errno-style '[Errno N] ...' where CPython raises
    OSError).
  - Writes beyond the mapping raise EMmapError('data out
    of range') instead of risking SIGBUS.
  - Anonymous mappings work on macOS (CPython's macOS
    build rejects fd=-1 with EBADF; the syscall itself
    accepts MAP_ANONYMOUS there).
  - ACCESS_EXECUTE is not defined (absent in POSIX CPython
    builds); use CreateMapped with PROT_EXEC for execute
    mappings.
  - Seek returns the new position (CPython returns None).
  - Page alignment uses 4096, or 16384 on AArch64. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EMmapError = class(Exception);

const
  ACCESS_DEFAULT = 0;
  ACCESS_READ = 1;
  ACCESS_WRITE = 2;
  ACCESS_COPY = 3;

  PROT_READ = 1;
  PROT_WRITE = 2;
  PROT_EXEC = 4;

  MAP_SHARED = 1;
  MAP_PRIVATE = 2;
  {$IFDEF LINUX}
  MAP_ANONYMOUS = 32;
  MAP_ANON = 32;
  {$ELSE}
  MAP_ANONYMOUS = 4096;
  MAP_ANON = 4096;
  {$ENDIF}

  SEEK_SET = 0;
  SEEK_CUR = 1;
  SEEK_END = 2;

type
  TMmap = class
  private
    FBase: Pointer;
    FLength: Int64;
    FPos: Int64;
    FAccess: Integer;
    FProt: Integer;
    FFlags: Integer;
    FOffset: Int64;
    FFd: Integer;
    FAnonymous: Boolean;
    FClosed: Boolean;
    FOwnedStream: TStream;
    procedure MapInit(Fd: Integer; ALength: Int64;
      AProt, AFlags: Integer; AOffset: Int64;
      AAccess: Integer);
    procedure CheckOpen;
    procedure CheckWritable;
    function ClampSlice(Start, Stop: Int64;
      out S, E: Int64): Boolean;
  public
    constructor CreateFromFile(const FileName: string;
      ALength: Int64 = 0; Access: Integer = ACCESS_READ;
      Offset: Int64 = 0);
    constructor CreateFromStream(Stream: TStream;
      ALength: Int64 = 0; Access: Integer = ACCESS_WRITE;
      Offset: Int64 = 0);
    constructor CreateAnonymous(ALength: Int64;
      Access: Integer = ACCESS_WRITE);
    constructor CreateMapped(Stream: TStream;
      ALength: Int64; Prot: Integer; Flags: Integer;
      Offset: Int64 = 0);
    destructor Destroy; override;
    procedure Close;
    function Closed: Boolean;
    function Size: Int64;
    function Tell: Int64;
    function Seek(Pos: Int64; Whence: Integer = 0): Int64;
    function Read(Count: Int64 = -1): TByteArray;
    function ReadByte: Integer;
    function ReadLine: TByteArray;
    function Write(const Data: TByteArray): Int64;
    function GetSlice(Start: Int64;
      Stop: Int64 = -1): TByteArray;
    procedure SetSlice(Start, Stop: Int64;
      const Data: TByteArray);
    function Find(const Sub: TByteArray;
      Start: Int64 = 0; Stop: Int64 = -1): Int64;
    procedure Flush(Offset: Int64 = 0; Count: Int64 = 0);
    procedure Resize(NewSize: Int64);
    function AccessCode: Integer;
  end;

implementation

uses
  BaseUnix, UnixType;

function libc_msync(Addr: Pointer; Length: NativeUInt;
  Flags: Integer): Integer; cdecl;
  external 'c' name 'msync';

{$IFDEF LINUX}
function libc_mremap(OldAddress: Pointer;
  OldSize, NewSize: NativeUInt;
  Flags: Integer): Pointer; cdecl;
  external 'c' name 'mremap';
{$ENDIF}

function PageSize: Int64;
begin
  {$IFDEF CPUAARCH64}
  Result := 16384;
  {$ELSE}
  Result := 4096;
  {$ENDIF}
end;

procedure RaiseErrno(const Context: string);
var
  Err: Integer;
begin
  Err := GetLastOSError;
  raise EMmapError.Create(Format('[Errno %d] %s',
    [Err, SysErrorMessage(Err)]));
end;

function StreamFd(Stream: TStream): Integer;
begin
  if Stream is TFileStream then
    Result := TFileStream(Stream).Handle
  else
    raise EMmapError.Create(
      'mmap requires a file stream (fileno)');
end;

constructor TMmap.CreateFromFile(const FileName: string;
  ALength: Int64; Access: Integer; Offset: Int64);
var
  Mode: Word;
  Prot, Flags: Integer;
begin
  inherited Create;
  FBase := nil;
  FClosed := False;
  FOwnedStream := nil;
  if Access = ACCESS_READ then
  begin
    Mode := fmOpenRead;
    Prot := PROT_READ;
    Flags := MAP_SHARED;
  end
  else if Access = ACCESS_COPY then
  begin
    Mode := fmOpenReadWrite;
    Prot := PROT_READ or PROT_WRITE;
    Flags := MAP_PRIVATE;
  end
  else
  begin
    Mode := fmOpenReadWrite;
    Prot := PROT_READ or PROT_WRITE;
    Flags := MAP_SHARED;
    if Access = ACCESS_DEFAULT then
      Access := ACCESS_WRITE;
  end;
  try
    FOwnedStream := TFileStream.Create(FileName, Mode);
  except
    on E: Exception do
      raise EMmapError.Create(Format(
        '[Errno 2] %s: ''%s''',
        [SysErrorMessage(2), FileName]));
  end;
  try
    MapInit(StreamFd(FOwnedStream), ALength, Prot, Flags,
      Offset, Access);
  except
    FOwnedStream.Free;
    FOwnedStream := nil;
    raise;
  end;
end;

constructor TMmap.CreateFromStream(Stream: TStream;
  ALength: Int64; Access: Integer; Offset: Int64);
var
  Prot, Flags: Integer;
begin
  inherited Create;
  FBase := nil;
  FClosed := False;
  FOwnedStream := nil;
  if Access = ACCESS_READ then
  begin
    Prot := PROT_READ;
    Flags := MAP_SHARED;
  end
  else if Access = ACCESS_COPY then
  begin
    Prot := PROT_READ or PROT_WRITE;
    Flags := MAP_PRIVATE;
  end
  else
  begin
    Prot := PROT_READ or PROT_WRITE;
    Flags := MAP_SHARED;
    if Access = ACCESS_DEFAULT then
      Access := ACCESS_WRITE;
  end;
  MapInit(StreamFd(Stream), ALength, Prot, Flags, Offset,
    Access);
end;

constructor TMmap.CreateAnonymous(ALength: Int64;
  Access: Integer);
var
  Prot: Integer;
begin
  inherited Create;
  FBase := nil;
  FClosed := False;
  FOwnedStream := nil;
  if Access = ACCESS_READ then
    Prot := PROT_READ
  else
    Prot := PROT_READ or PROT_WRITE;
  MapInit(-1, ALength, Prot,
    MAP_PRIVATE or MAP_ANONYMOUS, 0, Access);
end;

constructor TMmap.CreateMapped(Stream: TStream;
  ALength: Int64; Prot: Integer; Flags: Integer;
  Offset: Int64);
var
  Fd, DerivedAccess: Integer;
begin
  inherited Create;
  FBase := nil;
  FClosed := False;
  FOwnedStream := nil;
  if (Stream = nil) or ((Flags and MAP_ANONYMOUS) <> 0) then
    Fd := -1
  else
    Fd := StreamFd(Stream);
  if (Prot and PROT_WRITE) = 0 then
    DerivedAccess := ACCESS_READ
  else if (Flags and MAP_PRIVATE) <> 0 then
    DerivedAccess := ACCESS_COPY
  else
    DerivedAccess := ACCESS_WRITE;
  MapInit(Fd, ALength, Prot, Flags, Offset, DerivedAccess);
end;

procedure TMmap.MapInit(Fd: Integer; ALength: Int64;
  AProt, AFlags: Integer; AOffset: Int64;
  AAccess: Integer);
var
  St: Stat;
  FileSize, Page, P: Int64;
  Base: Pointer;
begin
  FAccess := AAccess;
  FProt := AProt;
  FFlags := AFlags;
  FOffset := AOffset;
  FFd := Fd;
  FAnonymous := (FFlags and MAP_ANONYMOUS) <> 0;
  FPos := 0;
  FBase := nil;
  if ALength < 0 then
    raise EMmapError.Create(
      'memory mapped length must be positive');
  if AOffset < 0 then
    raise EMmapError.Create(
      'memory mapped offset must be positive');
  Page := PageSize;
  if (AOffset mod Page) <> 0 then
    raise EMmapError.Create('[Errno 22] Invalid argument');
  if not FAnonymous then
  begin
    if FpFstat(Fd, St) <> 0 then
      RaiseErrno('fstat');
    FileSize := St.st_size;
    if ALength = 0 then
    begin
      if FileSize = 0 then
        raise EMmapError.Create(
          'cannot mmap an empty file');
      if AOffset >= FileSize then
        raise EMmapError.Create(
          'mmap length is greater than file size');
      ALength := FileSize - AOffset;
    end
    else if ALength > FileSize - AOffset then
      raise EMmapError.Create(
        'mmap length is greater than file size');
  end
  else if ALength = 0 then
    raise EMmapError.Create('cannot mmap an empty file');
  FLength := ALength;
  Base := FpMmap(nil, NativeUInt(ALength), AProt, AFlags,
    Fd, AOffset);
  if Base = Pointer(PtrInt(-1)) then
    RaiseErrno('mmap');
  FBase := Base;
  P := ALength;
  P := P;
end;

procedure TMmap.CheckOpen;
begin
  if FClosed then
    raise EMmapError.Create('mmap closed or invalid');
end;

procedure TMmap.CheckWritable;
begin
  if (FAccess = ACCESS_READ) or
    ((FProt and PROT_WRITE) = 0) then
    raise EMmapError.Create(
      'mmap can''t modify a readonly memory map.');
end;

function TMmap.Closed: Boolean;
begin
  Result := FClosed;
end;

function TMmap.AccessCode: Integer;
begin
  Result := FAccess;
end;

procedure TMmap.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FBase <> nil then
  begin
    FpMunmap(FBase, NativeUInt(FLength));
    FBase := nil;
  end;
  if FOwnedStream <> nil then
  begin
    FOwnedStream.Free;
    FOwnedStream := nil;
  end;
end;

destructor TMmap.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TMmap.Size: Int64;
begin
  CheckOpen;
  Result := FLength;
end;

function TMmap.Tell: Int64;
begin
  CheckOpen;
  Result := FPos;
end;

function TMmap.Seek(Pos: Int64; Whence: Integer): Int64;
var
  Target: Int64;
begin
  CheckOpen;
  case Whence of
    SEEK_SET: Target := Pos;
    SEEK_CUR: Target := FPos + Pos;
    SEEK_END: Target := FLength + Pos;
  else
    raise EMmapError.Create('[Errno 22] Invalid argument');
  end;
  if (Target < 0) or (Target > FLength) then
    raise EMmapError.Create('seek out of range');
  FPos := Target;
  Result := Target;
end;

function TMmap.Read(Count: Int64): TByteArray;
var
  Remaining, N: Int64;
begin
  CheckOpen;
  Result := nil;
  Remaining := FLength - FPos;
  if Count < 0 then
    N := Remaining
  else
    N := Count;
  if N > Remaining then
    N := Remaining;
  if N <= 0 then
    Exit;
  SetLength(Result, Integer(N));
  Move(PByte(FBase)[FPos], Result[0], Integer(N));
  FPos := FPos + N;
end;

function TMmap.ReadByte: Integer;
begin
  CheckOpen;
  if FPos >= FLength then
    raise EMmapError.Create('read byte out of range');
  Result := PByte(FBase)[FPos];
  Inc(FPos);
end;

function TMmap.ReadLine: TByteArray;
var
  EndPos: Int64;
begin
  CheckOpen;
  EndPos := FPos;
  while (EndPos < FLength) and (PByte(FBase)[EndPos] <> 10) do
    Inc(EndPos);
  if EndPos < FLength then
    Inc(EndPos);
  Result := nil;
  if EndPos > FPos then
  begin
    SetLength(Result, Integer(EndPos - FPos));
    Move(PByte(FBase)[FPos], Result[0],
      Integer(EndPos - FPos));
    FPos := EndPos;
  end;
end;

function TMmap.Write(const Data: TByteArray): Int64;
begin
  CheckOpen;
  CheckWritable;
  if FPos + Length(Data) > FLength then
    raise EMmapError.Create('data out of range');
  if Length(Data) > 0 then
    Move(Data[0], PByte(FBase)[FPos], Length(Data));
  FPos := FPos + Length(Data);
  Result := Length(Data);
end;

function TMmap.ClampSlice(Start, Stop: Int64;
  out S, E: Int64): Boolean;
begin
  S := Start;
  if S < 0 then
    S := S + FLength;
  E := Stop;
  if E < 0 then
    E := E + FLength;
  if S < 0 then
    S := 0;
  if S > FLength then
    S := FLength;
  if E < 0 then
    E := 0;
  if E > FLength then
    E := FLength;
  if E < S then
    E := S;
  Result := True;
end;

function TMmap.GetSlice(Start: Int64;
  Stop: Int64): TByteArray;
var
  S, E: Int64;
begin
  CheckOpen;
  if Stop < 0 then
    ClampSlice(Start, FLength, S, E)
  else
    ClampSlice(Start, Stop, S, E);
  Result := nil;
  if E > S then
  begin
    SetLength(Result, Integer(E - S));
    Move(PByte(FBase)[S], Result[0], Integer(E - S));
  end;
end;

procedure TMmap.SetSlice(Start, Stop: Int64;
  const Data: TByteArray);
var
  S, E: Int64;
begin
  CheckOpen;
  CheckWritable;
  ClampSlice(Start, Stop, S, E);
  if (E - S) <> Length(Data) then
    raise EMmapError.Create(
      'mmap slice assignment is wrong size');
  if Length(Data) > 0 then
    Move(Data[0], PByte(FBase)[S], Length(Data));
end;

function TMmap.Find(const Sub: TByteArray;
  Start: Int64; Stop: Int64): Int64;
var
  Last, I: Integer;
  J: Int64;
  E: Int64;
begin
  CheckOpen;
  Result := -1;
  if Start < 0 then
    Exit;
  if Length(Sub) = 0 then
    Exit(Start);
  if Stop < 0 then
    E := FLength
  else
    E := Stop;
  if E > FLength then
    E := FLength;
  Last := Integer(E - Length(Sub));
  for I := Integer(Start) to Last do
  begin
    J := I;
    if CompareMem(@PByte(FBase)[J], @Sub[0],
      Length(Sub)) then
      Exit(J);
  end;
end;

procedure TMmap.Flush(Offset: Int64; Count: Int64);
var
  Len: Int64;
begin
  CheckOpen;
  if Offset < 0 then
    raise EMmapError.Create('flush values out of range');
  if Count = 0 then
    Len := FLength - Offset
  else
    Len := Count;
  if (Offset > FLength) or (Len < 0) or
    (Offset + Len > FLength) then
    raise EMmapError.Create('flush values out of range');
  if Len = 0 then
    Exit;
  libc_msync(Pointer(PByte(FBase) + Offset),
    NativeUInt(Len), 4);
end;

procedure TMmap.Resize(NewSize: Int64);
{$IFDEF LINUX}
var
  NewBase: Pointer;
  OldLength: Int64;
{$ENDIF}
begin
  CheckOpen;
  if NewSize < 0 then
    raise EMmapError.Create('resize size must be non-negative');
  if (FAccess = ACCESS_READ) or (FAccess = ACCESS_COPY) or
    ((FProt and PROT_WRITE) = 0) then
    raise EMmapError.Create(
      'mmap can''t resize a readonly or copy-on-write memory map.');
  {$IFDEF LINUX}
  if not FAnonymous then
  begin
    if NewSize > FLength then
      FpFtruncate(FFd, FOffset + NewSize);
  end;
  OldLength := FLength;
  NewBase := libc_mremap(FBase, NativeUInt(FLength),
    NativeUInt(NewSize), 1);
  if NewBase = Pointer(PtrInt(-1)) then
    RaiseErrno('mremap');
  FBase := NewBase;
  FLength := NewSize;
  if (not FAnonymous) and (NewSize < OldLength) then
    FpFtruncate(FFd, FOffset + NewSize);
  {$ELSE}
  raise EMmapError.Create(
    'mmap: resizing not available--no mremap()');
  {$ENDIF}
end;

end.
