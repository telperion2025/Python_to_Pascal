program test_GraphLib;

{ Console test runner for GraphLib. Expected values from real
  CPython 3.12 graphlib output on 2026-12-11 (operation sequences
  run under CPython 3.12; orders and error messages transcribed).
  Since 2026-12-17 graphlib_goldens.inc (src/graphlib_goldens.py,
  recorded from CPython 3.12.13) drives random add/prepare/get_ready/
  is_active/done/static_order scripts on str and int nodes, including
  every ValueError and CycleError path, plus repr() of random strings;
  TestGoldens checks them all. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, GraphLib;

{$I graphlib_goldens.inc}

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function JoinArr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + A[I];
  end;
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

{ --- CPython-recorded goldens (graphlib_goldens.inc) --- }

function HexStr(const F: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to (Length(F) - 1) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(F, 2 * I, 2)));
end;

function ParseStrNode(const F: string): string;
begin
  Result := HexStr(F);
end;

function ParseIntNode(const F: string): Int64;
begin
  Result := StrToInt64(F);
end;

type
  generic TScriptRunner<T> = class
  type
    TSorter = specialize TTopologicalSorterG<T>;
    TParse = function(const F: string): T;
    TNodes = array of T;
  public
    class function Nodes(const F: string; Parse: TParse): TNodes;
    class function OutNodes(S: TSorter; const A: array of T): string;
    class function Run(S: TSorter; const Script: string;
      Parse: TParse): string;
  end;

class function TScriptRunner.Nodes(const F: string; Parse: TParse): TNodes;
var
  P: TStringArray;
  I: Integer;
begin
  Result := nil;
  if F = '' then
    Exit;
  P := F.Split([',']);
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := Parse(P[I]);
end;

class function TScriptRunner.OutNodes(S: TSorter; const A: array of T): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + S.NodeReprOf(A[I]);
  end;
  Result := Result + ']';
end;

class function TScriptRunner.Run(S: TSorter; const Script: string;
  Parse: TParse): string;
var
  Ops: TStringArray;
  I, Eq: Integer;
  Op, Tok: string;
begin
  Result := '';
  Ops := Script.Split([';']);
  for I := 0 to High(Ops) do
  begin
    Op := Ops[I];
    try
      Tok := '_';
      case Op[1] of
        'A':
          begin
            Eq := Pos('=', Op);
            S.Add(Parse(Copy(Op, 2, Eq - 2)),
              Nodes(Copy(Op, Eq + 1, MaxInt), Parse));
          end;
        'P': S.Prepare;
        'G': Tok := OutNodes(S, S.GetReady);
        'I': if S.IsActive then Tok := 'T' else Tok := 'F';
        'D': S.Done(Nodes(Copy(Op, 2, MaxInt), Parse));
        'S': Tok := OutNodes(S, S.StaticOrder);
      else
        raise Exception.Create('unknown op ' + Op);
      end;
    except
      on E: EGraphlibCycleError do
        Tok := 'E:CycleError:' + E.Message + ':' +
          OutNodes(S, TSorter.TCycleError(E).Cycle);
      on E: EGraphlibError do
        Tok := 'E:ValueError:' + E.Message;
    end;
    if I > 0 then
      Result := Result + ' ';
    Result := Result + Tok;
  end;
end;

type
  TStrRunner = specialize TScriptRunner<string>;
  TIntRunner = specialize TScriptRunner<Int64>;

function RunGraphlibCase(const C: string): string;
var
  Kind, Body: string;
  SS: TStrTopologicalSorter;
  SI: TIntTopologicalSorter;
begin
  Kind := Copy(C, 1, 1);
  Body := Copy(C, 3, MaxInt);
  if Kind = 'r' then
    Result := StrNodeRepr(HexStr(Body))
  else if Kind = 's' then
  begin
    SS := TStrTopologicalSorter.Create(@StrNodeHash, @StrNodeEqual,
      @StrNodeRepr);
    try
      Result := TStrRunner.Run(SS, Body, @ParseStrNode);
    finally
      SS.Free;
    end;
  end
  else
  begin
    SI := TIntTopologicalSorter.Create(@IntNodeHash, @IntNodeEqual,
      @IntNodeRepr);
    try
      Result := TIntRunner.Run(SI, Body, @ParseIntNode);
    finally
      SI.Free;
    end;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to GraphlibCaseCount - 1 do
  begin
    Got := RunGraphlibCase(GraphlibCases[I]);
    if (Got <> GraphlibExpected[I]) then
    begin
      Inc(Bad);
      if Bad <= 10 then
        WriteLn('golden ', I, ': ', Copy(GraphlibCases[I], 1, 160), LineEnding,
          '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(GraphlibExpected[I], 1, 300));
    end;
    Check(Got = GraphlibExpected[I], 'graphlib golden ' + IntToStr(I));
  end;
end;

var
  G: TTopologicalSorter;
  NArr: TStringArray;
  PArr: array of TStringArray;
  Got: TStringArray;
  EMsg: string;
  ECycle: TStringArray;
  Caught: Boolean;

begin
  PassCount := 0;
  FailCount := 0;

  { empty graph }
  G := TTopologicalSorter.Create;
  G.Prepare;
  CheckStr('', JoinArr(G.GetReady), 'empty get_ready golden');
  Check(not G.IsActive, 'empty is_active golden');
  G.Free;
  G := TTopologicalSorter.Create;
  CheckStr('', JoinArr(G.StaticOrder), 'empty static_order golden');
  G.Free;

  { constructor graph, chain }
  SetLength(NArr, 3);
  NArr[0] := 'a'; NArr[1] := 'b'; NArr[2] := 'c';
  SetLength(PArr, 3);
  PArr[0] := SA([]);
  PArr[1] := SA(['a']);
  PArr[2] := SA(['b']);
  G := TTopologicalSorter.CreateFromGraph(NArr, PArr);
  CheckStr('a,b,c', JoinArr(G.StaticOrder), 'ctor chain static golden');
  G.Free;

  { constructor insertion order: b first, a via predecessor }
  SetLength(NArr, 3);
  NArr[0] := 'b'; NArr[1] := 'a'; NArr[2] := 'c';
  SetLength(PArr, 3);
  PArr[0] := SA(['a']);
  PArr[1] := SA([]);
  PArr[2] := SA(['b']);
  G := TTopologicalSorter.CreateFromGraph(NArr, PArr);
  CheckStr('a,b,c', JoinArr(G.StaticOrder), 'ctor order static golden');
  G.Free;

  { diamond batches }
  G := TTopologicalSorter.Create;
  G.Add('a', []);
  G.Add('b', ['a']);
  G.Add('c', ['a']);
  G.Add('d', ['b', 'c']);
  G.Prepare;
  CheckStr('a', JoinArr(G.GetReady), 'diamond ready1 golden');
  G.Done(['a']);
  CheckStr('b,c', JoinArr(G.GetReady), 'diamond ready2 golden');
  G.Done(['b']);
  CheckStr('', JoinArr(G.GetReady), 'diamond ready3 golden');
  Check(G.IsActive, 'diamond still active golden');
  G.Done(['c']);
  CheckStr('d', JoinArr(G.GetReady), 'diamond ready4 golden');
  G.Done(['d']);
  Check(not G.IsActive, 'diamond inactive at end golden');
  CheckStr('', JoinArr(G.GetReady), 'diamond exhausted golden');
  G.Free;

  { roots keep insertion order }
  G := TTopologicalSorter.Create;
  G.Add('c', []);
  G.Add('a', []);
  G.Add('b', []);
  G.Prepare;
  CheckStr('c,a,b', JoinArr(G.GetReady), 'roots order golden');
  Check(G.Active, 'active property golden');
  G.Free;

  { duplicate predecessor counts twice, done decrements twice }
  G := TTopologicalSorter.Create;
  G.Add('x', ['a', 'a']);
  G.Prepare;
  CheckStr('a', JoinArr(G.GetReady), 'dup pred ready1 golden');
  G.Done(['a']);
  CheckStr('x', JoinArr(G.GetReady), 'dup pred ready2 golden');
  G.Free;

  { repeated add unions dependencies }
  G := TTopologicalSorter.Create;
  G.Add('b', ['a']);
  G.Add('b', ['c']);
  G.Prepare;
  CheckStr('a,c', JoinArr(G.GetReady), 'union ready golden');
  G.Done(['a', 'c']);
  CheckStr('b', JoinArr(G.GetReady), 'union ready2 golden');
  G.Free;

  { errors before prepare }
  G := TTopologicalSorter.Create;
  Caught := False; EMsg := '';
  try
    Got := G.GetReady;
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'get_ready before prepare raises golden');
  CheckStr('prepare() must be called first', EMsg, 'get_ready msg golden');
  Caught := False; EMsg := '';
  try
    if G.IsActive then ;
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'is_active before prepare raises golden');
  CheckStr('prepare() must be called first', EMsg, 'is_active msg golden');
  Caught := False; EMsg := '';
  try
    G.Done(['a']);
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'done before prepare raises golden');
  CheckStr('prepare() must be called first', EMsg, 'done msg golden');
  G.Free;

  { errors after prepare }
  G := TTopologicalSorter.Create;
  G.Add('a', []);
  G.Prepare;
  Caught := False; EMsg := '';
  try
    G.Add('b', []);
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'add after prepare raises golden');
  CheckStr('Nodes cannot be added after a call to prepare()', EMsg,
    'add after prepare msg golden');
  Caught := False; EMsg := '';
  try
    G.Prepare;
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'prepare twice raises golden');
  CheckStr('cannot prepare() more than once', EMsg, 'prepare twice msg golden');
  Caught := False; EMsg := '';
  try
    G.Done(['zz']);
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'done unknown raises golden');
  CheckStr('node ''zz'' was not added using add()', EMsg, 'done unknown msg golden');
  G.Free;

  { done not passed out / already done }
  G := TTopologicalSorter.Create;
  G.Add('a', []);
  G.Add('b', ['a']);
  G.Prepare;
  Caught := False; EMsg := '';
  try
    G.Done(['b']);
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'done not ready raises golden');
  CheckStr('node ''b'' was not passed out (still not ready)', EMsg,
    'done not ready msg golden');
  Got := G.GetReady;
  G.Done(Got);
  Caught := False; EMsg := '';
  try
    G.Done(['a']);
  except
    on E: EGraphlibError do begin Caught := True; EMsg := E.Message; end;
  end;
  Check(Caught, 'done twice raises golden');
  CheckStr('node ''a'' was already marked done', EMsg, 'done twice msg golden');
  G.Free;

  { self cycle }
  G := TTopologicalSorter.Create;
  G.Add('a', ['a']);
  Caught := False; EMsg := ''; ECycle := nil;
  try
    G.Prepare;
  except
    on E: EGraphlibCycleError do
    begin Caught := True; EMsg := E.Message; ECycle := E.CycleNodes; end;
  end;
  Check(Caught, 'self cycle raises golden');
  CheckStr('nodes are in a cycle', EMsg, 'self cycle msg golden');
  CheckStr('a,a', JoinArr(ECycle), 'self cycle nodes golden');
  CheckStr('', JoinArr(G.GetReady), 'self cycle ready golden');
  Check(not G.IsActive, 'self cycle inactive golden');
  G.Free;

  { three-node cycle via static_order }
  SetLength(NArr, 3);
  NArr[0] := 'a'; NArr[1] := 'b'; NArr[2] := 'c';
  SetLength(PArr, 3);
  PArr[0] := SA(['c']);
  PArr[1] := SA(['a']);
  PArr[2] := SA(['b']);
  G := TTopologicalSorter.CreateFromGraph(NArr, PArr);
  Caught := False; EMsg := ''; ECycle := nil;
  try
    Got := G.StaticOrder;
  except
    on E: EGraphlibCycleError do
    begin Caught := True; EMsg := E.Message; ECycle := E.CycleNodes; end;
  end;
  Check(Caught, 'cycle3 raises golden');
  CheckStr('a,b,c,a', JoinArr(ECycle), 'cycle3 nodes golden');
  G.Free;

  { partial progress despite cycle in another component }
  SetLength(NArr, 3);
  NArr[0] := 'a'; NArr[1] := 'b'; NArr[2] := 'c';
  SetLength(PArr, 3);
  PArr[0] := SA([]);
  PArr[1] := SA(['c']);
  PArr[2] := SA(['b']);
  G := TTopologicalSorter.CreateFromGraph(NArr, PArr);
  Caught := False; ECycle := nil;
  try
    G.Prepare;
  except
    on E: EGraphlibCycleError do
    begin Caught := True; ECycle := E.CycleNodes; end;
  end;
  Check(Caught, 'partial cycle raises golden');
  CheckStr('b,c,b', JoinArr(ECycle), 'partial cycle nodes golden');
  CheckStr('a', JoinArr(G.GetReady), 'partial ready after cycle golden');
  G.Done(['a']);
  CheckStr('', JoinArr(G.GetReady), 'partial exhausted golden');
  Check(not G.IsActive, 'partial inactive golden');
  G.Free;

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
