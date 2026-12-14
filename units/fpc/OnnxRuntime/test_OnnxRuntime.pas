program test_OnnxRuntime;

{ Console test runner for OnnxRuntime. Inference goldens
  computed from the handcrafted testdata models:
  identity.onnx (Y=X) and add.onnx (Y=X+[10,20]).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, OnnxRuntime;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass, ExeDir: string;
  Env: TOnnxEnv;
  Sess: TOnnxSession;
  InT, OutT: TOnnxValue;
  Outputs: TOnnxValueArray;
  Inf: TOnnxTensorInfo;
  F16: array of Single;
  BytesBuf: TByteArray;
  RawArr: array of Byte;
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

procedure FreeOutputs;
begin
  for I := 0 to High(Outputs) do
    Outputs[I].Free;
  Outputs := nil;
end;

begin
  PassCount := 0;
  FailCount := 0;
  ExeDir := ExtractFilePath(ParamStr(0));

  Check(LoadOnnxRuntime, 'load downloaded runtime golden');
  Check(OnnxRuntimeLoaded, 'loaded flag golden');
  CheckStr('1.20.0', OnnxRuntimeVersion, 'runtime version golden');

  Env := TOnnxEnv.Create;

  { identity model }
  Sess := TOnnxSession.CreateFromFile(Env,
    ExeDir + 'testdata/identity.onnx');
  Check(Sess.InputCount = 1, 'identity input count golden');
  Check(Sess.OutputCount = 1, 'identity output count golden');
  CheckStr('X', Sess.InputName(0), 'identity input name golden');
  CheckStr('Y', Sess.OutputName(0), 'identity output name golden');
  InT := CreateFloatTensor([1.5, -2.25], [2]);
  Inf := InT.Info;
  Check(Inf.ElementType = OrtFloat, 'tensor elem type golden');
  Check((Length(Inf.Shape) = 1) and (Inf.Shape[0] = 2),
    'tensor shape golden');
  Outputs := Sess.Run(['X'], [InT], ['Y']);
  F16 := Outputs[0].FloatData;
  Check((Length(F16) = 2) and (Abs(F16[0] - 1.5) < 0.00001) and
    (Abs(F16[1] + 2.25) < 0.00001), 'identity output golden');
  FreeOutputs;
  InT.Free;
  Sess.Free;

  { add model }
  Sess := TOnnxSession.CreateFromFile(Env,
    ExeDir + 'testdata/add.onnx');
  InT := CreateFloatTensor([1.0, 2.0], [2]);
  Outputs := Sess.Run(['X'], [InT], ['Y']);
  F16 := Outputs[0].FloatData;
  Check((Length(F16) = 2) and (Abs(F16[0] - 11.0) < 0.00001) and
    (Abs(F16[1] - 22.0) < 0.00001), 'add output golden');
  FreeOutputs;
  InT.Free;
  Sess.Free;

  { create from bytes }
  with TFileStream.Create(ExeDir + 'testdata/identity.onnx',
    fmOpenRead) do
  try
    SetLength(RawArr, Size);
    if Size > 0 then
      Read(RawArr[0], Size);
  finally
    Free;
  end;
  SetLength(BytesBuf, Length(RawArr));
  for I := 0 to High(RawArr) do
    BytesBuf[I] := RawArr[I];
  Sess := TOnnxSession.CreateFromBytes(Env, BytesBuf);
  Check(Sess.InputCount = 1, 'from-bytes input count golden');
  Sess.Free;

  { int64 tensor roundtrip via identity-shaped raw create }
  InT := CreateInt64Tensor([7, -9], [2]);
  Check(InT.Int64Data[0] = 7, 'int64 tensor golden');
  Check(InT.Int64Data[1] = -9, 'int64 tensor neg golden');
  InT.Free;

  { missing model raises EOnnxError with runtime message }
  Caught := False; EMsg := ''; EClass := '';
  try Sess := TOnnxSession.CreateFromFile(Env,
    ExeDir + 'testdata/nope.onnx');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'missing model raises golden');
  CheckStr('EOnnxError', EClass, 'missing model class golden');
  Check(Pos('nope.onnx', EMsg) > 0, 'missing model msg golden');

  Env.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
