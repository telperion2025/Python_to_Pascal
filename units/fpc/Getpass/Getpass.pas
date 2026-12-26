unit Getpass;

{ Getpass - Pascal port of Python's getpass module (subset).

  Ported from CPython 3.12 Lib/getpass.py: getuser()
  (LOGNAME/USER/LNAME/USERNAME environment cascade, then
  the password database) and unix_getpass (prompt on
  /dev/tty with ECHO disabled via termios, falling back to
  stdin with a GetPassWarning-equivalent notice).

  Documented adaptations:
  - Password-database lookup uses libc getpwuid like
    CPython's pwd module (which also sees OpenDirectory
    users on macOS); a missing entry raises
    EGetpassError('getpwuid() failed') (CPython raises
    KeyError from pwd.getpwuid).
  - CPython's EOFError (input closed) and the
    GetPassWarning warning map to EGetpassError and the
    Warned out-parameter of GetPassFromStreams; the
    fallback warning line is written to the prompt stream
    exactly as CPython's fallback_getpass prints it.
  - GetPassFromStreams is the testable core (input/output
    streams explicit; lines read as sys.stdin's universal
    newlines); GetPass uses /dev/tty when available
    and otherwise stdin/stderr like CPython.
  - On Windows the behaviour is CPython's there: getuser() reads
    the same environment cascade and then fails as CPython 3.12
    does when the pwd module is missing ("No module named
    'pwd'"); getpass() is win_getpass, reading the console with
    the C runtime's _getwch (no echo; Enter ends, Ctrl+C
    interrupts, Backspace deletes) and _putwch. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes;

type
  EGetpassError = class(Exception);

function GetUser: string;
function GetPass(const Prompt: string = 'Password: '): string;
function GetPassFromStreams(const Prompt: string;
  Input, Output: TStream;
  out Warned: Boolean): string;

implementation

{$IFDEF UNIX}
uses
  BaseUnix, UnixType;

function libc_tcgetattr(Fd: Integer;
  Termios: Pointer): Integer; cdecl;
  external 'c' name 'tcgetattr';

function libc_tcsetattr(Fd, Action: Integer;
  Termios: Pointer): Integer; cdecl;
  external 'c' name 'tcsetattr';

function libc_getpwuid(Uid: UInt32): Pointer; cdecl;
  external 'c' name 'getpwuid';

function libc_getenv(Name: PChar): PChar; cdecl;
  external 'c' name 'getenv';

const
  { the flag that shows what is typed }
  { where c_lflag starts in termios: a flag field has 8 bytes on macOS and 4
    on Linux }
  {$IFDEF DARWIN}
  LFLAG_OFFSET = 24;
  {$ELSE}
  LFLAG_OFFSET = 12;
  {$ENDIF}
  ECHO_FLAG = 8;
  { set it when all is written, and forget what was typed before }
  TCSAFLUSH = 2;
{$ELSE}
{ The C runtime's console I/O, as CPython's msvcrt.getwch/putwch. }
function crt_getwch: WideChar; cdecl; external 'msvcrt.dll' name '_getwch';
function crt_putwch(C: WideChar): WideChar; cdecl;
  external 'msvcrt.dll' name '_putwch';
{$ENDIF}

{ sys.stdin.readline() in universal-newlines mode: '\n', '\r\n' and a
  lone '\r' each end a line and read as '\n' (dropped by _raw_input).
  After a '\r' the next byte is peeked; a non-LF byte is pushed back
  by seeking one byte (streams that cannot seek lose it). }
function ReadLineFromStream(Stream: TStream;
  out HadAny: Boolean): string;
var
  Buf: array[0..0] of Byte;
begin
  Result := '';
  HadAny := False;
  while Stream.Read(Buf, 1) = 1 do
  begin
    { so that the caller can tell an empty line from the end }
    HadAny := True;
    { LF ends the line }
    if Buf[0] = 10 then
      Exit;
    if Buf[0] = 13 then
    begin
      { LF after CR belongs to the same end }
      if (Stream.Read(Buf, 1) = 1) and (Buf[0] <> 10) then
        try
          Stream.Seek(-1, soCurrent);
        except
          on EStreamError do ;
        end;
      Exit;
    end;
    Result := Result + Char(Buf[0]);
  end;
end;

procedure WriteStringTo(Stream: TStream; const S: string);
begin
  if Length(S) > 0 then
    Stream.Write(S[1], Length(S));
end;

function GetPassFromStreams(const Prompt: string;
  Input, Output: TStream; out Warned: Boolean): string;
var
  HadAny: Boolean;
begin
  { a stream always shows what is typed }
  Warned := True;
  WriteStringTo(Output,
    'Warning: Password input may be echoed.' + #10);
  WriteStringTo(Output, Prompt);
  Result := ReadLineFromStream(Input, HadAny);
  { the stream has ended before the line began }
  if not HadAny then
    raise EGetpassError.Create('EOF');
end;

function GetUser: string;
{$IFDEF UNIX}
const
  EnvNames: array[0..3] of string =
    ('LOGNAME', 'USER', 'LNAME', 'USERNAME');
var
  I: Integer;
  V: string;
  Uid: Integer;
  Pw: Pointer;
begin
  { the first name that is set and not empty }
  for I := 0 to 3 do
  begin
    { libc getenv (not SysUtils, which snapshots the
      environment at first use on some platforms) }
    if libc_getenv(PChar(EnvNames[I])) <> nil then
      V := StrPas(libc_getenv(PChar(EnvNames[I])))
    else
      V := '';
    if V <> '' then
      Exit(V);
  end;
  Uid := Integer(FpGetuid);
  { struct passwd starts with pw_name (char*) on both Linux
    and Darwin; use the C library lookup like CPython's pwd }
  Pw := libc_getpwuid(UInt32(Uid));
  if Pw <> nil then
  begin
    Result := StrPas(PChar(Pw^));
    Exit;
  end;
  raise EGetpassError.Create('getpwuid() failed');
end;
{$ELSE}
const
  EnvNames: array[0..3] of string =
    ('LOGNAME', 'USER', 'LNAME', 'USERNAME');
var
  I: Integer;
  V: string;
begin
  { Windows reads the live environment through SysUtils }
  for I := 0 to 3 do
  begin
    V := GetEnvironmentVariable(EnvNames[I]);
    if V <> '' then
      Exit(V);
  end;
  { CPython 3.12 then imports pwd, which Windows does not have }
  raise EGetpassError.Create('No module named ''pwd''');
end;
{$ENDIF}

{$IFDEF UNIX}
function ReadLineFromFd(Fd: Integer;
  out HadAny: Boolean): string;
var
  B: Byte;
  N: Integer;
begin
  Result := '';
  HadAny := False;
  while True do
  begin
    N := FpRead(Fd, B, 1);
    if N <= 0 then
      Break;
    HadAny := True;
    if B = 10 then
      Break;
    if B = 13 then
    begin
      { consume optional LF }
      N := FpRead(Fd, B, 1);
      Break;
    end;
    Result := Result + Char(B);
  end;
end;

function GetPass(const Prompt: string): string;
var
  Fd: Integer;
  OldTermios, NewTermios: array[0..255] of Byte;
  HadAny: Boolean;
  LFlag: UInt32;
  WarnLine: string;
  NewLineByte: Byte;
begin
  NewLineByte := 10;
  Fd := FpOpen('/dev/tty', O_RDWR or O_NOCTTY);
  if Fd >= 0 then
  { there is a terminal, so ask there }
  begin
    if libc_tcgetattr(Fd, @OldTermios[0]) = 0 then
    begin
      { a copy, so that the old state can be set again }
      Move(OldTermios, NewTermios, SizeOf(NewTermios));
      { c_lflag is the fourth of the flag fields }
      Move(NewTermios[LFLAG_OFFSET], LFlag, 4);
      LFlag := LFlag and not UInt32(ECHO_FLAG);
      Move(LFlag, NewTermios[LFLAG_OFFSET], 4);
      try
        libc_tcsetattr(Fd, TCSAFLUSH, @NewTermios[0]);
        try
          { the question goes to the terminal, not to the output }
          if Prompt <> '' then
            FpWrite(Fd, Prompt[1], Length(Prompt));
          Result := ReadLineFromFd(Fd, HadAny);
          if not HadAny then
            raise EGetpassError.Create('EOF');
        { also after an error, or the terminal would stay silent }
        finally
          libc_tcsetattr(Fd, TCSAFLUSH, @OldTermios[0]);
        { the end of the line was not shown either }
        end;
        FpWrite(Fd, NewLineByte, 1);
      finally
        FpClose(Fd);
      { the system closes nothing by itself }
      end;
      Exit;
    end;
    { it is no real terminal }
    FpClose(Fd);
  end;
  { fallback: stdin without echo control (CPython
    fallback_getpass: warning line + prompt on stderr) }
  WarnLine := 'Warning: Password input may be echoed.' + #10;
  FpWrite(2, WarnLine[1], Length(WarnLine));
  if Length(Prompt) > 0 then
    FpWrite(2, Prompt[1], Length(Prompt));
  Result := ReadLineFromFd(0, HadAny);
  if not HadAny then
    raise EGetpassError.Create('EOF');
end;
{$ELSE}
{ CPython win_getpass }
function GetPass(const Prompt: string): string;
var
  W: UnicodeString;
  C: WideChar;
  I: Integer;
begin
  W := UTF8Decode(Prompt);
  for I := 1 to Length(W) do
    crt_putwch(W[I]);
  W := '';
  { character by character, as nothing is shown }
  while True do
  begin
    C := crt_getwch;
    if (C = #13) or (C = #10) then
      Break;
    { the key Ctrl+C }
    if C = #3 then
      raise EGetpassError.Create('KeyboardInterrupt');
    { the key Backspace takes the last one away }
    if C = #8 then
    begin
      if Length(W) > 0 then
        SetLength(W, Length(W) - 1);
    end
    else
      W := W + C;
  { the end of the line was not shown }
  end;
  crt_putwch(#13);
  crt_putwch(#10);
  Result := UTF8Encode(W);
end;
{$ENDIF}

end.
