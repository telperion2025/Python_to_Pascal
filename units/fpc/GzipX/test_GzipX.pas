program test_GzipX;

{ Console test runner for GzipX. Expected values from real
  CPython 3.12 gzip/zlib (probed 2026-12-11). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, StringX, Warnings, ArgParse,
  ContextLib,
  TestKit, GzipX;

function StrBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(Ord(S[I]));
end;

function BytesStr(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

function HexOf(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + LowerCase(IntToHex(B[I], 2));
end;

function BytesConcat2(const A, B: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to High(A) do
    Result[I] := A[I];
  for I := 0 to High(B) do
    Result[Length(A) + I] := B[I];
end;

function HexMaskOS(const H: string): string;
{ gzip header byte 9 (OS) differs by system (macOS 0x13,
  Linux 0x03, Windows 0x0A); mask it so goldens are portable. }
begin
  Result := H;
  if Length(Result) >= 20 then
  begin
    Result[19] := 'X';
    Result[20] := 'X';
  end;
end;

var
  Data: TByteArray;
  Out1: TByteArray;
  EMsg: string;
  Caught: Boolean;
  MS: TMemoryStream;
  GF: TGzipFile;
  TmpPath: string;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;


{$I gzip_goldens.inc}
{$I gzipfile_goldens.inc}

function GzUnhex(const H: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(H, 2 * I + 1, 2));
end;

{ CPython 3.12.13 goldens (src/gzip_goldens.py): gzip.compress bytes
  and gzip.decompress outcomes. }
procedure TestGoldens;
var
  I: Integer;
  Got, Expected: string;
begin
  for I := 0 to GzCompCount - 1 do
  begin
    Expected := GzCompExpected[I];
    Got := HexOf(GzipCompressBytes(GzUnhex(GzCompData[I]), GzCompLevel[I],
      GzCompMtime[I]));
    {$IFNDEF LINUX}
    { zlib writes the system into its header }
    if GzCompMtime[I] = 0 then
    begin
      Expected := HexMaskOS(Expected);
      Got := HexMaskOS(Got);
    end;
    {$ENDIF}
    CheckStr(Expected, Got, Format('golden compress %d', [I]));
  end;
  for I := 0 to GzDecCount - 1 do
  begin
    try
      Got := 'OK ' + HexOf(GzipDecompressBytes(GzUnhex(GzDecData[I])));
    except
      on E: EBadGzipFile do
        Got := 'BadGzipFile ' + E.Message;
      on E: EZlibError do
        Got := 'zlib.error ' + E.Message;
      on E: EPyEOFError do
        Got := 'EOFError ' + E.Message;
    end;
    CheckStr(GzDecExpected[I], Got, Format('golden decompress %d', [I]));
  end;
end;

{ ---- the steps of src/gzipfile_goldens.py ---- }

type
  TMachine = class
  public
    Buf: TBytesIO;
    Target: TIOBase;
    Raw: TBinaryIOBase;
    constructor Create;
    destructor Destroy; override;
    procedure Fill(const Data: TByteArray);
    function SetTarget(T: TIOBase): string;
    function Command(const Args: array of string): string;
    function Step(const Line: string): string;
    function Outcome(const Line: string): string;
  end;

constructor TMachine.Create;
begin
  inherited Create;
  Buf := TBytesIO.Create;
end;

destructor TMachine.Destroy;
begin
  Target.Free;
  Raw.Free;
  Buf.Free;
  inherited Destroy;
end;

{ bytes as hex; long ones as their length and sum }
function Show(const B: TByteArray): string;
begin
  if Length(B) > 60 then
    Exit(Format('%d:%s', [Length(B),
      LowerCase(IntToHex(GzipX.Crc32Of(B), 8))]));
  Result := HexOf(B);
  if Result = '' then
    Result := '-';
end;

{ text*count, or =hex }
function Payload(const Arg: string): TByteArray;
var
  P, I, Count: Integer;
  Part, All: string;
begin
  if Copy(Arg, 1, 1) = '=' then
    Exit(GzUnhex(Copy(Arg, 2, MaxInt)));
  P := Pos('*', Arg);
  Count := 1;
  Part := Arg;
  if P > 0 then
  begin
    Count := StrToInt(Copy(Arg, P + 1, MaxInt));
    Part := Copy(Arg, 1, P - 1);
  end;
  Part := StringReplace(Part, '~', #10, [rfReplaceAll]);
  All := '';
  SetLength(All, Length(Part) * Count);
  for I := 0 to Count - 1 do
    if Part <> '' then
      Move(Part[1], All[I * Length(Part) + 1], Length(Part));
  Result := StrBytes(All);
end;

function NoneName(const Arg: string): string;
begin
  if Arg = 'None' then
    Result := GzipNoName
  else
    Result := Arg;
end;

function NoneEmpty(const Arg: string): string;
begin
  if Arg = 'None' then
    Result := ''
  else
    Result := Arg;
end;

function NewlineArg(const Arg: string): string;
begin
  case Arg of
    'EMPTY': Result := '';
    'LF': Result := #10;
    'CRLF': Result := #13#10;
  else
    Result := NewlineNone;
  end;
end;

function BoolStr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function ReadDisk(const Name: string; Count: Integer): TByteArray;
var
  F: TBinaryIOBase;
begin
  F := PyIO.OpenBinary(Name, 'rb');
  try
    Result := F.Read(Count);
  finally
    F.Free;
  end;
end;

procedure TMachine.Fill(const Data: TByteArray);
begin
  { a file over the old buffer is not used any more }
  Target.Free;
  Target := nil;
  Buf.Free;
  Buf := TBytesIO.Create(Data);
end;

function TMachine.SetTarget(T: TIOBase): string;
begin
  Target.Free;
  Target := T;
  if T is TTextIOWrapper then
    Result := 'TextIOWrapper'
  else
    Result := 'GzipFile';
end;

function TMachine.Command(const Args: array of string): string;
var
  Output: TBytesIO;
  Data: TByteArray;
  Text, Err: string;
  Code: Integer;
begin
  Output := TBytesIO.Create;
  try
    Text := '';
    try
      Code := GzipX.GzipCommand(Args, Buf, Output, Err);
    except
      on E: EArgParseHelp do
      begin
        Text := E.Message;
        Code := 0;
      end;
      on E: EArgumentError do
      begin
        Err := E.StderrText;
        Code := 2;
      end;
    end;
    Data := Output.GetValue;
    if (Length(Data) > 1) and (Data[0] = $1F) and (Data[1] = $8B) then
      Data := BytesConcat2(BytesConcat2(Copy(Data, 0, 4), Copy(Data, 8, 2)),
        GzipX.GzipDecompressBytes(Data));
    Result := Format('(%d, %s, ''%s'', %s)', [Code,
      StringX.PythonAsciiStr(Text), Show(Data),
      StringX.PythonAsciiStr(Err)]);
  finally
    Output.Free;
  end;
end;

function TMachine.Step(const Line: string): string;
var
  A, Rest: TStringArray;
  Data: TByteArray;
  T: TBinaryIOBase;
  Name, Mode: string;
  N, I: Integer;

  function Gz: TGzipFile;
  begin
    Result := Target as TGzipFile;
  end;

begin
  A := Line.Split([' ']);
  Result := '';
  case A[0] of
    'new':
      begin
        Data := nil;
        if Length(A) > 1 then
          Data := Payload(A[1]);
        Fill(Data);
      end;
    'pack': Fill(BytesConcat2(Buf.GetValue, GzipX.GzipCompressBytes(
      Payload(A[1]), 6, StrToInt64(A[2]))));
    'more': Fill(BytesConcat2(Buf.GetValue, Payload(A[1])));
    'cut':
      begin
        Data := Buf.GetValue;
        Fill(Copy(Data, 0, Length(Data) - StrToInt(A[1])));
      end;
    'flip':
      begin
        Data := Copy(Buf.GetValue);
        N := Length(Data) - StrToInt(A[1]);
        Data[N] := Data[N] xor StrToInt(A[2]);
        Fill(Data);
      end;
    'start': Result := IntToStr(Buf.Seek(0));
    'buf':
      begin
        Data := Buf.GetValue;
        Result := HexOf(Copy(Data, 0, 10)) + ' ' +
          Show(GzipX.GzipDecompressBytes(Data));
      end;
    'exact': Result := Show(Buf.GetValue);
    'raw':
      begin
        FreeAndNil(Target);
        FreeAndNil(Raw);
        Raw := PyIO.OpenBinary(A[1], A[2]);
      end;
    'rawclose': Raw.Close;
    'gz':
      begin
        T := Raw;
        if A[1] = 'buf' then
          T := Buf;
        N := -1;
        if A[5] = 'None' then
          Result := SetTarget(TGzipFile.Create(NoneName(A[2]),
            NoneEmpty(A[3]), StrToInt(A[4]), T))
        else
          Result := SetTarget(TGzipFile.Create(NoneName(A[2]),
            NoneEmpty(A[3]), StrToInt(A[4]), T, StrToInt64(A[5])));
      end;
    'file': Result := SetTarget(TGzipFile.CreateFromFile(A[1],
      NoneEmpty(A[2]), StrToInt(A[3]), StrToInt64(A[4])));
    'open':
      if A[1] = 'buf' then
        Result := SetTarget(GzipX.GzipOpen(Buf, A[2], 9, NoneEmpty(A[3]),
          NoneEmpty(A[4]), NewlineArg(A[5])))
      else
        Result := SetTarget(GzipX.GzipOpen(A[1], A[2], 9, NoneEmpty(A[3]),
          NoneEmpty(A[4]), NewlineArg(A[5])));
    'read': Result := Show(Gz.Read(StrToInt64(A[1])));
    'read1': Result := Show(Gz.Read1(StrToInt64(A[1])));
    'readline': Result := Show(Gz.ReadLine(StrToInt64(A[1])));
    'peek': Result := Show(Gz.Peek(StrToInt64(A[1])));
    'readinto':
      begin
        Data := nil;
        SetLength(Data, StrToInt(A[1]) + 1);
        N := Gz.ReadInto(@Data[0], StrToInt(A[1]));
        Result := IntToStr(N) + ' ' + Show(Copy(Data, 0, N));
      end;
    'lines':
      for Data in Gz do
      begin
        if Result <> '' then
          Result := Result + ' ';
        Result := Result + Show(Data);
      end;
    'all': Result := Show(Gz.Read);
    'write': Result := IntToStr(Gz.Write(Payload(A[1])));
    'text': Result := StringX.PythonAsciiStr(
      (Target as TTextIOWrapper).Read);
    'puttext': Result := IntToStr((Target as TTextIOWrapper).Write(
      StringReplace(A[1], '~', #10, [rfReplaceAll])));
    'seek': Result := IntToStr(Gz.Seek(StrToInt64(A[1]), StrToInt(A[2])));
    'tell': Result := IntToStr(Target.Tell);
    'readable': Result := BoolStr(Target.Readable);
    'writable': Result := BoolStr(Target.Writable);
    'seekable': Result := BoolStr(Target.Seekable);
    'isatty': Result := BoolStr(Target.IsATTY);
    'closed': Result := BoolStr(Target.Closed);
    'rewind', 'flush', 'close', 'flushmode':
      begin
        case A[0] of
          'rewind': Gz.Rewind;
          'flush': Gz.Flush;
          'close': Target.Close;
        else
          Gz.FlushMode(StrToInt(A[1]));
        end;
        Result := 'None';
      end;
    'mode': Result := IntToStr(Gz.ModeCode);
    'mtime':
      if Gz.Mtime < 0 then
        Result := 'None'
      else
        Result := IntToStr(Gz.Mtime);
    'name': Result := StringX.PythonAsciiStr(Gz.Name);
    'fileno': Result := BoolStr(Gz.Fileno > 2);
    'repr': Result := Gz.Repr;
    'disk':
      begin
        Data := ReadDisk(A[1], -1);
        if (Length(Data) > 1) and (Data[0] = $1F) and (Data[1] = $8B) then
          Data := GzipX.GzipDecompressBytes(Data);
        Result := Show(Data);
      end;
    'head': Result := HexOf(ReadDisk(A[1], StrToInt(A[2])));
    'put':
      begin
        T := PyIO.OpenBinary(A[1], 'wb');
        T.Write(Payload(A[2]));
        T.Free;
      end;
    'exists': Result := BoolStr(FileExists(A[1]));
    'command':
      begin
        Rest := nil;
        SetLength(Rest, High(A));
        for I := 1 to High(A) do
          Rest[I - 1] := A[I];
        Result := Command(Rest);
      end;
  else
    Result := 'no such step: ' + Line;
  end;
end;

function TMachine.Outcome(const Line: string): string;
var
  Catcher: TCatchWarnings;
  I, Before: Integer;
  Reg: TWarnRegistry;
begin
  Reg := Warnings.DefaultWarnings;
  Catcher := TCatchWarnings.Create(Reg, True);
  Catcher.Enter;
  Before := Reg.RecordCount;
  try
    Warnings.SimpleFilter(waAlways);
    try
      Result := Step(Line);
    except
      on E: EPyError do
        Result := '!' + E.PyName + ': ' + E.Message;
      on E: Exception do
        Result := '!' + StringReplace(E.ClassName, 'ECodecs', '', []) +
          ': ' + E.Message;
    end;
    for I := Before to Reg.RecordCount - 1 do
      Result := Result + ' [' + Warnings.CategoryDisplayName(
        Reg.GetRecord(I).Category) + ': ' + Reg.GetRecord(I).Message + ']';
  finally
    Catcher.Exit(Default(TContextExcInfo));
    Catcher.Free;
  end;
end;

procedure TestSteps;
var
  M: TMachine;
  I: Integer;
  Old, Dir, Got: string;
  Found: TSearchRec;
begin
  Old := GetCurrentDir;
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_gzipx_' +
    IntToStr(GetProcessID);
  Check(CreateDir(Dir) and SetCurrentDir(Dir), 'a directory for the files');
  M := TMachine.Create;
  try
    for I := 0 to High(GzSteps) do
    begin
      Got := M.Outcome(GzSteps[I, 0]);
      CheckStr(GzSteps[I, 1], Got, Format('step %d: %s', [I,
        Copy(GzSteps[I, 0], 1, 60)]));
    end;
  finally
    M.Free;
    if FindFirst('*', faAnyFile, Found) = 0 then
      repeat
        if Found.Attr and faDirectory = 0 then
          DeleteFile(Found.Name);
      until FindNext(Found) <> 0;
    FindClose(Found);
    SetCurrentDir(Old);
    RemoveDir(Dir);
  end;
end;

begin
  { CRC32 known vector }
  CheckInt64($CBF43926, Crc32Of(StrBytes('123456789')),
    'crc32 check vector golden');

  { byte-identical with CPython gzip.compress(mtime=0) }
  Data := StrBytes('hello hello hello');
  CheckStr(HexMaskOS('1f8b0800000000000213cb48cdc9c957c84090008088f9e511000000'),
    HexMaskOS(HexOf(GzipCompressBytes(Data, 9, 0))), 'compress lvl9 mtime0 golden');
  CheckStr(HexMaskOS('1f8b0800000000000013cb48cdc9c957c84090008088f9e511000000'),
    HexMaskOS(HexOf(GzipCompressBytes(Data, 6, 0))), 'compress lvl6 mtime0 golden');
  CheckStr(HexMaskOS('1f8b0800000000000413cb48cdc9c957c84090008088f9e511000000'),
    HexMaskOS(HexOf(GzipCompressBytes(Data, 1, 0))), 'compress lvl1 mtime0 golden');
  CheckStr(HexMaskOS('1f8b0800000000000413011100eeff68656c6c6f2068656c6c6f2068656c6c6f8088f9e511000000'),
    HexMaskOS(HexOf(GzipCompressBytes(Data, 0, 0))), 'compress lvl0 mtime0 golden');

  { roundtrips }
  Out1 := GzipDecompressBytes(GzipCompressBytes(Data, 6, 0));
  CheckStr('hello hello hello', BytesStr(Out1), 'roundtrip golden');
  Out1 := GzipDecompressBytes(GzipCompressBytes([], 9, 0));
  CheckInt(0, Length(Out1), 'empty roundtrip golden');
  Out1 := GzipDecompressBytes([]);
  CheckInt(0, Length(Out1), 'decompress empty input golden');

  { manual header with explicit mtime }
  Out1 := GzipCompressBytes(Data, 6, 1234567890);
  Check((Out1[0] = $1F) and (Out1[1] = $8B) and (Out1[2] = 8) and
    (Out1[3] = 0), 'manual header magic golden');
  Check((Out1[4] = Byte(1234567890 and $FF)) and
    (Out1[9] = $FF), 'manual header mtime/os golden');
  CheckStr('hello hello hello',
    BytesStr(GzipDecompressBytes(Out1)), 'manual header roundtrip golden');

  { multi-member }
  Out1 := GzipDecompressBytes(
    BytesConcat2(GzipCompressBytes(StrBytes('ab'), 9, 0),
                 GzipCompressBytes(StrBytes('cd'), 9, 0)));
  CheckStr('abcd', BytesStr(Out1), 'multi member golden');

  { errors }
  ResetCatch;
  try GzipDecompressBytes(StrBytes('hello'));
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EBadGzipFile:Not a gzipped file (b''he'')', EMsg,
    'not gzipped msg golden');

  Data := GzipCompressBytes(StrBytes('hello hello hello'), 9, 0);
  Data[Length(Data) - 8] := Data[Length(Data) - 8] xor $FF;
  ResetCatch;
  try GzipDecompressBytes(Data);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EBadGzipFile:CRC check failed', EMsg, 'crc corrupt msg golden');

  Data := GzipCompressBytes(StrBytes('hello hello hello'), 9, 0);
  SetLength(Data, 12);
  ResetCatch;
  try GzipDecompressBytes(Data);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EPyEOFError:Compressed file ended before the end-of-stream marker was reached',
    EMsg, 'truncated msg golden');

  Data := GzipCompressBytes(StrBytes('hello hello hello'), 9, 0);
  SetLength(Data, Length(Data) + 4);
  Data[Length(Data) - 4] := Byte('j');
  Data[Length(Data) - 3] := Byte('u');
  Data[Length(Data) - 2] := Byte('n');
  Data[Length(Data) - 1] := Byte('k');
  ResetCatch;
  try GzipDecompressBytes(Data);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EBadGzipFile:Not a gzipped file (b''ju'')', EMsg,
    'trailing junk msg golden');

  { GzipFile over stream: write bytes match CPython GzipFile }
  MS := TMemoryStream.Create;
  GF := TGzipFile.CreateFromStream(MS, 'wb', 6, 0);
  GF.WriteText('abc');
  GF.WriteText('def');
  GF.Close;
  SetLength(Out1, MS.Size);
  MS.Position := 0;
  if MS.Size > 0 then
    MS.ReadBuffer(Out1[0], MS.Size);
  CheckStr('1f8b08000000000000ff4b4c4a4e494d0300ef398e4b06000000',
    HexOf(Out1), 'GzipFile wb bytes golden');
  GF.Free;

  { GzipFile read + seek }
  MS.Position := 0;
  GF := TGzipFile.CreateFromStream(MS, 'rb');
  CheckInt(1, GF.ModeCode, 'GzipFile read modecode golden');
  CheckStr('abcdef', GF.ReadText, 'GzipFile read golden');
  GF.SeekFromStart(2);
  CheckInt64(2, GF.Tell, 'GzipFile tell golden');
  CheckStr('cdef', GF.ReadText, 'GzipFile seek read golden');
  GF.Close;
  GF.Free;
  MS.Free;

  { GzipFile over file }
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_gzipx_test.gz';
  GF := TGzipFile.CreateFromFile(TmpPath, 'wb', 9, 0);
  GF.WriteText('file-content');
  GF.Close;
  GF.Free;
  GF := TGzipFile.CreateFromFile(TmpPath, 'rb');
  CheckStr('file-content', GF.ReadText, 'GzipFile file roundtrip golden');
  GF.Close;
  GF.Free;
  DeleteFile(TmpPath);

  TestGoldens;
  TestSteps;

  if TestFinish <> 0 then
    Halt(1);
end.
