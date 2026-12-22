program test_Email;

{ Console test runner for Email. The steps and their answers are those of
  real CPython 3.12.13 (src/email_goldens.py). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, contnrs, PyTypes, PyErrors, PyIO, StringX, TestKit,
  ServerKit, Codecs, Binascii, DateTimeX, EmailAddr, Email;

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

function Step(const Verb: string; const A: TStringArray): string;
var
  D: TParsedDate;
  P: TEmailPair;
  Rf: TRfc2231;
  Name: string;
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
    raise Exception.Create('unknown verb ' + Verb);
end;

begin
  try
    KitRun(STEPS, @Step, @ErrorText);
  finally
    H.Free;
  end;
  Halt(TestFinish);
end.
