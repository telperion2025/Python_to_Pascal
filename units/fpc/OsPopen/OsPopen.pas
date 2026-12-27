unit OsPopen;

{ OsPopen - popen, fdopen and device_encoding of Python's os module: a pipe to
  or from a shell command, a file object for an open descriptor, and the
  encoding of a terminal.

  Translated from CPython 3.12.13 Lib/os.py (popen, _wrap_close, fdopen) and
  Python/fileutils.c (_Py_device_encoding). See NOTICE.md for attribution and the change summary (PSF-2.0; full license
  text in LICENSE-PSF.txt).

  They are apart from the unit Os because they need Subprocess and PyIO, and
  Subprocess needs Os.

  Adaptations:
    - _wrap_close is TOsPipe. Its methods Read, ReadLine, NextLine, Write and
      Flush go to the stream; Stream has all the others.
    - Close gives a number, 0 where Python gives None. On Unix it is the exit
      code times 256 as in Python, so a command that was ended by a signal
      gives a number below 0.
    - Freeing the object closes it, as the end of a with block does in
      Python. Errors of this are not raised; call Close to see them.
    - On Windows a descriptor of Os belongs to the C library, and a file of
      PyIO has a handle of Windows. FdOpen gives the file a second handle of
      the open file, and closes the descriptor if CloseFd is True. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, Subprocess;

type
  { a proxy for a file whose close waits for the process }
  TOsPipe = class
  private
    FProc: TPopen;
    FStream: TTextIOBase;
  public
    constructor Create(AStream: TTextIOBase; AProc: TPopen);
    destructor Destroy; override;
    { close the stream and wait for the command; 0 for None }
    function Close: Int64;
    function Read(Size: Int64 = -1): string;
    function ReadLine(Limit: Int64 = -1): string;
    { False at the end; for x in f: of Python }
    function NextLine(out Line: string): Boolean;
    function Write(const S: string): Int64;
    procedure Flush;
    property Stream: TTextIOBase read FStream;
    property Process: TPopen read FProc;
  end;

{ Run a command in the shell. Mode 'r' reads what it prints, and mode 'w'
  writes what it reads. The caller frees the result. }
function POpen(const Cmd: string; const Mode: string = 'r';
  Buffering: Integer = -1): TOsPipe;

{ An open descriptor as a file object, which closes it. The arguments are
  those of open(). }
function FdOpen(Fd: PtrInt; const Mode: string = 'r';
  Buffering: Integer = -1; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone;
  CloseFd: Boolean = True): TIOBase;

{ device_encoding(fd): the encoding of the terminal behind a descriptor, and
  '' (None) when it is no terminal }
function DeviceEncoding(Fd: Integer): string;

implementation

uses
  {$IFDEF WINDOWS}Windows,{$ELSE}Locale,{$ENDIF} Os, StringX;

{$IFDEF WINDOWS}
function crt_get_osfhandle(Fd: Integer): PtrInt; cdecl;
  external 'msvcrt.dll' name '_get_osfhandle';
{$ENDIF}

constructor TOsPipe.Create(AStream: TTextIOBase; AProc: TPopen);
begin
  inherited Create;
  FStream := AStream;
  FProc := AProc;
end;

destructor TOsPipe.Destroy;
begin
  if (FProc <> nil) and not FStream.Closed then
    try
      Close;
    except
      { a command that has ended does not take the rest of the text; the
        caller sees this error when it calls Close itself }
      on EPyOSError do ;
    end;
  { the stream belongs to the process object }
  FProc.Free;
  inherited Destroy;
end;

function TOsPipe.Close: Int64;
begin
  FStream.Close;
  Result := FProc.Wait;
  {$IFNDEF WINDOWS}
  { shift left to match old behavior; a shift of a negative number in
    Python is a multiplication }
  Result := Result * 256;
  {$ENDIF}
end;

function TOsPipe.Read(Size: Int64): string;
begin
  Result := FStream.Read(Size);
end;

function TOsPipe.ReadLine(Limit: Int64): string;
begin
  Result := FStream.ReadLine(Limit);
end;

function TOsPipe.NextLine(out Line: string): Boolean;
begin
  Result := FStream.NextLine(Line);
end;

function TOsPipe.Write(const S: string): Int64;
begin
  Result := FStream.Write(S);
end;

procedure TOsPipe.Flush;
begin
  FStream.Flush;
end;

function POpen(const Cmd, Mode: string; Buffering: Integer): TOsPipe;
var
  Opt: TPopenOptions;
  Proc: TPopen;
begin
  { DOWNPORT: raise -> error code }
  if (Mode <> 'r') and (Mode <> 'w') then
    raise EPyValueError.Create('invalid mode ' +
      StringX.PythonReprStr(Mode));
  if Buffering = 0 then
    raise EPyValueError.Create(
      'popen() does not support unbuffered streams');
  Opt := Subprocess.PopenOptions;
  Opt.Shell := True;
  Opt.Text := tsTrue;
  Opt.BufSize := Buffering;
  if Mode = 'r' then
    Opt.Stdout := Subprocess.StdPipe
  else
    Opt.Stdin := Subprocess.StdPipe;
  Proc := TPopen.Create(Subprocess.ArgsOf(Cmd), Opt);
  if Mode = 'r' then
    Result := TOsPipe.Create(Proc.Stdout as TTextIOBase, Proc)
  else
    Result := TOsPipe.Create(Proc.Stdin as TTextIOBase, Proc);
end;

function FdOpen(Fd: PtrInt; const Mode: string; Buffering: Integer;
  const Encoding, Errors, Newline: string; CloseFd: Boolean): TIOBase;
{$IFDEF WINDOWS}
const
  { a number that is never a handle }
  NoHandle = $7FFFFFFC;
var
  Mine: THandle;
  Old: PtrInt;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  Mine := NoHandle;
  Old := crt_get_osfhandle(Fd);
  { both handles have the same position in the file }
  if (Old <> -1) and not Windows.DuplicateHandle(Windows.GetCurrentProcess,
    THandle(Old), Windows.GetCurrentProcess, @Mine, 0, False,
    DUPLICATE_SAME_ACCESS) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(Windows.GetLastError);
  try
    { for a descriptor that is not open, this raises the error of an invalid
      handle, after it has looked at the mode }
    Result := PyIO.IoOpenFd(PtrInt(Mine), Mode, Buffering, Encoding, Errors,
      Newline, True);
  except
    { the descriptor stays open, as in Python }
    if Old <> -1 then
      Windows.CloseHandle(Mine);
    raise;
  end;
  if CloseFd then
    Os.OsClose(Fd);
  {$ELSE}
  Result := PyIO.IoOpenFd(Fd, Mode, Buffering, Encoding, Errors, Newline,
    CloseFd);
  {$ENDIF}
end;

{ _Py_device_encoding }
function DeviceEncoding(Fd: Integer): string;
{$IFDEF WINDOWS}
var
  Page: UINT;
{$ENDIF}
begin
  Result := '';
  if not Os.OsIsatty(Fd) then
    Exit;
  {$IFDEF WINDOWS}
  Page := 0;
  if Fd = 0 then
    Page := GetConsoleCP
  else if (Fd = 1) or (Fd = 2) then
    Page := GetConsoleOutputCP;
  { 0 when the program has no console }
  if Page <> 0 then
    Result := 'cp' + IntToStr(Page);
  {$ELSE}
  Result := Locale.GetEncoding;
  {$ENDIF}
end;

end.
