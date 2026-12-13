program test_Http;

{ Console test runner for Http. Expected values from
  real CPython 3.12 http probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, StringX, Http;

var
  PassCount, FailCount: Integer;
  Stm: TStringStream;
  R: THttpResponse;
  CJ: TBaseCookie;
  Acc, Summ, Hdrs, BodyStr, TmpV: string;
  BParts: TStringArray;
  Buf3: TByteArray;
  NN, I: Integer;
  Entry: THttpStatusEntry;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

function HexOf(const B: TByteArray): string;
const
  H: string = '0123456789abcdef';
var
  J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] +
      H[(B[J] and 15) + 1];
end;

function BoolS(B: Boolean): string;
begin
  if B then Result := '1' else Result := '0';
end;

function LenOf(const RR: THttpResponse): Int64;
begin
  if RR.LengthKnown then
    Result := RR.Length
  else
    Result := -1;
end;

function GhOf(const RR: THttpResponse): string;
begin
  Result := RR.GetHeaderDefault('x-a', 'None');
end;

function ErrSummary(E: Exception): string;
begin
  if E is EHTTPIncompleteRead then
    Result := 'ERR IncompleteRead partial=' +
      HexOf(EHTTPIncompleteRead(E).Partial) +
      ' expected=' + IntToStr(EHTTPIncompleteRead(E).Expected) +
      ' repr=' + EHTTPIncompleteRead(E).ReprStr
  else if E is EHTTPRemoteDisconnected then
    Result := 'ERR RemoteDisconnected line=' +
      PythonReprStr(EHTTPRemoteDisconnected(E).Line) +
      ' msg=' + PythonReprStr(E.Message)
  else if E is EHTTPBadStatusLine then
    Result := 'ERR BadStatusLine line=' +
      PythonReprStr(EHTTPBadStatusLine(E).Line) +
      ' msg=' + PythonReprStr(E.Message)
  else if E is EHTTPLineTooLong then
    Result := 'ERR LineTooLong ' + E.Message
  else if E is EHTTPUnknownProtocol then
    Result := 'ERR UnknownProtocol ' + E.Message +
      ' ver=' + EHTTPUnknownProtocol(E).Version
  else if E is EHTTPException then
    Result := 'ERR HTTPException ' + E.Message
  else
    Result := 'ERR Other ' + E.ClassName + ' ' + E.Message;
end;

procedure AppendStep(const S: string);
begin
  SetLength(BParts, System.Length(BParts) + 1);
  BParts[High(BParts)] := S;
end;

function RunResp(const Raw: string; const Method: string;
  const StepsSpec: string): string;
var
  Toks: TStringArray;
  Cur: string;
  TI, J: Integer;
  Amt: Int64;
begin
  Stm := TStringStream.Create(Raw);
  R := THttpResponse.Create(Stm, 0, Method, 'http://x/', True);
  try
    R.BeginResponse;
    Summ := 'OK ver=' + IntToStr(R.Version) + ' st=' +
      IntToStr(R.Status) + ' rsn=' + R.Reason + ' len=' +
      IntToStr(LenOf(R)) + ' known=' + BoolS(R.LengthKnown) +
      ' chk=' + BoolS(R.Chunked) + ' wc=' + BoolS(R.WillClose);
    Hdrs := '';
    for I := 0 to High(R.GetHeaders) do
    begin
      if I > 0 then
        Hdrs := Hdrs + '||';
      Hdrs := Hdrs + R.GetHeaders[I].Name + ': ' +
        R.GetHeaders[I].Value;
    end;
    Summ := Summ + ' hdrs=[' + Hdrs + '] gh=' + GhOf(R) +
      ' ghd=' + R.GetHeaderDefault('x-missing', 'DEF') +
      ' body=';
    BParts := nil;
    Toks := nil;
    Cur := '';
    for J := 1 to System.Length(StepsSpec) + 1 do
    begin
      if (J > System.Length(StepsSpec)) or
        (StepsSpec[J] = ',') then
      begin
        SetLength(Toks, System.Length(Toks) + 1);
        Toks[High(Toks)] := Cur;
        Cur := '';
      end
      else
        Cur := Cur + StepsSpec[J];
    end;
    for TI := 0 to High(Toks) do
    begin
      if Toks[TI] = 'all' then
        AppendStep(HexOf(R.ReadAll))
      else if Toks[TI] = 'line' then
        AppendStep(HexOf(R.ReadLine(-1)))
      else if Toks[TI] = 'r1' then
        AppendStep(HexOf(R.Read1(-1)))
      else if Toks[TI] = 'into3' then
      begin
        Acc := '';
        while True do
        begin
          SetLength(Buf3, 3);
          NN := R.ReadInto(Buf3);
          if Acc <> '' then
            Acc := Acc + '/';
          Acc := Acc + IntToStr(NN) + ':' +
            HexOf(Copy(Buf3, 0, NN));
          if NN = 0 then
            Break;
        end;
        AppendStep(Acc);
      end
      else
      begin
        Amt := StrToInt64(Toks[TI]);
        AppendStep(HexOf(R.ReadAmt(Amt)));
      end;
    end;
    BodyStr := '';
    for I := 0 to High(BParts) do
    begin
      if I > 0 then
        BodyStr := BodyStr + '/';
      BodyStr := BodyStr + BParts[I];
    end;
    Summ := Summ + BodyStr + ' closed=' + BoolS(R.IsClosed);
    Result := Summ;
  except
    on E: Exception do
      Result := ErrSummary(E);
  end;
  R.Free;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(HttpStatusCount = 62, 'status count');
  CheckStr('OK', HttpStatusPhrase(200), 'status 200 phrase');
  CheckStr('Not Found', HttpStatusPhrase(404), 'status 404 phrase');
  CheckStr('I''m a Teapot', HttpStatusPhrase(418), 'status 418 phrase');
  CheckStr('', HttpStatusPhrase(999), 'status 999 phrase');
  CheckStr('IM_A_TEAPOT', HttpStatusName(418), 'status 418 name');
  CheckStr('Nothing matches the given URI',
    HttpStatusDescription(404), 'status 404 desc');
  Check(HttpStatusByName('OK', Entry) and (Entry.Code = 200),
    'status by name OK');
  Check(not HttpStatusByName('NOPE', Entry), 'status by name missing');
  Check(HttpStatusIsInformational(103), 'status 1xx');
  Check(HttpStatusIsSuccess(204), 'status 2xx');
  Check(HttpStatusIsRedirection(301), 'status 3xx');
  Check(HttpStatusIsClientError(451), 'status 4xx');
  Check(HttpStatusIsServerError(511), 'status 5xx');
  Check(not HttpStatusIsSuccess(301), 'status not 2xx');
  CheckStr('Retrieve the target.', HttpMethodDescription('GET'),
    'method GET desc');
  Check(HttpMethodKnown('PATCH'), 'method PATCH known');
  Check(not HttpMethodKnown('FETCH'), 'method FETCH unknown');
  Check(HttpMethodCount = 9, 'method count');

  CheckStr('OK ver=11 st=200 rsn=OK len=5 known=1 chk=0 wc=0 hdrs=[Content-Length: 5] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'helloEXTRA', '', 'all'), 'resp case 1');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '5' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 2');
  CheckStr('OK ver=10 st=404 rsn=Not Found len=-1 known=0 chk=0 wc=1 hdrs=[] gh=None ghd=DEF body=626f647921 closed=1', RunResp('HTTP/1.0 404 Not Found' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'body!', '', 'all'), 'resp case 3');
  CheckStr('OK ver=11 st=204 rsn=No Content len=0 known=1 chk=0 wc=0 hdrs=[Content-Length: 9] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 204 No Content' + Chr(13) + '' + Chr(10) + 'Content-Length: 9' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '123456789', '', 'all'), 'resp case 4');
  CheckStr('ERR IncompleteRead partial=6162 expected=1 repr=IncompleteRead(2 bytes read, 1 more expected)', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 3' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'ab', '', 'all'), 'resp case 5');
  CheckStr('OK ver=11 st=200 rsn=OK len=0 known=1 chk=0 wc=0 hdrs=[Content-Length: 5] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', 'HEAD', 'all'), 'resp case 6');
  CheckStr('ERR RemoteDisconnected line="''''" msg=''Remote end closed connection without response''', RunResp('', '', 'all'), 'resp case 7');
  CheckStr('ERR BadStatusLine line=''GARBAGE' + Chr(92) + 'r' + Chr(92) + 'n'' msg=''GARBAGE' + Chr(92) + 'r' + Chr(92) + 'n''', RunResp('GARBAGE' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 8');
  CheckStr('ERR UnknownProtocol HTTP/2.0 ver=HTTP/2.0', RunResp('HTTP/2.0 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 9');
  CheckStr('OK ver=11 st=200 rsn=OK len=2 known=1 chk=0 wc=0 hdrs=[Content-Length: 2] gh=None ghd=DEF body=6869 closed=1', RunResp('HTTP/1.1 100 Continue' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 2' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hi', '', 'all'), 'resp case 10');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=68656c6c6f627965 closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '5;ext=1' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '3' + Chr(13) + '' + Chr(10) + 'bye' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + 'X-Trailer: v' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 11');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=0 wc=1 hdrs=[] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'BadHeaderLine' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', 'all'), 'resp case 12');
  CheckStr('OK ver=11 st=200 rsn=OK len=0 known=1 chk=0 wc=0 hdrs=[X-A: 1||X-A: 2||Content-Length: 0] gh=1, 2 ghd=DEF body= closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'X-A: 1' + Chr(13) + '' + Chr(10) + 'X-A: 2' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 13');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=0 wc=1 hdrs=[Content-Length: abc] gh=None ghd=DEF body=68656c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: abc' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', 'all'), 'resp case 14');
  CheckStr('ERR IncompleteRead partial= expected=-1 repr=IncompleteRead(0 bytes read)', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '5' + Chr(13) + '' + Chr(10) + 'hel', '', 'all'), 'resp case 15');
  CheckStr('ERR IncompleteRead partial= expected=-1 repr=IncompleteRead(0 bytes read)', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'ZZ' + Chr(13) + '' + Chr(10) + 'hello' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 16');
  CheckStr('OK ver=11 st=200 rsn=OK len=0 known=1 chk=0 wc=0 hdrs=[X-Fold: one' + Chr(13) + '' + Chr(10) + '' + Chr(9) + 'two||Content-Length: 0] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'X-Fold: one' + Chr(13) + '' + Chr(10) + '' + Chr(9) + 'two' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 17');
  CheckStr('OK ver=11 st=200 rsn=OK len=10 known=1 chk=0 wc=0 hdrs=[Content-Length: 10] gh=None ghd=DEF body=303132/33343536/373839/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 10' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '0123456789', '', '3,4,all,1'), 'resp case 18');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=6162/6364/65/66/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '3' + Chr(13) + '' + Chr(10) + 'abc' + Chr(13) + '' + Chr(10) + '3' + Chr(13) + '' + Chr(10) + 'def' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', '2,2,1,1,all'), 'resp case 19');
  CheckStr('OK ver=11 st=200 rsn=OK len=-1 known=0 chk=1 wc=0 hdrs=[Transfer-Encoding: chunked] gh=None ghd=DEF body=3:616263/3:646566/1:67/0: closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Transfer-Encoding: chunked' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '7' + Chr(13) + '' + Chr(10) + 'abcdefg' + Chr(13) + '' + Chr(10) + '0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'into3'), 'resp case 20');
  CheckStr('OK ver=11 st=200 rsn=OK len=12 known=1 chk=0 wc=0 hdrs=[Content-Length: 12] gh=None ghd=DEF body=6c696e65310a/6c696e65320a/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 12' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'line1' + Chr(10) + 'line2' + Chr(10) + 'rest', '', 'line,line,all'), 'resp case 21');
  CheckStr('OK ver=11 st=200 rsn=OK len=5 known=1 chk=0 wc=0 hdrs=[Content-Length: 5] gh=None ghd=DEF body=68656c6c6f/ closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', 'r1,r1'), 'resp case 22');
  CheckStr('OK ver=11 st=200 rsn=OK len=5 known=1 chk=0 wc=0 hdrs=[Content-Length: 5||X-A: z] gh=z ghd=DEF body=/6865/6c6c6f closed=1', RunResp('HTTP/1.1 200 OK' + Chr(13) + '' + Chr(10) + 'Content-Length: 5' + Chr(13) + '' + Chr(10) + 'X-A: z' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'hello', '', '0,2,all'), 'resp case 23');
  CheckStr('OK ver=11 st=301 rsn=Moved len=0 known=1 chk=0 wc=0 hdrs=[Location: /x||Content-Length: 0] gh=None ghd=DEF body= closed=1', RunResp('HTTP/1.1 301 Moved' + Chr(13) + '' + Chr(10) + 'Location: /x' + Chr(13) + '' + Chr(10) + 'Content-Length: 0' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + '', '', 'all'), 'resp case 24');
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('fig', 'newton');
    CJ.SetItem('sugar', 'wafer');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: fig=newton' + Chr(13) + '' + Chr(10) + 'Set-Cookie: sugar=wafer', Acc, 'cookie case 1');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: fig=newton' + Chr(13) + '' + Chr(10) + 'Set-Cookie: sugar=wafer', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 1 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: fig=newton' + Chr(13) + '' + Chr(10) + 'Set-Cookie: sugar=wafer', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 1 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('twix', 'none for you');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.GetMorsel('twix').Value + Chr(2) + CJ.GetMorsel('twix').CodedValue;
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('none for you' + Chr(2) + '"none for you"' + Chr(1) + 'Set-Cookie: twix="none for you"', Acc, 'cookie case 2');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('none for you' + Chr(2) + '"none for you"' + Chr(1) + 'Set-Cookie: twix="none for you"', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 2 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('none for you' + Chr(2) + '"none for you"' + Chr(1) + 'Set-Cookie: twix="none for you"', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 2 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('chips=ahoy; vienna=finger');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: chips=ahoy' + Chr(13) + '' + Chr(10) + 'Set-Cookie: vienna=finger', Acc, 'cookie case 3');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: chips=ahoy' + Chr(13) + '' + Chr(10) + 'Set-Cookie: vienna=finger', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 3 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: chips=ahoy' + Chr(13) + '' + Chr(10) + 'Set-Cookie: vienna=finger', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 3 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('keebler="E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;";');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.GetMorsel('keebler').Value + Chr(2) + CJ.GetMorsel('keebler').CodedValue;
    CheckStr('Set-Cookie: keebler="E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;"' + Chr(1) + 'E=everybody; L="Loves"; fudge=;' + Chr(2) + '"E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;"', Acc, 'cookie case 4');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: keebler="E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;"' + Chr(1) + 'E=everybody; L="Loves"; fudge=;' + Chr(2) + '"E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;"', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 4 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: keebler="E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;"' + Chr(1) + 'E=everybody; L="Loves"; fudge=;' + Chr(2) + '"E=everybody; L=' + Chr(92) + '"Loves' + Chr(92) + '"; fudge=;"', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 4 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('oreo=doublestuff; Path=/');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: oreo=doublestuff; Path=/', Acc, 'cookie case 5');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: oreo=doublestuff; Path=/', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 5 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: oreo=doublestuff; Path=/', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 5 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('a=1; expires=Wed, 21 Oct 2015 07:28:00 GMT; b=2');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: a=1; expires=Wed, 21 Oct 2015 07:28:00 GMT' + Chr(13) + '' + Chr(10) + 'Set-Cookie: b=2', Acc, 'cookie case 6');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=1; expires=Wed, 21 Oct 2015 07:28:00 GMT' + Chr(13) + '' + Chr(10) + 'Set-Cookie: b=2', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 6 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=1; expires=Wed, 21 Oct 2015 07:28:00 GMT' + Chr(13) + '' + Chr(10) + 'Set-Cookie: b=2', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 6 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TBaseCookie.Create;
    Acc := '';
    CJ.SetItem('a', 'none for you');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: a=none for you', Acc, 'cookie case 7');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=none for you', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 7 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=none for you', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 7 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('rocky', 'road');
    CJ.GetMorsel('rocky').SetAttr('path', '/cookie');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.OutputEx(nil, False, 'Cookie:', #13#10);
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.OutputEx([], True, 'Set-Cookie:', #13#10);
    CheckStr('Cookie: rocky=road; Path=/cookie' + Chr(1) + 'Set-Cookie: rocky=road', Acc, 'cookie case 8');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Cookie: rocky=road; Path=/cookie' + Chr(1) + 'Set-Cookie: rocky=road', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 8 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Cookie: rocky=road; Path=/cookie' + Chr(1) + 'Set-Cookie: rocky=road', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 8 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('a', '1');
    CJ.GetMorsel('a').SetAttrInt('max-age', 3600);
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: a=1; Max-Age=3600', Acc, 'cookie case 9');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=1; Max-Age=3600', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 9 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=1; Max-Age=3600', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 9 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('a=1; secure');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: a=1; Secure', Acc, 'cookie case 10');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=1; Secure', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 10 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=1; Secure', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 10 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('a=1; HttpOnly; Domain=example.com');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: a=1; Domain=example.com; HttpOnly', Acc, 'cookie case 11');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=1; Domain=example.com; HttpOnly', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 11 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=1; Domain=example.com; HttpOnly', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 11 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('$Version=1; a=2');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('Set-Cookie: a=2', Acc, 'cookie case 12');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=2', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 12 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=2', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 12 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('path=/; a=2');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('', Acc, 'cookie case 13');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 13 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 13 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.Load('a=1; a=2');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.GetMorsel('a').Value + Chr(2) + CJ.GetMorsel('a').CodedValue;
    CheckStr('Set-Cookie: a=2' + Chr(1) + '2' + Chr(2) + '2', Acc, 'cookie case 14');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=2' + Chr(1) + '2' + Chr(2) + '2', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 14 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=2' + Chr(1) + '2' + Chr(2) + '2', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 14 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('a', '1');
    CJ.GetMorsel('a').SetAttr('comment', 'hi there');
    CJ.GetMorsel('a').SetAttr('samesite', 'Lax');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.GetMorsel('a').Output;
    CheckStr('Set-Cookie: a=1; Comment="hi there"; SameSite=Lax' + Chr(1) + 'Set-Cookie: a=1; Comment="hi there"; SameSite=Lax', Acc, 'cookie case 15');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('Set-Cookie: a=1; Comment="hi there"; SameSite=Lax' + Chr(1) + 'Set-Cookie: a=1; Comment="hi there"; SameSite=Lax', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 15 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('Set-Cookie: a=1; Comment="hi there"; SameSite=Lax' + Chr(1) + 'Set-Cookie: a=1; Comment="hi there"; SameSite=Lax', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 15 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('a', '1');
    CJ.GetMorsel('a').SetAttr('bogus', 'x');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('' + Chr(1) + 'ERR:Invalid attribute ''bogus''', Acc, 'cookie case 16');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('' + Chr(1) + 'ERR:Invalid attribute ''bogus''', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 16 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('' + Chr(1) + 'ERR:Invalid attribute ''bogus''', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 16 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('bad key', 'v');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('' + Chr(1) + 'ERR:Illegal key ''bad key''', Acc, 'cookie case 17');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('' + Chr(1) + 'ERR:Illegal key ''bad key''', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 17 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('' + Chr(1) + 'ERR:Illegal key ''bad key''', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 17 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CookieQuote('a;b');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CookieQuote('caf' + Chr(195) + '' + Chr(169) + '');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CookieQuote('');
    CheckStr('"a' + Chr(92) + '073b"' + Chr(1) + '"caf' + Chr(92) + '351"' + Chr(1) + '""', Acc, 'cookie case 18');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('"a' + Chr(92) + '073b"' + Chr(1) + '"caf' + Chr(92) + '351"' + Chr(1) + '""', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 18 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('"a' + Chr(92) + '073b"' + Chr(1) + '"caf' + Chr(92) + '351"' + Chr(1) + '""', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 18 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CookieUnquote('"a' + Chr(92) + '012b"');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CookieUnquote('"' + Chr(92) + '303' + Chr(92) + '251"');
    CheckStr('a' + Chr(10) + 'b' + Chr(1) + '' + Chr(195) + '' + Chr(131) + '' + Chr(194) + '' + Chr(169) + '', Acc, 'cookie case 19');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('a' + Chr(10) + 'b' + Chr(1) + '' + Chr(195) + '' + Chr(131) + '' + Chr(194) + '' + Chr(169) + '', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 19 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('a' + Chr(10) + 'b' + Chr(1) + '' + Chr(195) + '' + Chr(131) + '' + Chr(194) + '' + Chr(169) + '', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 19 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TSimpleCookie.Create;
    Acc := '';
    CJ.SetItem('a', '1');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.JsOutput;
    CheckStr('' + Chr(10) + '        <script type="text/javascript">' + Chr(10) + '        <!-- begin hiding' + Chr(10) + '        document.cookie = "a=1";' + Chr(10) + '        // end hiding -->' + Chr(10) + '        </script>' + Chr(10) + '        ', Acc, 'cookie case 20');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('' + Chr(10) + '        <script type="text/javascript">' + Chr(10) + '        <!-- begin hiding' + Chr(10) + '        document.cookie = "a=1";' + Chr(10) + '        // end hiding -->' + Chr(10) + '        </script>' + Chr(10) + '        ', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 20 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('' + Chr(10) + '        <script type="text/javascript">' + Chr(10) + '        <!-- begin hiding' + Chr(10) + '        document.cookie = "a=1";' + Chr(10) + '        // end hiding -->' + Chr(10) + '        </script>' + Chr(10) + '        ', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 20 other');
      CJ.Free;
    end;
  end;
  try
    CJ := TBaseCookie.Create;
    Acc := '';
    CJ.Load('a="x y"');
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.GetMorsel('a').Value + Chr(2) + CJ.GetMorsel('a').CodedValue;
    if Acc <> '' then Acc := Acc + Chr(1); Acc := Acc + CJ.Output;
    CheckStr('"x y"' + Chr(2) + '"x y"' + Chr(1) + 'Set-Cookie: a="x y"', Acc, 'cookie case 21');
    CJ.Free;
  except
    on E: ECookieError do
    begin
      CheckStr('"x y"' + Chr(2) + '"x y"' + Chr(1) + 'Set-Cookie: a="x y"', Acc + Chr(1) + 'ERR:' + E.Message, 'cookie case 21 err');
      CJ.Free;
    end;
    on E: Exception do
    begin
      CheckStr('"x y"' + Chr(2) + '"x y"' + Chr(1) + 'Set-Cookie: a="x y"', Acc + Chr(1) + 'ERROther ' + E.ClassName + ' ' + E.Message, 'cookie case 21 other');
      CJ.Free;
    end;
  end;

  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then Halt(1);
end.
