unit PyAudit;

{ PyAudit - Python's audit events (PEP 578), for the units that raise them.

  Translated from sys_audit_tuple, sys_audit and sys_addaudithook of
  CPython 3.12.13 Python/sysmodule.c. The unit Sys offers the same as
  SysAudit and SysAddAuditHook; it is apart from that one so that a unit
  can raise events without the standard streams and the traceback of Sys.

    procedure Watch(const Event: string; const Args: array of const);
    begin
      if Event = 'socket.connect' then
        WriteLn(Event, PyAudit.AuditArgsRepr(Args));
    end;

    PyAudit.AuditAddHook(@Watch);

  A hook sees each event before the operation, and stops the operation when
  it raises an exception. Hooks stay until the program ends. They are called
  in the thread that raises the event.

  The names of the events and the order of their arguments are Python's.
  Adaptations:
  - The arguments are an array of const. Self is the Pascal object
    (vtObject), None a nil pointer, bytes and text are both strings, and a
    tuple, a list or a dict is a string with its repr().
  - AuditArgsRepr gives the arguments as Python shows a tuple. An object is
    its class name between < and >. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

type
  TAuditHook = procedure(const Event: string; const Args: array of const);
  TAuditMethod = procedure(const Event: string;
    const Args: array of const) of object;
  { arguments that are made one by one }
  TAuditArgs = array of TVarRec;

procedure AuditAddHook(Hook: TAuditHook);
procedure AuditAddHook(Hook: TAuditMethod);
{ calls the hooks. An exception that a hook raises comes out of here and
  stops the operation. }
procedure AuditEvent(const Event: string; const Args: array of const);
{ True if there is a hook; for arguments that take time to make }
function Auditing: Boolean;
{ forgets all hooks, as the end of an interpreter does; Sys calls it }
procedure AuditClearHooks;
{ arguments for an array of TVarRec, where one may be None: HasValue False.
  The text must live until the event is over. }
function AuditBool(Value: Boolean): TVarRec;
function AuditText(const S: AnsiString; HasValue: Boolean = True): TVarRec;
function AuditInt(constref Value: Int64; HasValue: Boolean = True): TVarRec;
{ '(1, ''x'', None)' }
function AuditArgsRepr(const Args: array of const): string;

implementation

uses
  SysUtils, PyErrors, Json, StringX;

type
  TAuditEntry = record
    Proc: TAuditHook;
    Method: TAuditMethod;
  end;

var
  Lock: TRTLCriticalSection;
  Hooks: array of TAuditEntry;

function Auditing: Boolean;
begin
  Result := Hooks <> nil;
end;

{ calls all hooks; one that raises stops the event }
procedure AuditEvent(const Event: string; const Args: array of const);
var
  Now: array of TAuditEntry;
  I: Integer;
begin
  { nearly every program has no hook }
  if Hooks = nil then
    Exit;
  { only the reference to the array is copied; it is never changed in place }
  EnterCriticalSection(Lock);
  Now := Hooks;
  LeaveCriticalSection(Lock);
  for I := 0 to High(Now) do
    if Assigned(Now[I].Proc) then
      Now[I].Proc(Event, Args)
    else
      Now[I].Method(Event, Args);
end;

{ one entry holds a plain procedure or a method }
procedure AddEntry(const Entry: TAuditEntry);
var
  More: array of TAuditEntry;
  I: Integer;
begin
  { Invoke existing audit hooks to allow them an opportunity to abort. }
  try
    AuditEvent('sys.addaudithook', []);
  except
    on E: Exception do
    begin
      { We do not report errors derived from Exception, and SystemExit is
        not one in Python }
      if (E is EPyError) and (EPyError(E).PyName = 'SystemExit') then
        raise;
      Exit;
    end;
  end;
  EnterCriticalSection(Lock);
  try
    { a new array, for AuditEvent may be at work with the old one }
    More := nil;
    SetLength(More, Length(Hooks) + 1);
    for I := 0 to High(Hooks) do
      More[I] := Hooks[I];
    More[High(More)] := Entry;
    Hooks := More;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure AuditAddHook(Hook: TAuditHook);
var
  Entry: TAuditEntry;
begin
  Entry.Proc := Hook;
  Entry.Method := nil;
  AddEntry(Entry);
end;

procedure AuditAddHook(Hook: TAuditMethod);
var
  Entry: TAuditEntry;
begin
  Entry.Proc := nil;
  Entry.Method := Hook;
  AddEntry(Entry);
end;

procedure AuditClearHooks;
begin
  EnterCriticalSection(Lock);
  Hooks := nil;
  LeaveCriticalSection(Lock);
end;

function None: TVarRec;
begin
  Result := Default(TVarRec);
  Result.VType := vtPointer;
  Result.VPointer := nil;
end;

function AuditBool(Value: Boolean): TVarRec;
begin
  Result := None;
  Result.VType := vtBoolean;
  Result.VBoolean := Value;
end;

function AuditText(const S: AnsiString; HasValue: Boolean): TVarRec;
begin
  Result := None;
  if not HasValue then
    Exit;
  Result.VType := vtAnsiString;
  { no copy: the record holds the address of the characters }
  Result.VAnsiString := Pointer(S);
end;

function AuditInt(constref Value: Int64; HasValue: Boolean): TVarRec;
begin
  Result := None;
  if not HasValue then
    Exit;
  Result.VType := vtInt64;
  { the address of the variable of the caller }
  Result.VInt64 := @Value;
end;

{ one argument as repr() shows it }
function ArgRepr(const Arg: TVarRec): string;
begin
  case Arg.VType of
    vtInteger: Result := IntToStr(Arg.VInteger);
    vtInt64: Result := IntToStr(Arg.VInt64^);
    vtQWord: Result := IntToStr(Arg.VQWord^);
    vtBoolean:
      if Arg.VBoolean then
        Result := 'True'
      else
        Result := 'False';
    vtExtended: Result := Json.PythonFloatRepr(Arg.VExtended^);
    vtAnsiString:
      Result := StringX.PythonReprStr(string(Arg.VAnsiString));
    vtChar: Result := StringX.PythonReprStr(string(Arg.VChar));
    vtString: Result := StringX.PythonReprStr(string(Arg.VString^));
    vtObject:
      if Arg.VObject = nil then
        Result := 'None'
      else
        Result := '<' + Arg.VObject.ClassName + '>';
    vtClass: Result := '<class ' + Arg.VClass.ClassName + '>';
    vtPointer:
      { None is a nil pointer }
      if Arg.VPointer = nil then
        Result := 'None'
      else
        Result := '<pointer>';
  else
    Result := '...';
  end;
end;

function AuditArgsRepr(const Args: array of const): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(Args) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ArgRepr(Args[I]);
  end;
  { a tuple of one has a comma }
  if Length(Args) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

initialization
  InitCriticalSection(Lock);

finalization
  DoneCriticalSection(Lock);
end.
