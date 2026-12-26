unit Cmd;

{ Cmd - Pascal port of Python's cmd module (subset).

  Ported from CPython 3.12 Lib/cmd.py: the Cmd command
  loop (cmdloop/precmd/postcmd/preloop/postloop hooks),
  parseline ('?' -> help, '!' -> shell when registered),
  onecmd/emptyline/default dispatch, help generation
  (do_help with documented/undocumented/misc topics and
  columnize layout), and completion helpers
  (completenames/complete/completedefault). parseline uses
  str.strip() (Unicode whitespace), columnize and the help
  ruler count codepoints, and a last input line without a
  newline is read as a line, as readline() does. Checked
  against 2300 goldens recorded from CPython 3.12.13
  (src/cmd_goldens.py).

  Documented gaps and adaptations:
  - Commands are registered explicitly with
    RegisterCommand(name, handler, doc) instead of
    subclass do_<name> methods discovered via getattr;
    help topics via RegisterHelpTopic and per-command
    completers via RegisterCompleter replace the
    help_<name>/complete_<name> method conventions.
  - Input/output are injected TStreams (default: raw
    fd 0/1 wrappers, never closed by the loop). The
    rawinput/readline interactive path is not ported:
    the prompt is always written to the output stream
    and lines are read from the input stream.
  - EOF is processed as the command 'EOF' exactly as
    in CPython (whose base Cmd defines no do_EOF, so an
    unhandled EOF prints '*** Unknown syntax: EOF' and
    repeats, mirroring CPython); register
    @Cmd.DoEOF to end the loop on EOF. The loop always
    writes the prompt before reading, so EOF output is
    a trailing prompt with no newline (CPython's
    input() variant prints a newline on EOFError; the
    stream variant does not).
  - Columnize is public with displaywidth defaulting to 80
    as in CPython; help listings use 79 as CPython's
    print_topics does. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes;

type
  ECmdError = class(Exception);

  TCmd = class;

  TStringArrayT = array of string;

  TCmdHandler = function(
    const Arg: string): Boolean of object;
  TCmdCompleter = function(Cmd: TCmd;
    const Text, Line: string;
    BegIdx, EndIdx: Integer): TStringArrayT of object;

  TCmdEntry = record
    Name: string;
    Handler: TCmdHandler;
    Doc: string;
  end;
  TTopicEntry = record
    Name: string;
    Text: string;
  end;
  TCompleterEntry = record
    Name: string;
    Func: TCmdCompleter;
  end;

  TCmd = class
  private
    FPrompt: string;
    FIntro: string;
    FInput: TStream;
    FOutput: TStream;
    FOwnInput: Boolean;
    FOwnOutput: Boolean;
    FCmdQueue: TStringArrayT;
    FLastCmd: string;
    FCommands: array of TCmdEntry;
    FTopics: array of TTopicEntry;
    FCompleters: array of TCompleterEntry;
    FDefaultInputStream: TStream;
    FDefaultOutputStream: TStream;
    function FindCommand(const Name: string;
      out Idx: Integer): Boolean;
    function FindTopic(const Name: string;
      out Idx: Integer): Boolean;
    function FindCompleter(const Name: string;
      out Idx: Integer): Boolean;
    function IsIdentChar(C: Char): Boolean;
    function ReadLoopLine(out Line: string): Boolean;
    procedure WriteToOutput(const S: string);
    procedure PrintTopics(const Header: string;
      const Cmds: TStringArrayT);
    function DoHelp(const Arg: string): Boolean;
  public
    Ruler: string;
    DocLeader: string;
    DocHeader: string;
    MiscHeader: string;
    UndocHeader: string;
    NoHelp: string;
    IdentChars: string;
    constructor Create(InputStream: TStream = nil;
      OutputStream: TStream = nil);
    destructor Destroy; override;
    procedure RegisterCommand(const Name: string;
      Handler: TCmdHandler; const Doc: string = '');
    procedure RegisterHelpTopic(const Name,
      Text: string);
    procedure RegisterCompleter(const Name: string;
      Func: TCmdCompleter);
    procedure QueueCommand(const Line: string);
    function PreCmd(const Line: string): string; virtual;
    function PostCmd(Stop: Boolean;
      const Line: string): Boolean; virtual;
    procedure PreLoop; virtual;
    procedure PostLoop; virtual;
    function ParseLine(const Line: string;
      out CmdName, Arg, Rest: string): Boolean;
    function OneCmd(const Line: string): Boolean;
    function EmptyLine: Boolean; virtual;
    function DefaultCmd(const Line: string): Boolean; virtual;
    function CompleteNames(const Text: string): TStringArrayT;
    function CompleteDefault(const Text, Line: string;
      BegIdx, EndIdx: Integer): TStringArrayT; virtual;
    function Complete(const Text, Line: string;
      BegIdx, EndIdx: Integer): TStringArrayT;
    function GetNames: TStringArrayT;
    { columnize(list, displaywidth=80): widths count codepoints }
    procedure Columnize(const List: TStringArrayT;
      DisplayWidth: Integer = 80);
    procedure CmdLoop(const IntroText: string = '');
    function DoEOF(const Arg: string): Boolean;
    property Prompt: string read FPrompt write FPrompt;
    property Intro: string read FIntro write FIntro;
    property LastCmd: string read FLastCmd;
    property StdIn: TStream read FInput;
    property StdOut: TStream read FOutput;
  end;

implementation

{$IFDEF UNIX}
uses
  BaseUnix;
{$ENDIF}

type
  { a stream over an open file number, for standard input and output }
  TFdStream = class(TStream)
  private
    FFd: Integer;
  public
    constructor CreateFd(AFd: Integer);
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function GetSize: Int64; override;
  end;

{$IFNDEF UNIX}
{ Map POSIX standard descriptors onto the Windows console handles. }
function FdToHandle(Fd: Integer): THandle;
begin
  case Fd of
    0: Result := StdInputHandle;
    1: Result := StdOutputHandle;
    2: Result := StdErrorHandle;
  else
    Result := THandle(Fd);
  end;
end;
{$ENDIF}

constructor TFdStream.CreateFd(AFd: Integer);
begin
  inherited Create;
  FFd := AFd;
end;

function TFdStream.Read(var Buffer; Count: LongInt): LongInt;
begin
{$IFDEF UNIX}
  Result := FpRead(FFd, Buffer, NativeUInt(Count));
{$ELSE}
  Result := FileRead(FdToHandle(FFd), Buffer, Count);
{$ENDIF}
end;

function TFdStream.Write(const Buffer; Count: LongInt): LongInt;
begin
{$IFDEF UNIX}
  Result := FpWrite(FFd, Buffer, NativeUInt(Count));
{$ELSE}
  Result := FileWrite(FdToHandle(FFd), Buffer, Count);
{$ENDIF}
end;

function TFdStream.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
begin
  { a terminal or a pipe has no position and no size }
  Result := 0;
end;

function TFdStream.GetSize: Int64;
begin
  Result := 0;
end;

constructor TCmd.Create(InputStream: TStream;
  OutputStream: TStream);
begin
  inherited Create;
  FPrompt := '(Cmd) ';
  FIntro := '';
  FDefaultInputStream := nil;
  FDefaultOutputStream := nil;
  { without streams from the caller take standard input and output }
  if InputStream = nil then
  begin
    FDefaultInputStream := TFdStream.CreateFd(0);
    FInput := FDefaultInputStream;
    FOwnInput := True;
  end
  else
    FInput := InputStream;
  if OutputStream = nil then
  begin
    FDefaultOutputStream := TFdStream.CreateFd(1);
    FOutput := FDefaultOutputStream;
    FOwnOutput := True;
  end
  else
    FOutput := OutputStream;
  FCmdQueue := nil;
  FLastCmd := '';
  FCommands := nil;
  FTopics := nil;
  FCompleters := nil;
  Ruler := '=';
  { the texts of the help command; a program can change them }
  DocLeader := '';
  DocHeader := 'Documented commands (type help <topic>):';
  MiscHeader := 'Miscellaneous help topics:';
  UndocHeader := 'Undocumented commands:';
  NoHelp := '*** No help on %s';
  IdentChars :=
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_';
  { help is always there }
  RegisterCommand('help', @DoHelp,
    'List available commands with "help" or detailed help with "help cmd".');
end;

destructor TCmd.Destroy;
begin
  { only the streams that were made here }
  FDefaultInputStream.Free;
  FDefaultOutputStream.Free;
  inherited Destroy;
end;

procedure TCmd.RegisterCommand(const Name: string;
  Handler: TCmdHandler; const Doc: string);
var
  Idx: Integer;
begin
  { the same name again replaces the command }
  if FindCommand(Name, Idx) then
  begin
    FCommands[Idx].Handler := Handler;
    FCommands[Idx].Doc := Doc;
    Exit;
  end;
  SetLength(FCommands, Length(FCommands) + 1);
  FCommands[High(FCommands)].Name := Name;
  FCommands[High(FCommands)].Handler := Handler;
  FCommands[High(FCommands)].Doc := Doc;
end;

procedure TCmd.RegisterHelpTopic(const Name,
  Text: string);
var
  I: Integer;
begin
  for I := 0 to High(FTopics) do
    if FTopics[I].Name = Name then
    begin
      FTopics[I].Text := Text;
      Exit;
    end;
  SetLength(FTopics, Length(FTopics) + 1);
  FTopics[High(FTopics)].Name := Name;
  FTopics[High(FTopics)].Text := Text;
end;

procedure TCmd.RegisterCompleter(const Name: string;
  Func: TCmdCompleter);
var
  I: Integer;
begin
  { a completer belongs to the command with the same name }
  for I := 0 to High(FCompleters) do
    if FCompleters[I].Name = Name then
    begin
      FCompleters[I].Func := Func;
      Exit;
    end;
  SetLength(FCompleters, Length(FCompleters) + 1);
  FCompleters[High(FCompleters)].Name := Name;
  FCompleters[High(FCompleters)].Func := Func;
end;

function TCmd.FindCommand(const Name: string;
  out Idx: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  Idx := -1;
  for I := 0 to High(FCommands) do
    if FCommands[I].Name = Name then
    begin
      Idx := I;
      Exit(True);
    end;
end;

function TCmd.FindTopic(const Name: string;
  out Idx: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  Idx := -1;
  for I := 0 to High(FTopics) do
    if FTopics[I].Name = Name then
    begin
      Idx := I;
      Exit(True);
    end;
end;

function TCmd.FindCompleter(const Name: string;
  out Idx: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  Idx := -1;
  for I := 0 to High(FCompleters) do
    if FCompleters[I].Name = Name then
    begin
      Idx := I;
      Exit(True);
    end;
end;

function TCmd.IsIdentChar(C: Char): Boolean;
begin
  Result := Pos(C, IdentChars) > 0;
end;

function Utf8Len(B: Byte): Integer;
begin
  { the first byte tells how many bytes the character has }
  if B < $80 then
    Result := 1
  else if (B >= $C0) and (B <= $DF) then
    Result := 2
  else if (B >= $E0) and (B <= $EF) then
    Result := 3
  else if (B >= $F0) and (B <= $F7) then
    Result := 4
  else
    { a byte that cannot start a character stands for itself }
    Result := 1;
end;

function CpDecode(const S: string; I: Integer; out L: Integer): Cardinal;
var
  K: Integer;
begin
  L := Utf8Len(Byte(S[I]));
  { the text ends within the character }
  if I + L - 1 > Length(S) then
    L := Length(S) - I + 1;
  if L = 1 then
    Exit(Byte(S[I]));
  { the bits of the first byte without its length mark }
  Result := Byte(S[I]) and ($FF shr (L + 1));
  for K := 1 to L - 1 do
    Result := (Result shl 6) or (Byte(S[I + K]) and $3F);
end;

{ len() of a UTF-8 string: codepoints }
function CpLength(const S: string): Integer;
var
  I, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    CpDecode(S, I, L);
    Inc(I, L);
    Inc(Result);
  end;
end;

{ str.isspace() }
function IsPySpaceCp(C: Cardinal): Boolean;
begin
  case C of
    { all characters that Python counts as white space }
    $09..$0D, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029,
    $202F, $205F, $3000: Result := True;
  else
    Result := False;
  end;
end;

{ str.strip(): Unicode whitespace at both ends }
function TrimWs(const S: string): string;
var
  A, B, L, P: Integer;
begin
  A := 1;
  while (A <= Length(S)) and IsPySpaceCp(CpDecode(S, A, L)) do
    Inc(A, L);
  B := A - 1;  { last byte of the last non-space codepoint }
  P := A;
  while P <= Length(S) do
  begin
    if not IsPySpaceCp(CpDecode(S, P, L)) then
      B := P + L - 1;
    Inc(P, L);
  end;
  if B < A then
    Exit('');
  Result := Copy(S, A, B - A + 1);
end;

function TCmd.ParseLine(const Line: string;
  out CmdName, Arg, Rest: string): Boolean;
var
  L: string;
  I: Integer;
begin
  L := TrimWs(Line);
  Rest := L;
  CmdName := '';
  Arg := '';
  Result := False;
  if L = '' then
    Exit;
  { ? is short for help }
  if L[1] = '?' then
    L := 'help ' + Copy(L, 2, Length(L) - 1)
  { ! is short for shell, if the program has such a command }
  else if L[1] = '!' then
  begin
    if FindCommand('shell', I) then
      L := 'shell ' + Copy(L, 2, Length(L) - 1)
    else
    begin
      { without it the whole line is unknown }
      Rest := L;
      Exit(False);
    end;
  end;
  { the name goes as far as letters, digits and underscores }
  I := 1;
  while (I <= Length(L)) and IsIdentChar(L[I]) do
    Inc(I);
  CmdName := Copy(L, 1, I - 1);
  Arg := TrimWs(Copy(L, I, Length(L) - I + 1));
  Rest := L;
  Result := True;
end;

function TCmd.PreCmd(const Line: string): string;
begin
  Result := Line;
end;

function TCmd.PostCmd(Stop: Boolean;
  const Line: string): Boolean;
begin
  Result := Stop;
end;

procedure TCmd.PreLoop;
begin
end;

procedure TCmd.PostLoop;
begin
end;

function TCmd.EmptyLine: Boolean;
begin
  if FLastCmd <> '' then
    { an empty line repeats the last command; override this to do nothing }
    Exit(OneCmd(FLastCmd));
  Result := False;
end;

function TCmd.DefaultCmd(const Line: string): Boolean;
begin
  WriteToOutput(Format(
    '*** Unknown syntax: %s' + #10, [Line]));
  Result := False;
end;

function TCmd.OneCmd(const Line: string): Boolean;
var
  CmdName, Arg, Rest: string;
  Ok: Boolean;
  Idx: Integer;
begin
  Ok := ParseLine(Line, CmdName, Arg, Rest);
  if Rest = '' then
    Exit(EmptyLine);
  if not Ok then
    Exit(DefaultCmd(Rest));
  { the end of the input must not be repeated }
  if Rest = 'EOF' then
    FLastCmd := ''
  else
    FLastCmd := Rest;
  { the line does not start with a name }
  if CmdName = '' then
    Exit(DefaultCmd(Rest));
  if FindCommand(CmdName, Idx) then
    Exit(FCommands[Idx].Handler(Arg));
  Result := DefaultCmd(Rest);
end;

procedure TCmd.QueueCommand(const Line: string);
begin
  { commands in the queue run before any input is read }
  SetLength(FCmdQueue, Length(FCmdQueue) + 1);
  FCmdQueue[High(FCmdQueue)] := Line;
end;

procedure TCmd.WriteToOutput(const S: string);
begin
  if Length(S) > 0 then
    FOutput.Write(S[1], Length(S));
end;

function TCmd.ReadLoopLine(out Line: string): Boolean;
var
  Bytes: array[0..8191] of Byte;
  N, I: Integer;
  B: Byte;
begin
  Line := '';
  Result := False;
  I := 0;
  while True do
  begin
    { one byte at a time, so that nothing after the line end is taken }
    N := FInput.Read(B, 1);
    { -1 is a read error, such as a closed standard input; it ends the
      input as well, or the loop would never stop }
    if N <= 0 then
    begin
      { readline() returns a last line without its newline; only a
        read at end of input with nothing gathered is EOF }
      if (I = 0) and (Line = '') then
        Exit;
      Break;
    end;
    Bytes[I] := B;
    Inc(I);
    if B = 10 then
      Break;
    { a very long line: move this part over and go on }
    if I >= Length(Bytes) then
    begin
      SetLength(Line, Length(Line) + I);
      Move(Bytes[0], Line[Length(Line) - I + 1], I);
      I := 0;
    end;
  end;
  if I > 0 then
  begin
    SetLength(Line, Length(Line) + I);
    Move(Bytes[0], Line[Length(Line) - I + 1], I);
  end;
  { the line end does not belong to the command }
  while (Length(Line) > 0) and
    ((Line[Length(Line)] = #10) or
     (Line[Length(Line)] = #13)) do
    SetLength(Line, Length(Line) - 1);
  Result := True;
end;

procedure TCmd.CmdLoop(const IntroText: string);
var
  Stop: Boolean;
  Line: string;
begin
  PreLoop;
  if IntroText <> '' then
    FIntro := IntroText;
  if FIntro <> '' then
    WriteToOutput(FIntro + #10);
  Stop := False;
  while not Stop do
  begin
    { the queue comes first }
    if Length(FCmdQueue) > 0 then
    begin
      Line := FCmdQueue[0];
      FCmdQueue := System.Copy(FCmdQueue, 1,
        Length(FCmdQueue) - 1);
    end
    else
    begin
      WriteToOutput(FPrompt);
      if not ReadLoopLine(Line) then
        { the end of the input runs the command EOF }
        Line := 'EOF';
    end;
    { a program can change the line before, and the answer after the command }
    Line := PreCmd(Line);
    Stop := OneCmd(Line);
    Stop := PostCmd(Stop, Line);
  end;
  PostLoop;
end;

function TCmd.DoEOF(const Arg: string): Boolean;
begin
  { True ends the loop }
  Result := True;
end;

procedure TCmd.Columnize(const List: TStringArrayT;
  DisplayWidth: Integer);
var
  Size, NRows, NCols, TotWidth, ColWidth: Integer;
  ColWidths: array of Integer;
  Texts: TStringArrayT;
  I, K, Row, Col, Idx2, TryRows: Integer;
  Line: string;
begin
  Size := Length(List);
  if Size = 0 then
  begin
    WriteToOutput('<empty>' + #10);
    Exit;
  end;
  if Size = 1 then
  begin
    WriteToOutput(List[0] + #10);
    Exit;
  end;
  ColWidths := nil;
  NRows := Size;
  NCols := 1;
  { try with one row, then two, until everything fits into the width }
  for TryRows := 1 to Size - 1 do
  begin
    NRows := TryRows;
    { round up }
    NCols := (Size + NRows - 1) div NRows;
    SetLength(ColWidths, NCols);
    { no two spaces after the last column }
    TotWidth := -2;
    for Col := 0 to NCols - 1 do
    begin
      ColWidth := 0;
      for Row := 0 to NRows - 1 do
      begin
        { the names run down the columns }
        Idx2 := Row + NRows * Col;
        if Idx2 >= Size then
          Break;
        if CpLength(List[Idx2]) > ColWidth then
          ColWidth := CpLength(List[Idx2]);
      end;
      ColWidths[Col] := ColWidth;
      Inc(TotWidth, ColWidth + 2);
      { too wide already }
      if TotWidth > DisplayWidth then
        Break;
    end;
    if TotWidth <= DisplayWidth then
      Break;
    { nothing fits: one name for each row }
    if NRows = Size - 1 then
    begin
      NRows := Size;
      NCols := 1;
      SetLength(ColWidths, 1);
      ColWidths[0] := 0;
    end;
  end;
  for Row := 0 to NRows - 1 do
  begin
    SetLength(Texts, 0);
    for Col := 0 to NCols - 1 do
    begin
      Idx2 := Row + NRows * Col;
      if Idx2 >= Size then
        { the last column may be shorter }
        SetLength(Texts, Length(Texts) + 1)
      else
      begin
        SetLength(Texts, Length(Texts) + 1);
        Texts[High(Texts)] := List[Idx2];
      end;
    end;
    { nothing to write at the end of the row }
    while (Length(Texts) > 0) and
      (Texts[High(Texts)] = '') do
      SetLength(Texts, Length(Texts) - 1);
    for K := 0 to High(Texts) do
    begin
      { str.ljust counts codepoints }
      if CpLength(Texts[K]) < ColWidths[K] then
        Texts[K] := Texts[K] + StringOfChar(' ',
          ColWidths[K] - CpLength(Texts[K]));
    end;
    Line := '';
    for K := 0 to High(Texts) do
    begin
      if K > 0 then
        Line := Line + '  ';
      Line := Line + Texts[K];
    end;
    WriteToOutput(Line + #10);
  end;
end;

procedure TCmd.PrintTopics(const Header: string;
  const Cmds: TStringArrayT);
var
  I: Integer;
begin
  if Length(Cmds) = 0 then
    Exit;
  WriteToOutput(Header + #10);
  if Ruler <> '' then
  { as long as the header }
  begin
    for I := 1 to CpLength(Header) do
      WriteToOutput(Ruler);
    WriteToOutput(#10);
  end;
  Columnize(Cmds, 79);
  WriteToOutput(#10);
end;

procedure SortStrings(var A: TStringArrayT);
var
  I, J: Integer;
  Tmp: string;
begin
  { insertion sort; the lists are short }
  for I := 1 to High(A) do
  begin
    Tmp := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > Tmp) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := Tmp;
  end;
end;

function TCmd.DoHelp(const Arg: string): Boolean;
var
  Idx: Integer;
  DocCmds, UndocCmds, Topics: TStringArrayT;
  Names: TStringArrayT;
  I, J: Integer;
  CmdName, PrevName: string;
  InTopics: Boolean;
begin
  Result := False;
  if Arg <> '' then
  begin
    { a help text of its own comes before the one of the command }
    if FindTopic(Arg, Idx) then
    begin
      WriteToOutput(FTopics[Idx].Text);
      Exit;
    end;
    if FindCommand(Arg, Idx) then
    begin
      if FCommands[Idx].Doc <> '' then
      begin
        WriteToOutput(FCommands[Idx].Doc + #10);
        Exit;
      end;
    end;
    WriteToOutput(Format(NoHelp + #10, [Arg]));
    Exit;
  end;
  { without a name: list everything }
  Names := GetNames;
  SortStrings(Names);
  DocCmds := nil;
  UndocCmds := nil;
  Topics := nil;
  PrevName := '';
  for I := 0 to High(Names) do
  begin
    CmdName := Names[I];
    { the same name twice }
    if CmdName = PrevName then
      Continue;
    PrevName := CmdName;
    InTopics := FindTopic(CmdName, Idx);
    if InTopics then
    { documented is what has a topic or a text }
    begin
      SetLength(DocCmds, Length(DocCmds) + 1);
      DocCmds[High(DocCmds)] := CmdName;
    end
    else if FindCommand(CmdName, Idx) and
      (FCommands[Idx].Doc <> '') then
    begin
      SetLength(DocCmds, Length(DocCmds) + 1);
      DocCmds[High(DocCmds)] := CmdName;
    end
    else
    begin
      SetLength(UndocCmds, Length(UndocCmds) + 1);
      UndocCmds[High(UndocCmds)] := CmdName;
    end;
  end;
  { topics that belong to no command }
  for I := 0 to High(FTopics) do
  begin
    J := 0;
    while (J <= High(DocCmds)) and
      (DocCmds[J] <> FTopics[I].Name) do
      Inc(J);
    if J > High(DocCmds) then
    begin
      SetLength(Topics, Length(Topics) + 1);
      Topics[High(Topics)] := FTopics[I].Name;
    end;
  end;
  SortStrings(Topics);
  WriteToOutput(DocLeader + #10);
  PrintTopics(DocHeader, DocCmds);
  PrintTopics(MiscHeader, Topics);
  PrintTopics(UndocHeader, UndocCmds);
end;

function TCmd.GetNames: TStringArrayT;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FCommands) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := FCommands[I].Name;
  end;
end;

function TCmd.CompleteNames(
  const Text: string): TStringArrayT;
var
  Names: TStringArrayT;
  I: Integer;
begin
  Names := GetNames;
  { all commands that start with the text }
  SortStrings(Names);
  Result := nil;
  for I := 0 to High(Names) do
    if Copy(Names[I], 1, Length(Text)) = Text then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Names[I];
    end;
end;

function TCmd.CompleteDefault(const Text, Line: string;
  BegIdx, EndIdx: Integer): TStringArrayT;
begin
  Result := nil;
end;

function TCmd.Complete(const Text, Line: string;
  BegIdx, EndIdx: Integer): TStringArrayT;
var
  Stripped: string;
  CmdName, Arg, Rest: string;
  Idx: Integer;
begin
  Stripped := TrimWs(Line);
  { not at the start of the line: the command decides about its arguments }
  if BegIdx > 0 then
  begin
    if not ParseLine(Stripped, CmdName, Arg, Rest) or
      (CmdName = '') then
      Exit(CompleteDefault(Text, Line, BegIdx, EndIdx));
    if FindCompleter(CmdName, Idx) then
      Exit(FCompleters[Idx].Func(Self, Text, Line,
        BegIdx, EndIdx));
    Exit(CompleteDefault(Text, Line, BegIdx, EndIdx));
  end;
  Result := CompleteNames(Text);
end;

end.
