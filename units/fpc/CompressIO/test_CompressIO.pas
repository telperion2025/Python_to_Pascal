program test_CompressIO;

{ The files of bz2 and lzma, step by step as in CPython 3.12 (see
  src/compressio_goldens.py). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, StringX, TestKit, CompressIO,
  Bz2X, Lzma, GzipX;

{$I compressio_goldens.inc}

type
  TPipe = class(TBytesIO)
  public
    function Seekable: Boolean; override;
  end;

  TMachine = class
  public
    Buf: TBytesIO;
    Target: TIOBase;
    Decoder: TStreamDecompressor;
    constructor Create;
    destructor Destroy; override;
    procedure Fill(NewBuf: TBytesIO);
    function SetTarget(T: TIOBase): string;
    function OpenFile(const A: TStringArray): TCompressedFile;
    function Bytes(const Word: string; const A: TStringArray): string;
    function LzmaStep(const A: TStringArray): string;
    function Step(const Line: string): string;
    function Outcome(const Line: string): string;
  end;

function TPipe.Seekable: Boolean;
begin
  Result := False;
end;

constructor TMachine.Create;
begin
  inherited Create;
  Buf := TBytesIO.Create;
end;

destructor TMachine.Destroy;
begin
  Decoder.Free;
  Target.Free;
  Buf.Free;
  inherited Destroy;
end;

{ bytes as hex; long ones as their length and sum }
function Show(const B: TByteArray): string;
var
  V: Byte;
begin
  if Length(B) > 60 then
    Exit(Format('%d:%s', [Length(B),
      LowerCase(IntToHex(GzipX.Crc32Of(B), 8))]));
  Result := '';
  for V in B do
    Result := Result + LowerCase(IntToHex(V, 2));
  if Result = '' then
    Result := '-';
end;

{ text*count, or =hex }
function Payload(const Arg: string): TByteArray;
var
  P, I, Count: Integer;
  Part: TByteArray;
begin
  Result := nil;
  if Copy(Arg, 1, 1) = '=' then
  begin
    SetLength(Result, Length(Arg) div 2);
    for I := 0 to High(Result) do
      Result[I] := StrToInt('$' + Copy(Arg, 2 * I + 2, 2));
    Exit;
  end;
  P := Pos('*', Arg + '*');
  Count := 1;
  if P < Length(Arg) then
    Count := StrToInt(Copy(Arg, P + 1, MaxInt));
  Part := PyIO.BytesOf(StringReplace(Copy(Arg, 1, P - 1), '~', #10,
    [rfReplaceAll]));
  if Part = nil then
    Exit;
  SetLength(Result, Length(Part) * Count);
  for I := 0 to Count - 1 do
    Move(Part[0], Result[I * Length(Part)], Length(Part));
end;

{ None is an empty text for the arguments of open() }
function Optional(const Arg: string): string;
begin
  Result := Arg;
  if Arg = 'None' then
    Result := '';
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

{ a number, or - for None }
function Number(const Arg: string; None: Int64): Int64;
begin
  if Arg = '-' then
    Result := None
  else
    Result := StrToInt64(Arg);
end;

{ id:key=value:...;id... or - for None }
function FilterArg(const Arg: string): TLzmaFilterArray;
var
  Part, Option: string;
  Items, Pair: TStringArray;
  F: TLzmaFilter;
  I: Integer;
  V: Int64;
begin
  Result := nil;
  if Arg = '-' then
    Exit;
  for Part in Arg.Split([';']) do
  begin
    Items := Part.Split([':']);
    F := Lzma.LzmaFilter(StrToQWord(Items[0]));
    for I := 1 to High(Items) do
    begin
      Option := Items[I];
      Pair := Option.Split(['=']);
      V := StrToInt64(Pair[1]);
      case Pair[0] of
        'preset': F.Preset := V;
        'dict_size': F.DictSize := V;
        'lc': F.Lc := V;
        'lp': F.Lp := V;
        'pb': F.Pb := V;
        'mode': F.Mode := V;
        'nice_len': F.NiceLen := V;
        'mf': F.Mf := V;
        'depth': F.Depth := V;
        'dist': F.Dist := V;
        'start_offset': F.StartOffset := V;
      end;
    end;
    Insert(F, Result, Length(Result));
  end;
end;

{ the dictionary of _decode_filter_properties }
function ShowFilter(const F: TLzmaFilter): string;
begin
  Result := 'id=' + UIntToStr(F.Id);
  case F.Id of
    FILTER_LZMA1:
      Result := Format('dict_size=%u %s lc=%d lp=%d pb=%d', [F.DictSize,
        Result, F.Lc, F.Lp, F.Pb]);
    FILTER_LZMA2: Result := Format('dict_size=%u %s', [F.DictSize, Result]);
    FILTER_DELTA: Result := Format('dist=%u %s', [F.Dist, Result]);
  else
    { the offset 0 may also mean that there is none }
    if F.StartOffset <> 0 then
      Result := Result + Format(' start_offset=%u', [F.StartOffset]);
  end;
end;

function BoolStr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function Pack(const Module: string; const Data: TByteArray): TByteArray;
begin
  if Module = 'bz2' then
    Result := Bz2X.Bz2Compress(Data)
  else
    Result := Lzma.LzmaCompress(Data);
end;

function Unpack(const Module: string; const Data: TByteArray): TByteArray;
begin
  if Module = 'bz2' then
    Result := Bz2X.Bz2Decompress(Data)
  else
    Result := Lzma.LzmaDecompress(Data);
end;

procedure TMachine.Fill(NewBuf: TBytesIO);
begin
  { a file over the old buffer is not used any more }
  FreeAndNil(Target);
  Buf.Free;
  Buf := NewBuf;
end;

function TMachine.SetTarget(T: TIOBase): string;
begin
  Target.Free;
  Target := T;
  Result := Copy(T.PyClass, Pos('.', T.PyClass) + 1, MaxInt);
end;

{ the module, buf or a name, the mode, and the level or the four of lzma }
function TMachine.OpenFile(const A: TStringArray): TCompressedFile;
var
  Mode: string;
  Level, Format, Check: Integer;
  Preset: Int64;
  Filters: TLzmaFilterArray;
begin
  Mode := StringReplace(A[3], 'EMPTY', '', []);
  if A[1] = 'bz2' then
  begin
    Level := 9;
    if Length(A) > 4 then
      Level := StrToInt(A[4]);
    if A[2] = 'buf' then
      Exit(TBz2File.Create(Buf, Mode, Level));
    Exit(TBz2File.Create(A[2], Mode, Level));
  end;
  Format := -1;
  Check := -1;
  Preset := -1;
  Filters := nil;
  if Length(A) > 4 then
  begin
    Format := Number(A[4], -1);
    Check := StrToInt(A[5]);
    Preset := Number(A[6], -1);
    Filters := FilterArg(A[7]);
  end;
  if A[2] = 'buf' then
    Result := TLzmaFile.Create(Buf, Mode, Format, Check, Preset, Filters)
  else
    Result := TLzmaFile.Create(A[2], Mode, Format, Check, Preset, Filters);
end;

{ the steps that read or write bytes }
function TMachine.Bytes(const Word: string; const A: TStringArray): string;
var
  F: TCompressedFile;
  Data: TByteArray;
  Lines: TBytesList;
  I, N: Integer;
begin
  F := Target as TCompressedFile;
  Result := '';
  Lines := nil;
  case Word of
    'read': Result := Show(F.Read(StrToInt64(A[1])));
    'read1': Result := Show(F.Read1(StrToInt64(A[1])));
    'readline': Result := Show(F.ReadLine(StrToInt64(A[1])));
    'peek': Result := Show(F.Peek(StrToInt64(A[1])));
    'all': Result := Show(F.Read);
    'readinto':
      begin
        Data := nil;
        SetLength(Data, StrToInt(A[1]) + 1);
        N := F.ReadInto(@Data[0], StrToInt(A[1]));
        Result := IntToStr(N) + ' ' + Show(Copy(Data, 0, N));
      end;
    'lines', 'readlines':
      begin
        if Word = 'readlines' then
          Lines := F.ReadLines(StrToInt64(A[1]))
        else
          for Data in F do
            Insert(Data, Lines, Length(Lines));
        for I := 0 to High(Lines) do
        begin
          if I > 0 then
            Result := Result + ' ';
          Result := Result + Show(Lines[I]);
        end;
      end;
    'write': Result := IntToStr(F.Write(Payload(A[1])));
    'writelines':
      begin
        for I := 1 to High(A) do
          Insert(Payload(A[I]), Lines, Length(Lines));
        F.WriteLines(Lines);
        Result := 'None';
      end;
  end;
end;

{ the steps for the functions of lzma alone }
function TMachine.LzmaStep(const A: TStringArray): string;
var
  Data: TByteArray;
begin
  case A[0] of
    'compress':
      begin
        Data := Lzma.LzmaCompress(Payload(A[1]), StrToInt(A[2]),
          StrToInt(A[3]), Number(A[4], -1), FilterArg(A[5]));
        Fill(TBytesIO.Create(Data));
        Result := Show(Data);
      end;
    'decompress': Result := Show(Lzma.LzmaDecompress(Buf.GetValue,
      StrToInt(A[1]), Number(A[2], 0), FilterArg(A[3])));
    'encode': Result := Show(Lzma.LzmaEncodeFilterProperties(
      FilterArg(A[1])[0]));
    'decode': Result := ShowFilter(Lzma.LzmaDecodeFilterProperties(
      StrToQWord(A[1]), Payload(A[2])));
  else
    Result := 'no such step: ' + A[0];
  end;
end;

function TMachine.Step(const Line: string): string;
var
  A: TStringArray;
  Data: TByteArray;
  T: TBinaryIOBase;
  N: Integer;
  Opened: TIOBase;
  Text: TTextIOWrapper;
begin
  A := Line.Split([' ']);
  Result := '';
  case A[0] of
    'new':
      begin
        Data := nil;
        if Length(A) > 1 then
          Data := Payload(A[1]);
        Fill(TBytesIO.Create(Data));
      end;
    'pack': Fill(TBytesIO.Create(Concat(Buf.GetValue,
      Pack(A[1], Payload(A[2])))));
    'more': Fill(TBytesIO.Create(Concat(Buf.GetValue, Payload(A[1]))));
    'cut':
      begin
        Data := Buf.GetValue;
        Fill(TBytesIO.Create(Copy(Data, 0,
          Length(Data) - StrToInt(A[1]))));
      end;
    'flip':
      begin
        Data := Copy(Buf.GetValue);
        N := Length(Data) - StrToInt(A[1]);
        Data[N] := Data[N] xor StrToInt(A[2]);
        Fill(TBytesIO.Create(Data));
      end;
    'start': Result := IntToStr(Buf.Seek(0));
    'pipe': Fill(TPipe.Create(Buf.GetValue));
    'buf': Result := Show(Unpack(A[1], Buf.GetValue));
    'exact': Result := Show(Buf.GetValue);
    'file': Result := SetTarget(OpenFile(A));
    'open':
      begin
        if A[1] = 'bz2' then
        begin
          if A[2] = 'buf' then
            Opened := Bz2X.Bz2Open(Buf, A[3], 9, Optional(A[4]),
              Optional(A[5]), NewlineArg(A[6]))
          else
            Opened := Bz2X.Bz2Open(A[2], A[3], 9, Optional(A[4]),
              Optional(A[5]), NewlineArg(A[6]));
        end
        else if A[2] = 'buf' then
          Opened := Lzma.LzmaOpen(Buf, A[3], -1, -1, -1, nil,
            Optional(A[4]), Optional(A[5]), NewlineArg(A[6]))
        else
          Opened := Lzma.LzmaOpen(A[2], A[3], -1, -1, -1, nil,
            Optional(A[4]), Optional(A[5]), NewlineArg(A[6]));
        Result := SetTarget(Opened);
      end;
    'read', 'read1', 'readline', 'peek', 'readinto', 'lines', 'readlines',
    'all', 'write', 'writelines': Result := Bytes(A[0], A);
    'text', 'puttext':
      begin
        Text := Target as TTextIOWrapper;
        if A[0] = 'text' then
          Result := StringX.PythonAsciiStr(Text.Read)
        else
          Result := IntToStr(Text.Write(StringReplace(A[1], '~', #10,
            [rfReplaceAll])));
      end;
    'seek': Result := IntToStr(Target.Seek(StrToInt64(A[1]),
      StrToInt(A[2])));
    'tell': Result := IntToStr(Target.Tell);
    'readable': Result := BoolStr(Target.Readable);
    'writable': Result := BoolStr(Target.Writable);
    'seekable': Result := BoolStr(Target.Seekable);
    'closed': Result := BoolStr(Target.Closed);
    'fileno': Result := BoolStr(Target.Fileno > 2);
    'flush', 'close':
      begin
        if A[0] = 'flush' then
          Target.Flush
        else
          Target.Close;
        Result := 'None';
      end;
    'disk':
      begin
        T := PyIO.OpenBinary(A[2], 'rb');
        try
          Result := Show(Unpack(A[1], T.Read));
        finally
          T.Free;
        end;
      end;
    'decoder':
      begin
        FreeAndNil(Decoder);
        Result := 'BZ2Decompressor';
        if A[1] = 'bz2' then
          Decoder := TBz2Decompressor.Create
        else
        begin
          Decoder := TLzmaDecompressor.Create(StrToInt(A[2]),
            Number(A[3], 0), FilterArg(A[4]));
          Result := 'LZMADecompressor';
        end;
      end;
    'feed':
      begin
        Data := Decoder.Decompress(Buf.Read(StrToInt(A[1])),
          StrToInt64(A[2]));
        Result := Format('%s %s %s %s', [Show(Data), BoolStr(Decoder.Eof),
          BoolStr(Decoder.NeedsInput), Show(Decoder.UnusedData)]);
      end;
    'check': Result := IntToStr((Decoder as TLzmaDecompressor).Check);
  else
    Result := LzmaStep(A);
  end;
end;

function TMachine.Outcome(const Line: string): string;
begin
  try
    Result := Step(Line);
  except
    on E: EPyError do
      Result := '!' + E.PyName + ': ' + E.Message;
    on E: Exception do
      Result := '!' + StringReplace(E.ClassName, 'ECodecs', '', []) + ': ' +
        E.Message;
  end;
end;

procedure TestSteps;
var
  M: TMachine;
  I: Integer;
  Old, Dir: string;
  Found: TSearchRec;
begin
  Old := GetCurrentDir;
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_compressio_' +
    IntToStr(GetProcessID);
  Check(CreateDir(Dir) and SetCurrentDir(Dir), 'a directory for the files');
  M := TMachine.Create;
  try
    for I := 0 to High(CioSteps) do
      CheckStr(CioSteps[I, 1], M.Outcome(CioSteps[I, 0]),
        Format('step %d: %s', [I, Copy(CioSteps[I, 0], 1, 60)]));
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
  if Bz2X.Bz2Available and Lzma.LzmaAvailable then
    TestSteps
  else
    WriteLn('libbz2 or liblzma is not installed: nothing to test');
  if TestFinish <> 0 then
    Halt(1);
end.
