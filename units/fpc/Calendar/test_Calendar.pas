program test_Calendar;

{ Console test runner for Calendar. Goldens from real CPython 3.12
  calendar on 2026-12-10 (formatmonth/formatyear compared
  byte-for-byte); since 2026-12-16 also the goldens of
  calendar_goldens.inc, recorded from CPython 3.12.13 by
  src/calendar_goldens.py, and the pr* output test. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Calendar;

var
  PassCount, FailCount: Integer;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

procedure CheckInt(const Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected %d, got %d)',
    [Expected, Actual]));
end;

{ ---- CPython goldens (src/calendar_goldens.py) --------------------- }

{$I calendar_goldens.inc}

{ json.dumps for the values this harness produces: each byte of S is
  one code point (ASCII text, or Latin-1 bytes for a 'b:' result). }
function JStr(const S: string): string;
var
  I: Integer;
  Ch: Char;
begin
  Result := '"';
  for I := 1 to Length(S) do
  begin
    Ch := S[I];
    case Ch of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #9: Result := Result + '\t';
      #8: Result := Result + '\b';
      #12: Result := Result + '\f';
    else
      if (Ord(Ch) < 32) or (Ord(Ch) > 126) and (Ord(Ch) <> 127) then
        Result := Result + '\u' + LowerCase(IntToHex(Ord(Ch), 4))
      else
        Result := Result + Ch;
    end;
  end;
  Result := Result + '"';
end;

function JBool(B: Boolean): string;
begin
  if B then
    Result := 'true'
  else
    Result := 'false';
end;

function JInts(const A: array of Integer): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + IntToStr(A[I]);
  end;
  Result := Result + ']';
end;

function JStrs(const A: array of string): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + JStr(A[I]);
  end;
  Result := Result + ']';
end;

function JJoin(const A: array of string): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + A[I];
  end;
  Result := Result + ']';
end;

function JDay2(const A: array of TMonthDay2): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  SetLength(Parts, Length(A));
  for I := 0 to High(A) do
    Parts[I] := JInts([A[I].Day, A[I].Weekday]);
  Result := JJoin(Parts);
end;

function JIntMatrix(const M: TIntMatrix): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  SetLength(Parts, Length(M));
  for I := 0 to High(M) do
    Parts[I] := JInts(M[I]);
  Result := JJoin(Parts);
end;

function JDay2Matrix(const M: TDay2Matrix): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  SetLength(Parts, Length(M));
  for I := 0 to High(M) do
    Parts[I] := JDay2(M[I]);
  Result := JJoin(Parts);
end;

function JDateMatrix(const M: TDateMatrix): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  SetLength(Parts, Length(M));
  for I := 0 to High(M) do
    Parts[I] := JStrs(M[I]);
  Result := JJoin(Parts);
end;

function FieldStr(const F: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to (Length(F) - 1) div 2 do
    Result := Result + Chr(StrToInt('$' + Copy(F, 2 * I, 2)));
end;

function RunCalCase(const CaseStr: string): string;
var
  F, Cols: TStringArray;
  Op, Meth: string;
  Cal: TCalendar;
  I, K: Integer;
  Parts: TStringArray;
  MR: TMonthRange;
  D3: TMonthDate3Array;
  D4: TMonthDate4Array;
  YR: TYearRows;
  YD: TYearDayRows;
  YT: TYearDateRows;

  function N(Idx: Integer): Integer;
  begin
    Result := StrToInt(F[Idx]);
  end;

begin
  F := CaseStr.Split(['|']);
  Op := F[0];
  Cal := nil;
  try
    try
      if Op = 'isleap' then
        Exit(JBool(IsLeap(N(1))))
      else if Op = 'leapdays' then
        Exit(IntToStr(LeapDays(N(1), N(2))))
      else if Op = 'weekday' then
        Exit(IntToStr(CalendarWeekday(N(1), N(2), N(3))))
      else if Op = 'monthrange' then
      begin
        MR := MonthRange(N(1), N(2));
        Exit(JInts([MR.FirstWeekday, MR.NumDays]));
      end
      else if Op = 'timegm' then
        Exit(IntToStr(TimeGm(N(1), N(2), N(3), N(4), N(5), N(6))))
      else if Op = 'name' then
      begin
        if F[1] = 'day_name' then Exit(JStr(DayName(N(2))))
        else if F[1] = 'day_abbr' then Exit(JStr(DayAbbr(N(2))))
        else if F[1] = 'month_name' then Exit(JStr(MonthName(N(2))))
        else Exit(JStr(MonthAbbr(N(2))));
      end
      else if Op = 'formatstring' then
      begin
        Cols := nil;
        if F[1] <> '-' then
        begin
          Cols := F[1].Split([',']);
          for I := 0 to High(Cols) do
            Cols[I] := FieldStr(Cols[I]);
        end;
        Exit(JStr(FormatString(Cols, N(2), N(3))));
      end
      else if Op = 'mod' then
      begin
        Meth := F[2];
        try
          SetFirstWeekday(N(1));
          if Meth = 'firstweekday' then
            Exit(IntToStr(FirstWeekday))
          else if Meth = 'weekheader' then
            Exit(JStr(WeekHeader(N(3))))
          else if Meth = 'monthcalendar' then
            Exit(JIntMatrix(MonthCalendar(N(3), N(4))))
          else if Meth = 'week' then
          begin
            Cal := TCalendar.Create(FirstWeekday);
            Exit(JStr(Week(Cal.MonthDays2Calendar(N(3), N(4))[N(5)], N(6))));
          end
          else if Meth = 'month' then
            Exit(JStr(FormatMonth(N(3), N(4), N(5), N(6))))
          else if Meth = 'calendar' then
            Exit(JStr(FormatYear(N(3), N(4), N(5), N(6), N(7))));
          raise Exception.Create('bad mod op ' + Meth);
        finally
          SetFirstWeekday(0);
        end;
      end;

      Meth := F[2];
      if Op = 'cal' then
        Cal := TCalendar.Create(N(1))
      else if Op = 'text' then
        Cal := TTextCalendar.Create(N(1))
      else if (Op = 'html') or (Op = 'htmlcss') then
      begin
        Cal := THTMLCalendar.Create(N(1));
        if Op = 'htmlcss' then
          with THTMLCalendar(Cal) do
          begin
            for I := 0 to 6 do
            begin
              CssClasses[I] := 'd' + IntToStr(I);
              CssClassesWeekdayHead[I] := 'h' + IntToStr(I);
            end;
            CssClassNoday := 'empty';
            CssClassMonthHead := 'mh';
            CssClassMonth := 'mo';
            CssClassYearHead := 'yh';
            CssClassYear := 'yr';
          end;
      end
      else
        raise Exception.Create('bad op ' + Op);

      if Meth = 'firstweekday' then
        Exit(IntToStr(Cal.FirstWeekday))
      else if Meth = 'iterweekdays' then
        Exit(JInts(Cal.IterWeekdays))
      else if Meth = 'itermonthdates' then
        Exit(JStrs(Cal.IterMonthDates(N(3), N(4))))
      else if Meth = 'itermonthdays' then
        Exit(JInts(Cal.IterMonthDays(N(3), N(4))))
      else if Meth = 'itermonthdays2' then
        Exit(JDay2(Cal.IterMonthDays2(N(3), N(4))))
      else if Meth = 'itermonthdays3' then
      begin
        D3 := Cal.IterMonthDays3(N(3), N(4));
        Parts := nil;
        SetLength(Parts, Length(D3));
        for I := 0 to High(D3) do
          Parts[I] := JInts([D3[I].Year, D3[I].Month, D3[I].Day]);
        Exit(JJoin(Parts));
      end
      else if Meth = 'itermonthdays4' then
      begin
        D4 := Cal.IterMonthDays4(N(3), N(4));
        Parts := nil;
        SetLength(Parts, Length(D4));
        for I := 0 to High(D4) do
          Parts[I] := JInts([D4[I].Year, D4[I].Month, D4[I].Day,
            D4[I].Weekday]);
        Exit(JJoin(Parts));
      end
      else if Meth = 'monthdatescalendar' then
        Exit(JDateMatrix(Cal.MonthDatesCalendar(N(3), N(4))))
      else if Meth = 'monthdays2calendar' then
        Exit(JDay2Matrix(Cal.MonthDays2Calendar(N(3), N(4))))
      else if Meth = 'monthdayscalendar' then
        Exit(JIntMatrix(Cal.MonthDaysCalendar(N(3), N(4))))
      else if Meth = 'yeardatescalendar' then
      begin
        YT := Cal.YearDatesCalendar(N(3), N(4));
        Parts := nil;
        SetLength(Parts, Length(YT));
        for I := 0 to High(YT) do
        begin
          Cols := nil;
          for K := 0 to High(YT[I]) do
            Cols := Concat(Cols, [JDateMatrix(YT[I][K])]);
          Parts[I] := JJoin(Cols);
        end;
        Exit(JJoin(Parts));
      end
      else if Meth = 'yeardays2calendar' then
      begin
        YR := Cal.YearDays2Calendar(N(3), N(4));
        Parts := nil;
        SetLength(Parts, Length(YR));
        for I := 0 to High(YR) do
        begin
          Cols := nil;
          for K := 0 to High(YR[I]) do
            Cols := Concat(Cols, [JDay2Matrix(YR[I][K])]);
          Parts[I] := JJoin(Cols);
        end;
        Exit(JJoin(Parts));
      end
      else if Meth = 'yeardayscalendar' then
      begin
        YD := Cal.YearDaysCalendar(N(3), N(4));
        Parts := nil;
        SetLength(Parts, Length(YD));
        for I := 0 to High(YD) do
        begin
          Cols := nil;
          for K := 0 to High(YD[I]) do
            Cols := Concat(Cols, [JIntMatrix(YD[I][K])]);
          Parts[I] := JJoin(Cols);
        end;
        Exit(JJoin(Parts));
      end;

      if Cal is TTextCalendar then
        with TTextCalendar(Cal) do
        begin
          if Meth = 'formatday' then
            Exit(JStr(FormatDay(N(3), N(4), N(5))))
          else if Meth = 'formatweekday' then
            Exit(JStr(FormatWeekday(N(3), N(4))))
          else if Meth = 'formatweekheader' then
            Exit(JStr(FormatWeekHeader(N(3))))
          else if Meth = 'formatmonthname' then
            Exit(JStr(FormatMonthName(N(3), N(4), N(5), N(6) <> 0)))
          else if Meth = 'formatweek' then
            Exit(JStr(FormatWeek(MonthDays2Calendar(N(3), N(4))[N(5)], N(6))))
          else if Meth = 'formatmonth' then
            Exit(JStr(FormatMonth(N(3), N(4), N(5), N(6))))
          else if Meth = 'formatyear' then
            Exit(JStr(FormatYear(N(3), N(4), N(5), N(6), N(7))));
        end;
      if Cal is THTMLCalendar then
        with THTMLCalendar(Cal) do
        begin
          if Meth = 'formatday' then
            Exit(JStr(FormatDay(N(3), N(4))))
          else if Meth = 'formatweekday' then
            Exit(JStr(FormatWeekday(N(3))))
          else if Meth = 'formatweekheader' then
            Exit(JStr(FormatWeekHeader))
          else if Meth = 'formatmonthname' then
            Exit(JStr(FormatMonthName(N(3), N(4), N(5) <> 0)))
          else if Meth = 'formatweek' then
            Exit(JStr(FormatWeek(MonthDays2Calendar(N(3), N(4))[N(5)])))
          else if Meth = 'formatmonth' then
            Exit(JStr(FormatMonth(N(3), N(4), N(5) <> 0)))
          else if Meth = 'formatyear' then
            Exit(JStr(FormatYear(N(3), N(4))))
          else if Meth = 'formatyearpage' then
            Exit('b:' + JStr(FormatYearPage(N(3), N(4), FieldStr(F[5]),
              F[5] <> '-', FieldStr(F[6]))));
        end;
      raise Exception.Create('bad method ' + Meth);
    except
      on E: ECalendarIllegalMonthError do
        Result := 'E:IllegalMonthError:' + E.Message;
      on E: ECalendarIllegalWeekdayError do
        Result := 'E:IllegalWeekdayError:' + E.Message;
      on E: ECalendarIndexError do
        Result := 'E:IndexError:' + E.Message;
      on E: ECalendarLookupError do
        Result := 'E:LookupError:' + E.Message;
      on E: ECalendarError do
        Result := 'E:ValueError:' + E.Message;
    end;
  finally
    Cal.Free;
  end;
end;

procedure TestGoldens;
var
  I, Shown: Integer;
  Got: string;
begin
  Shown := 0;
  for I := 0 to CalendarCaseCount - 1 do
  begin
    Got := RunCalCase(CalendarCases[I]);
    Check(Got = CalendarExpected[I], Format('golden %d', [I]));
    if (Got <> CalendarExpected[I]) and (Shown < 12) then
    begin
      Inc(Shown);
      WriteLn('  case: ', CalendarCases[I]);
      WriteLn('  want: ', Copy(CalendarExpected[I], 1, 400));
      WriteLn('  got:  ', Copy(Got, 1, 400));
    end;
  end;
end;

{ The pr* functions print what the format* functions return, as
  print(..., end='') does; format() adds a newline. Expected output
  captured from CPython 3.12.13 (prmonth(2024, 2); prcal(2023, 0, 0,
  3, 4) with setfirstweekday(6); prweek(week 1 of February 2024, 3);
  format(['a', 'bc'], 5, 2); TextCalendar(3).pryear(1999, 2, 2, 2, 6);
  TextCalendar(1).prmonth(2000, 12, 3, 2)). }
procedure TestPrint;
const
  PrintHex =
    '202020466562727561727920323032340a4d6f2054752057652054682046722053612053750a20202020202020202020312020322020332020340a20' +
    '352020362020372020382020392031302031310a31322031332031342031352031362031372031380a31392032302032312032322032332032342032' +
    '350a32362032372032382032390a20202020202020202020202020202020202020202020202020202020202020202020202020202020202020323032' +
    '330a0a2020202020204a616e75617279202020202020202020202020202020204665627275617279202020202020202020202020202020204d617263' +
    '68202020202020202020202020202020202020417072696c0a5375204d6f2054752057652054682046722053612020205375204d6f20547520576520' +
    '54682046722053612020205375204d6f2054752057652054682046722053612020205375204d6f2054752057652054682046722053610a2031202032' +
    '202033202034202035202036202037202020202020202020202020203120203220203320203420202020202020202020202020312020322020332020' +
    '3420202020202020202020202020202020202020202020310a2038202039203130203131203132203133203134202020203520203620203720203820' +
    '2039203130203131202020203520203620203720203820203920313020313120202020322020332020342020352020362020372020380a3135203136' +
    '203137203138203139203230203231202020313220313320313420313520313620313720313820202031322031332031342031352031362031372031' +
    '3820202020392031302031312031322031332031342031350a3232203233203234203235203236203237203238202020313920323020323120323220' +
    '3233203234203235202020313920323020323120323220323320323420323520202031362031372031382031392032302032312032320a3239203330' +
    '203331202020202020202020202020202020323620323720323820202020202020202020202020202032362032372032382032392033302033312020' +
    '2020202032332032342032352032362032372032382032390a2020202020202020202020202020202020202020202020202020202020202020202020' +
    '2020202020202020202020202020202020202020202020202020202020202020202033300a0a20202020202020204d61792020202020202020202020' +
    '2020202020202020204a756e65202020202020202020202020202020202020204a756c79202020202020202020202020202020202020417567757374' +
    '0a5375204d6f2054752057652054682046722053612020205375204d6f2054752057652054682046722053612020205375204d6f2054752057652054' +
    '682046722053612020205375204d6f2054752057652054682046722053610a2020202031202032202033202034202035202036202020202020202020' +
    '202020202020203120203220203320202020202020202020202020202020202020202020312020202020202020202031202032202033202034202035' +
    '0a2037202038202039203130203131203132203133202020203420203520203620203720203820203920313020202020322020332020342020352020' +
    '3620203720203820202020362020372020382020392031302031312031320a3134203135203136203137203138203139203230202020313120313220' +
    '313320313420313520313620313720202020392031302031312031322031332031342031352020203133203134203135203136203137203138203139' +
    '0a3231203232203233203234203235203236203237202020313820313920323020323120323220323320323420202031362031372031382031392032' +
    '3020323120323220202032302032312032322032332032342032352032360a3238203239203330203331202020202020202020202020323520323620' +
    '3237203238203239203330202020202020323320323420323520323620323720323820323920202032372032382032392033302033310a2020202020' +
    '202020202020202020202020202020202020202020202020202020202020202020202020202020202033302033310a0a202020202053657074656d62' +
    '65722020202020202020202020202020204f63746f626572202020202020202020202020202020204e6f76656d626572202020202020202020202020' +
    '202020446563656d6265720a5375204d6f2054752057652054682046722053612020205375204d6f2054752057652054682046722053612020205375' +
    '204d6f2054752057652054682046722053612020205375204d6f2054752057652054682046722053610a202020202020202020202020202020203120' +
    '203220202020312020322020332020342020352020362020372020202020202020202020202031202032202033202034202020202020202020202020' +
    '20202020202020312020320a203320203420203520203620203720203820203920202020382020392031302031312031322031332031342020202035' +
    '20203620203720203820203920313020313120202020332020342020352020362020372020382020390a313020313120313220313320313420313520' +
    '313620202031352031362031372031382031392032302032312020203132203133203134203135203136203137203138202020313020313120313220' +
    '31332031342031352031360a313720313820313920323020323120323220323320202032322032332032342032352032362032372032382020203139' +
    '20323020323120323220323320323420323520202031372031382031392032302032312032322032330a323420323520323620323720323820323920' +
    '333020202032392033302033312020202020202020202020202020203236203237203238203239203330202020202020202020323420323520323620' +
    '32372032382032392033300a202020202020202020202020202020202020202020202020202020202020202020202020202020202020202020202020' +
    '20202020202020202020202020202020202020202033310a202035202020362020203720202038202020392020313020203131202061202020202020' +
    '6263200a2020202020202020202020202020202020202020202020202020202020202020202020202020202020202020202020202020202020202020' +
    '20202020202020313939390a0a0a0a2020202020204a616e756172792020202020202020202020202020204665627275617279202020202020202020' +
    '2020202020204d617263682020202020202020202020202020202020417072696c2020202020202020202020202020202020204d6179202020202020' +
    '202020202020202020202020204a756e650a0a5468204672205361205375204d6f20547520576520205468204672205361205375204d6f2054752057' +
    '6520205468204672205361205375204d6f20547520576520205468204672205361205375204d6f20547520576520205468204672205361205375204d' +
    '6f20547520576520205468204672205361205375204d6f2054752057650a0a2020202031202032202033202034202035202036202020202020202020' +
    '202020202020312020322020332020202020202020202020202020203120203220203320202031202032202033202034202035202036202037202020' +
    '20202020202031202032202033202034202035202020202020202020202020202020202020312020320a0a2037202038202039203130203131203132' +
    '203133202020342020352020362020372020382020392031302020203420203520203620203720203820203920313020202038202039203130203131' +
    '20313220313320313420202036202037202038202039203130203131203132202020332020342020352020362020372020382020390a0a3134203135' +
    '203136203137203138203139203230202031312031322031332031342031352031362031372020313120313220313320313420313520313620313720' +
    '203135203136203137203138203139203230203231202031332031342031352031362031372031382031392020313020313120313220313320313420' +
    '31352031360a0a3231203232203233203234203235203236203237202031382031392032302032312032322032332032342020313820313920323020' +
    '323120323220323320323420203232203233203234203235203236203237203238202032302032312032322032332032342032352032362020313720' +
    '31382031392032302032312032322032330a0a3238203239203330203331202020202020202020202032352032362032372032382020202020202020' +
    '202020323520323620323720323820323920333020333120203239203330202020202020202020202020202020202032372032382032392033302033' +
    '31202020202020202032342032352032362032372032382032392033300a0a0a0a20202020202020204a756c79202020202020202020202020202020' +
    '2020417567757374202020202020202020202020202053657074656d62657220202020202020202020202020204f63746f6265722020202020202020' +
    '202020202020204e6f76656d6265722020202020202020202020202020446563656d6265720a0a5468204672205361205375204d6f20547520576520' +
    '205468204672205361205375204d6f20547520576520205468204672205361205375204d6f20547520576520205468204672205361205375204d6f20' +
    '547520576520205468204672205361205375204d6f20547520576520205468204672205361205375204d6f2054752057650a0a203120203220203320' +
    '203420203520203620203720202020202020202020202031202032202033202034202020202020202020202020202020202020202020312020202020' +
    '203120203220203320203420203520203620202020202020202020202020202031202032202033202020202020202020202020202020202020202020' +
    '310a0a203820203920313020313120313220313320313420202035202036202037202038202039203130203131202020322020332020342020352020' +
    '362020372020382020203720203820203920313020313120313220313320202034202035202036202037202038202039203130202020322020332020' +
    '342020352020362020372020380a0a313520313620313720313820313920323020323120203132203133203134203135203136203137203138202020' +
    '392031302031312031322031332031342031352020313420313520313620313720313820313920323020203131203132203133203134203135203136' +
    '203137202020392031302031312031322031332031342031350a0a323220323320323420323520323620323720323820203139203230203231203232' +
    '203233203234203235202031362031372031382031392032302032312032322020323120323220323320323420323520323620323720203138203139' +
    '203230203231203232203233203234202031362031372031382031392032302032312032320a0a323920333020333120202020202020202020202020' +
    '203236203237203238203239203330203331202020202032332032342032352032362032372032382032392020323820323920333020333120202020' +
    '202020202020203235203236203237203238203239203330202020202032332032342032352032362032372032382032390a0a202020202020202020' +
    '202020202020202020202020202020202020202020202020202020202020202020202033302020202020202020202020202020202020202020202020' +
    '202020202020202020202020202020202020202020202020202020202020202020202020202020202033302033310a0a20202020202020446563656d' +
    '62657220323030300a0a547565205765642054687520467269205361742053756e204d6f6e0a0a202020202020202020202020202031202020322020' +
    '2033202020340a0a2020352020203620202037202020382020203920203130202031310a0a2031322020313320203134202031352020313620203137' +
    '202031380a0a2031392020323020203231202032322020323320203234202032350a0a20323620203237202032382020323920203330202033310a0a';

var
  FileName, Got, Want: string;
  TC: TTextCalendar;
  F: file of Byte;
  I: Integer;
begin
  FileName := 'calendar_print_test.tmp';
  Want := '';
  for I := 1 to Length(PrintHex) div 2 do
    Want := Want + Chr(StrToInt('$' + Copy(PrintHex, 2 * I - 1, 2)));
  AssignFile(Output, FileName);
  Rewrite(Output);
  try
    PrMonth(2024, 2);
    SetFirstWeekday(6);
    PrCal(2023, 0, 0, 3, 4);
    SetFirstWeekday(0);
    TC := TTextCalendar.Create(0);
    PrWeek(TC.MonthDays2Calendar(2024, 2)[1], 3);
    TC.Free;
    PrintColumns(['a', 'bc'], 5, 2);
    TC := TTextCalendar.Create(3);
    TC.PrYear(1999, 2, 2, 2, 6);
    TC.Free;
    TC := TTextCalendar.Create(1);
    TC.PrMonth(2000, 12, 3, 2);
    TC.Free;
  finally
    CloseFile(Output);
    AssignFile(Output, '');
    Rewrite(Output);
  end;
  AssignFile(F, FileName);
  Reset(F);
  SetLength(Got, FileSize(F));
  if Length(Got) > 0 then
    BlockRead(F, Got[1], Length(Got));
  CloseFile(F);
  DeleteFile(FileName);
  { WriteLn ends lines with LineEnding (CR LF on Windows, where
    CPython's text-mode stdout also writes CR LF); compare in LF. }
  Got := StringReplace(Got, #13#10, #10, [rfReplaceAll]);
  Check(Got = Want, Format('pr* output (%d bytes, want %d)',
    [Length(Got), Length(Want)]));
end;

var
  MR: TMonthRange;
  TC: TTextCalendar;
  Weeks: TIntMatrix;
  Dates: TDateMatrix;
  SunCal: TCalendar;

begin
  PassCount := 0;
  FailCount := 0;

  { core math goldens (CPython 3.12 calendar) }
  Check(IsLeap(2000), 'isleap 2000');
  Check(not IsLeap(1900), 'isleap 1900 false');
  Check(IsLeap(2024), 'isleap 2024');
  CheckInt(5, LeapDays(2000, 2020), 'leapdays golden');
  CheckInt(3, CalendarWeekday(2024, 2, 29), 'weekday 2024-02-29 Thu');
  CheckInt(5, CalendarWeekday(2000, 1, 1), 'weekday 2000-01-01 Sat');
  MR := MonthRange(2024, 2);
  CheckInt(3, MR.FirstWeekday, 'monthrange first weekday');
  CheckInt(29, MR.NumDays, 'monthrange leap Feb days');
  MR := MonthRange(2023, 2);
  CheckInt(28, MR.NumDays, 'monthrange common Feb days');
  CheckStr('February', MonthName(2), 'month name');
  CheckStr('Feb', MonthAbbr(2), 'month abbr');
  CheckStr('Thursday', DayName(3), 'day name');
  CheckStr('Thu', DayAbbr(3), 'day abbr');
  CheckInt(0, TimeGm(1970, 1, 1, 0, 0, 0), 'timegm epoch');
  CheckInt(1709208000, TimeGm(2024, 2, 29, 12, 0, 0), 'timegm golden');

  { monthdayscalendar shape }
  TC := TTextCalendar.Create(0);
  Weeks := TC.MonthDaysCalendar(2024, 2);
  Check(Length(Weeks) = 5, 'feb 2024 weeks count');
  Check((Weeks[0][0] = 0) and (Weeks[0][3] = 1) and (Weeks[0][6] = 4), 'feb 2024 first week');
  Check((Weeks[4][3] = 29) and (Weeks[4][4] = 0), 'feb 2024 last week');

  { byte-exact text formatting (CPython 3.12) }
  CheckStr(
    '   February 2024' + #10 +
    'Mo Tu We Th Fr Sa Su' + #10 +
    '          1  2  3  4' + #10 +
    ' 5  6  7  8  9 10 11' + #10 +
    '12 13 14 15 16 17 18' + #10 +
    '19 20 21 22 23 24 25' + #10 +
    '26 27 28 29' + #10,
    TC.FormatMonth(2024, 2), 'formatmonth byte-exact');

  { firstweekday=Sunday shifts columns }
  SunCal := TCalendar.Create(6);
  Weeks := SunCal.MonthDaysCalendar(2024, 2);
  Check(Weeks[0][4] = 1, 'Sunday-first Feb 2024 day 1 column');
  SunCal.Free;

  { dates matrix (ISO strings adaptation) }
  Dates := TC.MonthDatesCalendar(2024, 2);
  CheckStr('2024-02-01', Dates[0][3], 'monthdatescalendar first in-month');
  CheckStr('2024-03-02', Dates[4][5], 'monthdatescalendar spillover');

  TC.Free;

  { errors }
  try
    MonthRange(2024, 13);
    Check(False, 'bad month raises (no exception)');
  except
    on E: ECalendarError do
      CheckStr('bad month number 13; must be 1-12', E.Message, 'bad month raises');
  end;
  try
    CalendarWeekday(2024, 2, 30);
    Check(False, 'bad day raises (no exception)');
  except
    on E: ECalendarError do
      Check(True, 'bad day raises');
  end;

  TestGoldens;
  TestPrint;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
