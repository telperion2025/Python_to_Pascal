program test_Getpass;

{ Console test runner for Getpass. Goldens from real
  CPython 3.12 getpass (probed 2026-12-12). The /dev/tty
  echo-off path is not exercised here (no controlling
  terminal in CI); GetPassFromStreams covers the fallback
  logic deterministically. Exits 0 on success, 1 on failure.
  TestGoldens replays src/getpass_goldens.py (CPython 3.12.13). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Getpass
  {$IFDEF UNIX}, BaseUnix{$ENDIF}{$IFDEF WINDOWS}, Windows{$ENDIF};

{$IFDEF UNIX}
function libc_setenv(Name, Value: PChar;
  Overwrite: Integer): Integer; cdecl;
  external 'c' name 'setenv';

function libc_unsetenv(Name: PChar): Integer; cdecl;
  external 'c' name 'unsetenv';

function libc_getpwuid_test(Uid: UInt32): Pointer; cdecl;
  external 'c' name 'getpwuid';

procedure SetEnv(const Name, Value: string);
begin
  libc_setenv(PChar(Name), PChar(Value), 1);
end;

procedure UnsetEnv(const Name: string);
begin
  libc_unsetenv(PChar(Name));
end;
{$ELSE}
procedure SetEnv(const Name, Value: string);
begin
  Windows.SetEnvironmentVariable(PChar(Name), PChar(Value));
end;

procedure UnsetEnv(const Name: string);
begin
  Windows.SetEnvironmentVariable(PChar(Name), nil);
end;
{$ENDIF}

var
  Caught: Boolean;
  EMsg: string;
  OldEnv: array[0..3] of string;
  OldSet: array[0..3] of Boolean;
  InStream, OutStream: TMemoryStream;
  Warned: Boolean;
  ResultStr, OutText: string;
  I, Uid: Integer;
  ExpectedUser: string;
  Pw: Pointer;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function StreamText(S: TMemoryStream): string;
begin
  Result := '';
  SetLength(Result, S.Size);
  if S.Size > 0 then
  begin
    S.Position := 0;
    S.Read(Result[1], S.Size);
  end;
end;

procedure SetInput(const S: string);
begin
  InStream := TMemoryStream.Create;
  if Length(S) > 0 then
    InStream.Write(S[1], Length(S));
  InStream.Position := 0;
  OutStream := TMemoryStream.Create;
end;

procedure FreeStreams;
begin
  InStream.Free;
  OutStream.Free;
end;


{$I getpass_goldens.inc}

{ CPython 3.12.13 goldens (src/getpass_goldens.py): fallback_getpass
  over a universal-newlines text stdin, called until EOFError. }
procedure TestGoldens;
var
  I, Mark: Integer;
  Got, Line: string;
  Warned, AtEof: Boolean;
begin
  for I := 0 to GpGoldenCount - 1 do
  begin
    SetInput(GpGoldenInputs[I]);
    try
      Got := '';
      AtEof := False;
      while not AtEof do
      begin
        if Got <> '' then
          Got := Got + #2;
        Mark := OutStream.Size;
        try
          Line := GetPassFromStreams(GpGoldenPrompts[I], InStream,
            OutStream, Warned);
          Got := Got + 'OK ' + Line + #1 +
            Copy(StreamText(OutStream), Mark + 1, MaxInt);
        except
          on E: EGetpassError do
          begin
            Got := Got + 'EOF ' + Copy(StreamText(OutStream), Mark + 1, MaxInt);
            AtEof := True;
          end;
        end;
        OutStream.Position := OutStream.Size;
      end;
    finally
      FreeStreams;
    end;
    CheckStr(GpGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
end;

const
  EnvNames: array[0..3] of string =
    ('LOGNAME', 'USER', 'LNAME', 'USERNAME');

begin
  for I := 0 to 3 do
  begin
    OldEnv[I] := SysUtils.GetEnvironmentVariable(EnvNames[I]);
    OldSet[I] := OldEnv[I] <> '';
  end;

  { environment cascade (probed) }
  UnsetEnv('LOGNAME');
  SetEnv('USER', 'envuser');
  CheckStr('envuser', GetUser, 'getuser USER golden');
  SetEnv('LOGNAME', 'loguser');
  CheckStr('loguser', GetUser, 'getuser LOGNAME wins golden');
  SetEnv('LOGNAME', '');
  CheckStr('envuser', GetUser, 'getuser empty skipped golden');
  for I := 0 to 3 do
    UnsetEnv(EnvNames[I]);

  {$IFDEF UNIX}
  { password database fallback (probed on this machine) }
  Uid := Integer(FpGetuid);
  Pw := libc_getpwuid_test(UInt32(Uid));
  if Pw <> nil then
    ExpectedUser := StrPas(PChar(Pw^))
  else
    ExpectedUser := '';
  Check(ExpectedUser <> '', 'passwd entry exists golden');
  CheckStr(ExpectedUser, GetUser, 'getuser passwd golden');
  {$ELSE}
  { no pwd module on Windows: CPython 3.12 fails the import }
  ResetCatch;
  try
    GetUser;
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'getuser no pwd raises golden');
  CheckStr('No module named ''pwd''', EMsg, 'getuser no pwd msg golden');
  {$ENDIF}

  for I := 0 to 3 do
    if OldSet[I] then
      SetEnv(EnvNames[I], OldEnv[I])
    else
      UnsetEnv(EnvNames[I]);

  { fallback stream behaviour (probed) }
  SetInput('secret' + #10 + 'rest');
  ResultStr := GetPassFromStreams('Password: ', InStream,
    OutStream, Warned);
  CheckStr('secret', ResultStr, 'fallback secret golden');
  Check(Warned, 'fallback warned golden');
  OutText := StreamText(OutStream);
  CheckStr('Warning: Password input may be echoed.' + #10 +
    'Password: ', OutText, 'fallback output golden');
  FreeStreams;

  SetInput('no-newline');
  ResultStr := GetPassFromStreams('', InStream,
    OutStream, Warned);
  CheckStr('no-newline', ResultStr, 'fallback partial line golden');
  FreeStreams;

  SetInput('');
  ResetCatch;
  try
    ResultStr := GetPassFromStreams('Password: ', InStream,
      OutStream, Warned);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  Check(Caught, 'fallback EOF raises golden');
  CheckStr('Warning: Password input may be echoed.' + #10 +
    'Password: ', StreamText(OutStream),
    'fallback EOF output golden');
  FreeStreams;

  SetInput('a' + #13 + #10 + 'b');
  ResultStr := GetPassFromStreams('', InStream,
    OutStream, Warned);
  CheckStr('a', ResultStr, 'fallback CRLF golden');
  FreeStreams;

  TestGoldens;

  if TestFinish <> 0 then
    Halt(1);
end.
