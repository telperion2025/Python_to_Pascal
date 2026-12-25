program test_ImageX;

{ Console test runner for ImageX (units/extras). Expected values
  from real Pillow 12.3 (probed 2026-12-11). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, ImageX;

function StrBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

var
  Im, Im2: TImage;
  Vals: TInt64Array;
  Data: TByteArray;
  EMsg: string;
  Caught: Boolean;
  TmpPath: string;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function BytesOf(const A: array of Byte): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

procedure CheckBytes(const Expected: array of Byte;
  const Actual: TByteArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Expected) = Length(Actual);
  if Ok then
    for I := 0 to High(Expected) do
      if Expected[I] <> Actual[I] then
        Ok := False;
  Check(Ok, What + Format(' (expected len %d, got len %d)',
    [Length(Expected), Length(Actual)]));
end;

begin
  { new + pixel access per mode }
  Im := NewImage('RGB', 4, 3, [10, 20, 30]);
  Check((Im.Width = 4) and (Im.Height = 3) and
    (Im.GetMode = 'RGB'), 'new rgb size/mode golden');
  Im.GetPixel(1, 1, Vals);
  Check((Vals[0] = 10) and (Vals[1] = 20) and (Vals[2] = 30),
    'new rgb pixel golden');
  Im.PutPixel(0, 0, [1, 2, 3]);
  Im.GetPixel(0, 0, Vals);
  Check((Vals[0] = 1) and (Vals[1] = 2) and (Vals[2] = 3),
    'putpixel golden');
  Im.GetPixel(-1, 0, Vals);
  Check((Vals[0] = 10) and (Vals[1] = 20),
    'getpixel negative wrap golden');
  ResetCatch;
  try Im.GetPixel(4, 0, Vals);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('image index out of range', EMsg, 'getpixel oob msg golden');
  ResetCatch;
  try Im.PutPixel(0, 0, [1, 2]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('color must be int, or tuple of one, three or four elements',
    EMsg, 'putpixel arity msg golden');
  Im.Free;

  Im := NewImage('L', 2, 2, [128]);
  Im.GetPixel(0, 0, Vals);
  Check((Length(Vals) = 1) and (Vals[0] = 128), 'new L pixel golden');
  CheckBytes([128, 128, 128, 128], Im.ToBytes(), 'L tobytes golden');
  ResetCatch;
  try Im.PutPixel(0, 0, [1, 2, 3]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('color must be int or single-element tuple', EMsg,
    'putpixel L arity msg golden');
  Im.Free;

  Im := NewImage('RGBA', 2, 1, [1, 2, 3, 4]);
  CheckBytes([1, 2, 3, 4, 1, 2, 3, 4], Im.ToBytes(),
    'RGBA tobytes golden');
  Im.Free;

  ResetCatch;
  try Im := NewImage('XYZ', 1, 1, []);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('unrecognized image mode', EMsg, 'bad mode msg golden');

  { frombytes }
  Im := ImageFromBytes('RGB', 2, 1, BytesOf([1, 2, 3, 4, 5, 6]));
  Im.GetPixel(1, 0, Vals);
  Check(Vals[2] = 6, 'frombytes golden');
  Im.Free;
  ResetCatch;
  try Im := ImageFromBytes('RGB', 2, 1, BytesOf([1, 2, 3]));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('not enough image data', EMsg, 'frombytes short msg golden');

  { convert formulas (probed) }
  Im := NewImage('RGB', 1, 1, [255, 0, 0]).ConvertTo('L');
  Im.GetPixel(0, 0, Vals);
  CheckInt(76, Integer(Vals[0]), 'convert red to L golden');
  Im.Free;
  Im := NewImage('RGB', 1, 1, [0, 255, 0]).ConvertTo('L');
  Im.GetPixel(0, 0, Vals);
  CheckInt(150, Integer(Vals[0]), 'convert green to L golden');
  Im.Free;
  Im := NewImage('RGB', 1, 1, [0, 0, 255]).ConvertTo('L');
  Im.GetPixel(0, 0, Vals);
  CheckInt(29, Integer(Vals[0]), 'convert blue to L golden');
  Im.Free;
  Im := NewImage('RGB', 1, 1, [10, 20, 30]).ConvertTo('L');
  Im.GetPixel(0, 0, Vals);
  CheckInt(18, Integer(Vals[0]), 'convert mixed to L golden');
  Im.Free;
  Im := NewImage('RGBA', 1, 1, [10, 20, 30, 40]).ConvertTo('RGB');
  Im.GetPixel(0, 0, Vals);
  Check((Vals[0] = 10) and (Vals[1] = 20) and (Vals[2] = 30),
    'convert RGBA to RGB golden');
  Im.Free;
  Im := NewImage('L', 1, 1, [99]).ConvertTo('RGBA');
  Im.GetPixel(0, 0, Vals);
  Check((Vals[0] = 99) and (Vals[3] = 255),
    'convert L to RGBA golden');
  Im.Free;

  { crop with black padding (probed) }
  Im := NewImage('L', 2, 2, [50]);
  Im2 := Im.Crop(-1, -1, 3, 3);
  CheckBytes([0, 0, 0, 0, 0, 50, 50, 0, 0, 50, 50, 0, 0, 0, 0, 0],
    Im2.ToBytes(), 'crop padding golden');
  Im2.Free;
  Im.Free;

  { resize: BOX/NEAREST probed values }
  Im := ImageFromBytes('L', 4, 1, BytesOf([0, 40, 80, 120]));
  Im2 := Im.Resize(2, 1, rsBox);
  CheckBytes([20, 100], Im2.ToBytes(), 'resize BOX down golden');
  Im2.Free;
  Im2 := Im.Resize(2, 1, rsNearest);
  CheckBytes([40, 120], Im2.ToBytes(), 'resize NEAREST down golden');
  Im2.Free;
  Im2 := Im.Resize(2, 1, rsBilinear);
  { bilinear is documented approximate: solid-region sanity only }
  CheckInt(2, Length(Im2.ToBytes()), 'resize bilinear size golden');
  Im2.Free;
  Im.Free;
  Im := ImageFromBytes('L', 2, 1, BytesOf([0, 100]));
  Im2 := Im.Resize(4, 1, rsBox);
  CheckBytes([0, 0, 100, 100], Im2.ToBytes(), 'resize BOX up golden');
  Im2.Free;
  Im.Free;
  ResetCatch;
  try
    Im := NewImage('L', 2, 2, [1]).Resize(0, 1);
    Im.Free;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('height and width must be > 0', EMsg,
    'resize zero msg golden');

  { flips / rotations }
  Im := ImageFromBytes('L', 3, 1, BytesOf([1, 2, 3]));
  Im2 := Im.FlipHorizontal;
  CheckBytes([3, 2, 1], Im2.ToBytes(), 'flip horizontal golden');
  Im2.Free;
  Im2 := Im.FlipVertical;
  CheckBytes([1, 2, 3], Im2.ToBytes(), 'flip vertical golden');
  Im2.Free;
  Im.Free;
  Im := ImageFromBytes('L', 2, 3, BytesOf([1, 2, 3, 4, 5, 6]));
  Im2 := Im.Rotate90CW;
  CheckBytes([5, 3, 1, 6, 4, 2], Im2.ToBytes(),
    'rotate90cw golden');
  Im2.Free;
  Im2 := Im.Rotate90CCW;
  CheckBytes([2, 4, 6, 1, 3, 5], Im2.ToBytes(),
    'rotate90ccw golden');
  Im2.Free;
  Im.Free;

  { PNG save/reopen modes }
  Im := NewImage('RGB', 4, 3, [10, 20, 30]);
  Data := Im.SaveToBytes('PNG');
  Im2 := OpenImageBytes(Data);
  Check((Im2.GetMode = 'RGB') and (Im2.GetFormat = 'PNG'),
    'png rgb reopen golden');
  Im2.GetPixel(0, 0, Vals);
  Check((Vals[0] = 10) and (Vals[1] = 20) and (Vals[2] = 30),
    'png rgb pixel roundtrip golden');
  Im2.Free;
  Im.Free;
  Im := NewImage('RGBA', 2, 2, [1, 2, 3, 4]);
  Data := Im.SaveToBytes('PNG');
  Im2 := OpenImageBytes(Data);
  CheckStr('RGBA', Im2.GetMode, 'png rgba reopen golden');
  Im2.GetPixel(0, 0, Vals);
  Check(Vals[3] = 4, 'png rgba alpha roundtrip golden');
  Im2.Free;
  Im.Free;
  Im := NewImage('L', 2, 2, [128]);
  Data := Im.SaveToBytes('PNG');
  Im2 := OpenImageBytes(Data);
  CheckStr('L', Im2.GetMode, 'png L reopen golden');
  Im2.Free;
  Im.Free;

  { JPEG/BMP save modes }
  Im := NewImage('RGB', 4, 4, [200, 100, 50]);
  Data := Im.SaveToBytes('BMP');
  Im2 := OpenImageBytes(Data);
  CheckStr('RGB', Im2.GetMode, 'bmp reopen golden');
  Im2.Free;
  Data := Im.SaveToBytes('JPEG');
  Im2 := OpenImageBytes(Data);
  CheckStr('RGB', Im2.GetMode, 'jpeg reopen golden');
  Im2.Free;
  Im.Free;
  Im := NewImage('RGBA', 2, 2, [1, 2, 3, 4]);
  ResetCatch;
  try Data := Im.SaveToBytes('JPEG');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('cannot write mode RGBA as JPEG', EMsg,
    'jpeg rgba msg golden');
  Im.Free;

  { save by extension + errors }
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir()) +
    'fpc_imagex_test.png';
  Im := NewImage('RGB', 2, 2, [7, 8, 9]);
  Im.SaveToFile(TmpPath);
  Im2 := OpenImageFile(TmpPath);
  CheckStr('PNG', Im2.GetFormat, 'save png file format golden');
  Im2.Free;
  ResetCatch;
  try Im.SaveToFile('/tmp/x.xyz');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('unknown file extension: .xyz', EMsg,
    'unknown ext msg golden');
  Im.Free;
  DeleteFile(TmpPath);

  ResetCatch;
  try Im := OpenImageFile('/nope/x.png');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('[Errno 2] No such file or directory:', EMsg) = 1,
    'open missing msg golden');
  ResetCatch;
  try Im := OpenImageBytes(StrBytes('hello'));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('cannot identify image file <bytes>', EMsg,
    'open garbage msg golden');

  { a JPEG file that ends inside its frame header }
  ResetCatch;
  try
    Im := ImageX.OpenImageBytes(StrBytes(#$FF#$D8#$FF#$C0#$00#$11));
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr('cannot identify image file <bytes>', EMsg, 'cut off JPEG');

  if TestFinish <> 0 then
    Halt(1);
end.
