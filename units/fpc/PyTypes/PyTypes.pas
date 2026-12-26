unit PyTypes;

{ PyTypes - shared dynamic-array types for the FPC reference units.

  Single canonical definitions so that e.g. Statistics.TDoubleArray,
  MathX.TDoubleArray and PyTypes.TDoubleArray are one identical type
  (aliases), not merely look-alike declarations. Units re-export these
  under their historical names via `TDoubleArray = PyTypes.TDoubleArray;`
  so existing qualified names keep working while values move freely
  between units (including `var` parameters and SysUtils results such
  as `'a b'.Split(' ')`).

  On Windows it also holds the shared Win32 helpers that follow CPython
  3.12's behaviour there (os.stat, OSError texts, errno mapping), so the
  units that need them do not each carry a copy.

  Original infrastructure (MIT); not derived from CPython source. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  { Canonical generic dynamic array: the concrete aliases below are
    defined via it. (Heap/Bisect declare local generic array types
    because FPC 3.2.2 cannot parse qualified specializations in
    signatures; those are structurally identical - see their
    headers and interop tests.) }
  generic TGenArray<T> = array of T;

  TByteArray = specialize TGenArray<Byte>;
  TDoubleArray = specialize TGenArray<Double>;
  TIntArray = specialize TGenArray<Integer>;
  TInt64Array = specialize TGenArray<Int64>;
  TUInt64Array = specialize TGenArray<UInt64>;
  { Identical to SysUtils.TStringArray, so Split results and helpers
    taking TStringArray interchange. }
  TStringArray = SysUtils.TStringArray;

  { Shared growable string builder: single buffer, capacity doubles
    when full, appends via Move. Used by Json dump and FormatX. }
  TStringBuilder = record
    Buf: array of Char;
    Len: Integer;
  end;

  { the names of characters: '' and -1 for one that has none }
  TCharNameFunc = function(Cp: Integer): string;
  TCharLookupFunc = function(const AName: string): Integer;

var
  { unicodedata's names for the \N escapes and "namereplace", set by the
    unit UnicodeDataX when the program uses it; nil without it }
  CharNameHook: TCharNameFunc = nil;
  CharLookupHook: TCharLookupFunc = nil;

{ Locale-invariant float settings (decimal separator '.', no thousands
  separator), computed once and cached. }
function InvariantFloatSettings: TFormatSettings;

procedure SBInit(var B: TStringBuilder);
function SBCreate: TStringBuilder;
procedure SBAppend(var B: TStringBuilder; const S: string);
procedure SBAppendChar(var B: TStringBuilder; C: Char);
procedure SBReset(var B: TStringBuilder);
function SBLength(const B: TStringBuilder): Integer;
function SBToString(const B: TStringBuilder): string;

{$IFDEF WINDOWS}
type
  { os.stat_result as CPython 3.12 fills it on Windows
    (Modules/posixmodule.c win32_xstat_impl / attributes_to_mode). }
  TPyWinStat = record
    Mode: Cardinal;     { S_IFDIR|0o555/0o777 or S_IFREG|0o444/0o666;
                          S_IFLNK for lstat of a symlink }
    Ino, Dev: QWord;    { file index, volume serial number }
    Nlink: Cardinal;
    Size: QWord;
    Attributes: Cardinal;
    { nanoseconds since the Unix epoch (100 ns resolution); CtimeNs is
      the creation time, as st_ctime is on Windows in 3.12 }
    AtimeNs, MtimeNs, CtimeNs: Int64;
  end;

{ os.stat (FollowLinks) / os.lstat. False with Err = GetLastError. }
function PyWinStat(const Path: string; FollowLinks: Boolean;
  out St: TPyWinStat; out Err: Cardinal): Boolean;
{ os.fstat on a Win32 file handle. }
function PyWinHandleStat(H: THandle; out St: TPyWinStat): Boolean;
{ FormatMessage text with CPython's stripping of trailing '.', CR, LF. }
function PyWinErrorText(Code: Cardinal): string;
{ Win32 error -> errno, as the C runtime maps it (PC/errmap.h subset). }
function PyWinErrToErrno(Code: Cardinal): Integer;
{ The MSVC runtime's strerror text for the errnos PyWinErrToErrno gives. }
function PyErrnoText(Errno: Integer): string;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
uses
  Windows;

const
  PW_FILE_READ_ATTRIBUTES = $80;
  PW_FILE_FLAG_BACKUP_SEMANTICS = $02000000;
  PW_FILE_FLAG_OPEN_REPARSE_POINT = $00200000;
  PW_FILE_ATTRIBUTE_REPARSE_POINT = $400;
  PW_IO_REPARSE_TAG_SYMLINK = $A000000C;
  PW_INVALID_FILE_ATTRIBUTES = Cardinal($FFFFFFFF);
  PW_FILETIME_UNIX_EPOCH = 116444736000000000;

{ Declared here so the code does not depend on how a given FPC Windows
  unit declares these (var or pointer parameters). }
function PW_GetFileInformationByHandle(H: THandle;
  out Info: BY_HANDLE_FILE_INFORMATION): LongBool;
  stdcall; external 'kernel32.dll' name 'GetFileInformationByHandle';
function PW_FindFirstFileW(FileName: PWideChar;
  out FD: WIN32_FIND_DATAW): THandle;
  stdcall; external 'kernel32.dll' name 'FindFirstFileW';
function PW_GetFileAttributesW(FileName: PWideChar): Cardinal;
  stdcall; external 'kernel32.dll' name 'GetFileAttributesW';

function FileTimeToUnixNs(const FT: TFileTime): Int64;
begin
  { count from 1970, in steps of 100 ns }
  Result := ((Int64(FT.dwHighDateTime) shl 32) or
    Int64(FT.dwLowDateTime) - PW_FILETIME_UNIX_EPOCH) * 100;
end;

function PyWinHandleStat(H: THandle; out St: TPyWinStat): Boolean;
var
  Info: BY_HANDLE_FILE_INFORMATION;
begin
  FillChar(St, SizeOf(St), 0);
  Result := PW_GetFileInformationByHandle(H, Info);
  if not Result then
    Exit;
  St.Attributes := Info.dwFileAttributes;
  { the bits that Unix would show }
  if (Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
    St.Mode := $4000 or $49
  else
    St.Mode := $8000;
  if (Info.dwFileAttributes and FILE_ATTRIBUTE_READONLY) <> 0 then
    { read only, or read and write, for all }
    St.Mode := St.Mode or $124
  else
    St.Mode := St.Mode or $1B6;
  St.Ino := (QWord(Info.nFileIndexHigh) shl 32) or
    QWord(Info.nFileIndexLow);
  St.Dev := Info.dwVolumeSerialNumber;
  St.Nlink := Info.nNumberOfLinks;
  St.Size := (QWord(Info.nFileSizeHigh) shl 32) or
    QWord(Info.nFileSizeLow);
  St.AtimeNs := FileTimeToUnixNs(Info.ftLastAccessTime);
  St.MtimeNs := FileTimeToUnixNs(Info.ftLastWriteTime);
  St.CtimeNs := FileTimeToUnixNs(Info.ftCreationTime);
end;

function PyWinStat(const Path: string; FollowLinks: Boolean;
  out St: TPyWinStat; out Err: Cardinal): Boolean;
var
  H, FH: THandle;
  FD: WIN32_FIND_DATAW;
  Attr, Flags: Cardinal;
  IsLink: Boolean;
  W: UnicodeString;
begin
  FillChar(St, SizeOf(St), 0);
  Err := 0;
  W := UnicodeString(Path);
  IsLink := False;
  { the link itself is wanted, so see if it is one }
  if not FollowLinks then
  begin
    Attr := PW_GetFileAttributesW(PWideChar(W));
    if Attr = PW_INVALID_FILE_ATTRIBUTES then
    begin
      Err := GetLastError;
      Exit(False);
    end;
    if (Attr and PW_FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
    begin
      { only this call tells the kind of the link }
      FH := PW_FindFirstFileW(PWideChar(W), FD);
      if FH <> INVALID_HANDLE_VALUE then
      begin
        Windows.FindClose(FH);
        IsLink := FD.dwReserved0 = PW_IO_REPARSE_TAG_SYMLINK;
      end;
    end;
  end;
  { also needed to open a directory }
  Flags := PW_FILE_FLAG_BACKUP_SEMANTICS;
  if IsLink then
    { open the link, not the file that it leads to }
    Flags := Flags or PW_FILE_FLAG_OPEN_REPARSE_POINT;
  H := CreateFileW(PWideChar(W), PW_FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, Flags, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := GetLastError;
    Exit(False);
  end;
  try
    Result := PyWinHandleStat(H, St);
    if not Result then
      Err := GetLastError
    { show it as a link }
    else if IsLink then
      St.Mode := (St.Mode and not Cardinal($F000)) or $A000;
  finally
    CloseHandle(H);
  end;
end;

function PyWinErrorText(Code: Cardinal): string;
begin
  Result := SysErrorMessage(Code);
  { without the point and the line end }
  while (Length(Result) > 0) and
    (Result[Length(Result)] in ['.', #13, #10, ' ']) do
    SetLength(Result, Length(Result) - 1);
end;

function PyWinErrToErrno(Code: Cardinal): Integer;
begin
  { Numeric Win32 codes (names in comments) so this does not depend on
    which ERROR_* constants a given FPC Windows unit declares. }
  case Code of
    2, 3, 15, 18, 53, 67, 161, 206:
      { FILE_NOT_FOUND, PATH_NOT_FOUND, INVALID_DRIVE, NO_MORE_FILES,
        BAD_NETPATH, BAD_NET_NAME, BAD_PATHNAME, FILENAME_EXCED_RANGE }
      Result := 2;   { ENOENT }
    4:  { TOO_MANY_OPEN_FILES }
      Result := 24;  { EMFILE }
    5, 16, 19, 32, 33, 65, 82, 83, 108, 132, 158, 167:
      { ACCESS_DENIED, CURRENT_DIRECTORY, WRITE_PROTECT,
        SHARING_VIOLATION, LOCK_VIOLATION, NETWORK_ACCESS_DENIED,
        CANNOT_MAKE, FAIL_I24, DRIVE_LOCKED, SEEK_ON_DEVICE, NOT_LOCKED,
        LOCK_FAILED }
      Result := 13;  { EACCES }
    6, 114, 130:  { INVALID_HANDLE, INVALID_TARGET_HANDLE,
                    DIRECT_ACCESS_HANDLE }
      Result := 9;   { EBADF }
    7, 8, 9, 1816:  { ARENA_TRASHED, NOT_ENOUGH_MEMORY, INVALID_BLOCK,
                      NOT_ENOUGH_QUOTA }
      Result := 12;  { ENOMEM }
    17:  { NOT_SAME_DEVICE }
      Result := 18;  { EXDEV }
    80, 183:  { FILE_EXISTS, ALREADY_EXISTS }
      Result := 17;  { EEXIST }
    145:  { DIR_NOT_EMPTY }
      Result := 41;  { ENOTEMPTY (MSVC numbering) }
    267:  { DIRECTORY }
      Result := 20;  { ENOTDIR }
    109:  { BROKEN_PIPE }
      Result := 32;  { EPIPE }
    39, 112:  { HANDLE_DISK_FULL, DISK_FULL }
      Result := 28;  { ENOSPC }
  else
    Result := 22;    { EINVAL }
  end;
end;

function PyErrnoText(Errno: Integer): string;
begin
  case Errno of
    2: Result := 'No such file or directory';
    9: Result := 'Bad file descriptor';
    12: Result := 'Not enough space';
    13: Result := 'Permission denied';
    17: Result := 'File exists';
    18: Result := 'Cross-device link';
    24: Result := 'Too many open files';
    28: Result := 'No space left on device';
    32: Result := 'Broken pipe';
    41: Result := 'Directory not empty';
  else
    Result := 'Invalid argument';
  end;
end;
{$ENDIF}

var
  _InvariantFS: TFormatSettings;
  _InvariantFSInit: Boolean = False;

function InvariantFloatSettings: TFormatSettings;
begin
  { made once, at the first use }
  if not _InvariantFSInit then
  begin
    _InvariantFS := DefaultFormatSettings;
    _InvariantFS.DecimalSeparator := '.';
    _InvariantFS.ThousandSeparator := #0;
    _InvariantFSInit := True;
  end;
  Result := _InvariantFS;
end;

procedure SBEnsure(var B: TStringBuilder; Extra: Integer);
var
  Cap, Need: Integer;
begin
  Need := B.Len + Extra;
  Cap := Length(B.Buf);
  if Need <= Cap then
    Exit;
  { grow by doubling, so that this is rare }
  if Cap < 16 then
    Cap := 16;
  while Cap < Need do
    Cap := Cap * 2;
  SetLength(B.Buf, Cap);
end;

procedure SBInit(var B: TStringBuilder);
begin
  B.Buf := nil;
  B.Len := 0;
end;

function SBCreate: TStringBuilder;
begin
  Result.Buf := nil;
  Result.Len := 0;
end;

procedure SBAppend(var B: TStringBuilder; const S: string);
begin
  if S = '' then
    Exit;
  SBEnsure(B, Length(S));
  Move(S[1], B.Buf[B.Len], Length(S));
  { the length is kept apart from the room }
  Inc(B.Len, Length(S));
end;

procedure SBAppendChar(var B: TStringBuilder; C: Char);
begin
  SBEnsure(B, 1);
  B.Buf[B.Len] := C;
  Inc(B.Len);
end;

procedure SBReset(var B: TStringBuilder);
begin
  B.Len := 0;  { keep capacity for reuse }
end;

function SBLength(const B: TStringBuilder): Integer;
begin
  Result := B.Len;
end;

function SBToString(const B: TStringBuilder): string;
begin
  Result := '';
  SetLength(Result, B.Len);
  if B.Len > 0 then
    Move(B.Buf[0], Result[1], B.Len);
end;

end.
