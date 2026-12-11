unit StreamX;

{ StreamX - buffered byte-stream abstraction (own infrastructure unit).

  The portable core StreamX/TelnetX/NetX sit on (PLAN Field B): an
  append-at-end write buffer with a separate read cursor, Peek/Read
  operations and explicit compaction. Transports are per-target
  backends behind this shape (see ARCHITECTURE.md backend seam); the
  core here is memory-only and OS-free.

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EStreamError = class(EArgumentException);
  TByteArray = PyTypes.TByteArray;

  TByteStream = record
    Buffer: TByteArray;
    ReadPos: Integer;
  end;

function StreamCreate: TByteStream;
function StreamFromBytes(const Data: TByteArray): TByteStream;
function StreamAvailable(const S: TByteStream): Integer;
function StreamTotalLength(const S: TByteStream): Integer;

procedure StreamWriteByte(var S: TByteStream; B: Byte);
procedure StreamWriteBytes(var S: TByteStream;
  const Data: TByteArray);
procedure StreamWriteString(var S: TByteStream; const Text: string);

function StreamReadByte(var S: TByteStream; out B: Byte): Boolean;
function StreamPeekByte(const S: TByteStream; out B: Byte): Boolean;
function StreamRead(var S: TByteStream; N: Integer;
  out Data: TByteArray): Integer;
function StreamPeek(const S: TByteStream; N: Integer;
  out Data: TByteArray): Integer;
function StreamReadString(var S: TByteStream; N: Integer;
  out Text: string): Integer;

procedure StreamCompact(var S: TByteStream);
procedure StreamClear(var S: TByteStream);
function StreamToBytes(const S: TByteStream): TByteArray;

implementation

function StreamCreate: TByteStream;
begin
  Result.Buffer := nil;
  Result.ReadPos := 0;
end;

function StreamFromBytes(const Data: TByteArray): TByteStream;
var
  I: Integer;
begin
  Result.Buffer := nil;
  SetLength(Result.Buffer, Length(Data));
  for I := 0 to High(Data) do
    Result.Buffer[I] := Data[I];
  Result.ReadPos := 0;
end;

function StreamAvailable(const S: TByteStream): Integer;
begin
  Result := Length(S.Buffer) - S.ReadPos;
end;

function StreamTotalLength(const S: TByteStream): Integer;
begin
  Result := Length(S.Buffer);
end;

procedure StreamWriteByte(var S: TByteStream; B: Byte);
begin
  SetLength(S.Buffer, Length(S.Buffer) + 1);
  S.Buffer[High(S.Buffer)] := B;
end;

procedure StreamWriteBytes(var S: TByteStream; const Data: TByteArray);
var
  Base, I: Integer;
begin
  Base := Length(S.Buffer);
  SetLength(S.Buffer, Base + Length(Data));
  for I := 0 to High(Data) do
    S.Buffer[Base + I] := Data[I];
end;

procedure StreamWriteString(var S: TByteStream; const Text: string);
var
  Data: TByteArray = nil;
  I: Integer;
begin
  SetLength(Data, Length(Text));
  for I := 1 to Length(Text) do
    Data[I - 1] := Byte(Text[I]);
  StreamWriteBytes(S, Data);
end;

function StreamReadByte(var S: TByteStream; out B: Byte): Boolean;
begin
  Result := S.ReadPos < Length(S.Buffer);
  if Result then
  begin
    B := S.Buffer[S.ReadPos];
    Inc(S.ReadPos);
  end
  else
    B := 0;
end;

function StreamPeekByte(const S: TByteStream; out B: Byte): Boolean;
begin
  Result := S.ReadPos < Length(S.Buffer);
  if Result then
    B := S.Buffer[S.ReadPos]
  else
    B := 0;
end;

function StreamRead(var S: TByteStream; N: Integer;
  out Data: TByteArray): Integer;
var
  I: Integer;
begin
  Data := nil;
  Result := 0;
  if N <= 0 then
    Exit;
  if N > StreamAvailable(S) then
    N := StreamAvailable(S);
  SetLength(Data, N);
  for I := 0 to N - 1 do
    Data[I] := S.Buffer[S.ReadPos + I];
  Inc(S.ReadPos, N);
  Result := N;
end;

function StreamPeek(const S: TByteStream; N: Integer;
  out Data: TByteArray): Integer;
var
  I: Integer;
begin
  Data := nil;
  Result := 0;
  if N <= 0 then
    Exit;
  if N > StreamAvailable(S) then
    N := StreamAvailable(S);
  SetLength(Data, N);
  for I := 0 to N - 1 do
    Data[I] := S.Buffer[S.ReadPos + I];
  Result := N;
end;

function StreamReadString(var S: TByteStream; N: Integer;
  out Text: string): Integer;
var
  Data: TByteArray = nil;
  I: Integer;
begin
  Result := StreamRead(S, N, Data);
  Text := '';
  SetLength(Text, Result);
  for I := 1 to Result do
    Text[I] := Char(Data[I - 1]);
end;

procedure StreamCompact(var S: TByteStream);
var
  Remaining, I: Integer;
begin
  if S.ReadPos = 0 then
    Exit;
  Remaining := Length(S.Buffer) - S.ReadPos;
  for I := 0 to Remaining - 1 do
    S.Buffer[I] := S.Buffer[S.ReadPos + I];
  SetLength(S.Buffer, Remaining);
  S.ReadPos := 0;
end;

procedure StreamClear(var S: TByteStream);
begin
  S.Buffer := nil;
  S.ReadPos := 0;
end;

function StreamToBytes(const S: TByteStream): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S.Buffer));
  for I := 0 to High(S.Buffer) do
    Result[I] := S.Buffer[I];
end;

end.
