program test_WaveX;

{ Console test runner for WaveX. Goldens from real
  CPython 3.12 wave (probed 2026-12-11). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, WaveX, Tempfile, Json;

{$I wave_goldens.inc}

var
  MS: TMemoryStream;
  R: TWavRead;
  W: TWavWrite;
  Params: TWavParams;
  Caught: Boolean;
  EMsg, EClass, ScratchFile: string;
  Frames: TByteArray;
  I: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

function HexOf(const Data: TByteArray): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + HexD[Data[I] shr 4] + HexD[Data[I] and 15];
end;

function BytesFromHex(const H: string): TByteArray;
var
  I, Hi, Lo: Integer;
  C: Char;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to Length(Result) - 1 do
  begin
    C := LowerCase(H[I * 2 + 1]);
    if C <= '9' then
      Hi := Ord(C) - Ord('0')
    else
      Hi := Ord(C) - Ord('a') + 10;
    C := LowerCase(H[I * 2 + 2]);
    if C <= '9' then
      Lo := Ord(C) - Ord('0')
    else
      Lo := Ord(C) - Ord('a') + 10;
    Result[I] := Byte(Hi * 16 + Lo);
  end;
end;

function BytesOf(const Arr: array of Byte): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Arr));
  for I := 0 to High(Arr) do
    Result[I] := Arr[I];
end;

function StreamBytes(S: TStream): TByteArray;
begin
  Result := nil;
  SetLength(Result, S.Size);
  if S.Size > 0 then
  begin
    S.Position := 0;
    S.Read(Result[0], S.Size);
  end;
end;

procedure LoadFromHex(const H: string);
begin
  MS := TMemoryStream.Create;
  MS.Write(BytesFromHex(H)[0], Length(BytesFromHex(H)));
  MS.Position := 0;
end;

procedure AppendU16LE(var Arr: TByteArray; V: Integer);
begin
  SetLength(Arr, Length(Arr) + 2);
  Arr[High(Arr) - 1] := Byte(V and $FF);
  Arr[High(Arr)] := Byte((V shr 8) and $FF);
end;


{ ---- CPython 3.12.13 goldens (src/wave_goldens.py): reader logs over
  random RIFF layouts and writer logs over scripted call sequences ---- }

function PyExcText(E: Exception): string;
var
  N: string;
begin
  if E is EWaveEOFError then
    N := 'EOFError'
  else if E is EWaveRuntimeError then
    N := 'RuntimeError'
  else if E is EWaveValueError then
    N := 'ValueError'
  else if E is EWaveOSError then
    N := 'OSError'
  else if E is EWaveAttributeError then
    N := 'AttributeError'
  else if E is EWaveError then
    N := 'Error'
  else
    N := E.ClassName;
  Result := 'E:' + N + ':' + E.Message;
end;

function ParamsJson(const P: TWavParams): TJsonValue;
begin
  Result := JsonArray([JsonInt(P.NChannels), JsonInt(P.SampWidth),
    JsonInt(P.FrameRate), JsonInt(P.NFrames), JsonString(P.CompType),
    JsonString(P.CompName)]);
end;

procedure PushLog(var Log: TJsonValue; const V: TJsonValue);
begin
  SetLength(Log.Items, Length(Log.Items) + 1);
  Log.Items[High(Log.Items)] := V;
end;

function NumArg(const V: TJsonValue): Double;
begin
  if V.IsInt then
    Result := V.IntValue
  else
    Result := V.NumberValue;
end;

function RunReaderCase(const C: TJsonValue): TJsonValue;
var
  Data: TByteArray;
  S: TMemoryStream;
  Rd: TWavRead;
  Ops, Op: TJsonValue;
  I: Integer;
  K: string;
begin
  Result := JsonArray([]);
  Data := BytesFromHex(JsonGet(C, 'r').StringValue);
  S := TMemoryStream.Create;
  try
    if Length(Data) > 0 then
      S.Write(Data[0], Length(Data));
    S.Position := 0;
    try
      Rd := TWavRead.Create(S);
    except
      on E: Exception do
      begin
        PushLog(Result, JsonString(PyExcText(E)));
        Exit;
      end;
    end;
    try
      PushLog(Result, ParamsJson(Rd.GetParams));
      Ops := JsonGet(C, 'ops');
      for I := 0 to High(Ops.Items) do
      begin
        Op := Ops.Items[I];
        K := Op.Items[0].StringValue;
        try
          if K = 'read' then
            PushLog(Result, JsonString(HexOf(Rd.ReadFrames(Op.Items[1].IntValue))))
          else if K = 'setpos' then
          begin
            Rd.SetPos(Op.Items[1].IntValue);
            PushLog(Result, JsonNull);
          end
          else if K = 'tell' then
            PushLog(Result, JsonInt(Rd.Tell))
          else if K = 'rewind' then
          begin
            Rd.Rewind;
            PushLog(Result, JsonNull);
          end
          else
          begin
            Rd.GetMark(1);
            PushLog(Result, JsonNull);
          end;
        except
          on E: Exception do
            PushLog(Result, JsonString(PyExcText(E)));
        end;
      end;
      Rd.Close;
    finally
      Rd.Free;
    end;
  finally
    S.Free;
  end;
end;

function RunWriterCase(const C: TJsonValue): TJsonValue;
var
  S: TMemoryStream;
  Wr: TWavWrite;
  Ops, Op: TJsonValue;
  I: Integer;
  K, G: string;
  P: TWavParams;
  Closed: Boolean;
begin
  Result := JsonArray([]);
  S := TMemoryStream.Create;
  Wr := TWavWrite.Create(S);
  Closed := False;
  try
    Ops := JsonGet(C, 'w');
    for I := 0 to High(Ops.Items) do
    begin
      Op := Ops.Items[I];
      K := Op.Items[0].StringValue;
      try
        if K = 'nchannels' then
          Wr.SetNChannels(Op.Items[1].IntValue)
        else if K = 'sampwidth' then
          Wr.SetSampWidth(Op.Items[1].IntValue)
        else if K = 'framerate' then
          Wr.SetFrameRate(NumArg(Op.Items[1]))
        else if K = 'nframes' then
          Wr.SetNFrames(Op.Items[1].IntValue)
        else if K = 'comptype' then
          Wr.SetCompType(Op.Items[1].StringValue, Op.Items[2].StringValue)
        else if K = 'params' then
        begin
          P.NChannels := Op.Items[1].IntValue;
          P.SampWidth := Op.Items[2].IntValue;
          P.FrameRate := Op.Items[3].IntValue;
          P.NFrames := Op.Items[4].IntValue;
          P.CompType := Op.Items[5].StringValue;
          P.CompName := Op.Items[6].StringValue;
          Wr.SetParams(P);
        end
        else if K = 'get' then
        begin
          G := Op.Items[1].StringValue;
          if G = 'params' then
            PushLog(Result, ParamsJson(Wr.GetParams))
          else if G = 'mark' then
            PushLog(Result, JsonInt(Wr.GetMark(1)))
          else if G = 'markers' then
          begin
            Wr.GetMarkers;
            PushLog(Result, JsonNull);
          end
          else if G = 'setmark' then
          begin
            Wr.SetMark(1, 0, 'm');
            PushLog(Result, JsonNull);
          end
          else if G = 'nchannels' then
            PushLog(Result, JsonInt(Wr.GetNChannels))
          else if G = 'sampwidth' then
            PushLog(Result, JsonInt(Wr.GetSampWidth))
          else if G = 'framerate' then
            PushLog(Result, JsonInt(Wr.GetFrameRate))
          else if G = 'nframes' then
            PushLog(Result, JsonInt(Wr.GetNFrames))
          else if G = 'comptype' then
            PushLog(Result, JsonString(Wr.GetCompType))
          else
            PushLog(Result, JsonString(Wr.GetCompName));
          Continue;
        end
        else if K = 'frames' then
          Wr.WriteFrames(BytesFromHex(Op.Items[1].StringValue))
        else if K = 'raw' then
          Wr.WriteFramesRaw(BytesFromHex(Op.Items[1].StringValue))
        else if K = 'tell' then
        begin
          PushLog(Result, JsonInt(Wr.Tell));
          Continue;
        end
        else
        begin
          Closed := True;
          Wr.Close;
        end;
        PushLog(Result, JsonNull);
      except
        on E: Exception do
          PushLog(Result, JsonString(PyExcText(E)));
      end;
      if K = 'close' then
        Break;
    end;
    if not Closed then
      try
        Wr.Close;
        PushLog(Result, JsonNull);
      except
        on E: Exception do
          PushLog(Result, JsonString(PyExcText(E)));
      end;
    PushLog(Result, JsonString(HexOf(StreamBytes(S))));
  finally
    Wr.Free;
    S.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  C: TJsonValue;
  Got: string;
begin
  Bad := 0;
  for I := 0 to WaveCaseCount - 1 do
  begin
    C := JsonParse(WaveCases[I]);
    if Length(C.Keys) > 0 then
    begin
      if C.Keys[0] = 'r' then
        Got := JsonDump(RunReaderCase(C))
      else
        Got := JsonDump(RunWriterCase(C));
    end;
    if Got <> WaveExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 12 then
        WriteLn('golden ', I, ': ', Copy(WaveCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 500), LineEnding,
          '  expected ', Copy(WaveExpected[I], 1, 500));
    end;
    Check(Got = WaveExpected[I], 'wave golden ' + IntToStr(I));
  end;
end;

begin
  { CPython-written file: params and frame reads (probed) }
  LoadFromHex('524946463000000057415645666d74201000000001000200' +
    '44ac000010b1020004001000646174610c000000e80318fcd00730f8' +
    'b80b48f4');
  R := TWavRead.Create(MS);
  Params := R.GetParams;
  Check(Params.NChannels = 2, 'nchannels golden');
  Check(Params.SampWidth = 2, 'sampwidth golden');
  Check(Params.FrameRate = 44100, 'framerate golden');
  Check(Params.NFrames = 3, 'nframes golden');
  CheckStr('NONE', Params.CompType, 'comptype golden');
  CheckStr('not compressed', Params.CompName, 'compname golden');
  CheckStr('e80318fcd00730f8', HexOf(R.ReadFrames(2)),
    'readframes 2 golden');
  Check(R.Tell = 2, 'tell after 2 golden');
  CheckStr('b80b48f4', HexOf(R.ReadFrames(10)),
    'read rest golden');
  Check(R.Tell = 3, 'tell end golden');
  R.Rewind;
  Check(R.Tell = 0, 'rewind tell golden');
  CheckStr('e80318fc', HexOf(R.ReadFrames(1)), 'reread golden');
  R.SetPos(3);
  Check(Length(R.ReadFrames(1)) = 0, 'setpos end empty golden');
  ResetCatch;
  try R.SetPos(4);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('EWaveError', EClass, 'setpos class golden');
  CheckStr('position not in range', EMsg, 'setpos msg golden');
  Check(not R.GetMarkers, 'getmarkers none golden');
  ResetCatch;
  try R.GetMark(1);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('no marks', EMsg, 'getmark msg golden');
  R.Close;
  R.Free;
  MS.Free;

  { Pascal writer produces byte-identical file (probed) }
  MS := TMemoryStream.Create;
  W := TWavWrite.Create(MS);
  Params.NChannels := 2;
  Params.SampWidth := 2;
  Params.FrameRate := 44100;
  Params.NFrames := 0;
  Params.CompType := 'NONE';
  Params.CompName := 'not compressed';
  W.SetParams(Params);
  Frames := BytesFromHex('e80318fcd00730f8b80b48f4');
  W.WriteFrames(Frames);
  Check(W.Tell = 3, 'writer tell golden');
  W.Close;
  W.Free;
  CheckStr('524946463000000057415645666d74201000000001000200' +
    '44ac000010b1020004001000646174610c000000e80318fcd00730f8' +
    'b80b48f4',
    HexOf(StreamBytes(MS)), 'written bytes golden');
  MS.Free;

  { load errors (probed messages) }
  LoadFromHex('4e4f5045' + '0000000000000000000000000000000000000000');
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('file does not start with RIFF id', EMsg,
    'not riff msg golden');
  MS.Free;

  LoadFromHex('52494646' + '04000000' + '58585858');
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('not a WAVE file', EMsg, 'not wave msg golden');
  MS.Free;

  MS := TMemoryStream.Create;
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  Check(Caught, 'empty raises golden');
  CheckStr('EWaveEOFError', EClass, 'empty class golden (CPython: EOFError)');
  MS.Free;

  { unknown format tag 3 }
  LoadFromHex('52494646' + '1c000000' + '57415645' +
    '666d7420' + '10000000' +
    '03000100' + '401f0000' + '401f0000' + '0100' + '0800' +
    '64617461' + '02000000' + '0000');
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('unknown format: 3', EMsg, 'unknown fmt msg golden');
  MS.Free;

  { data before fmt }
  LoadFromHex('52494646' + '0e000000' + '57415645' +
    '64617461' + '02000000' + '0000');
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('data chunk before fmt chunk', EMsg,
    'data before fmt msg golden');
  MS.Free;

  { missing data chunk }
  LoadFromHex('52494646' + '18000000' + '57415645' +
    '666d7420' + '10000000' +
    '01000100' + '401f0000' + '401f0000' + '0100' + '0800');
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  { the RIFF size (24) cuts the fmt chunk short: CPython 3.12.13 reads
    it through the RIFF chunk and raises EOFError }
  CheckStr('EWaveEOFError', EClass, 'missing data class golden');
  CheckStr('', EMsg, 'missing data msg golden');
  MS.Free;

  { WAVE_FORMAT_EXTENSIBLE PCM (probed) }
  LoadFromHex('524946464800000057415645666d742028000000feff0200' +
    '80bb0000006504000600180016001800030000000100000000001000' +
    '800000aa00389b71646174610c000000010203040506010203040506');
  R := TWavRead.Create(MS);
  Params := R.GetParams;
  Check((Params.NChannels = 2) and (Params.SampWidth = 3) and
    (Params.FrameRate = 48000) and (Params.NFrames = 2),
    'extensible params golden');
  CheckStr('010203040506010203040506',
    HexOf(R.ReadFrames(2)), 'extensible frames golden');
  R.Close;
  R.Free;
  MS.Free;

  { extensible with bad subformat (probed message) }
  LoadFromHex('524946464800000057415645666d742028000000feff0200' +
    '80bb0000006504000600180016001800030000000100000000001000' +
    '800000aa00389b8e64617461' + '0c000000' +
    '010203040506010203040506');
  ResetCatch;
  try R := TWavRead.Create(MS);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('unknown extended format: ' +
    '00000001-0000-0010-8000-00aa00389b8e', EMsg,
    'ext bad subformat msg golden');
  MS.Free;

  { odd LIST chunk skipped with alignment (CPython 3.12.13; the RIFF
    size is the true 54 - with the 46 this test used to carry, CPython
    stops at the RIFF bound: fmt chunk and/or data chunk missing) }
  LoadFromHex('52494646' + '36000000' + '57415645' +
    '666d7420' + '10000000' +
    '01000100' + '401f0000' + '401f0000' + '0100' + '0800' +
    '4c495354' + '05000000' + '68656c6c6f' + '00' +
    '64617461' + '03000000' + '808182' + '00');
  R := TWavRead.Create(MS);
  Check(R.GetNFrames = 3, 'odd list nframes golden');
  CheckStr('808182', HexOf(R.ReadFrames(10)),
    'odd list frames golden');
  R.Close;
  R.Free;
  MS.Free;

  { writer parameter errors (probed messages) }
  MS := TMemoryStream.Create;
  W := TWavWrite.Create(MS);
  ResetCatch;
  try W.GetNChannels;
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('number of channels not set', EMsg,
    'get channels unset msg golden');
  ResetCatch;
  try W.GetParams;
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('not all parameters set', EMsg,
    'getparams unset msg golden');
  ResetCatch;
  try W.SetNChannels(0);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('bad # of channels', EMsg, 'set channels 0 msg golden');
  ResetCatch;
  try W.SetSampWidth(5);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('bad sample width', EMsg, 'set sampwidth msg golden');
  ResetCatch;
  try W.SetFrameRate(0);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('bad frame rate', EMsg, 'set framerate msg golden');
  ResetCatch;
  try W.SetCompType('ULAW', 'x');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('unsupported compression type', EMsg,
    'set comptype msg golden');
  ResetCatch;
  try W.WriteFrames(BytesOf([$00]));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('# channels not specified', EMsg,
    'write no params msg golden');
  ResetCatch;
  try W.Close;
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('# channels not specified', EMsg,
    'close no params msg golden');
  W.Free;
  MS.Free;

  { setparam after write + tell (probed) }
  MS := TMemoryStream.Create;
  W := TWavWrite.Create(MS);
  W.SetNChannels(1);
  W.SetSampWidth(1);
  W.SetFrameRate(8000);
  W.WriteFrames(BytesOf([$80]));
  Check(W.Tell = 1, 'writer tell after write golden');
  ResetCatch;
  try W.SetNChannels(2);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('cannot change parameters after starting to write',
    EMsg, 'set after write msg golden');
  W.Close;
  W.Free;
  MS.Free;

  { file IO roundtrip }
  ScratchFile := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_wavex_probe.wav';
  W := TWavWrite.CreateFromFile(ScratchFile);
  W.SetNChannels(1);
  W.SetSampWidth(2);
  W.SetFrameRate(22050);
  Frames := nil;
  for I := 0 to 99 do
  begin
    AppendU16LE(Frames, UInt32(I * 37 mod 65536));
  end;
  W.WriteFrames(Frames);
  W.Close;
  W.Free;
  R := TWavRead.CreateFromFile(ScratchFile);
  Check((R.GetNFrames = 100) and (R.GetFrameRate = 22050),
    'file roundtrip params golden');
  CheckStr(HexOf(Frames), HexOf(R.ReadFrames(100)),
    'file roundtrip frames golden');
  R.Close;
  R.Free;
  DeleteFile(ScratchFile);

  TestGoldens;

  if TestFinish <> 0 then
    Halt(1);
end.
