program test_CodecStreams;

{ The streams of codecs, with the results of src/codecs_streams_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, Codecs, Encodings, PyIO, CodecStreams;

{$I codecs_streams_goldens.inc}

{ ---- the texts of the cases ---- }

{ like str.split(): an empty text is one empty field }
function Fields(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function UnHex(const S: string): string;
var
  I: Integer;
begin
  SetLength(Result, Length(S) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

function ToHex(const S: string): string;
const
  Digits: string = '0123456789abcdef';
var
  I: Integer;
begin
  SetLength(Result, 2 * Length(S));
  for I := 1 to Length(S) do
  begin
    Result[2 * I - 1] := Digits[Ord(S[I]) shr 4 + 1];
    Result[2 * I] := Digits[Ord(S[I]) and 15 + 1];
  end;
end;

function Bytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function Text(const B: TByteArray): string;
begin
  Result := '';
  if Length(B) > 0 then
    SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

function ShowList(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + ToHex(A[I]);
  end;
  Result := Result + ']';
end;

function ErrText(E: Exception): string;
var
  Name: string;
begin
  Name := E.ClassName;
  if E is EPyError then
    Name := EPyError(E).PyName
  else if Name = 'ECodecsBinAsciiError' then
    { binascii.Error }
    Name := 'Error'
  else
    Delete(Name, 1, Length('ECodecs'));
  Result := 'ERR ' + Name + ' ' + ToHex(E.Message);
end;

{ ---- the four kinds of objects ---- }

type
  TSubject = class
  public
    Stream: TBytesIO;
    Reader: TStreamReader;
    Writer: TStreamWriter;
    Both: TStreamReaderWriter;
    Recoder: TStreamRecoder;
    constructor Create(const Kind, Enc, Enc2, Errors, Data: string);
    destructor Destroy; override;
    function Run(const Op: string): string;
  end;

constructor TSubject.Create(const Kind, Enc, Enc2, Errors, Data: string);
begin
  inherited Create;
  Stream := TBytesIO.Create(Bytes(Data));
  if Kind = 'R' then
    Reader := CodecStreams.NewReader(Enc, Stream, Errors)
  else if Kind = 'W' then
    Writer := CodecStreams.NewWriter(Enc, Stream, Errors)
  else if Kind = 'B' then
    Both := TStreamReaderWriter.Create(Stream, Codecs.LookupCodec(Enc),
      Errors)
  else
    Recoder := CodecStreams.EncodedFile(Stream, Enc, Enc2, Errors);
end;

destructor TSubject.Destroy;
begin
  Reader.Free;
  Writer.Free;
  Both.Free;
  Recoder.Free;
  Stream.Free;
  inherited Destroy;
end;

function SizeOf_(const S: string): Integer;
begin
  Result := cNoSize;
  if S <> 'N' then
    Result := StrToInt(S);
end;

function TSubject.Run(const Op: string): string;
var
  A, Items: TStringArray;
  K, L: string;
  I, Chars: Integer;
  E: TStreamLineEnumerator;
begin
  A := Fields(Op, ':');
  K := A[0];
  Result := '-';
  if K = 'read' then
  begin
    Chars := -1;
    if Length(A) > 2 then
      Chars := StrToInt(A[2]);
    if Reader <> nil then
      Exit(ToHex(Reader.Read(StrToInt(A[1]), Chars)));
    if Both <> nil then
      Exit(ToHex(Both.Read(StrToInt(A[1]))));
    Exit(ToHex(Recoder.Read(StrToInt(A[1]))));
  end;
  if K = 'readf' then
    Exit(ToHex(Reader.Read(StrToInt(A[1]), StrToInt(A[2]), True)));
  if K = 'line' then
  begin
    if Reader <> nil then
      Exit(ToHex(Reader.ReadLine(SizeOf_(A[1]))));
    if Both <> nil then
      Exit(ToHex(Both.ReadLine(SizeOf_(A[1]))));
    Exit(ToHex(Recoder.ReadLine(SizeOf_(A[1]))));
  end;
  if K = 'linek' then
    Exit(ToHex(Reader.ReadLine(SizeOf_(A[1]), False)));
  if K = 'lines' then
  begin
    if Reader <> nil then
      Exit(ShowList(Reader.ReadLines));
    if Both <> nil then
      Exit(ShowList(Both.ReadLines));
    Exit(ShowList(Recoder.ReadLines));
  end;
  if K = 'linesk' then
    Exit(ShowList(Reader.ReadLines(cNoSize, False)));
  if K = 'next' then
  begin
    if Reader <> nil then
      E := Reader.GetEnumerator
    else if Both <> nil then
      E := Both.GetEnumerator
    else
      E := Recoder.GetEnumerator;
    try
      if E.MoveNext then
        Result := ToHex(E.Current);
    finally
      E.Free;
    end;
    Exit;
  end;
  if K = 'write' then
  begin
    L := UnHex(A[1]);
    if Writer <> nil then
      Writer.Write(L)
    else if Both <> nil then
      Both.Write(L)
    else
      Recoder.Write(L);
    Exit;
  end;
  if K = 'wlines' then
  begin
    Items := Copy(A, 1, Length(A) - 1);
    for I := 0 to High(Items) do
      Items[I] := UnHex(Items[I]);
    if Writer <> nil then
      Writer.WriteLines(Items)
    else if Both <> nil then
      Both.WriteLines(Items)
    else
      Recoder.WriteLines(Items);
    Exit;
  end;
  if K = 'reset' then
  begin
    if Reader <> nil then
      Reader.Reset
    else if Writer <> nil then
      Writer.Reset
    else if Both <> nil then
      Both.Reset
    else
      Recoder.Reset;
    Exit;
  end;
  if K = 'seek' then
  begin
    if Reader <> nil then
      Reader.Seek(StrToInt(A[1]), StrToInt(A[2]))
    else if Writer <> nil then
      Writer.Seek(StrToInt(A[1]), StrToInt(A[2]))
    else if Both <> nil then
      Both.Seek(StrToInt(A[1]), StrToInt(A[2]))
    else
      Recoder.Seek(StrToInt(A[1]), StrToInt(A[2]));
    Exit;
  end;
  if K = 'tell' then
    Exit(IntToStr(Stream.Tell));
  if K = 'value' then
    Exit(ToHex(Text(Stream.GetValue)));
  Result := 'unknown ' + K;
end;

{ iterencode and iterdecode }
function RunIter(const Kind, Enc, Errors: string;
  const Items: TStringArray): string;
var
  Data: array of TByteArray;
  Texts: TStringArray;
  Res: TBytesList;
  I: Integer;
begin
  Data := nil;
  Texts := nil;
  if Kind = 'D' then
  begin
    SetLength(Data, Length(Items));
    for I := 0 to High(Items) do
      Data[I] := Bytes(UnHex(Items[I]));
    Exit(ShowList(CodecStreams.IterDecode(Data, Enc, Errors)));
  end;
  SetLength(Texts, Length(Items));
  for I := 0 to High(Items) do
    Texts[I] := UnHex(Items[I]);
  Res := CodecStreams.IterEncode(Texts, Enc, Errors);
  SetLength(Texts, Length(Res));
  for I := 0 to High(Res) do
    Texts[I] := Text(Res[I]);
  Result := ShowList(Texts);
end;

procedure TestGoldens;
var
  C, J: Integer;
  F, Ops, Expected: TStringArray;
  S: TSubject;
  Got: string;
begin
  for C := 0 to High(cStreamCases) do
  begin
    F := Fields(cStreamCases[C, 0], '|');
    Ops := Fields(F[5], ';');
    if (F[0] = 'C') or (F[0] = 'D') then
    begin
      try
        Got := RunIter(F[0], F[1], F[3], Ops);
      except
        on E: Exception do
          Got := ErrText(E);
      end;
      TestKit.CheckStr(cStreamCases[C, 1], Got, 'case ' + IntToStr(C) + ' ' +
        cStreamCases[C, 0]);
      Continue;
    end;
    Expected := Fields(cStreamCases[C, 1], ';');
    S := TSubject.Create(F[0], F[1], F[2], F[3], UnHex(F[4]));
    try
      for J := 0 to High(Ops) do
      begin
        try
          Got := S.Run(Ops[J]);
        except
          on E: Exception do
            Got := ErrText(E);
        end;
        TestKit.CheckStr(Expected[J], Got, 'case ' + IntToStr(C) + ' ' +
          F[0] + ' ' + F[1] + ' ' + F[2] + ' ' + F[3] + ' ' + F[4] + ' op ' +
          IntToStr(J) + ' of ' + F[5]);
        if Expected[J] <> Got then
          { the rest follows from it }
          Break;
      end;
    finally
      S.Free;
    end;
  end;
end;

procedure TestFiles;
var
  Path, Line, All: string;
  F: TStreamReaderWriter;
  B: TBinaryIOBase;
  Raised: Boolean;
begin
  Path := GetTempDir + 'codecstreams_' + IntToStr(GetProcessID) + '.txt';
  F := CodecStreams.OpenFile(Path, 'w', 'utf-16-be');
  try
    TestKit.CheckStr('utf-16-be', F.Encoding, 'encoding of open()');
    F.WriteLines(['a'#10, #$C3#$A9#13#10, 'end']);
  finally
    F.Free;
  end;
  B := PyIO.OpenBinary(Path);
  try
    TestKit.CheckStr('0061000a00e9000d000a0065006e0064', ToHex(Text(B.Read)),
      'what open() has written');
  finally
    B.Free;
  end;
  F := CodecStreams.OpenFile(Path, 'r', 'utf-16-be');
  try
    All := '';
    for Line in F do
      All := All + '<' + Line + '>';
    TestKit.CheckStr('<a'#10'><'#$C3#$A9#13#10'><end>', All, 'lines of a file');
    F.Seek(0);
    TestKit.CheckStr('a'#10, F.ReadLine, 'again from the begin');
    F.Close;
    TestKit.Check(F.Stream.Closed, 'close');
  finally
    F.Free;
  end;
  Raised := False;
  try
    CodecStreams.OpenFile(Path, 'r', 'no such').Free;
  except
    on E: ECodecsLookupError do
      Raised := E.Message = 'unknown encoding: no such';
  end;
  TestKit.Check(Raised, 'an unknown encoding');
  TestKit.Check(DeleteFile(Path), 'the file is closed after the error');
end;

begin
  TestGoldens;
  TestFiles;
  Halt(TestKit.TestFinish);
end.
