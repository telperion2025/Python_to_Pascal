program test_PyIO;

{ Tests for PyIO against outputs recorded from CPython 3.12
  (src/io_goldens.py). io_goldens.inc holds operation scripts: a line
  'op args|expected', where '!' lines create the object that the lines
  after them use. Hand-written checks of the Pascal additions, of
  ownership and of what the scripts cannot reach follow. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}
  cthreads, BaseUnix,
  {$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, Codecs, Encodings, StringX, PyIO,
  TestKit;

{$I io_goldens.inc}

type
  { The scripted raw stream of the generator. }
  TMockRaw = class(TRawIOBase)
  private
    FFlags, FReads, FWrites: string;
    FData: TByteArray;
    FPos: Int64;
    function Step(var Script: string; Count: SizeInt): SizeInt;
  protected
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
  public
    constructor Create(const Spec: string);
    destructor Destroy; override;
    function PyClass: string; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Seekable: Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Seek(Offset: Int64; Whence: Integer = 0): Int64; override;
    procedure Flush; override;
    procedure Close; override;
    function State: string;
  end;

var
  RawLog: string;
  LastRaw: string;       { the state of the mock freed last }

function Esc(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] in ['a'..'z', 'A'..'Z', '0'..'9', '.', '_', '-', '+', ':', '/',
      '=', ',', '(', ')', '<', '>', '[', ']'] then
      Result := Result + S[I]
    else
      Result := Result + '%' + IntToHex(Ord(S[I]), 2);
end;

function Unesc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '%' then
    begin
      Result := Result + Chr(StrToInt('$' + Copy(S, I + 1, 2)));
      Inc(I, 3);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

procedure LogRaw(const S: string);
begin
  RawLog := RawLog + ' ' + S;
end;

constructor TMockRaw.Create(const Spec: string);
var
  P: TStringArray;
begin
  inherited Create;
  P := Spec.Split([':']);
  FFlags := P[1];
  FData := BytesOf(Unesc(P[2]));
  FPos := StrToInt(P[3]);
  FReads := P[4];
  FWrites := P[5];
end;

destructor TMockRaw.Destroy;
begin
  LastRaw := State;
  inherited Destroy;
end;

function TMockRaw.State: string;
const
  B: array[Boolean] of string = ('False', 'True');
begin
  Result := '{b:' + Esc(BytesToRaw(FData)) + ';' + IntToStr(FPos) + ';' +
    B[Closed] + '}';
end;

function TMockRaw.PyClass: string;
begin
  Result := 'Raw';
end;

function TMockRaw.Readable: Boolean;
begin
  Result := Pos('r', FFlags) > 0;
end;

function TMockRaw.Writable: Boolean;
begin
  Result := Pos('w', FFlags) > 0;
end;

function TMockRaw.Seekable: Boolean;
begin
  Result := Pos('s', FFlags) > 0;
end;

function TMockRaw.Step(var Script: string; Count: SizeInt): SizeInt;
var
  K: Char;
begin
  K := 'f';
  if Script <> '' then
  begin
    K := Script[1];
    Delete(Script, 1, 1);
  end;
  case K of
    'n': Result := IONone;
    'e': raise PyOSErrorText(5, 'boom');
    'i': raise PyOSErrorText(PY_EINTR, 'eintr');
    'b': Result := -2;
    'f': Result := Count;
  else
    Result := Ord(K) - 48;
    if Result > Count then
      Result := Count;
  end;
end;

function TMockRaw.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  LogRaw('r' + IntToStr(Count));
  Result := Step(FReads, Count);
  if (Result = -2) and (Count = 8192) then
    Exit(0);
  if Result = -2 then
    Exit(Count + 5);
  if Result < 0 then
    Exit;
  if Result > Length(FData) - FPos then
    Result := Length(FData) - FPos;
  if Result < 0 then
    Result := 0;
  if Result > 0 then
    Move(FData[FPos], Buf^, Result);
  Inc(FPos, Result);
end;

function TMockRaw.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  S: RawByteString;
begin
  S := '';
  SetLength(S, Count);
  if Count > 0 then
    Move(Buf^, S[1], Count);
  LogRaw('w' + Esc(S));
  Result := Step(FWrites, Count);
  if Result = -2 then
    Exit(Count + 5);
  if Result < 0 then
    Exit;
  if FPos + Result > Length(FData) then
    SetLength(FData, FPos + Result);
  if Result > 0 then
    Move(Buf^, FData[FPos], Result);
  Inc(FPos, Result);
end;

function TMockRaw.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  LogRaw('s' + IntToStr(Offset) + ',' + IntToStr(Whence));
  if not Seekable then
    raise EPyUnsupportedOperation.Create('seek');
  case Whence of
    1: Inc(Offset, FPos);
    2: Inc(Offset, Length(FData));
  end;
  if Offset < 0 then
    raise PyOSErrorText(22, 'Invalid argument');
  FPos := Offset;
  Result := FPos;
end;

function TMockRaw.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  if HasSize then
    LogRaw('t' + IntToStr(Size))
  else
  begin
    LogRaw('tNone');
    Size := FPos;
  end;
  if Size < 0 then
    SetLength(FData, Length(FData) + Size)   { del data[-1:] }
  else
    SetLength(FData, Size);
  Result := Size;
end;

procedure TMockRaw.Flush;
begin
  LogRaw('f');
  inherited Flush;
end;

procedure TMockRaw.Close;
begin
  if not Closed then
    LogRaw('c');
  inherited Close;
end;

{ ---- the script interpreter ---- }

type
  TRunner = class
  private
    FBin: TBinaryIOBase;       { the object under test: one of these }
    FText: TTextIOBase;
    FNl: TIncrementalNewlineDecoder;
    FRaws: array[0..1] of TBinaryIOBase;
    FLeft: TBinaryIOBase;      { given back by detach() }
    FDefault: Boolean;
    FCookies: array of TTextCookie;
    FStates: array of TByteArray;
    FFlags: array of Int64;
    FArgs: TStringArray;
    function Arg(I: Integer): string;
    function ArgInt(I: Integer): Int64;
    function Base: TIOBase;
    function MakeRaw(const Spec: string): TBinaryIOBase;
    function MakeBuffered(Kind: Char; Raw: TBinaryIOBase;
      Size: Integer): TBinaryIOBase;
    function CookieText(const C: TTextCookie): string;
    procedure CreateText;
    procedure CreateObject(const Kind: string);
    function CommonOp(const Op: string; out R: string): Boolean;
    function BinOp(const Op: string): string;
    function TextOp(const Op: string): string;
    function NlOp(const Op: string): string;
    function RunOp(const Op: string): string;
  public
    procedure Clear;
    function RunLine(const Line: string): string;
  end;

const
  BoolText: array[Boolean] of string = ('False', 'True');

function ShowBytes(const B: TByteArray): string;
begin
  Result := 'b:' + Esc(BytesToRaw(B));
end;

function ShowStr(const S: string): string;
begin
  Result := 's:' + Esc(S);
end;

function ShowCount(N: Int64): string;
begin
  if N = IONone then
    Result := 'None'
  else
    Result := IntToStr(N);
end;

function PyExcName(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
  begin
    Result := E.ClassName;
    if Copy(Result, 1, 7) = 'ECodecs' then
      Delete(Result, 1, 7);
  end;
end;

function ShowError(E: Exception): string;
begin
  Result := '!' + PyExcName(E) + ':' + Esc(E.Message);
  if E is EPyBlockingIOError then
    Result := Result + '@' + IntToStr(EPyOSError(E).CharactersWritten);
end;

function NewlineArg(const S: string): string;
begin
  case S[1] of
    'N': Result := NewlineNone;
    'E': Result := '';
    'L': Result := #10;
    'R': Result := #13;
    'C': Result := #13#10;
    'X': Result := 'x';
  else
    Result := NewlineKeep;
  end;
end;

function ShowNewlines(const A: TStringArray): string;
var
  I: Integer;
begin
  if A = nil then
    Exit('None');
  if Length(A) = 1 then
    Exit(ShowStr(A[0]));
  Result := '{';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ';';
    Result := Result + ShowStr(A[I]);
  end;
  Result := Result + '}';
end;

procedure TRunner.Clear;
var
  I: Integer;
begin
  FreeAndNil(FBin);
  FreeAndNil(FText);
  FreeAndNil(FNl);
  FreeAndNil(FLeft);
  for I := 0 to 1 do
    FreeAndNil(FRaws[I]);
  FCookies := nil;
  FStates := nil;
  FFlags := nil;
end;

function TRunner.Arg(I: Integer): string;
begin
  if I > High(FArgs) then
    Result := ''
  else
    Result := FArgs[I];
end;

function TRunner.ArgInt(I: Integer): Int64;
begin
  Result := StrToInt64(Arg(I));
end;

function TRunner.Base: TIOBase;
begin
  if FBin <> nil then
    Result := FBin
  else
    Result := FText;
end;

function Dash(const S: string): string;
begin
  if S = '-' then
    Result := ''
  else
    Result := Unesc(S);
end;

function TRunner.MakeRaw(const Spec: string): TBinaryIOBase;
begin
  if Spec[1] = 'b' then
    Result := TBytesIO.Create(BytesOf(Unesc(Copy(Spec, 3, Length(Spec)))))
  else
    Result := TMockRaw.Create(Spec);
end;

function TRunner.MakeBuffered(Kind: Char; Raw: TBinaryIOBase;
  Size: Integer): TBinaryIOBase;
begin
  case Kind of
    'R': Result := TBufferedReader.Create(Raw, Size);
    'W': Result := TBufferedWriter.Create(Raw, Size);
  else
    Result := TBufferedRandom.Create(Raw, Size);
  end;
end;

function TRunner.CookieText(const C: TTextCookie): string;
begin
  Result := ShowStr(CookieToStr(C));
end;

procedure TRunner.CreateText;
var
  Spec: string;
  P: Integer;
  Buffer: TBinaryIOBase;
begin
  Spec := Arg(5);
  if Spec[1] = 'b' then
    Buffer := MakeRaw(Spec)
  else
  begin
    P := Pos(':m:', Spec);
    Buffer := MakeBuffered(Spec[1],
      MakeRaw(Copy(Spec, P + 1, Length(Spec))),
      StrToInt(Copy(Spec, 3, P - 3)));
    RawLog := '';     { only the wrapper's own calls are recorded }
  end;
  FRaws[0] := Buffer;
  FText := TTextIOWrapper.Create(Buffer, Arg(1), Dash(Arg(2)),
    NewlineArg(Arg(3)), Arg(4)[1] = '1', Arg(4)[2] = '1');
  FRaws[0] := nil;
end;

procedure TRunner.CreateObject(const Kind: string);
var
  D: TIncrementalDecoder;
  F: TIOBase;
begin
  if Kind = 'bio' then
    FBin := TBytesIO.Create(BytesOf(Unesc(Arg(1))))
  else if Kind = 'sio' then
    FText := TStringIO.Create(Unesc(Arg(2)), NewlineArg(Arg(1)))
  else if Kind = 'buf' then
  begin
    FRaws[0] := MakeRaw(Arg(3));
    FBin := MakeBuffered(Arg(1)[1], FRaws[0], ArgInt(2));
    FRaws[0] := nil;
  end
  else if Kind = 'pair' then
  begin
    FRaws[0] := MakeRaw(Arg(2));
    FRaws[1] := MakeRaw(Arg(3));
    FBin := TBufferedRWPair.Create(FRaws[0], FRaws[1], ArgInt(1));
    FRaws[0] := nil;
    FRaws[1] := nil;
  end
  else if Kind = 'txt' then
    CreateText
  else if Kind = 'nl' then
  begin
    D := nil;
    if Arg(1) <> '-' then
      D := GetIncrementalDecoder(Arg(1));
    FNl := TIncrementalNewlineDecoder.Create(D, Arg(2) = '1');
  end
  else if Kind = 'fio' then
    FBin := TFileIO.Create(Arg(1), Dash(Arg(2)), Arg(3) = '1')
  else if Kind = 'open' then
  begin
    FDefault := Arg(4) = '-';
    F := IoOpen(Arg(1), Dash(Arg(2)), ArgInt(3), Dash(Arg(4)),
      Dash(Arg(5)), NewlineArg(Arg(6)));
    if F is TBinaryIOBase then
      FBin := TBinaryIOBase(F)
    else
      FText := TTextIOBase(F);
  end
  else
    raise Exception.Create('unknown object ' + Kind);
end;

function TRunner.CommonOp(const Op: string; out R: string): Boolean;

  function Flag(I: Integer): string;
  begin
    try
      case I of
        0: Result := BoolText[Base.Readable];
        1: Result := BoolText[Base.Writable];
      else
        Result := BoolText[Base.Seekable];
      end;
    except
      on E: Exception do
        Result := ShowError(E);
    end;
    Result := ShowStr(Result);
  end;

begin
  Result := True;
  R := 'None';
  case Op of
    'sk':
      if FText is TTextIOWrapper then
        R := CookieText(TTextIOWrapper(FText).SeekCookie(ArgInt(1),
          ArgInt(2)))
      else
        R := IntToStr(Base.Seek(ArgInt(1), ArgInt(2)));
    'tl':
      if FText is TTextIOWrapper then
      begin
        SetLength(FCookies, Length(FCookies) + 1);
        try
          FCookies[High(FCookies)] := TTextIOWrapper(FText).TellCookie;
        except
          SetLength(FCookies, High(FCookies));
          raise;
        end;
        R := CookieText(FCookies[High(FCookies)]);
      end
      else
        R := IntToStr(Base.Tell);
    'tr':
      if Arg(1) = '' then
        R := IntToStr(Base.Truncate)
      else
        R := IntToStr(Base.Truncate(ArgInt(1)));
    'fl': Base.Flush;
    'cl': Base.Close;
    'cd': R := BoolText[Base.Closed];
    'tty': R := BoolText[Base.IsATTY];
    'nm': R := ShowStr(Base.Name);
    'md': R := ShowStr(Base.Mode);
    'cls': R := ShowStr(Copy(Base.PyClass, 5, 99));
    'rp':
      begin
        R := Base.Repr;
        if FDefault then
          R := StringReplace(R, 'encoding=' +
            PythonReprStr(DefaultEncoding), 'encoding=E', []);
        R := ShowStr(R);
      end;
    'fg': R := '{' + Flag(0) + ';' + Flag(1) + ';' + Flag(2) + '}';
  else
    Result := False;
  end;
end;

function TRunner.BinOp(const Op: string): string;
var
  B: TByteArray;
  L: TBytesList;
  P: TStringArray;
  N: SizeInt;
  I: Integer;
begin
  Result := 'None';
  case Op of
    'r':
      if FBin.TryRead(ArgInt(1), B) then
        Result := ShowBytes(B);
    'r1':
      if FBin.TryRead1(ArgInt(1), B) then
        Result := ShowBytes(B);
    'rall':
      if FBin.TryReadAll(B) then
        Result := ShowBytes(B);
    'ri', 'ri1':
      begin
        B := nil;
        SetLength(B, ArgInt(1));
        for I := 0 to High(B) do
          B[I] := Ord('.');
        if Op = 'ri' then
          N := FBin.ReadInto(PByte(B), Length(B))
        else
          N := FBin.ReadInto1(PByte(B), Length(B));
        Result := '{' + ShowCount(N) + ';' + ShowBytes(B) + '}';
      end;
    'rl': Result := ShowBytes(FBin.ReadLine(ArgInt(1)));
    'nx':
      if FBin.NextLine(B) then
        Result := ShowBytes(B);
    'rls':
      begin
        L := FBin.ReadLines(ArgInt(1));
        Result := '{';
        for I := 0 to High(L) do
        begin
          if I > 0 then
            Result := Result + ';';
          Result := Result + ShowBytes(L[I]);
        end;
        Result := Result + '}';
      end;
    'pk': Result := ShowBytes(FBin.Peek(1));
    'w': Result := ShowCount(FBin.Write(BytesOf(Unesc(Arg(1)))));
    'wl':
      begin
        P := Arg(2).Split([';']);
        L := nil;
        SetLength(L, ArgInt(1));
        for I := 0 to High(L) do
          if I <= High(P) then
            L[I] := BytesOf(Unesc(P[I]));
        FBin.WriteLines(L);
      end;
    'gv': Result := ShowBytes((FBin as TBytesIO).GetValue);
    'det': FLeft := (FBin as TBufferedIOBase).Detach;
  else
    raise Exception.Create('unknown op ' + Op);
  end;
end;

function TRunner.TextOp(const Op: string): string;
var
  S: string;
  A, P: TStringArray;
  I: Integer;
  W: TTextIOWrapper;
const
  Opt: array[Boolean] of TIOOption = (ioFalse, ioTrue);

  function Option(const V: string): TIOOption;
  begin
    if V = '-' then
      Result := ioKeep
    else
      Result := Opt[V = '1'];
  end;

  function ErrText(const V: string): string;
  begin
    if V = '' then
      Result := 'None'
    else
      Result := ShowStr(V);
  end;

begin
  Result := 'None';
  W := nil;
  if FText is TTextIOWrapper then
    W := TTextIOWrapper(FText);
  case Op of
    'r': Result := ShowStr(FText.Read(ArgInt(1)));
    'rl': Result := ShowStr(FText.ReadLine(ArgInt(1)));
    'nx':
      if FText.NextLine(S) then
        Result := ShowStr(S);
    'rls':
      begin
        A := FText.ReadLines(ArgInt(1));
        Result := '{';
        for I := 0 to High(A) do
        begin
          if I > 0 then
            Result := Result + ';';
          Result := Result + ShowStr(A[I]);
        end;
        Result := Result + '}';
      end;
    'w': Result := IntToStr(FText.Write(Unesc(Arg(1))));
    'wl':
      begin
        P := Arg(2).Split([';']);
        A := nil;
        SetLength(A, ArgInt(1));
        for I := 0 to High(A) do
          if I <= High(P) then
            A[I] := Unesc(P[I]);
        FText.WriteLines(A);
      end;
    'gv': Result := ShowStr((FText as TStringIO).GetValue);
    'ns': Result := ShowNewlines(FText.Newlines);
    'enc': Result := '{' + ErrText(FText.Encoding) + ';' +
        ErrText(FText.Errors) + '}';
    'sks': Result := CookieText(W.SeekCookie(FCookies[ArgInt(1)]));
    'cs': W.ChunkSize := ArgInt(1);
    'rc':
      W.Reconfigure(Dash(Arg(1)), Dash(Arg(2)), NewlineArg(Arg(3)),
        Option(Arg(4)), Option(Arg(5)));
    'bv': Result := ShowBytes((W.Buffer as TBytesIO).GetValue);
    'det': FLeft := FText.Detach;
  else
    raise Exception.Create('unknown op ' + Op);
  end;
end;

function TRunner.NlOp(const Op: string): string;
var
  I: Integer;
begin
  Result := 'None';
  case Op of
    'dt': Result := ShowStr(FNl.DecodeText(Unesc(Arg(1)), Arg(2) = '1'));
    'db': Result := ShowStr(FNl.Decode(BytesOf(Unesc(Arg(1))),
        Arg(2) = '1'));
    'ns': Result := ShowNewlines(FNl.Newlines);
    'rst': FNl.Reset;
    'gs':
      begin
        I := Length(FStates);
        SetLength(FStates, I + 1);
        SetLength(FFlags, I + 1);
        FStates[I] := FNl.GetState;
        FFlags[I] := FNl.GetStateFlags;
        Result := '{' + ShowBytes(FStates[I]) + ';' + IntToStr(FFlags[I]) +
          '}';
      end;
    'ss':
      begin
        FNl.SetState(FStates[ArgInt(1)]);
        FNl.SetStateFlags(FFlags[ArgInt(1)]);
      end;
  else
    raise Exception.Create('unknown op ' + Op);
  end;
end;

function TRunner.RunOp(const Op: string): string;
var
  F: TBinaryIOBase;
begin
  if Op = 'raw' then
  begin
    { a detached stream is still there; otherwise it has been freed }
    if FLeft <> nil then
    begin
      if FLeft is TBufferedBase then
        Result := (TBufferedBase(FLeft).Raw as TMockRaw).State
      else
        Result := (FLeft as TMockRaw).State;
    end
    else
      Result := LastRaw;
    Exit;
  end;
  if Op = 'cat' then
  begin
    F := OpenBinary(Arg(1));
    try
      Result := ShowBytes(F.Read);
    finally
      F.Free;
    end;
    Exit;
  end;
  if Op = 'put' then
  begin
    F := OpenBinary(Arg(1), 'wb');
    try
      F.WriteStr(Unesc(Arg(2)));
    finally
      F.Free;
    end;
    Exit('ok');
  end;
  if Op = 'mkdir' then
  begin
    CreateDir(Arg(1));
    Exit('ok');
  end;
  if Op = 'del' then
  begin
    FreeAndNil(FBin);
    FreeAndNil(FText);
    FreeAndNil(FNl);
    if FLeft is TBufferedBase then
    begin
      { Python dropped it, and so closed it, before this step }
      FreeAndNil(FLeft);
      RawLog := '';
    end;
    Exit('None');
  end;
  if FNl <> nil then
    Exit(NlOp(Op));
  if CommonOp(Op, Result) then
    Exit;
  if FBin <> nil then
    Result := BinOp(Op)
  else
    Result := TextOp(Op);
end;

function TRunner.RunLine(const Line: string): string;
var
  Op: string;
begin
  FArgs := Line.Split([' ']);
  Op := FArgs[0];
  RawLog := '';
  try
    if Op[1] = '!' then
    begin
      Clear;
      RawLog := '';
      Delete(Op, 1, 1);
      if Op[1] = 'P' then
        Delete(Op, 1, 1);
      CreateObject(Op);
      Result := 'ok';
    end
    else
      Result := RunOp(Op);
  except
    on E: Exception do
      Result := ShowError(E);
  end;
  if RawLog <> '' then
    Result := Result + ' ~' + Copy(RawLog, 2, Length(RawLog));
end;

procedure RemoveTree(const Dir: string);
var
  R: TSearchRec;
begin
  if FindFirst(Dir + PathDelim + '*', faAnyFile, R) = 0 then
  begin
    repeat
      if (R.Name <> '.') and (R.Name <> '..') then
        if (R.Attr and faDirectory) <> 0 then
          RemoveDir(Dir + PathDelim + R.Name)
        else
          SysUtils.DeleteFile(Dir + PathDelim + R.Name);
    until FindNext(R) <> 0;
    SysUtils.FindClose(R);
  end;
  RemoveDir(Dir);
end;

procedure TestGoldens(const Dir: string);
var
  R: TRunner;
  I, P: Integer;
  Line, Got, Want, Header, Old: string;
  Skip: Boolean;
begin
  Old := GetCurrentDir;
  SetCurrentDir(Dir);
  R := TRunner.Create;
  try
    Skip := False;
    Header := '';
    for I := 0 to High(IO_GOLDENS) do
    begin
      P := Pos('|', IO_GOLDENS[I]);
      Line := Copy(IO_GOLDENS[I], 1, P - 1);
      Want := Copy(IO_GOLDENS[I], P + 1, MaxInt);
      if Line[1] = '!' then
      begin
        Header := Line;
        Skip := {$IFDEF WINDOWS} Line[2] = 'P' {$ELSE} False {$ENDIF};
      end
      else if (Copy(Line, 1, 4) = 'put ') or (Copy(Line, 1, 4) = 'cat ') or
        (Copy(Line, 1, 6) = 'mkdir ') then
        Skip := False;
      if Skip then
        Continue;
      Got := R.RunLine(Line);
      if Got = Want then
        Check(True, Line)
      else
      begin
        CheckStr(Want, Got, 'line ' + IntToStr(I + 4) + ' ' + Line + ' of ' +
          Header);
        Skip := True;     { the rest of the script means nothing now }
      end;
    end;
  finally
    R.Clear;
    R.Free;
    SetCurrentDir(Old);
  end;
end;

{ ---- hand-written checks ---- }

type
  TProc = procedure;

procedure Expect(P: TProc; const Want, What: string);
var
  Got: string;
begin
  Got := 'no error';
  try
    P;
  except
    on E: Exception do
      Got := PyExcName(E) + ': ' + E.Message;
  end;
  CheckStr(Want, Got, What);
end;

var
  GBin: TBinaryIOBase;
  GText: TTextIOWrapper;

procedure DoWrite;
begin
  GBin.WriteStr('x');
end;

procedure DoClose;
begin
  GBin.Close;
end;

procedure DoTell;
begin
  GText.Tell;
end;

procedure DoOpenNul;
begin
  IoOpen('a'#0'b').Free;
end;

procedure DoNegativeFd;
begin
  TFileIO.CreateFd(-1).Free;
end;

procedure DoFileno;
begin
  GBin.Fileno;
end;

procedure DoOpenTextBinary;
begin
  OpenText('x', 'rb').Free;
end;

procedure DoOpenBinaryText;
begin
  OpenBinary('x', 'r').Free;
end;

procedure DoBadCookie;
begin
  StrToCookie('12x');
end;

procedure DoHugeCookie;
begin
  StrToCookie(StringOfChar('9', 60));
end;

procedure TestBytesIOView;
var
  B: TBytesIO;
  V: TBytesIOView;
const
  Msg = 'BufferError: Existing exports of data: object cannot be re-sized';
begin
  B := TBytesIO.Create(BytesOf('abcdef'));
  GBin := B;
  V := B.GetBuffer;
  CheckInt(6, V.Size, 'view size');
  V.Data[1] := Ord('X');
  CheckStr('aXcdef', BytesToRaw(B.GetValue), 'view writes through');
  Expect(@DoWrite, Msg, 'write with a view');
  Expect(@DoClose, Msg, 'close with a view');
  V.Free;
  B.Seek(0, 2);
  DoWrite;
  CheckStr('aXcdefx', BytesToRaw(B.GetValue), 'write after the view');
  B.Free;
end;

procedure TestEnumerators;
var
  B: TBytesIO;
  S: TStringIO;
  Line, Acc: string;
  Bytes: TByteArray;
begin
  B := TBytesIO.Create(BytesOf('one'#10'two'#10'end'));
  Acc := '';
  for Bytes in B do
    Acc := Acc + BytesToRaw(Bytes) + '|';
  CheckStr('one'#10'|two'#10'|end|', Acc, 'for over bytes lines');
  B.Free;
  S := TStringIO.Create('one'#13#10'two'#13'end', NewlineNone);
  Acc := '';
  for Line in S do
    Acc := Acc + Line + '|';
  CheckStr('one'#10'|two'#10'|end|', Acc, 'for over text lines');
  S.Free;
end;

procedure TestStreams;
var
  M: TMemoryStream;
  R: TBufferedRandom;
  T: TTextIOWrapper;
  S: TIOStream;
  Buf: array[0..3] of Char;
  L: TStringList;
begin
  { text over a TStream that stays with the caller }
  M := TMemoryStream.Create;
  T := TTextIOWrapper.Create(TBufferedWriter.Create(
    TStreamRawIO.Create(M)), 'utf-8', '', #13#10);
  CheckInt64(6, T.Write('h'#$C3#$A9'llo'#10), 'characters written');
  T.Free;
  CheckInt64(8, M.Size, 'closing flushed into the TStream');
  M.Position := 0;
  R := TBufferedRandom.Create(TStreamRawIO.Create(M), 4);
  CheckStr('h'#$C3#$A9'llo'#13#10, BytesToRaw(R.Read), 'read back');
  R.Seek(1);
  R.WriteStr('__');
  R.Truncate(5);
  R.Free;
  CheckInt64(5, M.Size, 'truncated');
  CheckStr('h__ll', Copy(PChar(M.Memory), 1, 5), 'overwritten');
  M.Free;
  { and the other way: a TStream over a BytesIO }
  S := TIOStream.Create(TBytesIO.Create(BytesOf('a=1'#10'b=2'#10)), True);
  L := TStringList.Create;
  L.LoadFromStream(S);
  CheckStr('2', L.Values['b'], 'TStringList over a BytesIO');
  L.Free;
  CheckInt64(8, S.Size, 'Size');
  S.Position := 1;
  Buf[0] := #0;
  CheckInt(3, S.Read(Buf, 3), 'Read');
  CheckStr('=1'#10, Copy(Buf, 1, 3), 'Read data');
  S.Size := 2;
  CheckInt64(2, S.Size, 'SetSize');
  S.Position := 2;
  S.WriteBuffer(Buf[1], 1);
  CheckStr('a=1', BytesToRaw((S.Source as TBytesIO).GetValue), 'Write');
  S.Free;
end;

procedure TestOwnership;
var
  Raw: TBytesIO;
  W: TBufferedWriter;
  T: TTextIOWrapper;
  P: TBufferedRWPair;
begin
  Raw := TBytesIO.Create;
  W := TBufferedWriter.Create(Raw);
  W.OwnsRaw := False;
  W.WriteStr('abc');
  CheckInt(0, Length(Raw.GetValue), 'still buffered');
  W.Flush;
  CheckStr('abc', BytesToRaw(Raw.GetValue), 'flushed');
  W.Free;
  CheckBool(True, Raw.Closed, 'the wrapper closes what it does not own');
  Raw.Free;
  Raw := TBytesIO.Create;
  T := TTextIOWrapper.Create(Raw, 'utf-8');
  T.Write('abc');
  CheckBool(True, T.Detach = Raw, 'detach');
  T.Free;
  CheckBool(False, Raw.Closed, 'a detached buffer stays open');
  CheckStr('abc', BytesToRaw(Raw.GetValue), 'detach flushed');
  { one raw stream for both directions }
  P := TBufferedRWPair.Create(Raw, Raw);
  P.WriteStr('def');
  P.Free;
end;

procedure TestCookies;
var
  C: TTextCookie;
const
  Big = '340282366920938463463374607431768211456';
begin
  C := 1234567890123;
  CheckStr('1234567890123', CookieToStr(C), 'plain cookie');
  C := StrToCookie(Big);
  CheckInt64(0, C.StartPos, '2**128: start_pos');
  CheckInt(1, C.CharsToSkip, '2**128: chars_to_skip');
  CheckStr(Big, CookieToStr(C), '2**128 and back');
  CheckInt64(-1, StrToCookie('-1').StartPos, 'negative');
  Expect(@DoBadCookie, 'ValueError: invalid cookie: ''12x''', 'bad cookie');
  Expect(@DoHugeCookie, 'OverflowError: int too big to convert',
    'huge cookie');
  { inside a base64 run of utf-7 the position needs a long cookie }
  GText := TTextIOWrapper.Create(TBytesIO.Create(BytesOf('+AOkA6Q-x')),
    'utf-7');
  CheckStr(#$C3#$A9, GText.Read(1), 'one character');
  C := GText.TellCookie;
  CheckBool(True, C.CharsToSkip > 0, 'inside a sequence');
  Expect(@DoTell, 'OverflowError: the position ' + CookieToStr(C) +
    ' does not fit in 64 bits; use TellCookie', 'Tell');
  CheckStr(#$C3#$A9'x', GText.Read, 'the rest');
  GText.SeekCookie(C);
  CheckStr(#$C3#$A9'x', GText.Read, 'the rest again');
  GText.Free;
end;

procedure TestArguments;
begin
  Expect(@DoOpenNul, {$IFDEF WINDOWS}
    'ValueError: embedded null character' {$ELSE}
    'ValueError: embedded null byte' {$ENDIF}, 'NUL in a name');
  Expect(@DoNegativeFd, 'ValueError: negative file descriptor',
    'negative fd');
  Expect(@DoOpenTextBinary,
    'ValueError: OpenText needs a text mode, not ''rb''', 'OpenText');
  Expect(@DoOpenBinaryText,
    'ValueError: OpenBinary needs a binary mode, not ''r''', 'OpenBinary');
  GBin := TBytesIO.Create;
  Expect(@DoFileno, 'UnsupportedOperation: fileno', 'BytesIO.fileno');
  GBin.Free;
  CheckStr('latin-1', TextEncoding('latin-1'), 'text_encoding');
end;

type
  TOpener = class
    Path: string;
    Give: PtrInt;
    function Open(const APath: string; Flags: Integer): PtrInt;
  end;

function TOpener.Open(const APath: string; Flags: Integer): PtrInt;
begin
  Path := APath;
  Result := Give;
end;

procedure TestFiles(const Dir: string);
var
  F: TBinaryIOBase;
  Dup: TIOBase;
  T: TTextIOWrapper;
  O: TOpener;
  Name, Msg: string;
begin
  Name := Dir + 'h'#$C3#$A9'llo.txt';
  { newline=None writes the platform's line end }
  T := OpenText(Name, 'w', 'utf-8');
  T.Write('a'#10'b'#10);
  T.Free;
  F := OpenBinary(Name);
  CheckStr({$IFDEF WINDOWS} 'a'#13#10'b'#13#10 {$ELSE} 'a'#10'b'#10 {$ENDIF},
    BytesToRaw(F.Read), 'os.linesep');
  F.Free;
  T := OpenText(Name, 'r+', 'utf-8');
  CheckStr('a'#10'b'#10, T.Read, 'universal newlines');
  CheckStr('<_io.TextIOWrapper name=' + PythonReprStr(Name) +
    ' mode=''r+'' encoding=''utf-8''>', T.Repr, 'repr');
  { closefd=False: closing the second object leaves the first usable }
  Dup := IoOpenFd(T.Fileno, 'rb', 0, '', '', NewlineNone, False);
  Dup.Close;
  CheckBool(True, Dup.Closed, 'closed');
  Dup.Free;
  T.Seek(0);
  CheckStr('a'#10, T.ReadLine, 'the descriptor is still open');
  T.Free;
  O := TOpener.Create;
  O.Give := -3;
  Msg := '';
  try
    IoOpen('some', 'rb', 0, '', '', NewlineNone, True, @O.Open).Free;
  except
    on E: EPyValueError do
      Msg := E.Message;
  end;
  CheckStr('opener returned -3', Msg, 'failing opener');
  CheckStr('some', O.Path, 'the opener got the path');
  O.Free;
  { append mode starts at the end and stays there }
  F := OpenBinary(Name, 'ab+', 0);
  CheckBool(True, F.Tell > 0, 'append starts at the end');
  F.Seek(0);
  F.WriteStr('END');
  F.Seek(-3, 2);
  CheckStr('END', BytesToRaw(F.Read), 'appended');
  F.Free;
  SysUtils.DeleteFile(Name);
end;

{$IFDEF UNIX}
{ The results here were checked by hand against CPython on Linux. }
procedure TestPipes;
var
  Fd: TFilDes;
  R, W: TBinaryIOBase;
  B: TByteArray;
  Msg: string;
  N, Total: Int64;
begin
  CheckInt(0, fpPipe(Fd), 'pipe');
  fpFcntl(Fd[0], F_SETFL, O_NONBLOCK);
  fpFcntl(Fd[1], F_SETFL, O_NONBLOCK);
  R := TBinaryIOBase(IoOpenFd(Fd[0], 'rb', 0));
  W := TBinaryIOBase(IoOpenFd(Fd[1], 'wb', 0));
  CheckBool(False, R.Seekable, 'a pipe is not seekable');
  CheckBool(False, R.TryRead(5, B), 'read gives None');
  CheckBool(False, R.TryRead(-1, B), 'read() gives None');
  CheckBool(False, R.TryReadAll(B), 'readall gives None');
  Msg := '';
  try
    R.Tell;
  except
    on E: EPyOSError do
      Msg := E.PyName + ': ' + E.Message;
  end;
  CheckStr('OSError: [Errno 29] Illegal seek', Msg, 'tell on a pipe');
  W.WriteStr('hello');
  CheckBool(True, R.TryRead(-1, B), 'data has come');
  CheckStr('hello', BytesToRaw(B), 'read up to the point of blocking');
  B := nil;
  SetLength(B, 100000);
  Total := 0;
  repeat
    N := W.Write(B);
    if N > 0 then
      Inc(Total, N);
  until N < 0;
  CheckInt64(IONone, N, 'a full pipe: write gives None');
  CheckBool(True, Total > 0, 'after some was written');
  W.Free;
  R.Free;
  { a buffered writer on a pipe that fills up }
  CheckInt(0, fpPipe(Fd), 'pipe');
  fpFcntl(Fd[1], F_SETFL, O_NONBLOCK);
  W := TBufferedWriter.Create(TFileIO.CreateFd(Fd[1], 'w'), 1000);
  SetLength(B, 1000000);
  Msg := '';
  try
    W.Write(B);
  except
    on E: EPyBlockingIOError do
    begin
      Msg := E.Message;
      CheckBool(True, (E.CharactersWritten > 1000) and
        (E.CharactersWritten < 1000000), 'characters_written');
    end;
  end;
  CheckStr('[Errno ' + IntToStr(PY_EAGAIN) +
    '] write could not complete without blocking', Msg, 'BlockingIOError');
  { no reader any more }
  fpClose(Fd[0]);
  fpSignal(SIGPIPE, SignalHandler(SIG_IGN));
  Msg := '';
  try
    W.Flush;
  except
    on E: EPyOSError do
      Msg := E.PyName + ': ' + E.Message;
  end;
  CheckStr('BrokenPipeError: [Errno 32] Broken pipe', Msg, 'EPIPE');
  { the finalizer meets the same error and swallows it }
  W.Free;
end;
{$ENDIF}

type
  { several threads append records through one BufferedWriter }
  TWriterThread = class(TThread)
  public
    Target: TBinaryIOBase;
    Letter: Char;
    procedure Execute; override;
  end;

  { a raw stream that calls back into its own buffer }
  TReentrantRaw = class(TMockRaw)
  public
    Top: TBinaryIOBase;
    Seen: string;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
  end;

procedure TWriterThread.Execute;
var
  I: Integer;
begin
  for I := 1 to 2000 do
    Target.WriteStr(StringOfChar(Letter, 7) + #10);
end;

function TReentrantRaw.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  if Seen = '' then
    try
      Top.WriteStr('again');
      Seen := 'no error';
    except
      on E: Exception do
        Seen := PyExcName(E) + ': ' + E.Message;
    end;
  Result := inherited WriteBuf(Buf, Count);
end;

procedure TestThreads;
var
  Raw: TBytesIO;
  W: TBufferedWriter;
  T: array[0..3] of TWriterThread;
  I, J, Bad: Integer;
  Lines: TBytesList;
  R: TReentrantRaw;
begin
  Raw := TBytesIO.Create;
  W := TBufferedWriter.Create(Raw, 100);
  W.OwnsRaw := False;
  for I := 0 to 3 do
  begin
    T[I] := TWriterThread.Create(True);
    T[I].Target := W;
    T[I].Letter := Chr(65 + I);
    T[I].Start;
  end;
  for I := 0 to 3 do
  begin
    T[I].WaitFor;
    T[I].Free;
  end;
  W.Flush;
  Raw.Seek(0);
  Lines := Raw.ReadLines;
  CheckInt(8000, Length(Lines), 'records of four threads');
  Bad := 0;
  for I := 0 to High(Lines) do
  begin
    if Length(Lines[I]) <> 8 then
      Inc(Bad);
    for J := 1 to Length(Lines[I]) - 2 do
      if Lines[I][J] <> Lines[I][0] then
        Inc(Bad);
  end;
  CheckInt(0, Bad, 'no record is torn');
  W.Free;
  Raw.Free;
  R := TReentrantRaw.Create('m:ws::0::');
  W := TBufferedWriter.Create(R, 4);
  R.Top := W;
  W.WriteStr('abcdefgh');
  CheckStr('RuntimeError: reentrant call inside <_io.BufferedWriter>',
    R.Seen, 'reentrant write');
  W.Free;
end;

{ sizes well over the buffer, through every layer }
procedure TestLineSep(const Dir: string);
var
  T: TTextIOWrapper;
  Old: string;
begin
  Old := IoLineSep;
  CheckStr({$IFDEF WINDOWS} #13#10 {$ELSE} #10 {$ENDIF}, IoLineSep,
    'os.linesep');
  try
    IoLineSep := #13#10;
    T := OpenText(Dir + 'sep', 'w', 'utf-8');
    T.Write('a'#10'b'#13#10);
    T.Free;
    T := OpenText(Dir + 'sep', 'r', 'utf-8', '', '');
    CheckStr('a'#13#10'b'#13#13#10, T.Read, 'newline=None on Windows');
    T.Free;
    T := OpenText(Dir + 'sep', 'w', 'utf-8', '', #10);
    T.Write('a'#10);
    T.Free;
    T := OpenText(Dir + 'sep', 'a', 'utf-8', '', #13);
    T.Write('b'#10);
    T.Free;
    T := OpenText(Dir + 'sep', 'r', 'utf-8', '', '');
    CheckStr('a'#10'b'#13, T.Read, 'other newlines do not use it');
    T.Free;
  finally
    IoLineSep := Old;
  end;
  SysUtils.DeleteFile(Dir + 'sep');
end;

procedure TestBig(const Dir: string);
var
  T: TTextIOWrapper;
  F: TBinaryIOBase;
  I, N: Integer;
  Line: string;
  Ok: Boolean;
  C: TTextCookie;
const
  Tail = ' '#$E2#$82#$AC' line'#10;
begin
  T := OpenText(Dir + 'big', 'w', 'utf-8', '', #10);
  for I := 0 to 49999 do
    T.Write(IntToStr(I) + Tail);
  T.Free;
  T := OpenText(Dir + 'big', 'r', 'utf-8');
  N := 0;
  Ok := True;
  for Line in T do
  begin
    Ok := Ok and (Line = IntToStr(N) + Tail);
    Inc(N);
  end;
  CheckBool(True, Ok, 'every line');
  CheckInt(50000, N, 'line count');
  T.Seek(0);
  for I := 0 to 30000 do
    Line := T.ReadLine;
  CheckStr('30000' + Tail, Line, 'line 30000');
  C := T.TellCookie;
  Line := T.Read(100000);
  T.SeekCookie(C);
  CheckBool(True, T.Read(100000) = Line, 'tell and seek far inside');
  T.Free;
  F := OpenBinary(Dir + 'big');
  N := Length(F.Read(100001));
  CheckInt(100001, N, 'a read over many blocks');
  Inc(N, Length(F.Read));
  F.Seek(0, 2);
  CheckInt64(F.Tell, N, 'and the rest');
  F.Free;
  SysUtils.DeleteFile(Dir + 'big');
end;

var
  TempDir, LineSep: string;

begin
  RegisterEncodings;
  TempDir := IncludeTrailingPathDelimiter(GetTempDir) + 'pyio_' +
    IntToStr(GetProcessID);
  if DirectoryExists(TempDir) then
    RemoveTree(TempDir);     { left by a run that died with the same pid }
  ForceDirectories(TempDir);
  { the goldens were recorded where os.linesep is '\n' }
  LineSep := IoLineSep;
  IoLineSep := #10;
  TestGoldens(TempDir);
  IoLineSep := LineSep;
  TestLineSep(TempDir + PathDelim);
  TestBytesIOView;
  TestEnumerators;
  TestStreams;
  TestOwnership;
  TestCookies;
  TestArguments;
  TestFiles(TempDir + PathDelim);
  {$IFDEF UNIX}
  TestPipes;
  {$ENDIF}
  TestThreads;
  TestBig(TempDir + PathDelim);
  RemoveTree(TempDir);
  Halt(TestFinish);
end.
