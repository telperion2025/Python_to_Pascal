unit OsNt;

{ OsNt - the functions of Python's os module that only Windows has, over the
  Windows API; the others are in Os.

  Translated from CPython 3.12.13 Modules/posixmodule.c and Lib/os.py
  (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt): startfile,
  add_dll_directory with _AddedDllDirectory, listdrives, listvolumes,
  listmounts, get_handle_inheritable, set_handle_inheritable, getlogin and
  abort.

  Adaptations:
  - Text is UTF-8 and is passed to the Windows wide API as UTF-16.
  - Errors are EPyOSError with the winerror, as in Os.
  - The end of a with statement is a call of TAddedDllDirectory.Close; to
    free the object does not close it, as in Python.
  - Audit events are not raised.
  - On other systems the unit is empty. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{$IFDEF WINDOWS}
uses
  PyTypes;

type
  { _AddedDllDirectory }
  TAddedDllDirectory = class
  private
    FPath: string;
    FCookie: Pointer;
  public
    { the directory is searched until this is called }
    procedure Close;
    function Repr: string;
    { '' is None }
    property Path: string read FPath;
  end;

function AddDllDirectory(const Path: string): TAddedDllDirectory;
{ start a file with the program that belongs to it. '' is no operation, no
  arguments and no directory; 1 is SW_SHOWNORMAL }
procedure StartFile(const Path: string; const Operation: string = '';
  const Arguments: string = ''; const Cwd: string = '';
  ShowCmd: Integer = 1);
function ListDrives: TStringArray;
function ListVolumes: TStringArray;
{ the paths where a volume of ListVolumes is mounted }
function ListMounts(const Volume: string): TStringArray;
function GetHandleInheritable(Handle: PtrInt): Boolean;
procedure SetHandleInheritable(Handle: PtrInt; Inheritable: Boolean);
function GetLogin: string;
{ end the process at once }
procedure Abort;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
uses
  Windows, PyErrors, StringX;

const
  ERROR_MORE_DATA_ = 234;
  ERROR_NO_MORE_FILES_ = 18;
  ERROR_UNRECOGNIZED_VOLUME_ = 1005;
  INVALID_FILE_ATTRIBUTES_ = DWORD($FFFFFFFF);
  HANDLE_FLAG_INHERIT_ = 1;
  MAX_PATH_ = 260;
  { the longest name of a user }
  UNLEN = 256;

function FindFirstVolumeW(Name: PWideChar; Size: DWORD): THandle; stdcall;
  external 'kernel32.dll' name 'FindFirstVolumeW';
function FindNextVolumeW(Find: THandle; Name: PWideChar; Size: DWORD): BOOL;
  stdcall; external 'kernel32.dll' name 'FindNextVolumeW';
function FindVolumeClose(Find: THandle): BOOL; stdcall;
  external 'kernel32.dll' name 'FindVolumeClose';
function GetVolumePathNamesForVolumeNameW(Volume, Names: PWideChar;
  Size: DWORD; out Needed: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'GetVolumePathNamesForVolumeNameW';
function ShellExecuteW(Window: HWND; Operation, FileName, Parameters,
  Directory: PWideChar; ShowCmd: LongInt): PtrUInt; stdcall;
  external 'shell32.dll' name 'ShellExecuteW';
function GetUserNameW(Name: PWideChar; var Size: DWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'GetUserNameW';
procedure crt_abort; cdecl; external 'msvcrt.dll' name 'abort';

type
  TAddDllFunc = function(P: PWideChar): Pointer; stdcall;
  TRemoveDllFunc = function(P: Pointer): BOOL; stdcall;

{ Count units of UTF-16 as a string in UTF-8 }
function TextOf(P: PWideChar; Count: SizeInt): string;
var
  W: UnicodeString;
begin
  W := '';
  SetString(W, P, Count);
  Result := UTF8Encode(W);
  { the strings of these units have the label of the system }
  SetCodePage(RawByteString(Result), DefaultSystemCodePage, False);
end;

{ the texts in a buffer, with a zero between them }
function SplitTexts(P: PWideChar; Count: SizeInt): TStringArray;
var
  I, Start: SizeInt;
begin
  Result := nil;
  Start := 0;
  for I := 0 to Count do
    if (I = Count) or (P[I] = #0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := TextOf(P + Start, I - Start);
      Start := I + 1;
    end;
end;

function KernelFunc(const Name: string): Pointer;
begin
  { not in the units of FPC; every Windows that Python supports has it }
  Result := GetProcAddress(GetModuleHandle('kernel32.dll'), PChar(Name));
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError);
end;

{ ---- the directories of libraries ---- }

function AddDllDirectory(const Path: string): TAddedDllDirectory;
var
  Add: TAddDllFunc;
  Cookie: Pointer;
  Wide: UnicodeString;
begin
  Add := TAddDllFunc(KernelFunc('AddDllDirectory'));
  Wide := UTF8Decode(Path);
  Cookie := Add(PWideChar(Wide));
  if Cookie = nil then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError,
      StringX.PythonReprStr(Path));
  Result := TAddedDllDirectory.Create;
  Result.FPath := Path;
  Result.FCookie := Cookie;
end;

procedure TAddedDllDirectory.Close;
begin
  if FCookie = nil then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('Provided cookie was not returned from ' +
      'os.add_dll_directory');
  if not TRemoveDllFunc(KernelFunc('RemoveDllDirectory'))(FCookie) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError);
  FCookie := nil;
  FPath := '';
end;

function TAddedDllDirectory.Repr: string;
begin
  if FPath <> '' then
    Result := '<AddedDllDirectory(' + StringX.PythonReprStr(FPath) + ')>'
  else
    Result := '<AddedDllDirectory()>';
end;

{ ---- startfile ---- }

procedure StartFile(const Path: string; const Operation: string;
  const Arguments: string; const Cwd: string; ShowCmd: Integer);
var
  WPath, WOperation, WArguments, WCwd: UnicodeString;

  { NULL for a text that was left out }
  function OrNil(const S: UnicodeString): PWideChar;
  begin
    Result := nil;
    if S <> '' then
      Result := PWideChar(S);
  end;

begin
  WPath := UTF8Decode(Path);
  WOperation := UTF8Decode(Operation);
  WArguments := UTF8Decode(Arguments);
  WCwd := UTF8Decode(Cwd);
  { a number up to 32 is an error }
  if ShellExecuteW(0, OrNil(WOperation), PWideChar(WPath),
    OrNil(WArguments), OrNil(WCwd), ShowCmd) <= 32 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError,
      StringX.PythonReprStr(Path));
end;

{ ---- drives and volumes ---- }

function ListDrives: TStringArray;
var
  { the number of drives is limited, so 256 is always enough }
  Buffer: array[0..255] of WideChar;
  Len: DWORD;
begin
  Len := GetLogicalDriveStringsW(Length(Buffer), @Buffer[0]);
  if Len = 0 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError);
  if Len >= DWORD(Length(Buffer)) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(ERROR_MORE_DATA_);
  { Len has the zero after the last one, so take it off }
  Result := SplitTexts(@Buffer[0], Len - 1);
end;

function ListVolumes: TStringArray;
var
  Buffer: array[0..MAX_PATH_] of WideChar;
  Find: THandle;
  Err: DWORD;
begin
  Result := nil;
  Err := 0;
  Find := FindFirstVolumeW(@Buffer[0], Length(Buffer));
  if Find = INVALID_HANDLE_VALUE then
    Err := GetLastError;
  while Err = 0 do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := TextOf(@Buffer[0],
      System.IndexWord(Buffer, Length(Buffer), 0));
    if not FindNextVolumeW(Find, @Buffer[0], Length(Buffer)) then
      Err := GetLastError;
  end;
  if Find <> INVALID_HANDLE_VALUE then
    FindVolumeClose(Find);
  if Err <> ERROR_NO_MORE_FILES_ then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(Err);
end;

function ListMounts(const Volume: string): TStringArray;
var
  Wide: UnicodeString;
  Buffer: array of WideChar;
  Len, Size: DWORD;
begin
  Result := nil;
  Wide := UTF8Decode(Volume);
  { make sure that the path of the volume is right before going on }
  if (GetFileAttributesW(PWideChar(Wide)) = INVALID_FILE_ATTRIBUTES_) and
    (GetLastError = ERROR_UNRECOGNIZED_VOLUME_) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(ERROR_UNRECOGNIZED_VOLUME_);
  Buffer := nil;
  Len := MAX_PATH_ + 1;
  repeat
    Size := Len;
    SetLength(Buffer, Size);
    if GetVolumePathNamesForVolumeNameW(PWideChar(Wide), @Buffer[0], Size,
      Len) then
      Break;
    if GetLastError <> ERROR_MORE_DATA_ then
      { DOWNPORT: raise -> error code }
      raise PyErrors.PyWindowsError(GetLastError);
  until False;
  if Len < 2 then
    Exit;
  { Len has two zeros, one for the last text and one for the list }
  Result := SplitTexts(@Buffer[0], Len - 2);
end;

{ ---- handles ---- }

function GetHandleInheritable(Handle: PtrInt): Boolean;
var
  Flags: DWORD;
begin
  Flags := 0;
  if not GetHandleInformation(THandle(Handle), @Flags) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError);
  Result := Flags and HANDLE_FLAG_INHERIT_ <> 0;
end;

procedure SetHandleInheritable(Handle: PtrInt; Inheritable: Boolean);
var
  Flags: DWORD;
begin
  Flags := 0;
  if Inheritable then
    Flags := HANDLE_FLAG_INHERIT_;
  if not SetHandleInformation(THandle(Handle), HANDLE_FLAG_INHERIT_,
    Flags) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError);
end;

{ ---- the process ---- }

function GetLogin: string;
var
  Buffer: array[0..UNLEN] of WideChar;
  Len: DWORD;
begin
  Len := Length(Buffer);
  if not GetUserNameW(@Buffer[0], Len) then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(GetLastError);
  { Len counts the zero at the end too }
  Result := TextOf(@Buffer[0], Len - 1);
end;

procedure Abort;
begin
  crt_abort;
end;
{$ENDIF}

end.
