unit TclTk;

{ TclTk - the functions of the Tcl and Tk libraries that Tkinter calls.

  CPython's _tkinter.c is linked with Tcl and Tk. This unit loads both
  libraries when the first interpreter is made, so a program compiles and
  starts without them, and it needs no Lazarus and no C compiler.

  The libraries have to be on the computer, as they have to be for
  Python's tkinter:
  - Linux: the package tk8.6 (Debian, Ubuntu) or tk (Fedora, Arch).
  - macOS: Homebrew's tcl-tk@8 or tcl-tk, MacPorts' tk, or the copy
    inside a Python from python.org. The old Tk 8.5 of the system is not
    used.
  - Windows: tcl86t.dll and tk86t.dll next to the program or on the PATH,
    or the copy inside a Python from python.org or inside Git.
  TclSetLibraries names two files to use instead; so do the environment
  variables TCL_DLL and TK_DLL.

  Tcl 8.6 is what CPython 3.12 is used with. Tcl 9 is loaded if it is all
  there is: its lengths are wider, so every length here is a NativeInt
  that is 0 before a call. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors;

const
  TCL_OK = 0;
  TCL_ERROR = 1;
  TCL_GLOBAL_ONLY = 1;
  TCL_LEAVE_ERR_MSG = $200;
  TCL_NO_EVAL = $10000;
  TCL_EVAL_GLOBAL = $20000;
  TCL_EVAL_DIRECT = $40000;
  TCL_DONT_WAIT = 1 shl 1;
  TCL_WINDOW_EVENTS = 1 shl 2;
  TCL_FILE_EVENTS = 1 shl 3;
  TCL_TIMER_EVENTS = 1 shl 4;
  TCL_IDLE_EVENTS = 1 shl 5;
  TCL_ALL_EVENTS = not TCL_DONT_WAIT;
  TCL_READABLE = 1 shl 1;
  TCL_WRITABLE = 1 shl 2;
  TCL_EXCEPTION = 1 shl 3;
  TCL_QUEUE_TAIL = 0;

type
  PTclInterp = Pointer;
  { the first fields of Tcl_ObjType and Tcl_Obj }
  PTclObjType = ^TTclObjType;
  TTclObjType = record
    Name: PAnsiChar;
  end;
  PTclObj = ^TTclObj;
  TTclObj = record
    RefCount: NativeInt;
    Bytes: PAnsiChar;
    Length: NativeInt;
    TypePtr: PTclObjType;
  end;
  PPTclObj = ^PTclObj;
  PPPTclObj = ^PPTclObj;
  PNativeInt = ^NativeInt;

  TTclObjCmdProc = function(ClientData: Pointer; Interp: PTclInterp;
    Objc: LongInt; Objv: PPTclObj): LongInt; cdecl;
  TTclDeleteProc = procedure(ClientData: Pointer); cdecl;
  TTclTimerProc = procedure(ClientData: Pointer); cdecl;
  TTclFileProc = procedure(ClientData: Pointer; Mask: LongInt); cdecl;
  PTclEvent = ^TTclEvent;
  TTclEventProc = function(Ev: PTclEvent; Flags: LongInt): LongInt; cdecl;
  TTclEvent = record
    Proc: TTclEventProc;
    Next: PTclEvent;
    { ours: the job that the event does }
    Job: Pointer;
  end;

var
  Tcl_FindExecutable: procedure(Argv0: PAnsiChar); cdecl;
  Tcl_CreateInterp: function: PTclInterp; cdecl;
  Tcl_DeleteInterp: procedure(Interp: PTclInterp); cdecl;
  Tcl_Init: function(Interp: PTclInterp): LongInt; cdecl;
  Tcl_GetObjType: function(Name: PAnsiChar): PTclObjType; cdecl;
  Tcl_GetVersion: procedure(Major, Minor, Patch, Kind: PLongInt); cdecl;
  Tcl_Alloc: function(Size: NativeUInt): Pointer; cdecl;
  Tcl_GetCurrentThread: function: Pointer; cdecl;
  Tcl_ThreadQueueEvent: procedure(Id: Pointer; Ev: PTclEvent;
    Position: LongInt); cdecl;
  Tcl_ThreadAlert: procedure(Id: Pointer); cdecl;
  Tcl_DoOneEvent: function(Flags: LongInt): LongInt; cdecl;
  Tcl_EvalObjv: function(Interp: PTclInterp; Objc: NativeInt;
    Objv: PPTclObj; Flags: LongInt): LongInt; cdecl;
  Tcl_EvalObjEx: function(Interp: PTclInterp; Obj: PTclObj;
    Flags: LongInt): LongInt; cdecl;
  Tcl_EvalFile: function(Interp: PTclInterp;
    FileName: PAnsiChar): LongInt; cdecl;
  Tcl_RecordAndEval: function(Interp: PTclInterp; Script: PAnsiChar;
    Flags: LongInt): LongInt; cdecl;
  Tcl_AppendObjToErrorInfo: procedure(Interp: PTclInterp;
    Obj: PTclObj); cdecl;
  Tcl_ExprString: function(Interp: PTclInterp;
    S: PAnsiChar): LongInt; cdecl;
  Tcl_ExprLong: function(Interp: PTclInterp; S: PAnsiChar;
    V: Pointer): LongInt; cdecl;
  Tcl_ExprDouble: function(Interp: PTclInterp; S: PAnsiChar;
    V: PDouble): LongInt; cdecl;
  Tcl_ExprBoolean: function(Interp: PTclInterp; S: PAnsiChar;
    V: PLongInt): LongInt; cdecl;
  Tcl_GetObjResult: function(Interp: PTclInterp): PTclObj; cdecl;
  Tcl_SetObjResult: procedure(Interp: PTclInterp; Obj: PTclObj); cdecl;
  Tcl_ResetResult: procedure(Interp: PTclInterp); cdecl;
  Tcl_CreateObjCommand: function(Interp: PTclInterp; Name: PAnsiChar;
    Proc: TTclObjCmdProc; ClientData: Pointer;
    DeleteProc: TTclDeleteProc): Pointer; cdecl;
  Tcl_DeleteCommand: function(Interp: PTclInterp;
    Name: PAnsiChar): LongInt; cdecl;
  Tcl_SetVar2Ex: function(Interp: PTclInterp; Name1, Name2: PAnsiChar;
    Value: PTclObj; Flags: LongInt): PTclObj; cdecl;
  Tcl_GetVar2Ex: function(Interp: PTclInterp; Name1, Name2: PAnsiChar;
    Flags: LongInt): PTclObj; cdecl;
  Tcl_UnsetVar2: function(Interp: PTclInterp; Name1, Name2: PAnsiChar;
    Flags: LongInt): LongInt; cdecl;
  Tcl_CreateTimerHandler: function(Ms: LongInt; Proc: TTclTimerProc;
    ClientData: Pointer): Pointer; cdecl;
  Tcl_DeleteTimerHandler: procedure(Token: Pointer); cdecl;
  { nil on Windows, where Tcl does not have them }
  Tcl_CreateFileHandler: procedure(Fd, Mask: LongInt; Proc: TTclFileProc;
    ClientData: Pointer); cdecl;
  Tcl_DeleteFileHandler: procedure(Fd: LongInt); cdecl;
  Tcl_DbIncrRefCount: procedure(Obj: PTclObj; FileName: PAnsiChar;
    Line: LongInt); cdecl;
  Tcl_DbDecrRefCount: procedure(Obj: PTclObj; FileName: PAnsiChar;
    Line: LongInt); cdecl;
  Tcl_NewStringObj: function(S: PAnsiChar; Len: NativeInt): PTclObj; cdecl;
  Tcl_NewByteArrayObj: function(P: Pointer; Len: NativeInt): PTclObj;
    cdecl;
  Tcl_NewWideIntObj: function(V: Int64): PTclObj; cdecl;
  Tcl_NewDoubleObj: function(V: Double): PTclObj; cdecl;
  Tcl_NewListObj: function(Objc: NativeInt; Objv: PPTclObj): PTclObj;
    cdecl;
  Tcl_GetStringFromObj: function(Obj: PTclObj;
    Len: PNativeInt): PAnsiChar; cdecl;
  Tcl_GetByteArrayFromObj: function(Obj: PTclObj;
    Len: PNativeInt): Pointer; cdecl;
  Tcl_GetWideIntFromObj: function(Interp: PTclInterp; Obj: PTclObj;
    V: PInt64): LongInt; cdecl;
  Tcl_GetDoubleFromObj: function(Interp: PTclInterp; Obj: PTclObj;
    V: PDouble): LongInt; cdecl;
  Tcl_GetBooleanFromObj: function(Interp: PTclInterp; Obj: PTclObj;
    V: PLongInt): LongInt; cdecl;
  Tcl_ListObjGetElements: function(Interp: PTclInterp; Obj: PTclObj;
    Objc: PNativeInt; Objv: PPPTclObj): LongInt; cdecl;
  Tk_Init: function(Interp: PTclInterp): LongInt; cdecl;
  Tk_GetNumMainWindows: function: LongInt; cdecl;

{ Use these two files as the Tcl and the Tk library. Call it before the
  first interpreter is made. }
procedure TclSetLibraries(const TclFile, TkFile: string);
{ Load the libraries if they are not loaded; EPyImportError if they cannot
  be found. WithTk is False for an interpreter without Tk. }
procedure TclLoad(WithTk: Boolean);
{ True if both libraries can be loaded. }
function TclTkAvailable: Boolean;
{ The files that were loaded; '' before that. }
function TclLibraryFile: string;
function TkLibraryFile: string;
{ A directory for the variable tcl_library, or '': only on Windows, for the
  copy inside a Python (_get_tcl_lib_path). }
function TclScriptDirectory: string;

implementation

uses
  DynLibs{$IFDEF WINDOWS}, Windows{$ENDIF};

type
  { a Tcl library and the Tk library that fits it }
  TPair = record
    Tcl, Tk: string;
  end;

var
  TclHandle: TLibHandle = NilHandle;
  TkHandle: TLibHandle = NilHandle;
  { the names of the files that were loaded }
  TclFileUsed: string = '';
  TkFileUsed: string = '';
  { the files that the program has asked for }
  Chosen: TPair = (Tcl: ''; Tk: '');
  { the files to try, in this order }
  Pairs: array of TPair;
  LoadLock: TRTLCriticalSection;

procedure AddPair(const ATcl, ATk: string);
begin
  SetLength(Pairs, Length(Pairs) + 1);
  Pairs[High(Pairs)].Tcl := ATcl;
  Pairs[High(Pairs)].Tk := ATk;
end;

{ Like AddPair, if the first file exists. }
procedure AddFiles(const Dir, ATcl, ATk: string);
begin
  if FileExists(Dir + ATcl) then
    AddPair(Dir + ATcl, Dir + ATk);
end;

{ fills Pairs with the places where Tcl/Tk is usually found }
procedure FindCandidates;
{$IFDEF WINDOWS}
var
  Minor: Integer;
  Base, Path: string;
  Bases: array[0..3] of string;
{$ENDIF}
{$IFDEF DARWIN}
const
  BREW: array[0..1] of string = ('/opt/homebrew/opt/', '/usr/local/opt/');
var
  Base: string;
  Minor: Integer;
{$ENDIF}
begin
  Pairs := nil;
  { a choice of the program or the environment allows no others }
  if Chosen.Tcl <> '' then
  begin
    AddPair(Chosen.Tcl, Chosen.Tk);
    Exit;
  end;
  if SysUtils.GetEnvironmentVariable('TCL_DLL') <> '' then
  begin
    AddPair(SysUtils.GetEnvironmentVariable('TCL_DLL'),
      SysUtils.GetEnvironmentVariable('TK_DLL'));
    Exit;
  end;
  {$IFDEF WINDOWS}
  { first beside the program, then on the search path }
  AddFiles(ExtractFilePath(ParamStr(0)), 'tcl86t.dll', 'tk86t.dll');
  AddFiles(ExtractFilePath(ParamStr(0)), 'tcl86.dll', 'tk86.dll');
  AddPair('tcl86t.dll', 'tk86t.dll');
  AddPair('tcl86.dll', 'tk86.dll');
  { the Tcl/Tk that comes with Python; newer versions first }
  Bases[0] := SysUtils.GetEnvironmentVariable('LOCALAPPDATA') +
    '\Programs\Python\Python3';
  Bases[1] := SysUtils.GetEnvironmentVariable('ProgramFiles') + '\Python3';
  Bases[2] := 'C:\Python3';
  Bases[3] := SysUtils.GetEnvironmentVariable('ProgramFiles') +
    '\Python\Python3';
  for Base in Bases do
    for Minor := 15 downto 8 do
      AddFiles(Base + IntToStr(Minor) + '\DLLs\', 'tcl86t.dll',
        'tk86t.dll');
  Path := SysUtils.GetEnvironmentVariable('pythonLocation');
  if Path <> '' then
    AddFiles(Path + '\DLLs\', 'tcl86t.dll', 'tk86t.dll');
  { Git for Windows brings one too }
  AddFiles(SysUtils.GetEnvironmentVariable('ProgramFiles') +
    '\Git\mingw64\bin\', 'tcl86.dll', 'tk86.dll');
  { version 9 only if there is no 8.6 }
  AddPair('tcl90.dll', 'tcl9tk90.dll');
  {$ENDIF}
  {$IFDEF DARWIN}
  { Homebrew, then MacPorts, then the frameworks }
  for Base in BREW do
  begin
    AddFiles(Base + 'tcl-tk@8/lib/', 'libtcl8.6.dylib', 'libtk8.6.dylib');
    AddFiles(Base + 'tcl-tk/lib/', 'libtcl8.6.dylib', 'libtk8.6.dylib');
  end;
  AddFiles('/opt/local/lib/', 'libtcl8.6.dylib', 'libtk8.6.dylib');
  for Minor := 15 downto 8 do
    AddFiles('/Library/Frameworks/Python.framework/Versions/3.' +
      IntToStr(Minor) + '/lib/', 'libtcl8.6.dylib', 'libtk8.6.dylib');
  { a framework that was installed by hand }
  if FileExists('/Library/Frameworks/Tcl.framework/Versions/8.6/Tcl') then
    AddPair('/Library/Frameworks/Tcl.framework/Versions/8.6/Tcl',
      '/Library/Frameworks/Tk.framework/Versions/8.6/Tk');
  AddPair('libtcl8.6.dylib', 'libtk8.6.dylib');
  for Base in BREW do
    AddFiles(Base + 'tcl-tk/lib/', 'libtcl9.0.dylib',
      'libtcl9tk9.0.dylib');
  AddFiles('/opt/local/lib/', 'libtcl9.0.dylib', 'libtcl9tk9.0.dylib');
  {$ENDIF}
  {$IF NOT DEFINED(WINDOWS) AND NOT DEFINED(DARWIN)}
  { the names differ among the distributions }
  AddPair('libtcl8.6.so', 'libtk8.6.so');
  AddPair('libtcl8.6.so.0', 'libtk8.6.so.0');
  AddPair('libtcl86.so', 'libtk86.so');
  AddPair('libtcl9.0.so', 'libtcl9tk9.0.so');
  {$ENDIF}
end;

{ NilHandle if the file cannot be loaded }
function OpenFile(const Name: string): TLibHandle;
begin
  {$IFDEF WINDOWS}
  { with the directory of the file searched for the files it needs }
  if ExtractFilePath(Name) <> '' then
    Exit(TLibHandle(LoadLibraryExW(PWideChar(UTF8Decode(Name)), 0,
      LOAD_WITH_ALTERED_SEARCH_PATH)));
  {$ENDIF}
  { DynLibs, because the unit Windows has functions of the same names }
  Result := DynLibs.LoadLibrary(Name);
end;

{ the address of a function; a missing one is an error }
function Sym(Lib: TLibHandle; const Name: string): Pointer;
begin
  Result := DynLibs.GetProcAddress(Lib, Name);
  if Result = nil then
    raise EPyImportError.Create('the Tcl/Tk library is missing ' + Name);
end;

{ fills the variables with the addresses in the library }
procedure BindTcl;
begin
  Pointer(Tcl_FindExecutable) := Sym(TclHandle, 'Tcl_FindExecutable');
  Pointer(Tcl_CreateInterp) := Sym(TclHandle, 'Tcl_CreateInterp');
  Pointer(Tcl_DeleteInterp) := Sym(TclHandle, 'Tcl_DeleteInterp');
  Pointer(Tcl_Init) := Sym(TclHandle, 'Tcl_Init');
  Pointer(Tcl_GetObjType) := Sym(TclHandle, 'Tcl_GetObjType');
  Pointer(Tcl_GetVersion) := Sym(TclHandle, 'Tcl_GetVersion');
  Pointer(Tcl_Alloc) := Sym(TclHandle, 'Tcl_Alloc');
  Pointer(Tcl_GetCurrentThread) := Sym(TclHandle, 'Tcl_GetCurrentThread');
  Pointer(Tcl_ThreadQueueEvent) := Sym(TclHandle, 'Tcl_ThreadQueueEvent');
  Pointer(Tcl_ThreadAlert) := Sym(TclHandle, 'Tcl_ThreadAlert');
  Pointer(Tcl_DoOneEvent) := Sym(TclHandle, 'Tcl_DoOneEvent');
  Pointer(Tcl_EvalObjv) := Sym(TclHandle, 'Tcl_EvalObjv');
  Pointer(Tcl_EvalObjEx) := Sym(TclHandle, 'Tcl_EvalObjEx');
  Pointer(Tcl_EvalFile) := Sym(TclHandle, 'Tcl_EvalFile');
  Pointer(Tcl_RecordAndEval) := Sym(TclHandle, 'Tcl_RecordAndEval');
  Pointer(Tcl_AppendObjToErrorInfo) :=
    Sym(TclHandle, 'Tcl_AppendObjToErrorInfo');
  Pointer(Tcl_ExprString) := Sym(TclHandle, 'Tcl_ExprString');
  Pointer(Tcl_ExprLong) := Sym(TclHandle, 'Tcl_ExprLong');
  Pointer(Tcl_ExprDouble) := Sym(TclHandle, 'Tcl_ExprDouble');
  Pointer(Tcl_ExprBoolean) := Sym(TclHandle, 'Tcl_ExprBoolean');
  Pointer(Tcl_GetObjResult) := Sym(TclHandle, 'Tcl_GetObjResult');
  Pointer(Tcl_SetObjResult) := Sym(TclHandle, 'Tcl_SetObjResult');
  Pointer(Tcl_ResetResult) := Sym(TclHandle, 'Tcl_ResetResult');
  Pointer(Tcl_CreateObjCommand) := Sym(TclHandle, 'Tcl_CreateObjCommand');
  Pointer(Tcl_DeleteCommand) := Sym(TclHandle, 'Tcl_DeleteCommand');
  Pointer(Tcl_SetVar2Ex) := Sym(TclHandle, 'Tcl_SetVar2Ex');
  Pointer(Tcl_GetVar2Ex) := Sym(TclHandle, 'Tcl_GetVar2Ex');
  Pointer(Tcl_UnsetVar2) := Sym(TclHandle, 'Tcl_UnsetVar2');
  Pointer(Tcl_CreateTimerHandler) :=
    Sym(TclHandle, 'Tcl_CreateTimerHandler');
  Pointer(Tcl_DeleteTimerHandler) :=
    Sym(TclHandle, 'Tcl_DeleteTimerHandler');
  { not in the library for Windows, so they may be nil }
  Pointer(Tcl_CreateFileHandler) :=
    GetProcAddress(TclHandle, 'Tcl_CreateFileHandler');
  Pointer(Tcl_DeleteFileHandler) :=
    GetProcAddress(TclHandle, 'Tcl_DeleteFileHandler');
  Pointer(Tcl_DbIncrRefCount) := Sym(TclHandle, 'Tcl_DbIncrRefCount');
  Pointer(Tcl_DbDecrRefCount) := Sym(TclHandle, 'Tcl_DbDecrRefCount');
  Pointer(Tcl_NewStringObj) := Sym(TclHandle, 'Tcl_NewStringObj');
  Pointer(Tcl_NewByteArrayObj) := Sym(TclHandle, 'Tcl_NewByteArrayObj');
  Pointer(Tcl_NewWideIntObj) := Sym(TclHandle, 'Tcl_NewWideIntObj');
  Pointer(Tcl_NewDoubleObj) := Sym(TclHandle, 'Tcl_NewDoubleObj');
  Pointer(Tcl_NewListObj) := Sym(TclHandle, 'Tcl_NewListObj');
  Pointer(Tcl_GetStringFromObj) := Sym(TclHandle, 'Tcl_GetStringFromObj');
  Pointer(Tcl_GetByteArrayFromObj) :=
    Sym(TclHandle, 'Tcl_GetByteArrayFromObj');
  Pointer(Tcl_GetWideIntFromObj) :=
    Sym(TclHandle, 'Tcl_GetWideIntFromObj');
  Pointer(Tcl_GetDoubleFromObj) := Sym(TclHandle, 'Tcl_GetDoubleFromObj');
  Pointer(Tcl_GetBooleanFromObj) :=
    Sym(TclHandle, 'Tcl_GetBooleanFromObj');
  Pointer(Tcl_ListObjGetElements) :=
    Sym(TclHandle, 'Tcl_ListObjGetElements');
end;

{ loads each library once }
procedure LoadBoth(WithTk: Boolean);
var
  I: Integer;
  H: TLibHandle;
begin
  if TclHandle = NilHandle then
  begin
    FindCandidates;
    { the first pair that can be loaded is taken }
    for I := 0 to High(Pairs) do
    begin
      H := OpenFile(Pairs[I].Tcl);
      if H = NilHandle then
        Continue;
      if WithTk then
      begin
        { a Tcl without its Tk is no use here: try the next pair }
        TkHandle := OpenFile(Pairs[I].Tk);
        if (TkHandle = NilHandle) and (I < High(Pairs)) then
        begin
          UnloadLibrary(H);
          Continue;
        end;
      end;
      TclHandle := H;
      TclFileUsed := Pairs[I].Tcl;
      TkFileUsed := Pairs[I].Tk;
      Break;
    end;
    if TclHandle = NilHandle then
      raise EPyImportError.Create('the Tcl library was not found; ' +
        'install Tcl/Tk 8.6 (see the unit TclTk)');
    BindTcl;
    { Tcl looks for its scripts from the place of the program }
    Tcl_FindExecutable(PAnsiChar(ParamStr(0)));
  end;
  { Tk may be wanted later than Tcl }
  if WithTk and not Assigned(Tk_Init) then
  begin
    if TkHandle = NilHandle then
      TkHandle := OpenFile(TkFileUsed);
    if TkHandle = NilHandle then
      raise EPyImportError.Create('the Tk library was not found; ' +
        'install Tcl/Tk 8.6 (see the unit TclTk)');
    Pointer(Tk_GetNumMainWindows) := Sym(TkHandle, 'Tk_GetNumMainWindows');
    Pointer(Tk_Init) := Sym(TkHandle, 'Tk_Init');
  end;
end;

{ takes effect if nothing is loaded yet }
procedure TclSetLibraries(const TclFile, TkFile: string);
begin
  Chosen.Tcl := TclFile;
  Chosen.Tk := TkFile;
end;

{ several threads may ask for it at the same time }
procedure TclLoad(WithTk: Boolean);
begin
  EnterCriticalSection(LoadLock);
  try
    LoadBoth(WithTk);
  finally
    LeaveCriticalSection(LoadLock);
  end;
end;

{ loads both as a side effect }
function TclTkAvailable: Boolean;
begin
  try
    TclLoad(True);
    Result := True;
  except
    on EPyImportError do
      Result := False;
  end;
end;

function TclLibraryFile: string;
begin
  Result := TclFileUsed;
end;

function TkLibraryFile: string;
begin
  if Assigned(Tk_Init) then
    Result := TkFileUsed
  else
    Result := '';
end;

{ where the scripts of Tcl are, if Tcl may not find them itself }
function TclScriptDirectory: string;
begin
  Result := '';
  {$IFDEF WINDOWS}
  if (SysUtils.GetEnvironmentVariable('TCL_LIBRARY') = '') and
    (ExtractFilePath(TclFileUsed) <> '') then
  begin
    { a sister of the folder with the library, as Python has it }
    Result := ExtractFilePath(ExcludeTrailingPathDelimiter(
      ExtractFilePath(TclFileUsed))) + 'tcl\tcl8.6';
    if not FileExists(Result + '\init.tcl') then
      Result := '';
  end;
  {$ENDIF}
end;

initialization
  InitCriticalSection(LoadLock);

finalization
  DoneCriticalSection(LoadLock);

end.
