unit SceneKit;

{ SceneKit - runs the scenes of the tests of Readline and Cmd: keys are typed
  into a program in a terminal of its own.

  Own work, no Python module. A test program starts itself with the argument
  --scene. It writes what happens to the file named by RL_LOG, and RL_MODE
  says what it has to do; src/readline_goldens.py does the same with
  Python. For Unix only. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{ The log of one scene. Keys has the keys for each prompt, with #30 between
  them. Prompt is the prompt, which may have a %d for its number. Terminal
  gets what the terminal showed. }
function PlayScene(const Mode, Keys, Prompt: string;
  out Terminal: string): string;
{ the text of a file }
function ReadAll(const Path: string): string;

implementation

{$IFDEF UNIX}
uses
  SysUtils, Classes, BaseUnix, PExpect;

function ReadAll(const Path: string): string;
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Result := '';
    SetLength(Result, Stream.Size);
    if Result <> '' then
      Stream.ReadBuffer(Result[1], Length(Result));
  finally
    Stream.Free;
  end;
end;

function PlayScene(const Mode, Keys, Prompt: string;
  out Terminal: string): string;
var
  Child: TSpawn;
  LogName, Shown: string;
  Part, Before: string;
  Number, Cut, Size, Rounds: Integer;
begin
  { several of these tests can run at the same time }
  LogName := GetTempDir + 'scene_' + IntToStr(FpGetpid) + '.log';
  Shown := '';
  Child := TSpawn.CreateArgs(ParamStr(0), ['--scene'], '',
    ['RL_LOG=' + LogName, 'RL_MODE=' + Mode, 'TERM=xterm',
    'INPUTRC=/dev/null', 'LC_ALL=C.UTF-8',
    'PATH=' + GetEnvironmentVariable('PATH')]);
  try
    Child.DelayBeforeSend := 0;
    Number := 0;
    for Part in Keys.Split([#30]) do
    begin
      Inc(Number);
      if Pos('%d', Prompt) > 0 then
        Child.ExpectExact(Format(Prompt, [Number]))
      else
        Child.ExpectExact(Prompt);
      Shown := Shown + Child.Before + Child.After;
      { Ctrl-C drops what the program has not read yet, so wait for it }
      Cut := Pos(#3, Part);
      if Cut > 1 then
      begin
        Before := Copy(Part, 1, Cut - 1);
        Child.Send(Before);
        Child.ExpectExact(Before);
        Shown := Shown + Child.Before + Child.After;
      end;
      if Cut > 0 then
      begin
        Size := Length(ReadAll(LogName));
        Child.Send(#3);
        { what follows would be dropped as well, if it came too soon: wait
          until the program has written something, but not for ever }
        Rounds := 0;
        while (Cut < Length(Part)) and (Rounds < 1000) and
          (Length(ReadAll(LogName)) = Size) do
        begin
          Sleep(10);
          Inc(Rounds);
        end;
      end;
      if Cut < Length(Part) then
        Child.Send(Copy(Part, Cut + 1, Length(Part)));
    end;
    Shown := Shown + Child.Read;
    Child.Wait;
  finally
    Child.Free;
  end;
  Terminal := Shown;
  Result := ReadAll(LogName);
  DeleteFile(LogName);
end;
{$ELSE}
function ReadAll(const Path: string): string;
begin
  Result := Path;
end;

function PlayScene(const Mode, Keys, Prompt: string;
  out Terminal: string): string;
begin
  { no such terminal on Windows }
  Terminal := '';
  Result := Mode + Keys + Prompt;
end;
{$ENDIF}

end.
