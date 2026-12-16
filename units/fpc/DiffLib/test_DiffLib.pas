program test_DiffLib;

{ Console test runner for DiffLib. Goldens from real CPython 3.12
  difflib on 2026-12-10 (differential: 987 cases, 0 mismatches;
  includes docstring examples); since 2026-12-16 also the goldens of
  difflib_goldens.inc, recorded from CPython 3.12.13 by
  src/difflib_goldens.py. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, DiffLib, Json;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

function Near(A, B: Double): Boolean;
begin
  Result := Abs(A - B) < 1e-12;
end;

{ ---- CPython goldens (src/difflib_goldens.py) ---------------------- }

{$I difflib_goldens.inc}

{ json.dumps of a UTF-8 string (ensure_ascii: \uXXXX, surrogate pairs) }
function JStr(const S: string): string;
var
  I, N, K: Integer;
  CP: LongWord;
  B: Byte;
begin
  Result := '"';
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if B < $80 then
    begin
      case Chr(B) of
        '"': Result := Result + '\"';
        '\': Result := Result + '\\';
        #10: Result := Result + '\n';
        #13: Result := Result + '\r';
        #9: Result := Result + '\t';
        #8: Result := Result + '\b';
        #12: Result := Result + '\f';
      else
        if B < 32 then
          Result := Result + '\u' + LowerCase(IntToHex(B, 4))
        else
          Result := Result + Chr(B);
      end;
      Inc(I);
      Continue;
    end;
    if (B and $E0) = $C0 then begin N := 2; CP := B and $1F; end
    else if (B and $F0) = $E0 then begin N := 3; CP := B and $0F; end
    else begin N := 4; CP := B and $07; end;
    for K := I + 1 to I + N - 1 do
      CP := (CP shl 6) or (Ord(S[K]) and $3F);
    Inc(I, N);
    if CP >= $10000 then
    begin
      Dec(CP, $10000);
      Result := Result + '\u' + LowerCase(IntToHex($D800 + (CP shr 10), 4)) +
        '\u' + LowerCase(IntToHex($DC00 + (CP and $3FF), 4));
    end
    else
      Result := Result + '\u' + LowerCase(IntToHex(CP, 4));
  end;
  Result := Result + '"';
end;

function JStrs(const A: array of string): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + JStr(A[I]);
  end;
  Result := Result + ']';
end;

function JBool(B: Boolean): string;
begin
  if B then Result := 'true' else Result := 'false';
end;

function HexField(const F: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to (Length(F) - 1) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(F, 2 * I, 2)));
end;

function ListField(const F: string): TStringArray;
var
  I: Integer;
begin
  if F = '-' then
    Exit(nil);
  Result := F.Split([',']);
  for I := 0 to High(Result) do
    Result[I] := HexField(Result[I]);
end;

function JunkField(const F: string): TJunkFunc;
begin
  if F = 'L' then
    Result := @IsLineJunk
  else if F = 'C' then
    Result := @IsCharJunk
  else
    Result := nil;
end;

function RunDiffCase(const CaseStr: string): string;
var
  F: TStringArray;
  Op, S: string;
  H: THtmlDiff;
  SM: TSequenceMatcher;
  Ops: TOpCodeArray;
  Blocks: TMatchArray;
  I: Integer;
  A, B: TStringArray;
begin
  F := CaseStr.Split(['|']);
  Op := F[0];
  THtmlDiff.DefaultPrefix := 0;
  try
    if Op = 'ndiff' then
      Result := JStrs(NDiff(ListField(F[1]), ListField(F[2]),
        JunkField(F[3]), JunkField(F[4])))
    else if Op = 'restore' then
      Result := JStrs(Restore(ListField(F[1]), StrToInt(F[2])))
    else if Op = 'unified' then
      Result := JStrs(UnifiedDiff(ListField(F[1]), ListField(F[2]),
        HexField(F[3]), HexField(F[4]), HexField(F[5]), HexField(F[6]),
        StrToInt(F[7]), HexField(F[8])))
    else if Op = 'context' then
      Result := JStrs(ContextDiff(ListField(F[1]), ListField(F[2]),
        HexField(F[3]), HexField(F[4]), HexField(F[5]), HexField(F[6]),
        StrToInt(F[7]), HexField(F[8])))
    else if (Op = 'table') or (Op = 'file') then
    begin
      H := THtmlDiff.Create(StrToInt(F[1]), StrToInt(F[2]), JunkField(F[3]),
        JunkField(F[4]));
      try
        if Op = 'table' then
          Result := JStr(H.MakeTable(ListField(F[5]), ListField(F[6]),
            HexField(F[7]), HexField(F[8]), F[9] = '1', StrToInt(F[10])))
        else
          Result := JStr(H.MakeFile(ListField(F[5]), ListField(F[6]),
            HexField(F[7]), HexField(F[8]), F[9] = '1', StrToInt(F[10]),
            HexField(F[11])));
      finally
        H.Free;
      end;
    end
    else if Op = 'table2' then
    begin
      H := THtmlDiff.Create;
      try
        A := ListField(F[1]);
        B := ListField(F[2]);
        S := H.MakeTable(A, B);
        Result := JStr(S + '|' + H.MakeTable(B, A, '', '', True));
      finally
        H.Free;
      end;
    end
    else if Op = 'sm' then
    begin
      SM := TSequenceMatcher.CreateStr(HexField(F[1]), HexField(F[2]),
        JunkField(F[3]), F[4] = '1');
      try
        Result := '[' + PythonFloatRepr(SM.Ratio) + ',' +
          PythonFloatRepr(SM.QuickRatio) + ',' +
          PythonFloatRepr(SM.RealQuickRatio) + ',[';
        Ops := SM.GetOpCodes;
        for I := 0 to High(Ops) do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + Format('[%s,%d,%d,%d,%d]', [JStr(Ops[I].Tag),
            Ops[I].I1, Ops[I].I2, Ops[I].J1, Ops[I].J2]);
        end;
        Result := Result + '],[';
        Blocks := SM.GetMatchingBlocks;
        for I := 0 to High(Blocks) do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + Format('[%d,%d,%d]', [Blocks[I].A, Blocks[I].B,
            Blocks[I].Size]);
        end;
        Result := Result + ']]';
      finally
        SM.Free;
      end;
    end
    else if Op = 'close' then
      Result := JStrs(GetCloseMatches(HexField(F[1]), ListField(F[2]),
        StrToInt(F[3]), StrToInt(F[4]) / 100))
    else if Op = 'linejunk' then
      Result := JBool(IsLineJunk(HexField(F[1])))
    else if Op = 'charjunk' then
      Result := JBool(IsCharJunk(HexField(F[1])))
    else
      raise Exception.Create('bad op ' + Op);
  except
    on E: EDiffLibLookupError do
      Result := 'E:LookupError:' + E.Message;
    on E: EDiffLibError do
      Result := 'E:ValueError:' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I, Shown: Integer;
  Got: string;
begin
  Shown := 0;
  for I := 0 to DiffLibCaseCount - 1 do
  begin
    Got := RunDiffCase(DiffLibCases[I]);
    Check(Got = DiffLibExpected[I], Format('golden %d', [I]));
    if (Got <> DiffLibExpected[I]) and (Shown < 10) then
    begin
      Inc(Shown);
      WriteLn('  case: ', Copy(DiffLibCases[I], 1, 300));
      WriteLn('  want: ', Copy(DiffLibExpected[I], 1, 600));
      WriteLn('  got:  ', Copy(Got, 1, 600));
    end;
  end;
end;

var
  M: TSequenceMatcher;
  LM: TMatchRec;
  Blocks: TMatchArray;
  Codes: TOpCodeArray;
  Groups: TGroupedOpCodes;
  Lines: TStringArray;
  A, B: TStringArray;
  I: Integer;

begin
  PassCount := 0;
  FailCount := 0;

  { docstring: ratio/quick/real_quick }
  M := TSequenceMatcher.CreateStr('abcd', 'bcde');
  Check(Near(M.Ratio, 0.75), 'ratio abcd/bcde golden');
  Check(Near(M.QuickRatio, 0.75), 'quick_ratio golden');
  Check(Near(M.RealQuickRatio, 1.0), 'real_quick_ratio golden');
  M.Free;

  { docstring: find_longest_match }
  M := TSequenceMatcher.CreateStr(' abcd', 'abcd abcd');
  LM := M.FindLongestMatch(0, 5, 0, 9);
  Check((LM.A = 0) and (LM.B = 4) and (LM.Size = 5), 'find_longest_match golden');
  M.Free;

  M := TSequenceMatcher.CreateStr('ab', 'c');
  LM := M.FindLongestMatch(0, 2, 0, 1);
  Check((LM.A = 0) and (LM.B = 0) and (LM.Size = 0), 'find_longest_match empty golden');
  M.Free;

  { docstring: matching blocks }
  M := TSequenceMatcher.CreateStr('abxcd', 'abcd');
  Blocks := M.GetMatchingBlocks;
  Check(Length(Blocks) = 3, 'matching blocks count');
  Check((Blocks[0].A = 0) and (Blocks[0].B = 0) and (Blocks[0].Size = 2), 'block 0 golden');
  Check((Blocks[1].A = 3) and (Blocks[1].B = 2) and (Blocks[1].Size = 2), 'block 1 golden');
  Check((Blocks[2].A = 5) and (Blocks[2].B = 4) and (Blocks[2].Size = 0), 'block sentinel golden');
  M.Free;

  { docstring: opcodes }
  M := TSequenceMatcher.CreateStr('qabxcd', 'abycdf');
  Codes := M.GetOpCodes;
  Check(Length(Codes) = 5, 'opcodes count');
  Check((Codes[0].Tag = 'delete') and (Codes[0].I1 = 0) and (Codes[0].I2 = 1), 'opcode delete golden');
  Check((Codes[1].Tag = 'equal') and (Codes[1].I1 = 1) and (Codes[1].I2 = 3), 'opcode equal golden');
  Check((Codes[2].Tag = 'replace') and (Codes[2].I1 = 3) and (Codes[2].I2 = 4) and
        (Codes[2].J1 = 2) and (Codes[2].J2 = 3), 'opcode replace golden');
  Check((Codes[4].Tag = 'insert') and (Codes[4].J1 = 5) and (Codes[4].J2 = 6), 'opcode insert golden');
  M.Free;

  { lines mode + grouped opcodes (docstring example shape) }
  SetLength(A, 10);
  SetLength(B, 10);
  for I := 0 to 9 do
  begin
    A[I] := IntToStr(I + 1);
    B[I] := IntToStr(I + 1);
  end;
  B[4] := '5x';
  M := TSequenceMatcher.Create(A, B);
  Groups := M.GetGroupedOpCodes(3);
  Check(Length(Groups) = 1, 'grouped single group');
  Check(Near(M.Ratio, 0.9), 'lines ratio golden');
  M.Free;

  { unified_diff docstring example }
  Lines := UnifiedDiff(['one', 'two', 'three', 'four'], ['zero', 'one', 'tree', 'four'],
    'Original', 'Current', '2005-01-26 23:30:50', '2010-04-02 10:20:52', 3, '');
  Check(Length(Lines) = 9, 'unified lines count');
  Check(Lines[0] = '--- Original' + #9 + '2005-01-26 23:30:50', 'unified from header');
  Check(Lines[1] = '+++ Current' + #9 + '2010-04-02 10:20:52', 'unified to header');
  Check(Lines[2] = '@@ -1,4 +1,4 @@', 'unified hunk header');
  Check(Lines[3] = '+zero', 'unified insert line');
  Check(Lines[4] = ' one', 'unified context line');
  Check(Lines[5] = '-two', 'unified delete line');
  Check(Lines[6] = '-three', 'unified delete line 2');
  Check(Lines[7] = '+tree', 'unified replace line');
  Check(Lines[8] = ' four', 'unified trailing context');

  { identical inputs: no output }
  Lines := UnifiedDiff(['x'], ['x'], 'a', 'b');
  Check(Length(Lines) = 0, 'unified identical empty');

  { get_close_matches docstring examples }
  Lines := GetCloseMatches('appel', ['ape', 'apple', 'peach', 'puppy'], 3, 0.6);
  Check(Length(Lines) = 2, 'close matches count');
  Check(Lines[0] = 'apple', 'close matches first');
  Check(Lines[1] = 'ape', 'close matches second');
  Lines := GetCloseMatches('wheel', ['while', 'whale', 'other'], 3, 0.6);
  Check((Length(Lines) = 2) and (Lines[0] = 'while'), 'close wheel');

  { junk predicate }
  M := TSequenceMatcher.CreateStr(' abcd', 'abcd abcd', @IsCharJunk);
  LM := M.FindLongestMatch(0, 5, 0, 9);
  Check((LM.A = 1) and (LM.B = 0) and (LM.Size = 4), 'find_longest_match junk golden');
  M.Free;
  Check(IsCharJunk(' '), 'char junk space');
  Check(IsCharJunk(#9), 'char junk tab');
  Check(not IsCharJunk(#10), 'char junk newline false');
  Check(not IsCharJunk('x'), 'char junk x false');

  { errors }
  try
    GetCloseMatches('x', ['y'], 0, 0.6);
    Check(False, 'close n=0 raises (no exception)');
  except
    on E: EDiffLibError do
      Check(True, 'close n=0 raises');
  end;

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
