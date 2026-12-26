program dashboard_demo;

{ The dashboard of chapter 3 of "Python for Algorithmic Trading Cookbook",
  which uses Plotly Dash: a page with a form for shares, dates and a number
  of components, and three charts of the principal components of their
  returns. Here WebServerX serves it, FactorModels computes the components
  and Charts draws them. The shares are made up.

    dashboard_demo          starts the server, asks for one page and stops
    dashboard_demo serve    stays until Enter is pressed, for a browser }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, Math, RandomX, PyTypes, RequestsX, WebServerX, MarketCalendar,
  Indicators, Factors, FactorModels, ChartData, Charts;

{ the shares that the form may name }
const
  cTickers: array[0..7] of string = ('BANK', 'CHIPS', 'DRUGS', 'FOOD',
    'GAS', 'OIL', 'SOFT', 'WATER');

{ the made-up market, computed once at the start }
var
  Days: TDayArray;
  Prices: TPanel;

{ Shares that follow the market, and three of them the price of oil }
procedure MakeUpPrices;
var
  State: TRandomState;
  I, J: Integer;
  Market, Oil: Double;
begin
  Days := MarketCalendar.SessionsInRange(EncodeDate(2021, 1, 4),
    EncodeDate(2023, 12, 29));
  Prices := Factors.NewPanel(Length(cTickers), Length(Days));
  RandomX.SeedInt(State, 12);
  for J := 0 to High(Days) do
  begin
    { the market of the day, and what oil does besides }
    Market := RandomX.Gauss(State, 0.0004, 0.010);
    Oil := RandomX.Gauss(State, 0, 0.012);
    for I := 0 to High(cTickers) do
      if J = 0 then
        { all start at 50 }
        Prices[I][J] := 50
      else
      begin
        { the later ones in the list follow the market more }
        Prices[I][J] := Prices[I][J - 1] * Exp((0.4 + 0.15 * I) * Market +
          RandomX.Gauss(State, 0, 0.006));
        { only two names are asked for here; both follow oil }
        if (cTickers[I] = 'GAS') or (cTickers[I] = 'OIL') then
          Prices[I][J] := Prices[I][J] * Exp(Oil);
      end;
  end;
end;

{ a date from the form; what is no date gives the default }
function IsoDay(const Text: string; Default: TDateTime): TDateTime;
var
  Settings: TFormatSettings;
begin
  Settings := SysUtils.DefaultFormatSettings;
  { the form that browsers send, whatever the settings of this computer }
  Settings.DateSeparator := '-';
  Settings.ShortDateFormat := 'yyyy-mm-dd';
  if not SysUtils.TryStrToDate(Text, Result, Settings) then
    Result := Default;
end;

{ the form with the values that were asked for, so that they stay on the page
  }
function Form(const Tickers, First, Last: string; Count: Integer): string;
var
  I: Integer;
begin
  Result := '<form><p><label>Shares <input name="tickers" size="40" ' +
    { what somebody typed goes into HTML, so its special characters have to be
      escaped }
    'value="' + Charts.EscapeText(Tickers) + '"></label> <label>' +
    'Components <select name="components">';
  { 2 to 5 components }
  for I := 2 to 5 do
  begin
    Result := Result + '<option';
    if I = Count then
      Result := Result + ' selected';
    Result := Result + '>' + IntToStr(I) + '</option>';
  end;
  Result := Result + '</select></label> <label>From <input type="date" ' +
    'name="first" value="' + First + '"></label> <label>to <input ' +
    'type="date" name="last" value="' + Last + '"></label> <button>Show' +
    '</button></p></form>'#10;
end;

{ @app.callback: the charts for what the form says }
function UpdateGraphs(const Tickers: TStringArray; Count: Integer; First,
  Last: TDateTime): TPictures;
var
  Returns: TPanel = nil;
  Components: TPcaResult;
  Labels: TStringArray = nil;
  Total: TDoubleArray = nil;
  Chart: TChart;
  I, J, K, Start, Stop: Integer;
begin
  { the rows from the first to the last day }
  Start := 0;
  while (Start < Length(Days)) and (Days[Start] < First) do
    Inc(Start);
  Stop := High(Days);
  while (Stop >= 0) and (Days[Stop] > Last) do
    Dec(Stop);
  { too few for a sensible result }
  if Stop - Start < 20 then
    raise EChartError.Create('the dates hold too few days');
  { data.pct_change().dropna() }
  SetLength(Returns, Length(Tickers));
  { the prices of each share by its name }
  for I := 0 to High(Tickers) do
  begin
    K := -1;
    for J := 0 to High(cTickers) do
      if cTickers[J] = Tickers[I] then
        K := J;
    if K < 0 then
      raise EChartError.Create('no share ' + Tickers[I]);
    { the first value has no return and is cut off }
    Returns[I] := Copy(Indicators.SimpleReturns(Copy(Prices[K], Start, Stop -
      Start + 1)), 1, Stop - Start);
  end;
  if Count > Length(Tickers) then
    raise EChartError.Create('more components than shares');
  { PCA(n_components=n_components).fit(daily_returns) }
  Components := FactorModels.Pca(Returns, Count);
  SetLength(Labels, Count);
  SetLength(Total, Count);
  { the part of each component, and the sum so far }
  for I := 0 to Count - 1 do
  begin
    Labels[I] := 'PC' + IntToStr(I + 1);
    Total[I] := Components.Ratio[I];
    if I > 0 then
      Total[I] := Total[I] + Total[I - 1];
  end;
  Result := nil;
  SetLength(Result, 3);
  { how much each component explains }
  Chart := TChart.Create('Explained variance by component', 420, 360);
  try
    Chart.AddBars(Charts.Counting(Count), Components.Ratio);
    Chart.SetCategories(Labels);
    Chart.YStyle := nsPercent;
    Result[0] := Chart.Picture;
  finally
    Chart.Free;
  end;
  { how much they explain together }
  Chart := TChart.Create('Cumulative explained variance', 420, 360);
  try
    Chart.AddLine(Charts.Counting(Count), Total);
    Chart.AddPoints(Charts.Counting(Count), Total);
    Chart.SetCategories(Labels);
    Chart.SetYLimits(0, 1.02);
    Chart.YStyle := nsPercent;
    Result[1] := Chart.Picture;
  finally
    Chart.Free;
  end;
  { how each share depends on the first two }
  Chart := TChart.Create('Exposure to the first two factors', 420, 360);
  try
    Chart.AddPoints(Components.Components[0], Components.Components[1], '',
      Tickers);
    Chart.XTitle := 'Factor 1';
    Chart.YTitle := 'Factor 2';
    Result[2] := Chart.Picture;
  finally
    Chart.Free;
  end;
end;

{ answers a request: reads the form, computes and builds the page }
function Dashboard(Request: TWebRequest): TWebResponse;
var
  Tickers, First, Last, Intro: string;
  Names: TStringArray;
  I, Count: Integer;
  Pictures: TPictures;
begin
  { without a form the page shows six of the shares }
  Tickers := UpperCase(Request.QueryGet('tickers',
    'BANK,CHIPS,DRUGS,GAS,OIL,WATER'));
  { wrong dates become the first and the last day }
  First := FormatDateTime('yyyy"-"mm"-"dd', IsoDay(Request.QueryGet(
    'first'), Days[0]));
  Last := FormatDateTime('yyyy"-"mm"-"dd', IsoDay(Request.QueryGet('last'),
    Days[High(Days)]));
  { so do wrong numbers of components: 3, and never out of range }
  Count := Math.EnsureRange(StrToIntDef(Request.QueryGet('components'), 3),
    2, 5);
  Intro := Form(Tickers, First, Last, Count);
  { names with commas between them }
  Names := Tickers.Split([',']);
  for I := 0 to High(Names) do
    Names[I] := Trim(Names[I]);
  Pictures := nil;
  try
    Pictures := UpdateGraphs(Names, Count, IsoDay(First, 0), IsoDay(Last,
      0));
  { what is wrong with the wishes of the user is shown on the page, and the
    form stays }
  except
    on X: Exception do
      Intro := Intro + '<p><strong>' + Charts.EscapeText(X.Message) +
        '</strong></p>';
  end;
  Result := WebServerX.TextResponse(Charts.ChartPage('PCA on stock returns',
    Pictures, Intro));
  Result.ContentType := 'text/html; charset=utf-8';
end;

{ Asks for a page and says what is on it }
procedure Ask(const Url: string);
var
  Response: TResponse;
  Text: string;
  I: Integer;
begin
  WriteLn('GET ', Url);
  Response := RequestsX.HttpGet(Url);
  try
    { the page is taken apart by hand, only to say what came }
    Text := Response.Text;
    WriteLn('  ', Response.StatusCode, ', ', Length(Text.Split(['<svg'])) -
      1, ' charts');
    { an error, if there was one }
    I := Pos('<strong>', Text);
    if I > 0 then
      WriteLn('  ', Copy(Text, I + 8, Pos('</strong>', Text) - I - 8));
    { the first rows of the first table }
    I := Pos('<tr><td>PC1', Text);
    if I > 0 then
      WriteLn('  ', StringReplace(StringReplace(Copy(Text, I + 8,
        Pos('</table>', Text) - I - 19), '</td></tr>'#10'<tr><td>', ', ',
        [rfReplaceAll]), '</td><td>', ' ', [rfReplaceAll]));
  finally
    Response.Free;
  end;
end;

var
  Server: TWebServer;
begin
  MakeUpPrices;
  Server := TWebServer.Create('127.0.0.1');
  try
    Server.Get('/', @Dashboard);
    { for a person }
    if ParamStr(1) = 'serve' then
    begin
      Server.Start(8050);
      WriteLn('open ', Server.BaseUrl, ' in a browser; Enter stops');
      ReadLn;
    end
    else
    { for the test: three requests, the last one with a share that does not
      exist }
    begin
      Server.Start(0);
      Ask(Server.BaseUrl + '/');
      Ask(Server.BaseUrl + '/?tickers=GAS,OIL,SOFT&components=2' +
        '&first=2022-01-01&last=2022-12-31');
      Ask(Server.BaseUrl + '/?tickers=GOLD,OIL');
    end;
  finally
    Server.Stop;
    Server.Free;
  end;
end.
