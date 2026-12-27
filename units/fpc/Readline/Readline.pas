unit Readline;

{ Readline - Free Pascal port of Python's readline module, and of the
  built-in function input().

  Translated from CPython Modules/readline.c and builtin_input of
  Python/bltinmodule.c (v3.12.13), per the Python_to_Pascal doctrine. See
  NOTICE.md for attribution and the change summary (PSF-2.0; full license
  text in LICENSE-PSF.txt).

  The library readline itself, or libedit, which can stand for it, is loaded
  from the system when it is first needed. No part of either is in this
  unit. On Windows, and where neither is there, ReadlineAvailable is False;
  then PyInput reads without line editing, as Python does, and every other
  routine raises ModuleNotFoundError.

  Call the routines with the name of the unit, as in
  Readline.ParseAndBind('tab: complete').

  Adaptations:
  - "import readline" is the first call of a routine. The variable
    ReadlineLibrary can name another library before that.
  - input() is PyInput. It takes line editing when Sys.SysStdin and
    Sys.SysStdout are the terminal, as in Python once readline is imported.
    A program that never calls another routine of this unit has it too.
  - A completer is a method that gives False for None. An exception that a
    completer or a hook raises is forgotten, as in Python.
  - A file name of '' is None: the library's own default.
  - The program must know the encoding of its terminal. Python sets the
    locale from the environment at its start; here that is done when the
    library is loaded, if the locale is still "C".
  - Ctrl-C while a line is read raises KeyboardInterrupt
    (ESignalKeyboardInterrupt), or calls the handler that the program has
    set with the unit Signal. Outside of PyInput nothing about the signal
    changes. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  { gives the State-th completion of Text, and False when there are no more }
  TCompleter = function(const Text: string; State: Integer;
    out Match: string): Boolean of object;
  { its result is for the library, 0 as a rule }
  TReadlineHook = function: Integer of object;
  TDisplayMatchesHook = procedure(const Substitution: string;
    const Matches: TStringArray; LongestMatchLength: Integer) of object;

var
  { the library to load; '' looks for the usual names }
  ReadlineLibrary: string = '';

{ can the module be imported? }
function ReadlineAvailable: Boolean;
{ __doc__, which tells the two libraries apart }
function ModuleDoc: string;
{ _READLINE_RUNTIME_VERSION and _READLINE_LIBRARY_VERSION }
function RuntimeVersion: Integer;
function LibraryVersion: string;

{ ---- the init file ---- }

procedure ParseAndBind(const Line: string);
procedure ReadInitFile(const FileName: string = '');

{ ---- the line that is being edited ---- }

function GetLineBuffer: string;
procedure InsertText(const Text: string);
procedure Redisplay;

{ ---- the history ---- }

procedure ReadHistoryFile(const FileName: string = '');
procedure WriteHistoryFile(const FileName: string = '');
procedure AppendHistoryFile(NElements: Integer;
  const FileName: string = '');
{ how many lines a history file may have; negative: any number }
function GetHistoryLength: Integer;
procedure SetHistoryLength(Length: Integer);
function GetCurrentHistoryLength: Integer;
{ Index counts from 1; False for None }
function GetHistoryItem(Index: Integer; out Line: string): Boolean;
{ Pos counts from 0 }
procedure RemoveHistoryItem(Pos: Integer);
procedure ReplaceHistoryItem(Pos: Integer; const Line: string);
procedure AddHistory(const Line: string);
procedure ClearHistory;
procedure SetAutoHistory(Enabled: Boolean);

{ ---- hooks ---- }

{ nil removes a hook }
procedure SetStartupHook(Hook: TReadlineHook);
procedure SetPreInputHook(Hook: TReadlineHook);

{ ---- completion ---- }

procedure SetCompleter(Completer: TCompleter);
function GetCompleter: TCompleter;
function GetCompletionType: Integer;
{ where the word to complete begins and ends, in characters }
function GetBegIdx: Integer;
function GetEndIdx: Integer;
procedure SetCompleterDelims(const Delims: string);
function GetCompleterDelims: string;
procedure SetCompletionDisplayMatchesHook(Hook: TDisplayMatchesHook);

{ ---- input() ---- }

{ reads a line and gives it without its end; EOFError at the end of the
  input }
function PyInput(const Prompt: string = ''): string;

implementation

uses
  {$IFDEF UNIX}
  BaseUnix, Unix, DynLibs, Signal, PyStr,
  {$ENDIF}
  {$IFDEF WINDOWS}
  Windows,
  {$ENDIF}
  PyErrors, PyAudit, Os, Sys;

{$IFDEF UNIX}
const
  { the names of the library, the best first }
  LIBRARY_NAMES: array[0..{$IFDEF DARWIN}3{$ELSE}5{$ENDIF}] of string = (
    {$IFDEF DARWIN}
    'libreadline.8.dylib', '/opt/homebrew/opt/readline/lib/libreadline.dylib',
    '/usr/local/opt/readline/lib/libreadline.dylib',
    '/usr/lib/libedit.3.dylib'
    {$ELSE}
    'libreadline.so.8', 'libreadline.so.7', 'libreadline.so.6',
    'libreadline.so', 'libedit.so.2', 'libedit.so.0'
    {$ENDIF});
  LIBEDIT_VERSION_TAG = 'EditLine wrapper';
  LC_CTYPE = {$IFDEF LINUX}0{$ELSE}2{$ENDIF};
  { all but the letters, the digits, '_' and '.' }
  PYTHON_DELIMS = ' '#9#10'`~!@#$%^&*()-=+[{]}\|;:''",<>/?';

type
  PHistEntry = ^THistEntry;
  THistEntry = record
    Line: PChar;
    TimeStamp: PChar;
    Data: Pointer;
  end;

  PHistoryState = ^THistoryState;
  THistoryState = record
    Entries: ^PHistEntry;
    Offset, Length, Size, Flags: LongInt;
  end;

  TCommandFunc = function(Count, Key: LongInt): LongInt; cdecl;
  THookFunc = function: LongInt; cdecl;
  TLineHandler = procedure(Text: PChar); cdecl;
  TEntryFunc = function(Text: PChar; State: LongInt): PChar; cdecl;
  TAttemptFunc = function(Text: PChar; First, Last: LongInt): PPChar; cdecl;
  TDisplayFunc = procedure(Matches: PPChar; NumMatches, MaxLength: LongInt);
    cdecl;

var
  { the functions of the library }
  rl_parse_and_bind: function(Line: PChar): LongInt; cdecl;
  rl_read_init_file: function(FileName: PChar): LongInt; cdecl;
  rl_insert_text: function(Text: PChar): LongInt; cdecl;
  rl_redisplay: procedure; cdecl;
  rl_initialize: function: LongInt; cdecl;
  rl_bind_key: function(Key: LongInt; Func: Pointer): LongInt; cdecl;
  rl_bind_key_in_map: function(Key: LongInt; Func, Map: Pointer): LongInt;
    cdecl;
  rl_variable_bind: function(Name, Value: PChar): LongInt; cdecl;
  rl_callback_handler_install: procedure(Prompt: PChar;
    Handler: TLineHandler); cdecl;
  rl_callback_handler_remove: procedure; cdecl;
  rl_callback_read_char: procedure; cdecl;
  rl_completion_matches: function(Text: PChar; Func: TEntryFunc): PPChar;
    cdecl;
  add_history: procedure(Line: PChar); cdecl;
  clear_history_c: procedure; cdecl;
  using_history: procedure; cdecl;
  history_get: function(Index: LongInt): PHistEntry; cdecl;
  history_get_history_state: function: PHistoryState; cdecl;
  remove_history: function(Index: LongInt): PHistEntry; cdecl;
  replace_history_entry: function(Index: LongInt; Line: PChar;
    Data: Pointer): PHistEntry; cdecl;
  read_history: function(FileName: PChar): LongInt; cdecl;
  write_history: function(FileName: PChar): LongInt; cdecl;
  history_truncate_file: function(FileName: PChar; Lines: LongInt): LongInt;
    cdecl;
  { these are not in every version }
  append_history: function(Count: LongInt; FileName: PChar): LongInt; cdecl;
  free_history_entry: function(Entry: PHistEntry): Pointer; cdecl;
  rl_resize_terminal: procedure; cdecl;
  rl_free_line_state: procedure; cdecl;
  rl_callback_sigcleanup: procedure; cdecl;
  rl_cleanup_after_signal: procedure; cdecl;
  rl_prep_terminal: procedure(MetaFlag: LongInt); cdecl;
  rl_insert, rl_complete, emacs_meta_keymap: Pointer;

  { its variables }
  rl_line_buffer: ^PChar;
  rl_completion_type: PLongInt;
  rl_completer_word_break_characters: ^PChar;
  rl_basic_word_break_characters: ^PChar;
  rl_readline_name: ^PChar;
  rl_startup_hook: ^THookFunc;
  rl_pre_input_hook: ^THookFunc;
  rl_attempted_completion_function: ^TAttemptFunc;
  rl_attempted_completion_over: PLongInt;
  rl_completion_append_character: PLongInt;
  rl_completion_suppress_append: PLongInt;
  rl_completion_display_matches_hook: ^TDisplayFunc;
  rl_catch_signals: PLongInt;
  rl_library_version: ^PChar;
  rl_readline_version: PLongInt;

  LibHandle: TLibHandle = NilHandle;
  LibTried: Boolean = False;
  LibLock: TRTLCriticalSection;

  UsingLibedit: Boolean = False;
  { libedit counts from 0 or from 1, depending on its version }
  LibeditHistoryStart: Integer = 0;
  LibeditOffset: Integer = 0;

  { the word delimiters, which the library only points to }
  DelimsBuffer: PChar = nil;
  HistoryLength: Integer = -1;
  AutoHistory: Boolean = True;
  BegIdx: Integer = 0;
  EndIdx: Integer = 0;
  CompleterFunc: TCompleter = nil;
  StartupHook: TReadlineHook = nil;
  PreInputHook: TReadlineHook = nil;
  DisplayHook: TDisplayMatchesHook = nil;

  SigwinchReceived: Boolean = False;
  SigwinchOld: SigActionRec;
  SigintReceived: Boolean = False;

  LineDone: Boolean;
  CompletedLine: PChar;

function c_strdup(S: PChar): PChar; cdecl; external 'c' name 'strdup';
procedure c_free(P: Pointer); cdecl; external 'c' name 'free';
function c_setlocale(Category: LongInt; Loc: PChar): PChar; cdecl;
  external 'c' name 'setlocale';

{ None for '' }
function NameOrNil(const FileName: string): PChar;
begin
  if FileName = '' then
    Result := nil
  else
    Result := PChar(FileName);
end;

{ disable_bracketed_paste: it writes escape sequences that programs which
  read the output do not expect }
procedure DisableBracketedPaste;
begin
  if not UsingLibedit then
    rl_variable_bind('enable-bracketed-paste', 'off');
end;

{ _py_free_history_entry }
procedure FreeHistoryEntry(Entry: PHistEntry);
begin
  if Entry = nil then
    Exit;
  if Assigned(free_history_entry) then
    c_free(free_history_entry(Entry))
  else
  begin
    c_free(Entry^.Line);
    c_free(Entry);
  end;
end;

{ _py_get_history_length }
function CurrentLength: Integer;
var
  State: PHistoryState;
begin
  State := history_get_history_state();
  Result := State^.Length;
  c_free(State);
end;

{ ---- what the library calls ---- }

{ on_hook }
function RunHook(Hook: TReadlineHook): LongInt;
begin
  Result := 0;
  if not Assigned(Hook) then
    Exit;
  try
    Result := Hook();
  except
    { no exception may go through the library }
    Result := 0;
  end;
end;

function OnStartupHook: LongInt; cdecl;
begin
  Result := RunHook(StartupHook);
end;

function OnPreInputHook: LongInt; cdecl;
begin
  Result := RunHook(PreInputHook);
end;

procedure OnDisplayMatches(Matches: PPChar; NumMatches, MaxLength: LongInt);
  cdecl;
var
  List: TStringArray;
  I: Integer;
begin
  try
    List := nil;
    SetLength(List, NumMatches);
    { the first is what all of them begin with }
    for I := 0 to NumMatches - 1 do
      List[I] := StrPas(Matches[I + 1]);
    if Assigned(DisplayHook) then
      DisplayHook(StrPas(Matches[0]), List, MaxLength);
  except
    { forgotten, as in Python }
  end;
end;

{ on_completion: one completion after the other, nil after the last }
function OnCompletion(Text: PChar; State: LongInt): PChar; cdecl;
var
  Match: string;
begin
  Result := nil;
  if not Assigned(CompleterFunc) then
    Exit;
  { no names of files when there is no completion }
  rl_attempted_completion_over^ := 1;
  try
    if CompleterFunc(StrPas(Text), State, Match) then
      Result := c_strdup(PChar(Match));
  except
    Result := nil;
  end;
end;

{ flex_complete: keeps the place of the word, in characters }
function FlexComplete(Text: PChar; First, Last: LongInt): PPChar; cdecl;
var
  Line: string;
begin
  if rl_completion_append_character <> nil then
    rl_completion_append_character^ := 0;
  if rl_completion_suppress_append <> nil then
    rl_completion_suppress_append^ := 0;
  Line := StrPas(rl_line_buffer^);
  BegIdx := PyStr.Len(Copy(Line, 1, First));
  EndIdx := BegIdx + PyStr.Len(Copy(Line, First + 1, Last - First));
  Result := rl_completion_matches(Text, @OnCompletion);
end;

procedure SigwinchHandler(Sig: LongInt); cdecl;
begin
  SigwinchReceived := True;
  { SIG_DFL is 0 and SIG_IGN is 1 }
  if PtrUInt(Pointer(SigwinchOld.sa_handler)) > 1 then
    SigActionHandler(SigwinchOld.sa_handler)(Sig, nil, nil);
end;

procedure SigintHandler(Sig: LongInt); cdecl;
begin
  SigintReceived := True;
end;

{ ---- loading ---- }

{ setup_readline }
procedure SetupReadline;
var
  Item: PHistEntry;
  Act: SigActionRec;
begin
  { it must have a name before it starts: .inputrc can ask for it }
  rl_readline_name^ := 'python';
  { libedit forgets its key bindings when it starts, so start it now }
  if UsingLibedit then
    rl_initialize();
  { from where does it count? }
  add_history('1');
  if history_get(1) = nil then
    LibeditHistoryStart := 0
  else
    LibeditHistoryStart := 1;
  add_history('2');
  FreeHistoryEntry(replace_history_entry(1, 'X', nil));
  Item := history_get(LibeditHistoryStart);
  if (Item <> nil) and (Item^.Line <> nil) and
    (StrPas(Item^.Line) <> 'X') then
    LibeditOffset := 0
  else
    LibeditOffset := 1;
  clear_history_c();
  using_history();
  { Tab inserts a tab until the program binds it; Esc Tab and Esc Esc
    complete }
  rl_bind_key(9, rl_insert);
  rl_bind_key_in_map(9, rl_complete, emacs_meta_keymap);
  rl_bind_key_in_map(27, rl_complete, emacs_meta_keymap);
  if Assigned(rl_resize_terminal) then
  begin
    FillChar(Act, SizeOf(Act), 0);
    FillChar(SigwinchOld, SizeOf(SigwinchOld), 0);
    Act.sa_handler := SigActionHandler(@SigwinchHandler);
    FpSigAction(SIGWINCH, @Act, @SigwinchOld);
  end;
  rl_startup_hook^ := @OnStartupHook;
  if rl_pre_input_hook <> nil then
    rl_pre_input_hook^ := @OnPreInputHook;
  rl_attempted_completion_function^ := @FlexComplete;
  DelimsBuffer := c_strdup(PYTHON_DELIMS);
  { libedit reads the one variable, readline the other }
  if UsingLibedit then
    rl_basic_word_break_characters^ := DelimsBuffer;
  rl_completer_word_break_characters^ := DelimsBuffer;
  { without a terminal no escape sequence may go to the output }
  if not UsingLibedit and not Os.OsIsatty(1) then
    rl_variable_bind('enable-meta-key', 'off');
  { this reads .inputrc, which can change all that }
  if UsingLibedit then
    rl_read_init_file(nil)
  else
    rl_initialize();
  DisableBracketedPaste;
end;

{ sets a pointer to a function or a variable; False when it is not there }
function Load(var Target; const Name: string): Boolean;
begin
  Pointer(Target) := GetProcAddress(LibHandle, Name);
  Result := Pointer(Target) <> nil;
end;

function LoadAll: Boolean;
begin
  { these must all be there }
  Result := Load(rl_parse_and_bind, 'rl_parse_and_bind') and
    Load(rl_read_init_file, 'rl_read_init_file') and
    Load(rl_insert_text, 'rl_insert_text') and
    Load(rl_redisplay, 'rl_redisplay') and
    Load(rl_initialize, 'rl_initialize') and
    Load(rl_bind_key, 'rl_bind_key') and
    Load(rl_bind_key_in_map, 'rl_bind_key_in_map') and
    Load(rl_variable_bind, 'rl_variable_bind') and
    Load(rl_callback_handler_install, 'rl_callback_handler_install') and
    Load(rl_callback_handler_remove, 'rl_callback_handler_remove') and
    Load(rl_callback_read_char, 'rl_callback_read_char') and
    Load(rl_completion_matches, 'rl_completion_matches') and
    Load(add_history, 'add_history') and
    Load(clear_history_c, 'clear_history') and
    Load(using_history, 'using_history') and
    Load(history_get, 'history_get') and
    Load(history_get_history_state, 'history_get_history_state') and
    Load(remove_history, 'remove_history') and
    Load(replace_history_entry, 'replace_history_entry') and
    Load(read_history, 'read_history') and
    Load(write_history, 'write_history') and
    Load(history_truncate_file, 'history_truncate_file') and
    Load(rl_insert, 'rl_insert') and
    Load(rl_complete, 'rl_complete') and
    Load(emacs_meta_keymap, 'emacs_meta_keymap') and
    Load(rl_line_buffer, 'rl_line_buffer') and
    Load(rl_completion_type, 'rl_completion_type') and
    Load(rl_completer_word_break_characters,
      'rl_completer_word_break_characters') and
    Load(rl_basic_word_break_characters,
      'rl_basic_word_break_characters') and
    Load(rl_readline_name, 'rl_readline_name') and
    Load(rl_startup_hook, 'rl_startup_hook') and
    Load(rl_attempted_completion_function,
      'rl_attempted_completion_function') and
    Load(rl_attempted_completion_over, 'rl_attempted_completion_over') and
    Load(rl_library_version, 'rl_library_version') and
    Load(rl_readline_version, 'rl_readline_version');
  { configure looks for these }
  Load(append_history, 'append_history');
  Load(free_history_entry, 'free_history_entry');
  Load(rl_resize_terminal, 'rl_resize_terminal');
  Load(rl_free_line_state, 'rl_free_line_state');
  Load(rl_callback_sigcleanup, 'rl_callback_sigcleanup');
  Load(rl_cleanup_after_signal, 'rl_cleanup_after_signal');
  Load(rl_prep_terminal, 'rl_prep_terminal');
  Load(rl_pre_input_hook, 'rl_pre_input_hook');
  Load(rl_completion_append_character, 'rl_completion_append_character');
  Load(rl_completion_suppress_append, 'rl_completion_suppress_append');
  Load(rl_completion_display_matches_hook,
    'rl_completion_display_matches_hook');
  Load(rl_catch_signals, 'rl_catch_signals');
end;

{ takes the locale of the environment, as Python does at its start }
procedure InitLocale;
var
  Now: PChar;
begin
  Now := c_setlocale(LC_CTYPE, nil);
  if (Now <> nil) and (StrPas(Now) <> 'C') and (StrPas(Now) <> 'POSIX') then
    Exit;
  Now := c_setlocale(LC_CTYPE, '');
  { PEP 538: UTF-8 where the environment says nothing }
  if (Now = nil) or (StrPas(Now) = 'C') or (StrPas(Now) = 'POSIX') then
    if c_setlocale(LC_CTYPE, 'C.UTF-8') = nil then
      c_setlocale(LC_CTYPE, 'UTF-8');
end;

function ReadlineAvailable: Boolean;
var
  Name: string;
begin
  { only one thread may load it }
  EnterCriticalSection(LibLock);
  try
    if not LibTried then
    begin
      LibTried := True;
      if ReadlineLibrary <> '' then
        LibHandle := LoadLibrary(ReadlineLibrary)
      else
        for Name in LIBRARY_NAMES do
          if LibHandle = NilHandle then
            LibHandle := LoadLibrary(Name);
      if (LibHandle <> NilHandle) and not LoadAll then
      begin
        UnloadLibrary(LibHandle);
        LibHandle := NilHandle;
      end;
      if LibHandle <> NilHandle then
      begin
        UsingLibedit := Copy(StrPas(rl_library_version^), 1,
          Length(LIBEDIT_VERSION_TAG)) = LIBEDIT_VERSION_TAG;
        InitLocale;
        SetupReadline;
      end;
    end;
    Result := LibHandle <> NilHandle;
  finally
    LeaveCriticalSection(LibLock);
  end;
end;
{$ELSE}
function ReadlineAvailable: Boolean;
begin
  { Python has no module readline on Windows }
  Result := False;
end;
{$ENDIF}

{ "import readline" }
procedure Need;
begin
  if not ReadlineAvailable then
    { DOWNPORT: raise -> error code }
    raise EPyModuleNotFoundError.Create('No module named ''readline''');
end;

{$IFDEF UNIX}
{ raises the OSError for what a function of the library gave }
procedure CheckErrno(Err: LongInt);
begin
  if Err <> 0 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyOSError(Err);
end;
{$ENDIF}

function ModuleDoc: string;
begin
  Need;
  {$IFDEF UNIX}
  if UsingLibedit then
    Result := 'libedit'
  else
    Result := 'GNU';
  {$ENDIF}
  Result := 'Importing this module enables command line editing using ' +
    Result + ' readline.';
end;

function RuntimeVersion: Integer;
begin
  Need;
  Result := {$IFDEF UNIX}rl_readline_version^{$ELSE}0{$ENDIF};
end;

function LibraryVersion: string;
begin
  Need;
  Result := {$IFDEF UNIX}StrPas(rl_library_version^){$ELSE}''{$ENDIF};
end;

{ ---- the init file ---- }

procedure ParseAndBind(const Line: string);
{$IFDEF UNIX}
var
  Copied: PChar;
{$ENDIF}
begin
  Need;
  {$IFDEF UNIX}
  { the library writes into its argument }
  Copied := c_strdup(PChar(Line));
  rl_parse_and_bind(Copied);
  c_free(Copied);
  {$ENDIF}
end;

procedure ReadInitFile(const FileName: string);
begin
  Need;
  {$IFDEF UNIX}
  CheckErrno(rl_read_init_file(NameOrNil(FileName)));
  DisableBracketedPaste;
  {$ENDIF}
end;

{ ---- the line that is being edited ---- }

function GetLineBuffer: string;
begin
  Need;
  Result := {$IFDEF UNIX}StrPas(rl_line_buffer^){$ELSE}''{$ENDIF};
end;

procedure InsertText(const Text: string);
begin
  Need;
  {$IFDEF UNIX}
  rl_insert_text(PChar(Text));
  {$ENDIF}
end;

procedure Redisplay;
begin
  Need;
  {$IFDEF UNIX}
  rl_redisplay();
  {$ENDIF}
end;

{ ---- the history ---- }

procedure ReadHistoryFile(const FileName: string);
begin
  Need;
  {$IFDEF UNIX}
  CheckErrno(read_history(NameOrNil(FileName)));
  {$ENDIF}
end;

procedure WriteHistoryFile(const FileName: string);
{$IFDEF UNIX}
var
  Err: LongInt;
{$ENDIF}
begin
  Need;
  {$IFDEF UNIX}
  Err := write_history(NameOrNil(FileName));
  if (Err = 0) and (HistoryLength >= 0) then
    history_truncate_file(NameOrNil(FileName), HistoryLength);
  CheckErrno(Err);
  {$ENDIF}
end;

procedure AppendHistoryFile(NElements: Integer; const FileName: string);
{$IFDEF UNIX}
var
  Err: LongInt;
{$ENDIF}
begin
  Need;
  if NElements < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('nelements must be positive');
  {$IFDEF UNIX}
  if not Assigned(append_history) then
    { DOWNPORT: raise -> error code }
    raise EPyAttributeError.Create(
      'module ''readline'' has no attribute ''append_history_file''');
  Err := append_history(NElements - LibeditOffset, NameOrNil(FileName));
  if (Err = 0) and (HistoryLength >= 0) then
    history_truncate_file(NameOrNil(FileName), HistoryLength);
  CheckErrno(Err);
  {$ENDIF}
end;

function GetHistoryLength: Integer;
begin
  Need;
  Result := {$IFDEF UNIX}HistoryLength{$ELSE}0{$ENDIF};
end;

procedure SetHistoryLength(Length: Integer);
begin
  Need;
  {$IFDEF UNIX}
  HistoryLength := Length;
  {$ENDIF}
end;

function GetCurrentHistoryLength: Integer;
begin
  Need;
  Result := {$IFDEF UNIX}CurrentLength{$ELSE}0{$ENDIF};
end;

function GetHistoryItem(Index: Integer; out Line: string): Boolean;
{$IFDEF UNIX}
var
  Entry: PHistEntry;
{$ENDIF}
begin
  Need;
  Line := '';
  Result := False;
  {$IFDEF UNIX}
  if UsingLibedit then
  begin
    { some versions of it crash outside of the range }
    Index := Index - 1 + LibeditHistoryStart;
    if (Index < LibeditHistoryStart) or
      (Index >= CurrentLength + LibeditHistoryStart) then
      Exit;
  end;
  Entry := history_get(Index);
  Result := Entry <> nil;
  if Result then
    Line := StrPas(Entry^.Line);
  {$ENDIF}
end;

procedure CheckPos(Pos: Integer);
begin
  if Pos < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('History index cannot be negative');
end;

{$IFDEF UNIX}
{ frees an entry that is no longer in the history; nil: there was none }
procedure TakeEntry(Entry: PHistEntry; Pos: Integer);
begin
  if Entry = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.CreateFmt('No history item at position %d', [Pos]);
  FreeHistoryEntry(Entry);
end;
{$ENDIF}

procedure RemoveHistoryItem(Pos: Integer);
begin
  Need;
  CheckPos(Pos);
  {$IFDEF UNIX}
  TakeEntry(remove_history(Pos), Pos);
  {$ENDIF}
end;

procedure ReplaceHistoryItem(Pos: Integer; const Line: string);
begin
  Need;
  CheckPos(Pos);
  {$IFDEF UNIX}
  TakeEntry(replace_history_entry(Pos + LibeditOffset, PChar(Line), nil),
    Pos);
  {$ENDIF}
end;

procedure AddHistory(const Line: string);
begin
  Need;
  {$IFDEF UNIX}
  add_history(PChar(Line));
  {$ENDIF}
end;

procedure ClearHistory;
begin
  Need;
  {$IFDEF UNIX}
  clear_history_c();
  {$ENDIF}
end;

procedure SetAutoHistory(Enabled: Boolean);
begin
  Need;
  {$IFDEF UNIX}
  AutoHistory := Enabled;
  {$ENDIF}
end;

{ ---- hooks ---- }

procedure SetStartupHook(Hook: TReadlineHook);
begin
  Need;
  {$IFDEF UNIX}
  StartupHook := Hook;
  {$ENDIF}
end;

procedure SetPreInputHook(Hook: TReadlineHook);
begin
  Need;
  {$IFDEF UNIX}
  PreInputHook := Hook;
  {$ENDIF}
end;

{ ---- completion ---- }

procedure SetCompleter(Completer: TCompleter);
begin
  Need;
  {$IFDEF UNIX}
  CompleterFunc := Completer;
  {$ENDIF}
end;

function GetCompleter: TCompleter;
begin
  Need;
  Result := {$IFDEF UNIX}CompleterFunc{$ELSE}nil{$ENDIF};
end;

function GetCompletionType: Integer;
begin
  Need;
  Result := {$IFDEF UNIX}rl_completion_type^{$ELSE}0{$ENDIF};
end;

function GetBegIdx: Integer;
begin
  Need;
  Result := {$IFDEF UNIX}BegIdx{$ELSE}0{$ENDIF};
end;

function GetEndIdx: Integer;
begin
  Need;
  Result := {$IFDEF UNIX}EndIdx{$ELSE}0{$ENDIF};
end;

procedure SetCompleterDelims(const Delims: string);
{$IFDEF UNIX}
var
  Old: PChar;
{$ENDIF}
begin
  Need;
  {$IFDEF UNIX}
  Old := DelimsBuffer;
  DelimsBuffer := c_strdup(PChar(Delims));
  if UsingLibedit then
    rl_basic_word_break_characters^ := DelimsBuffer;
  rl_completer_word_break_characters^ := DelimsBuffer;
  c_free(Old);
  {$ENDIF}
end;

function GetCompleterDelims: string;
begin
  Need;
  Result := {$IFDEF UNIX}StrPas(rl_completer_word_break_characters^)
    {$ELSE}''{$ENDIF};
end;

procedure SetCompletionDisplayMatchesHook(Hook: TDisplayMatchesHook);
begin
  Need;
  {$IFDEF UNIX}
  DisplayHook := Hook;
  if rl_completion_display_matches_hook = nil then
    Exit;
  { while it is set, the library itself shows nothing }
  if Assigned(Hook) then
    rl_completion_display_matches_hook^ := @OnDisplayMatches
  else
    rl_completion_display_matches_hook^ := nil;
  {$ENDIF}
end;

{ ---- input() ---- }

{$IFDEF UNIX}
{ rlhandler }
procedure LineHandler(Text: PChar); cdecl;
begin
  CompletedLine := Text;
  LineDone := True;
  rl_callback_handler_remove();
end;

{ gives the terminal back in the middle of a line }
procedure AbandonLine;
begin
  if Assigned(rl_free_line_state) then
    rl_free_line_state();
  if Assigned(rl_callback_sigcleanup) then
    rl_callback_sigcleanup();
  if Assigned(rl_cleanup_after_signal) then
    rl_cleanup_after_signal();
  rl_callback_handler_remove();
end;

{ PyErr_CheckSignals. OwnInt: the program has no handler for Ctrl-C }
procedure CheckSignals(OwnInt: Boolean);
begin
  if not OwnInt then
    Signal.SignalCheckSignals
  else if SigintReceived then
    Signal.SignalDefaultIntHandler(SIGINT);
end;

{ readline_until_enter_or_signal; nil at the end of the input }
function ReadUntilEnter(const Prompt: string): PChar;
var
  Fds: TFDSet;
  Pause: TTimeVal;
  HasInput: LongInt;
  Act, OldInt: SigActionRec;
  OwnInt: Boolean;
begin
  if rl_catch_signals <> nil then
    rl_catch_signals^ := 0;
  FillChar(OldInt, SizeOf(OldInt), 0);
  FpSigAction(SIGINT, nil, @OldInt);
  { without a handler Ctrl-C would leave the terminal without echo }
  OwnInt := Pointer(OldInt.sa_handler) = nil;
  if OwnInt then
  begin
    SigintReceived := False;
    FillChar(Act, SizeOf(Act), 0);
    Act.sa_handler := SigActionHandler(@SigintHandler);
    FpSigAction(SIGINT, @Act, nil);
  end;
  try
    LineDone := False;
    CompletedLine := nil;
    rl_callback_handler_install(PChar(Prompt), @LineHandler);
    while not LineDone do
    begin
      if SigwinchReceived then
      begin
        SigwinchReceived := False;
        rl_resize_terminal();
      end;
      fpFD_ZERO(Fds);
      fpFD_SET(0, Fds);
      { a signal that comes just before fpSelect does not end it, so look
        again after a while; Python would wait for the next key }
      Pause.tv_sec := 0;
      Pause.tv_usec := 100000;
      HasInput := fpSelect(1, @Fds, nil, nil, @Pause);
      if HasInput > 0 then
        rl_callback_read_char()
      else if (HasInput = 0) or (fpgeterrno = ESysEINTR) then
        try
          CheckSignals(OwnInt);
        except
          AbandonLine;
          raise;
        end;
    end;
    { one that came while the library was at work; Python sees it as soon as
      input() is done }
    try
      CheckSignals(OwnInt);
    except
      c_free(CompletedLine);
      raise;
    end;
  finally
    if OwnInt then
      FpSigAction(SIGINT, @OldInt, nil);
  end;
  Result := CompletedLine;
end;

{ call_readline; False at the end of the input }
function CallReadline(const Prompt: string; out Line: string): Boolean;
var
  Text: PChar;
  Last: string;
begin
  Line := '';
  Text := ReadUntilEnter(Prompt);
  Result := Text <> nil;
  if not Result then
    Exit;
  Line := StrPas(Text);
  c_free(Text);
  if not AutoHistory or (Line = '') then
    Exit;
  { the same line twice is kept once }
  if (CurrentLength > 0) and GetHistoryItem(CurrentLength, Last) and
    (Last = Line) then
    Exit;
  add_history(PChar(Line));
end;
{$ENDIF}

{$IFDEF WINDOWS}
{ _PyOS_WindowsConsoleReadline; False at the end of the input }
function ReadConsoleLine(out Line: string): Boolean;
var
  Text: UnicodeString;
  Part: array[0..1023] of WideChar;
  Got: DWORD;
  Piece: UnicodeString;
begin
  Line := '';
  Text := '';
  repeat
    Got := 0;
    if not ReadConsoleW(GetStdHandle(STD_INPUT_HANDLE), @Part[0],
      Length(Part), Got, nil) then
      { DOWNPORT: raise -> error code }
      raise PyErrors.PyWindowsError(GetLastError);
    { nothing comes after Ctrl-C }
    if Got = 0 then
      Break;
    SetString(Piece, PWideChar(@Part[0]), Got);
    Text := Text + Piece;
  until Text[Length(Text)] = #10;
  { Ctrl-Z at the start of a line is the end }
  Result := (Text <> '') and (Text[1] <> #26);
  if Result then
    Line := UTF8Encode(Text);
end;
{$ENDIF}

{ is the stream file number Fd, and a terminal? }
function IsTerminal(Stream: TObject; Fd: Integer): Boolean;
begin
  Result := False;
  try
    if Stream = TObject(Sys.SysStdin) then
      Result := Sys.SysStdin.Fileno = Fd
    else
      Result := Sys.SysStdout.Fileno = Fd;
  except
    { a stream without a number }
    on Exception do
      Exit;
  end;
  Result := Result and Os.OsIsatty(Fd);
end;

procedure FlushStdout;
begin
  try
    Sys.SysStdout.Flush;
  except
    { forgotten, as in Python }
    on Exception do
      ;
  end;
end;

{ PyOS_StdioReadline: a terminal without the library; the prompt goes to the
  standard error. False at the end of the input. }
function StdioReadline(const Prompt: string; out Line: string): Boolean;
begin
  if Prompt <> '' then
    Os.OsWrite(2, TByteArray(BytesOf(Prompt)));
  {$IFDEF WINDOWS}
  Result := ReadConsoleLine(Line);
  {$ELSE}
  Line := Sys.SysStdin.ReadLine;
  Result := Line <> '';
  {$ENDIF}
  { without the end of the line }
  if (Line <> '') and (Line[Length(Line)] = #10) then
    SetLength(Line, Length(Line) - 1);
  if (Line <> '') and (Line[Length(Line)] = #13) then
    SetLength(Line, Length(Line) - 1);
end;

function PyInput(const Prompt: string): string;
var
  Line: string;
  Ok: Boolean;
begin
  if Sys.SysStdin = nil then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('lost sys.stdin');
  if Sys.SysStdout = nil then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('lost sys.stdout');
  if Sys.SysStderr = nil then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('lost sys.stderr');
  PyAudit.AuditEvent('builtins.input', [Prompt]);
  try
    Sys.SysStderr.Flush;
  except
    { forgotten, as in Python }
    on Exception do
      ;
  end;
  if IsTerminal(Sys.SysStdin, 0) and IsTerminal(Sys.SysStdout, 1) then
  begin
    FlushStdout;
    {$IFDEF UNIX}
    if ReadlineAvailable then
      Ok := CallReadline(Prompt, Line)
    else
    {$ENDIF}
      Ok := StdioReadline(Prompt, Line);
    if not Ok then
      { DOWNPORT: raise -> error code }
      raise EPyEOFError.Create('');
    PyAudit.AuditEvent('builtins.input/result', [Line]);
    Exit(Line);
  end;
  { not a terminal }
  if Prompt <> '' then
    Sys.SysStdout.Write(Prompt);
  FlushStdout;
  Result := Sys.SysStdin.ReadLine;
  if Result = '' then
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('EOF when reading a line');
  if Result[Length(Result)] = #10 then
    SetLength(Result, Length(Result) - 1);
end;

{$IFDEF UNIX}
initialization
  InitCriticalSection(LibLock);

finalization
  { the library stays: it may still have the terminal's settings }
  DoneCriticalSection(LibLock);
{$ENDIF}
end.
