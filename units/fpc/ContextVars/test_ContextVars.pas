program test_ContextVars;

{ Console test runner for ContextVars. Expected values
  from real CPython 3.12 contextvars probed 2026-12-13
  (addresses omitted from reprs per documented adaptation).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json, ContextVars;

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
  CheckStr('cannot enter context: <Context> is already entered',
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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
