# Examples

Small runnable programs showing the main units in use. Each demo is a
single self-contained `.pas` file; together they cover parsing,
numerics, a database, and a loopback web round-trip.

## Build and run

All demos at once (this is also wired into
`.github/scripts/run_all_suites.sh`, so CI builds and runs them):

```sh
sh examples/run_examples.sh
```

Or one at a time from the repository root:

```sh
fpc -O2 -Fuunits/fpc/*/ -Fuunits/extras/*/ examples/json_demo.pas
./json_demo
```

Notes:

- FPC 3.2.2 is the reference compiler; demos use
  `{$mode objfpc}{$H+}{$MINFPCONSTPREC 64}` like the units.
- Routines of the library are called with the unit name in front
  (`Json.JsonParse(...)`), the approved style: see `docs/STYLE.md`.
- `sqlite_demo` loads `libsqlite3` dynamically at runtime.
- `web_demo` binds an ephemeral loopback port (port 0), so it is safe
  to run anywhere and never collides with a fixed port.
- `run_examples.sh` compares each demo's output with
  `examples/<demo>.expected`, so a demo that runs but prints something
  different fails CI. Loopback port numbers are replaced with `PORT`
  before comparing. After an intended change, refresh a file with:

  ```sh
  examples/build/torch_demo | sed -E 's/127\.0\.0\.1:[0-9]+/127.0.0.1:PORT/g' \
    > examples/torch_demo.expected
  ```
- Binaries, compiler logs and outputs from `run_examples.sh` go to
  `examples/build/` (gitignored).

## Demos

| File | Units | What it shows |
| --- | --- | --- |
| `json_demo.pas` | `Json` | Parse, compact/pretty dump, exact float formatting at DBL_MAX and the min subnormal |
| `datacleaning_demo.pas` | `Tables`, `TablesText` | A pandas-style cleaning job: read CSV text, repair text, dates and numbers, fill gaps, group, merge and reshape |
| `timeseries_demo.pas` | `Tables`, `TablesText`, `TablesTime` | Prices as pandas users handle them: returns, moving averages, drawdown, weekly bars, filled gaps, as-of merge, date ranges |
| `statistics_demo.pas` | `StatsModels`, `StatsTime`, `TablesStats`, `Tables`, `TablesText` | The beta of a share against its market, fixed and over a moving window, a test for a unit root, and monthly sales split into trend, season and rest |
| `forecast_demo.pas` | `Forecast`, `ForecastEts`, `ForecastArima`, `TablesForecast`, `Tables` | A year of airline passengers predicted by a seasonal naive forecast, AutoETS and AutoARIMA, their errors, and the next months with limits |
| `learning_demo.pas` | `MachineLearning`, `MlLinear`, `MlTree`, `MlBoost`, `MlNgboost`, `MlSearch`, `MlInspect`, `TablesLearn` | Daily energy use forecast from earlier days, temperature and weekday: ridge regression, random forest and gradient boosting compared, better settings searched for, SHAP shares, and ranges from NGBoost |
| `backtest_demo.pas` | `ForecastClean`, `ForecastTransform`, `ForecastValidate`, `ForecastSteps`, `ForecastCombine`, `ForecastConformal` | Daily sales with a gap and two outliers: repaired, made stationary, forecast by three methods in a backtest, combined, and given conformal limits |
| `baselines_demo.pas` | `ForecastTheta`, `ForecastTbats`, `ForecastSeasons`, `ForecastIntermittent`, `Forecast` | Hourly use with a daily and a weekly season: a seasonal naive forecast, Theta and MSTL compared on the last two days, TBATS, and Croston's methods for a part that is seldom sold |
| `networks_demo.pas` | `NeuralNets`, `NeuralSeries`, `NeuralBeats`, `NeuralMixers`, `NeuralFormers`, `NeuralFusion` | Neural networks learn the sales of six shops at once: GRU with attention, N-BEATSx, N-HiTS, the Temporal Fusion Transformer, D-Linear, PatchTST, TSMixer and a network of one's own, each against the week before |
| `longseason_demo.pas` | `ForecastArima`, `Forecast`, `StatsTime` | Daily values with a yearly season: ArimaFitFast, MSTL with ARIMA and Fourier terms predict 90 days held back |
| `trading_demo.pas` | `Indicators`, `Backtest`, `RiskMetrics`, `TablesIndicators`, `TablesBacktest`, `StatsModels`, `Tables`, `TablesText`, `TablesTime` | A made-up share with moving averages, RSI and MACD, a crossover strategy with fees against holding the share, its worst losses, and a walk-forward test of the averages |
| `patterns_demo.pas` | `Resilience`, `EventSourcing`, `Observables`, `PyArgs`, `FakerX` (extras) | Design patterns: factory, strategy, builder, observer, command, state, event sourcing, reactive streams, retry and circuit breaker |
| `tides_demo.pas` | `InvokeX`, `SoupX`, `DataModels`, `JsonSchemaX` (extras) | A command line program of tasks: a table of a web page read, checked and printed as JSON, and a JSON Schema |
| `algorithms_demo.pas` | `Algorithms` | Digits, primes, Heron's square root, sorting lists that belong together, binary search, charges by range |
| `portfolio_demo.pas` | `Portfolio`, `MarketCalendar`, `Factors`, `FactorAnalysis`, `FactorModels`, `PortfolioReport`, `TablesPortfolio` | Sixteen made-up shares: a strategy that buys the best four by momentum and sells the worst four each week, with commissions and slippage, what the factor says about later returns, and a report with exposure, sectors and round trips |
| `papertrading_demo.pas` | `Options`, `PaperTrading`, `RelativeValue`, `TradeStore`, `TablesSql` | An iron condor with its limits and Greeks, a refiner's share traded against the crack spread on made-up quotes in a simulated account with a risk alert, and its trades read back from SQLite |
| `charts_demo.pas` | `Charts`, `ChartData`, `Options`, `Indicators` | Ten charts of made-up markets on one page, `charts.html`: prices with bands, returns, box plots, a joint plot, a scatter matrix, correlations, a bootstrap plot, a volatility surface and a moving yield curve |
| `dashboard_demo.pas` | `Charts`, `FactorModels`, `WebServerX` + `RequestsX` (extras) | A web page with a form and three charts of the principal components of returns; `dashboard_demo serve` keeps it running for a browser |
| `ndstats_demo.pas` | `NDArray`, `Statistics` | Array reductions and row means vs scalar statistics |
| `symbolic_demo.pas` | `SymbolicX`, `SymbolicPolys`, `SymbolicSimplify`, `SymbolicSolvers`, `SymbolicIntegrals` (extras) | Algebra with letters: factors, partial fractions, the flat places of a curve, a circle and a line, integrals with limits |
| `torch_demo.pas` | `TorchX` (extras) | Fit `y = 2x + 1` with `TLinear`, MSE loss, SGD+momentum (deterministic, weights start at 0) |
| `sqlite_demo.pas` | `Sqlite3` | In-memory database: create, parameterized insert, ordered select |
| `micropython_demo.pas` | `PyEngine`, `MicroPyEngine`, `PyLibRe`, `PyLibSqlite3`, `PyLibDecimal` | Python code inside the program: values, functions and exceptions both ways, with the units Re, Sqlite3 and DecimalX as Python modules (needs `sh src/build_micropython.sh` first) |
| `markdown_demo.pas` | `MarkdownX` (extras) | CommonMark document rendered to HTML |
| `calendar_demo.pas` | `ICalendar`, `ICalAlarms` (extras), `RRule` | Read a calendar file (.ics) with a weekly event, list its dates, and make a new event with an alarm |
| `yaml_demo.pas` | `YamlX` (extras) | Parse YAML, look up values, canonical dump |
| `crypto_demo.pas` | `Cryptography`, `Fernet` | A message sealed with Fernet and with AES-GCM under a password, an Ed25519 signature, a key agreed over X25519 (needs libcrypto) |
| `ssh_demo.pas` | `Ssh`, `SshKeys` | An SSH server and a client in one program: the check of the host key, a login, two commands, and which algorithms the server offers (needs libcrypto) |
| `packets_demo.pas` | `Packets`, `Pcap`, `Capture`, `Dns` | A small conversation written to a capture file, read again, filtered, taken apart, and a case of ARP spoofing noticed |
| `monitoring_demo.pas` | `Snmp`, `NetFlow`, `Graphviz` | A made-up router asked over SNMP, the load of its interfaces, the busiest hosts from NetFlow records, and its neighbours as a graph |
| `boards_demo.pas` | `Boards` | A lamp, a button and a dimmer on a board that is only made up; `boards_demo auto`, a port or `pi://raspberrypi` uses a real Arduino, ESP32, micro:bit, Pico, STM32 or Raspberry Pi |
| `automation_demo.pas` | `NetDevices`, `Templates`, `Netconf` | An inventory and a template give the configuration of made-up routers, which take it over SSH at the same time; one more is asked over NETCONF |
| `web_api_demo.pas` | `ApiClient`, `Jwt`, `WebAuth`, `DeviceApi`, `Cvss` | A web service with a login and signed tokens, and a client that asks it for devices and gives one of them commands |
| `metadata_demo.pas` | `Exif`, `PdfReader`, `Sqlite3`, `Charts` | What a photo, a PDF and the history of a browser tell, and how to clean a photo; the traffic as a pie |
| `web_demo.pas` | `WebServerX` + `RequestsX` (extras) | Routed loopback server (`/hello/<name>`, `/echo`) driven by the requests-style client |
| `llm_demo.pas` | `LLMClient`, `WebServerX` (extras) | A chat with a language model that calls a tool, streamed. The model is a stand-in inside the program; `llm_demo ollama MODEL`, `claude MODEL` or `openai MODEL` talks to a real one |
| `trials_form.pas` | `Tkinter`, `TkTtk`, `TkForms`, `TkCharts`, `Csv`, `Json`, `UrlRequest`, `Postgres` (extras) | A complete data entry program: checked fields, a list of the records, a CSV file or a PostgreSQL database, menus, themes, stored settings, charts, and data read and sent over the net by a thread |
| `lisa_form.pas` | `Tkinter`, `TkTtk`, `LisaLook` (extras) | A data entry form with menus, checks, a table and a CSV file, in the look of the Apple Lisa; `--plain` for the look of the system |

`trials_form` and `lisa_form` open windows, so `run_examples.sh` only
compiles them. They need the Tcl/Tk 8.6 libraries (`sudo apt install tk8.6`
on Debian and Ubuntu; the header of `units/fpc/Tkinter/TclTk.pas` has the
other systems):

![The form, in the look of the Apple Lisa](lisa_form.png)

![Greenhouse Trials, after an attempt to save an incomplete record](trials_form.png)

The look is a homage to the Apple Lisa of 1983, whose applications were
written mainly in Clascal, the Pascal with classes that Object Pascal came
from.

Sample output (`torch_demo`):

```
initial loss: 21.0
final loss:   6.862735414195942e-05
learned w = 1.996233338296638  b = 0.9984159742215554  (true: w=2, b=1)
```

Sample output (`json_demo`, abridged):

```
compact: {"name": "demo", "values": [0.1, 1.5, 1e+308], "nested": {"ok": true, "nothing": null}}
DBL_MAX dump: 1.7976931348623157e+308
min subnormal dump: 5e-324
roundtrip 0.1 bits equal: TRUE
```

The units themselves (faithful CPython ports in `units/fpc/`, original
extras in `units/extras/`) are documented per-unit in `NOTICE.md`, with
test runners next to each unit (`test_<Name>.pas`, run via
`.github/scripts/run_all_suites.sh`).
