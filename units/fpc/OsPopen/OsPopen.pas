unit OsPopen;

{ OsPopen - popen and fdopen of Python's os module: a pipe to or from a shell
  command, and a file object for an open descriptor.

  Translated from CPython 3.12.13 Lib/os.py (popen, _wrap_close, fdopen). See
  NOTICE.md for attribution and the change summary (PSF-2.0; full license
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
      Python. Errors of this are not raised; call Close to see them. }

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

implementation

uses
  StringX;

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
begin
  Result := PyIO.IoOpenFd(Fd, Mode, Buffering, Encoding, Errors, Newline,
    CloseFd);
end;

end.
