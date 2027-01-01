program test_Email;

{ Console test runner for Email. The steps and their answers are those of
  real CPython 3.12.13 (src/email_goldens.py). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, StringX, TestKit,
  ServerKit, Codecs, Binascii, DateTimeX, EmailAddr, Re, TimeX, Email;

{$I email_goldens.inc}

var
  H: THeader;

function ErrorText(E: Exception): string;
var
  N: string;
begin
  if E is EPyError then
    N := EPyError(E).PyName
  else if E is EBinasciiError then
    N := 'Error'
  else if E is ECodecsUnicodeEncodeError then
    N := 'UnicodeEncodeError'
  else if E is ECodecsUnicodeDecodeError then
    N := 'UnicodeDecodeError'
  else if E is ECodecsLookupError then
    N := 'LookupError'
  else
    N := E.ClassName;
  Result := N + ': ' + E.Message;
end;

{ the str of a step argument: its bytes decoded with surrogateescape }
function S(const A: TStringArray; I: Integer; const Def: string = ''):
  string;
begin
  Result := CodecDecodeBytes(BytesOf(KitArg(A, I, Def)), 'utf-8',
    'surrogateescape');
end;

{ the bytes of a step argument }
function B(const A: TStringArray; I: Integer; const Def: string = ''):
  RawByteString;
begin
  Result := KitArg(A, I, Def);
end;

function R(const X: string): string;
begin
  Result := PythonReprStr(X);
end;

function RB(const X: RawByteString): string;
begin
  Result := PythonReprBytes(X);
end;

function RO(const X: TOptStr): string;
begin
  Result := OptRepr(X);
end;

function Opt(const X: string): TOptStr;
begin
  if X = '-' then
    Result := ONone
  else
    Result := OS(X);
end;

function OptS(const A: TStringArray; I: Integer): TOptStr;
begin
  Result := Opt(S(A, I, '-'));
end;

function EncName(E: Integer): string;
begin
  if E = ENC_NONE then
    Result := 'None'
  else
    Result := IntToStr(E);
end;

function Names(D: TDefectList): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to D.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + DefectName(D.Defect(I));
  end;
  Result := Result + ']';
end;

function StrList(const L: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    if L[I] = #0 then
      Result := Result + 'None'
    else
      Result := Result + R(L[I]);
  end;
  Result := Result + ']';
end;

function Tup(const Items: array of string): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Items[I];
  end;
  if Length(Items) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function PairsRepr(const P: TEmailPairs): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Tup([R(P[I].RealName), R(P[I].Address)]);
  end;
  Result := Result + ']';
end;

function DateRepr(const D: TParsedDate; N: Integer = 10): string;
var
  T: string;
begin
  T := IntToStr(D.Year) + ', ' + IntToStr(D.Month) + ', ' + IntToStr(D.Day) +
    ', ' + IntToStr(D.Hour) + ', ' + IntToStr(D.Minute) + ', ' +
    IntToStr(D.Second) + ', ' + IntToStr(D.Weekday) + ', ' +
    IntToStr(D.Yearday) + ', ' + IntToStr(D.IsDst);
  if N = 10 then
  begin
    if D.TzOffset.Has then
      T := T + ', ' + IntToStr(D.TzOffset.V)
    else
      T := T + ', None';
  end;
  Result := '(' + T + ')';
end;

function DecodedRepr(const P: TDecodedParts): string;
var
  I: Integer;
  D: string;
begin
  Result := '[';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + ', ';
    if P[I].IsBytes then
      D := RB(P[I].Data)
    else
      D := R(P[I].Data);
    Result := Result + Tup([D, RO(P[I].Charset)]);
  end;
  Result := Result + ']';
end;

function ParamValueRepr(const V: TParamValue): string;
begin
  if V.IsTuple then
    Result := Tup([RO(V.Charset), RO(V.Language), R(V.Value)])
  else
    Result := R(V.Value);
end;

function DtIso(const Dt: TDateTimeRec): string;
var
  Off: Integer;
  Sign: string;
begin
  Result := Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2d', [Dt.Date.Year,
    Dt.Date.Month, Dt.Date.Day, Dt.Time.Hour, Dt.Time.Minute,
    Dt.Time.Second]);
  if Dt.HasTz then
  begin
    Off := Dt.OffsetSeconds;
    if Off < 0 then
      Sign := '-'
    else
      Sign := '+';
    Off := Abs(Off);
    Result := Result + Sign + Format('%.2d:%.2d', [Off div 3600,
      (Off mod 3600) div 60]);
    if Off mod 60 <> 0 then
      Result := Result + Format(':%.2d', [Off mod 60]);
  end;
end;

{ ---- the steps }

function DoCharset(const A: TStringArray): string;
var
  C: TCharset;
  Gbe: string;
begin
  C := TCharset.Create(S(A, 0));
  try
    try
      Gbe := C.GetBodyEncoding;
      if Gbe = '' then
        Gbe := 'encode_7or8bit';
    except
      on EPyAssertionError do
        Gbe := 'AssertionError';
    end;
    Result := 'input=' + R(C.InputCharset) + ' header=' +
      EncName(C.HeaderEncoding) + ' body=' + EncName(C.BodyEncoding) +
      ' output=' + R(C.OutputCharset) + ' incodec=' + RO(C.InputCodec) +
      ' outcodec=' + RO(C.OutputCodec) + ' body_encoding=' + Gbe +
      ' output_charset=' + R(C.GetOutputCharset) + ' repr=' + R(C.Repr);
  finally
    C.Free;
  end;
end;

function DoCharsetOp(const Verb: string; const A: TStringArray): string;
var
  C: TCharset;
  M: TMaxLengths;
begin
  C := TCharset.Create(S(A, 0));
  try
    if Verb = 'cheq' then
      Result := KitBool(C.Equals(S(A, 1)))
    else if Verb = 'chenc' then
      Result := R(C.HeaderEncode(S(A, 1)))
    else if Verb = 'chlines' then
    begin
      M.First := StrToInt(A[2]);
      M.Rest := StrToInt(A[3]);
      M.Started := False;
      Result := StrList(C.HeaderEncodeLines(S(A, 1), M));
    end
    else
      Result := R(C.BodyEncode(S(A, 1)));
  finally
    C.Free;
  end;
end;

function DoEw(const Verb: string; const A: TStringArray): string;
var
  D: TDefectList;
  X: RawByteString;
  E: TEwDecoded;
  I: Integer;
  Strs: string;
begin
  D := TDefectList.Create;
  try
    if Verb = 'ewdecq' then
    begin
      X := EwDecodeQ(B(A, 0), D);
      Result := RB(X) + ' ' + Names(D);
    end
    else if Verb = 'ewdecb' then
    begin
      X := EwDecodeB(B(A, 0), D);
      Result := RB(X) + ' ' + Names(D);
    end
    else
    begin
      E := EwDecode(S(A, 0), D);
      Strs := '[';
      for I := 0 to D.Count - 1 do
      begin
        if I > 0 then
          Strs := Strs + ', ';
        Strs := Strs + R(DefectStr(D.Defect(I)));
      end;
      Strs := Strs + ']';
      Result := Tup([R(E.Str), R(E.Charset), R(E.Lang)]) + ' ' + Names(D) +
        ' ' + Strs;
    end;
  finally
    D.Free;
  end;
end;

function DoFmtDt(const A: TStringArray): string;
var
  Dt: TDateTimeRec;
begin
  if KitArg(A, 6, '-') = '-' then
    Dt := DateTimeCreate(StrToInt(A[0]), StrToInt(A[1]), StrToInt(A[2]),
      StrToInt(A[3]), StrToInt(A[4]), StrToInt(A[5]), 0)
  else
    Dt := DateTimeWithOffset(StrToInt(A[0]), StrToInt(A[1]), StrToInt(A[2]),
      StrToInt(A[3]), StrToInt(A[4]), StrToInt(A[5]), 0, StrToInt(A[6]));
  Result := R(FormatDatetime(Dt, KitArg(A, 7, '0') = '1'));
end;

function DoGetAddrs(const A: TStringArray): string;
var
  V: array of string;
  I: Integer;
begin
  V := nil;
  SetLength(V, Length(A) - 1);
  for I := 1 to High(A) do
    V[I - 1] := S(A, I);
  Result := PairsRepr(GetAddresses(V, A[0] = '1'));
end;

function DoDecParams(const A: TStringArray): string;
var
  P, Res: TParams;
  I, K: Integer;
  X: string;
begin
  P := nil;
  SetLength(P, Length(A));
  for I := 0 to High(A) do
  begin
    X := S(A, I);
    K := Pos('=', X);
    if I = 0 then
    begin
      P[I].Name := X;
      P[I].Value := PV('');
      Continue;
    end;
    if K = 0 then
      raise EPyValueError.Create('not enough values to unpack (expected 2, ' +
        'got 1)');
    P[I].Name := Copy(X, 1, K - 1);
    P[I].Value := PV(Copy(X, K + 1, MaxInt));
  end;
  Res := DecodeParams(P);
  Result := '[' + Tup([R(Res[0].Name)]);
  for I := 1 to High(Res) do
    Result := Result + ', ' + Tup([R(Res[I].Name),
      ParamValueRepr(Res[I].Value)]);
  Result := Result + ']';
end;

function DoCollapse(const A: TStringArray): string;
var
  V: TParamValue;
begin
  if KitArg(A, 1, '') = '' then
    V := PV(S(A, 0))
  else
  begin
    V.IsTuple := True;
    V.Value := S(A, 0);
    V.Charset := Opt(S(A, 1));
    V.Language := Opt(S(A, 2));
  end;
  Result := R(CollapseRfc2231Value(V, KitArg(A, 3, 'replace'),
    KitArg(A, 4, 'us-ascii')));
end;

function DoMaxAppend(const A: TStringArray): string;
var
  L: TStringList;
  I: Integer;
  Arr: TStringArray;
begin
  L := TStringList.Create;
  try
    for I := 2 to High(A) do
      QuoprimimeMaxAppend(L, S(A, I), StrToInt(A[0]), S(A, 1));
    Arr := nil;
    SetLength(Arr, L.Count);
    for I := 0 to L.Count - 1 do
      Arr[I] := L[I];
    Result := StrList(Arr);
  finally
    L.Free;
  end;
end;

function MaxLen(const A: TStringArray; I: Integer): Integer;
begin
  if KitArg(A, I, '-') = '-' then
    Result := -1
  else
    Result := StrToInt(A[I]);
end;

function CsArg(const A: TStringArray; I: Integer): string;
begin
  Result := KitArg(A, I, '-');
  if Result = '-' then
    Result := '';
end;

{ ---- stage 2: _policybase, message, parsers, generators }

var
  M: TMessage;
  MPath: string;
  Pol: TPolicy;
  Policies: TObjectList;

function VRepr(const V: TFieldValue): string;
var
  N: string;
begin
  if V.IsNone then
    Result := 'None'
  else if V.V = nil then
    Result := R(V.S)
  else if V.V.Obj.IsStr then
    Result := R(V.V.Obj.Str)
  else
  begin
    N := V.V.Obj.PyTypeName;
    Result := N + '(' + R(V.V.Obj.Str) + ')';
  end;
end;

function DRepr(D: TDefectList): string;
var
  I: Integer;
  X: string;
begin
  Result := '[';
  for I := 0 to D.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + DefectName(D.Defect(I));
    X := DefectStr(D.Defect(I));
    if X <> '' then
      Result := Result + '(' + R(X) + ')';
  end;
  Result := Result + ']';
end;

function FieldsRepr(const F: TFields): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(F) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + R(F[I].Name) + ', ' + VRepr(F[I].Value) + ')';
  end;
  Result := Result + ']';
end;

function Dump(X: TMessage; Lvl: Integer = 0): string;
var
  I: Integer;
begin
  Result := StringOfChar(' ', 2 * Lvl) + X.GetContentType + ' [' +
    X.GetDefaultType + ']';
  if X.GetUnixFrom.Has then
    Result := Result + ' unixfrom=' + RO(X.GetUnixFrom);
  Result := Result + ' headers=' + FieldsRepr(X.RawItems);
  if X.IsMultipart then
    Result := Result + ' parts=' + IntToStr(X.PartCount)
  else
    Result := Result + ' payload=' + RO(X.RawPayload);
  if X.Preamble.Has then
    Result := Result + ' preamble=' + RO(X.Preamble);
  if X.Epilogue.Has then
    Result := Result + ' epilogue=' + RO(X.Epilogue);
  if X.Defects.Count > 0 then
    Result := Result + ' defects=' + DRepr(X.Defects);
  if X.IsMultipart then
    for I := 0 to X.PartCount - 1 do
      Result := Result + #10 + Dump(X.GetPayloadItem(I), Lvl + 1);
end;

function Target: TMessage;
var
  I: Integer;
begin
  Result := M;
  for I := 1 to Length(MPath) do
    Result := Result.GetPayloadItem(Ord(MPath[I]) - Ord('0'));
end;

procedure SetRoot(X: TMessage);
begin
  if X <> M then
    M.Free;
  M := X;
  MPath := '';
end;

function Keep(P: TPolicy): TPolicy;
begin
  Policies.Add(P);
  Result := P;
end;

function ArgsFrom(const A: TStringArray; First: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) - First);
  for I := First to High(A) do
    Result[I - First] := S(A, I);
end;

function PValue(const V: string): TParamValue;
var
  Parts: TStringArray;
begin
  if (V <> '') and (V[1] = '*') then
  begin
    Parts := Copy(V, 2, MaxInt).Split([''''], 3);
    Result := ParamTuple(Opt(Parts[0]), OS(Parts[1]), Parts[2]);
  end
  else
    Result := PV(V);
end;

function PVRepr(const V: TParamValue): string;
begin
  if V.IsTuple then
    Result := Tup([RO(V.Charset), RO(V.Language), R(V.Value)])
  else
    Result := R(V.Value);
end;

function ParamsRepr(const P: TParams): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Tup([R(P[I].Name), PVRepr(P[I].Value)]);
  end;
  Result := Result + ']';
end;

function OptStrsRepr(const L: TOptStrArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + RO(L[I]);
  end;
  Result := Result + ']';
end;

function TypesRepr(const L: TMessageArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + R(L[I].GetContentType);
  end;
  Result := Result + ']';
end;

function IntArg(const A: TStringArray; I: Integer; Def: Integer): Integer;
var
  X: string;
begin
  X := KitArg(A, I, '-');
  if X = '-' then
    Result := Def
  else
    Result := StrToInt(X);
end;

function MangleArg(const A: TStringArray; I: Integer): TMangle;
var
  X: string;
begin
  X := KitArg(A, I, '-');
  if X = '-' then
    Result := mfNone
  else if X = '1' then
    Result := mfTrue
  else
    Result := mfFalse;
end;

function ParseWith(const Text: string; HeadersOnly: Boolean): TMessage;
var
  P: TParser;
begin
  P := TParser.Create(nil, Pol);
  try
    Result := P.ParseStr(Text, HeadersOnly);
  finally
    P.Free;
  end;
end;

function DoGen(const A: TStringArray; Kind: Integer): string;
var
  Fp: TMemoryStream;
  G: TGenerator;
  P: TPolicy;
  Fmt: string;
begin
  P := nil;
  if KitArg(A, 4, '0') = '1' then
    P := Pol;
  Fp := TMemoryStream.Create;
  try
    case Kind of
      0: G := TGenerator.Create(Fp, MangleArg(A, 0), IntArg(A, 1, -1), P);
      1: G := TBytesGenerator.Create(Fp, MangleArg(A, 0), IntArg(A, 1, -1),
        P);
    else
      begin
        Fmt := S(A, 2, '-');
        if Fmt = '-' then
          Fmt := '';
        G := TDecodedGenerator.CreateFmt(Fp, MangleArg(A, 0),
          IntArg(A, 1, -1), Fmt, nil);
      end;
    end;
    try
      if Kind = 2 then
        G.Flatten(Target)
      else
        G.FlattenOpt(Target, KitArg(A, 3, '0') = '1', OptS(A, 2));
    finally
      G.Free;
    end;
    SetLength(Result, Fp.Size);
    if Fp.Size > 0 then
      Move(Fp.Memory^, Result[1], Fp.Size);
    if Kind = 1 then
      Result := RB(Result)
    else
      Result := R(Result);
  finally
    Fp.Free;
  end;
end;

{ what each feed() does, and then close() }
function DoFeeds(const A: TStringArray): string;
var
  FP: TFeedParser;
  Kind: string;
  I: Integer;
begin
  Result := '';
  Kind := KitArg(A, 0, '');
  if Kind = 'b' then
    FP := TBytesFeedParser.Create(nil, Pol)
  else
    FP := TFeedParser.Create(nil, Pol);
  try
    if Kind = 'h' then
      FP.SetHeadersOnly;
    for I := 1 to High(A) do
      try
        if Kind = 'b' then
          TBytesFeedParser(FP).FeedBytes(B(A, I))
        else
          FP.Feed(S(A, I));
        Result := Result + 'fed; ';
      except
        on E: Exception do
          Result := Result + ErrorText(E) + '; ';
      end;
    try
      SetRoot(FP.Close);
      Result := Result + Dump(M);
    except
      on E: Exception do
        Result := Result + ErrorText(E);
    end;
  finally
    FP.Free;
  end;
end;

function Step2(const Verb: string; const A: TStringArray;
  out Handled: Boolean): string;
var
  P: TPolicy;
  FP: TFeedParser;
  BP: TBytesParser;
  HP2: THeaderParser;
  Vals: TFieldValues;
  Params: TParams;
  HPs: array of THeaderParam;
  I: Integer;
  K, V, Cs: string;
  Eq: Integer;
  Value: TFieldValue;
  Fld: TField;
  T: TMessage;
begin
  Result := '';
  Handled := True;
  if Verb = 'pol' then
  begin
    Pol := Keep(TCompat32.CreateKw(ArgsFrom(A, 0)));
    Result := Pol.Repr;
  end
  else if Verb = 'pclone' then
  begin
    Pol := Keep(Pol.Clone(ArgsFrom(A, 0)));
    Result := Pol.Repr;
  end
  else if Verb = 'padd' then
  begin
    P := Keep(TCompat32.CreateKw(ArgsFrom(A, 0)));
    Pol := Keep(Pol.Add(P));
    Result := Pol.Repr;
  end
  else if Verb = 'pattrs' then
  begin
    if Pol.MaxLineLength.Has then
      K := IntToStr(Pol.MaxLineLength.V)
    else
      K := 'None';
    Result := Tup([KitBool(Pol.RaiseOnDefect), R(Pol.Linesep),
      R(Pol.CteType), K, KitBool(Pol.MangleFrom), 'None',
      KitBool(Pol.VerifyGeneratedHeaders)]);
  end
  else if Verb = 'hsp' then
  begin
    Fld := Pol.HeaderSourceParse(ArgsFrom(A, 0));
    Result := Tup([R(Fld.Name), VRepr(Fld.Value)]);
  end
  else if Verb = 'fold' then
  begin
    Cs := KitArg(A, 3, '-');
    if Cs <> '-' then
      Value := FVObj(THeader.Create(OS(S(A, 1)), Cs))
    else
      Value := FVStr(S(A, 1));
    if KitArg(A, 2, '0') = '1' then
      Result := RB(Pol.FoldBinary(S(A, 0), Value))
    else
      Result := R(Pol.Fold(S(A, 0), Value));
  end
  else if Verb = 'fetch' then
    Result := VRepr(Pol.HeaderFetchParse(S(A, 0), FVStr(S(A, 1))))
  else if Verb = 'parse' then
  begin
    SetRoot(ParseWith(S(A, 0), KitArg(A, 1, '0') = '1'));
    Result := Dump(M);
  end
  else if Verb = 'hparse' then
  begin
    HP2 := THeaderParser.Create(nil, Pol);
    try
      SetRoot(HP2.ParseStr(S(A, 0)));
    finally
      HP2.Free;
    end;
    Result := Dump(M);
  end
  else if (Verb = 'parseb') or (Verb = 'hparseb') then
  begin
    if Verb = 'parseb' then
      BP := TBytesParser.Create(nil, Pol)
    else
      BP := TBytesHeaderParser.Create(nil, Pol);
    try
      SetRoot(BP.ParseBytes(B(A, 0), KitArg(A, 1, '0') = '1'));
    finally
      BP.Free;
    end;
    Result := Dump(M);
  end
  else if Verb = 'feeds' then
    Result := DoFeeds(A)
  else if (Verb = 'feed') or (Verb = 'feedb') then
  begin
    if Verb = 'feed' then
      FP := TFeedParser.Create(nil, Pol)
    else
      FP := TBytesFeedParser.Create(nil, Pol);
    try
      for I := 0 to High(A) do
        if Verb = 'feed' then
          FP.Feed(S(A, I))
        else
          TBytesFeedParser(FP).FeedBytes(B(A, I));
      SetRoot(FP.Close);
    finally
      FP.Free;
    end;
    Result := Dump(M);
  end
  else if Verb = 'new' then
    SetRoot(TMessage.Create(Pol))
  else if Verb = 'part' then
  begin
    MPath := KitArg(A, 0, '');
    Result := Dump(Target);
  end
  else if Verb = 'dump' then
    Result := Dump(Target)
  else if Verb = 'copy' then
  begin
    SetRoot(M.DeepCopy);
    Result := Dump(M);
  end
  else if Verb = 'set' then
  begin
    if S(A, 1, '-') = '-' then
      Target.SetItem(S(A, 0), FVNone)
    else
      Target.SetItem(S(A, 0), S(A, 1));
  end
  else if Verb = 'seth' then
  begin
    Cs := KitArg(A, 2, '-');
    if Cs = '-' then
      Cs := '';
    Target.SetItem(S(A, 0), FVObj(THeader.Create(OS(S(A, 1)), Cs)));
  end
  else if Verb = 'del' then
    Target.DelItem(S(A, 0))
  else if Verb = 'get' then
    Result := VRepr(Target.GetItem(S(A, 0)))
  else if Verb = 'getall' then
  begin
    if not Target.GetAll(S(A, 0), Vals) then
      Result := 'None'
    else
    begin
      Result := '[';
      for I := 0 to High(Vals) do
      begin
        if I > 0 then
          Result := Result + ', ';
        Result := Result + VRepr(Vals[I]);
      end;
      Result := Result + ']';
    end;
  end
  else if Verb = 'keys' then
    Result := StrList(Target.Keys)
  else if Verb = 'values' then
  begin
    Vals := Target.Values;
    Result := '[';
    for I := 0 to High(Vals) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + VRepr(Vals[I]);
    end;
    Result := Result + ']';
  end
  else if Verb = 'items' then
    Result := FieldsRepr(Target.Items)
  else if Verb = 'len' then
    Result := IntToStr(Target.Len)
  else if Verb = 'has' then
    Result := KitBool(Target.Contains(S(A, 0)))
  else if Verb = 'addh' then
  begin
    HPs := nil;
    SetLength(HPs, Length(A) - 2);
    for I := 2 to High(A) do
    begin
      V := S(A, I);
      Eq := Pos('=', V);
      if Eq = 0 then
        HPs[I - 2] := HPNone(V)
      else
      begin
        HPs[I - 2].Name := Copy(V, 1, Eq - 1);
        HPs[I - 2].Value.Has := True;
        HPs[I - 2].Value.V := PValue(Copy(V, Eq + 1, MaxInt));
      end;
    end;
    Target.AddHeader(S(A, 0), OptS(A, 1), HPs);
  end
  else if Verb = 'replh' then
    Target.ReplaceHeader(S(A, 0), S(A, 1))
  else if Verb = 'ctype' then
  begin
    T := Target;
    Result := Tup([R(T.GetContentType), R(T.GetContentMaintype),
      R(T.GetContentSubtype), R(T.GetDefaultType)]);
  end
  else if Verb = 'setdef' then
    Target.SetDefaultType(S(A, 0))
  else if Verb = 'params' then
  begin
    if Target.GetParams(Params, S(A, 0, 'content-type'),
      KitArg(A, 1, '1') = '1') then
      Result := ParamsRepr(Params)
    else
      Result := 'None';
  end
  else if Verb = 'param' then
  begin
    with Target.GetParam(S(A, 0), S(A, 1, 'content-type'),
      KitArg(A, 2, '1') = '1') do
      if Has then
        Result := PVRepr(V)
      else
        Result := 'None';
  end
  else if Verb = 'setparam' then
  begin
    Cs := S(A, 4, '-');
    if Cs = '-' then
      Cs := '';
    Target.SetParam(S(A, 0), PValue(S(A, 1)), S(A, 2, 'Content-Type'),
      KitArg(A, 3, '1') = '1', Cs, S(A, 5, ''), KitArg(A, 6, '0') = '1');
  end
  else if Verb = 'delparam' then
    Target.DelParam(S(A, 0), S(A, 1, 'content-type'), KitArg(A, 2, '1') = '1')
  else if Verb = 'settype' then
    Target.SetType(S(A, 0), S(A, 1, 'Content-Type'), KitArg(A, 2, '1') = '1')
  else if Verb = 'filename' then
    Result := RO(Target.GetFilename(OptS(A, 0)))
  else if Verb = 'boundary' then
    Result := RO(Target.GetBoundary(OptS(A, 0)))
  else if Verb = 'setbnd' then
    Target.SetBoundary(S(A, 0))
  else if Verb = 'ccs' then
    Result := RO(Target.GetContentCharset(OptS(A, 0)))
  else if Verb = 'charsets' then
    Result := OptStrsRepr(Target.GetCharsets(OptS(A, 0)))
  else if Verb = 'cdisp' then
    Result := RO(Target.GetContentDisposition)
  else if Verb = 'payload' then
  begin
    T := Target;
    if KitArg(A, 0, '-') <> '-' then
      Result := Dump(T.GetPayloadItem(StrToInt(KitArg(A, 0, '-'))))
    else if T.IsMultipart then
      Result := 'list[' + IntToStr(T.PartCount) + ']'
    else
      Result := RO(T.GetPayload);
  end
  else if Verb = 'payloadd' then
  begin
    T := Target;
    with T.GetPayloadDecoded do
      if Has then
        Result := RB(S)
      else
        Result := 'None';
    Result := Result + ' ' + DRepr(T.Defects);
  end
  else if Verb = 'setp' then
  begin
    Cs := KitArg(A, 1, '-');
    if Cs = '-' then
      Cs := '';
    Target.SetPayload(OptS(A, 0), Cs);
    Result := Dump(Target);
  end
  else if Verb = 'setpb' then
  begin
    Cs := KitArg(A, 1, '-');
    if Cs = '-' then
      Cs := '';
    Target.SetPayloadBytes(B(A, 0), Cs);
    Result := Dump(Target);
  end
  else if Verb = 'setcs' then
  begin
    Cs := KitArg(A, 0, '-');
    if Cs = '-' then
      Target.SetCharset(TCharset(nil))
    else
      Target.SetCharset(Cs);
    Result := Dump(Target);
  end
  else if Verb = 'getcs' then
  begin
    if Target.GetCharset = nil then
      Result := 'None'
    else
      Result := R(Target.GetCharset.Str);
  end
  else if Verb = 'unixfrom' then
    Target.SetUnixFrom(OptS(A, 0))
  else if Verb = 'attach' then
    Target.Attach(ParseWith(S(A, 0), False))
  else if Verb = 'attachnew' then
    Target.Attach(TMessage.Create(Pol))
  else if Verb = 'walk' then
    Result := TypesRepr(Target.Walk)
  else if Verb = 'enc' then
  begin
    K := KitArg(A, 0, '');
    if K = 'base64' then
      EncodeBase64(Target)
    else if K = 'quopri' then
      EncodeQuopri(Target)
    else if K = '7or8bit' then
      Encode7or8bit(Target)
    else
      EncodeNoop(Target);
    Result := Dump(Target);
  end
  else if Verb = 'struct' then
    Result := R(Structure(Target, 0, KitArg(A, 0, '0') = '1'))
  else if Verb = 'bodylines' then
    Result := StrList(BodyLineIterator(Target, KitArg(A, 0, '0') = '1'))
  else if Verb = 'typed' then
  begin
    K := S(A, 1, '-');
    if K = '-' then
      K := '';
    Result := TypesRepr(TypedSubpartIterator(Target, S(A, 0, 'text'), K));
  end
  else if Verb = 'str' then
  begin
    K := KitArg(A, 1, '0');
    if K = '-' then
      I := -1
    else
      I := StrToInt(K);
    Result := R(Target.AsString(KitArg(A, 0, '0') = '1', I));
  end
  else if Verb = 'bytes' then
    Result := RB(Target.AsBytes(KitArg(A, 0, '0') = '1'))
  else if Verb = 'gen' then
    Result := DoGen(A, 0)
  else if Verb = 'bgen' then
    Result := DoGen(A, 1)
  else if Verb = 'dgen' then
    Result := DoGen(A, 2)
  else if Verb = 'mkbnd' then
    Result := R(TGenerator.MakeBoundary(OptS(A, 0)))
  else
    Handled := False;
end;

{ ---- _header_value_parser }

function CallHvp(const Fn, Value: string; const A: TStringArray;
  out Rest: string; out HasRest: Boolean): TToken;
begin
  HasRest := True;
  Rest := '';
  if Fn = 'get_unstructured' then
  begin
    HasRest := False;
    Exit(GetUnstructured(Value));
  end;
  if Fn = 'parse_message_id' then
  begin
    HasRest := False;
    Exit(ParseMessageId(Value));
  end;
  if Fn = 'parse_mime_version' then
  begin
    HasRest := False;
    Exit(ParseMimeVersion(Value));
  end;
  if Fn = 'parse_mime_parameters' then
  begin
    HasRest := False;
    Exit(ParseMimeParameters(Value));
  end;
  if Fn = 'parse_content_type_header' then
  begin
    HasRest := False;
    Exit(ParseContentTypeHeader(Value));
  end;
  if Fn = 'parse_content_disposition_header' then
  begin
    HasRest := False;
    Exit(ParseContentDispositionHeader(Value));
  end;
  if Fn = 'parse_content_transfer_encoding_header' then
  begin
    HasRest := False;
    Exit(ParseContentTransferEncodingHeader(Value));
  end;
  if Fn = 'get_qp_ctext' then Exit(GetQpCtext(Value, Rest));
  if Fn = 'get_qcontent' then Exit(GetQcontent(Value, Rest));
  if Fn = 'get_atext' then Exit(GetAtext(Value, Rest));
  if Fn = 'get_bare_quoted_string' then Exit(GetBareQuotedString(Value, Rest));
  if Fn = 'get_comment' then Exit(GetComment(Value, Rest));
  if Fn = 'get_cfws' then Exit(GetCfws(Value, Rest));
  if Fn = 'get_quoted_string' then Exit(GetQuotedString(Value, Rest));
  if Fn = 'get_atom' then Exit(GetAtom(Value, Rest));
  if Fn = 'get_dot_atom_text' then Exit(GetDotAtomText(Value, Rest));
  if Fn = 'get_dot_atom' then Exit(GetDotAtom(Value, Rest));
  if Fn = 'get_word' then Exit(GetWord(Value, Rest));
  if Fn = 'get_phrase' then Exit(GetPhrase(Value, Rest));
  if Fn = 'get_local_part' then Exit(GetLocalPart(Value, Rest));
  if Fn = 'get_obs_local_part' then Exit(GetObsLocalPart(Value, Rest));
  if Fn = 'get_dtext' then Exit(GetDtext(Value, Rest));
  if Fn = 'get_domain_literal' then Exit(GetDomainLiteral(Value, Rest));
  if Fn = 'get_domain' then Exit(GetDomain(Value, Rest));
  if Fn = 'get_addr_spec' then Exit(GetAddrSpec(Value, Rest));
  if Fn = 'get_obs_route' then Exit(GetObsRoute(Value, Rest));
  if Fn = 'get_angle_addr' then Exit(GetAngleAddr(Value, Rest));
  if Fn = 'get_display_name' then Exit(GetDisplayName(Value, Rest));
  if Fn = 'get_name_addr' then Exit(GetNameAddr(Value, Rest));
  if Fn = 'get_mailbox' then Exit(GetMailbox(Value, Rest));
  if Fn = 'get_invalid_mailbox' then
    Exit(GetInvalidMailbox(Value, S(A, 2), Rest));
  if Fn = 'get_mailbox_list' then Exit(GetMailboxList(Value, Rest));
  if Fn = 'get_group_list' then Exit(GetGroupList(Value, Rest));
  if Fn = 'get_group' then Exit(GetGroup(Value, Rest));
  if Fn = 'get_address' then Exit(GetAddress(Value, Rest));
  if Fn = 'get_address_list' then Exit(GetAddressList(Value, Rest));
  if Fn = 'get_msg_id' then Exit(GetMsgId(Value, Rest));
  if Fn = 'get_no_fold_literal' then Exit(GetNoFoldLiteral(Value, Rest));
  if Fn = 'get_parameter' then Exit(GetParameter(Value, Rest));
  if Fn = 'get_section' then Exit(GetSection(Value, Rest));
  if Fn = 'get_token' then Exit(GetToken(Value, Rest));
  if Fn = 'get_attribute' then Exit(GetAttribute(Value, Rest));
  if Fn = 'get_value' then Exit(GetValue(Value, Rest));
  if Fn = 'get_ttext' then Exit(GetTtext(Value, Rest));
  if Fn = 'get_attrtext' then Exit(GetAttrtext(Value, Rest));
  if Fn = 'get_extended_attrtext' then
    Exit(GetExtendedAttrtext(Value, Rest));
  if Fn = 'get_invalid_parameter' then
    Exit(GetInvalidParameter(Value, Rest));
  raise Exception.Create('unknown parser function ' + Fn);
end;

function MailboxesRepr(const L: TMailboxArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + R(L[I].Str);
  end;
  Result := Result + ']';
end;

function OptIntRepr(const V: TOptInt): string;
begin
  if V.Has then
    Result := IntToStr(V.V)
  else
    Result := 'None';
end;

function MimeParamsRepr(const P: TMimeParams): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + R(P[I].Name) + ', ' + R(P[I].Value) + ')';
  end;
  Result := Result + ']';
end;

function ExcArrayRepr(const D: TExceptionArray): string;
var
  I: Integer;
  T: string;
begin
  Result := '[';
  for I := 0 to High(D) do
  begin
    if I > 0 then
      Result := Result + ', ';
    T := DefectStr(D[I]);
    Result := Result + DefectName(D[I]);
    if T <> '' then
      Result := Result + '(' + R(T) + ')';
  end;
  Result := Result + ']';
end;

function AddrTok(T: TToken; const Name: string): TTkAddressToken;
begin
  if not (T is TTkAddressToken) then
    raise EPyAttributeError.Create('''' + T.PyClassName +
      ''' object has no attribute ''' + Name + '''');
  Result := TTkAddressToken(T);
end;

function TokAttr(T: TToken; const Name: string): string;
var
  P: TMimeParams;
  Rt: TStringArray;
begin
  if Name = 'value' then
    Result := R(T.Value)
  else if Name = 'comments' then
    Result := StrList(T.Comments)
  else if Name = 'all_defects' then
    Result := ExcArrayRepr(T.AllDefects)
  else if Name = 'token_type' then
    Result := R(T.TokenType)
  else if Name = 'addresses' then
  begin
    if not (T is TTkAddressList) then
      AddrTok(nil, Name);
    Result := MailboxesRepr(TTkAddressList(T).Addresses);
  end
  else if Name = 'mailboxes' then
    Result := MailboxesRepr(AddrTok(T, Name).Mailboxes)
  else if Name = 'all_mailboxes' then
    Result := MailboxesRepr(AddrTok(T, Name).AllMailboxes)
  else if Name = 'display_name' then
    Result := RO(AddrTok(T, Name).DisplayName)
  else if Name = 'local_part' then
    Result := RO(AddrTok(T, Name).LocalPart)
  else if Name = 'domain' then
  begin
    if T is TTkDomainLiteral then
      Result := R(TTkDomainLiteral(T).Domain)
    else
      Result := RO(AddrTok(T, Name).Domain);
  end
  else if Name = 'route' then
  begin
    if AddrTok(T, Name).HasRoute then
    begin
      Rt := AddrTok(T, Name).Route;
      Result := StrList(Rt);
    end
    else
      Result := 'None';
  end
  else if Name = 'addr_spec' then
    Result := RO(AddrTok(T, Name).AddrSpec)
  else if Name = 'ip' then
  begin
    { the ValueTerminal itself }
    if TTkDomainLiteral(T).Ip.Has then
      Result := 'ValueTerminal(' + R(TTkDomainLiteral(T).Ip.S) + ')'
    else
      Result := 'None';
  end
  else if Name = 'major' then
    Result := OptIntRepr(TTkMIMEVersion(T).Major)
  else if Name = 'minor' then
    Result := OptIntRepr(TTkMIMEVersion(T).Minor)
  else if Name = 'maintype' then
    Result := R(TTkContentType(T).Maintype)
  else if Name = 'subtype' then
    Result := R(TTkContentType(T).Subtype)
  else if Name = 'content_disposition' then
    Result := RO(TTkContentDisposition(T).ContentDisposition)
  else if Name = 'cte' then
    Result := R(TTkContentTransferEncoding(T).Cte)
  else if Name = 'params' then
  begin
    if not TTkParameterizedHeaderValue(T).Params(P) then
      P := nil;
    Result := MimeParamsRepr(P);
  end
  else
    raise Exception.Create('unknown attribute ' + Name);
end;

function Step3(const Verb: string; const A: TStringArray;
  out Handled: Boolean): string;
var
  Pool: TTokenPool;
  T: TToken;
  Rest: string;
  HasRest: Boolean;
  I, First: Integer;
  Parts: TStringArray;
begin
  Handled := True;
  Result := '';
  if (Verb = 'hvp') or (Verb = 'hvpa') then
  begin
    Pool := TTokenPool.Create;
    Pool.Enter;
    try
      T := CallHvp(S(A, 0), S(A, 1), A, Rest, HasRest);
      if Verb = 'hvp' then
      begin
        Result := T.PpStr;
        if HasRest then
          Result := Result + #10'rest=' + R(Rest);
      end
      else
      begin
        First := 2;
        if S(A, 0) = 'get_invalid_mailbox' then
          First := 3;
        Parts := nil;
        for I := First to High(A) do
        begin
          SetLength(Parts, Length(Parts) + 1);
          try
            if S(A, I) = 'all_defects' then
              Parts[High(Parts)] := S(A, I) + '=' + TokAttr(T, S(A, I))
            else
              Parts[High(Parts)] := S(A, I) + '=' + TokAttr(T, S(A, I));
          except
            on E: Exception do
              Parts[High(Parts)] := S(A, I) + ': ' + ErrorText(E);
          end;
        end;
        for I := 0 to High(Parts) do
        begin
          if I > 0 then
            Result := Result + ' ';
          Result := Result + Parts[I];
        end;
      end;
    finally
      Pool.Free;
    end;
  end
  else
    Handled := False;
end;

{ ---- headerregistry }

function PyBoolStr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function OptIntR(const V: TOptInt): string;
begin
  if V.Has then
    Result := IntToStr(V.V)
  else
    Result := 'None';
end;

function MaxCountR(N: Integer): string;
begin
  if N = 0 then
    Result := 'None'
  else
    Result := IntToStr(N);
end;

function AddrTuple(const A: TAddressArray): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + A[I].Repr;
  end;
  if Length(A) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function GroupTuple(const G: TGroupArray): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(G) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + G[I].Repr;
  end;
  if Length(G) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function ParamsDict(const P: TMimeParams): string;
var
  I: Integer;
begin
  Result := '{';
  for I := 0 to High(P) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + R(P[I].Name) + ': ' + R(P[I].Value);
  end;
  Result := Result + '}';
end;

function HAttrs(H: TBaseHeader): string;
var
  Dt: TDateTimeRec;
begin
  Result := H.PyTypeName + '(' + R(H.Str) + ') defects=' +
    ExcArrayRepr(H.Defects) + ' max_count=' + MaxCountR(H.MaxCount);
  if H is TAddressHeader then
    Result := Result + ' groups=' + GroupTuple(TAddressHeader(H).Groups) +
      ' addresses=' + AddrTuple(TAddressHeader(H).Addresses);
  if H is TDateHeader then
  begin
    if TDateHeader(H).Datetime(Dt) then
      Result := Result + ' datetime=' + DtIso(Dt)
    else
      Result := Result + ' datetime=None';
  end;
  if H is TMIMEVersionHeader then
    with TMIMEVersionHeader(H) do
      Result := Result + ' version=' + RO(Version) + ' major=' +
        OptIntR(Major) + ' minor=' + OptIntR(Minor);
  if H is TContentTypeHeader then
    with TContentTypeHeader(H) do
      Result := Result + ' content_type=' + R(ContentType) + ' maintype=' +
        R(Maintype) + ' subtype=' + R(Subtype);
  if H is TContentDispositionHeader then
    Result := Result + ' content_disposition=' +
      RO(TContentDispositionHeader(H).ContentDisposition);
  if H is TParameterizedMIMEHeader then
    Result := Result + ' params=' +
      ParamsDict(TParameterizedMIMEHeader(H).Params);
  if H is TContentTransferEncodingHeader then
    Result := Result + ' cte=' + RO(H.Cte);
end;

function HAttrsV(const V: TFieldValue): string;
begin
  if V.IsNone then
    Exit('None');
  if not ((V.V <> nil) and (V.V.Obj is TBaseHeader)) then
    raise Exception.Create('not a header');
  Result := HAttrs(TBaseHeader(V.V.Obj));
end;

function EPol: TEmailPolicy;
begin
  if not (Pol is TEmailPolicy) then
    raise EPyAttributeError.Create('''Compat32'' object has no attribute ' +
      '''header_factory''');
  Result := TEmailPolicy(Pol);
end;

function NamedPolicy(const N: string): TEmailPolicy;
begin
  if N = 'default' then
    Result := policy_default
  else if N = 'strict' then
    Result := policy_strict
  else if N = 'SMTP' then
    Result := policy_SMTP
  else if N = 'HTTP' then
    Result := policy_HTTP
  else if N = 'SMTPUTF8' then
    Result := policy_SMTPUTF8
  else
    raise Exception.Create('unknown policy ' + N);
end;

{ disp;user;domain or disp;;;spec; the caller owns it }
function AddrOf(const X: string): TAddress;
var
  P: TStringArray;
begin
  P := X.Split([';']);
  while Length(P) < 3 do
  begin
    SetLength(P, Length(P) + 1);
    P[High(P)] := '';
  end;
  if Length(P) = 4 then
    Result := TAddress.Create(P[0], '', '', OS(P[3]))
  else
    Result := TAddress.Create(P[0], P[1], P[2]);
end;

{ name=a1+a2, '-' for None }
function GroupOf(const X: string): TGroup;
var
  I, K: Integer;
  Name, Rest: string;
  Parts: TStringArray;
  Addrs: array of TAddress;
begin
  K := Pos('=', X);
  if K = 0 then
  begin
    Name := X;
    Rest := '';
  end
  else
  begin
    Name := Copy(X, 1, K - 1);
    Rest := Copy(X, K + 1, MaxInt);
  end;
  Addrs := nil;
  if Rest <> '' then
    Parts := Rest.Split(['+'])
  else
    Parts := nil;
  try
    for I := 0 to High(Parts) do
      if Parts[I] <> '' then
      begin
        SetLength(Addrs, Length(Addrs) + 1);
        Addrs[High(Addrs)] := AddrOf(Parts[I]);
      end;
    Result := TGroup.Create(Opt(Name), Addrs);
  finally
    for I := 0 to High(Addrs) do
      Addrs[I].Free;
  end;
end;

function ValueOf(const Kind, V: string): TFieldValue;
var
  Items: TStringArray;
  Objs: array of TValueObject;
  I: Integer;
  P: TStringArray;
  Dt: TDateTimeRec;
begin
  if Kind = 'addr' then
    Exit(FVObj(AddrOf(V)));
  if Kind = 'group' then
    Exit(FVObj(GroupOf(V)));
  if Kind = 'list' then
  begin
    Items := V.Split([',']);
    Objs := nil;
    try
      for I := 0 to High(Items) do
      begin
        SetLength(Objs, Length(Objs) + 1);
        if (Items[I] <> '') and (Items[I][1] = '=') then
          Objs[High(Objs)] := GroupOf(Copy(Items[I], 2, MaxInt))
        else
          Objs[High(Objs)] := AddrOf(Items[I]);
      end;
      Result := FVObj(TAddressValues.Create(Objs));
    finally
      for I := 0 to High(Objs) do
        Objs[I].Free;
    end;
    Exit;
  end;
  if Kind = 'dt' then
  begin
    P := V.Split([',']);
    if P[6] = '-' then
      Dt := DateTimeCreate(StrToInt(P[0]), StrToInt(P[1]), StrToInt(P[2]),
        StrToInt(P[3]), StrToInt(P[4]), StrToInt(P[5]), 0)
    else
      Dt := DateTimeWithOffset(StrToInt(P[0]), StrToInt(P[1]),
        StrToInt(P[2]), StrToInt(P[3]), StrToInt(P[4]), StrToInt(P[5]), 0,
        StrToInt(P[6]));
    Exit(FVObj(TDatetimeValue.Create(Dt)));
  end;
  Result := FVStr(V);
end;

function Where(X, P: TMessage; const Path: string): string;
var
  I: Integer;
begin
  if X = P then
  begin
    if Path = '' then
      Exit('.');
    Exit(Path);
  end;
  Result := '';
  if X.IsMultipart then
    for I := 0 to X.PartCount - 1 do
    begin
      Result := Where(X.GetPayloadItem(I), P, Path + IntToStr(I));
      if Result <> '' then
        Exit;
    end;
end;

function PName(P: TMessage): string;
begin
  if P = nil then
    Exit('None');
  Result := P.GetContentType + '@' + Where(M, P, '');
end;

function PNames(const L: TMessageArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PName(L[I]);
  end;
  Result := Result + ']';
end;

function ContentRepr(const C: TContent): string;
begin
  case C.Kind of
    ckNone: Result := 'None';
    ckStr: Result := R(C.S);
    ckBytes: Result := RB(C.S);
    ckMessage: Result := C.Msg.PyClassName + '(' + PName(C.Msg) + ')';
  end;
end;

{ the keyword arguments k=v of setc and addc }
function ContentArgsOf(const Kind: string; const A: TStringArray;
  First: Integer): TContentArgs;
var
  I, K: Integer;
  Key, V: string;
  Pos_: TStringArray;
  Any: Boolean;
  Items, Hs: TStringArray;
begin
  Result := ContentArgs;
  Pos_ := nil;
  Any := False;
  for I := First to High(A) do
  begin
    Key := S(A, I);
    K := System.Pos('=', Key);
    V := Copy(Key, K + 1, MaxInt);
    Key := Copy(Key, 1, K - 1);
    if ((Key = 'maintype') or (Key = 'subtype')) and not Any then
    begin
      SetLength(Pos_, Length(Pos_) + 1);
      Pos_[High(Pos_)] := V;
      Continue;
    end;
    Any := True;
    if Key = 'params' then
    begin
      Result.HasParams := True;
      Items := V.Split([',']);
      for K := 0 to High(Items) do
        if Items[K] <> '' then
        begin
          SetLength(Result.Params, Length(Result.Params) + 1);
          Result.Params[High(Result.Params)].Name :=
            Copy(Items[K], 1, System.Pos(':', Items[K]) - 1);
          Result.Params[High(Result.Params)].Value :=
            PV(Copy(Items[K], System.Pos(':', Items[K]) + 1, MaxInt));
        end;
    end
    else if Key = 'headers' then
    begin
      Result.HasHeaders := True;
      Hs := V.Split(['~']);
      for K := 0 to High(Hs) do
      begin
        SetLength(Result.Headers, Length(Result.Headers) + 1);
        Result.Headers[High(Result.Headers)] := FVStr(Hs[K]);
      end;
    end
    else if Key = 'subtype' then
      Result.Subtype := Opt(V)
    else if Key = 'maintype' then
      Result.Maintype := Opt(V)
    else if Key = 'charset' then
      Result.Charset := Opt(V)
    else if Key = 'cte' then
      Result.Cte := Opt(V)
    else if Key = 'disposition' then
      Result.Disposition := Opt(V)
    else if Key = 'filename' then
      Result.Filename := Opt(V)
    else if Key = 'cid' then
      Result.Cid := Opt(V)
    else
      raise Exception.Create('unknown argument ' + Key);
  end;
  if Kind = 'bytes' then
  begin
    if Length(Pos_) > 0 then
      Result.Maintype := OS(Pos_[0]);
    if Length(Pos_) > 1 then
      Result.Subtype := OS(Pos_[1]);
  end
  else
  begin
    if Length(Pos_) > 0 then
      Result.Subtype := OS(Pos_[0]);
    if Length(Pos_) > 1 then
    begin
      if Kind = 'str' then
        Result.Charset := OS(Pos_[1])
      else
        Result.Cte := OS(Pos_[1]);
    end;
  end;
end;

function ContentObj(const Kind, V: string): TContent;
var
  P: TParser;
begin
  if Kind = 'bytes' then
    Exit(ContentBytes(V));
  if Kind = 'msg' then
  begin
    P := TParser.Create(nil, Target.Policy);
    try
      Exit(ContentMessage(P.ParseStr(V)));
    finally
      P.Free;
    end;
  end;
  Result := ContentStr(V);
end;

function MIMETarget: TMIMEPart;
begin
  if not (Target is TMIMEPart) then
    raise EPyAttributeError.Create('''Message'' object has no attribute');
  Result := TMIMEPart(Target);
end;

procedure DoAdd(const Which: string; const Obj: TContent;
  const Args: TContentArgs);
begin
  try
    if Which = 'related' then
      MIMETarget.AddRelated(Obj, Args)
    else if Which = 'alternative' then
      MIMETarget.AddAlternative(Obj, Args)
    else
      MIMETarget.AddAttachment(Obj, Args);
  except
    { set_content did not take the message }
    if (Obj.Kind = ckMessage) and (Where(M, Obj.Msg, '') = '') then
      Obj.Msg.Free;
    raise;
  end;
end;

function Step3b(const Verb: string; const A: TStringArray;
  out Handled: Boolean): string;
var
  Kw: TStringArray;
  P: TEmailPolicy;
  H: TBaseHeader;
  X: TAddress;
  G: TGroup;
  Y: TAddress;
  V: TFieldValue;
  Vs: TFieldValues;
  I: Integer;
  Prefs: TStringArray;
  C: TContent;
  Args: TContentArgs;
  T: TMessage;
  Mp: TPolicy;
  K: string;
begin
  Handled := True;
  Result := '';
  if Verb = 'c32' then
    Pol := compat32
  else if Verb = 'epol' then
  begin
    Kw := ArgsFrom(A, 1);
    if KitArg(A, 0, 'default') = 'new' then
      P := TEmailPolicy(Keep(TEmailPolicy.CreateKw(Kw)))
    else
      P := TEmailPolicy(Keep(NamedPolicy(KitArg(A, 0, 'default')).Clone(Kw)));
    Pol := P;
    Result := P.Repr;
  end
  else if Verb = 'eattrs' then
  begin
    P := EPol;
    Result := Tup([PyBoolStr(P.Utf8), R(P.RefoldSource), R(P.Linesep),
      OptIntR(P.MaxLineLength), '<class ''email.message.' +
      P.MessageFactory.PyClassName + '''>', PyBoolStr(P.RaiseOnDefect)]);
  end
  else if Verb = 'maxcount' then
    Result := MaxCountR(Pol.HeaderMaxCount(S(A, 0)))
  else if Verb = 'hdr' then
  begin
    H := EPol.HeaderFactory.Call(S(A, 0), FVStr(S(A, 1)));
    try
      Result := HAttrs(H);
    finally
      H.Free;
    end;
  end
  else if Verb = 'hfold' then
  begin
    H := EPol.HeaderFactory.Call(S(A, 0), FVStr(S(A, 1)));
    try
      Result := R(H.Fold(Pol));
    finally
      H.Free;
    end;
  end
  else if Verb = 'addr' then
  begin
    X := AddrOf(S(A, 0));
    try
      Result := X.Repr + ' str=' + R(X.Str) + ' addr_spec=' + R(X.AddrSpec);
    finally
      X.Free;
    end;
  end
  else if Verb = 'group' then
  begin
    G := GroupOf(S(A, 0));
    try
      Result := G.Repr + ' str=' + R(G.Str);
    finally
      G.Free;
    end;
  end
  else if Verb = 'addreq' then
  begin
    X := AddrOf(S(A, 0));
    Y := nil;
    try
      Y := AddrOf(S(A, 1));
      Result := PyBoolStr(X.Equals(Y));
    finally
      X.Free;
      Y.Free;
    end;
  end
  else if Verb = 'hdrv' then
  begin
    H := EPol.HeaderFactory.Call(S(A, 0), ValueOf(S(A, 1), S(A, 2)));
    try
      Result := HAttrs(H);
    finally
      H.Free;
    end;
  end
  else if Verb = 'setv' then
    Target.SetItem(S(A, 0), ValueOf(S(A, 1), S(A, 2)))
  else if Verb = 'hdrget' then
    Result := HAttrsV(Target.GetItem(S(A, 0)))
  else if Verb = 'hdrall' then
  begin
    if not Target.GetAll(S(A, 0), Vs) then
      Vs := nil;
    Result := '[';
    for I := 0 to High(Vs) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + HAttrsV(Vs[I]);
    end;
    Result := Result + ']';
  end
  else if Verb = 'hdrcopy' then
  begin
    V := Target.GetItem(S(A, 0));
    Target.SetItem(S(A, 1), V);
  end
  else if Verb = 'newe' then
  begin
    if KitArg(A, 1, '0') = '1' then
      Mp := Pol
    else
      Mp := nil;
    if KitArg(A, 0, 'EmailMessage') = 'MIMEPart' then
      SetRoot(TMIMEPart.Create(Mp))
    else
      SetRoot(TEmailMessage.Create(Mp));
  end
  else if Verb = 'estr' then
    Result := R(Target.Str)
  else if Verb = 'asstr' then
  begin
    K := KitArg(A, 1, '-');
    if K = '-' then
      I := AS_DEFAULT
    else
      I := StrToInt(K);
    Result := R(Target.AsString(KitArg(A, 0, '0') = '1', I));
  end
  else if Verb = 'isatt' then
    Result := PyBoolStr(MIMETarget.IsAttachment)
  else if Verb = 'body' then
  begin
    if Length(A) = 0 then
      Result := PName(MIMETarget.GetBody)
    else
    begin
      Prefs := ArgsFrom(A, 0);
      Result := PName(MIMETarget.GetBody(Prefs));
    end;
  end
  else if Verb = 'atts' then
    Result := PNames(MIMETarget.IterAttachments)
  else if Verb = 'iparts' then
    Result := PNames(MIMETarget.IterParts)
  else if Verb = 'getc' then
  begin
    Args := ContentArgs;
    if KitArg(A, 0, '-') <> '-' then
      Args.Errors := OS(S(A, 0));
    Result := ContentRepr(MIMETarget.GetContent(Args));
  end
  else if Verb = 'setc' then
  begin
    T := MIMETarget;
    Args := ContentArgsOf(KitArg(A, 0, 'str'), A, 2);
    C := ContentObj(KitArg(A, 0, 'str'), S(A, 1));
    try
      TMIMEPart(T).SetContent(C, Args);
    except
      if (C.Kind = ckMessage) and (Where(M, C.Msg, '') = '') then
        C.Msg.Free;
      raise;
    end;
    Result := Dump(M);
  end
  else if Verb = 'addc' then
  begin
    Args := ContentArgsOf(KitArg(A, 1, 'str'), A, 3);
    C := ContentObj(KitArg(A, 1, 'str'), S(A, 2));
    DoAdd(S(A, 0), C, Args);
    Result := Dump(M);
  end
  else if Verb = 'mkmp' then
  begin
    if S(A, 0) = 'related' then
      MIMETarget.MakeRelated(OptS(A, 1))
    else if S(A, 0) = 'alternative' then
      MIMETarget.MakeAlternative(OptS(A, 1))
    else
      MIMETarget.MakeMixed(OptS(A, 1));
    Result := Dump(M);
  end
  else if Verb = 'clear' then
  begin
    MIMETarget.Clear;
    Result := Dump(M);
  end
  else if Verb = 'clearc' then
  begin
    MIMETarget.ClearContent;
    Result := Dump(M);
  end
  else
    Handled := False;
end;

{ ---- mime }

type
  THeaderParamArray = array of THeaderParam;


procedure MimeKw(const A: TStringArray; First: Integer; out P: TPolicy;
  out Enc: TEncoder; out Params: THeaderParamArray);
var
  I, K: Integer;
  Key, V: string;
  Pv: TParamValue;
begin
  P := nil;
  Enc := nil;
  Params := nil;
  for I := First to High(A) do
  begin
    Key := S(A, I);
    K := Pos('=', Key);
    if K = 0 then
      K := Length(Key) + 1;
    V := Copy(Key, K + 1, MaxInt);
    Key := Copy(Key, 1, K - 1);
    if Key = '@pol' then
      P := Pol
    else if Key = '@enc' then
    begin
      if V = 'base64' then
        Enc := @EncodeBase64
      else if V = 'quopri' then
        Enc := @EncodeQuopri
      else if V = '7or8bit' then
        Enc := @Encode7or8bit
      else
        Enc := @EncodeNoop;
    end
    else
    begin
      SetLength(Params, Length(Params) + 1);
      Pv := PValue(V);
      if Pv.IsTuple then
        Params[High(Params)] := HPTuple(Key, Pv.Charset, Pv.Language,
          Pv.Value)
      else
        Params[High(Params)] := HP(Key, Pv.Value);
    end;
  end;
end;

function DoMime(const A: TStringArray): string;
var
  Kind: string;
  P: TPolicy;
  Enc: TEncoder;
  Params: THeaderParamArray;
  X: TMessage;
  Inner: TMessage;
  Parts: array of TMessage;
  I, N: Integer;
  Ps: TParser;
begin
  Kind := S(A, 0);
  X := nil;
  if Kind = 'base' then
  begin
    MimeKw(A, 3, P, Enc, Params);
    X := TMIMEBase.CreateBase(S(A, 1), S(A, 2), P, Params);
  end
  else if Kind = 'nonmulti' then
  begin
    MimeKw(A, 3, P, Enc, Params);
    X := TMIMENonMultipart.CreateBase(S(A, 1), S(A, 2), P, Params);
  end
  else if Kind = 'text' then
  begin
    MimeKw(A, 4, P, Enc, Params);
    X := TMIMEText.CreateText(S(A, 1), S(A, 2), OptS(A, 3), P);
  end
  else if Kind = 'image' then
  begin
    MimeKw(A, 3, P, Enc, Params);
    X := TMIMEImage.CreateImage(B(A, 1), OptS(A, 2), Enc, P, Params);
  end
  else if Kind = 'audio' then
  begin
    MimeKw(A, 3, P, Enc, Params);
    X := TMIMEAudio.CreateAudio(B(A, 1), OptS(A, 2), Enc, P, Params);
  end
  else if Kind = 'app' then
  begin
    MimeKw(A, 3, P, Enc, Params);
    X := TMIMEApplication.CreateApplication(B(A, 1), OptS(A, 2), Enc, P,
      Params);
  end
  else if Kind = 'msg' then
  begin
    MimeKw(A, 3, P, Enc, Params);
    Ps := TParser.Create(nil, Pol);
    try
      Inner := Ps.ParseStr(S(A, 1));
    finally
      Ps.Free;
    end;
    try
      X := TMIMEMessage.CreateMessage(Inner, S(A, 2), P);
    except
      Inner.Free;
      raise;
    end;
  end
  else if Kind = 'multi' then
  begin
    MimeKw(A, 4, P, Enc, Params);
    N := StrToInt(S(A, 3));
    Parts := nil;
    SetLength(Parts, N);
    for I := 0 to N - 1 do
      Parts[I] := TMIMEText.CreateText('part ' + IntToStr(I) + #10);
    X := TMIMEMultipart.CreateMultipart(S(A, 1), OptS(A, 2), Parts, P,
      Params);
  end
  else
    raise Exception.Create('unknown mime kind ' + Kind);
  SetRoot(X);
  Result := X.PyClassName + ' ' + Dump(X);
end;

function Step3c(const Verb: string; const A: TStringArray;
  out Handled: Boolean): string;
var
  X: TMessage;
begin
  Handled := True;
  Result := '';
  if Verb = 'mime' then
    Result := DoMime(A)
  else if Verb = 'mattach' then
  begin
    X := TMIMEText.CreateText(S(A, 0));
    Target.Attach(X);
    Result := Dump(M);
  end
  else if Verb = 'imgwhat' then
    Result := RO(ImageWhat(B(A, 0)))
  else if Verb = 'audwhat' then
    Result := RO(AudioWhat(B(A, 0)))
  else
    Handled := False;
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  D: TParsedDate;
  P: TEmailPair;
  Rf: TRfc2231;
  Name: string;
  Handled: Boolean;
begin
  Result := '';
  if Verb = '' then
  else if Verb = 'charset' then
    Result := DoCharset(A)
  else if (Verb = 'cheq') or (Verb = 'chenc') or (Verb = 'chlines') or
    (Verb = 'chbody') then
    Result := DoCharsetOp(Verb, A)
  else if Verb = 'b64hlen' then
    Result := IntToStr(Base64mimeHeaderLength(B(A, 0)))
  else if Verb = 'b64henc' then
    Result := R(Base64mimeHeaderEncode(B(A, 0), KitArg(A, 1, 'iso-8859-1')))
  else if Verb = 'b64body' then
    Result := R(Base64mimeBodyEncode(B(A, 0), StrToInt(KitArg(A, 1, '76')),
      KitArg(A, 2, #10)))
  else if Verb = 'b64dec' then
    Result := RB(Base64mimeDecode(S(A, 0)))
  else if Verb = 'qphlen' then
    Result := IntToStr(QuoprimimeHeaderLength(B(A, 0)))
  else if Verb = 'qpblen' then
    Result := IntToStr(QuoprimimeBodyLength(B(A, 0)))
  else if Verb = 'qpcheck' then
    Result := Tup([KitBool(QuoprimimeHeaderCheck(StrToInt(A[0]))),
      KitBool(QuoprimimeBodyCheck(StrToInt(A[0])))])
  else if Verb = 'qphenc' then
    Result := R(QuoprimimeHeaderEncode(B(A, 0), KitArg(A, 1, 'iso-8859-1')))
  else if Verb = 'qpbody' then
    Result := R(QuoprimimeBodyEncode(S(A, 0), StrToInt(KitArg(A, 1, '76')),
      KitArg(A, 2, #10)))
  else if Verb = 'qpdec' then
    Result := R(QuoprimimeDecode(S(A, 0), KitArg(A, 1, #10)))
  else if Verb = 'qphdec' then
    Result := R(QuoprimimeHeaderDecode(S(A, 0)))
  else if Verb = 'qpquote' then
  begin
    Name := QuoprimimeQuote(S(A, 0));
    Result := Tup([R(Name), R(QuoprimimeUnquote(Name))]);
  end
  else if Verb = 'qpunquote' then
    Result := R(QuoprimimeUnquote(S(A, 0)))
  else if Verb = 'maxappend' then
    Result := DoMaxAppend(A)
  else if (Verb = 'ewdecq') or (Verb = 'ewdecb') or (Verb = 'ewdec') then
    Result := DoEw(Verb, A)
  else if Verb = 'ewencq' then
    Result := Tup([R(EwEncodeQ(B(A, 0))), IntToStr(EwLenQ(B(A, 0)))])
  else if Verb = 'ewencb' then
    Result := Tup([R(EwEncodeB(B(A, 0))), IntToStr(EwLenB(B(A, 0)))])
  else if Verb = 'ewenc' then
    Result := R(EwEncode(S(A, 0), KitArg(A, 1, 'utf-8'), CsArg(A, 2),
      S(A, 3)))
  else if Verb = 'pdtz' then
  begin
    if ParseDateTz(S(A, 0), D) then
      Result := DateRepr(D)
    else
      Result := 'None';
  end
  else if Verb = 'pdraw' then
  begin
    if ParseDateTzRaw(S(A, 0), D) then
      Result := '[' + Copy(DateRepr(D), 2, Length(DateRepr(D)) - 2) + ']'
    else
      Result := 'None';
  end
  else if Verb = 'pd' then
  begin
    if ParseDate(S(A, 0), D) then
      Result := DateRepr(D, 9)
    else
      Result := 'None';
  end
  else if Verb = 'mktz' then
  begin
    if not ParseDateTz(S(A, 0), D) then
      raise EPyTypeError.Create('''NoneType'' object is not subscriptable');
    Result := IntToStr(MkTimeTz(D));
  end
  else if Verb = 'quote' then
    Result := R(Quote(S(A, 0)))
  else if Verb = 'formataddr' then
    Result := R(FormatAddr(S(A, 0), S(A, 1), KitArg(A, 2, 'utf-8')))
  else if Verb = 'getaddrs' then
    Result := DoGetAddrs(A)
  else if Verb = 'parseaddr' then
  begin
    P := ParseAddr(S(A, 0), KitArg(A, 1, '1') = '1');
    Result := Tup([R(P.RealName), R(P.Address)]);
  end
  else if Verb = 'fmtdt' then
    Result := DoFmtDt(A)
  else if Verb = 'formatdate' then
    Result := R(FormatDate(StrToFloat(A[0], DefaultFormatSettings), False,
      KitArg(A, 1, '0') = '1'))
  else if Verb = 'p2dt' then
    Result := DtIso(ParsedateToDatetime(S(A, 0)))
  else if Verb = 'unquote' then
    Result := R(Unquote(S(A, 0)))
  else if Verb = 'd2231' then
  begin
    Rf := DecodeRfc2231(S(A, 0));
    Result := Tup([RO(Rf.Charset), RO(Rf.Language), R(Rf.Value)]);
  end
  else if Verb = 'e2231' then
    Result := R(EncodeRfc2231(S(A, 0), OptS(A, 1), OptS(A, 2)))
  else if Verb = 'decparams' then
    Result := DoDecParams(A)
  else if Verb = 'collapse' then
    Result := DoCollapse(A)
  else if Verb = 'surr' then
    Result := Tup([KitBool(HasSurrogates(S(A, 0))), R(Sanitize(S(A, 0)))])
  else if Verb = 'dechdr' then
    Result := DecodedRepr(DecodeHeader(S(A, 0)))
  else if Verb = 'hnew' then
  begin
    FreeAndNil(H);
    Name := S(A, 3, '-');
    if Name = '-' then
      Name := '';
    H := THeader.Create(OptS(A, 0), CsArg(A, 1), MaxLen(A, 2), Name,
      KitArg(A, 4, ' '));
  end
  else if Verb = 'happ' then
    H.Append(S(A, 0), CsArg(A, 1), KitArg(A, 2, 'strict'))
  else if Verb = 'happb' then
    H.AppendBytes(B(A, 0), CsArg(A, 1), KitArg(A, 2, 'strict'))
  else if Verb = 'hstr' then
    Result := R(H.Str)
  else if Verb = 'henc' then
    Result := R(H.Encode(KitArg(A, 0, ';, '#9), MaxLen(A, 1),
      KitArg(A, 2, #10)))
  else if Verb = 'hdec' then
    Result := DecodedRepr(DecodeHeader(H))
  else if Verb = 'mkhdr' then
  begin
    FreeAndNil(H);
    Name := S(A, 2, '-');
    if Name = '-' then
      Name := '';
    H := MakeHeader(DecodeHeader(S(A, 0)), MaxLen(A, 1), Name);
    Result := R(H.Str);
  end
  else
  begin
    Result := Step2(Verb, A, Handled);
    if not Handled then
      Result := Step3(Verb, A, Handled);
    if not Handled then
      Result := Step3b(Verb, A, Handled);
    if not Handled then
      Result := Step3c(Verb, A, Handled);
    if not Handled then
      raise Exception.Create('unknown verb ' + Verb);
  end;
end;

{ a boundary that the generator made is =====BOUNDARY== }
function StepAll(const Verb: string; const A: TStringArray): string;
begin
  Result := ReSub('={15}\d{19}==', '=====BOUNDARY==', Step(Verb, A));
end;

{$IFDEF UNIX}
function c_setenv(Name, Value: PAnsiChar; Overwrite: LongInt): LongInt;
  cdecl; external 'c' name 'setenv';

{ the answers of CPython in a time zone that the C library reads from TZ }
procedure TestLocalZone;

  procedure CheckMkTime(Want: Int64; const Data: string);
  var
    D: TParsedDate;
  begin
    TestKit.Check(Email.ParseDateTz(Data, D), Data);
    TestKit.CheckInt(Want, Email.MkTimeTz(D), 'mktime_tz ' + Data);
  end;

  procedure CheckLocal(const Want: string; const Dt: TDateTimeRec;
    Fold: Integer);
  var
    Got: TDateTimeRec;
  begin
    Got := Email.LocalTime(Dt, Fold);
    TestKit.CheckStr(Want, DateTimeX.DateTimeIsoFormat(Got),
      'localtime ' + Want);
  end;

begin
  c_setenv('TZ', 'CET-1CEST,M3.5.0,M10.5.0/3', 1);
  TimeX.TzSet;
  TestKit.CheckStr('Thu, 01 Jan 1970 01:00:00 +0100', Email.FormatDate(0, True),
    'formatdate in winter');
  TestKit.CheckStr('Sun, 09 Sep 2001 03:46:40 +0200',
    Email.FormatDate(1000000000, True), 'formatdate in summer');
  TestKit.CheckStr('Mon, 01 Jul 2024 02:00:00 +0200',
    Email.FormatDate(1719792000.5, True), 'formatdate with a fraction');
  CheckMkTime(1719835200, 'Mon, 1 Jul 2024 12:00:00');
  CheckMkTime(1704110400, 'Mon, 1 Jan 2024 12:00:00');
  CheckMkTime(1719889321, 'Mon, 1 Jul 2024 26:61:61');
  CheckLocal('2024-07-01T12:00:00+02:00',
    DateTimeX.DateTimeCreate(2024, 7, 1, 12, 0, 0, 0), 0);
  CheckLocal('2024-01-01T12:00:00+01:00',
    DateTimeX.DateTimeCreate(2024, 1, 1, 12, 0, 0, 0), 0);
  CheckLocal('2024-10-27T02:30:00+02:00',
    DateTimeX.DateTimeCreate(2024, 10, 27, 2, 30, 0, 0), 0);
  CheckLocal('2024-10-27T02:30:00+01:00',
    DateTimeX.DateTimeCreate(2024, 10, 27, 2, 30, 0, 0), 1);
  CheckLocal('2024-07-01T14:00:00+02:00',
    DateTimeX.DateTimeWithOffset(2024, 7, 1, 12, 0, 0, 0, 0), 0);
end;
{$ENDIF}

{ what holds in every time zone }
procedure TestNow;
var
  Dt: TDateTimeRec;
  Began: Double;
  Id: string;
begin
  Began := Int(TimeX.PyTime);
  Dt := Email.ParsedateToDatetime(Email.FormatDate(True));
  TestKit.Check(DateTimeX.DateTimeTimestamp(Dt) >= Began, 'formatdate now');
  TestKit.Check(DateTimeX.DateTimeTimestamp(Dt) < Began + 60,
    'formatdate not late');
  Dt := Email.LocalTime;
  TestKit.Check(Dt.HasTz, 'localtime has a zone');
  TestKit.Check(Abs(DateTimeX.DateTimeTimestamp(Dt) - Began) < 60,
    'localtime now');
  Id := Email.MakeMsgid(ONone, OS('x'));
  TestKit.Check(Id <> Email.MakeMsgid(ONone, OS('x')), 'message ids');
end;

{ pprint() writes to the standard output, here to a file }
procedure TestPPrint;
const
  WANT: array[0..5] of string = (
    'MIMEVersion/mime-version(',
    '    ValueTerminal/digits(''1'')',
    '    ValueTerminal/version-separator(''.'')',
    '    ValueTerminal/digits(''0'')', ')',
    '  MIMEVersion/mime-version(');
var
  Pool: TTokenPool;
  Tree: TTkMIMEVersion;
  Name, Line: string;
  Saved: Text;
  I: Integer;
begin
  Name := SysUtils.GetTempFileName;
  Pool := TTokenPool.Create;
  Pool.Enter;
  try
    Tree := Email.ParseMimeVersion('1.0');
    Saved := Output;
    Assign(Output, Name);
    Rewrite(Output);
    try
      Tree.PPrint;
      Tree.PPrint('  ');
      Tree[0].PPrint('  ');
    finally
      Close(Output);
      Output := Saved;
    end;
    Assign(Saved, Name);
    Reset(Saved);
    for I := 0 to 10 do
    begin
      ReadLn(Saved, Line);
      if I <= 5 then
        TestKit.CheckStr(WANT[I], Line, 'pprint line ' + IntToStr(I))
      else if I = 10 then
        TestKit.CheckStr('ValueTerminal/digits', Line, 'pprint of a terminal');
    end;
    Close(Saved);
  finally
    Pool.Leave;
    Pool.Free;
    SysUtils.DeleteFile(Name);
  end;
end;

begin
  Policies := TObjectList.Create(True);
  Pol := compat32;
  try
    KitRun(STEPS, @StepAll, @ErrorText);
    TestNow;
    TestPPrint;
{$IFDEF UNIX}
    TestLocalZone;
{$ENDIF}
  finally
    H.Free;
    M.Free;
    Policies.Free;
  end;
  Halt(TestFinish);
end.
