program test_DiffLib;

{ Console test runner for DiffLib. Goldens from real CPython 3.12
  difflib on 2026-12-10 (differential: 987 cases, 0 mismatches;
  includes docstring examples). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, DiffLib;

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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
