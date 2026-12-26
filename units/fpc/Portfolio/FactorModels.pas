unit FactorModels;

{ FactorModels - what drives the returns of a portfolio: principal
  components, the beta to a benchmark and the hedge against it, the
  sensitivities to given factors and their share in the risk. Also reads
  the files of the data library of Fama and French.

  What chapter 5 of "Python for Algorithmic Trading Cookbook" does with
  scikit-learn, statsmodels and pandas_datareader, and the calculations of
  the dashboard in chapter 3. Own code, not translated; the numbers agree
  with scikit-learn 1.10.0, statsmodels 0.15.0 and pandas-datareader
  0.11.1.

  A TPanel holds a series for each asset or factor: Panel[Asset][Bar].
  Missing values raise an error here; leave their bars out before.

  Differences from Python:
    - Pca goes through the eigenvectors of the covariance matrix. The
      variance of a component that is 1e-15 of the first one or less has no
      correct digits; scikit-learn's own solver for few columns and many
      rows is the same in that.
    - ReadFamaFrench tells tables from text by their lines, not by their
      length, so that a short table is found too. Values are as in the
      file: percent, and -99.99 or -999 for a missing one, unless
      MissingAsNaN is set.
    - The files must be downloaded first, for instance with HttpClient, and
      taken out of the .zip with ZipFileX.

  Goldens: src/portfolio_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Factors;

type
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;
  TPanel = Factors.TPanel;

  TPcaResult = record
    { [Component][Asset]: how much each asset is exposed to it. Of the
      loadings of a component the largest one is above 0. }
    Components: TPanel;
    Variance: TDoubleArray;      { explained_variance_ }
    Ratio: TDoubleArray;         { explained_variance_ratio_ }
    Means: TDoubleArray;         { of each asset }
  end;

  TLinearFit = record
    Alpha, Beta: Double;
  end;

  TFrenchFrequency = (ffAnnual, ffMonthly, ffDaily);
  TFrenchTable = record
    Title: string;               { '' for the first table of most files }
    Frequency: TFrenchFrequency;
    Dates: TIntArray;            { 1964, 196401 or 19640131 }
    Names: TStringArray;
    Values: TPanel;              { [Column][Row] }
  end;
  TFrenchTables = array of TFrenchTable;

{ ---- Principal components ---- }
{ PCA(n_components=Count).fit(Returns); Count 0 takes all }
function Pca(const Returns: TPanel; Count: Integer = 0): TPcaResult;
{ The series of each component. Centred is pca.transform(Returns); without
  it Returns.dot(components.T), the statistical risk factors of the book }
function PcaScores(const P: TPcaResult; const Returns: TPanel;
  Centred: Boolean = True): TPanel;

{ ---- Hedging ---- }
{ The line through the returns against those of the benchmark }
function FitBeta(const Returns, Benchmark: TDoubleArray): TLinearFit;
{ Returns - Beta * Benchmark: with a short position of Beta in the
  benchmark, which leaves a beta of 0 }
function HedgedReturns(const Returns, Benchmark: TDoubleArray;
  Beta: Double): TDoubleArray;
{ The mean of the active return over its deviation, not annual }
function InformationRatio(const Returns, Benchmark: TDoubleArray): Double;
{ The sum or the mean of the assets for each bar }
function SumOfAssets(const Returns: TPanel): TDoubleArray;
function MeanOfAssets(const Returns: TPanel): TDoubleArray;

{ ---- Sensitivities ---- }
{ sm.OLS(Returns, Factors).fit().params, without a constant like in the
  book, or with one, which is not in the result }
function FactorBetas(const Returns: TDoubleArray; const Factors: TPanel;
  WithConstant: Boolean = False): TDoubleArray;
{ RollingOLS with a constant: [Factor][Bar], NaN before the first full
  window }
function RollingFactorBetas(const Returns: TDoubleArray;
  const Factors: TPanel; Window: Integer = 12): TPanel;
{ The marginal contribution to active risk: the part of the variance of
  the returns that each factor explains with this beta }
function RiskContributions(const Returns: TDoubleArray;
  const Factors: TPanel; const Betas: TDoubleArray): TDoubleArray;
function RollingRiskContributions(const Returns: TDoubleArray;
  const Factors: TPanel; Window: Integer = 12): TPanel;

{ ---- Files of the data library ---- }
{ The tables in the text of a .CSV file of the library, such as
  F-F_Research_Data_Factors.CSV: the monthly one first, then the annual }
function ReadFamaFrench(const Text: string;
  MissingAsNaN: Boolean = False): TFrenchTables;
{ The address of a data set for a download }
function FamaFrenchUrl(const DataSet: string): string;

implementation

uses
  Math, MathX, StatsModels;

{ ---- Helpers ---- }

{ Raises unless all series have Bars values, all of them finite }
procedure CheckComplete(const P: TPanel; Bars, Least: Integer;
  const What: string);  { entry point }
var
  I: Integer;
begin
  { Without a series there is nothing to compute; the caller has mixed
    something up }
  if Length(P) = 0 then
    raise EFactorError.Create(What + ': there is no series');
  for I := 0 to High(P) do
  begin
    if Length(P[I]) <> Bars then
      raise EFactorError.CreateFmt('%s: %d values, but %d are needed',
        [What, Length(P[I]), Bars]);
    StatsModels.StatsCheckFinite(P[I], Least, What);
  end;
end;

{ Two series that are looked at together: equal lengths, no gaps, two values
  at least }
procedure CheckPair(const A, B: TDoubleArray; const What: string);
  { entry point }
begin
  if Length(A) <> Length(B) then
    raise EFactorError.CreateFmt('%s: %d and %d values', [What, Length(A),
      Length(B)]);
  StatsModels.StatsCheckFinite(A, 2, What);
  StatsModels.StatsCheckFinite(B, 2, What);
end;

{ The sample covariance of the values from First to Last }
function Covariance(const X, Y: TDoubleArray; First, Last: Integer): Double;
var
  I: Integer;
  MeanX, MeanY: Double;
begin
  { First both means, in one pass }
  MeanX := 0.0;
  MeanY := 0.0;
  for I := First to Last do
  begin
    MeanX := MeanX + X[I];
    MeanY := MeanY + Y[I];
  end;
  MeanX := MeanX / (Last - First + 1);
  MeanY := MeanY / (Last - First + 1);
  { How the two move together around their means }
  Result := 0.0;
  for I := First to Last do
    Result := Result + (X[I] - MeanX) * (Y[I] - MeanY);
  { One less than the number of values, for a sample }
  Result := Result / (Last - First);
end;

{ ---- Principal components ---- }

{ Eigenvalues and eigenvectors (rows of V) of a symmetric matrix, by
  Jacobi rotations; largest first }
procedure Eigen(A: TPanel; out Values: TDoubleArray; out V: TPanel);
var
  N, I, J, K, Sweep, Best: Integer;
  Off, Scale, Theta, T, C, S, X, Y: Double;
  Row: TDoubleArray;
begin
  N := Length(A);
  V := nil;
  SetLength(V, N);
  { A copy of each row, so that the matrix of the caller stays as it is. V
    starts as the identity, the product of no rotations. }
  for I := 0 to N - 1 do
  begin
    A[I] := Copy(A[I]);
    SetLength(V[I], N);
    V[I][I] := 1.0;
  end;
  { Each sweep turns every pair of rows and columns so that their common
    element becomes 0. Later turns spoil earlier zeros a little, so it takes
    several sweeps, usually below ten. }
  for Sweep := 1 to 60 do
  begin
    { The squares off the diagonal must vanish against those on it }
    Off := 0.0;
    Scale := 0.0;
    for I := 0 to N - 1 do
      for J := 0 to N - 1 do
        if I = J then
          Scale := Scale + Sqr(A[I][J])
        else
          Off := Off + Sqr(A[I][J]);
    { So small that the diagonal holds the eigenvalues to the last digit }
    if Off <= 1e-34 * Scale then
      Break;
    for I := 0 to N - 2 do
      for J := I + 1 to N - 1 do
      begin
        { This element is as good as 0 already, and the division below would
          overflow }
        if Abs(A[I][J]) <= 1e-30 * (Abs(A[I][I]) + Abs(A[J][J])) then
        begin
          A[I][J] := 0.0;
          A[J][I] := 0.0;
          Continue;
        end;
        { T is the tangent of the angle that makes A[I][J] vanish; of the two
          solutions the smaller one, which is more exact }
        Theta := (A[J][J] - A[I][I]) / (2.0 * A[I][J]);
        T := 1.0 / (Abs(Theta) + Sqrt(Theta * Theta + 1.0));
        if Theta < 0.0 then
          T := -T;
        { Cosine and sine of that angle }
        C := 1.0 / Sqrt(T * T + 1.0);
        S := T * C;
        { Turn the columns I and J }
        for K := 0 to N - 1 do
        begin
          X := A[K][I];
          Y := A[K][J];
          A[K][I] := C * X - S * Y;
          A[K][J] := S * X + C * Y;
        end;
        { Turn the rows in the same way, and with them the vectors in V }
        for K := 0 to N - 1 do
        begin
          X := A[I][K];
          Y := A[J][K];
          A[I][K] := C * X - S * Y;
          A[J][K] := S * X + C * Y;
          X := V[I][K];
          Y := V[J][K];
          V[I][K] := C * X - S * Y;
          V[J][K] := S * X + C * Y;
        end;
      end;
  end;
  Values := nil;
  SetLength(Values, N);
  { The eigenvalues are left on the diagonal. A covariance matrix has none
    below 0, only rounding can bring one there. }
  for I := 0 to N - 1 do
    Values[I] := Math.Max(A[I][I], 0.0);
  { Largest first; each vector moves with its value. Few enough for a
    selection sort. }
  for I := 0 to N - 2 do
  begin
    Best := I;
    for J := I + 1 to N - 1 do
      if Values[J] > Values[Best] then
        Best := J;
    X := Values[I];
    Values[I] := Values[Best];
    Values[Best] := X;
    Row := V[I];
    V[I] := V[Best];
    V[Best] := Row;
  end;
end;

function Pca(const Returns: TPanel; Count: Integer): TPcaResult;
  { entry point }
var
  Cov: TPanel;
  Values: TDoubleArray;
  Vectors: TPanel;
  N, Bars, Most, I, J, Largest: Integer;
  Total: Double;
begin
  Bars := Factors.PanelBars(Returns);
  CheckComplete(Returns, Bars, 2, 'Pca');
  N := Length(Returns);
  { There are no more components than assets, nor than bars }
  Most := Math.Min(N, Bars);
  if Count = 0 then
    Count := Most;
  if (Count < 0) or (Count > Most) then
    raise EFactorError.CreateFmt('there are at most %d components, not %d',
      [Most, Count]);
  Cov := Factors.NewPanel(N, N);
  Total := 0.0;
  for I := 0 to N - 1 do
  { The matrix is symmetric, so only one half of it is computed }
  begin
    for J := I to N - 1 do
    begin
      Cov[I][J] := Covariance(Returns[I], Returns[J], 0, Bars - 1);
      Cov[J][I] := Cov[I][J];
    end;
    { The diagonal holds the variances; their sum is all the variance there is
      }
    Total := Total + Cov[I][I];
  end;
  { The eigenvectors are the components, the eigenvalues their variances }
  Eigen(Cov, Values, Vectors);
  Result.Components := Copy(Vectors, 0, Count);
  Result.Variance := Copy(Values, 0, Count);
  Result.Ratio := nil;
  SetLength(Result.Ratio, Count);
  for I := 0 to Count - 1 do
  begin
    if Total > 0.0 then
      { The part of all variance that this component explains }
      Result.Ratio[I] := Values[I] / Total
    else
      Result.Ratio[I] := MathX.NaN;
    { The sign of an eigenvector is arbitrary. As in scikit-learn, the element
      that is largest without its sign is made positive. }
    Largest := 0;
    for J := 1 to N - 1 do
      if Abs(Result.Components[I][J]) >
        Abs(Result.Components[I][Largest]) then
        Largest := J;
    if Result.Components[I][Largest] < 0.0 then
      for J := 0 to N - 1 do
        Result.Components[I][J] := -Result.Components[I][J];
  end;
  Result.Means := nil;
  SetLength(Result.Means, N);
  { Needed to centre other returns in the same way later }
  for I := 0 to N - 1 do
    Result.Means[I] := StatsModels.StatsMean(Returns[I]);
end;

function PcaScores(const P: TPcaResult; const Returns: TPanel;
  Centred: Boolean): TPanel;  { entry point }
var
  K, I, J, Bars: Integer;
  X: Double;
begin
  Bars := Factors.PanelBars(Returns);
  CheckComplete(Returns, Bars, 1, 'PcaScores');
  if Length(Returns) <> Length(P.Means) then
    raise EFactorError.CreateFmt('the components have %d assets, not %d',
      [Length(P.Means), Length(Returns)]);
  Result := nil;
  SetLength(Result, Length(P.Components));
  for K := 0 to High(Result) do
  begin
    { Each score is the sum of the returns times their weight in the component
      }
    SetLength(Result[K], Bars);
    for J := 0 to Bars - 1 do
      for I := 0 to High(Returns) do
      begin
        X := Returns[I][J];
        if Centred then
          X := X - P.Means[I];
        Result[K][J] := Result[K][J] + X * P.Components[K][I];
      end;
  end;
end;

{ ---- Hedging ---- }

function FitBeta(const Returns, Benchmark: TDoubleArray): TLinearFit;
  { entry point }
var
  Variance: Double;
begin
  CheckPair(Returns, Benchmark, 'FitBeta');
  { How much the benchmark moves by itself; this is the divisor of the beta }
  Variance := Covariance(Benchmark, Benchmark, 0, High(Benchmark));
  if Variance = 0.0 then
    raise EFactorError.Create('FitBeta: the benchmark does not vary');
  { The slope of the line through the points: the common movement over that of
    the benchmark }
  Result.Beta := Covariance(Returns, Benchmark, 0, High(Benchmark)) /
    Variance;
  { The line goes through the point of the two means }
  Result.Alpha := StatsModels.StatsMean(Returns) -
    Result.Beta * StatsModels.StatsMean(Benchmark);
end;

function HedgedReturns(const Returns, Benchmark: TDoubleArray;
  Beta: Double): TDoubleArray;
var
  I: Integer;
begin
  CheckPair(Returns, Benchmark, 'HedgedReturns');
  Result := nil;
  SetLength(Result, Length(Returns));
  { As if Beta of the benchmark had been sold short beside the investment }
  for I := 0 to High(Returns) do
    Result[I] := Returns[I] - Beta * Benchmark[I];
end;

function InformationRatio(const Returns, Benchmark: TDoubleArray): Double;
var
  Active: TDoubleArray;
  Variance: Double;
begin
  { The returns above those of the benchmark }
  Active := HedgedReturns(Returns, Benchmark, 1.0);
  Variance := Covariance(Active, Active, 0, High(Active));
  { The two always differ by the same, so there is no risk to compare with }
  if Variance = 0.0 then
    Exit(MathX.NaN);
  { The mean advantage over its deviation, per bar }
  Result := StatsModels.StatsMean(Active) / Sqrt(Variance);
end;

function SumOfAssets(const Returns: TPanel): TDoubleArray;
var
  I, J, Bars: Integer;
begin
  Bars := Factors.PanelBars(Returns);
  CheckComplete(Returns, Bars, 0, 'SumOfAssets');
  Result := nil;
  SetLength(Result, Bars);
  { Added up over the assets for each bar }
  for I := 0 to High(Returns) do
    for J := 0 to Bars - 1 do
      Result[J] := Result[J] + Returns[I][J];
end;

function MeanOfAssets(const Returns: TPanel): TDoubleArray;
var
  J: Integer;
begin
  Result := SumOfAssets(Returns);
  for J := 0 to High(Result) do
    Result[J] := Result[J] / Length(Returns);
end;

{ ---- Sensitivities ---- }

{ The factors behind a column of ones }
function WithOnes(const X: TPanel; Count: Integer): TStatsMatrix;
var
  I: Integer;
begin
  Result := nil;
  { Series 0 is the constant, the factors follow from 1 on }
  SetLength(Result, Length(X) + 1);
  SetLength(Result[0], Count);
  for I := 0 to Count - 1 do
    Result[0][I] := 1.0;
  for I := 0 to High(X) do
    Result[I + 1] := X[I];
end;

function FactorBetas(const Returns: TDoubleArray; const Factors: TPanel;
  WithConstant: Boolean): TDoubleArray;
var
  X: TStatsMatrix = nil;
  I, Rank: Integer;
begin
  StatsModels.StatsCheckFinite(Returns, 1, 'FactorBetas');
  CheckComplete(Factors, Length(Returns), 1, 'FactorBetas');
  { With a constant the line need not go through 0 }
  if WithConstant then
    X := WithOnes(Factors, Length(Returns))
  else
  begin
    SetLength(X, Length(Factors));
    for I := 0 to High(Factors) do
      X[I] := Factors[I];
  end;
  Result := StatsModels.LeastSquares(Returns, X, Rank);
  { The constant itself is not asked for }
  if WithConstant then
    Result := Copy(Result, 1, Length(Factors));
end;

function RollingFactorBetas(const Returns: TDoubleArray;
  const Factors: TPanel; Window: Integer): TPanel;
var
  R: TRollingOlsResult;
  I: Integer;
begin
  StatsModels.StatsCheckFinite(Returns, 1, 'RollingFactorBetas');
  CheckComplete(Factors, Length(Returns), 1, 'RollingFactorBetas');
  { The factors are fitted in each window anew }
  R := StatsModels.RollingOls(Returns, WithOnes(Factors, Length(Returns)),
    Window);
  Result := nil;
  SetLength(Result, Length(Factors));
  for I := 0 to High(Result) do
    { Params[0] is the constant }
    Result[I] := R.Params[I + 1];
end;

{ The contributions over the bars from First to Last }
function Contributions(const Returns: TDoubleArray; const X: TPanel;
  const Betas: TDoubleArray; First, Last: Integer): TDoubleArray;
var
  I, J: Integer;
  Risk, Total: Double;
begin
  { The variance of the portfolio itself in these bars }
  Risk := Covariance(Returns, Returns, First, Last);
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
  begin
    { The covariance of this factor with all factors, each weighted with its
      beta: how much it adds to the variance of the whole }
    Total := 0.0;
    for J := 0 to High(X) do
      Total := Total + Betas[J] * Covariance(X[J], X[I], First, Last);
    if Risk = 0.0 then
      Result[I] := MathX.NaN
    else
      { As a part of the whole variance }
      Result[I] := Betas[I] * Total / Risk;
  end;
end;

function RiskContributions(const Returns: TDoubleArray;
  const Factors: TPanel; const Betas: TDoubleArray): TDoubleArray;
  { entry point }
begin
  StatsModels.StatsCheckFinite(Returns, 2, 'RiskContributions');
  CheckComplete(Factors, Length(Returns), 2, 'RiskContributions');
  if Length(Betas) <> Length(Factors) then
    raise EFactorError.CreateFmt('%d betas for %d factors',
      [Length(Betas), Length(Factors)]);
  Result := Contributions(Returns, Factors, Betas, 0, High(Returns));
end;

function RollingRiskContributions(const Returns: TDoubleArray;
  const Factors: TPanel; Window: Integer): TPanel;
var
  Betas: TPanel;
  Now: TDoubleArray = nil;
  Part: TDoubleArray;
  I, J: Integer;
begin
  Betas := RollingFactorBetas(Returns, Factors, Window);
  Result := nil;
  SetLength(Result, Length(Factors));
  for I := 0 to High(Result) do
  begin
    SetLength(Result[I], Length(Returns));
    for J := 0 to High(Returns) do
      Result[I][J] := MathX.NaN;
  end;
  { The betas of the current bar }
  SetLength(Now, Length(Factors));
  { A window needs two bars for a variance }
  for J := Math.Max(Window, 2) - 1 to High(Returns) do
  begin
    for I := 0 to High(Factors) do
      Now[I] := Betas[I][J];
    { The window is not full yet }
    if Math.IsNan(Now[0]) then
      Continue;
    Part := Contributions(Returns, Factors, Now, J - Window + 1, J);
    for I := 0 to High(Factors) do
      Result[I][J] := Part[I];
  end;
end;

{ ---- Files of the data library ---- }

function FamaFrenchUrl(const DataSet: string): string;
begin
  Result := 'https://mba.tuck.dartmouth.edu/pages/faculty/ken.french/ftp/' +
    DataSet + '_CSV.zip';
end;

{ The fields of a line, without blanks around them }
{ The files put blanks around the numbers to line them up }
function FieldsOf(const Line: string): TStringArray;
var
  I: Integer;
begin
  Result := Line.Split([',']);
  for I := 0 to High(Result) do
    Result[I] := Trim(Result[I]);
end;

function ReadFamaFrench(const Text: string;
  MissingAsNaN: Boolean): TFrenchTables;  { entry point }
var
  Lines, Fields: TStringArray;
  Title, Line: string;
  Settings: TFormatSettings;
  Reading: Boolean;
  I, J, Date, Row: Integer;
  X: Double;

  { Starts a new table with the names in Fields; the first field stands above
    the dates and is empty }
  procedure StartTable;
  var
    K: Integer;
    T: TFrenchTable;
  begin
    T := Default(TFrenchTable);
    T.Title := Title;
    SetLength(T.Names, High(Fields));
    SetLength(T.Values, High(Fields));
    for K := 1 to High(Fields) do
      T.Names[K - 1] := Fields[K];
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := T;
  end;

begin
  Result := nil;
  { The files have decimal points, whatever the settings of the computer }
  Settings := SysUtils.DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Settings.ThousandSeparator := #0;
  { All kinds of line ends become one }
  Lines := StringReplace(StringReplace(Text, #13#10, #10, [rfReplaceAll]),
    #13, #10, [rfReplaceAll]).Split([#10]);
  { A file holds several tables, one below the other, each with a line of
    names and mostly with a title. Reading is True inside of one. }
  Title := '';
  Reading := False;
  for I := 0 to High(Lines) do
  begin
    Line := Trim(Lines[I]);
    { A blank line ends the table and the title before it }
    if Line = '' then
    begin
      Title := '';
      Reading := False;
      Continue;
    end;
    Fields := FieldsOf(Line);
    if Line[1] = ',' then
    begin
      { the names of the columns, with nothing above the dates }
      StartTable;
      Reading := True;
      Continue;
    end;
    { No date at the start: this is text. It belongs to the title of the next
      table, which can take several lines. }
    if not Reading or not TryStrToInt(Fields[0], Date) then
    begin
      Reading := False;
      if Title <> '' then
        Title := Title + ' ';
      Title := Title + Line;
      Continue;
    end;
    { A line of numbers goes into the table that was started last }
    with Result[High(Result)] do
    begin
      if Length(Fields) <> Length(Names) + 1 then
        raise EFactorError.CreateFmt('line %d has %d values for %d columns',
          [I + 1, High(Fields), Length(Names)]);
      { The length of the date tells the kind: yyyymmdd, yyyymm or yyyy }
      if Date > 19000000 then
        Frequency := ffDaily
      else if Date > 190000 then
        Frequency := ffMonthly
      else
        Frequency := ffAnnual;
      Row := Length(Dates);
      SetLength(Dates, Row + 1);
      Dates[Row] := Date;
      for J := 0 to High(Names) do
      begin
        if not TryStrToFloat(Fields[J + 1], X, Settings) then
          raise EFactorError.CreateFmt('line %d: ''%s'' is no number',
            [I + 1, Fields[J + 1]]);
        { The two codes for a missing value that the library uses }
        if MissingAsNaN and ((Abs(X + 99.99) < 1e-9) or
          (Abs(X + 999.0) < 1e-9)) then
          X := MathX.NaN;
        SetLength(Values[J], Row + 1);
        Values[J][Row] := X;
      end;
    end;
  end;
end;

end.
