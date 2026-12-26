unit FileInput;

{ FileInput - Pascal port of Python's fileinput module
  (subset).

  Ported from CPython 3.12 Lib/fileinput.py: the FileInput
  class state machine (lazy per-file opening, _readline
  transliteration, nextfile/close, inplace mode with
  backup files), the module-level _state functions
  (input/close/nextfile/filename/lineno/filelineno/
  fileno/isfirstline/isstdin), and hook_encoded /
  hook_compressed open hooks. Files are opened through a
  raw-fd stream (no FPC TFileStream exclusive lock).

  Documented gaps and adaptations:
  - Text mode reads bytes and applies universal-newline
    translation (\r\n and \r both become \n, lines keep
    their trailing newline); decoding is byte-preserving
    (encoding/errors parameters are accepted and stored,
    assumed UTF-8-compatible pass-through).
  - Iteration is explicit: Readline / TryNextLine instead
    of the for-loop + __next__ protocol.
  - filename() before the first line returns '' (CPython
    None); the FilenameIsNone helper distinguishes it.
  - In-place mode writes go to the InplaceOutput stream
    property instead of a swapped sys.stdout.
  - Open hooks are method pointers returning a TStream
    (ownership passes to FileInput, which closes them;
    the injected stdin stream is never closed).
    hook_encoded returns a TEncodedHook object (caller
    owns it) instead of a closure. hook_compressed
    decompresses .gz via GzipX (materialized in memory);
    .bz2 raises EFileInputError (no bz2 unit ported).
  - Module-level CloseInput closes the state but does not
    free it (CPython relies on GC; the caller frees the
    TFileInput returned by FIInput).
  - ValueError/RuntimeError/OSError conditions raise
    EFileInputError subclasses with CPython message text. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EFileInputError = class(Exception);
  EFileInputOSError = class(EFileInputError);
  EFileInputValueError = class(EFileInputError);
  EFileInputRuntimeError = class(EFileInputError);

  TOpenHook = function(const Filename, Mode,
    Encoding: string): TStream of object;

  TEncodedHook = class
  private
    FEncoding, FErrors: string;
  public
    constructor Create(const AEncoding: string;
      const AErrors: string = '');
    function OpenHook(const Filename, Mode,
      Encoding: string): TStream;
  end;

  TCompressedHook = class
  public
    function OpenHook(const Filename, Mode,
      Encoding: string): TStream;
  end;

  TFileInput = class
  private
    FFiles: TStringArray;
    FInplace: Boolean;
    FBackup: string;
    FMode: string;
    FWriteMode: string;
    FOpenHook: TOpenHook;
    FEncoding: string;
    FErrors: string;
    FStdinStream: TStream;
    FStream: TStream;
    FReader: Pointer;
    { sys.stdin persists across '-' entries: one reader (and, without a
      caller stream, one fd-0 stream) for the whole FileInput }
    FStdinReader: Pointer;
    FStdinFd: TStream;
    FOutput: TStream;
    FFileName: string;
    FHasFileName: Boolean;
    FIsStdin: Boolean;
    FBackupFileName: string;
    FStartLineno: Int64;
    FFileLineno: Int64;
    FOutputActive: Boolean;
    FOwnsStream: Boolean;
    function IsBinary: Boolean;
    function OpenNextFile: Boolean;
    function ReadLineFromCurrent: TByteArray;
    function ReadLineText: string;
    function OpenPlain(const Filename: string): TStream;
    procedure CloseCurrent;
  public
    constructor Create(const Files: TStringArray;
      Inplace: Boolean = False; const Backup: string = '';
      const Mode: string = 'r';
      OpenHook: TOpenHook = nil;
      StdinStream: TStream = nil;
      const Encoding: string = ''); overload;
    destructor Destroy; override;
    function Readline: string;
    function ReadlineBytes: TByteArray;
    function TryNextLine(out Line: string): Boolean;
    procedure NextFile;
    procedure Close;
    function Filename: string;
    function FilenameIsNone: Boolean;
    function Lineno: Int64;
    function FileLineno: Int64;
    function Fileno: Integer;
    function IsFirstLine: Boolean;
    function IsStdin: Boolean;
    function HasOpenFile: Boolean;
    property InplaceOutput: TStream read FOutput;
  end;

{ Module-level state functions (CPython _state). }
function FIInput(const Files: TStringArray;
  Inplace: Boolean = False; const Backup: string = '';
  const Mode: string = 'r'; OpenHook: TOpenHook = nil;
  StdinStream: TStream = nil;
  const Encoding: string = ''): TFileInput;
procedure FIClose;
procedure FINextFile;
function FIFilename: string;
function FILineno: Int64;
function FIFileLineno: Int64;
function FIFileno: Integer;
function FIIsFirstLine: Boolean;
function FIIsStdin: Boolean;

function HookEncoded(const Encoding: string;
  const Errors: string = ''): TEncodedHook;
function HookCompressed: TCompressedHook;

implementation

uses
  {$IFDEF UNIX}BaseUnix, UnixType,{$ENDIF} GzipX;

{ the object behind the routines that need none }
var
  FIState: TFileInput = nil;

{ replaces a file that is there, which RenameFile may not do }
{$IFDEF UNIX}
function libc_rename(OldPath, NewPath: PChar): Integer; cdecl;
  external 'c' name 'rename';
{$ELSE}
{ Windows: descriptors are SysUtils file handles; stdin is the console
  handle. Open flags keep their POSIX names for the shared call sites. }
const
  O_RDONLY = 0;
  O_WRONLY = 1;
  O_CREAT = $100;
  O_TRUNC = $200;

function FdHandle(Fd: Integer): THandle;
begin
  if Fd = 0 then
    { number 0 is the standard input everywhere }
    Result := StdInputHandle
  else
    Result := THandle(Fd);
end;

{ repr() of a plain path, as CPython prints it in OSError messages. }
function ReprPathW(const Path: string): string;
begin
  Result := '''' + StringReplace(Path, '\', '\\', [rfReplaceAll]) + '''';
end;

{ CPython's open() on Windows reports the C runtime's errno. }
function OpenErrorText(const Path: string): string;
var
  N: Integer;
begin
  N := PyWinErrToErrno(GetLastOSError);
  Result := Format('[Errno %d] %s: %s',
    [N, PyErrnoText(N), ReprPathW(Path)]);
end;
{$ENDIF}

{ ---- raw fd stream (no OFD lock; fileno support) ---- }

type
  TFdStream = class(TStream)
  private
    FFd: Integer;
    FOwnFd: Boolean;
  public
    constructor CreateFd(AFd: Integer; OwnFd: Boolean);
    destructor Destroy; override;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function GetSize: Int64; override;
    property FileDescriptor: Integer read FFd;
  end;

constructor TFdStream.CreateFd(AFd: Integer; OwnFd: Boolean);
begin
  inherited Create;
  FFd := AFd;
  FOwnFd := OwnFd;
end;

destructor TFdStream.Destroy;
begin
  { standard input belongs to the program, so it stays open }
  if FOwnFd and (FFd >= 0) then
    {$IFDEF UNIX}FpClose(FFd){$ELSE}FileClose(FdHandle(FFd)){$ENDIF};
  inherited Destroy;
end;

function TFdStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  {$IFDEF UNIX}
  Result := FpRead(FFd, Buffer, NativeUInt(Count));
  {$ELSE}
  Result := FileRead(FdHandle(FFd), Buffer, Count);
  {$ENDIF}
end;

function TFdStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  {$IFDEF UNIX}
  Result := FpWrite(FFd, Buffer, NativeUInt(Count));
  {$ELSE}
  Result := FileWrite(FdHandle(FFd), Buffer, Count);
  {$ENDIF}
end;

function TFdStream.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
var
  Whence: Integer;
begin
  case Origin of
    { the numbers that the system uses }
    soBeginning: Whence := 0;
    soCurrent: Whence := 1;
  else
    Whence := 2;
  end;
  {$IFDEF UNIX}
  Result := FpLseek(FFd, Offset, Whence);
  {$ELSE}
  Result := FileSeek(FdHandle(FFd), Offset, Whence);
  {$ENDIF}
end;

function TFdStream.GetSize: Int64;
{$IFDEF UNIX}
var
  St: Stat;
begin
  if FpFstat(FFd, St) <> 0 then
    Result := 0
  else
    Result := St.st_size;
end;
{$ELSE}
var
  H: THandle;
  Cur: Int64;
begin
  H := FdHandle(FFd);
  { there is no direct way, so go to the end and back }
  Cur := FileSeek(H, Int64(0), 1);
  Result := FileSeek(H, Int64(0), 2);
  FileSeek(H, Cur, 0);
  if Result < 0 then
    Result := 0;
end;
{$ENDIF}

function OpenFd(const Path: string; Flags, Mode: Integer): Integer;
{$IFDEF UNIX}
begin
  Result := FpOpen(Path, Flags, Mode);
  if Result < 0 then
    raise EFileInputOSError.Create(Format(
      { the text of Python's OSError }
      '[Errno %d] %s: ''%s''',
      [GetLastOSError, SysErrorMessage(GetLastOSError), Path]));
end;
{$ELSE}
var
  H: THandle;
begin
  { the file is made, or emptied if it is there }
  if (Flags and O_CREAT) <> 0 then
    H := FileCreate(Path)
  else if (Flags and O_WRONLY) <> 0 then
    H := FileOpen(Path, fmOpenWrite or fmShareDenyNone)
  else
    H := FileOpen(Path, fmOpenRead or fmShareDenyNone);
  { the invalid handle of Windows }
  if H = THandle(-1) then
    raise EFileInputOSError.Create(OpenErrorText(Path));
  Result := Integer(H);
end;
{$ENDIF}

{ ---- buffered line reader over a TStream ---- }

type
  TLineReader = class
  private
    FStream: TStream;
    FBuf: array[0..8191] of Byte;
    FPos, FLen: Integer;
    { bytes that were given back, the last one comes first }
    FPush: array of Byte;
    function NextByte: Integer;
    procedure UnreadByte(B: Byte);
  public
    constructor Create2(AStream: TStream);
    function ReadLine(Binary: Boolean): TByteArray;
  end;

constructor TLineReader.Create2(AStream: TStream);
begin
  inherited Create;
  FStream := AStream;
  FPos := 0;
  FLen := 0;
  FPush := nil;
end;

function TLineReader.NextByte: Integer;
var
  N: Integer;
begin
  { bytes that were given back come before all others }
  if Length(FPush) > 0 then
  begin
    Result := FPush[High(FPush)];
    SetLength(FPush, Length(FPush) - 1);
    Exit;
  end;
  if FPos >= FLen then
  begin
    N := FStream.Read(FBuf, SizeOf(FBuf));
    { -1 stands for the end, or for an error }
    if N <= 0 then
      Exit(-1);
    FLen := N;
    FPos := 0;
  end;
  Result := FBuf[FPos];
  Inc(FPos);
end;

procedure TLineReader.UnreadByte(B: Byte);
begin
  SetLength(FPush, Length(FPush) + 1);
  FPush[High(FPush)] := B;
end;

function TLineReader.ReadLine(Binary: Boolean): TByteArray;
var
  B, Nb: Integer;
begin
  Result := nil;
  while True do
  begin
    B := NextByte;
    { a last line without an end is given as it is }
    if B < 0 then
      Exit;
    { with binary data only LF ends a line }
    if Binary then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(B);
      if B = 10 then
        Exit;
    end
    else
    begin
      { with text, CR and CR LF become one LF }
      if B = 13 then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := 10;
        Nb := NextByte;
        { one byte more tells if an LF belongs to the CR }
        if Nb >= 0 then
          if Nb <> 10 then
            UnreadByte(Byte(Nb))
          else
            UnreadByte(Byte(10));
        { consume the \n of \r\n: Nb==10 was read; if Nb<>10
          pushed back; if Nb==10 we pushed it back too, which
          would start a phantom empty line - fix below }
        if Nb = 10 then
        begin
          SetLength(FPush, Length(FPush) - 1);
        end;
        Exit;
      end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(B);
      if B = 10 then
        Exit;
    end;
  end;
end;

{ ---- hooks ---- }

constructor TEncodedHook.Create(const AEncoding,
  AErrors: string);
begin
  inherited Create;
  FEncoding := AEncoding;
  FErrors := AErrors;
end;

function HookEncoded(const Encoding: string;
  const Errors: string): TEncodedHook;
begin
  Result := TEncodedHook.Create(Encoding, Errors);
end;

function OpenPlainFdStream(const Filename: string): TStream;
var
  Fd: Integer;
begin
  { $1B6 is 0666 octal, but no file is made here }
  Fd := OpenFd(Filename, O_RDONLY, $1B6);
  Result := TFdStream.CreateFd(Fd, True);
end;

function TEncodedHook.OpenHook(const Filename, Mode,
  Encoding: string): TStream;
begin
  { encoding/errors accepted; byte pass-through (documented) }
  Result := OpenPlainFdStream(Filename);
end;

function HookCompressed: TCompressedHook;
begin
  Result := TCompressedHook.Create;
end;

function FileExtOf(const Filename: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Length(Filename) downto 1 do
    if Filename[I] = '.' then
      { with the dot }
      Exit(Copy(Filename, I, Length(Filename) - I + 1))
    { a dot in the name of a folder does not count }
    else if (Filename[I] = '/') or (Filename[I] = '\') then
      Exit('');
end;

function TCompressedHook.OpenHook(const Filename, Mode,
  Encoding: string): TStream;
var
  Ext: string;
  Gz: TGzipFile;
  Data: TByteArray;
  MS: TMemoryStream;
begin
  Ext := LowerCase(FileExtOf(Filename));
  { unpack the whole file into memory }
  if Ext = '.gz' then
  begin
    Gz := TGzipFile.CreateFromFile(Filename, 'rb');
    try
      Data := Gz.ReadAllBytes;
    finally
      Gz.Free;
    end;
    MS := TMemoryStream.Create;
    if Length(Data) > 0 then
      MS.Write(Data[0], Length(Data));
    MS.Position := 0;
    Result := MS;
  end
  else if Ext = '.bz2' then
    raise EFileInputError.Create(
      'hook_compressed: .bz2 files not supported (no bz2 unit)')
  { any other file is read as it is }
  else
    Result := OpenPlainFdStream(Filename);
end;

{ ---- FileInput ---- }

constructor TFileInput.Create(const Files: TStringArray;
  Inplace: Boolean; const Backup: string; const Mode: string;
  OpenHook: TOpenHook; StdinStream: TStream;
  const Encoding: string);
var
  I: Integer;
begin
  inherited Create;
  { as in Python, other modes are refused }
  if Mode <> 'r' then
    if Mode <> 'rb' then
      raise EFileInputValueError.Create(
        'FileInput opening mode must be ''r'' or ''rb''');
  FWriteMode := 'w';
  if Mode = 'rb' then
    FWriteMode := 'wb';
  { there would be no plain file to replace }
  if Assigned(OpenHook) and Inplace then
    raise EFileInputValueError.Create(
      'FileInput cannot use an opening hook in inplace mode');
  FFiles := nil;
  if Length(Files) > 0 then
    for I := 0 to High(Files) do
    begin
      SetLength(FFiles, Length(FFiles) + 1);
      FFiles[High(FFiles)] := Files[I];
    end;
  { without names the standard input is read }
  if Length(FFiles) = 0 then
  begin
    SetLength(FFiles, 1);
    FFiles[0] := '-';
  end;
  FInplace := Inplace;
  FBackup := Backup;
  FMode := Mode;
  FOpenHook := OpenHook;
  FEncoding := Encoding;
  FErrors := '';
  FOwnsStream := False;
  FStdinStream := StdinStream;
  FStream := nil;
  FReader := nil;
  FOutput := nil;
  FOutputActive := False;
  FFileName := '';
  FHasFileName := False;
  FIsStdin := False;
  FBackupFileName := '';
  FStartLineno := 0;
  FFileLineno := 0;
end;

destructor TFileInput.Destroy;
begin
  { an error here must not stop the rest }
  try
    Close;
  except
  end;
  TObject(FStdinReader).Free;
  FStdinReader := nil;
  FStdinFd.Free;
  FStdinFd := nil;
  inherited Destroy;
end;

function TFileInput.IsBinary: Boolean;
begin
  Result := FMode = 'rb';
end;

function TFileInput.OpenPlain(const Filename: string): TStream;
var
  Enc: string;
begin
  if Assigned(FOpenHook) then
  begin
    Enc := FEncoding;
    Result := FOpenHook(Filename, FMode, Enc);
  end
  else
    Result := OpenPlainFdStream(Filename);
end;

function TFileInput.HasOpenFile: Boolean;
begin
  Result := FStream <> nil;
end;

function TFileInput.OpenNextFile: Boolean;
var
  Name, BackupName: string;
  Fd: Integer;
  {$IFDEF UNIX}
  St: Stat;
  {$ENDIF}
  Perm: Integer;
begin
  Result := False;
  if Length(FFiles) = 0 then
    Exit;
  Name := FFiles[0];
  { take the name from the list }
  FFiles := System.Copy(FFiles, 1, Length(FFiles) - 1);
  { the lines of all files before }
  FStartLineno := Lineno;
  FFileLineno := 0;
  FStream := nil;
  FReader := nil;
  FIsStdin := False;
  FBackupFileName := '';
  { this name stands for the standard input }
  if Name = '-' then
  begin
    FFileName := '<stdin>';
    FHasFileName := True;
    { the caller may give a stream in its place }
    if FStdinStream <> nil then
      FStream := FStdinStream
    else
    begin
      if FStdinFd = nil then
        FStdinFd := TFdStream.CreateFd(0, False);
      FStream := FStdinFd;
    end;
    FOwnsStream := False;
    { it is not closed, and it has no backup }
    FIsStdin := True;
    { one reader for all uses, or the bytes in its buffer would be lost }
    if FStdinReader = nil then
      FStdinReader := TLineReader.Create2(FStream);
    FReader := FStdinReader;
    Exit(True);
  end
  else
  begin
    FFileName := Name;
    FHasFileName := True;
    if FInplace then
    begin
      { without an ending the backup is deleted after use }
      if FBackup <> '' then
        BackupName := Name + FBackup
      else
        BackupName := Name + '.bak';
      FBackupFileName := BackupName;
      { rename does not replace a file on all systems }
      if FileExists(BackupName) then
        DeleteFile(BackupName);
      {$IFDEF UNIX}
      if libc_rename(PChar(Name), PChar(BackupName)) <> 0 then
        raise EFileInputOSError.Create(Format(
          '[Errno %d] %s: ''%s'' -> ''%s''',
          [GetLastOSError, SysErrorMessage(GetLastOSError),
           Name, BackupName]));
      {$ELSE}
      { os.rename on Windows reports the Win32 error }
      if not RenameFile(Name, BackupName) then
        raise EFileInputOSError.Create(Format(
          '[WinError %d] %s: %s -> %s',
          [GetLastOSError, PyWinErrorText(GetLastOSError),
           ReprPathW(Name), ReprPathW(BackupName)]));
      {$ENDIF}
      { read from the backup and write to the old name }
      FStream := OpenPlainFdStream(BackupName);
      FOwnsStream := True;
      { 0666 octal, if the rights are not known }
      Perm := $1B6;
      {$IFDEF UNIX}
      { the new file gets the rights of the old one }
      if FpFstat(TFdStream(FStream).FileDescriptor, St) = 0 then
        Perm := Integer(St.st_mode) and $FFF;
      Fd := FpOpen(Name, O_WRONLY or O_CREAT or O_TRUNC, Perm);
      if Fd < 0 then
        raise EFileInputOSError.Create(Format(
          '[Errno %d] %s: ''%s''',
          [GetLastOSError, SysErrorMessage(GetLastOSError), Name]));
      {$ELSE}
      Fd := OpenFd(Name, O_WRONLY or O_CREAT or O_TRUNC, Perm);
      {$ENDIF}
      FOutput := TFdStream.CreateFd(Fd, True);
      FOutputActive := True;
      { again, as the system may take some rights away at first }
      {$IFDEF UNIX}
      FpChmod(Name, Perm);
      {$ENDIF}
    end
    else
    begin
      FStream := OpenPlain(Name);
      FOwnsStream := True;
    end;
  end;
  FReader := TLineReader.Create2(FStream);
  Result := True;
end;

function TFileInput.ReadLineFromCurrent: TByteArray;
begin
  Result := TLineReader(FReader).ReadLine(IsBinary);
end;

function TFileInput.ReadLineText: string;
var
  Data: TByteArray;
begin
  Data := ReadLineFromCurrent;
  Result := '';
  { the bytes as they are, without a look at the character set }
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function TFileInput.Readline: string;
var
  Line: string;
begin
  while True do
  begin
    { no file is open, so take the next one }
    if FReader = nil then
    begin
      if not OpenNextFile then
        Exit('');
    end;
    Line := ReadLineText;
    { even an empty line has its end, so '' means the end of the file }
    if Line <> '' then
    begin
      Inc(FFileLineno);
      Exit(Line);
    end;
    { there was no file to read from }
    if FStream = nil then
      Exit('');
    NextFile;
  end;
end;

function TFileInput.ReadlineBytes: TByteArray;
var
  Line: TByteArray;
begin
  Result := nil;
  while True do
  begin
    { the same as above, for bytes }
    if FReader = nil then
    begin
      if not OpenNextFile then
        Exit(nil);
    end;
    Line := ReadLineFromCurrent;
    if Length(Line) > 0 then
    begin
      Inc(FFileLineno);
      Exit(Line);
    end;
    if FStream = nil then
      Exit(nil);
    NextFile;
  end;
end;

function TFileInput.TryNextLine(out Line: string): Boolean;
begin
  Line := Readline;
  Result := Line <> '';
end;

procedure TFileInput.CloseCurrent;
var
  F: TStream;
  BN: string;
begin
  { first the output, so that all is written }
  FOutputActive := False;
  if FOutput <> nil then
  begin
    FOutput.Free;
    FOutput := nil;
  end;
  F := FStream;
  FStream := nil;
  { the reader of standard input stays for later }
  if FReader <> nil then
  begin
    if FReader <> FStdinReader then
      TLineReader(FReader).Free;
    FReader := nil;
  end;
  try
    if (F <> nil) and FOwnsStream then
      F.Free;
    FOwnsStream := False;
  finally
    { also after an error above }
    BN := FBackupFileName;
    FBackupFileName := '';
    { the caller did not ask for a backup, so it goes away }
    if (BN <> '') and (FBackup = '') then
    begin
      if FileExists(BN) then
        DeleteFile(BN);
    end;
    FIsStdin := False;
  end;
end;

procedure TFileInput.NextFile;
begin
  { the next call of Readline opens the next file }
  CloseCurrent;
end;

procedure TFileInput.Close;
begin
  try
    NextFile;
  finally
    { no more files after this one }
    FFiles := nil;
  end;
end;

function TFileInput.Filename: string;
begin
  if FHasFileName then
    Result := FFileName
  else
    Result := '';
end;

function TFileInput.FilenameIsNone: Boolean;
begin
  Result := not FHasFileName;
end;

function TFileInput.Lineno: Int64;
begin
  { counts through all files }
  Result := FStartLineno + FFileLineno;
end;

function TFileInput.FileLineno: Int64;
begin
  Result := FFileLineno;
end;

function TFileInput.Fileno: Integer;
begin
  { -1 if the stream has no number }
  Result := -1;
  if FStream is TFdStream then
    Result := TFdStream(FStream).FileDescriptor
  else if FStream is TFileStream then
    Result := TFileStream(FStream).Handle;
end;

function TFileInput.IsFirstLine: Boolean;
begin
  Result := FFileLineno = 1;
end;

function TFileInput.IsStdin: Boolean;
begin
  Result := FIsStdin;
end;

{ ---- module state ---- }

function FIStateOrRaise: TFileInput;
begin
  Result := FIState;
  if Result = nil then
    raise EFileInputRuntimeError.Create('no active input()');
end;

function FIInput(const Files: TStringArray;
  Inplace: Boolean; const Backup: string;
  const Mode: string; OpenHook: TOpenHook;
  StdinStream: TStream; const Encoding: string): TFileInput;
begin
  { only one at a time, as in Python }
  if (FIState <> nil) and FIState.HasOpenFile then
    raise EFileInputRuntimeError.Create('input() already active');
  FIState := TFileInput.Create(Files, Inplace, Backup, Mode,
    OpenHook, StdinStream, Encoding);
  Result := FIState;
end;

procedure FIClose;
var
  S: TFileInput;
begin
  { forget it first, even if Close fails }
  S := FIState;
  FIState := nil;
  if S <> nil then
    S.Close;
end;

procedure FINextFile;
begin
  FIStateOrRaise.NextFile;
end;

function FIFilename: string;
begin
  Result := FIStateOrRaise.Filename;
end;

function FILineno: Int64;
begin
  Result := FIStateOrRaise.Lineno;
end;

function FIFileLineno: Int64;
begin
  Result := FIStateOrRaise.FileLineno;
end;

function FIFileno: Integer;
begin
  Result := FIStateOrRaise.Fileno;
end;

function FIIsFirstLine: Boolean;
begin
  Result := FIStateOrRaise.IsFirstLine;
end;

function FIIsStdin: Boolean;
begin
  Result := FIStateOrRaise.IsStdin;
end;

end.
