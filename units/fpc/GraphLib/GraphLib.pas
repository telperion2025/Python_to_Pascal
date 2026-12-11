unit GraphLib;

{ GraphLib - Free Pascal port of Python's graphlib module.

  Translated from CPython Lib/graphlib.py (3.12 branch,
  SHA 40533a4): TopologicalSorter and CycleError, transliterated
  with structure and error messages unchanged.

  Documented FPC adaptations:
    - CPython nodes are generic hashable objects; this port uses
      AnsiString nodes (insertion order preserved, as with
      CPython dict order).
    - The graph constructor takes parallel arrays (Nodes[i] has
      predecessors Preds[i]) in place of a Python dict.
    - static_order is materialized into a TStringArray (CPython
      returns a generator; preparing/cycle detection therefore
      happen on the call here, not on first iteration).
    - Node lookup is a linear scan (insertion-ordered array)
      rather than a dict; observable behavior is identical.
    - Error messages embed node names with Python repr quoting
      for strings (printable UTF-8 bytes pass through).
    - CycleError exposes the cycle (args[1] in CPython) as the
      CycleNodes field. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EGraphlibError = class(EArgumentException);

  EGraphlibCycleError = class(EGraphlibError)
  public
    CycleNodes: TStringArray;
  end;

  TTopologicalSorter = class
  private
    type
      TNodeInfo = record
        Node: string;
        NPredecessors: Integer;
        Successors: TStringArray;
      end;
  var
    FInfos: array of TNodeInfo;
    FReadyNodes: TStringArray;
    FPrepared: Boolean;
    FNPassedOut: Integer;
    FNFinished: Integer;
    function IndexOfNode(const Node: string): Integer;
    function GetNodeInfoIdx(const Node: string): Integer;
    function FindCycle(out Cycle: TStringArray): Boolean;
  public
    constructor Create;
    constructor CreateFromGraph(const Nodes: TStringArray;
      const Preds: array of TStringArray);
    destructor Destroy; override;
    procedure Add(const Node: string; Preds: array of string);
    procedure Prepare;
    function GetReady: TStringArray;
    function IsActive: Boolean;
    property Active: Boolean read IsActive;
    procedure Done(Nodes: array of string);
    function StaticOrder: TStringArray;
  end;

implementation

const
  NODE_OUT = -1;
  NODE_DONE = -2;

function NodeRepr(const S: string): string;
var
  I, B: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    case B of
      39: Result := Result + '\''';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

constructor TTopologicalSorter.Create;
begin
  inherited Create;
  FInfos := nil;
  FReadyNodes := nil;
  FPrepared := False;
  FNPassedOut := 0;
  FNFinished := 0;
end;

constructor TTopologicalSorter.CreateFromGraph(const Nodes: TStringArray;
  const Preds: array of TStringArray);
var
  I: Integer;
begin
  Create;
  for I := 0 to High(Nodes) do
    Add(Nodes[I], Preds[I]);
end;

destructor TTopologicalSorter.Destroy;
begin
  FInfos := nil;
  FReadyNodes := nil;
  inherited Destroy;
end;

function TTopologicalSorter.IndexOfNode(const Node: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FInfos) do
    if FInfos[I].Node = Node then
      Exit(I);
  Result := -1;
end;

function TTopologicalSorter.GetNodeInfoIdx(const Node: string): Integer;
begin
  Result := IndexOfNode(Node);
  if Result < 0 then
  begin
    SetLength(FInfos, Length(FInfos) + 1);
    Result := High(FInfos);
    FInfos[Result].Node := Node;
    FInfos[Result].NPredecessors := 0;
    FInfos[Result].Successors := nil;
  end;
end;

procedure TTopologicalSorter.Add(const Node: string;
  Preds: array of string);
var
  Idx, I, PredIdx: Integer;
begin
  if FPrepared then
    raise EGraphlibError.Create(
      'Nodes cannot be added after a call to prepare()');
  Idx := GetNodeInfoIdx(Node);
  FInfos[Idx].NPredecessors := FInfos[Idx].NPredecessors + Length(Preds);
  for I := 0 to High(Preds) do
  begin
    PredIdx := GetNodeInfoIdx(Preds[I]);
    SetLength(FInfos[PredIdx].Successors,
      Length(FInfos[PredIdx].Successors) + 1);
    FInfos[PredIdx].Successors[High(FInfos[PredIdx].Successors)] := Node;
    { Re-fetch Idx: FInfos may have been reallocated by SetLength above. }
    Idx := IndexOfNode(Node);
  end;
end;

function TTopologicalSorter.FindCycle(out Cycle: TStringArray): Boolean;
var
  N, StartIdx, NodeIdx, TopIdx, Level, I, PosInStack: Integer;
  Stack: array of Integer;
  ItIdx: array of Integer;
  Seen: array of Boolean;
  StackPos: array of Integer;
  Advanced: Boolean;
begin
  Result := False;
  Cycle := nil;
  N := Length(FInfos);
  SetLength(Seen, N);
  SetLength(StackPos, N);
  for I := 0 to N - 1 do
  begin
    Seen[I] := False;
    StackPos[I] := -1;
  end;
  Stack := nil;
  ItIdx := nil;
  for StartIdx := 0 to N - 1 do
  begin
    if Seen[StartIdx] then
      Continue;
    NodeIdx := StartIdx;
    while True do
    begin
      if Seen[NodeIdx] then
      begin
        if StackPos[NodeIdx] >= 0 then
        begin
          PosInStack := StackPos[NodeIdx];
          SetLength(Cycle, Length(Stack) - PosInStack + 1);
          for I := PosInStack to High(Stack) do
            Cycle[I - PosInStack] := FInfos[Stack[I]].Node;
          Cycle[High(Cycle)] := FInfos[NodeIdx].Node;
          Result := True;
          Exit;
        end;
      end
      else
      begin
        Seen[NodeIdx] := True;
        SetLength(ItIdx, Length(ItIdx) + 1);
        ItIdx[High(ItIdx)] := 0;
        StackPos[NodeIdx] := Length(Stack);
        SetLength(Stack, Length(Stack) + 1);
        Stack[High(Stack)] := NodeIdx;
      end;
      Advanced := False;
      while Length(Stack) > 0 do
      begin
        TopIdx := Stack[High(Stack)];
        Level := High(ItIdx);
        if ItIdx[Level] < Length(FInfos[TopIdx].Successors) then
        begin
          NodeIdx := IndexOfNode(
            FInfos[TopIdx].Successors[ItIdx[Level]]);
          Inc(ItIdx[Level]);
          Advanced := True;
          Break;
        end;
        StackPos[TopIdx] := -1;
        SetLength(Stack, Length(Stack) - 1);
        SetLength(ItIdx, Length(ItIdx) - 1);
      end;
      if not Advanced then
        Break;
    end;
  end;
end;

procedure TTopologicalSorter.Prepare;
var
  I: Integer;
  Cycle: TStringArray;
  Err: EGraphlibCycleError;
begin
  if FPrepared then
    raise EGraphlibError.Create('cannot prepare() more than once');
  FReadyNodes := nil;
  for I := 0 to High(FInfos) do
    if FInfos[I].NPredecessors = 0 then
    begin
      SetLength(FReadyNodes, Length(FReadyNodes) + 1);
      FReadyNodes[High(FReadyNodes)] := FInfos[I].Node;
    end;
  { FPrepared is set before cycle detection on purpose (see CPython):
    after a CycleError the instance can still be drained via
    get_ready/done as far as the cycle allows. }
  FPrepared := True;
  if FindCycle(Cycle) then
  begin
    Err := EGraphlibCycleError.Create('nodes are in a cycle');
    Err.CycleNodes := Cycle;
    raise Err;
  end;
end;

function TTopologicalSorter.GetReady: TStringArray;
var
  I, Idx: Integer;
begin
  if not FPrepared then
    raise EGraphlibError.Create('prepare() must be called first');
  Result := Copy(FReadyNodes, 0, Length(FReadyNodes));
  for I := 0 to High(Result) do
  begin
    Idx := IndexOfNode(Result[I]);
    FInfos[Idx].NPredecessors := NODE_OUT;
  end;
  FReadyNodes := nil;
  FNPassedOut := FNPassedOut + Length(Result);
end;

function TTopologicalSorter.IsActive: Boolean;
begin
  if not FPrepared then
    raise EGraphlibError.Create('prepare() must be called first');
  Result := (FNFinished < FNPassedOut) or (Length(FReadyNodes) > 0);
end;

procedure TTopologicalSorter.Done(Nodes: array of string);
var
  I, Idx, SuccIdx, SuccPos: Integer;
  Stat: Integer;
  SuccName: string;
begin
  if not FPrepared then
    raise EGraphlibError.Create('prepare() must be called first');
  for I := 0 to High(Nodes) do
  begin
    Idx := IndexOfNode(Nodes[I]);
    if Idx < 0 then
      raise EGraphlibError.Create(Format('node %s was not added using add()',
        [NodeRepr(Nodes[I])]));
    Stat := FInfos[Idx].NPredecessors;
    if Stat <> NODE_OUT then
    begin
      if Stat >= 0 then
        raise EGraphlibError.Create(Format(
          'node %s was not passed out (still not ready)',
          [NodeRepr(Nodes[I])]))
      else if Stat = NODE_DONE then
        raise EGraphlibError.Create(Format(
          'node %s was already marked done', [NodeRepr(Nodes[I])]))
      else
        raise EGraphlibError.Create(Format('node %s: unknown status %d',
          [NodeRepr(Nodes[I]), Stat]));
    end;
    FInfos[Idx].NPredecessors := NODE_DONE;
    for SuccPos := 0 to High(FInfos[Idx].Successors) do
    begin
      SuccName := FInfos[Idx].Successors[SuccPos];
      SuccIdx := IndexOfNode(SuccName);
      FInfos[SuccIdx].NPredecessors := FInfos[SuccIdx].NPredecessors - 1;
      if FInfos[SuccIdx].NPredecessors = 0 then
      begin
        SetLength(FReadyNodes, Length(FReadyNodes) + 1);
        FReadyNodes[High(FReadyNodes)] := SuccName;
      end;
    end;
    Inc(FNFinished);
  end;
end;

function TTopologicalSorter.StaticOrder: TStringArray;
var
  Group: TStringArray;
  I: Integer;
begin
  Result := nil;
  Prepare;
  while IsActive do
  begin
    Group := GetReady;
    for I := 0 to High(Group) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Group[I];
    end;
    Done(Group);
  end;
end;

end.
