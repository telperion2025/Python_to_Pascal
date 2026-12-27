program test_ReprLib;

{ Console test runner for ReprLib. Expected values from
  real CPython 3.12 reprlib probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  Classes, SysUtils, PyTypes, Json, Pickle, ReprLib, ZoneInfo,
  DateTimePickle;

{$I reprlib_goldens.inc}
{$I objects_goldens.inc}

var
  { a directory with the zones of the goldens }
  ZoneDir: string;
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  R: TRepr;
  Arr: array of TJsonValue;
  I: Integer;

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

{ ---- CPython 3.12.13 goldens over the full value model
  (src/reprlib_goldens.py): the value arrives pickled. ---- }

function FromHex(const H: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(H, 2 * I + 1, 2));
end;

{$I objects_build.inc}

function RunReprCase(const C: string): string;
var
  J, Lim, Ind: TJsonValue;
  V: TPickleValue;
  Rp: TRepr;
begin
  J := JsonParse(C);
  if High(J.Keys) = 0 then
    { repr() itself }
    Exit(ReprLib.PyValueRepr(BuildObject(JsonGet(J, 'v'))));
  if J.Keys[0] = 'v' then
    V := BuildObject(JsonGet(J, 'v'))
  else
    V := PickleLoads(FromHex(JsonGet(J, 'p').StringValue));
  Lim := JsonGet(J, 'c');
  Rp := TRepr.Create(Lim.Items[0].IntValue, Lim.Items[1].IntValue,
    Lim.Items[2].IntValue, Lim.Items[3].IntValue, Lim.Items[4].IntValue,
    Lim.Items[5].IntValue, Lim.Items[6].IntValue, Lim.Items[7].IntValue,
    Lim.Items[8].IntValue, Lim.Items[9].IntValue, Lim.Items[10].IntValue,
    JsonGet(J, 'f').StringValue);
  try
    Ind := JsonGet(J, 'i');
    case Ind.Kind of
      jkString:
        begin
          Rp.IndentMode := imText;
          Rp.IndentText := Ind.StringValue;
        end;
      jkNumber: Rp.SetIndentInt(Ind.IntValue);
    else
      Rp.IndentMode := imNone;
    end;
    try
      Result := Rp.Repr(V);
    except
      on E: EReprError do
        Result := 'E:ValueError:' + E.Message;
    end;
  finally
    Rp.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to ReprCaseCount - 1 do
  begin
    Got := RunReprCase(ReprCases[I]);
    if Got <> ReprExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 20 then
        WriteLn('golden ', I, ': ', Copy(ReprCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 400), LineEnding,
          '  expected ', Copy(ReprExpected[I], 1, 400));
    end;
    Check(Got = ReprExpected[I], 'reprlib golden ' + IntToStr(I));
  end;
end;

{ the collection types (src/reprlib_objects_goldens.py) }
procedure TestObjects;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to ReprObjCount - 1 do
  begin
    Got := RunReprCase(ReprObjCases[I]);
    if Got <> ReprObjExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 12 then
        WriteLn('object ', I, ': ', Copy(ReprObjCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 700), LineEnding,
          '  expected ', Copy(ReprObjExpected[I], 1, 700));
    end;
    Check(Got = ReprObjExpected[I], 'reprlib object ' + IntToStr(I));
  end;
end;

function RangeList(N: Integer): TJsonValue;
var
  I: Integer;
begin
  Result := JsonArray([]);
  for I := 0 to N - 1 do
  begin
    SetLength(Result.Items, Length(Result.Items) + 1);
    Result.Items[High(Result.Items)] := JsonInt(I);
  end;
end;

{ ---- recursive_repr: the texts are what CPython 3.12 gives for the same
  class with a list of children ---- }

type
  TNode = class
    Name: string;
    Children: array of TNode;
    constructor Create(const AName: string);
    procedure Add(Child: TNode);
  end;

  TReprThread = class(TThread)
  public
    Node: TNode;
    Text: string;
    procedure Execute; override;
  end;

var
  NodeRepr: TRecursiveRepr;

constructor TNode.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
end;

procedure TNode.Add(Child: TNode);
begin
  SetLength(Children, Length(Children) + 1);
  Children[High(Children)] := Child;
end;

function ReprOfNode(Obj: TObject): string;
var
  I: Integer;
begin
  if TNode(Obj).Name = 'bad' then
    raise Exception.Create('no repr');
  Result := '<' + TNode(Obj).Name;
  for I := 0 to High(TNode(Obj).Children) do
    Result := Result + ', ' + NodeRepr.Repr(TNode(Obj).Children[I]);
  Result := Result + '>';
end;

procedure TReprThread.Execute;
var
  I: Integer;
begin
  { each thread has its own running calls }
  for I := 1 to 2000 do
  begin
    Text := NodeRepr.Repr(Node);
    if Text <> '<a, <b, +++>, <c, <b, +++>, <c>>>' then
      Exit;
  end;
end;

procedure TestRecursiveRepr;
var
  A, B, C, D, Bad: TNode;
  Threads: array[0..3] of TReprThread;
  I: Integer;
  Msg: string;
begin
  NodeRepr := TRecursiveRepr.Create(@ReprOfNode);
  A := TNode.Create('a');
  CheckStr('<a>', NodeRepr.Repr(A), 'recursive_repr alone');
  A.Add(A);
  A.Add(A);
  CheckStr('<a, ..., ...>', NodeRepr.Repr(A), 'recursive_repr of itself');
  NodeRepr.Free;
  { a circle, and a child that stands at two places }
  NodeRepr := TRecursiveRepr.Create(@ReprOfNode, '+++');
  CheckStr('+++', NodeRepr.FillValue, 'recursive_repr fillvalue');
  A.Children := nil;
  B := TNode.Create('b');
  C := TNode.Create('c');
  D := TNode.Create('c');
  A.Add(B);
  B.Add(A);
  A.Add(C);
  C.Add(B);
  C.Add(D);
  CheckStr('<a, <b, +++>, <c, <b, +++>, <c>>>', NodeRepr.Repr(A),
    'recursive_repr of a circle');
  CheckStr('<b, <a, +++, <c, +++, <c>>>>', NodeRepr.Repr(B),
    'recursive_repr from another node');
  { after an error the objects are free again }
  Bad := TNode.Create('bad');
  D.Add(Bad);
  Msg := '';
  try
    NodeRepr.Repr(A);
  except
    on E: Exception do
      Msg := E.Message;
  end;
  CheckStr('no repr', Msg, 'recursive_repr error');
  D.Children := nil;
  CheckStr('<a, <b, +++>, <c, <b, +++>, <c>>>', NodeRepr.Repr(A),
    'recursive_repr after an error');
  for I := 0 to High(Threads) do
  begin
    Threads[I] := TReprThread.Create(True);
    Threads[I].Node := A;
  end;
  for I := 0 to High(Threads) do
    Threads[I].Start;
  for I := 0 to High(Threads) do
  begin
    Threads[I].WaitFor;
    CheckStr('<a, <b, +++>, <c, <b, +++>, <c>>>', Threads[I].Text,
      'recursive_repr in threads');
    Threads[I].Free;
  end;
  NodeRepr.Free;
  A.Free;
  B.Free;
  C.Free;
  D.Free;
  Bad.Free;
end;

procedure MakeZones;
var
  I, J: Integer;
  Name: string;
  Data: TByteArray;
  F: TFileStream;
begin
  ZoneDir := GetTempDir(False) + 'reprlib' + IntToStr(GetProcessID);
  for I := 0 to High(ReprZones) do
  begin
    Name := ZoneDir + '/' + ReprZones[I, 0];
    ForceDirectories(ExtractFileDir(Name));
    Data := nil;
    SetLength(Data, Length(ReprZones[I, 1]) div 2);
    for J := 0 to High(Data) do
      Data[J] := StrToInt('$' + Copy(ReprZones[I, 1], 2 * J + 1, 2));
    F := TFileStream.Create(Name, fmCreate);
    F.WriteBuffer(Data[0], Length(Data));
    F.Free;
  end;
  ZoneInfo.ZoneInfoResetTzPath([ExpandFileName(ZoneDir)]);
end;

procedure RemoveZones;
var
  I: Integer;
begin
  for I := 0 to High(ReprZones) do
  begin
    DeleteFile(ZoneDir + '/' + ReprZones[I, 0]);
    RemoveDir(ExtractFileDir(ZoneDir + '/' + ReprZones[I, 0]));
  end;
  RemoveDir(ZoneDir);
end;

procedure TestDates;
var
  A, B: TPickleValue;
  Hook: TPickleDateTimeCompare;
  Message: string;
begin
  { without the rules of the zones, two of them cannot be compared }
  A := Pickle.PickleWithZone(Pickle.PickleTime(1, 2, 3, 4),
    Pickle.PickleZoneInfo('Australia/Sydney'));
  B := Pickle.PickleWithZone(Pickle.PickleTime(1, 2, 3, 4),
    Pickle.PickleTimezone(0));
  Hook := ReprLib.DateTimeCompareHook;
  ReprLib.DateTimeCompareHook := nil;
  Message := '';
  try
    ReprLib.PyValueEq(A, B);
  except
    on E: EPyCompareError do
      Message := E.Message;
  end;
  CheckStr('comparing with a ZoneInfo needs the unit DateTimePickle',
    Message, 'without the hook');
  ReprLib.DateTimeCompareHook := Hook;
  Check(not ReprLib.PyValueEq(A, B), 'with the hook');
end;

begin
  PassCount := 0;
  FailCount := 0;
  R := TRepr.Create;

  CheckStr('[0, 1, 2, 3, 4, 5, ...]', R.Repr(RangeList(20)),
    'repr list trunc golden');
  Arr := nil;
  SetLength(Arr, 10);
  for I := 0 to 9 do
    Arr[I] := JsonInt(I * I);
  CheckStr('{''0'': 0, ''1'': 1, ''2'': 4, ''3'': 9, ...}',
    R.Repr(JsonObject(SA(['0', '1', '2', '3', '4', '5', '6', '7', '8', '9']),
      Arr)), 'repr dict trunc golden');
  CheckStr(#39 + 'xxxxxxxxxxxx...xxxxxxxxxxxxx' + #39,
    R.Repr(JsonString(StringOfChar('x', 200))), 'repr str trunc golden');
  CheckStr(#39 + 'xxxxxxxxxxxx...xxxxxxxxxxxxx' + #39,
    R.Repr(JsonString(StringOfChar('x', 30))), 'repr str exact30 golden');
  CheckStr('[[[[[1]]]]]',
    R.Repr(JsonArray([JsonArray([JsonArray([JsonArray([JsonArray([JsonInt(1)])])])])])),
    'repr nested level5 golden');
  CheckStr('[[[[[[1]]]]]]',
    R.Repr(JsonArray([JsonArray([JsonArray([JsonArray([JsonArray([JsonArray([JsonInt(1)])])])])])])),
    'repr nested level6 golden');
  CheckStr('[[[[[[[...]]]]]]]',
    R.Repr(JsonArray([JsonArray([JsonArray([JsonArray([JsonArray([JsonArray([JsonArray([JsonInt(1)])])])])])])])),
    'repr nested level7 golden');
  CheckStr('1000000000000000000',
    R.Repr(JsonInt(1000000000000000000)), 'repr int golden');
  R.MaxLong := 10;
  CheckStr('100...0000',
    R.Repr(JsonInt(1000000000000000000)), 'repr int maxtrunc golden');
  R.MaxLong := 40;
  CheckStr('2.5', R.Repr(JsonNumber(2.5)), 'repr float golden');
  CheckStr('None', R.Repr(JsonNull), 'repr none golden');
  CheckStr('True', R.Repr(JsonBool(True)), 'repr bool golden');
  CheckStr('{''a'': 2, ''b'': 1, ''c'': 3}',
    R.Repr(JsonObject(SA(['b', 'a', 'c']),
      [JsonInt(1), JsonInt(2), JsonInt(3)])), 'repr dict sorted golden');
  CheckStr('[]', R.Repr(JsonArray([])), 'repr empty list golden');
  CheckStr('{}', R.Repr(JsonObject([], [])), 'repr empty dict golden');
  CheckStr(#39 + 'hi' + #39, R.Repr(JsonString('hi')), 'repr str golden');
  CheckStr('123', R.Repr(JsonInt(123)), 'repr int golden');
  R.Free;

  { custom maxlevel }
  R := TRepr.Create(3);
  CheckStr('[[[[...]]]]',
    R.Repr(JsonArray([JsonArray([JsonArray([JsonArray([JsonInt(1)])])])])),
    'repr maxlevel3 golden');
  R.Free;

  { custom maxlist }
  R := TRepr.Create;
  R.MaxList := 3;
  CheckStr('[0, 1, 2, ...]', R.Repr(RangeList(5)), 'repr maxlist golden');
  R.Free;

  { maxlevel 0 }
  R := TRepr.Create(0);
  CheckStr('[...]', R.Repr(RangeList(2)), 'repr level0 list golden');
  CheckStr('[]', R.Repr(JsonArray([])), 'repr level0 empty golden');
  CheckStr('{...}',
    R.Repr(JsonObject(SA(['a']), [JsonInt(1)])), 'repr level0 dict golden');
  CheckStr('5', R.Repr(JsonInt(5)), 'repr level0 int golden');
  R.Free;

  { fillvalue }
  R := TRepr.Create;
  R.FillValue := '..';
  CheckStr('[0, 1, 2, 3, 4, 5, ..]', R.Repr(RangeList(10)),
    'repr fillvalue golden');
  CheckStr(#39 + 'xxxxxxxxxxxx..xxxxxxxxxxxxx' + #39,
    R.Repr(JsonString(StringOfChar('x', 50))), 'repr fillvalue str golden');
  R.Free;

  { indent string }
  R := TRepr.Create;
  R.IndentMode := imText;
  R.IndentText := '  ';
  CheckStr('[' + #10 + '  0,' + #10 + '  1,' + #10 + '  2,' + #10 + ']',
    R.Repr(RangeList(3)), 'repr indent list golden');
  CheckStr('[' + #10 + '  [' + #10 + '    1,' + #10 + '    2,' + #10 +
    '  ],' + #10 + '  [' + #10 + '    3,' + #10 + '  ],' + #10 + ']',
    R.Repr(JsonArray([JsonArray([JsonInt(1), JsonInt(2)]),
      JsonArray([JsonInt(3)])])), 'repr indent nested golden');
  R.Free;

  { indent int }
  R := TRepr.Create;
  R.SetIndentInt(2);
  CheckStr('[' + #10 + '  0,' + #10 + '  1,' + #10 + '  2,' + #10 + ']',
    R.Repr(RangeList(3)), 'repr indent int golden');
  R.Free;

  { indent empty string }
  R := TRepr.Create;
  R.IndentMode := imText;
  R.IndentText := '';
  CheckStr('[' + #10 + '0,' + #10 + '1,' + #10 + ']',
    R.Repr(RangeList(2)), 'repr indent empty golden');
  R.Free;

  { negative indent int raises at join time }
  R := TRepr.Create;
  R.SetIndentInt(-1);
  Caught := False; EMsg := '';
  try R.Repr(RangeList(2));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'repr neg indent raises golden');
  CheckStr('Repr.indent cannot be negative int (was -1)', EMsg,
    'repr neg indent msg golden');
  R.Free;

  { module-level ReprOf }
  CheckStr('[0, 1, 2, 3, 4, 5, ...]', ReprOf(RangeList(20)),
    'repr module golden');
  CheckStr(#39 + 'cafe' + #39, ReprOf(JsonString('cafe')), 'repr module str golden');

  MakeZones;
  TestGoldens;
  TestDates;
  RemoveZones;
  TestObjects;
  TestRecursiveRepr;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
