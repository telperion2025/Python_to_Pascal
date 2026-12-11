unit ReVM;

{ ReVM - backtracking VM for ReCompiler bytecode. Semantics follow
  CPython Modules/_sre/sre_lib.h (state machine with explicit
  backtrack stack, MARK saves, ASSERT subprogram execution, REPEAT
  counters) adapted to the internal bytecode documented in
  ReCompiler. Subjects are codepoint arrays; Limit is the endpos
  bound (anchors BEGINNING/END_STRING are relative to the real
  string start/end passed via StartPos=0 semantics: BEGINNING
  checks SP=0 of the full subject, END_STRING checks SP=Limit
  only when Limit is the real end - callers pass RealLength). }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes, ReCompiler, ReTables;

function ReVMMatchRange(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit, RealLength: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer): Boolean;

function ReUniLower(CP: Integer): Integer;
function ReUniUpper(CP: Integer): Integer;
function ReCharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
function ReFoldEq(PatCP, SubjCP, Mode: Integer): Boolean;

implementation

function ReUniLower(CP: Integer): Integer;
{ RE_LOWER_MAP is stored as flattened (from,to) pairs sorted by from;
  use a direct binary search over pair starts. }
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(RE_LOWER_MAP) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < RE_LOWER_MAP[Mid * 2] then
      Hi := Mid - 1
    else if CP > RE_LOWER_MAP[Mid * 2] then
      Lo := Mid + 1
    else
      Exit(RE_LOWER_MAP[Mid * 2 + 1]);
  end;
  Result := CP;
end;

function ReUniUpper(CP: Integer): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(RE_UPPER_MAP) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < RE_UPPER_MAP[Mid * 2] then
      Hi := Mid - 1
    else if CP > RE_UPPER_MAP[Mid * 2] then
      Lo := Mid + 1
    else
      Exit(RE_UPPER_MAP[Mid * 2 + 1]);
  end;
  Result := CP;
end;

function AsciiLower(CP: Integer): Integer;
begin
  if (CP >= 65) and (CP <= 90) then
    Result := CP + 32
  else
    Result := CP;
end;

function InRanges(const Flat: array of Integer; CP: Integer): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := (Length(Flat) div 2) - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if CP < Flat[Mid * 2] then
      Hi := Mid - 1
    else if CP > Flat[Mid * 2 + 1] then
      Lo := Mid + 1
    else
      Exit(True);
  end;
  Result := False;
end;

function IsWordCP(CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  if AsciiOnly then
    Result := ((CP >= 48) and (CP <= 57)) or ((CP >= 65) and (CP <= 90)) or
      ((CP >= 97) and (CP <= 122)) or (CP = 95)
  else
    Result := InRanges(RE_WORD_RANGES, CP);
end;

function IsDigitCP(CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  if AsciiOnly then
    Result := (CP >= 48) and (CP <= 57)
  else
    Result := InRanges(RE_DIGIT_RANGES, CP);
end;

function IsSpaceCP(CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  if AsciiOnly then
    Result := CP in [9, 10, 11, 12, 13, 32]
  else
    Result := InRanges(RE_SPACE_RANGES, CP);
end;

function IsLineBreakCP(CP: Integer): Boolean;
begin
  Result := (CP = 10) or (CP = 11) or (CP = 12) or (CP = 13) or
    (CP = 28) or (CP = 29) or (CP = 133) or (CP = 8232) or (CP = 8233);
end;

function CatMatches(Cat: Integer; CP: Integer; AsciiOnly: Boolean): Boolean;
begin
  case Cat of
    0: Result := IsDigitCP(CP, AsciiOnly);
    1: Result := not IsDigitCP(CP, AsciiOnly);
    2: Result := IsSpaceCP(CP, AsciiOnly);
    3: Result := not IsSpaceCP(CP, AsciiOnly);
    4: Result := IsWordCP(CP, AsciiOnly);
    5: Result := not IsWordCP(CP, AsciiOnly);
    6: Result := IsLineBreakCP(CP);
    7: Result := not IsLineBreakCP(CP);
  else
    Result := False;
  end;
end;

function CasefixContains(LoKey, CP: Integer): Boolean;
var
  Lo, Hi, Mid, I: Integer;
begin
  Lo := 0;
  Hi := High(RE_CASEFIX_KEYS);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if LoKey < RE_CASEFIX_KEYS[Mid] then
      Hi := Mid - 1
    else if LoKey > RE_CASEFIX_KEYS[Mid] then
      Lo := Mid + 1
    else
    begin
      for I := RE_CASEFIX_STARTS[Mid] to RE_CASEFIX_STARTS[Mid + 1] - 1 do
        if RE_CASEFIX_VALS[I] = CP then
          Exit(True);
      Exit(False);
    end;
  end;
  Result := False;
end;

function FoldEq(PatCP, SubjCP, Mode: Integer): Boolean;
var
  LoPat: Integer;
begin
  if Mode = 0 then
    Exit(PatCP = SubjCP);
  if Mode = 2 then
    Exit(AsciiLower(PatCP) = AsciiLower(SubjCP));
  { Unicode ignorecase (CPython LITERAL_UNI_IGNORE): tolower equality
    plus _casefix extras for the lowercased pattern char. }
  LoPat := ReUniLower(PatCP);
  if ReUniLower(SubjCP) = LoPat then
    Exit(True);
  Result := CasefixContains(LoPat, SubjCP);
end;

function CharsetRawMatch(const CS: TReCharset; CP: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(CS.RangesLo) do
    if (CP >= CS.RangesLo[I]) and (CP <= CS.RangesHi[I]) then
      Exit(True);
  for I := 0 to High(CS.Cats) do
    if CatMatches(CS.Cats[I], CP, CS.AsciiOnly) then
      Exit(True);
  Result := False;
end;

function CharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
var
  I, J, Key: Integer;
  Found: Boolean;
begin
  Found := CharsetRawMatch(CS, CP);
  if (not Found) and CS.IgnoreCase then
  begin
    if CharsetRawMatch(CS, ReUniLower(CP)) or
      CharsetRawMatch(CS, ReUniUpper(CP)) then
      Found := True
    else
    begin
      { reverse extras: CP is a casefix alternate of some key K }
      for I := 0 to High(RE_CASEFIX_KEYS) do
      begin
        Key := RE_CASEFIX_KEYS[I];
        for J := RE_CASEFIX_STARTS[I] to RE_CASEFIX_STARTS[I + 1] - 1 do
          if RE_CASEFIX_VALS[J] = CP then
          begin
            if CharsetRawMatch(CS, Key) then
              Found := True;
            Break;
          end;
        if Found then
          Break;
      end;
    end;
  end;
  if CS.Negate then
    Result := not Found
  else
    Result := Found;
end;

type
  TVMState = record
    PC: Integer;
    SP: Integer;
    Saves: TIntArray;
    Counters: TIntArray;
    IterStarts: TIntArray;
    AtomStack: TIntArray;
    LastGroup: Integer;
    Kind: Integer;      { 0 normal, 1 repeat-one retry }
    RepNext: Int64;
    RepStep: Integer;
    RepBound: Int64;
    RepStart: Integer;
    RepExit: Integer;
  end;

function CloneInts(const A: TIntArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

function CloneState(const S: TVMState): TVMState;
begin
  Result.PC := S.PC;
  Result.SP := S.SP;
  Result.LastGroup := S.LastGroup;
  Result.Kind := S.Kind;
  Result.RepNext := S.RepNext;
  Result.RepStep := S.RepStep;
  Result.RepBound := S.RepBound;
  Result.RepStart := S.RepStart;
  Result.RepExit := S.RepExit;
  Result.Saves := CloneInts(S.Saves);
  Result.Counters := CloneInts(S.Counters);
  Result.IterStarts := CloneInts(S.IterStarts);
  Result.AtomStack := CloneInts(S.AtomStack);
end;

function UnitMatches(Prog: TReProgram; const U: TReInstr;
  CP: Integer): Boolean;
begin
  case U.Op of
    OP_LITERAL: Result := FoldEq(U.Ch, CP, U.X);
    OP_NOT_LITERAL: Result := not FoldEq(U.Ch, CP, U.X);
    OP_ANY: Result := CP <> 10;
    OP_ANY_ALL: Result := True;
    OP_CLASS: Result := CharsetMatch(Prog.Charsets[U.CharsetIdx], CP);
  else
    Result := False;
  end;
end;

function ReCharsetMatch(const CS: TReCharset; CP: Integer): Boolean;
begin
  Result := CharsetMatch(CS, CP);
end;

function ReFoldEq(PatCP, SubjCP, Mode: Integer): Boolean;
begin
  Result := FoldEq(PatCP, SubjCP, Mode);
end;

function ReVMMatchRange(Prog: TReProgram;
  const Subject: TIntArray; RangeStart, RangeEnd: Integer;
  StartPos, Limit, RealLength: Integer; RequireEnd: Boolean;
  MustAdvance: Boolean;
  var Saves: TIntArray; out EndPos: Integer;
  out LastGroup: Integer): Boolean;
var
  Stack: array of TVMState;
  StackLen: Integer;
  Cur: TVMState;
  Instr: TReInstr;
  Failed: Boolean;
  I: Integer;
  AttemptSaves: TIntArray;
  AttemptEnd, AttemptLastGroup: Integer;
  UnitInstr: TReInstr;
  TmpSP, OrigSP: Integer;
  N64, Cand, NextN: Int64;
  Ok: Boolean;
  G, S0, E0, K: Integer;
  Cnt: Int64;

  procedure PushState(const S: TVMState);
  begin
    if StackLen >= Length(Stack) then
      SetLength(Stack, (Length(Stack) * 2) + 16);
    Stack[StackLen] := CloneState(S);
    Inc(StackLen);
  end;

begin
  Result := False;
  EndPos := StartPos;
  Stack := nil;
  SetLength(Stack, 64);
  StackLen := 0;
  FillChar(Cur, SizeOf(Cur), 0);
  Cur.PC := RangeStart;
  Cur.SP := StartPos;
  Cur.Saves := CloneInts(Saves);
  SetLength(Cur.Counters, Prog.CounterCount);
  SetLength(Cur.IterStarts, Prog.CounterCount);
  for I := 0 to High(Cur.Counters) do
  begin
    Cur.Counters[I] := 0;
    Cur.IterStarts[I] := -1;
  end;
  Cur.AtomStack := nil;
  Cur.LastGroup := 0;
  while True do
  begin
    Failed := False;
    while True do
    begin
      if Cur.PC >= RangeEnd then
      begin
        if (RequireEnd and (Cur.SP <> Limit)) or
          (MustAdvance and (Cur.SP = StartPos)) then
        begin
          Failed := True;
          Break;
        end;
        Saves := Cur.Saves;
        EndPos := Cur.SP;
        LastGroup := Cur.LastGroup;
        Exit(True);
      end;
      Instr := Prog.Code[Cur.PC];
      case Instr.Op of
        OP_SUCCESS:
          begin
            if (RequireEnd and (Cur.SP <> Limit)) or
              (MustAdvance and (Cur.SP = StartPos)) then
            begin
              Failed := True;
              Break;
            end;
            Saves := Cur.Saves;
            EndPos := Cur.SP;
            LastGroup := Cur.LastGroup;
            Exit(True);
          end;
        OP_LITERAL:
          if (Cur.SP < Limit) and
            FoldEq(Instr.Ch, Subject[Cur.SP], Instr.X) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_NOT_LITERAL:
          if (Cur.SP < Limit) and
            (not FoldEq(Instr.Ch, Subject[Cur.SP], Instr.X)) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_ANY:
          if (Cur.SP < Limit) and (Subject[Cur.SP] <> 10) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_ANY_ALL:
          if Cur.SP < Limit then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_CLASS:
          if (Cur.SP < Limit) and
            CharsetMatch(Prog.Charsets[Instr.CharsetIdx], Subject[Cur.SP]) then
          begin
            Inc(Cur.SP);
            Inc(Cur.PC);
          end
          else
            Failed := True;
        OP_SAVE:
          begin
            Cur.Saves[Instr.X] := Cur.SP;
            if Odd(Instr.X) and (Instr.X > 1) then
              Cur.LastGroup := Instr.X div 2;
            Inc(Cur.PC);
          end;
        OP_SPLIT:
          begin
            PushState(Cur);
            Stack[StackLen - 1].PC := Instr.Y;
            Cur.PC := Instr.X;
          end;
        OP_JMP:
          Cur.PC := Instr.X;
        OP_BACKREF:
          begin
            G := Instr.Ch;
            S0 := Cur.Saves[G * 2];
            E0 := Cur.Saves[G * 2 + 1];
            if (S0 < 0) or (E0 < 0) then
              Failed := True
            else
            begin
              K := E0 - S0;
              Ok := Cur.SP + K <= Limit;
              if Ok then
                for I := 0 to K - 1 do
                  if not FoldEq(Subject[S0 + I], Subject[Cur.SP + I],
                    Instr.X) then
                begin
                  Ok := False;
                  Break;
                end;
              if Ok then
              begin
                Inc(Cur.SP, K);
                Inc(Cur.PC);
              end
              else
                Failed := True;
            end;
          end;
        OP_GROUP_EXISTS:
          if Cur.Saves[Instr.Ch * 2] >= 0 then
            Inc(Cur.PC)
          else
            Cur.PC := Instr.Y;
        OP_AT:
          begin
            Ok := False;
            case Instr.X of
              0, 2: Ok := Cur.SP = 0;
              1: Ok := (Cur.SP = 0) or
                ((Cur.SP > 0) and (Subject[Cur.SP - 1] = 10));
              5: Ok := (Cur.SP = Limit) or
                ((Cur.SP = Limit - 1) and (Cur.SP >= 0) and
                  (Subject[Cur.SP] = 10));
              6: Ok := (Cur.SP = Limit) or
                ((Cur.SP < Limit) and (Subject[Cur.SP] = 10));
              7: Ok := Cur.SP = RealLength;
              3, 4:
                begin
                  if Limit = 0 then
                  begin
                    Ok := False;
                    Failed := True;
                    Break;
                  end;
                  Ok := False;
                  if (Cur.SP > 0) and IsWordCP(Subject[Cur.SP - 1],
                    Instr.Y <> 0) then
                    Ok := not Ok;
                  if (Cur.SP < Limit) and IsWordCP(Subject[Cur.SP],
                    Instr.Y <> 0) then
                    Ok := not Ok;
                  if Instr.X = 4 then
                    Ok := not Ok;
                end;
            else
              Ok := False;
            end;
            if Ok then
              Inc(Cur.PC)
            else
              Failed := True;
          end;
        OP_REPEAT_ONE:
          begin
            UnitInstr := Prog.Units[Instr.UnitIdx];
            N64 := 0;
            TmpSP := Cur.SP;
            OrigSP := Cur.SP;
            while (N64 < Instr.MaxRep) and (TmpSP < Limit) and
              UnitMatches(Prog, UnitInstr, Subject[TmpSP]) do
            begin
              Inc(N64);
              Inc(TmpSP);
            end;
            if N64 < Instr.MinRep then
              Failed := True
            else if Instr.Possessive then
            begin
              Cur.SP := TmpSP;
              Inc(Cur.PC);
            end
            else if Instr.Greedy then
            begin
              if N64 > Instr.MinRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].Kind := 1;
                Stack[StackLen - 1].RepNext := N64 - 1;
                Stack[StackLen - 1].RepStep := -1;
                Stack[StackLen - 1].RepBound := Instr.MinRep;
                Stack[StackLen - 1].RepStart := OrigSP;
                Stack[StackLen - 1].RepExit := Cur.PC + 1;
              end;
              Cur.SP := TmpSP;
              Inc(Cur.PC);
            end
            else
            begin
              if N64 > Instr.MinRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].Kind := 1;
                Stack[StackLen - 1].RepNext := Instr.MinRep + 1;
                Stack[StackLen - 1].RepStep := 1;
                Stack[StackLen - 1].RepBound := N64;
                Stack[StackLen - 1].RepStart := OrigSP;
                Stack[StackLen - 1].RepExit := Cur.PC + 1;
              end;
              Cur.SP := OrigSP + Integer(Instr.MinRep);
              Inc(Cur.PC);
            end;
          end;
        OP_COUNTER_INIT:
          begin
            Cur.Counters[Instr.X] := 0;
            Cur.IterStarts[Instr.X] := -1;
            Inc(Cur.PC);
          end;
        OP_REPEAT_LOOP:
          begin
            Cnt := Cur.Counters[Instr.X];
            if Cnt < Instr.MinRep then
            begin
              Cur.Counters[Instr.X] := Integer(Cnt + 1);
              Cur.IterStarts[Instr.X] := Cur.SP;
              Cur.PC := Instr.Y;
            end
            else if (Cur.IterStarts[Instr.X] >= 0) and
              (Cur.SP = Cur.IterStarts[Instr.X]) then
              Cur.PC := Instr.Z
            else if Instr.Greedy then
            begin
              if Cnt < Instr.MaxRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].PC := Instr.Z;
                Cur.Counters[Instr.X] := Integer(Cnt + 1);
                Cur.IterStarts[Instr.X] := Cur.SP;
                Cur.PC := Instr.Y;
              end
              else
                Cur.PC := Instr.Z;
            end
            else
            begin
              if Cnt < Instr.MaxRep then
              begin
                PushState(Cur);
                Stack[StackLen - 1].Counters[Instr.X] := Integer(Cnt + 1);
                Stack[StackLen - 1].IterStarts[Instr.X] := Cur.SP;
                Stack[StackLen - 1].PC := Instr.Y;
              end;
              Cur.PC := Instr.Z;
            end;
          end;
        OP_ATOMIC_BEGIN:
          begin
            SetLength(Cur.AtomStack, Length(Cur.AtomStack) + 1);
            Cur.AtomStack[High(Cur.AtomStack)] := StackLen;
            Inc(Cur.PC);
          end;
        OP_ATOMIC_END:
          begin
            if Length(Cur.AtomStack) > 0 then
            begin
              StackLen := Cur.AtomStack[High(Cur.AtomStack)];
              SetLength(Cur.AtomStack, Length(Cur.AtomStack) - 1);
            end;
            Inc(Cur.PC);
          end;
        OP_ASSERT, OP_ASSERT_NOT:
          begin
            AttemptSaves := CloneInts(Cur.Saves);
            AttemptLastGroup := Cur.LastGroup;
            if Instr.X >= 0 then
            begin
              Ok := ReVMMatchRange(Prog, Subject, Instr.Y, Instr.Ch,
                Cur.SP, Limit, RealLength, False, False, AttemptSaves, AttemptEnd,
                AttemptLastGroup);
            end
            else
            begin
              if Cur.SP - Instr.Z < 0 then
                Ok := False
              else
              begin
                Ok := ReVMMatchRange(Prog, Subject, Instr.Y, Instr.Ch,
                  Cur.SP - Instr.Z, Limit, RealLength, False, False, AttemptSaves,
                  AttemptEnd, AttemptLastGroup) and (AttemptEnd = Cur.SP);
              end;
            end;
            if Instr.Op = OP_ASSERT then
            begin
              if Ok then
              begin
                Cur.Saves := AttemptSaves;
                Cur.LastGroup := AttemptLastGroup;
                Cur.PC := Instr.Ch + 1;
              end
              else
                Failed := True;
            end
            else
            begin
              if not Ok then
                Cur.PC := Instr.Ch + 1
              else
                Failed := True;
            end;
          end;
      else
        Failed := True;
      end;
      if Failed then
        Break;
    end;
    if StackLen = 0 then
      Exit(False);
    Dec(StackLen);
    Cur := Stack[StackLen];
    if Cur.Kind = 1 then
    begin
      Cand := Cur.RepNext;
      NextN := Cand + Cur.RepStep;
      if ((Cur.RepStep > 0) and (NextN <= Cur.RepBound)) or
        ((Cur.RepStep < 0) and (NextN >= Cur.RepBound)) then
      begin
        PushState(Cur);
        Stack[StackLen - 1].RepNext := NextN;
      end;
      Cur.Kind := 0;
      Cur.SP := Cur.RepStart + Integer(Cand);
      Cur.PC := Cur.RepExit;
    end;
  end;
end;

end.
