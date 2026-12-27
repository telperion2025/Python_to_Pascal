unit Telnetlib;

{ Telnetlib - Free Pascal port of Python's telnetlib module.

  Translated from CPython 3.12 Lib/telnetlib.py: the class Telnet, a
  telnet client over a socket. The unit TelnetX has the protocol without
  the connection, for either side.

  Adaptations:
  - Telnet() is TTelnet.Create; Telnet(host, port, timeout) and open are
    Create and Open with the same arguments.
  - Bytes are strings. The constants are numbers with the prefixes TELNET_
    (characters of the protocol) and TELOPT_ (options).
  - write is Write, for bytes only, as in Python. The timeout of ReadUntil
    and Expect is optional; TimeoutNone stands for None.
  - Expect gives the index and the text, and the groups of the match in a
    record. The patterns are texts with one character for each byte, as
    bytes patterns are; Flags is a combination of the RE_ constants of the
    unit Re.
  - interact shows what comes as it is, Python only shows ASCII. On
    Windows a thread reads the standard input as in Python, but the thread
    that calls does the rest. MtInteract is the same, so listener, which
    helps mt_interact, is not there.
  - __exit__ is Close. DEBUGLEVEL is TelnetDebugLevel.
  - What the debug level prints goes to OnDebug, or to the standard output
    without one.
  - The deprecation warning and test() are not there. Bytes are strings in
    the audit events, too. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyAudit, SocketX;

const
  TELNET_PORT = 23;

  { protocol characters }
  TELNET_IAC = 255;                { interpret as command }
  TELNET_DONT = 254;
  TELNET_DO = 253;
  TELNET_WONT = 252;
  TELNET_WILL = 251;
  TELNET_NULL = 0;
  TELNET_SE = 240;                 { subnegotiation end }
  TELNET_NOP = 241;                { no operation }
  TELNET_DM = 242;                 { data mark }
  TELNET_BRK = 243;                { break }
  TELNET_IP = 244;                 { interrupt process }
  TELNET_AO = 245;                 { abort output }
  TELNET_AYT = 246;                { are you there }
  TELNET_EC = 247;                 { erase character }
  TELNET_EL = 248;                 { erase line }
  TELNET_GA = 249;                 { go ahead }
  TELNET_SB = 250;                 { subnegotiation begin }

  { protocol options, from arpa/telnet.h }
  TELOPT_BINARY = 0;               { 8-bit data path }
  TELOPT_ECHO = 1;
  TELOPT_RCP = 2;                  { prepare to reconnect }
  TELOPT_SGA = 3;                  { suppress go ahead }
  TELOPT_NAMS = 4;                 { approximate message size }
  TELOPT_STATUS = 5;               { give status }
  TELOPT_TM = 6;                   { timing mark }
  TELOPT_RCTE = 7;                 { remote controlled transmission and echo }
  TELOPT_NAOL = 8;                 { negotiate about output line width }
  TELOPT_NAOP = 9;                 { negotiate about output page size }
  TELOPT_NAOCRD = 10;              { negotiate about CR disposition }
  TELOPT_NAOHTS = 11;              { negotiate about horizontal tabstops }
  TELOPT_NAOHTD = 12;              { negotiate about horizontal tab disposition }
  TELOPT_NAOFFD = 13;              { negotiate about formfeed disposition }
  TELOPT_NAOVTS = 14;              { negotiate about vertical tab stops }
  TELOPT_NAOVTD = 15;              { negotiate about vertical tab disposition }
  TELOPT_NAOLFD = 16;              { negotiate about output LF disposition }
  TELOPT_XASCII = 17;              { extended ascii character set }
  TELOPT_LOGOUT = 18;              { force logout }
  TELOPT_BM = 19;                  { byte macro }
  TELOPT_DET = 20;                 { data entry terminal }
  TELOPT_SUPDUP = 21;              { supdup protocol }
  TELOPT_SUPDUPOUTPUT = 22;        { supdup output }
  TELOPT_SNDLOC = 23;              { send location }
  TELOPT_TTYPE = 24;               { terminal type }
  TELOPT_EOR = 25;                 { end or record }
  TELOPT_TUID = 26;                { TACACS user identification }
  TELOPT_OUTMRK = 27;              { output marking }
  TELOPT_TTYLOC = 28;              { terminal location number }
  TELOPT_VT3270REGIME = 29;        { 3270 regime }
  TELOPT_X3PAD = 30;               { X.3 PAD }
  TELOPT_NAWS = 31;                { window size }
  TELOPT_TSPEED = 32;              { terminal speed }
  TELOPT_LFLOW = 33;               { remote flow control }
  TELOPT_LINEMODE = 34;            { linemode option }
  TELOPT_XDISPLOC = 35;            { X Display Location }
  TELOPT_OLD_ENVIRON = 36;         { old environment variables }
  TELOPT_AUTHENTICATION = 37;      { authenticate }
  TELOPT_ENCRYPT = 38;             { encryption option }
  TELOPT_NEW_ENVIRON = 39;         { new environment variables }
  { from http://www.iana.org/assignments/telnet-options }
  TELOPT_TN3270E = 40;
  TELOPT_XAUTH = 41;
  TELOPT_CHARSET = 42;
  TELOPT_RSP = 43;                 { remote serial port }
  TELOPT_COM_PORT_OPTION = 44;     { com port control option }
  TELOPT_SUPPRESS_LOCAL_ECHO = 45; { suppress local echo }
  TELOPT_TLS = 46;                 { start TLS }
  TELOPT_KERMIT = 47;
  TELOPT_SEND_URL = 48;
  TELOPT_FORWARD_X = 49;
  TELOPT_PRAGMA_LOGON = 138;
  TELOPT_SSPI_LOGON = 139;
  TELOPT_PRAGMA_HEARTBEAT = 140;
  TELOPT_EXOPL = 255;              { extended-options-list }
  TELOPT_NOOPT = 0;

type
  { gets each option that comes; Option is TELOPT_NOOPT when there is none.
    No other action is done then. }
  TTelnetOptionCallback = procedure(Sock: TPySocket; Command, Option: Byte)
    of object;
  TTelnetDebugEvent = procedure(const Line: string) of object;

  { a match of Expect }
  TTelnetMatch = record
    { the match and its groups, '' for one that does not take part }
    Groups: TStringArray;
    { where they are in Text from 0, or -1 }
    Starts, Ends: array of Integer;
    { the pattern that matches, or -1 }
    Index: Integer;
    { what was read, up to the end of the match }
    Text: string;
  end;

  { telnetlib.Telnet }
  TTelnet = class
  private
    FHost: string;
    FPort: Integer;
    FSock: TPySocket;
    FDebugLevel: Integer;
    FOnDebug: TTelnetDebugEvent;
    FOptionCallback: TTelnetOptionCallback;
    FRawQ: string;
    FRawPos: Integer;            { bytes of FRawQ already taken }
    FCookedQ, FSbDataQ: string;
    FIacSeq: string;             { an IAC sequence that is not complete }
    FInSb, FEof: Boolean;
    procedure Msg(const Text: string);
    procedure CheckSock(const Attribute: string);
    procedure NeedFileno;
    function FromCooked(Count: Integer): string;
    procedure ProcessRawQ;
    function RawQGetChar(out C: Char): Boolean;
    procedure FillRawQ;
    function SockAvail: Boolean;
    function WaitFor(const Timeout: Double): Boolean;
    { shows what has come; False at the end }
    function ShowEager: Boolean;
  protected
    { where Interact writes }
    procedure Show(const Text: string); virtual;
  public
    { not connected }
    constructor Create;
    constructor Create(const AHost: string; APort: Integer = 0;
      const Timeout: Double = TimeoutDefault);
    destructor Destroy; override;
    { don't reopen an already connected instance }
    procedure Open(const AHost: string; APort: Integer = 0;
      const Timeout: Double = TimeoutDefault);
    procedure Close;
    procedure SetDebuglevel(Level: Integer);
    function GetSocket: TPySocket;
    function Fileno: Integer;
    { doubles any IAC characters }
    procedure Write(const Buffer: string);
    { up to Match, or what there is after the timeout }
    function ReadUntil(const Match: string;
      const Timeout: Double = TimeoutNone): string;
    function ReadAll: string;
    { at least one byte, '' at the end }
    function ReadSome: string;
    { everything that is possible without blocking }
    function ReadVeryEager: string;
    { what is readily available }
    function ReadEager: string;
    { what is already in the queues }
    function ReadLazy: string;
    function ReadVeryLazy: string;
    { the data between SB and SE }
    function ReadSbData: string;
    procedure SetOptionNegotiationCallback(Callback: TTelnetOptionCallback);
    { reads until one of the patterns matches; its index }
    function Expect(const Patterns: array of string; out Match: TTelnetMatch;
      const Timeout: Double = TimeoutNone; Flags: Integer = 0): Integer;
    function Expect(const Patterns: array of string; out Text: string;
      const Timeout: Double = TimeoutNone; Flags: Integer = 0): Integer;
    { a very dumb telnet client on the standard input and output }
    procedure Interact;
    { mt_interact }
    procedure MtInteract;
    property Host: string read FHost;
    property Port: Integer read FPort;
    property Sock: TPySocket read FSock;
    property Eof: Boolean read FEof;
    property OnDebug: TTelnetDebugEvent read FOnDebug write FOnDebug;
  end;

var
  { the debug level of new clients }
  TelnetDebugLevel: Integer = 0;

implementation

uses
  {$IFDEF UNIX} BaseUnix, {$ENDIF} {$IFDEF WINDOWS} Windows, {$ENDIF}
  StringX, Selectors, Re;

{ poll() has no limit on descriptor numbers; Windows only has select() }
type
  TReadSelector = {$IFDEF UNIX} TPollSelector {$ELSE} TSelectSelector
    {$ENDIF};

{ the bytes as a string }
function StrOf(const Data: TByteArray): string;
begin
  Result := '';
  SetString(Result, PAnsiChar(Data), Length(Data));
end;

{ for timeouts, as the time of day can be changed }
{ time.monotonic() }
function MonotonicTime: Double;
begin
  Result := GetTickCount64 / 1000;
end;

{ whether one of the descriptors is ready to be read; First and Second tell
  which. Second is not asked if it is negative. }
function WaitReadable(FirstFd, SecondFd: Integer; const Timeout: Double;
  out First, Second: Boolean): Boolean;
var
  Selector: TReadSelector;
  Ready: TSelectorReadyArray;
  I: Integer;
begin
  First := False;
  Second := False;
  { a new selector for each wait, as telnetlib does it }
  Selector := TReadSelector.Create;
  try
    Selector.RegisterFd(FirstFd, EVENT_READ);
    if SecondFd >= 0 then
      Selector.RegisterFd(SecondFd, EVENT_READ);
    if Timeout = TimeoutNone then
      Ready := Selector.SelectNone
    else
      Ready := Selector.SelectTimeout(Timeout);
    for I := 0 to High(Ready) do
      if Ready[I].Key.Fd = FirstFd then
        First := True
      else
        Second := True;
  finally
    Selector.Free;
  end;
  Result := First or Second;
end;

{ the unit follows telnetlib.py, which Python 3.13 no longer has }
{ ---- the connection ---- }

constructor TTelnet.Create;
begin
  inherited Create;
  FDebugLevel := TelnetDebugLevel;
end;

constructor TTelnet.Create(const AHost: string; APort: Integer;
  const Timeout: Double);
begin
  Create;
  Open(AHost, APort, Timeout);
end;

destructor TTelnet.Destroy;
begin
  { the socket is closed with the object }
  try
    Close;
  except
    on E: EPyOSError do
      { a destructor does not raise };
  end;
  inherited Destroy;
end;

procedure TTelnet.Open(const AHost: string; APort: Integer;
  const Timeout: Double);
var
  NewSock: TPySocket;
begin
  { a client can be opened again after a close }
  FEof := False;
  if APort = 0 then
    APort := TELNET_PORT;
  FHost := AHost;
  FPort := APort;
  PyAudit.AuditEvent('telnetlib.Telnet.open', [Self, FHost, FPort]);
  { connect first, so that a failure leaves the old socket alone }
  NewSock := CreateConnection(FHost, FPort, Timeout);
  FSock.Free;
  FSock := NewSock;
end;

procedure TTelnet.Close;
var
  Was: TPySocket;
begin
  { forget the socket before closing it, as an error may happen there }
  Was := FSock;
  FSock := nil;
  FEof := True;
  FIacSeq := '';
  FInSb := False;
  if Was <> nil then
    try
      Was.Close;
    finally
      Was.Free;
    end;
end;

{ a debugging message, if the debug level asks for it }
procedure TTelnet.Msg(const Text: string);
var
  Line, Name: string;
begin
  if FDebugLevel <= 0 then
    Exit;
  Name := FHost;
  if Name = '' then
    Name := 'None';
  Line := Format('Telnet(%s,%d): %s', [Name, FPort, Text]);
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(Line);
    Flush(System.Output);
  end;
end;

procedure TTelnet.SetDebuglevel(Level: Integer);
begin
  FDebugLevel := Level;
end;

function TTelnet.GetSocket: TPySocket;
begin
  Result := FSock;
end;

{ an operation without a connection fails as None does in Python }
procedure TTelnet.CheckSock(const Attribute: string);
begin
  if FSock = nil then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      PythonReprStr(Attribute));
end;

function TTelnet.Fileno: Integer;
begin
  CheckSock('fileno');
  Result := FSock.Fileno;
end;

{ what a selector says to a client without a connection }
procedure TTelnet.NeedFileno;
begin
  if (FSock = nil) or (FSock.Fileno < 0) then
    raise EPyValueError.Create('Invalid file object');
end;

function TTelnet.WaitFor(const Timeout: Double): Boolean;
var
  First, Second: Boolean;
begin
  NeedFileno;
  Result := WaitReadable(FSock.Fileno, -1, Timeout, First, Second);
end;

function TTelnet.SockAvail: Boolean;
begin
  Result := WaitFor(0);
end;

{ a byte 255 in the data is doubled }
procedure TTelnet.Write(const Buffer: string);
var
  Data: string;
begin
  Data := StringReplace(Buffer, Chr(TELNET_IAC),
    Chr(TELNET_IAC) + Chr(TELNET_IAC), [rfReplaceAll]);
  PyAudit.AuditEvent('telnetlib.Telnet.write', [Self, Data]);
  Msg('send ' + PythonReprBytes(Data));
  CheckSock('sendall');
  FSock.SendAllStr(Data);
end;

{ ---- the queues ---- }

{ one byte from the raw queue; False at the end of the connection }
function TTelnet.RawQGetChar(out C: Char): Boolean;
begin
  C := #0;
  if FRawQ = '' then
  begin
    FillRawQ;
    if FEof then
      Exit(False);
  end;
  Inc(FRawPos);
  C := FRawQ[FRawPos];
  { the queue has been used up: start it again }
  if FRawPos >= Length(FRawQ) then
  begin
    FRawQ := '';
    FRawPos := 0;
  end;
  Result := True;
end;

{ exactly one recv() }
procedure TTelnet.FillRawQ;
var
  Buf: string;
begin
  { the same here, so that the queue does not grow }
  if FRawPos >= Length(FRawQ) then
  begin
    FRawQ := '';
    FRawPos := 0;
  end;
  CheckSock('recv');
  Buf := StrOf(FSock.Recv(50));
  Msg('recv ' + PythonReprBytes(Buf));
  { an empty answer means that the other side has closed }
  FEof := Buf = '';
  FRawQ := FRawQ + Buf;
end;

{ Transfers from the raw to the cooked queue. Doesn't block unless in the
  midst of an IAC sequence. }
procedure TTelnet.ProcessRawQ;
const
  Verbs: array[TELNET_WILL..TELNET_DONT] of string = ('WILL', 'WONT', 'DO',
    'DONT');
var
  Buf: array[Boolean] of string;
  C, Cmd, Answer: Char;
begin
  { plain data and the data of a subnegotiation, kept apart }
  Buf[False] := '';
  Buf[True] := '';
  while FRawQ <> '' do
  begin
    if not RawQGetChar(C) then
    begin
      { Reset on EOF }
      FIacSeq := '';
      FInSb := False;
      Break;
    end;
    { how much of a command has been read }
    case Length(FIacSeq) of
      0:
        case Ord(C) of
          { NUL and XON are not data }
          TELNET_NULL, 17: ;
          TELNET_IAC: FIacSeq := C;
        else
          Buf[FInSb] := Buf[FInSb] + C;
        end;
      1:
        { 'IAC: IAC CMD [OPTION only for WILL/WONT/DO/DONT]' }
        if Ord(C) in [TELNET_WILL..TELNET_DONT] then
          FIacSeq := FIacSeq + C
        else
        begin
          FIacSeq := '';
          if Ord(C) = TELNET_IAC then
            Buf[FInSb] := Buf[FInSb] + C
          else
          begin
            if Ord(C) = TELNET_SB then
            begin
              { SB ... SE start. }
              FInSb := True;
              FSbDataQ := '';
            end
            else if Ord(C) = TELNET_SE then
            begin
              FInSb := False;
              FSbDataQ := FSbDataQ + Buf[True];
              Buf[True] := '';
            end;
            { The callback is supposed to look into the data of SB. We
              can't offer automatic processing of suboptions. Alas, we
              should not get any unless we did a WILL/DO before. }
            { the program can handle the options itself }
            if Assigned(FOptionCallback) then
              FOptionCallback(FSock, Ord(C), TELOPT_NOOPT)
            else
              Msg(Format('IAC %d not recognized', [Ord(C)]));
          end;
        end;
    { the third byte is the option }
    else
      Cmd := FIacSeq[2];
      FIacSeq := '';
      Msg(Format('IAC %s %d', [Verbs[Ord(Cmd)], Ord(C)]));
      if Assigned(FOptionCallback) then
        FOptionCallback(FSock, Ord(Cmd), Ord(C))
      else
      begin
        { without a callback each option is refused }
        Answer := Chr(TELNET_DONT);
        if Ord(Cmd) in [TELNET_DO, TELNET_DONT] then
          Answer := Chr(TELNET_WONT);
        CheckSock('sendall');
        FSock.SendAllStr(Chr(TELNET_IAC) + Answer + C);
      end;
    end;
  end;
  FCookedQ := FCookedQ + Buf[False];
  FSbDataQ := FSbDataQ + Buf[True];
end;

{ takes up to Count bytes off the front }
function TTelnet.FromCooked(Count: Integer): string;
begin
  Result := Copy(FCookedQ, 1, Count);
  Delete(FCookedQ, 1, Count);
end;

{ ---- reading ---- }

{ up to and including Match, or what there is when time runs out }
function TTelnet.ReadUntil(const Match: string; const Timeout: Double):
  string;
var
  P, From: Integer;
  Remaining, Deadline: Double;

  { P is where the match starts }
  function Find(Start: Integer): Boolean;
  begin
    if Match = '' then
      Exit(True);
    P := Pos(Match, FCookedQ, Start);
    Result := P > 0;
  end;

begin
  P := 1;
  ProcessRawQ;
  if Find(1) then
    Exit(FromCooked(P + Length(Match) - 1));
  Remaining := Timeout;
  Deadline := MonotonicTime + Timeout;
  NeedFileno;
  while not FEof do
  begin
    if WaitFor(Remaining) then
    begin
      { the match may start in the old data, so go back by its length }
      From := Length(FCookedQ) - Length(Match) + 1;
      if From < 1 then
        From := 1;
      FillRawQ;
      ProcessRawQ;
      if Find(From) then
        Exit(FromCooked(P + Length(Match) - 1));
    end;
    { no timeout: wait until the match or the end }
    if Timeout <> TimeoutNone then
    begin
      Remaining := Deadline - MonotonicTime;
      if Remaining < 0 then
        Break;
    end;
  end;
  Result := ReadVeryLazy;
end;

{ all until the connection is closed }
function TTelnet.ReadAll: string;
begin
  ProcessRawQ;
  while not FEof do
  begin
    FillRawQ;
    ProcessRawQ;
  end;
  Result := FromCooked(MaxInt);
end;

{ waits until there is at least one byte }
function TTelnet.ReadSome: string;
begin
  ProcessRawQ;
  while (FCookedQ = '') and not FEof do
  begin
    FillRawQ;
    ProcessRawQ;
  end;
  Result := FromCooked(MaxInt);
end;

{ what is there without waiting, as much as possible }
function TTelnet.ReadVeryEager: string;
begin
  ProcessRawQ;
  while not FEof and SockAvail do
  begin
    FillRawQ;
    ProcessRawQ;
  end;
  Result := ReadVeryLazy;
end;

{ the same, but stops as soon as there is something }
function TTelnet.ReadEager: string;
begin
  ProcessRawQ;
  while (FCookedQ = '') and not FEof and SockAvail do
  begin
    FillRawQ;
    ProcessRawQ;
  end;
  Result := ReadVeryLazy;
end;

{ only what has been received already }
function TTelnet.ReadLazy: string;
begin
  ProcessRawQ;
  Result := ReadVeryLazy;
end;

{ the cooked queue alone; an error once all is read and closed }
function TTelnet.ReadVeryLazy: string;
begin
  Result := FromCooked(MaxInt);
  if (Result = '') and FEof and (FRawQ = '') then
    raise EPyEOFError.Create('telnet connection closed');
end;

{ the data between SB and SE; it is given only once }
function TTelnet.ReadSbData: string;
begin
  Result := FSbDataQ;
  FSbDataQ := '';
end;

procedure TTelnet.SetOptionNegotiationCallback(
  Callback: TTelnetOptionCallback);
begin
  FOptionCallback := Callback;
end;

{ ---- expect ---- }

{ waits for one of several patterns }
{ the bytes as characters U+0000 to U+00FF, so that a pattern works on
  bytes and its positions count them }
function Widened(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    if C < #$80 then
      { the code points 128 to 255 as two bytes of UTF-8 }
      Result := Result + C
    else
      Result := Result + Chr($C0 or (Ord(C) shr 6)) +
        Chr($80 or (Ord(C) and $3F));
end;

function TTelnet.Expect(const Patterns: array of string;
  out Match: TTelnetMatch; const Timeout: Double; Flags: Integer): Integer;
var
  List: array of TRePattern;
  M: TReMatch;
  I, K, Count: Integer;
  Remaining, Deadline: Double;
  Ready: Boolean;
  Subject: string;
begin
  Match.Groups := nil;
  Match.Starts := nil;
  Match.Ends := nil;
  Match.Index := -1;
  Match.Text := '';
  List := nil;
  SetLength(List, Length(Patterns));
  try
    { classes such as \w mean ASCII only for bytes }
    for I := 0 to High(Patterns) do
      List[I] := TRePattern.Create(Widened(Patterns[I]), Flags or RE_ASCII);
    Remaining := Timeout;
    Deadline := MonotonicTime + Timeout;
    NeedFileno;
    { after each new data all patterns are tried in turn }
    while not FEof do
    begin
      ProcessRawQ;
      Subject := Widened(FCookedQ);
      for I := 0 to High(List) do
      begin
        M := List[I].Search(Subject);
        if M = nil then
          Continue;
        try
          { group 0 is the whole match }
          Count := Length(M.Groups) + 1;
          SetLength(Match.Groups, Count);
          SetLength(Match.Starts, Count);
          SetLength(Match.Ends, Count);
          for K := 0 to Count - 1 do
          begin
            Match.Starts[K] := M.Start(K);
            Match.Ends[K] := M.EndOf(K);
            { a group that took no part has the position -1 }
            if Match.Starts[K] >= 0 then
              Match.Groups[K] := Copy(FCookedQ, Match.Starts[K] + 1,
                Match.Ends[K] - Match.Starts[K]);
          end;
        finally
          M.Free;
        end;
        Match.Index := I;
        { all up to the end of the match is taken }
        Match.Text := FromCooked(Match.Ends[0]);
        Exit(I);
      end;
      if Timeout <> TimeoutNone then
      begin
        Ready := WaitFor(Remaining);
        Remaining := Deadline - MonotonicTime;
        if not Ready then
          if Remaining < 0 then
            Break
          else
            Continue;
      end;
      FillRawQ;
    end;
  finally
    for I := 0 to High(List) do
      List[I].Free;
  end;
  { this raises EOFError itself if there is nothing }
  Match.Text := ReadVeryLazy;
  Result := -1;
end;

function TTelnet.Expect(const Patterns: array of string; out Text: string;
  const Timeout: Double; Flags: Integer): Integer;
var
  Match: TTelnetMatch;
begin
  Result := Expect(Patterns, Match, Timeout, Flags);
  Text := Match.Text;
end;

{ ---- interact ---- }

{ straight to the terminal, without waiting for a line end }
procedure TTelnet.Show(const Text: string);
begin
  System.Write(Text);
  Flush(System.Output);
end;

{ False when the other side has closed the connection }
function TTelnet.ShowEager: Boolean;
var
  Text: string;
begin
  try
    Text := ReadEager;
  except
    on E: EPyEOFError do
    begin
      Show('*** Connection closed by remote host ***' + LineEnding);
      Exit(False);
    end;
  end;
  if Text <> '' then
    Show(Text);
  Result := True;
end;

procedure TTelnet.MtInteract;
begin
  Interact;
end;

{ takes the first line out of Text; the rest too if Final }
function TakeLine(var Text: string; Final: Boolean; out Line: string):
  Boolean;
var
  P: Integer;
begin
  P := Pos(#10, Text);
  if (P = 0) and Final then
    P := Length(Text);
  Line := Copy(Text, 1, P);
  Delete(Text, 1, P);
  Result := Line <> '';
end;

{ connects the terminal with the connection until one of them ends }
{$IFDEF UNIX}
procedure TTelnet.Interact;
var
  FromSock, FromInput: Boolean;
  Text, Line: string;
  Buf: array[0..4095] of Char;
  Count: TSsize;
begin
  Text := '';
  Line := '';
  Buf[0] := #0;
  NeedFileno;
  repeat
    { wait for either side without a timeout }
    WaitReadable(FSock.Fileno, StdInputHandle, TimeoutNone, FromSock,
      FromInput);
    if FromSock and not ShowEager then
      Exit;
    if not FromInput then
      Continue;
    Count := FpRead(StdInputHandle, Buf[0], SizeOf(Buf));
    if Count > 0 then
    { only whole lines are sent, as readline() gives them }
    begin
      SetString(Line, @Buf[0], Count);
      Text := Text + Line;
    end;
    while TakeLine(Text, Count <= 0, Line) do
      Write(Line);
    { the end of the input }
    if Count <= 0 then
      Exit;
  until False;
end;
{$ELSE}
type
  { what the thread at the standard input has read. The last of the two
    that need it frees it, because that thread may wait forever. }
  TInputQueue = class
  public
    Lock: TRTLCriticalSection;
    Text: string;
    Final: Boolean;
    Users: LongInt;
    constructor Create;
    destructor Destroy; override;
    procedure Add(const S: string);
    function Take(out Line: string): Boolean;
    function Finished: Boolean;
    procedure Release;
  end;

{ one user is the thread, the other Interact }
constructor TInputQueue.Create;
begin
  inherited Create;
  InitCriticalSection(Lock);
  Users := 2;
end;

destructor TInputQueue.Destroy;
begin
  DoneCriticalSection(Lock);
  inherited Destroy;
end;

{ an empty text marks the end of the input }
procedure TInputQueue.Add(const S: string);
begin
  EnterCriticalSection(Lock);
  if S = '' then
    Final := True;
  Text := Text + S;
  LeaveCriticalSection(Lock);
end;

function TInputQueue.Take(out Line: string): Boolean;
begin
  EnterCriticalSection(Lock);
  Result := TakeLine(Text, Final, Line);
  LeaveCriticalSection(Lock);
end;

function TInputQueue.Finished: Boolean;
begin
  EnterCriticalSection(Lock);
  Result := Final and (Text = '');
  LeaveCriticalSection(Lock);
end;

procedure TInputQueue.Release;
begin
  if InterlockedDecrement(Users) = 0 then
    Free;
end;

function ReadInput(Param: Pointer): PtrInt;
var
  Queue: TInputQueue;
  Buf: array[0..4095] of Char;
  Count: DWORD;
  Data: string;
begin
  Data := '';
  Queue := TInputQueue(Param);
  Buf[0] := #0;
  repeat
    { a read that fails counts as the end }
    Count := 0;
    if not ReadFile(StdInputHandle, Buf[0], SizeOf(Buf), Count, nil) then
      Count := 0;
    SetString(Data, @Buf[0], Count);
    Queue.Add(Data);
  until Count = 0;
  Queue.Release;
  Result := 0;
end;

procedure TTelnet.Interact;
var
  Queue: TInputQueue;
  Line: string;
  Thread: TThreadID;
begin
  { Windows cannot wait on a socket and the console at once }
  NeedFileno;
  Queue := TInputQueue.Create;
  Thread := BeginThread(@ReadInput, Queue);
  { look at the input 50 times a second }
  try
    repeat
      while Queue.Take(Line) do
        { the text mode of Python turns CRLF into LF }
        Write(StringReplace(Line, #13#10, #10, []));
      if Queue.Finished then
        Exit;
      if WaitFor(0.02) and not ShowEager then
        Exit;
    until False;
  finally
    CloseThread(Thread);
    Queue.Release;
  end;
end;
{$ENDIF}

end.
