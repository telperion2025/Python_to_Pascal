unit FileInput;

{ FileInput - Free Pascal port of Python's fileinput module.

  Translated from CPython 3.12.13 Lib/fileinput.py in source order: the
  class FileInput, the functions of the module and the two hooks. The files
  are those of the unit PyIO, and the errors those of PyErrors.

    Files := TFileInput.Create(['a.txt', 'b.txt']);
    for Line in Files do
      Sys.SysStdout.Write(Files.Filename + ': ' + Line);

  In-place filtering: while a file is read, Sys.SysStdout writes its new
  text.

  Adaptations:
  - No files at all mean standard input, Sys.SysStdin. Python takes
    sys.argv[1:] for files=None, which is ArgvFiles here.
  - A line of the mode 'rb' is a string with its bytes, or an array of them
    from ReadlineBytes.
  - Filename is '' while Python has None, and FilenameIsNone tells it.
  - Sys.SysStdout is a stream of text. In place with the mode 'rb', where
    Python makes a stream of bytes of sys.stdout, only InplaceOutput has
    the new file.
  - The functions of the module begin with FI, and input() is FIInput. The
    object it returns belongs to its caller.
  - An opening hook is a method that returns a stream of PyIO, which the
    TFileInput frees. It always gets the encoding, '' for None. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyIO;

type
  TOpenHook = function(const Filename, Mode, Encoding,
    Errors: string): TIOBase of object;

  TFileInputEnumerator = class;

  TFileInput = class
  private
    FFiles: TStringArray;
    FInplace: Boolean;
    FBackup, FMode, FWriteMode: string;
    FSaveStdout: TTextIOBase;
    FOutput: TIOBase;
    FFilename: string;
    FHasFilename: Boolean;
    FStartLineno, FFileLineno: Int64;
    FFile: TIOBase;
    { the lines come from FFile and not from the next file }
    FReading: Boolean;
    FIsStdin: Boolean;
    FBackupFilename: string;
    FOpenHook: TOpenHook;
    FEncoding, FErrors: string;
    function ReadCurrent: string;
    procedure OpenInplace(const AEncoding: string);
    function DoReadline: string;
  public
    { Backup is the end of the name of the copy that in-place filtering
      keeps; '' keeps none. Mode is 'r' or 'rb'. Encoding and Errors '' are
      None. }
    constructor Create(const Files: array of string;
      Inplace: Boolean = False; const Backup: string = '';
      const Mode: string = 'r'; OpenHook: TOpenHook = nil;
      const Encoding: string = ''; const Errors: string = '');
    destructor Destroy; override;
    procedure Close;
    { __next__: False after the last line }
    function TryNextLine(out Line: string): Boolean;
    function GetEnumerator: TFileInputEnumerator;
    { the lines not read from this file do not count }
    procedure NextFile;
    { '' at the end }
    function Readline: string;
    function ReadlineBytes: TByteArray;
    function Filename: string;
    { before the first line }
    function FilenameIsNone: Boolean;
    { of all files together }
    function Lineno: Int64;
    function FileLineno: Int64;
    { -1 when no file is open }
    function Fileno: PtrInt;
    function IsFirstLine: Boolean;
    function IsStdin: Boolean;
    function HasOpenFile: Boolean;
    { the new file of in-place filtering, or nil }
    property InplaceOutput: TIOBase read FOutput;
  end;

  TFileInputEnumerator = class
  private
    FOwner: TFileInput;
    FLine: string;
  public
    function MoveNext: Boolean;
    property Current: string read FLine;
  end;

{ sys.argv[1:] }
function ArgvFiles: TStringArray;

{ ---- the functions that share one TFileInput ---- }

function FIInput(const Files: array of string;
  Inplace: Boolean = False; const Backup: string = '';
  const Mode: string = 'r'; OpenHook: TOpenHook = nil;
  const Encoding: string = ''; const Errors: string = ''): TFileInput;
procedure FIClose;
procedure FINextFile;
function FIFilename: string;
function FILineno: Int64;
function FIFileLineno: Int64;
function FIFileno: PtrInt;
function FIIsFirstLine: Boolean;
function FIIsStdin: Boolean;

{ opens a file with the end .gz or .bz2 as its contents }
function HookCompressed: TOpenHook;
{ opens each file with this encoding }
function HookEncoded(const Encoding: string; const Errors: string = ''):
  TOpenHook;

{ python -m fileinput [-i] [-b end] files }
procedure Demo(const Args: array of string);

implementation

uses
  Contnrs, Bz2X, CompressIO, GetOptX, GzipX, Os, OsPath, PyErrors, Sys,
  Warnings;

type
  THooks = class
    FEncoding, FErrors: string;
    function Compressed(const Filename, Mode, Encoding,
      Errors: string): TIOBase;
    function Encoded(const Filename, Mode, Encoding,
      Errors: string): TIOBase;
  end;

var
  { the object of the functions that need none }
  State: TFileInput = nil;
  { the objects of the hooks }
  Hooks: TObjectList = nil;

function ArgvFiles: TStringArray;
begin
  Result := Copy(Sys.SysArgv, 1, MaxInt);
end;

function FIInput(const Files: array of string; Inplace: Boolean;
  const Backup, Mode: string; OpenHook: TOpenHook;
  const Encoding, Errors: string): TFileInput;
begin
  if (State <> nil) and (State.FFile <> nil) then
    raise EPyRuntimeError.Create('input() already active');
  State := TFileInput.Create(Files, Inplace, Backup, Mode, OpenHook,
    Encoding, Errors);
  Result := State;
end;

procedure FIClose;
var
  S: TFileInput;
begin
  S := State;
  State := nil;
  if S <> nil then
    S.Close;
end;

function Active: TFileInput;
begin
  if State = nil then
    raise EPyRuntimeError.Create('no active input()');
  Result := State;
end;

procedure FINextFile;
begin
  Active.NextFile;
end;

function FIFilename: string;
begin
  Result := Active.Filename;
end;

function FILineno: Int64;
begin
  Result := Active.Lineno;
end;

function FIFileLineno: Int64;
begin
  Result := Active.FileLineno;
end;

function FIFileno: PtrInt;
begin
  Result := Active.Fileno;
end;

function FIIsFirstLine: Boolean;
begin
  Result := Active.IsFirstLine;
end;

function FIIsStdin: Boolean;
begin
  Result := Active.IsStdin;
end;

{ ---- FileInput ---- }

constructor TFileInput.Create(const Files: array of string;
  Inplace: Boolean; const Backup, Mode: string; OpenHook: TOpenHook;
  const Encoding, Errors: string);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FFiles, Length(Files));
  for I := 0 to High(Files) do
    FFiles[I] := Files[I];
  if FFiles = nil then
    FFiles := ['-'];
  FInplace := Inplace;
  FBackup := Backup;
  FEncoding := Encoding;
  FErrors := Errors;
  if (Sys.SysFlags.WarnDefaultEncoding <> 0) and (Pos('b', Mode) = 0) and
    (Encoding = '') and not Assigned(OpenHook) then
    Warnings.Warn('''encoding'' argument not specified.',
      EEncodingWarning, 'sys', 1, 'sys');
  { restrict mode argument to reading modes }
  if (Mode <> 'r') and (Mode <> 'rb') then
    raise EPyValueError.Create(
      'FileInput opening mode must be ''r'' or ''rb''');
  FMode := Mode;
  FWriteMode := StringReplace(Mode, 'r', 'w', []);
  if Assigned(OpenHook) and Inplace then
    raise EPyValueError.Create(
      'FileInput cannot use an opening hook in inplace mode');
  FOpenHook := OpenHook;
end;

destructor TFileInput.Destroy;
begin
  if State = Self then
    State := nil;
  Close;
  inherited Destroy;
end;

procedure TFileInput.Close;
begin
  try
    NextFile;
  finally
    FFiles := nil;
  end;
end;

function TFileInput.TryNextLine(out Line: string): Boolean;
begin
  Line := Readline;
  Result := Line <> '';
end;

function TFileInput.GetEnumerator: TFileInputEnumerator;
begin
  Result := TFileInputEnumerator.Create;
  Result.FOwner := Self;
end;

function TFileInputEnumerator.MoveNext: Boolean;
begin
  Result := FOwner.TryNextLine(FLine);
end;

procedure TFileInput.NextFile;
var
  Output, OldFile: TIOBase;
  BackupName: string;
begin
  if FSaveStdout <> nil then
    Sys.SysStdout := FSaveStdout;
  FSaveStdout := nil;
  Output := FOutput;
  FOutput := nil;
  try
    if Output <> nil then
      try
        Output.Close;
      finally
        Output.Free;
      end;
  finally
    OldFile := FFile;
    FFile := nil;
    FReading := False;
    try
      if (OldFile <> nil) and not FIsStdin then
        try
          OldFile.Close;
        finally
          OldFile.Free;
        end;
    finally
      BackupName := FBackupFilename;
      FBackupFilename := '';
      if (BackupName <> '') and (FBackup = '') then
        try
          Os.OsUnlink(BackupName);
        except
          on EPyOSError do
            { it stays };
        end;
      FIsStdin := False;
    end;
  end;
end;

function TFileInput.Readline: string;
begin
  repeat
    Result := DoReadline;
    if Result <> '' then
    begin
      Inc(FFileLineno);
      Exit;
    end;
    if FFile = nil then
      Exit;
    NextFile;
    { repeat with next file }
  until False;
end;

function TFileInput.ReadlineBytes: TByteArray;
var
  Line: string;
begin
  Line := Readline;
  Result := nil;
  SetLength(Result, Length(Line));
  if Line <> '' then
    Move(Line[1], Result[0], Length(Line));
end;

{ self._file.readline() }
function TFileInput.ReadCurrent: string;
var
  Data: TByteArray;
begin
  if FFile is TTextIOBase then
    Exit(TTextIOBase(FFile).ReadLine);
  Data := (FFile as TBinaryIOBase).ReadLine;
  Result := '';
  SetLength(Result, Length(Data));
  if Data <> nil then
    Move(Data[0], Result[1], Length(Data));
end;

procedure TFileInput.OpenInplace(const AEncoding: string);
var
  Perm: Integer = -1;
  Flags, Fd: Integer;
begin
  FBackupFilename := FBackup;
  if FBackup = '' then
    FBackupFilename := '.bak';
  FBackupFilename := FFilename + FBackupFilename;
  try
    Os.OsUnlink(FBackupFilename);
  except
    on EPyOSError do
      { there is none };
  end;
  { The next few lines may raise OSError }
  Os.OsRename(FFilename, FBackupFilename);
  FFile := PyIO.IoOpen(FBackupFilename, FMode, -1, AEncoding, FErrors);
  try
    Perm := Os.OsFstat(FFile.Fileno).st_mode;
  except
    on EPyOSError do
      { opened the plain way below };
  end;
  if Perm = -1 then
    FOutput := PyIO.IoOpen(FFilename, FWriteMode, -1, AEncoding, FErrors)
  else
  begin
    Flags := Os.O_CREAT or Os.O_WRONLY or Os.O_TRUNC;
    {$IFDEF WINDOWS}
    Flags := Flags or Os.O_BINARY;
    {$ENDIF}
    Fd := Os.OsOpen(FFilename, Flags, Perm);
    FOutput := PyIO.IoOpenFd(Fd, FWriteMode, -1, AEncoding, FErrors);
    try
      Os.OsChmod(FFilename, Perm and &7777);
    except
      on EPyOSError do
        { the rights are not that important };
    end;
  end;
  if FOutput is TTextIOBase then
  begin
    FSaveStdout := Sys.SysStdout;
    Sys.SysStdout := TTextIOBase(FOutput);
  end;
end;

{ _readline }
function TFileInput.DoReadline: string;
var
  Encoding: string;
begin
  if FReading then
    Exit(ReadCurrent);
  if FFiles = nil then
    Exit('');
  FFilename := FFiles[0];
  FHasFilename := True;
  Delete(FFiles, 0, 1);
  FStartLineno := Lineno;
  FFileLineno := 0;
  { left over when its new file could not be made }
  FreeAndNil(FFile);
  FIsStdin := False;
  FBackupFilename := '';
  { EncodingWarning is emitted in Create already }
  Encoding := '';
  if FMode = 'r' then
  begin
    Encoding := FEncoding;
    if Encoding = '' then
      Encoding := 'locale';
  end;
  if FFilename = '-' then
  begin
    FFilename := '<stdin>';
    FFile := Sys.SysStdin;
    if (FMode = 'rb') and (FFile is TTextIOWrapper) then
      FFile := TTextIOWrapper(FFile).Buffer;
    FIsStdin := True;
  end
  else if FInplace then
    OpenInplace(Encoding)
  { This may raise OSError }
  else if Assigned(FOpenHook) then
  begin
    { without an encoding the hook does not get the errors either }
    if FEncoding = '' then
      FFile := FOpenHook(FFilename, FMode, '', '')
    else
      FFile := FOpenHook(FFilename, FMode, FEncoding, FErrors);
  end
  else
    FFile := PyIO.IoOpen(FFilename, FMode, -1, Encoding, FErrors);
  FReading := True;
  Result := ReadCurrent;
end;

function TFileInput.Filename: string;
begin
  Result := FFilename;
end;

function TFileInput.FilenameIsNone: Boolean;
begin
  Result := not FHasFilename;
end;

function TFileInput.Lineno: Int64;
begin
  Result := FStartLineno + FFileLineno;
end;

function TFileInput.FileLineno: Int64;
begin
  Result := FFileLineno;
end;

function TFileInput.Fileno: PtrInt;
begin
  Result := -1;
  if FFile <> nil then
    try
      Result := FFile.Fileno;
    except
      { also UnsupportedOperation, for a stream without a number }
      on E: EPyError do
        if not (E is EPyValueError) and
          not (E is EPyUnsupportedOperation) then
          raise;
    end;
end;

function TFileInput.IsFirstLine: Boolean;
begin
  Result := FFileLineno = 1;
end;

function TFileInput.IsStdin: Boolean;
begin
  Result := FIsStdin;
end;

function TFileInput.HasOpenFile: Boolean;
begin
  Result := FFile <> nil;
end;

{ ---- hooks ---- }

function THooks.Compressed(const Filename, Mode, Encoding,
  Errors: string): TIOBase;
var
  Ext, Enc, TextMode: string;
  Stream: TBufferedIOBase;
begin
  Enc := Encoding;
  TextMode := '';
  if Pos('b', Mode) = 0 then
  begin
    if Enc = '' then
      Enc := 'locale';
    TextMode := 't';
  end;
  Ext := {$IFDEF WINDOWS}OsPath.NtPathLib{$ELSE}
    OsPath.PosixPathLib{$ENDIF}.SplitExt(Filename).Tail;
  if Ext = '.gz' then
    Stream := TGzipFile.Create(Filename, 'rb')
  else if Ext = '.bz2' then
    Stream := TBz2File.Create(Filename, 'rb')
  else
    Exit(PyIO.IoOpen(Filename, Mode, -1, Enc, Errors));
  { gzip and bz2 are binary mode by default. }
  Result := CompressIO.WrapText(Stream, TextMode, Enc, Errors, NewlineNone);
end;

function THooks.Encoded(const Filename, Mode, Encoding,
  Errors: string): TIOBase;
begin
  if Encoding <> '' then
    raise EPyTypeError.Create('hook_encoded.<locals>.openhook() got an ' +
      'unexpected keyword argument ''encoding''');
  Result := PyIO.IoOpen(Filename, Mode, -1, FEncoding, FErrors);
end;

function NewHooks: THooks;
begin
  if Hooks = nil then
    Hooks := TObjectList.Create(True);
  Result := THooks.Create;
  Hooks.Add(Result);
end;

function HookCompressed: TOpenHook;
begin
  Result := @NewHooks.Compressed;
end;

function HookEncoded(const Encoding, Errors: string): TOpenHook;
var
  H: THooks;
begin
  H := NewHooks;
  H.FEncoding := Encoding;
  H.FErrors := Errors;
  Result := @H.Encoded;
end;

{ ---- the command line ---- }

procedure Demo(const Args: array of string);
var
  Inplace: Boolean = False;
  Backup: string = '';
  Option: TOptPair;
  Files: TStringArray;
  F: TFileInput;
  Line, Star: string;
  N: Integer;
begin
  for Option in GetOptX.GetOpt(Args, 'ib:', [], Files) do
  begin
    if Option.Name = '-i' then
      Inplace := True;
    if Option.Name = '-b' then
      Backup := Option.Value;
  end;
  F := FIInput(Files, Inplace, Backup);
  try
    for Line in F do
    begin
      N := Length(Line);
      if (N > 0) and (Line[N] = #10) then
        Dec(N);
      if (N > 0) and (Line[N] = #13) then
        Dec(N);
      Star := '';
      if FIIsFirstLine then
        Star := '*';
      Sys.SysStdout.Write(Format('%d: %s[%d]%s %s'#10, [FILineno,
        FIFilename, FIFileLineno, Star, Copy(Line, 1, N)]));
    end;
    Sys.SysStdout.Write(Format('%d: %s[%d]'#10, [FILineno, FIFilename,
      FIFileLineno]));
  finally
    F.Free;
  end;
end;

finalization
  Hooks.Free;

end.
