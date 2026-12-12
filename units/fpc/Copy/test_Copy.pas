program test_Copy;

{ Console test runner for Copy. Expected values from real
  CPython 3.12 copy output probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, Copy;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  Shared, V, Sh, DP, A, B, MemoVal: TJsonValue;
  Memo: TCopyMemo;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function SA(const S: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := S[I];
end;

function Dump(const V: TJsonValue): string;
begin
  Result := JsonDump(V, -1, True);
end;

begin
  PassCount := 0;
  FailCount := 0;

  { atomic values }
  CheckStr('5', Dump(CopyValue(JsonInt(5))), 'copy int');
  CheckStr('"abc"', Dump(CopyValue(JsonString('abc'))), 'copy str');
  CheckStr('null', Dump(DeepCopyValue(JsonNull)), 'deepcopy none');
  CheckStr('true', Dump(DeepCopyValue(JsonBool(True))), 'deepcopy bool');
  CheckStr('2.5', Dump(DeepCopyValue(JsonNumber(2.5))), 'deepcopy float');

  { shallow copy: equal, distinct top storage, shared nested }
  Shared := JsonArray([JsonInt(1), JsonInt(2)]);
  V := JsonArray([JsonInt(1), Shared,
    JsonObject(SA(['k']), [JsonArray([JsonInt(4)])])]);
  Sh := CopyValue(V);
  CheckStr(Dump(V), Dump(Sh), 'shallow eq');
  Check(@Sh.Items[0] <> @V.Items[0], 'shallow top distinct');
  Check(@Sh.Items[1].Items[0] = @Shared.Items[0],
    'shallow nested shared');
  Check(@Sh.Items[2].Values[0] = @V.Items[2].Values[0],
    'shallow dict value shared');

  { deep copy: equal, distinct everywhere }
  DP := DeepCopyValue(V);
  CheckStr(Dump(V), Dump(DP), 'deep eq');
  Check(@DP.Items[1].Items[0] <> @Shared.Items[0],
    'deep nested distinct');
  Check(@DP.Items[2].Values[0] <> @V.Items[2].Values[0],
    'deep dict value distinct');
  DP.Items[1].Items[0].IntValue := 99;
  Check(V.Items[1].Items[0].IntValue = 1, 'deep mutation independent');
  Check(Shared.Items[0].IntValue = 1, 'deep source untouched');

  { shared subtree identity preserved by deepcopy memo }
  V := JsonArray([Shared, Shared]);
  DP := DeepCopyValue(V);
  Check(@DP.Items[0].Items[0] = @DP.Items[1].Items[0],
    'deep shared preserved');
  Check(@DP.Items[0].Items[0] <> @Shared.Items[0],
    'deep shared is copy');

  { shared subtree through dict values }
  V := JsonObject(SA(['a', 'b']), [Shared, Shared]);
  DP := DeepCopyValue(V);
  Check(@DP.Values[0].Items[0] = @DP.Values[1].Items[0],
    'deep dict shared preserved');

  { caller-supplied memo reuse }
  Memo := TCopyMemo.Create;
  A := DeepCopyValue(Shared, Memo);
  B := DeepCopyValue(Shared, Memo);
  Check(@A.Items[0] = @B.Items[0], 'memo reuse identity');
  Check(Memo.Count >= 1, 'memo populated');
  Memo.Clear;
  Check(Memo.Count = 0, 'memo clear');
  MemoVal := DeepCopyValue(Shared, Memo);
  Check(@MemoVal.Items[0] <> @A.Items[0], 'memo after clear recopies');
  Memo.Free;

  { empty containers }
  CheckStr('[]', Dump(DeepCopyValue(JsonArray([]))), 'deepcopy empty list');
  CheckStr('{}', Dump(DeepCopyValue(JsonObject([], []))), 'deepcopy empty dict');
  CheckStr('[]', Dump(CopyValue(JsonArray([]))), 'copy empty list');

  { nested dict/list mix roundtrip equality }
  V := JsonObject(SA(['x', 'y']),
    [JsonArray([JsonInt(1), JsonArray([JsonInt(2)])]),
     JsonObject(SA(['z']), [JsonString('s')])]);
  CheckStr(Dump(V), Dump(DeepCopyValue(V)), 'deepcopy mixed eq');
  CheckStr(Dump(V), Dump(CopyValue(V)), 'copy mixed eq');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
