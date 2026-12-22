program test_Nntplib;

{ Console test runner for Nntplib. The steps in nntplib_goldens.inc talk to
  the scripted server of ServerKit, as src/nntplib_goldens.py did in real
  CPython 3.12. The cases over a TStream are from CPython 3.12 too, probed
  2026-12-14 over scripted fake-server streams.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, BaseUnix, {$ENDIF} SysUtils, Classes, PyTypes,
  PyErrors, PyIO, SocketX, Ssl, StringX, Codecs, TestKit, ServerKit,
  Nntplib;

{$I nntplib_goldens.inc}

var Acc: string;
var Cli: TNntpClient;
var CliOK: Boolean;
var Ctrl: TStringStream;
var SentStream: TStringStream;
var GR: TGroupResult;
var DateStr, TimeStr: string;
var SR: TStatResultN;
var AI: TArticleInfo;
var Caps: TNntpCaps;
var Resp: string;
var Lines, Nums, Vals, Groups, Descs: TStringArray;
var GroupList: TGroupInfoArray;
var Ovs: TOverviewArray;
var Parts: TDateTimeParts;
var I: Integer;

function ReprBytesList(const A: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprBytes(A[J]);
  end;
  Result := Result + ']';
end;
function StatRepr(const SR: TStatResultN): string;
begin
  Result := '(' + PythonReprStr(SR.Resp) + ', ' +
    IntToStr(SR.ArtNum) + ', ' + PythonReprStr(SR.MessageId) + ')';
end;
function ArtRepr(const AI: TArticleInfo): string;
begin
  Result := '(' + PythonReprStr(AI.Resp) +
    ', ArticleInfo(number=' + IntToStr(AI.Number) +
    ', message_id=' + PythonReprStr(AI.MessageId) +
    ', lines=' + ReprBytesList(AI.Lines) + '))';
end;
function DescsRepr(const Groups, Descs: TStringArray): string;
var J: Integer;
begin
  Result := '{';
  for J := 0 to High(Groups) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(Groups[J]) + ': ' +
      PythonReprStr(Descs[J]);
  end;
  Result := Result + '}';
end;
function XhdrRepr(const Resp: string;
  const Nums, Vals: TStringArray): string;
var J: Integer;
begin
  Result := '(' + PythonReprStr(Resp) + ', [';
  for J := 0 to High(Nums) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Nums[J]) + ', ' +
      PythonReprStr(Vals[J]) + ')';
  end;
  Result := Result + '])';
end;
function DateRepr(const Resp: string;
  const P: TDateTimeParts): string;
begin
  Result := '(' + PythonReprStr(Resp) + ', datetime.datetime(' +
    IntToStr(P.Year) + ', ' + IntToStr(P.Month) + ', ' +
    IntToStr(P.Day) + ', ' + IntToStr(P.Hour) + ', ' +
    IntToStr(P.Minute) + ', ' + IntToStr(P.Second) + '))';
end;


type
  TRecStream = class(TStream)
  private
    FIn: TStringStream;
    FOut: TStringStream;
  public
    constructor Create(AIn, AOut: TStringStream);
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;
constructor TRecStream.Create(AIn, AOut: TStringStream);
begin
  inherited Create;
  FIn := AIn;
  FOut := AOut;
end;
function TRecStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := FIn.Read(Buffer, Count);
end;
function TRecStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := FOut.Write(Buffer, Count);
end;
function TRecStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := FIn.Seek(Offset, Origin);
end;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function ErrCat(E: Exception): string;
begin
  if E is ENNTPReplyError then Result := 'NNTPReplyError ' + E.Message
  else if E is ENNTPTemporaryError then Result := 'NNTPTemporaryError ' + E.Message
  else if E is ENNTPPermanentError then Result := 'NNTPPermanentError ' + E.Message
  else if E is ENNTPProtocolError then Result := 'NNTPProtocolError ' + E.Message
  else if E is ENNTPDataError then Result := 'NNTPDataError ' + E.Message
  else if E is EPyEOFError then Result := 'EOFError ' + E.Message
  else if E is EPyValueError then Result := 'ValueError ' + E.Message
  else if E is EPyIndexError then
    Result := 'IndexError ' + E.Message
  else if E is ENNTPError then Result := 'NNTPError ' + E.Message
  else if E is EPyOSError then Result := 'OSError'
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;
function CapsRepr(const C: TNntpCaps): string;
var J, K: Integer;
begin
  Result := '{';
  for J := 0 to High(C.Keys) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(C.Keys[J]) + ': [';
    for K := 0 to High(C.Values[J]) do
    begin
      if K > 0 then Result := Result + ', ';
      Result := Result + PythonReprStr(C.Values[J][K]);
    end;
    Result := Result + ']';
  end;
  Result := Result + '}';
end;
function GroupListRepr(const Resp: string;
  const G: TGroupInfoArray): string;
var J: Integer;
begin
  Result := '(' + PythonReprStr(Resp) + ', [';
  for J := 0 to High(G) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + 'GroupInfo(group=' + PythonReprStr(G[J].Group) +
      ', last=' + PythonReprStr(G[J].Last) +
      ', first=' + PythonReprStr(G[J].First) +
      ', flag=' + PythonReprStr(G[J].Flag) + ')';
  end;
  Result := Result + '])';
end;
function Pad2D(V: Integer): string;
begin
  Result := Chr(48 + (V div 10) mod 10) + Chr(48 + V mod 10);
end;
function Pad4D(V: Integer): string;
begin
  Result := Chr(48 + (V div 1000) mod 10) +
    Chr(48 + (V div 100) mod 10) +
    Chr(48 + (V div 10) mod 10) + Chr(48 + V mod 10);
end;
function OverviewRepr(const Ovs: TOverviewArray): string;
var J, K, M: Integer; TmpK, TmpV: string;
  Keys2, Vals2: TStringArray;
begin
  Result := '[';
  for J := 0 to High(Ovs) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + '(' + IntToStr(Ovs[J].Number) + ', [';
    Keys2 := System.Copy(Ovs[J].Keys);
    Vals2 := System.Copy(Ovs[J].Values);
    for K := 1 to High(Keys2) do
    begin
      TmpK := Keys2[K]; TmpV := Vals2[K];
      M := K - 1;
      while (M >= 0) and (Keys2[M] > TmpK) do
      begin
        Keys2[M + 1] := Keys2[M]; Vals2[M + 1] := Vals2[M];
        Dec(M);
      end;
      Keys2[M + 1] := TmpK; Vals2[M + 1] := TmpV;
    end;
    for K := 0 to High(Keys2) do
    begin
      if K > 0 then Result := Result + ', ';
      Result := Result + '(' + PythonReprStr(Keys2[K]) + ', ' +
        PythonReprStr(Vals2[K]) + ')';
    end;
    Result := Result + '])';
  end;
  Result := Result + ']';
end;
function ReprStrList(const A: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(A[J]);
  end;
  Result := Result + ']';
end;

function ImplRepr(C: TNntpClient): string;
begin
  if C.NntpImplementation = '' then
    Result := 'None'
  else
    Result := PythonReprStr(C.NntpImplementation);
end;
function CapsSortedRepr(C: TNntpClient): string;
var Caps: TNntpCaps; J, K: Integer; TmpK: string; TmpV: TStringArray;
begin
  Caps := C.GetCapabilities;
  for J := 1 to High(Caps.Keys) do
  begin
    TmpK := Caps.Keys[J];
    TmpV := Caps.Values[J];
    K := J - 1;
    while (K >= 0) and (Caps.Keys[K] > TmpK) do
    begin
      Caps.Keys[K + 1] := Caps.Keys[K];
      Caps.Values[K + 1] := Caps.Values[K];
      Dec(K);
    end;
    Caps.Keys[K + 1] := TmpK;
    Caps.Values[K + 1] := TmpV;
  end;
  Result := '[';
  for J := 0 to High(Caps.Keys) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Caps.Keys[J]) + ', ' +
      ReprStrList(Caps.Values[J]) + ')';
  end;
  Result := Result + ']';
end;

{ ---- steps recorded from CPython, against the server of ServerKit ---- }

type
  TPrinter = class
  public
    procedure Print(const Line: string);
  end;

var
  Client: TNntpClient;
  Printer: TPrinter;
  Checking, Strict: TSSLContext;
  { what gets the lines, or nil }
  Output: TBytesIO;
  {$IFDEF UNIX}
  HomeEnv: array[0..1] of PChar;
  HomeText: string;
  {$ENDIF}

procedure TPrinter.Print(const Line: string);
begin
  KitPrint(Line);
end;

{ GetEnvironmentVariable reads the environment the program started with, so
  the new home goes into that }
procedure SetHome(const Lines: TStringArray);
var
  Text: TStringList;
  Home, FileName, Line: string;
begin
  Home := GetTempFileName('', 'home');
  CreateDir(Home);
  FileName := Home + DirectorySeparator + '.netrc';
  if Lines <> nil then
  begin
    Text := TStringList.Create;
    for Line in Lines do
      Text.Add(Line);
    Text.SaveToFile(FileName);
    Text.Free;
    {$IFDEF UNIX}
    FpChmod(FileName, &600);
    {$ENDIF}
  end;
  {$IFDEF UNIX}
  HomeText := 'HOME=' + Home;
  HomeEnv[0] := PChar(HomeText);
  HomeEnv[1] := nil;
  envp := @HomeEnv;
  {$ENDIF}
end;

procedure DropHome;
var
  Home: string;
begin
  Home := GetEnvironmentVariable('HOME');
  if Pos('home', ExtractFileName(Home)) <> 1 then
    Exit;
  DeleteFile(Home + DirectorySeparator + '.netrc');
  RemoveDir(Home);
end;

function ContextOf(const Kind: string): TSSLContext;
begin
  case Kind of
    'check': Result := Checking;
    'strict': Result := Strict;
  else
    Result := nil;
  end;
end;

procedure DropClient;
var
  Was: TNntpClient;
begin
  Was := Client;
  Client := nil;
  Was.Free;
end;

function About: string;
var
  Text: string;
begin
  Text := Client.NntpImplementation;
  if Text = '' then
  begin
    Text := 'None';
    if Pos('IMPLEMENTATION', CapsRepr(Client.GetCapabilities)) > 0 then
      Text := '';
  end;
  Result := PythonReprStr(Client.Welcome) + ' ' +
    IntToStr(Client.NntpVersion) + ' ' + Text + ' ' +
    CapsRepr(Client.GetCapabilities) + ' ' +
    KitBool(Client.ReadermodeAfterauth) + ' ' + KitBool(Client.TlsOn);
end;

{ numbers from A[First] on; the time is midnight if there is none }
function DateOf(const A: TStringArray; First: Integer): TDateTimeParts;
begin
  Result.Year := StrToInt(A[First]);
  Result.Month := StrToInt(A[First + 1]);
  Result.Day := StrToInt(A[First + 2]);
  Result.Hour := StrToInt(KitArg(A, First + 3, '0'));
  Result.Minute := StrToInt(KitArg(A, First + 4, '0'));
  Result.Second := StrToInt(KitArg(A, First + 5, '0'));
end;

function TextOf(const Data: TByteArray): string;
begin
  Result := '';
  SetString(Result, PAnsiChar(Data), Length(Data));
end;

function DateText(const D: TDateTimeParts): string;
begin
  Result := Format('%d-%d-%d %d:%d:%d', [D.Year, D.Month, D.Day, D.Hour,
    D.Minute, D.Second]);
end;

function PairText(const Resp, Data: string): string;
begin
  Result := '(' + PythonReprStr(Resp) + ', ' + Data + ')';
end;

{ with the dictionaries of Python }
function OverviewText(const A: TOverviewArray): string;
var
  I, K: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + IntToStr(A[I].Number) + ', {';
    for K := 0 to High(A[I].Keys) do
    begin
      if K > 0 then
        Result := Result + ', ';
      Result := Result + PythonReprStr(A[I].Keys[K]) + ': ';
      if A[I].Missing[K] then
        Result := Result + 'None'
      else
        Result := Result + PythonReprStr(A[I].Values[K]);
    end;
    Result := Result + '})';
  end;
  Result := Result + ']';
end;

function HeaderText(const Hdr, Str: string): string;
var
  Resp: string;
  Nums, Vals: TStringArray;
  I: Integer;
begin
  Client.Xhdr(Hdr, Str, Resp, Nums, Vals, Output);
  Result := '[';
  for I := 0 to High(Nums) do
  begin
    if I > 0 then
      Result := Result + ', ';
    if (Nums[I] = '') or not (Nums[I][1] in ['0'..'9']) then
      Result := Result + PythonReprStr(Nums[I])
    else
      Result := Result + '(' + PythonReprStr(Nums[I]) + ', ' +
        PythonReprStr(Vals[I]) + ')';
  end;
  Result := PairText(Resp, Result + ']');
end;

{ what makes a client, and the functions of the unit; False if Verb is
  something else }
function HandleNew(const Verb: string; const A: TStringArray;
  out Answer: string): Boolean;
const
  Extra: array[0..6] of string = ('subject', 'from', 'date', 'message-id',
    'references', ':bytes', ':lines');
var
  Fmt: TStringArray;
  Rest, DateStr, TimeStr: string;
  P: Integer;
begin
  Result := True;
  Answer := 'None';
  case Verb of
    '':
      DropClient;
    'connect', 'connectto', 'connectssl':
      begin
        DropClient;
        case Verb of
          'connect':
            Client := TNntpClient.Create('127.0.0.1', KitPort, KitArg(A, 0),
              KitArg(A, 1), Pos('r', KitArg(A, 2)) > 0,
              Pos('n', KitArg(A, 2)) > 0, 20);
          'connectto':
            Client := TNntpClient.Create(A[0], KitPort, '', '', False,
              False, StrToFloat(KitArg(A, 1, '20')));
        else
          Client := TNntpSSLClient.Create(KitArg(A, 0, '127.0.0.1'),
            KitPort, KitArg(A, 3), KitArg(A, 4), ContextOf(KitArg(A, 2)),
            False, False, StrToFloat(KitArg(A, 1, '20')));
        end;
        Client.OnDebug := @Printer.Print;
        Answer := About;
      end;
    'home':
      begin
        DropHome;
        SetHome(A);
      end;
    'header':
      Answer := PythonReprStr(NntpDecodeHeader(KitArg(A, 0)));
    'parsefmt':
      Answer := KitStrList(NntpParseOverviewFmt(A));
    'parseover':
      begin
        Fmt := nil;
        for Rest in Extra do
        begin
          SetLength(Fmt, Length(Fmt) + 1);
          Fmt[High(Fmt)] := Rest;
        end;
        Rest := KitArg(A, 0);
        while Rest <> '' do
        begin
          P := Pos(',', Rest + ',');
          SetLength(Fmt, Length(Fmt) + 1);
          Fmt[High(Fmt)] := Copy(Rest, 1, P - 1);
          Delete(Rest, 1, P);
        end;
        Answer := OverviewText(NntpParseOverview(Copy(A, 1, MaxInt), Fmt));
      end;
    'parsedate':
      if Length(A) > 1 then
        Answer := DateText(NntpParseDateTime(A[0], A[1]))
      else
        Answer := DateText(NntpParseDateTime(KitArg(A, 0)));
    'unparsedate':
      begin
        NntpUnparseDateTime(DateOf(A, 1), A[0] = '1', DateStr, TimeStr);
        Answer := PairText(DateStr, PythonReprStr(TimeStr));
      end;
  else
    Result := False;
  end;
end;

{ the commands that can write to a file }
function HandleLong(const Verb: string; const A: TStringArray;
  out Answer: string): Boolean;
var
  Resp: string;
  D: TDateTimeParts;
  Lines: TStringArray;
  Groups: TGroupInfoArray;
  Entries: TOverviewArray;
  Article: TArticleInfo;
begin
  Result := True;
  Answer := '';
  case Verb of
    'newgroups', 'list':
      begin
        if Verb = 'list' then
          Groups := Client.ListGroups(Resp, KitArg(A, 0), Output)
        else
        begin
          D := DateOf(A, 0);
          Groups := Client.NewGroupsAt(D.Year, D.Month, D.Day, D.Hour,
            D.Minute, D.Second, Resp, Output);
        end;
        Answer := GroupListRepr(Resp, Groups);
      end;
    'newnews', 'help':
      begin
        if Verb = 'help' then
          Lines := Client.Help(Resp, Output)
        else
        begin
          D := DateOf(A, 1);
          Lines := Client.NewNewsAt(A[0], D.Year, D.Month, D.Day, D.Hour,
            D.Minute, D.Second, Resp, Output);
        end;
        Answer := PairText(Resp, KitStrList(Lines));
      end;
    'article', 'head', 'body':
      begin
        case Verb of
          'article': Article := Client.Article(KitArg(A, 0), Output);
          'head': Article := Client.Head(KitArg(A, 0), Output);
        else
          Article := Client.Body(KitArg(A, 0), Output);
        end;
        Answer := ArtRepr(Article);
      end;
    'xhdr': Answer := HeaderText(A[0], A[1]);
    'xover', 'overrange', 'overid', 'over':
      begin
        case Verb of
          'xover': Entries := Client.Xover(A[0], A[1], Resp, Output);
          'overrange': Entries := Client.OverRange(StrToInt(A[0]),
            StrToInt(KitArg(A, 1, '0')), Resp, Output);
          'overid': Entries := Client.OverId(A[0], Resp, Output);
        else
          Entries := Client.OverCurrent(Resp, Output);
        end;
        Answer := PairText(Resp, OverviewText(Entries));
      end;
  else
    Result := False;
  end;
end;

function HandlePost(const Verb: string; const A: TStringArray;
  out Answer: string): Boolean;
var
  Data: TBytesIO;
begin
  Result := True;
  Data := nil;
  Answer := '';
  try
    case Verb of
      'post': Answer := Client.Post(KitArg(A, 0));
      'postlines': Answer := Client.Post(A);
      'ihave': Answer := Client.Ihave(A[0], KitArg(A, 1));
      'postfile':
        begin
          Data := TBytesIO.Create(StrBytesOf(KitArg(A, 0)));
          Answer := Client.Post(Data);
        end;
      'ihavefile':
        begin
          Data := TBytesIO.Create(StrBytesOf(KitArg(A, 1)));
          Answer := Client.Ihave(A[0], Data);
        end;
    else
      Result := False;
    end;
  finally
    Data.Free;
  end;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Resp: string;
  Names, Texts: TStringArray;
  D: TDateTimeParts;
  G: TGroupResult;
begin
  if HandleNew(Verb, A, Result) or HandleLong(Verb, A, Result) or
    HandlePost(Verb, A, Result) then
    Exit;
  Result := 'None';
  case Verb of
    'to':
      begin
        Output := TBytesIO.Create;
        try
          HandleLong(A[0], Copy(A, 1, MaxInt), Result);
          Result := Result + ' ' + PythonReprBytes(TextOf(Output.GetValue));
        finally
          FreeAndNil(Output);
        end;
      end;
    'about': Result := About;
    'getwelcome': Result := PythonReprStr(Client.GetWelcome);
    'getcapabilities': Result := CapsRepr(Client.GetCapabilities);
    'debug': Client.SetDebuglevel(StrToInt(A[0]));
    'exit':
      begin
        Client.CloseWithQuit;
        Result := 'closed';
      end;
    'login': Client.Login(KitArg(A, 0), KitArg(A, 1), KitArg(A, 2) <> '');
    'signedin': Client.Authenticated := True;
    'tls': Client.StartTls(ContextOf(KitArg(A, 0)));
    'descriptions':
      begin
        Client.Descriptions(A[0], Resp, Names, Texts);
        Result := PairText(Resp, DescsRepr(Names, Texts));
      end;
    'description': Result := PythonReprStr(Client.Description(A[0]));
    'group':
      begin
        G := Client.Group(A[0]);
        Result := Format('(%s, %d, %d, %d, %s)', [PythonReprStr(G.Resp),
          G.Count, G.First, G.Last, PythonReprStr(G.Name)]);
      end;
    'stat': Result := StatRepr(Client.Stat(KitArg(A, 0)));
    'next': Result := StatRepr(Client.Next);
    'last': Result := StatRepr(Client.Last);
    'slave': Result := PythonReprStr(Client.Slave);
    'quit': Result := PythonReprStr(Client.Quit);
    'date':
      begin
        D := Client.Date(Resp);
        Result := PythonReprStr(Resp) + ' ' + DateText(D);
      end;
  else
    Result := 'unknown verb';
  end;
end;

function ErrorText(E: Exception): string;
begin
  Result := '';
  if E is ECodecsLookupError then
    Result := 'LookupError: ' + E.Message
  else if E is ECodecsUnicodeDecodeError then
    Result := 'UnicodeDecodeError: ' + E.Message;
end;

procedure RunGoldens;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  Printer := TPrinter.Create;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  Strict := CreateDefaultContext;
  KitRun(STEPS, @Handle, @ErrorText);
  {$IFDEF UNIX}
  DropHome;
  {$ENDIF}
  Strict.Free;
  Checking.Free;
  Printer.Free;
end;

begin
  PassCount := 0;
  FailCount := 0;
  Acc := '';
  Ctrl := TStringStream.Create('200 news.example.com ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      GR := Cli.Group('misc.test');
      AddLog(Format('group (%s, %d, %d, %d, %s)', [PythonReprStr(GR.Resp), GR.Count, GR.First, GR.Last, PythonReprStr(GR.Name)]));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      SR := Cli.Stat('');
      AddLog('stat ' + StatRepr(SR));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      SR := Cli.Next;
      AddLog('next ' + StatRepr(SR));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      SR := Cli.Last;
      AddLog('last ' + StatRepr(SR));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 news.example.com ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'sent 4341504142494c49544945530d0a47524f5550206d6973632e746573740d0a535441540d0a4e4558540d0a4c4153540d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('201 posting not allowed' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      GR := Cli.Group('misc.test');
      AddLog(Format('group (%s, %d, %d, %d, %s)', [PythonReprStr(GR.Resp), GR.Count, GR.First, GR.Last, PythonReprStr(GR.Name)]));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''201 posting not allowed'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'sent 4341504142494c49544945530d0a47524f5550206d6973632e746573740d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '211 15 1 15 misc.test' + Chr(13) + '' + Chr(10) + '223 3 <abc@x> article retrieved' + Chr(13) + '' + Chr(10) + '221 3 <abc@x>' + Chr(13) + '' + Chr(10) + 'Subject: hi' + Chr(13) + '' + Chr(10) + 'From: a@b' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '222 3 <abc@x>' + Chr(13) + '' + Chr(10) + 'body line' + Chr(13) + '' + Chr(10) + '..dotstuffed' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '220 3 <abc@x> article follows' + Chr(13) + '' + Chr(10) + 'Subject: hi' + Chr(13) + '' + Chr(10) + 'From: a@b' + Chr(13) + '' + Chr(10) + '' + Chr(13) + '' + Chr(10) + 'full body' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      GR := Cli.Group('misc.test');
      AddLog(Format('group (%s, %d, %d, %d, %s)', [PythonReprStr(GR.Resp), GR.Count, GR.First, GR.Last, PythonReprStr(GR.Name)]));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      SR := Cli.Stat('3');
      AddLog('stat ' + StatRepr(SR));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AI := Cli.Head('3');
      AddLog('head ' + ArtRepr(AI));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AI := Cli.Body('3');
      AddLog('body ' + ArtRepr(AI));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AI := Cli.Article('3');
      AddLog('article ' + ArtRepr(AI));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'group (''211 15 1 15 misc.test'', 15, 1, 15, ''misc.test'')' + Chr(10) + 'stat (''223 3 <abc@x> article retrieved'', 3, ''<abc@x>'')' + Chr(10) + 'head (''221 3 <abc@x>'', ArticleInfo(number=3, message_id=''<abc@x>'', lines=[b''Subject: hi'', b''From: a@b'']))' + Chr(10) + 'body (''222 3 <abc@x>'', ArticleInfo(number=3, message_id=''<abc@x>'', lines=[b''body line'', b''.dotstuffed'']))' + Chr(10) + 'article (''220 3 <abc@x> article follows'', ArticleInfo(number=3, message_id=''<abc@x>'', lines=[b''Subject: hi'', b''From: a@b'', b'''', b''full body'']))' + Chr(10) + 'sent 4341504142494c49544945530d0a47524f5550206d6973632e746573740d0a5354415420330d0a4845414420330d0a424f445920330d0a41525449434c4520330d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '215 list of newsgroups follows' + Chr(13) + '' + Chr(10) + 'misc.test 100 1 y' + Chr(13) + '' + Chr(10) + 'comp.lang.pascal 50 10 n' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '215 newsgroups follow' + Chr(13) + '' + Chr(10) + 'misc.test 000000 000000 y' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '230 list of newsgroup descriptions follows' + Chr(13) + '' + Chr(10) + 'misc.test Test group description' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      GroupList := Cli.ListGroups(Resp, '');
      AddLog('list ' + GroupListRepr(Resp, GroupList));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      GroupList := Cli.NewGroupsAt(2024, 1, 2, 3, 4, 5, Resp);
      AddLog('newgroups ' + GroupListRepr(Resp, GroupList));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('desc ' + PythonReprStr(Cli.Description('misc.test')));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'list (''215 list of newsgroups follows'', [GroupInfo(group=''misc.test'', last=''100'', first=''1'', flag=''y''), GroupInfo(group=''comp.lang.pascal'', last=''50'', first=''10'', flag=''n'')])' + Chr(10) + 'newgroups (''215 newsgroups follow'', [GroupInfo(group=''misc.test'', last=''000000'', first=''000000'', flag=''y'')])' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'sent 4341504142494c49544945530d0a4c4953540d0a4e455747524f555053203230323430313032203033303430350d0a4c495354204e45575347524f555053206d6973632e746573740d0a58475449544c45206d6973632e746573740d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 1' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '231 new groups follow' + Chr(13) + '' + Chr(10) + 'misc.test 100 1 y' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      GroupList := Cli.NewGroupsAt(2024, 1, 2, 3, 4, 5, Resp);
      AddLog('newgroups ' + GroupListRepr(Resp, GroupList));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=1 impl=None caps=[(''VERSION'', [''1''])]' + Chr(10) + 'newgroups (''231 new groups follow'', [GroupInfo(group=''misc.test'', last=''100'', first=''1'', flag=''y'')])' + Chr(10) + 'sent 4341504142494c49544945530d0a4e455747524f55505320323430313032203033303430350d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '224 Overview information follows' + Chr(13) + '' + Chr(10) + '1' + Chr(9) + 'Subj one' + Chr(9) + 'Alice <a@x>' + Chr(9) + 'Mon, 01 Jan 2024 10:00:00 +0000' + Chr(9) + '<m1@x>' + Chr(9) + 'Ref1' + Chr(9) + '123' + Chr(9) + '9' + Chr(9) + 'Xref: news.misc 1' + Chr(13) + '' + Chr(10) + '2' + Chr(9) + 'Subj two' + Chr(9) + 'Bob <b@x>' + Chr(9) + 'Tue, 02 Jan 2024 11:00:00 +0000' + Chr(9) + '<m2@x>' + Chr(9) + '' + Chr(9) + '456' + Chr(9) + '12' + Chr(9) + 'Xref: news.misc 2' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '215 Order of fields in overview database follows' + Chr(13) + '' + Chr(10) + 'Subject:' + Chr(13) + '' + Chr(10) + 'From:' + Chr(13) + '' + Chr(10) + 'Date:' + Chr(13) + '' + Chr(10) + 'Message-ID:' + Chr(13) + '' + Chr(10) + 'References:' + Chr(13) + '' + Chr(10) + ':bytes' + Chr(13) + '' + Chr(10) + ':lines' + Chr(13) + '' + Chr(10) + 'Xref:full' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Ovs := Cli.Xover(1, 2, Resp);
      AddLog('xover ' + PythonReprStr(Resp) + ' ' + OverviewRepr(Ovs));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'xover ''224 Overview information follows'' [(1, [('':bytes'', ''123''), ('':lines'', ''9''), (''date'', ''Mon, 01 Jan 2024 10:00:00 +0000''), (''from'', ''Alice <a@x>''), (''message-id'', ''<m1@x>''), (''references'', ''Ref1''), (''subject'', ''Subj one''), (''xref'', ''news.misc 1'')]), (2, [('':bytes'', ''456''), ('':lines'', ''12''), (''date'', ''Tue, 02 Jan 2024 11:00:00 +0000''), (''from'', ''Bob <b@x>''), (''message-id'', ''<m2@x>''), (''references'', ''''), (''subject'', ''Subj two''), (''xref'', ''news.misc 2'')])]' + Chr(10) + 'sent 4341504142494c49544945530d0a584f56455220312d320d0a4c495354204f564552564945572e464d540d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '224 Overview information follows' + Chr(13) + '' + Chr(10) + '5' + Chr(9) + 'S5' + Chr(9) + 'F5' + Chr(9) + 'D5' + Chr(9) + '<m5>' + Chr(9) + '' + Chr(9) + '10' + Chr(9) + '1' + Chr(9) + 'Xref: x 5' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '215 Order of fields in overview database follows' + Chr(13) + '' + Chr(10) + 'Subject:' + Chr(13) + '' + Chr(10) + 'From:' + Chr(13) + '' + Chr(10) + 'Date:' + Chr(13) + '' + Chr(10) + 'Message-ID:' + Chr(13) + '' + Chr(10) + 'References:' + Chr(13) + '' + Chr(10) + ':bytes' + Chr(13) + '' + Chr(10) + ':lines' + Chr(13) + '' + Chr(10) + 'Xref:full' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Ovs := Cli.OverRange(5, -1, Resp);
      AddLog('over ' + OverviewRepr(Ovs));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'over [(5, [('':bytes'', ''10''), ('':lines'', ''1''), (''date'', ''D5''), (''from'', ''F5''), (''message-id'', ''<m5>''), (''references'', ''''), (''subject'', ''S5''), (''xref'', ''x 5'')])]' + Chr(10) + 'sent 4341504142494c49544945530d0a4f56455220352d0d0a4c495354204f564552564945572e464d540d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '221 1 5 <m5@x>' + Chr(13) + '' + Chr(10) + '5 not-a-number' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Cli.Xhdr('subject', '1-5', Resp, Nums, Vals);
      AddLog('xhdr ' + XhdrRepr(Resp, Nums, Vals));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'xhdr (''221 1 5 <m5@x>'', [(''5'', ''not-a-number'')])' + Chr(10) + 'sent 4341504142494c49544945530d0a58484452207375626a65637420312d350d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '500 Unknown command' + Chr(13) + '' + Chr(10) + '111 20240102030405' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Parts := Cli.Date(Resp);
      AddLog('date ' + DateRepr(Resp, Parts));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=1 impl=None caps=[]' + Chr(10) + 'date (''111 20240102030405'', datetime.datetime(2024, 1, 2, 3, 4, 5))' + Chr(10) + 'sent 4341504142494c49544945530d0a444154450d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '340 Send it in, then end with dot' + Chr(13) + '' + Chr(10) + '240 Article posted OK' + Chr(13) + '' + Chr(10) + '435 Article not wanted - do not send it' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('post ' + PythonReprStr(Cli.Post(['Subject: x','','.dotline','last'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      AddLog('ihave ' + PythonReprStr(Cli.Ihave('<m9@x>', ['data'])));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'post ''240 Article posted OK''' + Chr(10) + 'ERR NNTPTemporaryError 435 Article not wanted - do not send it' + Chr(10) + 'sent 4341504142494c49544945530d0a504f53540d0a5375626a6563743a20780d0a0d0a2e2e646f746c696e650d0a6c6173740d0a2e0d0a4948415645203c6d3940783e0d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '381 Password required' + Chr(13) + '' + Chr(10) + '281 Authentication accepted' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), 'bob', 'secret', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'ERR EOFError ');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '350 Password required' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Cli.Login('bob', 'secret');
      AddLog('login ok');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'ERR EOFError ' + Chr(10) + 'sent 4341504142494c49544945530d0a61757468696e666f207573657220626f620d0a4341504142494c49544945530d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('480 Authentication required' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 1' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', True);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'ERR NNTPTemporaryError 480 Authentication required');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '202 Slave status accepted' + Chr(13) + '' + Chr(10) + '100 Help text follows' + Chr(13) + '' + Chr(10) + 'GROUP to select a newsgroup' + Chr(13) + '' + Chr(10) + 'ARTICLE to fetch an article' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('slave ' + PythonReprStr(Cli.Slave));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    try
      Lines := Cli.Help(Resp);
      AddLog('help (' + PythonReprStr(Resp) + ', ' + ReprStrList(Lines) + ')');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'slave ''202 Slave status accepted''' + Chr(10) + 'help (''100 Help text follows'', [''GROUP to select a newsgroup'', ''ARTICLE to fetch an article''])' + Chr(10) + 'sent 4341504142494c49544945530d0a534c4156450d0a48454c500d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + Chr(13) + '' + Chr(10) + '101 Capability list follows' + Chr(13) + '' + Chr(10) + 'VERSION 2' + Chr(13) + '' + Chr(10) + 'IMPLEMENTATION TestServer 1.0' + Chr(13) + '' + Chr(10) + 'OVER' + Chr(13) + '' + Chr(10) + 'XOVER' + Chr(13) + '' + Chr(10) + 'HDR' + Chr(13) + '' + Chr(10) + '.' + Chr(13) + '' + Chr(10) + '205 Connection closing' + Chr(13) + '' + Chr(10) + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome) + Format(' ver=%d impl=%s caps=%s', [Cli.NntpVersion, ImplRepr(Cli), CapsSortedRepr(Cli)]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      AddLog('quit ' + PythonReprStr(Cli.Quit));
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready'' ver=2 impl=''TestServer 1.0'' caps=[(''HDR'', []), (''IMPLEMENTATION'', [''TestServer'', ''1.0'']), (''OVER'', []), (''VERSION'', [''2'']), (''XOVER'', [])]' + Chr(10) + 'quit ''205 Connection closing''' + Chr(10) + 'sent 4341504142494c49544945530d0a515549540d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;

  { Deviation case: a stream that is no socket cannot be wrapped,
    with another error number on Windows. }
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + #13#10 + '101 Capability list follows' + #13#10 + 'VERSION 2' + #13#10 + '.' + #13#10 + '382 Ready to start TLS' + #13#10 + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Cli.StartTls;
      AddLog('starttls');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready''' + Chr(10) + 'ERR OSError' + Chr(10) + 'sent 4341504142494c49544945530d0a5354415254544c530d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  { without a user and with usenetrc=False }
  Acc := '';
  Ctrl := TStringStream.Create('200 ready' + #13#10 + '101 Capability list follows' + #13#10 + 'VERSION 2' + #13#10 + '.' + #13#10 + '');
  SentStream := TStringStream.Create('');
  CliOK := False;
  try
    Cli := TNntpClient.Create(TRecStream.Create(Ctrl, SentStream), '', '', False);
    CliOK := True;
    AddLog('welcome ' + PythonReprStr(Cli.Welcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  if CliOK then
  begin
    try
      Cli.Login('', '', False);
      AddLog('login ok');
    except on E: Exception do AddLog('ERR ' + ErrCat(E));
    end;
    AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  end;
  Chk(Acc, 'welcome ''200 ready''' + Chr(10) + 'ERR ValueError At least one of `user` and `usenetrc` must be specified' + Chr(10) + 'sent 4341504142494c49544945530d0a');
  if CliOK then
  begin
    try Cli.Close; except on E: Exception do ; end;
    Cli.Free;
  end;
  Ctrl.Free;
  SentStream.Free;
  RunGoldens;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
