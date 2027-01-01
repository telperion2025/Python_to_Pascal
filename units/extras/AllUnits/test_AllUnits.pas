program test_AllUnits;

{ Compiles every unit of the repository into one program, together with
  the Free Pascal units they are used beside. Each port's own test links
  only that port and what it depends on, so it cannot show that two ports
  do not fit into one program: the port of base64 was once a unit named
  Base64, which hid FPC's own Base64 from fphttpclient, and RequestsX and
  WebServerX could then not be used with Email, Ssl and others.

  At run time it checks that the uses clause below names every unit in
  units/fpc and units/extras, so a new port has to be added here.
  Runs from its own directory. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
{$IFDEF UNIX}
  cthreads,
{$ENDIF}
  { units of Free Pascal }
  SysUtils, Classes, Types, DateUtils, StrUtils, Math, Base64, fphttpclient,
  { the ports }
  AixSupport, ArgParseFiles, CodePages, DateTimePickle, OsxSupport, PyHash,
  Readline, SceneKit,
  Abc, ArgParse, ArrayX, Ast, AstOpt, AsyncNet, Asyncio, Fibers,
  Backtest, Base64X,
  BigNum, Binascii, Bisect, CMath, Calendar, Cmd, Code, Codecs, CompileKit,
  CompressIO,
  CollectionsX, ColorSys, ConfigParserX, ContextAsync, ContextGen, ContextLib,
  ContextVars, Copy, CopyReg, Csv, Curses, Dataclasses, DateTimeLocal,
  DateTimeTz, DateTimeX, Dbm, DbmGnu, DbmLib, DbmNdbm, DecimalX,
  DiffLib, ChartData, Charts, ElemTree,
  Email, EmailAddr, Encodings, Enum, ExceptionGroups, Expat, FactorAnalysis,
  FactorModels, Factors, Fdlibm, FileCmp, FileInput, FnMatch, Forecast,
  ForecastArima, ForecastEts, ForecastIntermittent, ForecastSeasons,
  ForecastTbats, ForecastTheta, ForecastOptim, FormatX, Fractions, Ftplib,
  FunctUtils, Futures, FuturesProcess, Gc, GenericPath, GetOptX, Getpass,
  Glob, GraphLib, GrpX, GzipX, HarnessX, HashLib, HashMap, Heap, Html,
  HtmlEntities, HtmlTables, HtmlParser, Http, HttpClient, HttpServer, Imaplib,
  ImportKit, Importlib, ImportlibMetadata, ImportlibResources, Indicators,
  Inspect, IpAddress, IterUtils, Json, JsonTool, LLMClient, LLMTransport,
  LineCache, Locale, Logging, LoggingConfig, LoggingHandlers, LoggingNet,
  LoggingNetConfig, Lzma, MachineX, Mailbox, MarketCalendar, MathX, Mimetypes,
  Minidom, Mmap, Multiprocessing, NDArray, NetX, NetXSockets, Netrc, Nntplib,
  NtUrl2Path, Numbers, OnnxRuntime, Options, Os, OsPath, Overlapped,
  PPrint, PaperTrading,
  PasDemoApi, PascalModules, PathLib, Pickle, Portfolio, PortfolioReport,
  PickleTools, Platform, PlistLib, Poplib, PullDom, PwdX, PyAudit, PyCompile,
  PyErrors, PyIO, PyObjects, PyOperator, PyStr, PyTypes, PyZipFileX, Quopri,
  RandomX, Re, ReCompiler, RiskMetrics, ReDebug, ReParser, ReTables, ReVM,
  RelativeValue, ReprLib, Sax, Sched, Secrets, Select, Selectors, ServerKit,
  Shlex, Shutil, Signal, Smtplib, SocketServer, SocketX, Sqlite3, Ssl, Stat,
  Statistics, StatisticsExact, StatsModels, StatsTime, StreamX,
  StringTemplate, StringX, Stringprep, Struct, Subprocess, Sys, Sysconfig,
  Tables, TablesBacktest, TablesForecast, TablesIndicators, TablesOptions,
  TablesPortfolio, TablesSql, TablesSqlDb, TablesStats, TablesText,
  TablesTime, TarFileX, TclTk, TelnetX, Telnetlib, Tempfile, TestKit,
  TextWrap, Threading, TimeIt, TimeX, TradeStore, TkColorChooser,
  TkCommonDialog, TkConstants, TkDialog, TkDnd, TkFileDialog, TkFont,
  TkMessageBox, TkScrolledText, TkSimpleDialog, TkTtk, TkTix, SslEnums,
  PickleCodec, PickleObjects, PickleCopyReg, MpXmlRpc, Tkinter, Tokenize,
  TomlLib, Traceback, TypesX, Typing, UrlParser, UrlRequest, Warnings, WaveX,
  Weakref, Wsgiref, XmlBuilder, XmlEvents, XmlRpc, XmlRpcValues, XmlRpcServer,
  ZipApp, ZipFileX, ZipPath, MachineLearning, MlBoost, MlCluster, MlInspect,
  MlLinear, MlNgboost, MlSearch, MlTree, NumpyRandom, TablesLearn,
  ForecastClean, ForecastCombine, ForecastConformal, ForecastErrors,
  ForecastHierarchy, ForecastSteps, ForecastTransform, ForecastValidate,
  TablesFeatures, SeriesFeatures, NeuralNets, NeuralLayers, NeuralRecurrent,
  NeuralAttention, NeuralTraining, NeuralSeries, NeuralBeats, NeuralMixers,
  NeuralFormers, NeuralFusion, Asn1, Cryptography, Fernet, Sftp, Ssh, SshKeys,
  Capture, Dns, Packets, Pcap, SerialPort, SerialReplay, Firmata, MicroPython,
  PiRemote, LinuxGpio, Boards, Graphviz, NetFlow, Nmap, SFlow, Snmp, Netconf,
  NetDevices, PExpect, Templates, ApiClient, Cvss, DeviceApi, Jwt, Nvd,
  WebAuth, Exif, GeoIp, PdfReader, CalendarLocale, CookieJar, RobotParser,
  PyEngine, MicroPyEngine, PyLibRe, PyLibSqlite3, PyLibDecimal, Bz2X,
  CodeNames, PyDicts, Mock, MockPatch, MockSpec, PyArgs, QueueX, UnitTest,
  UnitTestAsync, UnicodeDataX, OsPosix, OsPopen, OsNt, CodecStreams, Wmi,
  LoggingListen, CjkCodecs, Algorithms, EventSourcing, Observables,
  Resilience, ExcelX, StatFiles, RFiles, MsgPack, SnappyX, Lz4X, Arrow,
  Parquet, DeltaLake, Neighbors, DataPrep, StatsChecks, StatsCharts, TkForms,
  CompileAll, Dis, FlowGraph, Marshal, Opcode, PyCodes, PyCompiler, PyNodes,
  SourceText, SymTable, SymTables,
  TkCharts, ZipImport, ZlibCore, ZlibX, ZoneInfo, ZoneInfoTz, DataModels,
  FakerX, ICalAlarms, ICalendar, ICalZones, ImageX, InvokeX, JsonSchemaX,
  LisaLook, MarkdownX, PlotX, Postgres, PostgresTables, RedisX, RequestsX,
  SoupSelect, SoupX, SymbolicX, SymbolicPolys, SymbolicSimplify,
  SymbolicSolvers, SymbolicIntegrals, TerminalX, TorchX, WebServerX, YamlX,
  DateUtilX, DateUtilTz, DateParser, RRule, ICalTz, PsUtil, PsTypes, PsLinux,
  PsWindows, PdfBasics, PdfColors, PdfObjects, PdfFonts, PdfPictures,
  PdfPageSizes, PdfCanvas, PdfStyles, PdfLayout, PdfParagraphs, PdfTables,
  PdfContents, WordXml, WordImages, WordPackage, WordX, WsCommon, WsDeflate,
  WsProtocol, WebSockets, ZstdDecoder, ZstdLib, Zstandard, BrotliDecoder,
  BrotliLib, Brotli, ModbusPdu, Modbus, MqttTypes, Mqtt;

var
  PassCount: Integer = 0;
  FailCount: Integer = 0;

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

{ (System.Copy, because the unit Copy hides the function here.) }

{ the uses clause of this file, as ',name,name,...,' in lower case }
function OwnUses: string;
var
  Source: TStringList;
  P: Integer;
begin
  Source := TStringList.Create;
  try
    Source.LoadFromFile('test_AllUnits.pas');
    Result := LowerCase(Source.Text);
  finally
    Source.Free;
  end;
  P := Pos('{ the ports }', Result);
  Delete(Result, 1, P + Length('{ the ports }') - 1);
  SetLength(Result, Pos(';', Result) - 1);
  Result := StringReplace(Result, ' ', '', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '', [rfReplaceAll]);
  Result := ',' + Result + ',';
end;

{ whether the first word of the file, after its comments, is 'unit' }
function IsUnit(const FileName: string): Boolean;
var
  Source: TStringList;
  S: string;
begin
  Source := TStringList.Create;
  try
    Source.LoadFromFile(FileName);
    S := TrimLeft(Source.Text);
  finally
    Source.Free;
  end;
  while (S <> '') and (S[1] = '{') do
    S := TrimLeft(System.Copy(S, Pos('}', S) + 1, MaxInt));
  Result := SameText(System.Copy(S, 1, 5), 'unit ');
end;

procedure CheckTree(const Root, Names: string);
var
  Dirs, Files: TSearchRec;
  Name: string;
begin
  if SysUtils.FindFirst(Root + '*', faDirectory, Dirs) = 0 then
    repeat
      if (Dirs.Name = '.') or (Dirs.Name = '..') then
        Continue;
      if SysUtils.FindFirst(Root + Dirs.Name + '/*.pas', faAnyFile,
        Files) = 0 then
        repeat
          Name := ChangeFileExt(Files.Name, '');
          if (LowerCase(System.Copy(Name, 1, 5)) <> 'test_') and
            IsUnit(Root + Dirs.Name + '/' + Files.Name) then
            Check(Pos(',' + LowerCase(Name) + ',', Names) > 0,
              Name + ' is missing from the uses clause of test_AllUnits');
        until SysUtils.FindNext(Files) <> 0;
      SysUtils.FindClose(Files);
    until SysUtils.FindNext(Dirs) <> 0;
  SysUtils.FindClose(Dirs);
end;

var
  Names: string;
  Data: PyTypes.TByteArray;
begin
  Names := OwnUses;
  CheckTree('../../fpc/', Names);
  CheckTree('../', Names);
  Check(PassCount > 160, 'the unit directories were found');

  { both base64 units in one program }
  Data := nil;
  SetLength(Data, 2);
  Data[0] := Ord('h');
  Data[1] := Ord('i');
  Check(Base64X.B64Encode(Data) = 'aGk=', 'Base64X.B64Encode');
  Check(Base64.EncodeStringBase64('hi') = 'aGk=', 'FPC''s Base64');

  WriteLn('AllUnits: ', PassCount, ' passed, ', FailCount, ' failed');
  if FailCount > 0 then
    Halt(1);
end.
