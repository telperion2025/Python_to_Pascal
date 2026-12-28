program test_Brotli;

{ Does what src/brotli_goldens.py does with the Python package brotli 1.2.1
  and compares the results. Compressing is tested only where libbrotlienc is
  found. Its output is that of the Python package only for the same version,
  so with another one the test looks whether the source comes back. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, PyIO, Base64X, GzipX, TestKit, BrotliDecoder,
  Brotli;

{$I brotli_goldens.inc}

var
  { of the row }
  F: TStringArray;
  { of the last row "data" }
  Data: TByteArray;
  { all that a compressor gave for the row }
  Packed_: TByteArray;
  SameVersion: Boolean;

{ make_data of the generator }
function MakeData(const Spec: string): TByteArray;
const
  WORDS: array[0..24] of string = ('alpha', 'beta', 'gamma', 'delta', 'one',
    'two', 'three', '{"key":', '}', #13#10, 'Lorem', 'ipsum', 'dolor', '0',
    '12345', #$C3#$A9't'#$C3#$A9, ' the ', ' and ', 'The', 'information',
    '</div>', 'government', ' of the ', #$E4#$B8#$AD#$E6#$96#$87,
    #$D1#$80#$D0#$B0#$D0#$B7);
var
  Parts: TStringArray;
  State: LongWord;
  Size, Used, N, At, I: SizeInt;
  Pick: Integer;
  Text: string;
  Value: Byte;

  function Step: LongWord;
  begin
    State := LongWord((UInt64(State) * 1103515245 + 12345) and $7FFFFFFF);
    Result := State shr 8;
  end;

begin
  Result := nil;
  Parts := Spec.Split([':']);
  State := StrToInt(Parts[0]);
  Size := StrToInt(Parts[2]);
  SetLength(Result, Size + 400);
  Used := 0;
  while Used < Size do
  begin
    case Parts[1] of
      'r': Pick := 0;
      'o': Pick := 1;
      'w': Pick := 2;
    else
      Pick := Step mod 4;
    end;
    case Pick of
      0:
        begin
          N := Step mod 300 + 1;
          Value := Step and 255;
          FillChar(Result[Used], N, Value);
          Inc(Used, N);
        end;
      1:
        for I := 1 to 20 do
        begin
          Result[Used] := Step and 255;
          Inc(Used);
        end;
      2:
        begin
          Text := WORDS[Step mod Length(WORDS)] + ' ';
          Move(Text[1], Result[Used], Length(Text));
          Inc(Used, Length(Text));
        end;
    else
      if Used > 0 then
      begin
        At := Step mod LongWord(Used);
        N := Step mod 200;
        if At + N > Used then
          N := Used - At;
        Move(Result[At], Result[Used], N);
        Inc(Used, N);
      end;
    end;
  end;
  SetLength(Result, Size);
end;

function Brief(const Bytes: TByteArray): string;
begin
  Result := Format('%d:%s', [Length(Bytes),
    LowerCase(IntToHex(GzipX.Crc32Of(Bytes), 8))]);
end;

{ Brief of the output of a compressor, which is kept, too }
function Keep(const Bytes: TByteArray): string;
var
  Old: SizeInt;
begin
  Old := Length(Packed_);
  SetLength(Packed_, Old + Length(Bytes));
  if Bytes <> nil then
    Move(Bytes[0], Packed_[Old], Length(Bytes));
  Result := Brief(Bytes);
end;

procedure Add(var S: string; const Part: string);
begin
  if S <> '' then
    S := S + ' ';
  S := S + Part;
end;

function Short(const Text: string): string;
begin
  if Length(Text) <= 200 then
    Result := Text
  else
    Result := '#' + Brief(PyIO.BytesOf(Text));
end;

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

{ a field of the row }
function Int(Index: Integer): Int64;
begin
  Result := StrToInt64(F[Index]);
end;

function YesNo(Value: Boolean): string;
begin
  if Value then
    Result := '1'
  else
    Result := '0';
end;

{ run_process: every call, as a program with a limit makes it }
function RunProcess(Part, Limit: Int64): string;
var
  D: TBrotliDecompressor;
  Chunk, Got: TByteArray;
  At: SizeInt;
  Idle: Integer;
begin
  Result := '';
  At := 0;
  Idle := 0;
  D := TBrotliDecompressor.Create;
  try
    while Idle < 2 do
    begin
      Chunk := nil;
      if D.CanAcceptMoreData then
      begin
        Chunk := System.Copy(Data, At, Part);
        Inc(At, Length(Chunk));
      end;
      if Limit < 0 then
        Got := D.Process(Chunk)
      else
        Got := D.Process(Chunk, Limit);
      Add(Result, Brief(Got) + YesNo(D.IsFinished) +
        YesNo(D.CanAcceptMoreData));
      if (Chunk = nil) and (Got = nil) then
        Inc(Idle)
      else
        Idle := 0;
      if D.IsFinished then
        Break;
    end;
  finally
    D.Free;
  end;
end;

{ run_compressor }
function RunCompressor(const Source: TByteArray): string;
var
  C: TBrotliCompressor;
  At, Part: SizeInt;
  N: Integer;
begin
  Result := '';
  Part := Int(6);
  C := TBrotliCompressor.Create(Int(2), Int(3), Int(4), Int(5));
  try
    At := 0;
    N := 0;
    while At < Length(Source) do
    begin
      Add(Result, Keep(C.Process(System.Copy(Source, At, Part))));
      if (Int(7) > 0) and (N mod Int(7) = 0) then
        Add(Result, Keep(C.Flush));
      Inc(At, Part);
      Inc(N);
    end;
    Add(Result, Keep(C.Finish));
  finally
    C.Free;
  end;
end;

procedure TestCompress(const What: string);
var
  Source: TByteArray;
  Got: string;
begin
  Packed_ := nil;
  Source := MakeData(F[1]);
  if F[0] = 'comp' then
    Got := Keep(Brotli.Compress(Source, Int(2), Int(3), Int(4), Int(5)))
  else
    Got := RunCompressor(Source);
  if SameVersion then
    CheckStr(F[High(F)], Short(Got), What);
  CheckStr(Brief(Source), Brief(Brotli.Decompress(Packed_)),
    What + ' and back');
end;

{ ---- errors ---- }

procedure CompressorArgs(const Text: string);
var
  Args: TStringArray;
begin
  Args := Text.Split([',']);
  TBrotliCompressor.Create(StrToInt(Args[0]), StrToInt(Args[1]),
    StrToInt(Args[2]), StrToInt(Args[3])).Free;
end;

function CompressorMisuse(const Name: string): string;
var
  C: TBrotliCompressor;
begin
  Result := 'ok';
  C := TBrotliCompressor.Create;
  try
    C.Finish;
    case Name of
      'processafter': C.Process(PyIO.BytesOf('a'));
      'emptyafter': Result := Brief(C.Process(nil));
      'flushafter': Result := Brief(C.Flush);
      'finishtwice': Result := Brief(C.Finish);
    else
      { unhealthy }
      try
        C.Process(PyIO.BytesOf('a'));
      except
        on E: EBrotliError do
          C.Flush;
      end;
    end;
  finally
    C.Free;
  end;
end;

function DecompressorMisuse(const Name: string): string;
var
  D: TBrotliDecompressor;
  Zero: TByteArray;
begin
  Result := 'ok';
  D := TBrotliDecompressor.Create;
  try
    case Name of
      'garbage':
        begin
          Zero := Base64X.B64Decode(HELLO);
          SetLength(Zero, Length(Zero) + 1);
          D.Process(Zero);
        end;
      'finished', 'finishedempty':
        begin
          D.Process(Base64X.B64Decode(HELLO));
          if Name = 'finished' then
            D.Process(PyIO.BytesOf('a'))
          else
            Result := Brief(D.Process(nil));
        end;
      'sick', 'sickfinished', 'sickaccept':
        try
          D.Process(PyIO.BytesOf(#$11));
        except
          on E: EBrotliError do
            case Name of
              'sick': D.Process(nil);
              'sickfinished': D.IsFinished;
            else
              D.CanAcceptMoreData;
            end;
        end;
      'sink', 'sinktwice':
        begin
          Zero := Base64X.B64Decode(ZEROS);
          D.Process(System.Copy(Zero, 0, Length(Zero) - 1), 10240);
          try
            D.Process(System.Copy(Zero, Length(Zero) - 1, 1));
          except
            on E: EBrotliError do
            begin
              if Name = 'sink' then
                raise;
              D.Process(nil);
            end;
          end;
        end;
    else
      raise Exception.Create('no such misuse: ' + Name);
    end;
  finally
    D.Free;
  end;
end;

{ '-' for what needs the library, if there is none }
function DoMisuse: string;
begin
  Result := 'ok';
  case F[1] of
    'processafter', 'emptyafter', 'flushafter', 'finishtwice',
      'unhealthy':
      if Brotli.LibAvailable then
        Result := CompressorMisuse(F[1])
      else
        Result := '-';
  else
    if not F[1].StartsWith('args:') then
      Result := DecompressorMisuse(F[1])
    else if Brotli.LibAvailable then
      CompressorArgs(System.Copy(F[1], 6, 99))
    else
      Result := '-';
  end;
end;

{ ---- the rows ---- }

function RunRow: string;
var
  Dictionary: TByteArray;
begin
  case F[0] of
    'dec': Result := Brief(Brotli.Decompress(Data));
    'proc': Result := RunProcess(Int(1), Int(2));
    'misuse': Result := DoMisuse;
    'words':
      begin
        Dictionary := nil;
        SetLength(Dictionary, DICTIONARY_SIZE);
        Move(BrotliDecoder.DictionaryWords^, Dictionary[0],
          DICTIONARY_SIZE);
        Result := Brief(Dictionary);
      end;
  else
    raise Exception.Create('no such row: ' + F[0]);
  end;
end;

procedure TestRow(Index: Integer);
var
  Got, What: string;
  I: Integer;
begin
  F := ROWS[Index].Split([#9]);
  { Split leaves out an empty last field }
  if Length(F) = ROWS[Index].CountChar(#9) then
  begin
    SetLength(F, Length(F) + 1);
    F[High(F)] := '';
  end;
  What := Format('row %d', [Index]);
  for I := 0 to High(F) - 1 do
    What := What + ' ' + F[I];
  case F[0] of
    'data':
      begin
        Data := Base64X.B64Decode(F[1]);
        Exit;
      end;
    'comp', 'cobj':
      begin
        if Brotli.LibAvailable then
          TestCompress(What);
        Exit;
      end;
  end;
  try
    Got := Short(RunRow);
  except
    on E: Exception do
      Got := ErrorText(E);
  end;
  if Got <> '-' then
    CheckStr(F[High(F)], Got, What);
end;

procedure TestNoLibrary;
var
  Got: string;
begin
  Got := '';
  try
    Brotli.Compress(nil);
  except
    on E: EBrotliError do
      Got := ErrorText(E);
  end;
  CheckStr('error: libbrotlienc shared library not found', Got,
    'no library');
end;

var
  I: Integer;

begin
  if Brotli.LibAvailable then
    SameVersion := Brotli.LibVersion = PACKAGE_VERSION
  else
    TestNoLibrary;
  for I := 0 to High(ROWS) do
    TestRow(I);
  Halt(TestFinish);
end.
