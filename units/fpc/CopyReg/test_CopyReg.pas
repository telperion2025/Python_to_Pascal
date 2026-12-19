program test_CopyReg;

{ Console test runner for CopyReg. Expected values from
  real CPython 3.12 copyreg probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json, CopyReg;

{$I copyreg_goldens.inc}

type
  EMyType = class(Exception);
  TOtherType = class(Exception);

  TReducer = class
    function Reduce(const V: TJsonValue): TJsonValue;
  end;

function TReducer.Reduce(const V: TJsonValue): TJsonValue;
begin
  Result := JsonArray([JsonString('myreconstruct'),
    JsonArray([V])]);
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  R: TReducer;
  Code: Int64;
  Key: TExtensionKey;
  V1: TJsonValue;
  FRec: TReducerFunc;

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


{ ---- CPython 3.12.13 goldens (src/copyreg_goldens.py) ---- }

function KeyText(const M, N: string): string;
begin
  Result := M + '/' + N;
end;

function RunCrCase(const Src: string): string;
var
  Ops, Op, Log, V: TJsonValue;
  I: Integer;
  K: string;
  Code: Int64;
  Key: TExtensionKey;

  procedure Push(const X: TJsonValue);
  begin
    SetLength(Log.Items, Length(Log.Items) + 1);
    Log.Items[High(Log.Items)] := X;
  end;

begin
  ClearExtensionRegistry;
  ClearExtensionCache;
  Ops := JsonParse(Src);
  Log := JsonArray([]);
  for I := 0 to High(Ops.Items) do
  begin
    Op := Ops.Items[I];
    K := Op.Items[0].StringValue;
    try
      if K = 'add' then
      begin
        if Op.Items[3].Kind = jkString then
          AddExtensionStr(Op.Items[1].StringValue, Op.Items[2].StringValue,
            Op.Items[3].StringValue)
        else
          AddExtension(Op.Items[1].StringValue, Op.Items[2].StringValue,
            Op.Items[3].IntValue);
        Push(JsonNull);
      end
      else if K = 'remove' then
      begin
        RemoveExtension(Op.Items[1].StringValue, Op.Items[2].StringValue,
          Op.Items[3].IntValue);
        Push(JsonNull);
      end
      else if K = 'codefor' then
      begin
        if ExtensionCodeFor(Op.Items[1].StringValue, Op.Items[2].StringValue,
          Code) then
          Push(JsonInt(Code))
        else
          Push(JsonNull);
      end
      else if K = 'keyfor' then
      begin
        if ExtensionKeyFor(Op.Items[1].IntValue, Key) then
          Push(JsonArray([JsonString(Key.ModuleName), JsonString(Key.ObjName)]))
        else
          Push(JsonNull);
      end
      else if K = 'count' then
        Push(JsonInt(ExtensionCount))
      else if K = 'cache' then
      begin
        CacheExtensionObject(Op.Items[1].IntValue, Op.Items[2]);
        Push(JsonNull);
      end
      else if K = 'cached' then
      begin
        if GetExtensionCached(Op.Items[1].IntValue, V) then
          Push(V)
        else
          Push(JsonString('<missing>'));
      end
      else if K = 'cachecount' then
        Push(JsonInt(ExtensionCacheCount))
      else
      begin
        ClearExtensionCache;
        Push(JsonNull);
      end;
    except
      on E: ECopyRegValueError do
        Push(JsonString('E:ValueError:' + E.Message));
      on E: ECopyRegTypeError do
        Push(JsonString('E:TypeError:' + E.Message));
    end;
  end;
  Result := JsonDump(Log, -1, False, False);
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to CrCaseCount - 1 do
  begin
    Got := RunCrCase(CrCases[I]);
    if Got <> CrExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 10 then
        WriteLn('golden ', I, ': ', Copy(CrCases[I], 1, 400), LineEnding,
          '  got      ', Copy(Got, 1, 600), LineEnding,
          '  expected ', Copy(CrExpected[I], 1, 600));
    end;
    Check(Got = CrExpected[I], 'copyreg golden ' + IntToStr(I));
  end;
  ClearExtensionRegistry;
  ClearExtensionCache;
end;

begin
  PassCount := 0;
  FailCount := 0;
  R := TReducer.Create;

  { dispatch table }
  ClearDispatchTable;
  Check(DispatchCount = 0, 'dispatch empty golden');
  RegisterPickleReducer(EMyType, @R.Reduce);
  Check(DispatchCount = 1, 'dispatch register golden');
  FRec := LookupReducer(EMyType);
  Check(TMethod(FRec).Code <> nil, 'dispatch lookup golden');
  FRec := LookupReducer(TOtherType);
  Check(TMethod(FRec).Code = nil, 'dispatch miss golden');
  CheckStr('["myreconstruct",[5]]',
    JsonDump(LookupReducer(EMyType)(JsonInt(5)), -1, True),
    'reducer result golden');
  RegisterPickleReducer(EMyType, @R.Reduce);
  Check(DispatchCount = 1, 'dispatch replace golden');

  { nil reducer / constructor validation }
  ResetCatch;
  try RegisterPickleReducer(EMyType, nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('ECopyRegTypeError', EClass, 'nil reducer class golden');
  CheckStr('reduction functions must be callable', EMsg,
    'nil reducer msg golden');
  ResetCatch;
  try RegisterConstructor(False);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('constructors must be callable', EMsg, 'ctor msg golden');
  RegisterConstructor(True);
  Check(True, 'ctor ok golden');

  { extension registry }
  AddExtension('mymod', 'MyClass', 12345);
  Check(ExtensionCount = 1, 'extension count golden');
  Check(ExtensionCodeFor('mymod', 'MyClass', Code) and
    (Code = 12345), 'extension code golden');
  Check(ExtensionKeyFor(12345, Key) and
    (Key.ModuleName = 'mymod') and (Key.ObjName = 'MyClass'),
    'extension key golden');
  AddExtension('mymod', 'MyClass', 12345);
  Check(ExtensionCount = 1, 'extension redundant benign golden');
  ResetCatch;
  try AddExtension('mymod', 'MyClass', 999);
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('ECopyRegValueError', EClass, 'extension dup key class golden');
  CheckStr('key (''mymod'', ''MyClass'') is already registered with code 12345',
    EMsg, 'extension dup key msg golden');
  ResetCatch;
  try AddExtension('other', 'Thing', 12345);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('code 12345 is already in use for key (''mymod'', ''MyClass'')',
    EMsg, 'extension dup code msg golden');
  ResetCatch;
  try AddExtension('m', 'N', 0);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('code out of range', EMsg, 'extension code 0 golden');
  ResetCatch;
  try AddExtension('m', 'N', 2147483648);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('code out of range', EMsg, 'extension code huge golden');
  AddExtensionStr('m2', 'N2', '777');
  Check(ExtensionCodeFor('m2', 'N2', Code) and (Code = 777),
    'extension str code golden');
  ResetCatch;
  try AddExtensionStr('m', 'N', 'MyClass');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('invalid literal for int() with base 10: ''MyClass''',
    EMsg, 'extension bad literal golden');

  { extension cache }
  CacheExtensionObject(12345, JsonString('cached'));
  Check(ExtensionCacheCount = 1, 'ext cache count golden');
  Check(GetExtensionCached(12345, V1) and
    (V1.StringValue = 'cached'), 'ext cache get golden');
  ClearExtensionCache;
  Check(ExtensionCacheCount = 0, 'ext cache clear golden');
  Check(not GetExtensionCached(12345, V1), 'ext cache miss golden');

  { remove extension }
  CacheExtensionObject(12345, JsonInt(1));
  RemoveExtension('mymod', 'MyClass', 12345);
  Check(ExtensionCount = 1, 'extension remove count golden');
  Check(not ExtensionCodeFor('mymod', 'MyClass', Code),
    'extension removed golden');
  Check(ExtensionCacheCount = 0, 'extension remove clears cache golden');
  ResetCatch;
  try RemoveExtension('mymod', 'MyClass', 12345);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('key (''mymod'', ''MyClass'') is not registered with code 12345',
    EMsg, 'extension remove missing golden');

  ClearDispatchTable;
  R.Free;

  TestGoldens;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
