unit Dis;

{ Dis - Free Pascal port of Python's dis module: shows the bytecode of Python
  programs and code objects.

  Translated from CPython Lib/dis.py (v3.12.13), per the Python_to_Pascal
  doctrine. See NOTICE.md for attribution and the change summary (PSF-2.0;
  full license text in LICENSE-PSF.txt).

  The code objects are those of the unit PyCodes: PyCompiler.CompileCode makes
  them from a source, and Marshal.LoadsCode reads them from a .pyc file.

  Adaptations:
  - dis() is Disassemble, for a code object, a source or raw bytecode. File_
    is where the text goes; nil is Sys.SysStdout. Classes, functions and
    generators of Python have no Pascal type, so their code object is the
    argument.
  - There are no tracebacks of Python code: distb() and
    Bytecode.from_traceback are Disassemble and TBytecode with the code object
    of the frame and its LastI.
  - There is no specializing interpreter, so the option adaptive has nothing
    to show and is not here. Raw bytecode may have specialized instructions.
  - None is NO_LINE for a line, and HasArg False for an argument. argval is a
    TPyConst; where it is dis.UNKNOWN, or None for an instruction without an
    argument, it is pcNone and ArgKnown is False. The str, repr or ascii in
    the argval of FORMAT_VALUE is a text.
  - The constants in an instruction belong to the code object. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$modeswitch advancedrecords}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, Opcode, PyCodes;

const
  { None as the number of a line }
  NO_LINE = Low(Integer);
  { depth=None }
  NO_DEPTH = -1;

type
  { dis.Instruction }
  TInstruction = record
    { human readable name for operation }
    OpName: string;
    { numeric code for operation }
    Op: Integer;
    { numeric argument to operation, if any }
    HasArg: Boolean;
    Arg: Int64;
    { resolved arg value (if known), otherwise same as arg }
    ArgKnown: Boolean;
    ArgVal: TPyConst;
    { human readable description of operation argument }
    ArgRepr: string;
    { start index of operation within bytecode sequence }
    Offset: Integer;
    { line started by this opcode (if any), otherwise NO_LINE }
    StartsLine: Integer;
    { True if other code jumps to here }
    IsJumpTarget: Boolean;
    { the source code covered by this instruction; -1 is None }
    Positions: TCodePosition;
    { Format instruction details for inclusion in disassembly output.
      LinenoWidth sets the width of the line number field (0 omits it),
      MarkAsCurrent inserts a '-->' marker arrow as part of the line, and
      OffsetWidth sets the width of the instruction offset field }
    function Text(LinenoWidth: Integer = 3; MarkAsCurrent: Boolean = False;
      OffsetWidth: Integer = 4): string;
  end;
  TInstructions = array of TInstruction;

  { _ExceptionTableEntry }
  TExceptionEntry = record
    Start, End_, Target, Depth: Integer;
    LastI: Boolean;
  end;
  TExceptionEntries = array of TExceptionEntry;

  { an item of findlinestarts() }
  TLineStart = record
    Offset, Line: Integer;
  end;
  TLineStarts = array of TLineStart;

  { an item of _unpack_opargs() }
  TOpArg = record
    Offset, Op: Integer;
    HasArg: Boolean;
    Arg: Int64;
  end;
  TOpArgs = array of TOpArg;

  { an item of _find_imports(): FromList is None or a tuple }
  TImportFound = record
    Name: string;
    Level, FromList: TPyConst;
  end;
  TImportsFound = array of TImportFound;

  { dis.Bytecode: the bytecode operations of a piece of code }
  TBytecode = class
  private
    FOwned: TPyCode;
    FSource: string;
    FLineOffset: Integer;
  public
    CodeObj: TPyCode;
    FirstLine: Integer;
    { the instruction that is marked as the current one, or -1 }
    CurrentOffset: Integer;
    ExceptionEntries: TExceptionEntries;
    ShowCaches: Boolean;
    { AFirstLine is the number of the first line in the output }
    constructor Create(ACode: TPyCode; AFirstLine: Integer = NO_LINE;
      ACurrentOffset: Integer = -1; AShowCaches: Boolean = False); overload;
    { compiles the source }
    constructor Create(const Source: string; AFirstLine: Integer = NO_LINE;
      ACurrentOffset: Integer = -1; AShowCaches: Boolean = False); overload;
    destructor Destroy; override;
    { iter(): the instructions }
    function Instructions: TInstructions;
    { formatted information about the code object }
    function Info: string;
    { a formatted view of the bytecode operations: dis() }
    function Text: string;
    { repr() }
    function ToString: string; override;
  end;

{ dis(): a code object and the code objects inside of it, down to a depth }
procedure Disassemble(Code: TPyCode; File_: TTextIOBase = nil;
  Depth: Integer = NO_DEPTH; ShowCaches: Boolean = False); overload;
{ a source, which is an expression or a whole program }
procedure Disassemble(const Source: string; File_: TTextIOBase = nil;
  Depth: Integer = NO_DEPTH; ShowCaches: Boolean = False); overload;
{ the bytes of co_code alone }
procedure DisassembleBytes(const Code: RawByteString;
  File_: TTextIOBase = nil; ShowCaches: Boolean = False);
{ disassemble() and disco(): only this code object. The instruction at LastI
  is marked as the current one }
procedure DisassembleCode(Code: TPyCode; LastI: Integer = -1;
  File_: TTextIOBase = nil; ShowCaches: Boolean = False);

{ code_info(): the fields of a code object as text }
function CodeInfo(Code: TPyCode): string; overload;
function CodeInfo(const Source: string): string; overload;
{ show_code() }
procedure ShowCode(Code: TPyCode; File_: TTextIOBase = nil); overload;
procedure ShowCode(const Source: string; File_: TTextIOBase = nil); overload;
{ the names of co_flags }
function PrettyFlags(Flags: LongWord): string;

{ get_instructions() }
function GetInstructions(Code: TPyCode; FirstLine: Integer = NO_LINE;
  ShowCaches: Boolean = False): TInstructions;
{ the offsets that are targets of jumps }
function FindLabels(const Code: RawByteString): TIntegerArray;
{ the offsets at which a line of the source begins }
function FindLineStarts(Code: TPyCode): TLineStarts;

{ _parse_exception_table, _unpack_opargs, _find_imports and
  _find_store_names, which other modules use }
function ParseExceptionTable(Code: TPyCode): TExceptionEntries;
function UnpackOpArgs(const Code: RawByteString): TOpArgs;
function FindImports(Code: TPyCode): TImportsFound;
function FindStoreNames(Code: TPyCode): TStringArray;
{ _try_compile: first as an expression, and as statements if that fails }
function TryCompile(const Source, Name: string): TPyCode;

{ main(): the program in the file InFile, or in Input for '-' }
procedure DisFile(const InFile: string; const Input: RawByteString = '';
  File_: TTextIOBase = nil);

implementation

uses
  Ast, PyCompiler, StringX, Sys;

const
  OPNAME_WIDTH = 20;
  OPARG_WIDTH = 5;

  FORMAT_VALUE_CONVERTERS: array[0..3] of string = ('', 'str', 'repr',
    'ascii');
  MAKE_FUNCTION_FLAGS: array[0..3] of string = ('defaults', 'kwdefaults',
    'annotations', 'closure');

  { the bits of co_flags from 1 to 512 }
  COMPILER_FLAG_NAMES: array[0..9] of string = ('OPTIMIZED', 'NEWLOCALS',
    'VARARGS', 'VARKEYWORDS', 'NESTED', 'GENERATOR', 'NOFREE', 'COROUTINE',
    'ITERABLE_COROUTINE', 'ASYNC_GENERATOR');

var
  { _all_opname, and the general instruction of each specialized one }
  AllOpNames: array[0..MAX_PSEUDO_OPCODE] of string;
  DeoptMap: array[0..MAX_PSEUDO_OPCODE] of Integer;

{ the specialized instructions get the numbers that have no name }
procedure FillNames;
var
  Op, Slot, I: Integer;
  Row, Name: string;
begin
  for Op := 0 to MAX_PSEUDO_OPCODE do
  begin
    AllOpNames[Op] := OpNames[Op];
    DeoptMap[Op] := Op;
  end;
  Slot := 0;
  for I := 0 to High(SpecializationsTable) do
  begin
    Row := SpecializationsTable[I];
    Op := Opcode.OpMap(Copy(Row, 1, Pos('=', Row) - 1));
    for Name in Opcode.OpSpecializations(OpNames[Op]) do
    begin
      while (Slot <= MAX_PSEUDO_OPCODE) and (Copy(OpNames[Slot], 1, 1) <> '<')
        do
        Inc(Slot);
      if Slot > MAX_PSEUDO_OPCODE then
        Exit;
      AllOpNames[Slot] := Name;
      DeoptMap[Slot] := Op;
      Inc(Slot);
    end;
  end;
end;

function CachesOf(Op: Integer): Integer;
begin
  Result := 0;
  if Op <= High(OpCaches) then
    Result := OpCaches[Op];
end;

procedure Print(File_: TTextIOBase; const S: string);
begin
  if File_ = nil then
    File_ := Sys.SysStdout;
  File_.Write(S + #10);
end;

function Right(const S: string; Width: Integer): string;
begin
  Result := StringOfChar(' ', Width - Length(S)) + S;
end;

function Left(const S: string; Width: Integer): string;
begin
  Result := S + StringOfChar(' ', Width - Length(S));
end;

{ ---- sources ---- }

function TryCompile(const Source, Name: string): TPyCode;
begin
  try
    Exit(PyCompiler.CompileCode(Source, Name, 'eval'));
  except
    on ESyntaxError do ;
  end;
  Result := PyCompiler.CompileCode(Source, Name, 'exec');
end;

{ ---- the instructions ---- }

function UnpackOpArgs(const Code: RawByteString): TOpArgs;
var
  I, Op, Deop, Caches, N: Integer;
  Extended: Int64;
begin
  Result := nil;
  SetLength(Result, (Length(Code) + 1) div 2);
  N := 0;
  Extended := 0;
  Caches := 0;
  I := 0;
  while I < Length(Code) do
  begin
    { skip inline CACHE entries }
    if Caches > 0 then
    begin
      Dec(Caches);
      Inc(I, 2);
      Continue;
    end;
    Op := Ord(Code[I + 1]);
    Deop := DeoptMap[Op];
    Caches := CachesOf(Deop);
    Result[N].Offset := I;
    Result[N].Op := Op;
    Result[N].HasArg := ofArg in OpFlags[Deop];
    Result[N].Arg := 0;
    if Result[N].HasArg then
    begin
      if I + 2 > Length(Code) then
        raise EPyIndexError.Create('index out of range');
      Result[N].Arg := Ord(Code[I + 2]) or Extended;
      Extended := 0;
      if Deop = opEXTENDED_ARG then
      begin
        { the argument is a signed integer of 32 bits, so a large one becomes
          negative }
        Extended := Result[N].Arg * 256;
        if Extended >= Int64(1) shl 31 then
          Dec(Extended, Int64(1) shl 32);
      end;
    end
    else
      Extended := 0;
    Inc(N);
    Inc(I, 2);
  end;
  SetLength(Result, N);
end;

function IsBackwardJump(Op: Integer): Boolean;
begin
  Result := Pos('JUMP_BACKWARD', OpNames[Op]) > 0;
end;

{ where the relative jump at Offset goes }
function JumpTarget(Offset, Deop: Integer; Arg: Int64): Int64;
begin
  if IsBackwardJump(Deop) then
    Arg := -Arg;
  Result := Offset + 2 + Arg * 2 + 2 * CachesOf(Deop);
end;

function FindLabels(const Code: RawByteString): TIntegerArray;
var
  A: TOpArg;
  Deop, I: Integer;
  Target: Int64;
  Known: Boolean;
begin
  Result := nil;
  for A in UnpackOpArgs(Code) do
  begin
    Deop := DeoptMap[A.Op];
    if not A.HasArg then
      Continue;
    if ofJRel in OpFlags[Deop] then
      Target := JumpTarget(A.Offset, Deop, A.Arg)
    else if ofJAbs in OpFlags[Deop] then
      Target := A.Arg * 2
    else
      Continue;
    Known := False;
    for I := 0 to High(Result) do
      if Result[I] = Target then
        Known := True;
    if not Known then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Integer(Target);
    end;
  end;
end;

function FindLineStarts(Code: TPyCode): TLineStarts;
var
  L: TCodeLine;
  Last: Integer;
begin
  Result := nil;
  Last := -1;
  for L in Code.Lines do
    if (L.Line <> -1) and (L.Line <> Last) then
    begin
      Last := L.Line;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Offset := L.StartOffset;
      Result[High(Result)].Line := L.Line;
    end;
end;

function ParseExceptionTable(Code: TPyCode): TExceptionEntries;
var
  P: Integer;
  Table: RawByteString;
  E: TExceptionEntry;
  Value: Integer;

  { False at the end of the table }
  function Varint(out V: Integer): Boolean;
  var
    B: Byte;
  begin
    V := 0;
    repeat
      Inc(P);
      if P > Length(Table) then
        Exit(False);
      B := Ord(Table[P]);
      V := (V shl 6) or (B and 63);
    until B and 64 = 0;
    Result := True;
  end;

begin
  Result := nil;
  Table := Code.ExceptionTable;
  P := 0;
  while True do
  begin
    if not Varint(Value) then
      Exit;
    E.Start := Value * 2;
    if not Varint(Value) then
      Exit;
    E.End_ := E.Start + Value * 2;
    if not Varint(Value) then
      Exit;
    E.Target := Value * 2;
    if not Varint(Value) then
      Exit;
    E.Depth := Value shr 1;
    E.LastI := Odd(Value);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := E;
  end;
end;

type
  { what _get_instructions_bytes knows of the code around the bytes }
  TSurroundings = record
    { nil for raw bytecode }
    Code: TPyCode;
    LineStarts: TLineStarts;
    LineOffset: Integer;
    Entries: TExceptionEntries;
    ShowCaches: Boolean;
  end;

{ _get_instructions_bytes }
function InstructionsOf(const Code: RawByteString; const S: TSurroundings):
  TInstructions;
var
  Targets: array of Boolean;
  Starts: TIntegerArray;
  Places: TCodePositions;
  N: Integer;

  function PlaceOf(Offset: Integer): TCodePosition;
  begin
    if Offset div 2 <= High(Places) then
      Exit(Places[Offset div 2]);
    Result.Line := -1;
    Result.EndLine := -1;
    Result.Col := -1;
    Result.EndCol := -1;
  end;

  { _get_name_info }
  procedure SetName(var I: TInstruction; Index: Int64;
    const Names: TStringArray);
  begin
    I.ArgKnown := S.Code <> nil;
    I.ArgVal := PyCodes.ConstNone;
    if not I.ArgKnown then
      Exit;
    { a negative index counts from the end }
    if Index < 0 then
      Inc(Index, Length(Names));
    if (Index < 0) or (Index > High(Names)) then
      raise EPyIndexError.Create('tuple index out of range');
    I.ArgRepr := Names[Index];
    I.ArgVal := PyCodes.ConstStr(I.ArgRepr);
  end;

  { the text of a table of names, by the argument }
  function Entry(const Names: array of string; Index: Int64): string;
  begin
    if Index < 0 then
      Inc(Index, Length(Names));
    if (Index < 0) or (Index > High(Names)) then
      raise EPyIndexError.Create('list index out of range');
    Result := Names[Index];
  end;

  procedure SetArgument(var I: TInstruction; Deop: Integer);
  var
    Flags: TOpFlags;
    Index: Int64;
    K: Integer;
    Names: TStringArray;
  begin
    { Set ArgVal to the dereferenced value of the argument when available,
      and ArgRepr to its text }
    I.ArgVal := PyCodes.ConstInt(I.Arg);
    I.ArgKnown := True;
    Flags := OpFlags[Deop];
    Names := nil;
    if S.Code <> nil then
      Names := S.Code.Names;
    if ofConst in Flags then
    begin
      I.ArgKnown := S.Code <> nil;
      I.ArgVal := PyCodes.ConstNone;
      if not I.ArgKnown then
        Exit;
      Index := I.Arg;
      if Index < 0 then
        Inc(Index, Length(S.Code.Consts));
      if (Index < 0) or (Index > High(S.Code.Consts)) then
        raise EPyIndexError.Create('tuple index out of range');
      I.ArgVal := S.Code.Consts[Index];
      I.ArgRepr := PyCodes.ConstRepr(I.ArgVal);
    end
    else if ofName in Flags then
    begin
      case Deop of
        opLOAD_GLOBAL, opLOAD_ATTR: SetName(I, SarInt64(I.Arg, 1), Names);
        opLOAD_SUPER_ATTR: SetName(I, SarInt64(I.Arg, 2), Names);
      else
        SetName(I, I.Arg, Names);
      end;
      if Odd(I.Arg) and (I.ArgRepr <> '') then
        case Deop of
          opLOAD_GLOBAL: I.ArgRepr := 'NULL + ' + I.ArgRepr;
          opLOAD_ATTR, opLOAD_SUPER_ATTR:
            I.ArgRepr := 'NULL|self + ' + I.ArgRepr;
        end;
    end
    else if ofJAbs in Flags then
    begin
      I.ArgVal := PyCodes.ConstInt(I.Arg * 2);
      I.ArgRepr := 'to ' + I.ArgVal.Text;
    end
    else if ofJRel in Flags then
    begin
      I.ArgVal := PyCodes.ConstInt(JumpTarget(I.Offset, Deop, I.Arg));
      I.ArgRepr := 'to ' + I.ArgVal.Text;
    end
    else if (ofLocal in Flags) or (ofFree in Flags) then
    begin
      if S.Code <> nil then
        Names := S.Code.LocalsPlusNames;
      SetName(I, I.Arg, Names);
    end
    else if ofCompare in Flags then
    begin
      I.ArgRepr := Entry(cmp_op, SarInt64(I.Arg, 4));
      I.ArgVal := PyCodes.ConstStr(I.ArgRepr);
    end
    else
      case Deop of
        opFORMAT_VALUE:
          begin
            I.ArgRepr := FORMAT_VALUE_CONVERTERS[I.Arg and 3];
            if I.ArgRepr = '' then
              I.ArgVal := PyCodes.ConstNone
            else
              I.ArgVal := PyCodes.ConstStr(I.ArgRepr);
            I.ArgVal := PyCodes.ConstTuple([I.ArgVal,
              PyCodes.ConstBool(I.Arg and 4 <> 0)]);
            if I.Arg and 4 <> 0 then
            begin
              if I.ArgRepr <> '' then
                I.ArgRepr := I.ArgRepr + ', ';
              I.ArgRepr := I.ArgRepr + 'with format';
            end;
          end;
        opMAKE_FUNCTION:
          for K := 0 to High(MAKE_FUNCTION_FLAGS) do
            if I.Arg and (1 shl K) <> 0 then
            begin
              if I.ArgRepr <> '' then
                I.ArgRepr := I.ArgRepr + ', ';
              I.ArgRepr := I.ArgRepr + MAKE_FUNCTION_FLAGS[K];
            end;
        opBINARY_OP: I.ArgRepr := Entry(NbOpSymbols, I.Arg);
        opCALL_INTRINSIC_1: I.ArgRepr := Entry(Intrinsic1Names, I.Arg);
        opCALL_INTRINSIC_2: I.ArgRepr := Entry(Intrinsic2Names, I.Arg);
      end;
  end;

  procedure AddInstruction(const I: TInstruction);
  begin
    if N > High(Result) then
      SetLength(Result, 2 * N + 16);
    Result[N] := I;
    Inc(N);
  end;

  { the CACHE entries after the instruction at Offset }
  procedure AddCaches(Offset, Deop: Integer);
  var
    Item: string;
    Size, K, B: Integer;
    Value: QWord;
    I: TInstruction;
  begin
    for Item in Opcode.OpCacheFormat(OpNames[Deop]) do
    begin
      Size := StrToInt(Copy(Item, Pos(':', Item) + 1, MaxInt));
      for K := 0 to Size - 1 do
      begin
        Inc(Offset, 2);
        I := Default(TInstruction);
        { only the first entry of a value shows it }
        if K = 0 then
        begin
          Value := 0;
          for B := Offset + 2 * Size downto Offset + 1 do
            if B <= Length(Code) then
              Value := (Value shl 8) or Ord(Code[B]);
          I.ArgRepr := Copy(Item, 1, Pos(':', Item) - 1) + ': ' +
            UIntToStr(Value);
        end;
        I.OpName := 'CACHE';
        I.Op := opCACHE;
        I.HasArg := True;
        I.ArgVal := PyCodes.ConstNone;
        I.Offset := Offset;
        I.StartsLine := NO_LINE;
        I.Positions := PlaceOf(Offset);
        AddInstruction(I);
      end;
    end;
  end;

  procedure MarkTarget(Target: Integer);
  begin
    if (Target >= 0) and (Target <= High(Targets)) then
      Targets[Target] := True;
  end;

var
  A: TOpArg;
  E: TExceptionEntry;
  L: TLineStart;
  I: TInstruction;
  Target, Deop: Integer;
begin
  Result := nil;
  N := 0;
  Places := nil;
  if S.Code <> nil then
    Places := S.Code.Positions;
  Targets := nil;
  SetLength(Targets, Length(Code) + 1);
  for Target in FindLabels(Code) do
    MarkTarget(Target);
  for E in S.Entries do
    if E.Start < E.End_ then
      MarkTarget(E.Target);
  Starts := nil;
  SetLength(Starts, Length(Code) + 1);
  for Target := 0 to High(Starts) do
    Starts[Target] := NO_LINE;
  for L in S.LineStarts do
    if L.Offset <= High(Starts) then
      Starts[L.Offset] := L.Line + S.LineOffset;
  for A in UnpackOpArgs(Code) do
  begin
    Deop := DeoptMap[A.Op];
    I := Default(TInstruction);
    I.OpName := AllOpNames[A.Op];
    I.Op := A.Op;
    I.HasArg := A.HasArg;
    I.Arg := A.Arg;
    I.ArgVal := PyCodes.ConstNone;
    I.Offset := A.Offset;
    I.StartsLine := Starts[A.Offset];
    I.IsJumpTarget := Targets[A.Offset];
    I.Positions := PlaceOf(A.Offset);
    if A.HasArg then
      SetArgument(I, Deop);
    AddInstruction(I);
    if S.ShowCaches and (CachesOf(Deop) > 0) then
      AddCaches(A.Offset, Deop);
  end;
  SetLength(Result, N);
end;

function GetInstructions(Code: TPyCode; FirstLine: Integer;
  ShowCaches: Boolean): TInstructions;
var
  S: TSurroundings;
begin
  S := Default(TSurroundings);
  S.Code := Code;
  S.LineStarts := FindLineStarts(Code);
  if FirstLine <> NO_LINE then
    S.LineOffset := FirstLine - Code.FirstLineNo;
  S.ShowCaches := ShowCaches;
  Result := InstructionsOf(Code.Code, S);
end;

{ Instruction._disassemble }
function TInstruction.Text(LinenoWidth: Integer; MarkAsCurrent: Boolean;
  OffsetWidth: Integer): string;
begin
  Result := '';
  { Column: Source code line number }
  if LinenoWidth > 0 then
    if StartsLine <> NO_LINE then
      Result := Right(IntToStr(StartsLine), LinenoWidth) + ' '
    else
      Result := StringOfChar(' ', LinenoWidth + 1);
  { Column: Current instruction indicator }
  if MarkAsCurrent then
    Result := Result + '--> '
  else
    Result := Result + '    ';
  { Column: Jump target marker }
  if IsJumpTarget then
    Result := Result + '>> '
  else
    Result := Result + '   ';
  { Column: Instruction offset from start of code sequence }
  Result := Result + Right(IntToStr(Offset), OffsetWidth) + ' ';
  { Column: Opcode name }
  Result := Result + Left(OpName, OPNAME_WIDTH);
  { Column: Opcode argument }
  if HasArg then
  begin
    Result := Result + ' ' + Right(IntToStr(Arg), OPARG_WIDTH);
    { Column: Opcode argument details }
    if ArgRepr <> '' then
      Result := Result + ' (' + ArgRepr + ')';
  end;
  Result := TrimRight(Result);
end;

{ ---- the output ---- }

{ _disassemble_bytes }
procedure ShowBytes(const Code: RawByteString; const S: TSurroundings;
  LastI: Integer; File_: TTextIOBase);
var
  I: TInstruction;
  E: TExceptionEntry;
  L: TLineStart;
  ShowLineno, IsCurrent: Boolean;
  MaxLine, LinenoWidth, OffsetWidth: Integer;
  Mark: string;
begin
  { omit the line number column entirely if we have no line number info }
  ShowLineno := Length(S.LineStarts) > 0;
  LinenoWidth := 0;
  if ShowLineno then
  begin
    MaxLine := S.LineStarts[0].Line;
    for L in S.LineStarts do
      if L.Line > MaxLine then
        MaxLine := L.Line;
    Inc(MaxLine, S.LineOffset);
    LinenoWidth := 3;
    if MaxLine >= 1000 then
      LinenoWidth := Length(IntToStr(MaxLine));
  end;
  OffsetWidth := 4;
  if Length(Code) - 2 >= 10000 then
    OffsetWidth := Length(IntToStr(Length(Code) - 2));
  for I in InstructionsOf(Code, S) do
  begin
    { a line of the source begins }
    if ShowLineno and (I.StartsLine <> NO_LINE) and (I.Offset > 0) then
      Print(File_, '');
    if S.ShowCaches then
      IsCurrent := I.Offset = LastI
    else
      { each CACHE takes 2 bytes }
      IsCurrent := (I.Offset <= LastI) and
        (LastI <= I.Offset + 2 * CachesOf(DeoptMap[I.Op]));
    Print(File_, I.Text(LinenoWidth, IsCurrent, OffsetWidth));
  end;
  if Length(S.Entries) = 0 then
    Exit;
  Print(File_, 'ExceptionTable:');
  for E in S.Entries do
  begin
    Mark := '';
    if E.LastI then
      Mark := ' lasti';
    Print(File_, Format('  %d to %d -> %d [%d]%s', [E.Start, E.End_ - 2,
      E.Target, E.Depth, Mark]));
  end;
end;

procedure DisassembleCode(Code: TPyCode; LastI: Integer; File_: TTextIOBase;
  ShowCaches: Boolean);
var
  S: TSurroundings;
begin
  S := Default(TSurroundings);
  S.Code := Code;
  S.LineStarts := FindLineStarts(Code);
  S.Entries := ParseExceptionTable(Code);
  S.ShowCaches := ShowCaches;
  ShowBytes(Code.Code, S, LastI, File_);
end;

{ _disassemble_recursive }
procedure Disassemble(Code: TPyCode; File_: TTextIOBase; Depth: Integer;
  ShowCaches: Boolean);
var
  C: TPyConst;
begin
  DisassembleCode(Code, -1, File_, ShowCaches);
  if Depth = 0 then
    Exit;
  if Depth > 0 then
    Dec(Depth);
  for C in Code.Consts do
    if C.Kind = pcCode then
    begin
      Print(File_, '');
      Print(File_, 'Disassembly of ' + C.Code.ToString + ':');
      Disassemble(C.Code, File_, Depth, ShowCaches);
    end;
end;

procedure Disassemble(const Source: string; File_: TTextIOBase;
  Depth: Integer; ShowCaches: Boolean);
var
  Code: TPyCode;
begin
  Code := TryCompile(Source, '<dis>');
  try
    Disassemble(Code, File_, Depth, ShowCaches);
  finally
    Code.Free;
  end;
end;

procedure DisassembleBytes(const Code: RawByteString; File_: TTextIOBase;
  ShowCaches: Boolean);
var
  S: TSurroundings;
begin
  S := Default(TSurroundings);
  S.ShowCaches := ShowCaches;
  ShowBytes(Code, S, -1, File_);
end;

{ ---- the fields of a code object ---- }

function PrettyFlags(Flags: LongWord): string;
var
  I: Integer;
  Flag: LongWord;
  Name: string;
begin
  Result := '';
  for I := 0 to 31 do
  begin
    Flag := LongWord(1) shl I;
    if Flags and Flag = 0 then
      Continue;
    if I <= High(COMPILER_FLAG_NAMES) then
      Name := COMPILER_FLAG_NAMES[I]
    else
      Name := '0x' + LowerCase(HexStr(Int64(Flag), I div 4 + 1));
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + Name;
  end;
  if Result = '' then
    Result := '0x0';
end;

function CodeInfo(Code: TPyCode): string;
var
  Lines: string;

  procedure Add(const S: string);
  begin
    if Lines <> '' then
      Lines := Lines + #10;
    Lines := Lines + S;
  end;

  procedure AddNames(const Title: string; const Names: TStringArray);
  var
    I: Integer;
  begin
    if Length(Names) = 0 then
      Exit;
    Add(Title);
    for I := 0 to High(Names) do
      Add(Format('%4d: %s', [I, Names[I]]));
  end;

var
  I: Integer;
begin
  Lines := '';
  Add('Name:              ' + Code.Name);
  Add('Filename:          ' + Code.Filename);
  Add('Argument count:    ' + IntToStr(Code.ArgCount));
  Add('Positional-only arguments: ' + IntToStr(Code.PosOnlyArgCount));
  Add('Kw-only arguments: ' + IntToStr(Code.KwOnlyArgCount));
  Add('Number of locals:  ' + IntToStr(Code.NLocals));
  Add('Stack size:        ' + IntToStr(Code.StackSize));
  Add('Flags:             ' + PrettyFlags(LongWord(Code.Flags)));
  if Length(Code.Consts) > 0 then
    Add('Constants:');
  for I := 0 to High(Code.Consts) do
    Add(Format('%4d: %s', [I, PyCodes.ConstRepr(Code.Consts[I])]));
  AddNames('Names:', Code.Names);
  AddNames('Variable names:', Code.VarNames);
  AddNames('Free variables:', Code.FreeVars);
  AddNames('Cell variables:', Code.CellVars);
  Result := Lines;
end;

function CodeInfo(const Source: string): string;
var
  Code: TPyCode;
begin
  Code := TryCompile(Source, '<disassembly>');
  try
    Result := CodeInfo(Code);
  finally
    Code.Free;
  end;
end;

procedure ShowCode(Code: TPyCode; File_: TTextIOBase);
begin
  Print(File_, CodeInfo(Code));
end;

procedure ShowCode(const Source: string; File_: TTextIOBase);
begin
  Print(File_, CodeInfo(Source));
end;

{ ---- what a program imports and stores ---- }

{ the instructions without EXTENDED_ARG }
function FindImports(Code: TPyCode): TImportsFound;
var
  All, Ops: TOpArgs;
  A: TOpArg;
  N, I: Integer;
begin
  Result := nil;
  All := UnpackOpArgs(Code.Code);
  Ops := nil;
  SetLength(Ops, Length(All));
  N := 0;
  for A in All do
    if A.Op <> opEXTENDED_ARG then
    begin
      Ops[N] := A;
      Inc(N);
    end;
  for I := 2 to N - 1 do
    if (Ops[I].Op = opIMPORT_NAME) and
      (ofConst in OpFlags[Ops[I - 1].Op]) and
      (ofConst in OpFlags[Ops[I - 2].Op]) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Name := Code.Names[Ops[I].Arg];
      Result[High(Result)].Level := Code.Consts[Ops[I - 2].Arg];
      Result[High(Result)].FromList := Code.Consts[Ops[I - 1].Arg];
    end;
end;

function FindStoreNames(Code: TPyCode): TStringArray;
var
  A: TOpArg;
begin
  Result := nil;
  for A in UnpackOpArgs(Code.Code) do
    if (A.Op = opSTORE_NAME) or (A.Op = opSTORE_GLOBAL) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Code.Names[A.Arg];
    end;
end;

{ ---- Bytecode ---- }

constructor TBytecode.Create(ACode: TPyCode; AFirstLine,
  ACurrentOffset: Integer; AShowCaches: Boolean);
begin
  inherited Create;
  CodeObj := ACode;
  FirstLine := ACode.FirstLineNo;
  if AFirstLine <> NO_LINE then
    FirstLine := AFirstLine;
  FLineOffset := FirstLine - ACode.FirstLineNo;
  CurrentOffset := ACurrentOffset;
  ExceptionEntries := ParseExceptionTable(ACode);
  ShowCaches := AShowCaches;
end;

constructor TBytecode.Create(const Source: string; AFirstLine,
  ACurrentOffset: Integer; AShowCaches: Boolean);
begin
  FOwned := TryCompile(Source, '<disassembly>');
  FSource := Source;
  Create(FOwned, AFirstLine, ACurrentOffset, AShowCaches);
end;

destructor TBytecode.Destroy;
begin
  FOwned.Free;
  inherited Destroy;
end;

function SurroundingsOf(B: TBytecode; LineOffset: Integer): TSurroundings;
begin
  Result.Code := B.CodeObj;
  Result.LineStarts := FindLineStarts(B.CodeObj);
  Result.LineOffset := LineOffset;
  Result.Entries := B.ExceptionEntries;
  Result.ShowCaches := B.ShowCaches;
end;

function TBytecode.Instructions: TInstructions;
begin
  Result := InstructionsOf(CodeObj.Code, SurroundingsOf(Self, FLineOffset));
end;

function TBytecode.Info: string;
begin
  Result := CodeInfo(CodeObj);
end;

function TBytecode.Text: string;
var
  Output: TStringIO;
begin
  Output := TStringIO.Create;
  try
    ShowBytes(CodeObj.Code, SurroundingsOf(Self, FLineOffset), CurrentOffset,
      Output);
    Result := Output.GetValue;
  finally
    Output.Free;
  end;
end;

function TBytecode.ToString: string;
begin
  if FOwned <> nil then
    Result := 'Bytecode(' + StringX.PythonReprStr(FSource) + ')'
  else
    Result := 'Bytecode(' + CodeObj.ToString + ')';
end;

{ ---- the command line ---- }

procedure DisFile(const InFile: string; const Input: RawByteString;
  File_: TTextIOBase);
var
  Source: RawByteString;
  Data: TByteArray;
  Name: string;
  Stream: TBinaryIOBase;
  Code: TPyCode;
begin
  Name := InFile;
  if Name = '-' then
  begin
    Name := '<stdin>';
    Source := Input;
  end
  else
  begin
    Stream := PyIO.OpenBinary(InFile);
    try
      Data := Stream.Read;
    finally
      Stream.Free;
    end;
    Source := '';
    SetString(Source, PAnsiChar(Data), Length(Data));
  end;
  Code := PyCompiler.CompileBytes(Source, Name);
  try
    Disassemble(Code, File_);
  finally
    Code.Free;
  end;
end;

initialization
  FillNames;
end.
