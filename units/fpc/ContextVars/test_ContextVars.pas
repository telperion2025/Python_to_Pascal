program test_ContextVars;

{ Console test runner for ContextVars. Expected values
  from real CPython 3.12 contextvars probed 2026-12-13
  (addresses omitted from reprs per documented adaptation).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json, StringX, ContextVars;

{$I contextvars_goldens.inc}

type
  TRunner = class
    V: TContextVar;
    Tok: TContextToken;
    ResultText: string;
    InnerCtx: TContext;
    procedure SetInside(Arg: Pointer);
    procedure ReadInside(Arg: Pointer);
    procedure Recursive(Arg: Pointer);
    procedure RaiseBoom(Arg: Pointer);
  end;

procedure TRunner.SetInside(Arg: Pointer);
begin
  Tok := V.SetValue(JsonString('inside'));
  ResultText := V.Get.StringValue;
  Arg := Arg;
end;

procedure TRunner.ReadInside(Arg: Pointer);
begin
  ResultText := V.Get.StringValue;
  Arg := Arg;
end;

procedure TRunner.Recursive(Arg: Pointer);
begin
  InnerCtx.Run(@ReadInside, nil);
end;

procedure TRunner.RaiseBoom(Arg: Pointer);
begin
  raise Exception.Create('boom');
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  V, W: TContextVar;
  Ctx, Ctx2: TContext;
  R: TRunner;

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

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;


{ ---- CPython 3.12.13 goldens (src/contextvars_goldens.py) ---- }

type
  EScriptIndex = class(Exception);

  TCvScript = class
    Vars: array of TContextVar;
    Tokens: array of TContextToken;
    Ctxs: array of TContext;
    Log: TJsonValue;
    Nested: array of TJsonValue;
    procedure Push(const V: TJsonValue);
    procedure DoOps(Arg: Pointer);
    procedure RunOps(const Ops: TJsonValue);
    destructor Destroy; override;
  end;

procedure TCvScript.Push(const V: TJsonValue);
begin
  SetLength(Log.Items, Length(Log.Items) + 1);
  Log.Items[High(Log.Items)] := V;
end;

destructor TCvScript.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(Tokens) do
    Tokens[I].Free;
  for I := 0 to High(Ctxs) do
    Ctxs[I].Free;
  for I := 0 to High(Vars) do
    Vars[I].Free;
  inherited Destroy;
end;

procedure TCvScript.DoOps(Arg: Pointer);
var
  Ops: TJsonValue;
begin
  { a copy: nested runs grow Nested, which may move its elements }
  Ops := Nested[PtrUInt(Arg)];
  RunOps(Ops);
end;

procedure SortStr(var A: array of string);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > T) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function SortedJson(const A: array of string): TJsonValue;
var
  B: array of string;
  I: Integer;
begin
  B := nil;
  SetLength(B, Length(A));
  for I := 0 to High(A) do
    B[I] := A[I];
  SortStr(B);
  Result := JsonArray([]);
  SetLength(Result.Items, Length(B));
  for I := 0 to High(B) do
    Result.Items[I] := JsonString(B[I]);
end;

procedure CheckIndex(I, N: Integer);
begin
  if (I < 0) or (I >= N) then
    raise EScriptIndex.Create('list index out of range');
end;

procedure TCvScript.RunOps(const Ops: TJsonValue);
var
  I, J: Integer;
  Op: TJsonValue;
  K: string;
  V: TContextVar;
  T: TContextToken;
  C: TContext;
  KeysA: TContextVarArray;
  ValsA: TJsonValueArrayCV;
  Names: array of string;
begin
  for I := 0 to High(Ops.Items) do
  begin
    Op := Ops.Items[I];
    K := Op.Items[0].StringValue;
    try
      if K = 'get' then
        Push(JsonString(PythonReprOf(Vars[Op.Items[1].IntValue].Get)))
      else if K = 'getd' then
        Push(JsonString(PythonReprOf(
          Vars[Op.Items[1].IntValue].GetOr(Op.Items[2]))))
      else if K = 'set' then
      begin
        T := Vars[Op.Items[1].IntValue].SetValue(Op.Items[2]);
        SetLength(Tokens, Length(Tokens) + 1);
        Tokens[High(Tokens)] := T;
        Push(JsonInt(High(Tokens)));
      end
      else if K = 'reset' then
      begin
        CheckIndex(Op.Items[2].IntValue, Length(Tokens));
        T := Tokens[Op.Items[2].IntValue];
        if Op.Items[1].Kind = jkNull then
          V := T.VarRef
        else
          V := Vars[Op.Items[1].IntValue];
        V.Reset(T);
        Push(JsonNull);
      end
      else if (K = 'copy') or (K = 'new') then
      begin
        if K = 'copy' then
          C := CopyCurrentContext
        else
          C := TContext.Create;
        SetLength(Ctxs, Length(Ctxs) + 1);
        Ctxs[High(Ctxs)] := C;
        Push(JsonInt(High(Ctxs)));
      end
      else if K = 'run' then
      begin
        Push(JsonString('run>'));
        CheckIndex(Op.Items[1].IntValue, Length(Ctxs));
        SetLength(Nested, Length(Nested) + 1);
        Nested[High(Nested)] := Op.Items[2];
        Ctxs[Op.Items[1].IntValue].Run(@DoOps, Pointer(PtrUInt(High(Nested))));
        Push(JsonString('<run'));
      end
      else
      begin
        if K[1] = 'c' then
        begin
          CheckIndex(Op.Items[1].IntValue, Length(Ctxs));
          C := Ctxs[Op.Items[1].IntValue];
          if K = 'cget' then
            Push(JsonString(PythonReprOf(C.GetItem(Vars[Op.Items[2].IntValue]))))
          else if K = 'cgetd' then
            Push(JsonString(PythonReprOf(
              C.GetOr(Vars[Op.Items[2].IntValue], Op.Items[3]))))
          else if K = 'clen' then
            Push(JsonInt(C.Count))
          else if K = 'cin' then
            Push(JsonBool(C.Contains(Vars[Op.Items[2].IntValue])))
          else if K = 'ckeys' then
          begin
            KeysA := C.Keys;
            Names := nil;
            SetLength(Names, Length(KeysA));
            for J := 0 to High(KeysA) do
              Names[J] := KeysA[J].Name;
            Push(SortedJson(Names));
          end
          else
          begin
            ValsA := C.Values;
            Names := nil;
            SetLength(Names, Length(ValsA));
            for J := 0 to High(ValsA) do
              Names[J] := PythonReprOf(ValsA[J]);
            Push(SortedJson(Names));
          end;
        end
        else if K = 'vrepr' then
          Push(JsonString(Vars[Op.Items[1].IntValue].VarRepr))
        else
        begin
          CheckIndex(Op.Items[1].IntValue, Length(Tokens));
          T := Tokens[Op.Items[1].IntValue];
          if K = 'trepr' then
            Push(JsonString(T.TokenRepr))
          else if K = 'told' then
          begin
            if T.HasOldValue then
              Push(JsonString(PythonReprOf(T.OldValue)))
            else
              Push(JsonString('<Token.MISSING>'));
          end
          else
            Push(JsonString(T.VarRef.Name));
        end;
      end;
    except
      on E: EContextVarsKeyError do
        Push(JsonString('E:KeyError:' + E.Message));
      on E: EContextVarsLookupError do
        Push(JsonString('E:LookupError:' + E.Message));
      on E: EContextVarsRuntimeError do
        Push(JsonString('E:RuntimeError:' + E.Message));
      on E: EContextVarsValueError do
        Push(JsonString('E:ValueError:' + E.Message));
      on E: EScriptIndex do
        Push(JsonString('E:IndexError:' + E.Message));
    end;
  end;
end;

function RunCvCase(const Src: string): string;
var
  J, VA: TJsonValue;
  S: TCvScript;
  Top: TContext;
  I: Integer;
begin
  J := JsonParse(Src);
  S := TCvScript.Create;
  { CPython ran each case in copy_context() of a clean main context,
    i.e. an empty one; the main context here holds the earlier tests'
    values (for freed variables), so start from an empty Context }
  Top := TContext.Create;
  try
    S.Log := JsonArray([]);
    VA := JsonGet(J, 'vars');
    SetLength(S.Vars, Length(VA.Items));
    for I := 0 to High(VA.Items) do
      if VA.Items[I].Items[1].BoolValue then
        S.Vars[I] := TContextVar.CreateWithDefault(
          VA.Items[I].Items[0].StringValue, VA.Items[I].Items[2])
      else
        S.Vars[I] := TContextVar.Create(VA.Items[I].Items[0].StringValue);
    SetLength(S.Nested, 1);
    S.Nested[0] := JsonGet(J, 'ops');
    Top.Run(@S.DoOps, Pointer(PtrUInt(0)));
    Result := JsonDump(S.Log, -1, False, False);
  finally
    S.Free;
    Top.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to CvCaseCount - 1 do
  begin
    Got := RunCvCase(CvCases[I]);
    if Got <> CvExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 10 then
        WriteLn('golden ', I, ': ', Copy(CvCases[I], 1, 400), LineEnding,
          '  got      ', Copy(Got, 1, 600), LineEnding,
          '  expected ', Copy(CvExpected[I], 1, 600));
    end;
    Check(Got = CvExpected[I], 'contextvars golden ' + IntToStr(I));
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  R := TRunner.Create;

  V := TContextVar.CreateWithDefault('v', JsonString('dflt'));
  R.V := V;
  CheckStr('dflt', V.Get.StringValue, 'get default golden');
  CheckStr('v', V.Name, 'name golden');
  CheckStr('<ContextVar name=''v'' default=''dflt''>', V.VarRepr,
    'var repr golden');

  R.Tok := V.SetValue(JsonString('new'));
  CheckStr('new', V.Get.StringValue, 'get after set golden');
  CheckStr('<Token var=<ContextVar name=''v'' default=''dflt''>>',
    R.Tok.TokenRepr, 'token repr golden');
  V.Reset(R.Tok);
  CheckStr('dflt', V.Get.StringValue, 'get after reset golden');
  ResetCatch;
  try V.Reset(R.Tok);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'reset again raises golden');
  CheckStr('EContextVarsRuntimeError', EClass, 'reset again class golden');
  CheckStr('<Token used var=<ContextVar name=''v'' default=''dflt''>> has already been used once',
    EMsg, 'reset again msg golden');

  { no-default variable }
  W := TContextVar.Create('w');
  CheckStr('<ContextVar name=''w''>', W.VarRepr, 'var repr nodefault golden');
  ResetCatch;
  try W.Get;
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EContextVarsLookupError', EClass, 'lookup class golden');
  CheckStr('<ContextVar name=''w''>', EMsg, 'lookup msg golden');
  CheckStr('fb', W.GetOr(JsonString('fb')).StringValue,
    'getor fallback golden');

  { copy_context isolation }
  Ctx := CopyCurrentContext;
  R.InnerCtx := Ctx;
  Ctx.Run(@R.SetInside, nil);
  CheckStr('inside', R.ResultText, 'ctx run set golden');
  CheckStr('dflt', V.Get.StringValue, 'outside unchanged golden');
  Ctx.Run(@R.ReadInside, nil);
  CheckStr('inside', R.ResultText, 'ctx persistence golden');

  { cross-context reset rejected }
  ResetCatch;
  try V.Reset(R.Tok);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'cross reset raises golden');
  CheckStr('EContextVarsValueError', EClass, 'cross reset class golden');
  CheckStr('<Token var=<ContextVar name=''v'' default=''dflt''>> was created in a different Context',
    EMsg, 'cross reset msg golden');

  { reset inside owning context works }
  Ctx.Run(@R.SetInside, nil);
  { R.Tok now from the fresh set inside ctx }
  Ctx.Run(@R.ReadInside, nil);
  CheckStr('inside', R.ResultText, 'ctx still inside golden');

  { recursive run raises }
  ResetCatch;
  try Ctx.Run(@R.Recursive, nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'recursive run raises golden');
  CheckStr('EContextVarsRuntimeError', EClass, 'recursive class golden');
  CheckStr('cannot enter context: <_contextvars.Context object> is already entered',
    EMsg, 'recursive msg golden');

  { run propagates exceptions and restores current }
  ResetCatch;
  try Ctx.Run(@R.RaiseBoom, nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('boom', EMsg, 'run propagates golden');
  CheckStr('dflt', V.Get.StringValue, 'run restores golden');

  { copy sees main-context sets }
  V.SetValue(JsonString('mainval'));
  Ctx2 := CopyCurrentContext;
  Ctx2.Run(@R.ReadInside, nil);
  CheckStr('mainval', R.ResultText, 'copy sees set golden');
  Ctx2.Free;

  Ctx.Free;
  { tokens leak by design in this harness }
  R.Free;
  V.Free;
  W.Free;

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
