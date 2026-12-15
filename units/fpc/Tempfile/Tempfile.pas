unit Tempfile;

{ Tempfile - Free Pascal port of Python's tempfile module (subset).

  Translated from CPython Lib/tempfile.py documented behavior
  (3.12 branch, SHA 40533a4): mkstemp/mkdtemp with
  prefix + 8 random chars [a-z0-9] + suffix names from the OS
  entropy source (via Secrets), NamedTemporaryFile as an object
  with a stream, TemporaryDirectory with Cleanup, TemporaryFile
  as an unnamed stream (create + unlink on Unix), gettempdir.

  Adaptations: Python file objects become FPC TFileStream;
  TemporaryDirectory cleanup on destruction is silent (CPython
  warns); delete-on-close is the default for named files as in
  CPython. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ETempfileError = class(EArgumentException);

  TNamedTemporaryFile = class
  private
    FStream: TFileStream;
    FName: string;
    FDeleteOnClose: Boolean;
    FClosed: Boolean;
  public
    constructor Create(const Suffix: string = '';
      const Prefix: string = 'tmp'; const Dir: string = '';
      DeleteOnClose: Boolean = True);
    destructor Destroy; override;
    procedure Close;
    procedure WriteBytes(const Data: TByteArray);
    procedure WriteText(const S: string);
    function ReadAllBytes: TByteArray;
    procedure Flush;
    procedure SeekFromStart(Offset: Int64);
    property Name: string read FName;
    property Stream: TFileStream read FStream;
  end;

  TTemporaryDirectory = class
  private
    FName: string;
    FCleaned: Boolean;
  public
    constructor Create(const Suffix: string = '';
      const Prefix: string = 'tmp'; const Dir: string = '');
    destructor Destroy; override;
    procedure Cleanup;
    property Name: string read FName;
  end;

function GetTempDir: string;
procedure Mkstemp(const Suffix: string; const Prefix: string;
  const Dir: string; out Fd: Integer; out PathName: string);
function MkstempPath(const Suffix: string = ''; const Prefix: string = 'tmp';
  const Dir: string = ''): string;
function Mkdtemp(const Suffix: string = ''; const Prefix: string = 'tmp';
  const Dir: string = ''): string;
function TemporaryFileStream: TFileStream;

implementation

uses
  Secrets, Shutil
  {$IFDEF UNIX}, BaseUnix{$ENDIF}
  {$IFDEF WINDOWS}, Windows{$ENDIF};

{$IFDEF WINDOWS}
{ CPython maps Win32 errors to errno (PC/errmap.h) for the C-runtime calls
  tempfile makes; only the codes tempfile can meet are listed. }
function WinErrToErrno(Err: DWORD): Integer;
begin
  case Err of
    ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_DRIVE,
    ERROR_BAD_NETPATH, ERROR_BAD_PATHNAME, ERROR_FILENAME_EXCED_RANGE:
      Result := 2;   { ENOENT }
    ERROR_ACCESS_DENIED, ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION,
    ERROR_WRITE_PROTECT:
      Result := 13;  { EACCES }
    ERROR_FILE_EXISTS, ERROR_ALREADY_EXISTS:
      Result := 17;  { EEXIST }
    ERROR_DISK_FULL, ERROR_HANDLE_DISK_FULL:
      Result := 28;  { ENOSPC }
  else
    Result := 22;    { EINVAL }
  end;
end;

function ErrnoText(N: Integer): string;
begin
  case N of
    2: Result := 'No such file or directory';
    13: Result := 'Permission denied';
    17: Result := 'File exists';
    28: Result := 'No space left on device';
  else
    Result := 'Invalid argument';
  end;
end;

{ tempfile retries a PermissionError on Windows when the directory exists
  and is writable, because the name may belong to an existing directory. }
function RetryOnWindows(Errno: Integer; const Dir: string): Boolean;
begin
  Result := (Errno = 17) or ((Errno = 13) and DirectoryExists(Dir));
end;
{$ENDIF}

const
  NameChars: string = 'abcdefghijklmnopqrstuvwxyz0123456789';

function RandomNamePart: string;
var
  I, Idx: Integer;
  SR: TSystemRandom;
begin
  SR := SysRand;
  Result := '';
  for I := 1 to 8 do
  begin
    Idx := Integer(SR.RandBelowUInt64(36));
    Result := Result + NameChars[Idx + 1];
  end;
end;

function DirWritable(const Dir: string): Boolean;
var
  Probe: string;
  FS: TFileStream;
begin
  Result := False;
  if not DirectoryExists(Dir) then
    Exit;
  Probe := IncludeTrailingPathDelimiter(Dir) + '.probe' +
    IntToStr(Integer(SysRand.RandBelowUInt64(1000000)));
  try
    FS := TFileStream.Create(Probe, fmCreate);
    FS.Free;
    SysUtils.DeleteFile(Probe);
    Result := True;
  except
    on E: Exception do
      Result := False;
  end;
end;

function GetTempDir: string;
var
  Candidates: array[0..5] of string;
  I: Integer;
begin
  Candidates[0] := SysUtils.GetEnvironmentVariable('TMPDIR');
  Candidates[1] := SysUtils.GetEnvironmentVariable('TEMP');
  Candidates[2] := SysUtils.GetEnvironmentVariable('TMP');
  Candidates[3] := '/tmp';
  Candidates[4] := '/var/tmp';
  Candidates[5] := '/usr/tmp';
  for I := 0 to 5 do
    if (Candidates[I] <> '') and DirWritable(Candidates[I]) then
    begin
      Result := Candidates[I];
      { CPython gettempdir() returns abspath(dir): no trailing slash. }
      while (Length(Result) > 1) and
        (Result[Length(Result)] = PathDelim) do
        Delete(Result, Length(Result), 1);
      Exit(Result);
    end;
  raise ETempfileError.Create('No usable temporary directory found');
end;

function EffectiveDir(const Dir: string): string;
begin
  if Dir = '' then
    Result := GetTempDir
  else
    Result := Dir;
end;

procedure Mkstemp(const Suffix: string; const Prefix: string;
  const Dir: string; out Fd: Integer; out PathName: string);
var
  TryCount: Integer;
  Base: string;
  {$IFDEF WINDOWS}
  H: THandle;
  Err: Integer;
  {$ENDIF}
begin
  Base := IncludeTrailingPathDelimiter(EffectiveDir(Dir));
  for TryCount := 1 to 10000 do
  begin
    PathName := Base + Prefix + RandomNamePart + Suffix;
    {$IFDEF UNIX}
    Fd := BaseUnix.FpOpen(PathName,
      BaseUnix.O_RDWR or BaseUnix.O_CREAT or BaseUnix.O_EXCL, $180);
    if Fd >= 0 then
      Exit;
    if BaseUnix.FpGetErrno <> 17 then
      raise ETempfileError.Create(Format(
        '[Errno %d] %s: %s', [BaseUnix.FpGetErrno,
        SysErrorMessage(BaseUnix.FpGetErrno), PathName]));
    {$ELSE}
    { CREATE_NEW is the Win32 form of O_CREAT|O_EXCL, which CPython's
      os.open uses here: creation fails if the name exists, with no race. }
    H := CreateFileW(PWideChar(UnicodeString(PathName)),
      GENERIC_READ or GENERIC_WRITE,
      FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
      nil, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
    if H <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(H);
      Fd := 0;
      Exit;
    end;
    Err := WinErrToErrno(GetLastError);
    if not RetryOnWindows(Err, Base) then
      raise ETempfileError.Create(Format('[Errno %d] %s: %s',
        [Err, ErrnoText(Err), PathName]));
    {$ENDIF}
  end;
  raise ETempfileError.Create('No usable temporary file name found');
end;

function MkstempPath(const Suffix: string = ''; const Prefix: string = 'tmp';
  const Dir: string = ''): string;
var
  Fd: Integer;
begin
  Mkstemp(Suffix, Prefix, Dir, Fd, Result);
  {$IFDEF UNIX}
  BaseUnix.FpClose(Fd);
  {$ENDIF}
end;

function Mkdtemp(const Suffix: string = ''; const Prefix: string = 'tmp';
  const Dir: string = ''): string;
var
  TryCount: Integer;
  Base: string;
  {$IFDEF WINDOWS}
  Err: Integer;
  {$ENDIF}
begin
  Base := IncludeTrailingPathDelimiter(EffectiveDir(Dir));
  for TryCount := 1 to 10000 do
  begin
    Result := Base + Prefix + RandomNamePart + Suffix;
    {$IFDEF UNIX}
    if BaseUnix.FpMkDir(Result, $1C0) = 0 then
      Exit;
    if BaseUnix.FpGetErrno <> 17 then
      raise ETempfileError.Create(Format(
        '[Errno %d] %s: %s', [BaseUnix.FpGetErrno,
        SysErrorMessage(BaseUnix.FpGetErrno), Result]));
    {$ELSE}
    if CreateDirectoryW(PWideChar(UnicodeString(Result)), nil) then
      Exit;
    Err := WinErrToErrno(GetLastError);
    if not RetryOnWindows(Err, Base) then
      raise ETempfileError.Create(Format('[Errno %d] %s: %s',
        [Err, ErrnoText(Err), Result]));
    {$ENDIF}
  end;
  raise ETempfileError.Create('No usable temporary directory name found');
end;

constructor TNamedTemporaryFile.Create(const Suffix: string = '';
  const Prefix: string = 'tmp'; const Dir: string = '';
  DeleteOnClose: Boolean = True);
var
  Fd: Integer;
begin
  inherited Create;
  Mkstemp(Suffix, Prefix, Dir, Fd, FName);
  FDeleteOnClose := DeleteOnClose;
  FClosed := False;
  {$IFDEF UNIX}
  BaseUnix.FpClose(Fd);
  {$ENDIF}
  FStream := TFileStream.Create(FName, fmOpenReadWrite);
end;

destructor TNamedTemporaryFile.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TNamedTemporaryFile.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if Assigned(FStream) then
  begin
    FStream.Free;
    FStream := nil;
  end;
  if FDeleteOnClose then
    SysUtils.DeleteFile(FName);
end;

procedure TNamedTemporaryFile.WriteBytes(const Data: TByteArray);
begin
  if Length(Data) > 0 then
    FStream.WriteBuffer(Data[0], Length(Data));
end;

procedure TNamedTemporaryFile.WriteText(const S: string);
begin
  if Length(S) > 0 then
    FStream.WriteBuffer(S[1], Length(S));
end;

function TNamedTemporaryFile.ReadAllBytes: TByteArray;
var
  Pos0, N: Int64;
begin
  Result := nil;
  Pos0 := FStream.Position;
  FStream.Seek(0, soFromBeginning);
  N := FStream.Size;
  SetLength(Result, N);
  if N > 0 then
    FStream.ReadBuffer(Result[0], N);
  FStream.Seek(Pos0, soFromBeginning);
end;

procedure TNamedTemporaryFile.Flush;
begin
  { TFileStream writes are unbuffered; nothing to flush. }
end;

procedure TNamedTemporaryFile.SeekFromStart(Offset: Int64);
begin
  FStream.Seek(Offset, soFromBeginning);
end;

constructor TTemporaryDirectory.Create(const Suffix: string = '';
  const Prefix: string = 'tmp'; const Dir: string = '');
begin
  inherited Create;
  FName := Mkdtemp(Suffix, Prefix, Dir);
  FCleaned := False;
end;

destructor TTemporaryDirectory.Destroy;
begin
  try
    Cleanup;
  except
    on E: Exception do
      ;
  end;
  inherited Destroy;
end;

procedure TTemporaryDirectory.Cleanup;
begin
  if FCleaned then
    Exit;
  FCleaned := True;
  Shutil.RmTree(FName, False);
end;

function TemporaryFileStream: TFileStream;
var
  PathName: string;
  Fd: Integer;
begin
  Mkstemp('', 'tmp', '', Fd, PathName);
  Result := TFileStream.Create(PathName, fmOpenReadWrite);
  {$IFDEF UNIX}
  BaseUnix.FpClose(Fd);
  BaseUnix.FpUnlink(PChar(PathName));
  {$ELSE}
  SysUtils.DeleteFile(PathName);
  {$ENDIF}
end;

end.
