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
    streams explicit); GetPass uses /dev/tty when available
    and otherwise stdin/stderr like CPython.
  - Windows console behaviour (win_getpass) is not ported;
    this is a Unix port. }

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
  ECHO_FLAG = 8;
  TCSAFLUSH = 2;

function ReadLineFromStream(Stream: TStream;
  out HadAny: Boolean): string;
var
  Buf: array[0..0] of Byte;
  N: Integer;
  PendingCR: Boolean;
begin
  Result := '';
  HadAny := False;
  PendingCR := False;
  while True do
  begin
    N := Stream.Read(Buf, 1);
    if N = 0 then
    begin
      if PendingCR then
        Result := Result + #10;
      Exit;
    end;
    HadAny := True;
    if PendingCR then
    begin
      PendingCR := False;
      if Buf[0] = 10 then
        Exit;
      Result := Result + #10;
    end;
    if Buf[0] = 10 then
      Exit;
    if Buf[0] = 13 then
    begin
      PendingCR := True;
      Continue;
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
  Warned := True;
  WriteStringTo(Output,
    'Warning: Password input may be echoed.' + #10);
  WriteStringTo(Output, Prompt);
  Result := ReadLineFromStream(Input, HadAny);
  if not HadAny then
    raise EGetpassError.Create('EOF');
end;

function GetUser: string;
const
  EnvNames: array[0..3] of string =
    ('LOGNAME', 'USER', 'LNAME', 'USERNAME');
var
  I: Integer;
  V: string;
  Uid: Integer;
  Pw: Pointer;
begin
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
  begin
    if libc_tcgetattr(Fd, @OldTermios[0]) = 0 then
    begin
      Move(OldTermios, NewTermios, SizeOf(NewTermios));
      { c_lflag is the 4th tcflag_t at offset 12 (Linux and
        Darwin/BSD termios layouts agree here) }
      Move(NewTermios[12], LFlag, 4);
      LFlag := LFlag and not UInt32(ECHO_FLAG);
      Move(LFlag, NewTermios[12], 4);
      try
        libc_tcsetattr(Fd, TCSAFLUSH, @NewTermios[0]);
        try
          FpWrite(Fd, Prompt[1], Length(Prompt));
          Result := ReadLineFromFd(Fd, HadAny);
          if not HadAny then
            raise EGetpassError.Create('EOF');
        finally
          libc_tcsetattr(Fd, TCSAFLUSH, @OldTermios[0]);
        end;
        FpWrite(Fd, NewLineByte, 1);
      finally
        FpClose(Fd);
      end;
      Exit;
    end;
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

end.
