unit Traceback;

{ Traceback - Free Pascal port of Python's traceback module.

  Translated from CPython 3.12 Lib/traceback.py: stack summaries, exceptions
  with their causes, contexts, notes and groups, SyntaxErrors, the marks
  below a part of a line, and the suggestions for a wrong name. The frames
  are those of the running program, or any that the caller has.

  Real stacks:
  - ExtractStack has the calls of the running program, ExtractTb those of
    the exception that an except block handles. The names of the procedures
    and the lines come from the debug information, so compile with -g. The
    compiler option -gw3 keeps upper and lower case in the names. Without
    debug information a frame has its address for a name, the program for a
    file and no line. The lines are read from the source files, if LineCache
    finds them.
  - The traceback of an exception in Python starts at the frame that handles
    it. The run-time library has all the calls up to the main program, whose
    frame is '<module>' here.
  - The unit sets RaiseMaxFrameCount to 1000, so that more than 16 frames of
    an exception are kept.
  - On Windows, the compiler takes a procedure with except blocks for longer
    than it is, so the frame of the procedure after it can get its name and
    line.
  - The context of an exception is one that is still being handled, in an
    except block around the current one.

  Adaptations:
  - An exception is a TExcValue, with all that the module reads from an
    exception in Python. Pascal exceptions have no causes and notes;
    ExcValueOf makes a TExcValue of one, to which they can be added.
  - A frame is the record TFrameSummary, and None as a number is NoLine. A
    StackSummary is an array of them. Locals are texts already, for there is
    no repr() of the variables of a procedure.
  - format_frame_summary() can be replaced by a TFrameFormatter.
  - The names that a suggestion can come from are given in TExcValue.
  - Files are TTextIOBase of PyIO; without one, output goes to ErrOutput.
  - walk_stack(), walk_tb() and clear_frames() have no use here: a stack is
    always an array, and its frames hold no variables. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyIO;

const
  { None for a number }
  NoLine = Low(Integer);
  { None for a limit }
  NoLimit = Low(Integer);

type
  { traceback.FrameSummary }
  TFrameSummary = record
    FileName: string;
    LineNo: Integer;
    Name: string;
    { the part of the code that was running; columns count bytes from 0 }
    EndLineNo, ColNo, EndColNo: Integer;
    { the line of the source with its whitespace, once HasLine is set }
    HasLine: Boolean;
    OriginalLine: string;
    { the variables, with the repr() of their values }
    LocalNames, LocalValues: TStringArray;
  end;

  { traceback.StackSummary; the call that came last is at the end }
  TStackSummary = array of TFrameSummary;

  { gives the text of a frame, or False to leave the frame out }
  TFrameFormatter = function(const Frame: TFrameSummary; out Text: string):
    Boolean;

  { where the suggestion for a wrong name can come from }
  TSuggestionKind = (skNone, skImport, skAttribute, skName);

  TExcValue = class;
  TExcValueArray = array of TExcValue;

  { what the module reads from an exception }
  TExcValue = class
  private
    FOwned: TExcValueArray;
  public
    { the name with the module in front, unless that is builtins }
    TypeName: string;
    { str() of the exception }
    Text: string;
    { __traceback__ }
    Stack: TStackSummary;
    { __cause__ and __context__. SuppressContext is set by "raise ... from",
      so by SetCause as well. They are not owned, and may form a cycle. }
    Cause, Context: TExcValue;
    SuppressContext: Boolean;
    { __notes__, or the repr() of one that is not a list }
    Notes: TStringArray;
    NotesRepr: string;
    { an exception group: exceptions }
    IsGroup: Boolean;
    Exceptions: TExcValueArray;
    { SyntaxError; '' and NoLine are None }
    IsSyntaxError: Boolean;
    FileName, Msg: string;
    LineNo, EndLineNo, Offset, EndOffset: Integer;
    HasSource: Boolean;
    Source: string;                 { the attribute text }
    { ImportError with name_from, AttributeError and NameError with name }
    Suggestion: TSuggestionKind;
    WrongName: string;
    { the names there are: dir() of the object, or the variables }
    Candidates: TStringArray;
    { NameError: the method's self has an attribute with this name }
    SelfHasName: Boolean;
    { NameError: there is a module of the standard library with this name }
    IsModule: Boolean;
    constructor Create(const ATypeName: string = ''; const AText: string =
      '');
    destructor Destroy; override;
    { another exception, which this one will free }
    function Another(const ATypeName: string; const AText: string = ''):
      TExcValue;
    { raise ... from ACause }
    procedure SetCause(ACause: TExcValue);
    { add_note() }
    procedure AddNote(const Note: string);
  end;

  TTracebackOptions = record
    Limit: Integer;
    LookupLines: Boolean;
    CaptureLocals: Boolean;
    { without a context that will not be shown }
    Compact: Boolean;
    MaxGroupWidth, MaxGroupDepth: Integer;
  end;

  { traceback.TracebackException: an exception ready for rendering }
  TTracebackException = class
  private
    FStack: TStackSummary;
    FTypeName, FStr: string;
    FNotes: TStringArray;
    FNotesRepr: string;
    FCause, FContext: TTracebackException;
    FSuppressContext, FIsGroup, FIsSyntaxError: Boolean;
    FExceptions: array of TTracebackException;
    FMaxGroupWidth, FMaxGroupDepth: Integer;
    FFileName, FMsg, FText: string;
    FHasText: Boolean;
    FLineNo, FEndLineNo, FOffset, FEndOffset: Integer;
    procedure Fill(Exc: TExcValue; const Options: TTracebackOptions;
      Seen: TFPList);
    procedure Complete(Exc: TExcValue; const Options: TTracebackOptions;
      Seen: TFPList);
    procedure FormatSyntaxError(var Res: TStringArray);
    function GetException(I: Integer): TTracebackException;
    function GetCount: Integer;
  public
    { nil is None }
    constructor Create(Exc: TExcValue);
    constructor Create(Exc: TExcValue; const Options: TTracebackOptions);
    destructor Destroy; override;
    { the lines of the message, each with its end }
    function FormatExceptionOnly: TStringArray;
    { all of it. Without Chain, the cause and the context are left out. }
    function Format(Chain: Boolean = True): TStringArray;
    procedure Print(Dest: TTextIOBase = nil; Chain: Boolean = True);
    { == }
    function SameAs(Other: TTracebackException): Boolean;
    property Stack: TStackSummary read FStack;
    property ExcType: string read FTypeName;
    { str() }
    property Str: string read FStr;
    property Notes: TStringArray read FNotes;
    property Cause: TTracebackException read FCause;
    property Context: TTracebackException read FContext;
    property SuppressContext: Boolean read FSuppressContext;
    { an exception group and its exceptions }
    property IsGroup: Boolean read FIsGroup;
    property Exceptions[I: Integer]: TTracebackException read GetException;
    property ExceptionCount: Integer read GetCount;
    { of a SyntaxError }
    property FileName: string read FFileName;
    property LineNo: Integer read FLineNo;
    property EndLineNo: Integer read FEndLineNo;
    property Text: string read FText;
    property Offset: Integer read FOffset;
    property EndOffset: Integer read FEndOffset;
    property Msg: string read FMsg;
  end;

var
  { sys.tracebacklimit }
  TracebackLimit: Integer = NoLimit;
  { sys.last_exc, for PrintLast }
  LastExc: TExcValue = nil;

{ ---- frames ---- }

{ a frame of any source }
function FrameSummary(const FileName: string; LineNo: Integer;
  const Name: string; LookupLine: Boolean = True): TFrameSummary;
function FrameSummary(const FileName: string; LineNo: Integer;
  const Name, Line: string): TFrameSummary;
{ the property line: without the whitespace around it }
function FrameLine(var Frame: TFrameSummary): string;
{ == }
function SameFrame(const A, B: TFrameSummary): Boolean;
function FrameRepr(const Frame: TFrameSummary): string;
{ StackSummary.extract(): the first Limit frames, or the last ones if it is
  negative, with their lines from the source files }
function StackExtract(const Frames: TStackSummary; Limit: Integer = NoLimit;
  LookupLines: Boolean = True; CaptureLocals: Boolean = False):
  TStackSummary;
function FormatFrameSummary(Frame: TFrameSummary): string;
{ StackSummary.format(). Repeated lines of a recursion are only counted. }
function FormatList(const Stack: TStackSummary;
  Formatter: TFrameFormatter = nil): TStringArray;
procedure PrintList(const Stack: TStackSummary; Dest: TTextIOBase = nil);

{ ---- the running program ---- }

{ the calls up to the caller of ExtractStack }
function ExtractStack(Limit: Integer = NoLimit): TStackSummary;
function FormatStack(Limit: Integer = NoLimit): TStringArray;
procedure PrintStack(Limit: Integer = NoLimit; Dest: TTextIOBase = nil);
{ the calls up to the place that raised the exception which is being
  handled; nil if there is none }
function ExtractTb(Limit: Integer = NoLimit): TStackSummary;
function FormatTb(Limit: Integer = NoLimit): TStringArray;
procedure PrintTb(Limit: Integer = NoLimit; Dest: TTextIOBase = nil);
{ the frame with a code address of the program }
function FrameOfAddress(Address: CodePointer): TFrameSummary;

{ ---- exceptions ---- }

{ E as the module sees it, with its stack and context if it is being
  handled. The caller frees it. }
function ExcValueOf(E: Exception): TExcValue;
{ sys.exception(), or nil }
function CurrentExcValue: TExcValue;

function DefaultOptions(Limit: Integer = NoLimit): TTracebackOptions;

function FormatException(Exc: TExcValue; Limit: Integer = NoLimit;
  Chain: Boolean = True): TStringArray;
function FormatException(E: Exception; Limit: Integer = NoLimit;
  Chain: Boolean = True): TStringArray;
procedure PrintException(Exc: TExcValue; Limit: Integer = NoLimit;
  Dest: TTextIOBase = nil; Chain: Boolean = True);
procedure PrintException(E: Exception; Limit: Integer = NoLimit;
  Dest: TTextIOBase = nil; Chain: Boolean = True);
function FormatExceptionOnly(Exc: TExcValue): TStringArray;
function FormatExceptionOnly(E: Exception): TStringArray;
{ these three for the exception that is being handled }
function FormatExc(Limit: Integer = NoLimit; Chain: Boolean = True): string;
procedure PrintExc(Limit: Integer = NoLimit; Dest: TTextIOBase = nil;
  Chain: Boolean = True);
{ for LastExc }
procedure PrintLast(Limit: Integer = NoLimit; Dest: TTextIOBase = nil;
  Chain: Boolean = True);

{ ---- helpers of the module ---- }

{ _display_width: the columns that the first Offset characters take }
function DisplayWidth(const S: string; Offset: Integer): Integer;
{ _levenshtein_distance: how much it takes to make B of A, or MaxCost + 1 }
function LevenshteinDistance(const A, B: string; MaxCost: Integer): Integer;
{ the operator or index in an expression of Python, which gets other marks;
  offsets count characters }
function CaretAnchors(const Segment: string; out LeftEnd, RightStart:
  Integer): Boolean;

implementation

uses
  lnfodwrf, PyErrors, Json, Ast, TextWrap, HtmlParser, LineCache;

{$I traceback_tables.inc}

const
  RECURSIVE_CUTOFF = 3;
  CAUSE_MESSAGE = #10'The above exception was the direct cause of the ' +
    'following exception:'#10#10;
  CONTEXT_MESSAGE = #10'During handling of the above exception, another ' +
    'exception occurred:'#10#10;

type
  TCodePoints = array of LongInt;

procedure Append(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ ---- characters ---- }

function Decode(const S: string): TCodePoints;
var
  I, N, More: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    More := 0;
    case Ord(S[I]) of
      $C2..$DF: More := 1;
      $E0..$EF: More := 2;
      $F0..$F4: More := 3;
    end;
    Result[N] := Ord(S[I]);
    if More > 0 then
      Result[N] := Result[N] and ($3F shr More);
    while (More > 0) and (I < Length(S)) and
      ((Ord(S[I + 1]) and $C0) = $80) do
    begin
      Inc(I);
      Dec(More);
      Result[N] := (Result[N] shl 6) or (Ord(S[I]) and $3F);
    end;
    Inc(N);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function CodePointToUtf8(Cp: LongInt): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ characters First..Last-1 of S, from 0 }
function Slice(const S: string; First, Last: Integer): string;
var
  I, N, Start: Integer;
begin
  if Last <= First then
    Exit('');
  N := -1;
  Start := 0;
  for I := 1 to Length(S) + 1 do
  begin
    if (I <= Length(S)) and ((Ord(S[I]) and $C0) = $80) then
      Continue;
    Inc(N);
    if N = First then
      Start := I;
    if N = Last then
      Exit(Copy(S, Start, I - Start));
  end;
  if Start = 0 then
    Exit('');
  Result := Copy(S, Start, MaxInt);
end;

function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ _byte_offset_to_character_offset }
function CharOffset(const S: string; Offset: Integer): Integer;
begin
  Result := CharCount(Copy(S, 1, Offset));
end;

{ _display_width: the columns of the first Offset characters }
function DisplayWidth(const S: string; Offset: Integer): Integer;
var
  Cps: TCodePoints;
  I, L, H, M: Integer;
begin
  if CharCount(S) = Length(S) then
    Exit(Offset);
  Cps := Decode(S);
  if Offset > Length(Cps) then
    Offset := Length(Cps);
  Result := Offset;
  for I := 0 to Offset - 1 do
  begin
    L := 0;
    H := High(WIDE);
    while L <= H do
    begin
      M := (L + H) div 2;
      if Cps[I] < WIDE[M, 0] then
        H := M - 1
      else if Cps[I] > WIDE[M, 1] then
        L := M + 1
      else
      begin
        Inc(Result);
        Break;
      end;
    end;
  end;
end;

{ str.isspace() of a character }
function IsSpace(Cp: LongInt): Boolean;
begin
  case Cp of
    9..13, 28..32, $85, $A0, $1680, $2000..$200A, $2028, $2029, $202F,
    $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

function LStrip(const S: string): string;
var
  Cps: TCodePoints;
  I: Integer;
begin
  Cps := Decode(S);
  I := 0;
  while (I < Length(Cps)) and IsSpace(Cps[I]) do
    Inc(I);
  Result := Slice(S, I, Length(Cps));
end;

function RStrip(const S: string): string;
var
  Cps: TCodePoints;
  I: Integer;
begin
  Cps := Decode(S);
  I := Length(Cps);
  while (I > 0) and IsSpace(Cps[I - 1]) do
    Dec(I);
  Result := Slice(S, 0, I);
end;

{ ---- frames ---- }

function FrameSummary(const FileName: string; LineNo: Integer;
  const Name: string; LookupLine: Boolean): TFrameSummary;
begin
  Result := Default(TFrameSummary);
  Result.FileName := FileName;
  Result.LineNo := LineNo;
  Result.Name := Name;
  Result.EndLineNo := NoLine;
  Result.ColNo := NoLine;
  Result.EndColNo := NoLine;
  if LookupLine then
    FrameLine(Result);
end;

function FrameSummary(const FileName: string; LineNo: Integer;
  const Name, Line: string): TFrameSummary;
begin
  Result := FrameSummary(FileName, LineNo, Name, False);
  Result.HasLine := True;
  Result.OriginalLine := Line;
end;

function FrameLine(var Frame: TFrameSummary): string;
begin
  if not Frame.HasLine then
  begin
    if Frame.LineNo = NoLine then
      Exit('');
    Frame.OriginalLine := GetLine(Frame.FileName, Frame.LineNo);
    Frame.HasLine := True;
  end;
  Result := LStrip(RStrip(Frame.OriginalLine));
end;

function SameTexts(const A, B: TStringArray): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  for I := 0 to High(A) do
    Result := Result and (A[I] = B[I]);
end;

function SameFrame(const A, B: TFrameSummary): Boolean;
begin
  Result := (A.FileName = B.FileName) and (A.LineNo = B.LineNo) and
    (A.Name = B.Name) and SameTexts(A.LocalNames, B.LocalNames) and
    SameTexts(A.LocalValues, B.LocalValues);
end;

function LineText(LineNo: Integer): string;
begin
  if LineNo = NoLine then
    Result := 'None'
  else
    Result := IntToStr(LineNo);
end;

function FrameRepr(const Frame: TFrameSummary): string;
begin
  Result := '<FrameSummary file ' + Frame.FileName + ', line ' +
    LineText(Frame.LineNo) + ' in ' + Frame.Name + '>';
end;

function StackExtract(const Frames: TStackSummary; Limit: Integer;
  LookupLines, CaptureLocals: Boolean): TStackSummary;
var
  I, First, Count: Integer;
begin
  if Limit = NoLimit then
  begin
    Limit := TracebackLimit;
    if (Limit <> NoLimit) and (Limit < 0) then
      Limit := 0;
  end;
  First := 0;
  Count := Length(Frames);
  if Limit <> NoLimit then
    if Limit >= 0 then
    begin
      if Count > Limit then
        Count := Limit;
    end
    else if Count > -Limit then
    begin
      First := Count + Limit;
      Count := -Limit;
    end;
  Result := Copy(Frames, First, Count);
  for I := 0 to High(Result) do
  begin
    CheckCache(Result[I].FileName);
    if not CaptureLocals then
    begin
      Result[I].LocalNames := nil;
      Result[I].LocalValues := nil;
    end;
  end;
  { If immediate lookup was desired, trigger lookups now. }
  if LookupLines then
    for I := 0 to High(Result) do
      FrameLine(Result[I]);
end;

function Repeated(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Count do
    Result := Result + S;
end;

{ the line with marks below the code that was running; '' without them }
function MarkLine(const Frame: TFrameSummary; const Stripped: string):
  string;
var
  Line, Segment: string;
  First, Last, FirstCol, LastCol, LeftEnd, RightStart, Removed: Integer;
  LeftCol, RightCol: Integer;
  Anchors: Boolean;
begin
  Result := '';
  if (Frame.ColNo = NoLine) or (Frame.EndColNo = NoLine) then
    Exit;
  Line := Frame.OriginalLine;
  Removed := CharCount(Line) - CharCount(Stripped);
  First := CharOffset(Line, Frame.ColNo);
  Last := CharOffset(Line, Frame.EndColNo);
  Segment := '';
  if Last > First then
    Segment := Slice(Line, First, Last);
  Anchors := False;
  if Frame.LineNo = Frame.EndLineNo then
    Anchors := CaretAnchors(Segment, LeftEnd, RightStart)
  else
    { Don't count the newline since the anchors only need to go up until the
      last character of the line. }
    Last := CharCount(RStrip(Line));
  { show indicators if primary char doesn't span the frame line }
  if not ((Last - First < CharCount(Stripped)) or
    (Anchors and (RightStart - LeftEnd > 0))) then
    Exit;
  { When showing this on a terminal, some of the non-ASCII characters might
    be rendered as double-width characters, so we need to take that into
    account when calculating the length of the line. }
  FirstCol := DisplayWidth(Line, First) + 1;
  LastCol := DisplayWidth(Line, Last) + 1;
  Result := '    ' + Repeated(' ', FirstCol - Removed);
  if Anchors then
  begin
    LeftCol := DisplayWidth(Segment, LeftEnd);
    RightCol := DisplayWidth(Segment, RightStart);
    Result := Result + Repeated('~', LeftCol) +
      Repeated('^', RightCol - LeftCol) +
      Repeated('~', LastCol - FirstCol - RightCol);
  end
  else
    Result := Result + Repeated('^', LastCol - FirstCol);
  Result := Result + #10;
end;

function FormatFrameSummary(Frame: TFrameSummary): string;
var
  Line, Name: string;
  I, J: Integer;
  Order: array of Integer;
begin
  Result := '  File "' + Frame.FileName + '", line ' +
    LineText(Frame.LineNo) + ', in ' + Frame.Name + #10;
  Line := FrameLine(Frame);
  if Line <> '' then
    Result := Result + '    ' + Line + #10 + MarkLine(Frame, Line);
  { the variables, by name }
  Order := nil;
  SetLength(Order, Length(Frame.LocalNames));
  for I := 0 to High(Order) do
  begin
    Name := Frame.LocalNames[I];
    J := I;
    while (J > 0) and
      (CompareStr(Frame.LocalNames[Order[J - 1]], Name) > 0) do
    begin
      Order[J] := Order[J - 1];
      Dec(J);
    end;
    Order[J] := I;
  end;
  for I := 0 to High(Order) do
    Result := Result + '    ' + Frame.LocalNames[Order[I]] + ' = ' +
      Frame.LocalValues[Order[I]] + #10;
end;

function FormatList(const Stack: TStackSummary; Formatter: TFrameFormatter):
  TStringArray;
var
  I, Last, Count: Integer;
  Text: string;

  procedure ShowCount;
  begin
    if Count <= RECURSIVE_CUTOFF then
      Exit;
    Dec(Count, RECURSIVE_CUTOFF);
    Text := '';
    if Count > 1 then
      Text := 's';
    Append(Result, '  [Previous line repeated ' + IntToStr(Count) +
      ' more time' + Text + ']'#10);
  end;

begin
  Result := nil;
  Last := -1;
  Count := 0;
  for I := 0 to High(Stack) do
  begin
    if Formatter <> nil then
      if not Formatter(Stack[I], Text) then
        Continue;
    if (Last < 0) or (Stack[Last].FileName <> Stack[I].FileName) or
      (Stack[I].LineNo = NoLine) or (Stack[Last].LineNo <> Stack[I].LineNo)
      or (Stack[Last].Name <> Stack[I].Name) then
    begin
      ShowCount;
      Last := I;
      Count := 0;
    end;
    Inc(Count);
    if Count > RECURSIVE_CUTOFF then
      Continue;
    if Formatter = nil then
      Text := FormatFrameSummary(Stack[I])
    else
      Formatter(Stack[I], Text);
    Append(Result, Text);
  end;
  ShowCount;
end;

procedure Output(const Lines: TStringArray; Dest: TTextIOBase);
var
  I: Integer;
begin
  for I := 0 to High(Lines) do
    if Dest <> nil then
      Dest.Write(Lines[I])
    else
      Write(ErrOutput, Lines[I]);
  if Dest = nil then
    Flush(ErrOutput);
end;

procedure PrintList(const Stack: TStackSummary; Dest: TTextIOBase);
begin
  Output(FormatList(Stack), Dest);
end;

{ ---- the running program ---- }

var
  { lnfodwrf has its state in global variables }
  InfoLock: TRTLCriticalSection;

function AddressText(Address: CodePointer): string;
begin
  Result := '0x' + LowerCase(IntToHex(PtrUInt(Address), 1));
end;

{ the frame of an instruction, or of the call before a return address.
  GetLineInfo looks for the code in front of an address. }
function FrameAt(Address: CodePointer; IsReturn: Boolean): TFrameSummary;
var
  Func, Source: ShortString;
  Line: LongInt;
  Found: Boolean;
begin
  Func := '';
  Source := '';
  Line := 0;
  EnterCriticalSection(InfoLock);
  try
    Found := GetLineInfo(PtrUInt(Address) + PtrUInt(Ord(not IsReturn)), Func,
      Source, Line);
  finally
    LeaveCriticalSection(InfoLock);
  end;
  if not Found or (Source = '') then
    Exit(FrameSummary(ParamStr(0), NoLine, AddressText(Address), False));
  if (Func = 'main') or (Func = '$main') then
    Func := '<module>';
  if Func = '' then
    Func := AddressText(Address);
  Result := FrameSummary(Source, Line, Func, False);
end;

function FrameOfAddress(Address: CodePointer): TFrameSummary;
begin
  Result := FrameAt(Address, False);
end;

{ the frames of the addresses, the oldest first, from the main program }
function FramesOf(First: CodePointer; Addresses: PCodePointer;
  Count: Integer): TStackSummary;
var
  I: Integer;
  List: TStackSummary;
  Frame: TFrameSummary;
begin
  List := nil;
  if First <> nil then
  begin
    SetLength(List, 1);
    List[0] := FrameAt(First, False);
  end;
  for I := 0 to Count - 1 do
  begin
    if (List <> nil) and (List[High(List)].Name = '<module>') then
      { only the start-up code comes before it }
      Break;
    if Addresses[I] = nil then
      Break;
    Frame := FrameAt(Addresses[I], True);
    SetLength(List, Length(List) + 1);
    List[High(List)] := Frame;
  end;
  Result := nil;
  SetLength(Result, Length(List));
  for I := 0 to High(List) do
    Result[High(List) - I] := List[I];
end;

{ from the frame of a procedure to that of its caller, with the address where
  the caller goes on }
procedure NextFrame(var Frame: Pointer; out Address: CodePointer);
begin
  {$IFDEF CPUAARCH64}
  { get_caller_addr() of FPC 3.2.2 is one frame too far }
  Address := PPointer(Frame)[1];
  Frame := PPointer(Frame)^;
  {$ELSE}
  Address := get_caller_addr(Frame);
  Frame := get_caller_frame(Frame);
  {$ENDIF}
end;

{$IFDEF CPUAARCH64}
{ ... and so the run-time library misses the call before the procedure that
  raises an exception. This finds it, while the stack is still there. }
var
  OldRaiseProc: TExceptProc;

procedure AddMissingFrame(Obj: TObject; Addr: CodePointer; FrameCount:
  LongInt; Frames: PCodePointer);
var
  P: PExceptObject;
  Frame: Pointer;
  Address: CodePointer;
  Calls: array[0..1099] of CodePointer;
  List: PCodePointer;
  Count, First, I: Integer;
begin
  P := RaiseList;
  if (P <> nil) and (P^.Framecount > 0) then
  begin
    Frame := get_frame;
    Count := 0;
    repeat
      NextFrame(Frame, Address);
      Calls[Count] := Address;
      Inc(Count);
    until (Address = nil) or (Frame = nil) or (Count > High(Calls));
    { where the library's list begins. In a recursion many calls have the
      same address, so all that follow have to agree. }
    First := 1;
    while First < Count do
    begin
      I := 0;
      while (First + I < Count) and (I < P^.Framecount) and
        (Calls[First + I] = P^.Frames[I]) do
        Inc(I);
      if (I > 0) and ((First + I = Count) or (I = P^.Framecount)) then
        Break;
      Inc(First);
    end;
    if First < Count then
    begin
      List := GetMem((P^.Framecount + 1) * SizeOf(CodePointer));
      List[0] := Calls[First - 1];
      Move(P^.Frames^, List[1], P^.Framecount * SizeOf(CodePointer));
      FreeMem(P^.Frames);
      P^.Frames := List;
      Inc(P^.Framecount);
      Frames := List;
      FrameCount := P^.Framecount;
    end;
  end;
  if OldRaiseProc <> nil then
    OldRaiseProc(Obj, Addr, FrameCount, Frames);
end;
{$ENDIF}

{ the calls above Frame, which is that of a procedure of this unit }
function StackAbove(Frame: Pointer; Limit: Integer): TStackSummary;
var
  Addresses: array of CodePointer;
  Address: CodePointer;
  Count, I: Integer;
  Newest: TStackSummary;
begin
  Addresses := nil;
  Count := 0;
  NextFrame(Frame, Address);
  while (Address <> nil) and (Count < RaiseMaxFrameCount) do
  begin
    if Count = Length(Addresses) then
      SetLength(Addresses, 2 * Count + 32);
    Addresses[Count] := Address;
    Inc(Count);
    if Frame = nil then
      Break;
    NextFrame(Frame, Address);
  end;
  if Count = 0 then
    Exit(nil);
  Newest := FramesOf(nil, @Addresses[0], Count);
  { the limit counts from the newest call }
  Result := nil;
  SetLength(Result, Length(Newest));
  for I := 0 to High(Newest) do
    Result[I] := Newest[High(Newest) - I];
  Newest := StackExtract(Result, Limit);
  SetLength(Result, Length(Newest));
  for I := 0 to High(Newest) do
    Result[I] := Newest[High(Newest) - I];
end;

function ExtractStack(Limit: Integer): TStackSummary;
begin
  Result := StackAbove(get_frame, Limit);
end;

function FormatStack(Limit: Integer): TStringArray;
begin
  Result := FormatList(StackAbove(get_frame, Limit));
end;

procedure PrintStack(Limit: Integer; Dest: TTextIOBase);
begin
  PrintList(StackAbove(get_frame, Limit), Dest);
end;

{ the frames of an entry in the list of exceptions being handled }
function FramesOfRaise(P: PExceptObject): TStackSummary;
begin
  Result := FramesOf(P^.Addr, P^.Frames, P^.Framecount);
end;

function ExtractTb(Limit: Integer): TStackSummary;
begin
  Result := nil;
  if RaiseList <> nil then
    Result := StackExtract(FramesOfRaise(RaiseList), Limit);
end;

function FormatTb(Limit: Integer): TStringArray;
begin
  Result := FormatList(ExtractTb(Limit));
end;

procedure PrintTb(Limit: Integer; Dest: TTextIOBase);
begin
  PrintList(ExtractTb(Limit), Dest);
end;

{ ---- TExcValue ---- }

constructor TExcValue.Create(const ATypeName, AText: string);
begin
  inherited Create;
  TypeName := ATypeName;
  Text := AText;
  LineNo := NoLine;
  EndLineNo := NoLine;
  Offset := NoLine;
  EndOffset := NoLine;
end;

destructor TExcValue.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FOwned) do
    FOwned[I].Free;
  inherited Destroy;
end;

function TExcValue.Another(const ATypeName, AText: string): TExcValue;
begin
  Result := TExcValue.Create(ATypeName, AText);
  SetLength(FOwned, Length(FOwned) + 1);
  FOwned[High(FOwned)] := Result;
end;

procedure TExcValue.SetCause(ACause: TExcValue);
begin
  Cause := ACause;
  SuppressContext := True;
end;

procedure TExcValue.AddNote(const Note: string);
begin
  Append(Notes, Note);
end;

{ fills Exc with what E has }
procedure FillExcValue(Exc: TExcValue; E: TObject);
var
  S: ESyntaxError;
begin
  Exc.TypeName := E.ClassName;
  if E is EPyError then
    Exc.TypeName := EPyError(E).PyName;
  if E is Exception then
    Exc.Text := Exception(E).Message;
  if E is ESyntaxError then
  begin
    S := ESyntaxError(E);
    Exc.IsSyntaxError := True;
    Exc.TypeName := Copy(S.ClassName, 2, MaxInt);
    Exc.Msg := S.Msg;
    Exc.FileName := '<unknown>';
    if S.Filename <> '' then
      Exc.FileName := S.Filename;
    Exc.LineNo := S.Lineno;
    Exc.EndLineNo := S.EndLineno;
    Exc.Offset := S.Offset;
    Exc.EndOffset := S.EndOffset;
    Exc.Source := S.SourceText;
    Exc.HasSource := S.SourceText <> '';
  end;
end;

function ExcValueOf(E: Exception): TExcValue;
var
  P: PExceptObject;
  Exc: TExcValue;
begin
  Result := TExcValue.Create;
  FillExcValue(Result, E);
  P := RaiseList;
  while (P <> nil) and (TObject(P^.FObject) <> TObject(E)) do
    P := P^.Next;
  if P = nil then
    Exit;
  Result.Stack := FramesOfRaise(P);
  { the exceptions of the except blocks around this one }
  Exc := Result;
  P := P^.Next;
  while P <> nil do
  begin
    Exc.Context := Result.Another('');
    Exc := Exc.Context;
    FillExcValue(Exc, TObject(P^.FObject));
    Exc.Stack := FramesOfRaise(P);
    P := P^.Next;
  end;
end;

function CurrentExcValue: TExcValue;
begin
  if (RaiseList = nil) or not (TObject(RaiseList^.FObject) is Exception) then
    Exit(nil);
  Result := ExcValueOf(Exception(RaiseList^.FObject));
end;

{ ---- suggestions ---- }

const
  MAX_CANDIDATE_ITEMS = 750;
  MAX_STRING_SIZE = 40;
  MOVE_COST = 2;
  CASE_COST = 1;

{ the lower case of a character }
function LowerOf(Cp: LongInt): string;
begin
  if Cp < $80 then
    Exit(LowerCase(Chr(Cp)));
  Result := PyStrLower(CodePointToUtf8(Cp));
end;

function SubstitutionCost(A, B: LongInt): Integer;
begin
  if A = B then
    Exit(0);
  if LowerOf(A) = LowerOf(B) then
    Exit(CASE_COST);
  Result := MOVE_COST;
end;

function LevenshteinDistance(const A, B: string; MaxCost: Integer): Integer;
var
  X, Y, T: TCodePoints;
  Row: array of Integer;
  Pre, Post, I, J, Distance, Substitute, InsertDelete, Minimum: Integer;
begin
  { Both strings are the same }
  if A = B then
    Exit(0);
  X := Decode(A);
  Y := Decode(B);
  { Trim away common affixes }
  Pre := 0;
  while (Pre < Length(X)) and (Pre < Length(Y)) and (X[Pre] = Y[Pre]) do
    Inc(Pre);
  X := Copy(X, Pre, Length(X));
  Y := Copy(Y, Pre, Length(Y));
  Post := 0;
  while (Post < Length(X)) and (Post < Length(Y)) and
    (X[High(X) - Post] = Y[High(Y) - Post]) do
    Inc(Post);
  SetLength(X, Length(X) - Post);
  SetLength(Y, Length(Y) - Post);
  if (X = nil) or (Y = nil) then
    Exit(MOVE_COST * (Length(X) + Length(Y)));
  if (Length(X) > MAX_STRING_SIZE) or (Length(Y) > MAX_STRING_SIZE) then
    Exit(MaxCost + 1);
  { Prefer shorter buffer }
  if Length(Y) < Length(X) then
  begin
    T := X;
    X := Y;
    Y := T;
  end;
  { Quick fail when a match is impossible }
  if (Length(Y) - Length(X)) * MOVE_COST > MaxCost then
    Exit(MaxCost + 1);
  { Instead of producing the whole traditional len(a)-by-len(b) matrix, we
    can update just one row in place. Initialize the buffer row }
  Row := nil;
  SetLength(Row, Length(X));
  for I := 0 to High(Row) do
    Row[I] := MOVE_COST * (I + 1);
  Result := 0;
  for J := 0 to High(Y) do
  begin
    Distance := J * MOVE_COST;
    Result := Distance;
    Minimum := MaxInt;
    for I := 0 to High(X) do
    begin
      { 1) Previous distance in this row is cost(b[:b_index], a[:index]) }
      Substitute := Distance + SubstitutionCost(Y[J], X[I]);
      { 2) cost(b[:b_index], a[:index+1]) from previous row }
      Distance := Row[I];
      { 3) existing result is cost(b[:b_index+1], a[index]) }
      InsertDelete := Result;
      if Distance < InsertDelete then
        InsertDelete := Distance;
      Inc(InsertDelete, MOVE_COST);
      Result := Substitute;
      if InsertDelete < Result then
        Result := InsertDelete;
      { cost(b[:b_index+1], a[:index+1]) }
      Row[I] := Result;
      if Result < Minimum then
        Minimum := Result;
    end;
    if Minimum > MaxCost then
      { Everything in this row is too big, so bail early. }
      Exit(MaxCost + 1);
  end;
end;

{ _compute_suggestion_error; '' for None }
function ComputeSuggestion(Exc: TExcValue): string;
var
  Len, Best, Limit, Distance: Integer;
  Name: string;
begin
  Result := '';
  if Exc.Suggestion = skName then
  begin
    { no frame to look for names }
    if Exc.Stack = nil then
      Exit;
    { Check first if we are in a method and the instance has the wrong name
      as attribute }
    if Exc.SelfHasName then
      Exit('self.' + Exc.WrongName);
  end;
  { Compute closest match }
  if Length(Exc.Candidates) > MAX_CANDIDATE_ITEMS then
    Exit;
  Len := CharCount(Exc.WrongName);
  if Len > MAX_STRING_SIZE then
    Exit;
  Best := Len;
  for Name in Exc.Candidates do
  begin
    if Name = Exc.WrongName then
      { A missing attribute is "found". Don't suggest it (see GH-88821). }
      Continue;
    { No more than 1/3 of the involved characters should need changed. }
    Limit := (CharCount(Name) + Len + 3) * MOVE_COST div 6;
    { Don't take matches we've already beaten. }
    if Best - 1 < Limit then
      Limit := Best - 1;
    Distance := LevenshteinDistance(Exc.WrongName, Name, Limit);
    if Distance > Limit then
      Continue;
    if (Result = '') or (Distance < Best) then
    begin
      Result := Name;
      Best := Distance;
    end;
  end;
end;

{ ---- the operator of an expression ---- }

{ the end of the node, in bytes }
function NodeEnd(const Node: TJsonValue): Integer;
begin
  Result := JsonGet(Node, '_endcol').IntValue;
end;

function CaretAnchors(const Segment: string; out LeftEnd, RightStart:
  Integer): Boolean;
var
  Tree, Body, Expr: TJsonValue;
  Chars: TCodePoints;
  OpText: string;
  First, Last, Skip: Integer;
begin
  Result := False;
  LeftEnd := 0;
  RightStart := 0;
  try
    Tree := AstParse(Segment);
  except
    on E: Exception do
      { SyntaxError, or anything else }
      Exit;
  end;
  Body := JsonGet(Tree, 'body');
  if Length(Body.Items) <> 1 then
    Exit;
  if JsonGet(Body.Items[0], '_node').StringValue <> 'Expr' then
    Exit;
  Expr := JsonGet(Body.Items[0], 'value');
  Chars := Decode(Segment);
  case JsonGet(Expr, '_node').StringValue of
    'BinOp':
      begin
        First := CharOffset(Segment, NodeEnd(JsonGet(Expr, 'left')));
        Last := CharOffset(Segment,
          JsonGet(JsonGet(Expr, 'right'), '_col').IntValue);
        OpText := Slice(Segment, First, Last);
        Skip := CharCount(OpText) - CharCount(LStrip(OpText));
        LeftEnd := NodeEnd(JsonGet(Expr, 'left')) + Skip;
        RightStart := LeftEnd + 1;
        OpText := Slice(OpText, Skip + 1, Skip + 2);
        if (OpText <> '') and not IsSpace(Decode(OpText)[0]) then
          Inc(RightStart);
        while (LeftEnd < Length(Chars)) and (IsSpace(Chars[LeftEnd]) or
          (Chars[LeftEnd] = Ord(')')) or (Chars[LeftEnd] = Ord('#'))) do
        begin
          Inc(LeftEnd);
          Inc(RightStart);
        end;
        LeftEnd := CharOffset(Segment, LeftEnd);
        RightStart := CharOffset(Segment, RightStart);
        Result := True;
      end;
    'Subscript':
      begin
        LeftEnd := CharOffset(Segment, NodeEnd(JsonGet(Expr, 'value')));
        RightStart := CharOffset(Segment,
          NodeEnd(JsonGet(Expr, 'slice')) + 1);
        while (LeftEnd < Length(Chars)) and (Chars[LeftEnd] <> Ord('[')) do
          Inc(LeftEnd);
        while (RightStart < Length(Chars)) and
          (Chars[RightStart] <> Ord(']')) do
          Inc(RightStart);
        if RightStart < Length(Chars) then
          Inc(RightStart);
        Result := True;
      end;
  end;
end;

{ ---- TTracebackException ---- }

function DefaultOptions(Limit: Integer): TTracebackOptions;
begin
  Result.Limit := Limit;
  Result.LookupLines := True;
  Result.CaptureLocals := False;
  Result.Compact := False;
  Result.MaxGroupWidth := 15;
  Result.MaxGroupDepth := 10;
end;

constructor TTracebackException.Create(Exc: TExcValue);
begin
  Create(Exc, DefaultOptions);
end;

constructor TTracebackException.Create(Exc: TExcValue;
  const Options: TTracebackOptions);
var
  { handles loops in causes and contexts }
  Seen: TFPList;
begin
  inherited Create;
  Seen := TFPList.Create;
  try
    Fill(Exc, Options, Seen);
    Complete(Exc, Options, Seen);
  finally
    Seen.Free;
  end;
end;

procedure TTracebackException.Fill(Exc: TExcValue;
  const Options: TTracebackOptions; Seen: TFPList);
var
  Hint: string;
begin
  Seen.Add(Exc);
  FMaxGroupWidth := Options.MaxGroupWidth;
  FMaxGroupDepth := Options.MaxGroupDepth;
  FLineNo := NoLine;
  FEndLineNo := NoLine;
  FOffset := NoLine;
  FEndOffset := NoLine;
  if Exc = nil then
  begin
    FTypeName := 'NoneType';
    FStr := 'None';
    Exit;
  end;
  FStack := StackExtract(Exc.Stack, Options.Limit, Options.LookupLines,
    Options.CaptureLocals);
  FTypeName := Exc.TypeName;
  FStr := Exc.Text;
  FNotes := Copy(Exc.Notes);
  FNotesRepr := Exc.NotesRepr;
  FIsSyntaxError := Exc.IsSyntaxError;
  if FIsSyntaxError then
  begin
    { handle SyntaxErrors specially }
    FFileName := Exc.FileName;
    FLineNo := Exc.LineNo;
    FEndLineNo := Exc.EndLineNo;
    FText := Exc.Source;
    FHasText := Exc.HasSource;
    FOffset := Exc.Offset;
    FEndOffset := Exc.EndOffset;
    FMsg := Exc.Msg;
  end
  else if Exc.Suggestion <> skNone then
  begin
    Hint := ComputeSuggestion(Exc);
    if Hint <> '' then
      FStr := FStr + '. Did you mean: ''' + Hint + '''?';
    if (Exc.Suggestion = skName) and Exc.IsModule then
    begin
      if Hint <> '' then
        FStr := FStr + ' Or did'
      else
        FStr := FStr + '. Did';
      FStr := FStr + ' you forget to import ''' + Exc.WrongName + '''';
    end;
  end;
  FSuppressContext := Exc.SuppressContext;
end;

function NewException(Exc: TExcValue; const Options: TTracebackOptions;
  Seen: TFPList): TTracebackException;
begin
  Result := TTracebackException(TTracebackException.NewInstance);
  Result.Fill(Exc, Options, Seen);
end;

{ adds the causes, contexts and groups. A queue avoids recursion. }
procedure TTracebackException.Complete(Exc: TExcValue;
  const Options: TTracebackOptions; Seen: TFPList);
var
  Tes, Excs: TFPList;
  Te: TTracebackException;
  E: TExcValue;
  I: Integer;
begin
  Tes := TFPList.Create;
  Excs := TFPList.Create;
  try
    Tes.Add(Self);
    Excs.Add(Exc);
    while Tes.Count > 0 do
    begin
      Te := TTracebackException(Tes.Last);
      E := TExcValue(Excs.Last);
      Tes.Delete(Tes.Count - 1);
      Excs.Delete(Excs.Count - 1);
      if E = nil then
        Continue;
      if (E.Cause <> nil) and (Seen.IndexOf(E.Cause) < 0) then
        Te.FCause := NewException(E.Cause, Options, Seen);
      if (not Options.Compact or ((Te.FCause = nil) and
        not E.SuppressContext)) and (E.Context <> nil) and
        (Seen.IndexOf(E.Context) < 0) then
        Te.FContext := NewException(E.Context, Options,
          Seen);
      Te.FIsGroup := E.IsGroup;
      if E.IsGroup then
      begin
        SetLength(Te.FExceptions, Length(E.Exceptions));
        for I := 0 to High(E.Exceptions) do
          Te.FExceptions[I] := NewException(
            E.Exceptions[I], Options, Seen);
      end;
      if Te.FCause <> nil then
      begin
        Tes.Add(Te.FCause);
        Excs.Add(E.Cause);
      end;
      if Te.FContext <> nil then
      begin
        Tes.Add(Te.FContext);
        Excs.Add(E.Context);
      end;
      for I := 0 to High(Te.FExceptions) do
      begin
        Tes.Add(Te.FExceptions[I]);
        Excs.Add(E.Exceptions[I]);
      end;
    end;
  finally
    Tes.Free;
    Excs.Free;
  end;
end;

destructor TTracebackException.Destroy;
var
  I: Integer;
begin
  FCause.Free;
  FContext.Free;
  for I := 0 to High(FExceptions) do
    FExceptions[I].Free;
  inherited Destroy;
end;

function TTracebackException.GetException(I: Integer): TTracebackException;
begin
  Result := FExceptions[I];
end;

function TTracebackException.GetCount: Integer;
begin
  Result := Length(FExceptions);
end;

function TTracebackException.SameAs(Other: TTracebackException): Boolean;

  function Same(A, B: TTracebackException): Boolean;
  begin
    Result := ((A = nil) and (B = nil)) or ((A <> nil) and A.SameAs(B));
  end;

var
  I: Integer;
begin
  Result := (Other <> nil) and (FTypeName = Other.FTypeName) and
    (FStr = Other.FStr) and SameTexts(FNotes, Other.FNotes) and
    (FNotesRepr = Other.FNotesRepr) and
    (FSuppressContext = Other.FSuppressContext) and
    (FIsGroup = Other.FIsGroup) and (FMaxGroupWidth = Other.FMaxGroupWidth)
    and (FMaxGroupDepth = Other.FMaxGroupDepth) and
    (FFileName = Other.FFileName) and (FLineNo = Other.FLineNo) and
    (FEndLineNo = Other.FEndLineNo) and (FText = Other.FText) and
    (FOffset = Other.FOffset) and (FEndOffset = Other.FEndOffset) and
    (FMsg = Other.FMsg) and (Length(FStack) = Length(Other.FStack)) and
    (Length(FExceptions) = Length(Other.FExceptions)) and
    Same(FCause, Other.FCause) and Same(FContext, Other.FContext);
  if not Result then
    Exit;
  for I := 0 to High(FStack) do
    Result := Result and SameFrame(FStack[I], Other.FStack[I]);
  for I := 0 to High(FExceptions) do
    Result := Result and Same(FExceptions[I], Other.FExceptions[I]);
end;

procedure AddTextLines(var Res: TStringArray; const Text: string);
var
  P, Start: Integer;
begin
  Start := 1;
  for P := 1 to Length(Text) + 1 do
    if (P > Length(Text)) or (Text[P] = #10) then
    begin
      Append(Res, Copy(Text, Start, P - Start) + #10);
      Start := P + 1;
    end;
end;

procedure TTracebackException.FormatSyntaxError(var Res: TStringArray);
var
  Suffix, Name, Line, Marks: string;
  Chars: TCodePoints;
  I, SpaceCount, LastOffset, First, Last: Integer;
begin
  { show exactly where the problem was found }
  Suffix := '';
  if FLineNo <> NoLine then
  begin
    Name := FFileName;
    if Name = '' then
      Name := '<string>';
    Append(Res, '  File "' + Name + '", line ' + IntToStr(FLineNo) + #10);
  end
  else if FFileName <> '' then
    Suffix := ' (' + FFileName + ')';
  if FHasText then
  begin
    { FText  = "   foo\n"
      Line   =    "foo" }
    Line := FText;
    while (Line <> '') and (Line[Length(Line)] = #10) do
      SetLength(Line, Length(Line) - 1);
    I := 1;
    while (I <= Length(Line)) and (Line[I] in [' ', #10, #12]) do
      Inc(I);
    SpaceCount := I - 1;
    Line := Copy(Line, I, MaxInt);
    Append(Res, '    ' + Line + #10);
    if FOffset <> NoLine then
    begin
      LastOffset := FEndOffset;
      if (LastOffset = NoLine) or (LastOffset = 0) then
        LastOffset := FOffset;
      if (FOffset = LastOffset) or (LastOffset = -1) then
        LastOffset := FOffset + 1;
      { Convert 1-based column offset to 0-based index into stripped text }
      First := FOffset - 1 - SpaceCount;
      Last := LastOffset - 1 - SpaceCount;
      if First >= 0 then
      begin
        { non-space whitespace (likes tabs) must be kept for alignment }
        Marks := '';
        Chars := Decode(Line);
        for I := 0 to First - 1 do
          if I < Length(Chars) then
            if IsSpace(Chars[I]) then
              Marks := Marks + CodePointToUtf8(Chars[I])
            else
              Marks := Marks + ' ';
        Append(Res, '    ' + Marks + Repeated('^', Last - First) + #10);
      end;
    end;
  end;
  Name := FMsg;
  if Name = '' then
    Name := '<no detail available>';
  Append(Res, FTypeName + ': ' + Name + Suffix + #10);
end;

function TTracebackException.FormatExceptionOnly: TStringArray;
var
  Note: string;
begin
  Result := nil;
  if FIsSyntaxError then
    FormatSyntaxError(Result)
  else if FStr = '' then
    Append(Result, FTypeName + #10)
  else
    Append(Result, FTypeName + ': ' + FStr + #10);
  for Note in FNotes do
    AddTextLines(Result, Note);
  if FNotesRepr <> '' then
    Append(Result, FNotesRepr + #10);
end;

function EveryLine(const Line: string): Boolean;
begin
  Result := Length(Line) >= 0;
end;

type
  { _ExceptionPrintContext }
  TPrintContext = class
    Lines: TStringArray;
    Depth: Integer;
    NeedClose: Boolean;
    function Indentation: string;
    procedure Emit(const Text: string; Margin: Char = '|');
    procedure EmitAll(const Texts: TStringArray);
    procedure Add(Te: TTracebackException; Chain: Boolean);
    procedure AddGroup(Te: TTracebackException; Chain: Boolean);
  end;

function TPrintContext.Indentation: string;
begin
  Result := StringOfChar(' ', 2 * Depth);
end;

procedure TPrintContext.Emit(const Text: string; Margin: Char);
var
  Prefix: string;
begin
  Prefix := Indentation;
  if Depth > 0 then
    Prefix := Prefix + Margin + ' ';
  Append(Lines, IndentIf(Text, Prefix, @EveryLine));
end;

procedure TPrintContext.EmitAll(const Texts: TStringArray);
var
  I: Integer;
begin
  for I := 0 to High(Texts) do
    Emit(Texts[I]);
end;

procedure TPrintContext.Add(Te: TTracebackException; Chain: Boolean);
var
  List: array of TTracebackException;
  Messages: TStringArray;
  Exc: TTracebackException;
  I: Integer;
begin
  List := nil;
  Messages := nil;
  Exc := Te;
  while Exc <> nil do
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := Exc;
    if not Chain then
    begin
      Append(Messages, '');
      Break;
    end;
    if Exc.FCause <> nil then
    begin
      Append(Messages, CAUSE_MESSAGE);
      Exc := Exc.FCause;
    end
    else if (Exc.FContext <> nil) and not Exc.FSuppressContext then
    begin
      Append(Messages, CONTEXT_MESSAGE);
      Exc := Exc.FContext;
    end
    else
    begin
      Append(Messages, '');
      Exc := nil;
    end;
  end;
  for I := High(List) downto 0 do
  begin
    Exc := List[I];
    if Messages[I] <> '' then
      Emit(Messages[I]);
    if not Exc.FIsGroup then
    begin
      if Exc.FStack <> nil then
      begin
        Emit('Traceback (most recent call last):'#10);
        EmitAll(FormatList(Exc.FStack));
      end;
      EmitAll(Exc.FormatExceptionOnly);
    end
    else if Depth > Te.FMaxGroupDepth then
      { exception group, but depth exceeds limit }
      Emit('... (max_group_depth is ' + IntToStr(Te.FMaxGroupDepth) +
        ')'#10)
    else
      AddGroup(Exc, Chain);
  end;
end;

procedure TPrintContext.AddGroup(Te: TTracebackException; Chain: Boolean);
var
  IsTopLevel, IsLast, Truncated: Boolean;
  I, N, Count: Integer;
  Text: string;
begin
  IsTopLevel := Depth = 0;
  if IsTopLevel then
    Inc(Depth);
  if Te.FStack <> nil then
  begin
    Text := 'Exception Group Traceback (most recent call last):'#10;
    if IsTopLevel then
      Emit(Text, '+')
    else
      Emit(Text);
    EmitAll(FormatList(Te.FStack));
  end;
  EmitAll(Te.FormatExceptionOnly);
  Count := Length(Te.FExceptions);
  N := Count;
  if Count > Te.FMaxGroupWidth then
    N := Te.FMaxGroupWidth + 1;
  NeedClose := False;
  for I := 0 to N - 1 do
  begin
    IsLast := I = N - 1;
    if IsLast then
      { The closing frame may be added by a recursive call }
      NeedClose := True;
    Truncated := I >= Te.FMaxGroupWidth;
    Text := Indentation;
    if I = 0 then
      Text := Text + '+-'
    else
      Text := Text + '  ';
    Text := Text + '+---------------- ';
    if Truncated then
      Text := Text + '...'
    else
      Text := Text + IntToStr(I + 1);
    Append(Lines, Text + ' ----------------'#10);
    Inc(Depth);
    if not Truncated then
      Add(Te.FExceptions[I], Chain)
    else
    begin
      Text := 'and ' + IntToStr(Count - Te.FMaxGroupWidth) +
        ' more exception';
      if Count - Te.FMaxGroupWidth > 1 then
        Text := Text + 's';
      Emit(Text + #10);
    end;
    if IsLast and NeedClose then
    begin
      Append(Lines, Indentation +
        '+------------------------------------'#10);
      NeedClose := False;
    end;
    Dec(Depth);
  end;
  if IsTopLevel then
    Depth := 0;
end;

function TTracebackException.Format(Chain: Boolean): TStringArray;
var
  Ctx: TPrintContext;
begin
  Ctx := TPrintContext.Create;
  try
    Ctx.Add(Self, Chain);
    Result := Ctx.Lines;
  finally
    Ctx.Free;
  end;
end;

procedure TTracebackException.Print(Dest: TTextIOBase; Chain: Boolean);
begin
  Output(Format(Chain), Dest);
end;

{ ---- functions ---- }

function FormatException(Exc: TExcValue; Limit: Integer; Chain: Boolean):
  TStringArray;
var
  Te: TTracebackException;
  Options: TTracebackOptions;
begin
  Options := DefaultOptions(Limit);
  Options.Compact := True;
  Te := TTracebackException.Create(Exc, Options);
  try
    Result := Te.Format(Chain);
  finally
    Te.Free;
  end;
end;

function FormatException(E: Exception; Limit: Integer; Chain: Boolean):
  TStringArray;
var
  Exc: TExcValue;
begin
  Exc := nil;
  if E <> nil then
    Exc := ExcValueOf(E);
  try
    Result := FormatException(Exc, Limit, Chain);
  finally
    Exc.Free;
  end;
end;

procedure PrintException(Exc: TExcValue; Limit: Integer; Dest: TTextIOBase;
  Chain: Boolean);
begin
  Output(FormatException(Exc, Limit, Chain), Dest);
end;

procedure PrintException(E: Exception; Limit: Integer; Dest: TTextIOBase;
  Chain: Boolean);
begin
  Output(FormatException(E, Limit, Chain), Dest);
end;

function FormatExceptionOnly(Exc: TExcValue): TStringArray;
var
  Te: TTracebackException;
  Options: TTracebackOptions;
  Stack: TStackSummary;
begin
  Options := DefaultOptions;
  Options.Compact := True;
  { without the traceback, there is no suggestion for a NameError }
  Stack := nil;
  if Exc <> nil then
  begin
    Stack := Exc.Stack;
    Exc.Stack := nil;
  end;
  try
    Te := TTracebackException.Create(Exc, Options);
  finally
    if Exc <> nil then
      Exc.Stack := Stack;
  end;
  try
    Result := Te.FormatExceptionOnly;
  finally
    Te.Free;
  end;
end;

function FormatExceptionOnly(E: Exception): TStringArray;
var
  Exc: TExcValue;
begin
  Exc := ExcValueOf(E);
  try
    Result := FormatExceptionOnly(Exc);
  finally
    Exc.Free;
  end;
end;

function FormatCurrent(Limit: Integer; Chain: Boolean): TStringArray;
var
  Exc: TExcValue;
begin
  Exc := CurrentExcValue;
  try
    Result := FormatException(Exc, Limit, Chain);
  finally
    Exc.Free;
  end;
end;

function FormatExc(Limit: Integer; Chain: Boolean): string;
var
  S: string;
begin
  Result := '';
  for S in FormatCurrent(Limit, Chain) do
    Result := Result + S;
end;

procedure PrintExc(Limit: Integer; Dest: TTextIOBase; Chain: Boolean);
begin
  Output(FormatCurrent(Limit, Chain), Dest);
end;

procedure PrintLast(Limit: Integer; Dest: TTextIOBase; Chain: Boolean);
begin
  if LastExc = nil then
    raise EPyValueError.Create('no last exception');
  PrintException(LastExc, Limit, Dest, Chain);
end;

initialization
  InitCriticalSection(InfoLock);
  if RaiseMaxFrameCount < 1000 then
    RaiseMaxFrameCount := 1000;
  {$IFDEF CPUAARCH64}
  OldRaiseProc := RaiseProc;
  RaiseProc := @AddMissingFrame;
  {$ENDIF}

finalization
  DoneCriticalSection(InfoLock);
end.
