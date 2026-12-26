program test_Http;

{ Console test runner for Http. Expected values from
  real CPython 3.12 http probed 2026-12-13. The cases of HTTPResponse
  over a stream are in test_HttpClient.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, StringX, Http;

var
  PassCount, FailCount: Integer;
  CJ: TBaseCookie;
  Acc: string;
  I: Integer;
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

  { only characters up to U+00FF get a number }
  CheckStr('"'#$E2#$82#$AC'"', Http.CookieQuote(#$E2#$82#$AC), 'quote euro');
  CheckStr('"'#$C4#$A1'"', Http.CookieQuote(#$C4#$A1), 'quote g with dot');
  CheckStr('"x'#$E2#$82#$AC'y"', Http.CookieQuote('x'#$E2#$82#$AC'y'),
    'quote euro inside');
  CheckStr('"\351"', Http.CookieQuote(#$C3#$A9), 'quote e acute');
  { days, hours, minutes and seconds always have two digits }
  for I := 0 to 60 do
  begin
    Acc := Http.CookieGetDate(I * 90061);
    Check((Length(Acc) = 29) and (Acc[6] in ['0'..'3']) and
      (Acc[18] in ['0'..'2']) and (Acc[21] in ['0'..'5']) and
      (Acc[24] in ['0'..'5']), 'date with two digits: ' + Acc);
  end;

  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then Halt(1);
end.
