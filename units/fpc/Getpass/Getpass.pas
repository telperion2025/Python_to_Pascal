unit Getpass;

{ Getpass - Free Pascal port of Python's getpass module: asking for a
  password without showing it, and the name of the user.

  Translated from CPython 3.12.13 Lib/getpass.py: getpass() in its forms
  for Unix, Windows and streams without a terminal, _raw_input() and
  getuser(). See NOTICE.md for attribution and the change summary (PSF-2.0;
  full license text in LICENSE-PSF.txt).

  Adaptations:
    - Streams are the text streams of PyIO, and nil is None. Standard input
      and error are SysStdin and SysStderr of Sys.
    - GetPassWarning is EGetPassWarning, issued through the unit Warnings.
    - An end of the input is EPyEOFError, termios.error is ETermiosError,
      and Ctrl+C at a Windows console is EGetPassInterrupt, whose Python
      name is KeyboardInterrupt.
    - GetUser reads OsEnviron of Os. Without a name there it asks PwdX, so
      on Windows it is EPyModuleNotFoundError, as in Python 3.12. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, PyIO, Warnings;

type
  EGetPassWarning = class(EUserWarning);

  { termios.error }
  ETermiosError = class(EPyError)
  public
    function PyName: string; override;
  end;

  { KeyboardInterrupt }
  EGetPassInterrupt = class(EPyError)
  public
    function PyName: string; override;
  end;

{ The name of the user }
function GetUser: string;
{ getpass(): asks with Prompt and gives the line that is typed. Stream
  shows the question; without one it is the terminal, or else standard
  error }
function GetPass(const Prompt: string = 'Password: ';
  Stream: TTextIOBase = nil): string;
{ fallback_getpass(): the same where the echo cannot be turned off. It
  warns, and reads standard input }
function FallbackGetPass(const Prompt: string = 'Password: ';
  Stream: TTextIOBase = nil): string;
{ _raw_input(): asks on Stream and reads a line from Source }
function RawInput(const Prompt: string = ''; Stream: TTextIOBase = nil;
  Source: TTextIOBase = nil): string;

implementation

uses
  {$IFDEF UNIX}BaseUnix, TermIO, {$ENDIF}Codecs, Os, PwdX, Sys;

{$IFNDEF UNIX}
{ The C runtime's console I/O, as CPython's msvcrt.getwch/putwch. }
function crt_getwch: WideChar; cdecl; external 'msvcrt.dll' name '_getwch';
function crt_putwch(C: WideChar): WideChar; cdecl;
  external 'msvcrt.dll' name '_putwch';
{$ENDIF}

function ETermiosError.PyName: string;
begin
  Result := 'error';
end;

function EGetPassInterrupt.PyName: string;
begin
  Result := 'KeyboardInterrupt';
end;

function RawInput(const Prompt: string; Stream: TTextIOBase;
  Source: TTextIOBase): string;
begin
  { This doesn't save the string in the GNU readline history. }
  if Stream = nil then
    Stream := Sys.SysStderr;
  if Source = nil then
    Source := Sys.SysStdin;
  if Prompt <> '' then
  begin
    try
      Stream.Write(Prompt);
    except
      on ECodecsUnicodeEncodeError do
        { Use replace error handler to get as much as possible printed. }
        Stream.Write(Codecs.CodecDecodeBytes(Codecs.CodecEncodeText(Prompt,
          Stream.Encoding, 'replace'), Stream.Encoding));
    end;
    Stream.Flush;
  end;
  if Source = nil then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''readline''');
  Result := Source.ReadLine;
  if Result = '' then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('');
  if Result[Length(Result)] = #10 then
    SetLength(Result, Length(Result) - 1);
end;

function FallbackGetPass(const Prompt: string; Stream: TTextIOBase): string;
begin
  Warnings.Warn('Can not control echo on the terminal.', EGetPassWarning,
    'getpass.py');
  if Stream = nil then
    Stream := Sys.SysStderr;
  Stream.Write('Warning: Password input may be echoed.'#10);
  Result := RawInput(Prompt, Stream);
end;

{$IFDEF UNIX}
function NewTermiosError(Code: LongInt): ETermiosError;
begin
  Result := ETermiosError.Create('(' + IntToStr(Code) + ', ''' +
    PyErrors.PyStrError(Code) + ''')');
end;

{ termios.tcgetattr }
procedure GetAttributes(Fd: LongInt; out Attributes: Termios);
begin
  Attributes := Default(Termios);
  if TermIO.TCGetAttr(Fd, Attributes) <> 0 then
    { DOWNPORT: raise -> error code }
    raise NewTermiosError(fpgeterrno);
end;

{ termios.tcsetattr, once all is written; what was typed before is lost }
procedure SetAttributes(Fd: LongInt; const Attributes: Termios);
begin
  if TermIO.TCSetAttr(Fd, TCSAFLUSH, Attributes) <> 0 then
    { DOWNPORT: raise -> error code }
    raise NewTermiosError(fpgeterrno);
end;

{ the terminal of the program as text; EPyOSError if it has none }
function OpenTerminal: TTextIOWrapper;
var
  Tty: TFileIO;
begin
  Tty := TFileIO.CreateFd(Os.OsOpen('/dev/tty', O_RDWR or O_NOCTTY), 'w+');
  try
    Result := TTextIOWrapper.Create(Tty);
  except
    Tty.Free;
    { DOWNPORT: raise -> error code }
    raise;
  end;
end;

{ unix_getpass() }
function GetPass(const Prompt: string; Stream: TTextIOBase): string;
var
  Fd: PtrInt;
  Terminal: TTextIOWrapper;
  Source: TTextIOBase;
  OldState, NewState: Termios;
  Done: Boolean;
begin
  Result := '';
  Fd := -1;
  Terminal := nil;
  Done := False;
  try
    try
      { Always try reading and writing directly on the tty first. }
      Terminal := OpenTerminal;
      Fd := Terminal.Fileno;
      Source := Terminal;
      if Stream = nil then
        Stream := Source;
    except
      on EPyOSError do
      begin
        { If that fails, see if stdin can be controlled. }
        FreeAndNil(Terminal);
        try
          if Sys.SysStdin <> nil then
            Fd := Sys.SysStdin.Fileno;
        except
          { io.UnsupportedOperation is a ValueError too }
          on EPyUnsupportedOperation do ;
          on EPyValueError do ;
        end;
        if Fd < 0 then
          Result := FallbackGetPass(Prompt, Stream);
        Source := Sys.SysStdin;
        if Stream = nil then
          Stream := Sys.SysStderr;
      end;
    end;

    if Fd >= 0 then
      try
        GetAttributes(Fd, OldState);
        NewState := OldState;
        NewState.c_lflag := NewState.c_lflag and not ECHO;
        try
          SetAttributes(Fd, NewState);
          Result := RawInput(Prompt, Stream, Source);
          Done := True;
        finally
          SetAttributes(Fd, OldState);
          Stream.Flush;  { issue7208 }
        end;
      except
        on ETermiosError do
        begin
          { RawInput succeeded. The final SetAttributes failed. Reraise
            instead of leaving the terminal in an unknown state. }
          if Done then
            { DOWNPORT: raise -> error code }
            raise;
          { We can't control the tty or stdin. Give up and use normal IO.
            FallbackGetPass issues an appropriate warning. }
          if Stream <> Source then
            { clean up unused file objects before blocking }
            FreeAndNil(Terminal);
          Result := FallbackGetPass(Prompt, Stream);
        end;
      end;

    Stream.Write(#10);
  finally
    Terminal.Free;
  end;
end;
{$ELSE}
{ win_getpass(): asks at the console, without echo }
function GetPass(const Prompt: string; Stream: TTextIOBase): string;
var
  W: UnicodeString;
  C: WideChar;
  I: Integer;
begin
  if Sys.SysStdin <> TTextIOBase(Sys.SysStdin0) then
    Exit(FallbackGetPass(Prompt, Stream));

  W := UTF8Decode(Prompt);
  for I := 1 to Length(W) do
    crt_putwch(W[I]);
  W := '';
  while True do
  begin
    C := crt_getwch;
    if (C = #13) or (C = #10) then
      Break;
    { the key Ctrl+C }
    if C = #3 then
      { DOWNPORT: raise -> error code }
      raise EGetPassInterrupt.Create('');
    { the key Backspace takes the last one away }
    if C = #8 then
    begin
      if Length(W) > 0 then
        SetLength(W, Length(W) - 1);
    end
    else
      W := W + C;
  end;
  crt_putwch(#13);
  crt_putwch(#10);
  Result := UTF8Encode(W);
end;
{$ENDIF}

function GetUser: string;
const
  NAMES: array[0..3] of string = ('LOGNAME', 'USER', 'LNAME', 'USERNAME');
var
  I: Integer;
begin
  for I := 0 to High(NAMES) do
  begin
    Result := Os.OsEnviron.Get(NAMES[I]);
    if Result <> '' then
      Exit;
  end;

  { If this fails, the exception will "explain" why }
  Result := PwdX.GetPwUid({$IFDEF UNIX}FpGetuid{$ELSE}0{$ENDIF}).PwName;
end;

end.
