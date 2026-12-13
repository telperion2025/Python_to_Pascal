program test_Weakref;

{ Console test runner for Weakref. Expected values from
  real CPython 3.12 weakref probed 2026-12-13 (explicit
  death model: WeakRefInvalidate stands in for CPython
  garbage collection). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Weakref;

type
  TFoo = class
  public
    X: Integer;
  end;

  TRecorder = class
    Log: string;
    FinalCount: Integer;
    procedure OnDead(Ref: TObject);
    procedure OnFinal;
    procedure OnDead2(Ref: TObject);
  end;

procedure TRecorder.OnDead(Ref: TObject);
begin
  Log := Log + 'cb1;';
end;

procedure TRecorder.OnDead2(Ref: TObject);
begin
  Log := Log + 'cb2;';
end;

procedure TRecorder.OnFinal;
begin
  Inc(FinalCount);
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Rec: TRecorder;
  A, B: TFoo;
  R1, R2, R3: TWeakRef;
  Px: TWeakProxy;
  Fin: TFinalize;
  Dict: TWeakKeyDictionary;
  WSet: TWeakSet;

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

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False;
  EMsg := '';
  EClass := '';
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
end;

procedure CheckErr(const ExpMsg, ExpClass,
  What: string);
begin
  Check(Caught and (EMsg = ExpMsg) and
    (EClass = ExpClass),
    What + Format(
      ' (expected [%s] [%s], got [%s] [%s])',
      [ExpClass, ExpMsg, EClass, EMsg]));
end;

begin
  PassCount := 0;
  FailCount := 0;
  Rec := TRecorder.Create;
  Rec.Log := '';
  A := TFoo.Create;
  A.X := 42;
  B := TFoo.Create;

  ResetCatch;
  try
    WeakRefCreate(nil);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('cannot create weak reference to ''NoneType'' object',
    'EWeakrefTypeError', 'nil ref TypeError');

  R1 := WeakRefCreate(A);
  Check(R1.Call = A, 'ref call alive');
  Check(R1.Alive, 'alive flag');
  CheckStr('<weakref; to TFoo>', R1.Repr, 'repr alive');
  R2 := WeakRefCreate(A);
  Check(R1.EqualsRef(R2), 'refs equal same referent');
  Check(R1.HashCode = R2.HashCode, 'ref hash equal');
  R3 := WeakRefCreate(B);
  Check(not R1.EqualsRef(R3), 'refs unequal different');
  Check(R1.HashCode <> R3.HashCode, 'ref hash differs ' +
    '(identity-based)');

  R1.AddCallback(@Rec.OnDead);
  R1.AddCallback(@Rec.OnDead2);
  WeakRefInvalidate(A);
  Check(R1.Call = nil, 'ref dead after invalidate');
  Check(not R1.Alive, 'dead flag');
  CheckStr('<weakref; dead>', R1.Repr, 'repr dead');
  CheckStr('cb1;cb2;', Rec.Log, 'callbacks in order');
  Check(not WeakRefIsAlive(A), 'isalive false');

  Px := TWeakProxy.Create(B);
  Check(Px.GetTarget = B, 'proxy target alive');
  Check(TFoo(Px.GetTarget).X = 0, 'proxy deref');
  WeakRefInvalidate(B);
  ResetCatch;
  try
    Px.GetTarget;
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('weakly-referenced object no longer exists',
    'EWeakrefError', 'proxy dead raises');

  A := TFoo.Create;
  Fin := TFinalize.Create(A, @Rec.OnFinal);
  Check(Fin.Alive, 'finalize alive');
  Check(Rec.FinalCount = 0, 'finalize not yet run');
  WeakRefInvalidate(A);
  Check(not Fin.Alive, 'finalize dead after invalidate');
  Check(Rec.FinalCount = 1, 'finalize ran once');
  Check(not Fin.Detach, 'detach after run returns false');

  A := TFoo.Create;
  Fin := TFinalize.Create(A, @Rec.OnFinal);
  Check(Fin.Detach, 'detach returns true when alive');
  Check(not Fin.Alive, 'detached not alive');
  WeakRefInvalidate(A);
  Check(Rec.FinalCount = 1, 'detached finalizer not run');

  Dict := TWeakKeyDictionary.Create;
  A := TFoo.Create;
  B := TFoo.Create;
  Dict.SetItem(A, Pointer(PtrInt(111)));
  Dict.SetItem(B, Pointer(PtrInt(222)));
  Check(Dict.Count = 2, 'wkd count 2');
  Check(Dict.GetItem(A) = Pointer(PtrInt(111)),
    'wkd get');
  Check(Dict.HasItem(B), 'wkd has');
  Check(Dict.KeyAt(0) = A, 'wkd order first');
  WeakRefInvalidate(A);
  Check(Dict.Count = 1, 'wkd shrinks after death');
  Check(Dict.KeyAt(0) = B, 'wkd order preserved');
  Check(Dict.Remove(B), 'wkd remove');
  Check(Dict.Count = 0, 'wkd empty after remove');
  ResetCatch;
  try
    Dict.SetItem(nil, nil);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('cannot create weak reference to ''NoneType'' object',
    'EWeakrefTypeError', 'wkd nil key TypeError');

  WSet := TWeakSet.Create;
  A := TFoo.Create;
  WSet.Add(A);
  WSet.Add(A);
  Check(WSet.Count = 1, 'weakset dedup');
  Check(WSet.Contains(A), 'weakset contains');
  WeakRefInvalidate(A);
  Check(WSet.Count = 0, 'weakset shrinks after death');
  Check(not WSet.Contains(A), 'weakset not contains dead');

  R1.Free;
  R2.Free;
  R3.Free;
  Px.Free;
  Fin.Free;
  Dict.Free;
  WSet.Free;
  B.Free;
  A.Free;
  Rec.Free;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
