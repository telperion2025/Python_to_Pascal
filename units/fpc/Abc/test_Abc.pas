program test_Abc;

{ Console test runner for Abc. Expected values from real
  CPython 3.12 abc probed 2026-12-12. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Abc;

type
  TShape = class(TABC)
    function Area: Double; virtual; abstract;
  end;
  TCircle = class(TShape)
    function Area: Double; override;
  end;
  TSquare = class(TShape)
  end;
  TDrawable = class(TABC)
  end;
  TFake = class
  end;
  TSubFake = class(TFake)
  end;
  TA = class(TABC)
  end;
  TB = class(TA)
  end;
  TC = class
  end;
  TUnrelated = class
  end;

function TCircle.Area: Double;
begin
  Result := 3.14;
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  MetaDrawable, MetaA, MetaB: TABCMeta;
  Token1: Int64;
  C: TCircle;
  F: TFake;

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

  { normal hierarchy }
  MetaA := TABCMeta.Create(TA);
  Check(MetaA.IsSubclass(TB), 'normal subclass golden');
  Check(MetaA.IsSubclass(TA), 'self subclass golden');
  Check(not MetaA.IsSubclass(TUnrelated), 'unrelated golden');
  Check(ABCIsSubclass(TCircle, TShape), 'global subclass golden');

  { register returns the class }
  MetaDrawable := TABCMeta.Create(TDrawable);
  Check(MetaDrawable.RegisterClass(TFake) = TFake,
    'register returns golden');
  Check(MetaDrawable.IsSubclass(TFake), 'virtual subclass golden');
  Check(MetaDrawable.IsSubclass(TSubFake),
    'subclass of registered golden');
  F := TFake.Create;
  Check(MetaDrawable.IsInstance(F), 'virtual instance golden');
  F.Free;
  Check(not MetaDrawable.IsInstance(TObject.Create), 'unrelated instance golden');

  { register errors }
  ResetCatch;
  try MetaDrawable.RegisterClass(nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'register nil raises golden');
  CheckStr('EABCTypeError', EClass, 'register nil class golden');
  CheckStr('Can only register classes', EMsg, 'register nil msg golden');

  { issubclass(nil) error }
  ResetCatch;
  try MetaDrawable.IsSubclass(nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('issubclass() arg 1 must be a class', EMsg,
    'issubclass nil msg golden');

  { transitive virtual registration }
  MetaB := TABCMeta.Create(TB);
  MetaA.RegisterClass(TB);
  MetaB.RegisterClass(TC);
  Check(MetaA.IsSubclass(TC), 'transitive virtual golden');
  Check(MetaA.IsSubclass(TB), 'direct virtual golden');
  Check(MetaB.IsSubclass(TC), 'direct virtual B golden');
  Check(not MetaB.IsSubclass(TA), 'reverse virtual golden');

  { cache token }
  Token1 := ABCCacheToken;
  Check(ABCCacheToken = Token1, 'token stable golden');
  ABCRegister(TDrawable, TUnrelated);
  Check(ABCCacheToken <> Token1, 'token changes golden');
  Check(MetaDrawable.IsSubclass(TUnrelated),
    'global register visible golden');
  Check(MetaDrawable.CacheToken = ABCCacheToken, 'meta token golden');

  { sibling registrations are independent }
  Check(not MetaA.IsSubclass(TFake), 'sibling isolation golden');

  { isinstance() with nil }
  Check(MetaDrawable.IsInstance(nil) = False, 'none instance golden');
  Check(ABCIsInstance(nil, TObject), 'none object golden');

  { ABC marker + abstract enforcement is compile-time;
    a concrete subclass works }
  C := TCircle.Create;
  Check(Abs(C.Area - 3.14) < 0.001, 'circle area golden');
  C.Free;

  MetaDrawable.Free;
  MetaA.Free;
  MetaB.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
