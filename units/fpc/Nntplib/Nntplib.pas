unit Nntplib;

{ Nntplib - Free Pascal port of Python's nntplib module.

  Translated from CPython 3.12 Lib/nntplib.py: the NNTP client over a
  socket, NNTP_SSL and STARTTLS over the Ssl unit.

  Adaptations:
  - NNTP(host, ...) is TNntpClient.Create with the same arguments in the
    same order. As in Python it connects, reads the greeting and asks for
    the capabilities. NNTP_SSL is TNntpSSLClient. An empty user or
    password stands for None.
  - Create(Stream) talks over any TStream instead, which the client then
    owns.
  - Text is a string of the bytes that came, which is what encoding
    'utf-8' with errors 'surrogateescape' preserves; other encodings are
    not there. The name of a group is made lower case in ASCII letters
    only.
  - The response of a command is the parameter Resp. The parameter file is
    Output, any binary file; the lines are not in the result then.
  - date of newgroups and newnews is given by its parts, or as the texts
    that the command sends.
  - list, over(id), over((start, end)) and over(None) are ListGroups,
    OverId, OverRange and OverCurrent. An end below 1 stands for None.
  - A dictionary of Python (capabilities, descriptions, an overview) is
    given by the lists of its keys and values, in the same order. Missing
    of an overview marks the values that are None.
  - Xhdr gives a line without a number as a pair of the line and an empty
    text.
  - The data of Post and Ihave are the bytes of the article, its lines, or
    a binary file.
  - __exit__ is CloseWithQuit.
  - What the debug levels print goes to OnDebug, or to the standard output
    without one.
  - decode_header is NntpDecodeHeader, with the part of email.header that
    it needs.
  - Text and bytes are the same in the audit events. The deprecation
    warning is not there, nor is the demo that runs as a script. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PyAudit, PyIO, SocketX, Ssl;

type
  { base class of the exceptions }
  ENNTPError = class(EPyError)
  private
    function GetResponse: string;
  public
    function PyName: string; override;
    property Response: string read GetResponse;
  end;
  { unexpected [123]xx reply }
  ENNTPReplyError = class(ENNTPError)
  public
    function PyName: string; override;
  end;
  { 4xx errors }
  ENNTPTemporaryError = class(ENNTPError)
  public
    function PyName: string; override;
  end;
  { 5xx errors }
  ENNTPPermanentError = class(ENNTPError)
  public
    function PyName: string; override;
  end;
  { response does not begin with [1-5] }
  ENNTPProtocolError = class(ENNTPError)
  public
    function PyName: string; override;
  end;
  { error in response data }
  ENNTPDataError = class(ENNTPError)
  public
    function PyName: string; override;
  end;
  { email.errors.HeaderParseError }
  EHeaderParseError = class(EPyError)
  public
    function PyName: string; override;
  end;

const
  { standard ports used by NNTP servers }
  NNTP_PORT = 119;
  NNTP_SSL_PORT = 563;
  { _MAXLINE: RFC 3977 limits a line to 512 characters }
  NntpMaxLine = 2048;

type
  TGroupInfo = record
    Group: string;
    Last: string;
    First: string;
    Flag: string;
  end;
  TGroupInfoArray = array of TGroupInfo;

  TArticleInfo = record
    Resp: string;
    Number: Int64;
    MessageId: string;
    Lines: TStringArray;
  end;

  TOverviewEntry = record
    Number: Int64;
    Keys: TStringArray;
    Values: TStringArray;
    { the value is None }
    Missing: array of Boolean;
  end;
  TOverviewArray = array of TOverviewEntry;

  TNntpCaps = record
    Keys: TStringArray;
    Values: array of TStringArray;
  end;

  TGroupResult = record
    Resp: string;
    Count: Int64;
    First: Int64;
    Last: Int64;
    Name: string;
  end;

  TStatResultN = record
    Resp: string;
    ArtNum: Int64;
    MessageId: string;
  end;

  TDateTimeParts = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
  end;

  TNntpDebugEvent = procedure(const Line: string) of object;

  { nntplib.NNTP }
  TNntpClient = class
  private
    FHost: string;
    FPort: Integer;
    FSock: TPySocket;
    FFile: TBinaryIOBase;       { nil after Close }
    FOwnContext: TSSLContext;
    FDebugging: Integer;
    FOnDebug: TNntpDebugEvent;
    FWelcome: string;
    FVersion: Integer;
    FImplementation: string;
    FCaps: TNntpCaps;
    FCapsLoaded: Boolean;
    FOverviewFmt: TStringArray;
    FReaderModeAfterAuth: Boolean;
    FTlsOn, FAuthenticated: Boolean;
    { also asks for the capabilities again }
    procedure ForgetCapabilities;
    procedure BaseInit(const User, Password: string;
      Readermode, Usenetrc: Boolean);
    procedure Debug(const Line: string);
    procedure CheckOpen;
    procedure PutLine(const Line: string);
    procedure PutCmd(const Line: string);
    function GetLine(StripCrlf: Boolean = True): string;
    function GetResp: string;
    function GetLongResp(out Resp: string; Output: TBinaryIOBase):
      TStringArray;
    function ShortCmd(const Line: string): string;
    function LongCmd(const Line: string; out Resp: string;
      Output: TBinaryIOBase = nil): TStringArray;
    function GetOverviewFmt: TStringArray;
    function StatParse(const Resp: string): TStatResultN;
    function StatCmd(const Line: string): TStatResultN;
    function ArtCmd(const Name, MessageSpec: string;
      Output: TBinaryIOBase): TArticleInfo;
    function Overview(const Line: string; out Resp: string;
      Output: TBinaryIOBase): TOverviewArray;
    function OverName: string;
    procedure BeginPost(const Command: string);
    procedure PostLine(Line: string);
    function EndPost: string;
    function PostStream(const Command: string; Data: TBinaryIOBase): string;
    procedure SetReaderMode;
  protected
    { _create_socket }
    function CreateSocket(const Timeout: Double): TPySocket; virtual;
  public
    constructor Create(const AHost: string; APort: Integer = NNTP_PORT;
      const User: string = ''; const Password: string = '';
      Readermode: Boolean = False; Usenetrc: Boolean = False;
      const Timeout: Double = TimeoutDefault);
    { FPC addition; see the header }
    constructor Create(Stream: TStream; const User: string = '';
      const Password: string = ''; Readermode: Boolean = False;
      Usenetrc: Boolean = False);
    { closes the connection, without QUIT }
    destructor Destroy; override;
    { _close }
    procedure Close;
    { __exit__ }
    procedure CloseWithQuit;
    function GetWelcome: string;
    { what the server said to CAPABILITIES; empty if it does not know it }
    function GetCapabilities: TNntpCaps;
    procedure SetDebuglevel(Level: Integer);
    function Capabilities(out Resp: string): TNntpCaps;
    function NewGroups(const DateStr, TimeStr: string; out Resp: string;
      Output: TBinaryIOBase = nil): TGroupInfoArray;
    function NewGroupsAt(Y, Mo, D, H, Mi, S: Integer; out Resp: string;
      Output: TBinaryIOBase = nil): TGroupInfoArray;
    function NewNews(const Group, DateStr, TimeStr: string;
      out Resp: string; Output: TBinaryIOBase = nil): TStringArray;
    function NewNewsAt(const Group: string; Y, Mo, D, H, Mi, S: Integer;
      out Resp: string; Output: TBinaryIOBase = nil): TStringArray;
    function ListGroups(out Resp: string; const GroupPattern: string = '';
      Output: TBinaryIOBase = nil): TGroupInfoArray;
    function Description(const Group: string): string;
    procedure Descriptions(const GroupPattern: string; out Resp: string;
      out Groups, Descs: TStringArray);
    function Group(const Name: string): TGroupResult;
    function Help(out Resp: string; Output: TBinaryIOBase = nil):
      TStringArray;
    function Stat(const MessageSpec: string = ''): TStatResultN;
    function Next: TStatResultN;
    function Last: TStatResultN;
    function Head(const MessageSpec: string = '';
      Output: TBinaryIOBase = nil): TArticleInfo;
    function Body(const MessageSpec: string = '';
      Output: TBinaryIOBase = nil): TArticleInfo;
    function Article(const MessageSpec: string = '';
      Output: TBinaryIOBase = nil): TArticleInfo;
    function Slave: string;
    procedure Xhdr(const Hdr, Str: string; out Resp: string;
      out Nums, Vals: TStringArray; Output: TBinaryIOBase = nil);
    function Xover(Start, EndNum: Int64; out Resp: string;
      Output: TBinaryIOBase = nil): TOverviewArray;
    function Xover(const Start, EndNum: string; out Resp: string;
      Output: TBinaryIOBase = nil): TOverviewArray;
    function OverRange(Start, EndNum: Int64; out Resp: string;
      Output: TBinaryIOBase = nil): TOverviewArray;
    function OverId(const MessageSpec: string; out Resp: string;
      Output: TBinaryIOBase = nil): TOverviewArray;
    function OverCurrent(out Resp: string; Output: TBinaryIOBase = nil):
      TOverviewArray;
    function Date(out Resp: string): TDateTimeParts;
    function Post(const Data: string): string;
    function Post(const DataLines: TStringArray): string;
    function Post(Data: TBinaryIOBase): string;
    function Ihave(const MessageId, Data: string): string;
    function Ihave(const MessageId: string; const DataLines: TStringArray):
      string;
    function Ihave(const MessageId: string; Data: TBinaryIOBase): string;
    function Quit: string;
    { without a user, looks in ~/.netrc if Usenetrc }
    procedure Login(const User: string = ''; const Password: string = '';
      Usenetrc: Boolean = True);
    { Context nil: one that verifies nothing. A given context stays the
      caller's and must outlive the client. }
    procedure StartTls(Context: TSSLContext = nil);
    property Host: string read FHost;
    property Port: Integer read FPort;
    property Sock: TPySocket read FSock;
    property Welcome: string read FWelcome;
    property NntpVersion: Integer read FVersion;
    { empty for None }
    property NntpImplementation: string read FImplementation;
    { as in Python, nothing sets it: Login does not }
    property Authenticated: Boolean read FAuthenticated
      write FAuthenticated;
    property TlsOn: Boolean read FTlsOn;
    property ReadermodeAfterauth: Boolean read FReaderModeAfterAuth;
    property OnDebug: TNntpDebugEvent read FOnDebug write FOnDebug;
  end;

  { nntplib.NNTP_SSL }
  TNntpSSLClient = class(TNntpClient)
  private
    FContext: TSSLContext;
  protected
    function CreateSocket(const Timeout: Double): TPySocket; override;
  public
    { AContext as for StartTls }
    constructor Create(const AHost: string;
      APort: Integer = NNTP_SSL_PORT; const User: string = '';
      const Password: string = ''; AContext: TSSLContext = nil;
      Readermode: Boolean = False; Usenetrc: Boolean = False;
      const Timeout: Double = TimeoutDefault);
    property Context: TSSLContext read FContext;
  end;

{ the value of a field, '' if it is None or not there }
function OverviewValue(const E: TOverviewEntry; const Field: string):
  string;
function OverviewHasField(const E: TOverviewEntry; const Field: string):
  Boolean;

{ decode_header: Header with its encoded words decoded, in UTF-8 }
function NntpDecodeHeader(const Header: string): string;
{ _parse_overview_fmt }
function NntpParseOverviewFmt(const Lines: TStringArray): TStringArray;
{ _parse_overview }
function NntpParseOverview(const Lines, Fmt: TStringArray): TOverviewArray;
{ _parse_datetime; without a time, DateStr is both }
function NntpParseDateTime(const DateStr: string): TDateTimeParts; overload;
function NntpParseDateTime(DateStr, TimeStr: string): TDateTimeParts;
  overload;
{ _unparse_datetime }
procedure NntpUnparseDateTime(const D: TDateTimeParts; Legacy: Boolean;
  out DateStr, TimeStr: string);

implementation

uses
  StringX, Codecs, Binascii, Netrc;

const
  CRLF = #13#10;
  { response numbers that are followed by additional text }
  LongResponses: array[0..11] of string = (
    '100',   { HELP }
    '101',   { CAPABILITIES }
    '211',   { LISTGROUP   (also not multi-line with GROUP) }
    '215',   { LIST }
    '220',   { ARTICLE }
    '221',   { HEAD, XHDR }
    '222',   { BODY }
    '224',   { OVER, XOVER }
    '225',   { HDR }
    '230',   { NEWNEWS }
    '231',   { NEWGROUPS }
    '282');  { XGTITLE }
  { decoded value for LIST OVERVIEW.FMT if not supported }
  DefaultOverviewFmt: array[0..6] of string = ('subject', 'from', 'date',
    'message-id', 'references', ':bytes', ':lines');

function ENNTPError.PyName: string;
begin
  Result := 'NNTPError';
end;

function ENNTPError.GetResponse: string;
begin
  Result := Message;
end;

function ENNTPReplyError.PyName: string;
begin
  Result := 'NNTPReplyError';
end;

function ENNTPTemporaryError.PyName: string;
begin
  Result := 'NNTPTemporaryError';
end;

function ENNTPPermanentError.PyName: string;
begin
  Result := 'NNTPPermanentError';
end;

function ENNTPProtocolError.PyName: string;
begin
  Result := 'NNTPProtocolError';
end;

function ENNTPDataError.PyName: string;
begin
  Result := 'NNTPDataError';
end;

function EHeaderParseError.PyName: string;
begin
  Result := 'HeaderParseError';
end;

{ ---- helpers ---- }

function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := Copy(S, 1, Length(Prefix)) = Prefix;
end;

function IndexOf(const S: string; const A: array of string): Integer;
begin
  { from the end, so -1 stays when there is none }
  Result := High(A);
  while (Result >= 0) and (A[Result] <> S) do
    Dec(Result);
end;

procedure Add(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

{ how many characters S has }
function CharsIn(const S: string): Integer;
var
  C: Char;
begin
  Result := 0;
  for C in S do
    { count each byte but the followers }
    if Ord(C) and $C0 <> $80 then
      Inc(Result);
end;

{ int(S) }
function IntOf(const S: string): Int64;
begin
  if not PythonInt(S, Result) then
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      PythonReprStr(S));
end;

{ S.split(), and Words[I] }
function WordAt(const Words: TStringArray; I: Integer): string;
begin
  if I > High(Words) then
    raise EPyIndexError.Create('list index out of range');
  Result := Words[I];
end;

{ S.lstrip() }
function LeftStripped(const S: string): string;
var
  Words: TStringArray;
begin
  { cut into words, which knows all white space of Python }
  Words := PythonSplit(S, True);
  Result := '';
  if Words <> nil then
    Result := Copy(S, Pos(Words[0], S), MaxInt);
end;

{ S.strip() }
function Stripped(const S: string): string;
var
  Words: TStringArray;
  Final: string;
  Finish: Integer;
begin
  Result := '';
  Words := PythonSplit(S, True);
  if Words = nil then
    Exit;
  Final := Words[High(Words)];
  Finish := Length(S);
  { go back until the last word ends here }
  while Copy(S, Finish - Length(Final) + 1, Length(Final)) <> Final do
    Dec(Finish);
  Result := LeftStripped(Copy(S, 1, Finish));
end;

function StrOf(const Data: TByteArray): string;
begin
  Result := '';
  SetString(Result, PAnsiChar(Data), Length(Data));
end;

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ the lines of S, which end in LF, CR or CRLF. Unicode: also in the other
  line ends of str.splitlines() }
function LinesOf(const S: string; Unicode: Boolean = False): TStringArray;
var
  I, Start, Size: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) do
  begin
    Size := 0;
    { how many bytes this line end takes, 0 for none }
    case S[I] of
      #10:
        Size := 1;
      #13:
        if Copy(S, I + 1, 1) = #10 then
          Size := 2
        else
          Size := 1;
      #11, #12, #28..#30:
        Size := Ord(Unicode);
      { U+0085 in UTF-8 }
      #$C2:
        if Unicode and (Copy(S, I + 1, 1) = #$85) then
          Size := 2;
      { U+2028 and U+2029 in UTF-8 }
      #$E2:
        if Unicode and (Copy(S, I + 1, 1) = #$80) and
          ((Copy(S, I + 2, 1) = #$A8) or (Copy(S, I + 2, 1) = #$A9)) then
          Size := 3;
    end;
    if Size = 0 then
      Inc(I)
    else
    begin
      Add(Result, Copy(S, Start, I - Start));
      Inc(I, Size);
      Start := I;
    end;
  end;
  { the last line may have no line end }
  if Start <= Length(S) then
    Add(Result, Copy(S, Start, MaxInt));
end;

{ ---- decode_header ---- }

type
  TEncodedWord = record
    Text, Encoding, Charset: string;
    Encoded: Boolean;
  end;
  TEncodedWords = array of TEncodedWord;

procedure AddWord(var Words: TEncodedWords; const Text: string;
  Encoded: Boolean; const Encoding, Charset: string);
var
  N: Integer;
begin
  N := Length(Words);
  SetLength(Words, N + 1);
  Words[N].Text := Text;
  Words[N].Encoded := Encoded;
  Words[N].Encoding := Encoding;
  Words[N].Charset := Charset;
end;

{ finds the first word =?charset?encoding?encoded?= from Start, without a
  line end inside encoded }
function FindEncoded(const S: string; Start: Integer; out First, Behind:
  Integer; out Encoded: TEncodedWord): Boolean;
var
  Q, E: Integer;
begin
  First := Start;
  Result := False;
  repeat
    { the start of a word }
    First := Pos('=?', S, First);
    if First = 0 then
      Exit;
    { the charset ends here }
    Q := Pos('?', S, First + 2);
    if (Q > 0) and (Q + 2 <= Length(S)) and
      { q is mostly readable, b is Base64 }
      (S[Q + 1] in ['q', 'Q', 'b', 'B']) and (S[Q + 2] = '?') then
    begin
      E := Pos('?=', S, Q + 3);
      if (E > 0) and (Pos(#10, Copy(S, Q + 3, E - Q - 3)) = 0) then
      begin
        Encoded.Encoded := True;
        Encoded.Charset := LowerCase(Copy(S, First + 2, Q - First - 2));
        Encoded.Encoding := LowerCase(S[Q + 1]);
        Encoded.Text := Copy(S, Q + 3, E - Q - 3);
        Behind := E + 2;
        Exit(True);
      end;
    end;
    { it was not a real one, so go on behind it }
    Inc(First);
  until False;
end;

{ email.quoprimime.header_decode }
function DecodeQ(const S: string): string;
var
  I, Code: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    { the space is written like this in a word }
    if S[I] = '_' then
      Result := Result + ' '
    { a byte as two hex digits }
    else if (S[I] = '=') and (I + 2 <= Length(S)) and
      (S[I + 1] in ['0'..'9', 'a'..'f', 'A'..'F']) and
      (S[I + 2] in ['0'..'9', 'a'..'f', 'A'..'F']) then
    begin
      Code := StrToInt('$' + Copy(S, I + 1, 2));
      Result := Result + Chr(Code);
      Inc(I, 2);
    end
    else
      { all other letters stand for themselves }
      Result := Result + S[I];
    Inc(I);
  end;
end;

{ bytes(S, 'raw-unicode-escape') }
function RawEscaped(const S: string): string;
begin
  Result := StrOf(CodecEncodeText(S, 'raw-unicode-escape'));
end;

{ the bytes of a word }
function DecodedWord(const W: TEncodedWord): string;
var
  Text: string;
begin
  { the escape goes first here and leaves '=' and '_' alone }
  Text := RawEscaped(W.Text);
  if not W.Encoded then
    Exit(Text);
  if W.Encoding = 'q' then
    Exit(DecodeQ(Text));
  { Postel's law: add missing padding }
  if CharsIn(W.Text) mod 4 > 0 then
    Text := Text + Copy('===', 1, 4 - CharsIn(W.Text) mod 4);
  if Text = '' then
    Exit('');
  try
    Result := StrOf(A2bBase64(BytesOf(Text)));
  except
    on E: EBinasciiError do
      raise EHeaderParseError.Create('Base64 decoding error');
  end;
end;

function NntpDecodeHeader(const Header: string): string;
var
  Words, Kept: TEncodedWords;
  W: TEncodedWord;
  Line, Text, Run, RunCharset: string;
  I, First, Behind, Start: Integer;
  RunEncoded, IsFirst: Boolean;

  { a run of words of the same charset }
  procedure Finish;
  begin
    { without a charset it is plain ASCII }
    if RunCharset = '' then
      RunCharset := 'ascii';
    Result := Result + CodecDecodeBytes(BytesOf(Run), RunCharset);
  end;

begin
  Result := '';
  if not FindEncoded(Header, 1, First, Behind, W) then
    { nothing to decode }
    Exit(Header);
  Words := nil;
  for Line in LinesOf(Header, True) do
  begin
    Start := 1;
    IsFirst := True;
    repeat
      { the plain text before the next word }
      if FindEncoded(Line, Start, First, Behind, W) then
        Text := Copy(Line, Start, First - Start)
      else
      begin
        First := 0;
        Text := Copy(Line, Start, MaxInt);
      end;
      { the white space in front of a line does not count }
      if IsFirst then
        Text := LeftStripped(Text);
      IsFirst := False;
      if Text <> '' then
        AddWord(Words, Text, False, '', '');
      { now the word itself }
      if First > 0 then
      begin
        AddWord(Words, W.Text, True, W.Encoding, W.Charset);
        Start := Behind;
      end;
    until First = 0;
  end;
  { without the white space between two encoded words }
  Kept := nil;
  for I := 0 to High(Words) do
    if not ((I > 0) and (I < High(Words)) and Words[I - 1].Encoded and
      Words[I + 1].Encoded and not Words[I].Encoded and
      (PythonSplit(Words[I].Text, True) = nil)) then
      AddWord(Kept, Words[I].Text, Words[I].Encoded, Words[I].Encoding,
        Words[I].Charset);
  { every word is decoded before the charsets are looked up }
  for I := 0 to High(Kept) do
    Kept[I].Text := DecodedWord(Kept[I]);
  Run := '';
  RunCharset := '';
  RunEncoded := False;
  for I := 0 to High(Kept) do
  begin
    if I = 0 then
      Run := Kept[I].Text
    else if (Kept[I].Encoded <> RunEncoded) or
      (Kept[I].Charset <> RunCharset) then
    begin
      Finish;
      Run := Kept[I].Text;
    end
    { two plain pieces from two lines get a space between them }
    else if not RunEncoded then
      Run := Run + ' ' + Kept[I].Text
    else
      Run := Run + Kept[I].Text;
    RunEncoded := Kept[I].Encoded;
    RunCharset := Kept[I].Charset;
  end;
  Finish;
end;

{ ---- overviews ---- }

function NntpParseOverviewFmt(const Lines: TStringArray): TStringArray;
var
  Line, Name: string;
  P, I: Integer;
begin
  Result := nil;
  for Line in Lines do
  begin
    if Line = '' then
      raise EPyIndexError.Create('string index out of range');
    { a metadata name (e.g. ':bytes'), or a header name (e.g. 'Subject:'
      or 'Xref:full') }
    { a colon at the start belongs to the name }
    P := Pos(':', Line, 2);
    if Line[1] <> ':' then
      P := Pos(':', Line);
    Name := Line;
    if P > 0 then
      Name := Copy(Line, 1, P - 1);
    Name := LowerCase(Name);
    { some servers leave out the colon }
    if (Name = 'bytes') or (Name = 'lines') then
      Name := ':' + Name;
    Add(Result, Name);
  end;
  if Length(Result) < Length(DefaultOverviewFmt) then
    raise ENNTPDataError.Create('LIST OVERVIEW.FMT response too short');
  { the first seven are fixed by the standard }
  for I := 0 to High(DefaultOverviewFmt) do
    if Result[I] <> DefaultOverviewFmt[I] then
      raise ENNTPDataError.Create(
        'LIST OVERVIEW.FMT redefines default fields');
end;

procedure SetField(var E: TOverviewEntry; const Name, Value: string;
  Missing: Boolean);
var
  I: Integer;
begin
  I := 0;
  { look for the field }
  while (I < Length(E.Keys)) and (E.Keys[I] <> Name) do
    Inc(I);
  { a new one goes to the end }
  if I = Length(E.Keys) then
  begin
    Add(E.Keys, Name);
    SetLength(E.Values, I + 1);
    SetLength(E.Missing, I + 1);
  end;
  E.Values[I] := Value;
  E.Missing[I] := Missing;
end;

function NntpParseOverview(const Lines, Fmt: TStringArray): TOverviewArray;
var
  Tokens: TStringArray;
  Token, Head, Rest: string;
  I, N, P: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Lines));
  for N := 0 to High(Lines) do
  begin
    Tokens := nil;
    { the parts of a line stand between tabs }
    Rest := Lines[N];
    repeat
      P := Pos(#9, Rest);
      if P = 0 then
        Add(Tokens, Rest)
      else
        Add(Tokens, Copy(Rest, 1, P - 1));
      { with P = 0 nothing is cut, and the loop ends }
      Delete(Rest, 1, P);
    until P = 0;
    { the number of the article comes first }
    Result[N].Number := IntOf(Tokens[0]);
    Result[N].Keys := nil;
    Result[N].Values := nil;
    Result[N].Missing := nil;
    for I := 1 to High(Tokens) do
    begin
      { Some servers might not support LIST OVERVIEW.FMT and still return
        additional headers. }
      if I > Length(Fmt) then
        Break;
      Token := Tokens[I];
      Head := Fmt[I - 1];
      if (I > Length(DefaultOverviewFmt)) and (Copy(Head, 1, 1) <> ':') then
      begin
        { Non-default header names are included in full in the response
          (unless the field is totally empty) }
        Head := Head + ': ';
        { the server repeats the name in front of the value }
        if (Token <> '') and
          (LowerCase(Copy(Token, 1, Length(Head))) <> Head) then
          raise ENNTPDataError.Create('OVER/XOVER response doesn''t ' +
            'include names of additional headers');
        { keep the value only; an empty field counts as missing }
        SetField(Result[N], Fmt[I - 1], Copy(Token, Length(Head) + 1,
          MaxInt), Token = '');
      end
      else
        SetField(Result[N], Head, Token, False);
    end;
  end;
end;

function OverviewValue(const E: TOverviewEntry; const Field: string):
  string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(E.Keys) do
    if E.Keys[I] = Field then
      Exit(E.Values[I]);
end;

function OverviewHasField(const E: TOverviewEntry; const Field: string):
  Boolean;
var
  Key: string;
begin
  for Key in E.Keys do
    if Key = Field then
      Exit(True);
  Result := False;
end;

{ ---- dates ---- }

function NntpParseDateTime(DateStr, TimeStr: string): TDateTimeParts;
var
  Year, Month, Day, Hour, Minute, Second: Int64;
  L: Integer;

  procedure Limit(N, Low, High: Int64; const Name: string);
  begin
    if (N < Low) or (N > High) then
      raise EPyValueError.CreateFmt('%s must be in %d..%d',
        [Name, Low, High]);
  end;

begin
  L := Length(DateStr);
  Hour := IntOf(Copy(TimeStr, 1, 2));
  Minute := IntOf(Copy(TimeStr, 3, 2));
  Second := IntOf(Copy(TimeStr, 5, MaxInt));
  Year := IntOf(Copy(DateStr, 1, L - 4));
  { the parts of date_str[-4:-2] and date_str[-2:] }
  if L >= 4 then
    Month := IntOf(Copy(DateStr, L - 3, 2))
  else
    Month := IntOf(Copy(DateStr, 1, L - 2));
  if L >= 2 then
    Day := IntOf(Copy(DateStr, L - 1, 2))
  else
    Day := IntOf(DateStr);
  { RFC 3977 doesn't say how to interpret 2-char years. Assume that there
    are no dates before 1970 on Usenet. }
  { below 70 it is in this century }
  if Year < 70 then
    Inc(Year, 2000)
  else if Year < 100 then
    Inc(Year, 1900);
  if (Year < 1) or (Year > 9999) then
    raise EPyValueError.CreateFmt('year %d is out of range', [Year]);
  Limit(Month, 1, 12, 'month');
  { the table knows the leap years }
  if (Day < 1) or (Day > MonthDays[IsLeapYear(Year), Month]) then
    raise EPyValueError.Create('day is out of range for month');
  Limit(Hour, 0, 23, 'hour');
  Limit(Minute, 0, 59, 'minute');
  Limit(Second, 0, 59, 'second');
  Result.Year := Year;
  Result.Month := Month;
  Result.Day := Day;
  Result.Hour := Hour;
  Result.Minute := Minute;
  Result.Second := Second;
end;

function NntpParseDateTime(const DateStr: string): TDateTimeParts;
var
  L: Integer;
begin
  { the last six digits are the time }
  L := Length(DateStr) - 6;
  if L < 0 then
    L := 0;
  Result := NntpParseDateTime(Copy(DateStr, 1, L), Copy(DateStr, L + 1, 6));
end;

procedure NntpUnparseDateTime(const D: TDateTimeParts; Legacy: Boolean;
  out DateStr, TimeStr: string);
begin
  TimeStr := Format('%.2d%.2d%.2d', [D.Hour, D.Minute, D.Second]);
  { the old form has two digits for the year }
  if Legacy then
    DateStr := Format('%.2d%.2d%.2d', [D.Year mod 100, D.Month, D.Day])
  else
    DateStr := Format('%.4d%.2d%.2d', [D.Year, D.Month, D.Day]);
end;

function PartsOf(Y, Mo, D, H, Mi, S: Integer): TDateTimeParts;
begin
  Result.Year := Y;
  Result.Month := Mo;
  Result.Day := D;
  Result.Hour := H;
  Result.Minute := Mi;
  Result.Second := S;
end;

{ ---- the connection ---- }

constructor TNntpClient.Create(const AHost: string; APort: Integer;
  const User, Password: string; Readermode, Usenetrc: Boolean;
  const Timeout: Double);
begin
  inherited Create;
  FHost := AHost;
  FPort := APort;
  FSock := CreateSocket(Timeout);
  BaseInit(User, Password, Readermode, Usenetrc);
end;

constructor TNntpClient.Create(Stream: TStream;
  const User, Password: string; Readermode, Usenetrc: Boolean);
begin
  inherited Create;
  FSock := TStreamSocket.Create(Stream);
  BaseInit(User, Password, Readermode, Usenetrc);
end;

destructor TNntpClient.Destroy;
begin
  try
    Close;
  { the connection may be broken already }
  except
    on E: EPyOSError do
      { a destructor does not raise };
  end;
  FSock.Free;
  FOwnContext.Free;
  inherited Destroy;
end;

{ _base_init, and the login }
procedure TNntpClient.BaseInit(const User, Password: string;
  Readermode, Usenetrc: Boolean);
begin
  FFile := FSock.MakeBinary('rwb');
  { the server speaks first }
  FWelcome := GetResp;
  { Inquire about capabilities (RFC 3977). }
  GetCapabilities;
  { 'MODE READER' is sometimes necessary to enable 'reader' mode. However,
    the order in which 'MODE READER' and 'AUTHINFO' need to arrive differs
    between some NNTP servers. If SetReaderMode fails with an
    authorization failed error, it will set FReaderModeAfterAuth; Login
    will interpret that as a request to try again after performing its
    normal function. Enable only if we're not already in READER mode
    anyway. }
  { the server may be in this mode already }
  if Readermode and (IndexOf('READER', FCaps.Keys) < 0) then
  begin
    SetReaderMode;
    { Capabilities might have changed after MODE READER }
    if not FReaderModeAfterAuth then
      ForgetCapabilities;
  end;
  if (User <> '') or Usenetrc then
    Login(User, Password, Usenetrc);
end;

function TNntpClient.CreateSocket(const Timeout: Double): TPySocket;
begin
  { the port waits for each answer }
  if Timeout = 0 then
    raise EPyValueError.Create(
      'Non-blocking socket (timeout=0) is not supported');
  PyAudit.AuditEvent('nntplib.connect', [Self, FHost, FPort]);
  Result := CreateConnection(FHost, FPort, Timeout);
end;

procedure TNntpClient.Close;
var
  F: TBinaryIOBase;
begin
  try
    if FFile <> nil then
    { forget it first, so it is not closed twice }
    begin
      F := FFile;
      FFile := nil;
      try
        F.Close;
      finally
        F.Free;
      end;
    end;
  finally
    if FSock <> nil then
      FSock.Close;
  end;
end;

procedure TNntpClient.CloseWithQuit;
begin
  if FFile = nil then
    Exit;
  try
    try
      Quit;
    { the server may be gone already }
    except
      on E: EPyOSError do
        { closed anyway };
      on E: EPyEOFError do
        { also };
    end;
  finally
    if FFile <> nil then
      Close;
  end;
end;

{ ---- lines ---- }

procedure TNntpClient.Debug(const Line: string);
begin
  if Assigned(FOnDebug) then
    FOnDebug(Line)
  else
  begin
    WriteLn(Line);
    Flush(Output);
  end;
end;

procedure TNntpClient.SetDebuglevel(Level: Integer);
begin
  FDebugging := Level;
end;

{ Close deletes the attribute in Python }
procedure TNntpClient.CheckOpen;
var
  Name: string;
begin
  if FFile <> nil then
    Exit;
  { the text shows the class of Python }
  Name := 'NNTP';
  if Self is TNntpSSLClient then
    Name := 'NNTP_SSL';
  raise EPyAttributeError.Create('''' + Name +
    ''' object has no attribute ''file''');
end;

procedure TNntpClient.PutLine(const Line: string);
begin
  PyAudit.AuditEvent('nntplib.putline', [Self, Line]);
  if FDebugging > 1 then
    Debug('*put* ' + PythonReprBytes(Line + CRLF));
  CheckOpen;
  FFile.WriteStr(Line + CRLF);
  FFile.Flush;
end;

procedure TNntpClient.PutCmd(const Line: string);
begin
  if FDebugging <> 0 then
    Debug('*cmd* ' + PythonReprStr(Line));
  PutLine(Line);
end;

function TNntpClient.GetLine(StripCrlf: Boolean): string;
var
  L: Integer;
begin
  CheckOpen;
  { one byte more than allowed, to notice a line that is too long }
  Result := StrOf(FFile.ReadLine(NntpMaxLine + 1));
  L := Length(Result);
  if L > NntpMaxLine then
    raise ENNTPDataError.Create('line too long');
  if FDebugging > 1 then
    Debug('*get* ' + PythonReprBytes(Result));
  { the server has closed the connection }
  if L = 0 then
    raise EPyEOFError.Create('');
  if StripCrlf then
    if Copy(Result, L - 1, 2) = CRLF then
      SetLength(Result, L - 2)
    else if Result[L] in [#13, #10] then
      SetLength(Result, L - 1);
end;

function TNntpClient.GetResp: string;
begin
  Result := GetLine;
  if FDebugging <> 0 then
    Debug('*resp* ' + PythonReprBytes(Result));
  { as in Python, an empty line passes }
  if Result <> '' then
    { the first digit tells how it went }
    case Result[1] of
      '1'..'3': ;
      '4': raise ENNTPTemporaryError.Create(Result);
      '5': raise ENNTPPermanentError.Create(Result);
    else
      raise ENNTPProtocolError.Create(Result);
    end;
end;

function TNntpClient.GetLongResp(out Resp: string; Output: TBinaryIOBase):
  TStringArray;
var
  Line: string;
  Count: Integer;
begin
  Result := nil;
  Resp := GetResp;
  { only these answers have more lines }
  if IndexOf(Copy(Resp, 1, 3), LongResponses) < 0 then
    raise ENNTPReplyError.Create(Resp);
  Count := 0;
  { the text ends with a line that is only a dot }
  repeat
    Line := GetLine(Output = nil);
    if Output = nil then
    begin
      if Line = '.' then
        Break;
    end
    else if (Line = '.' + CRLF) or (Line = '.'#10) then
      Break;
    { a dot at the start of a line was doubled for the way }
    if StartsWith(Line, '..') then
      Delete(Line, 1, 1);
    if Output <> nil then
      Output.WriteStr(Line)
    else
    begin
      { more room in big steps, as there can be many lines }
      if Count = Length(Result) then
        SetLength(Result, Count * 2 + 16);
      Result[Count] := Line;
      Inc(Count);
    end;
  until False;
  { cut off the room that is left }
  SetLength(Result, Count);
end;

function TNntpClient.ShortCmd(const Line: string): string;
begin
  PutCmd(Line);
  Result := GetResp;
end;

function TNntpClient.LongCmd(const Line: string; out Resp: string;
  Output: TBinaryIOBase): TStringArray;
begin
  PutCmd(Line);
  Result := GetLongResp(Resp, Output);
end;

{ ---- capabilities ---- }

function TNntpClient.GetWelcome: string;
begin
  if FDebugging <> 0 then
    Debug('*welcome* ' + PythonReprStr(FWelcome));
  Result := FWelcome;
end;

function TNntpClient.GetCapabilities: TNntpCaps;
var
  Resp, Version: string;
  I: Integer;
  N, Highest: Int64;
begin
  { ask only once }
  if not FCapsLoaded then
  begin
    { what counts when the server does not know the command }
    FVersion := 1;
    FImplementation := '';
    FCaps.Keys := nil;
    FCaps.Values := nil;
    try
      FCaps := Capabilities(Resp);
    except
      { Server doesn't support capabilities }
      on E: ENNTPPermanentError do ;
      on E: ENNTPTemporaryError do ;
    end;
    FCapsLoaded := True;
    I := IndexOf('VERSION', FCaps.Keys);
    if I >= 0 then
    begin
      { The server can advertise several supported versions, choose the
        highest. }
      if FCaps.Values[I] = nil then
        raise EPyValueError.Create('max() iterable argument is empty');
      Highest := Low(Int64);
      for Version in FCaps.Values[I] do
      begin
        N := IntOf(Version);
        if N > Highest then
          Highest := N;
      end;
      if (Highest > High(FVersion)) or (Highest < Low(FVersion)) then
        raise EPyOverflowError.Create('int too large for Integer');
      FVersion := Highest;
    end;
    I := IndexOf('IMPLEMENTATION', FCaps.Keys);
    if I >= 0 then
      FImplementation := string.Join(' ', FCaps.Values[I]);
  end;
  Result := FCaps;
end;

{ ask again }
procedure TNntpClient.ForgetCapabilities;
begin
  FCapsLoaded := False;
  GetCapabilities;
end;

function TNntpClient.Capabilities(out Resp: string): TNntpCaps;
var
  Line: string;
  Words: TStringArray;
  I: Integer;
begin
  Result.Keys := nil;
  Result.Values := nil;
  for Line in LongCmd('CAPABILITIES', Resp) do
  begin
    { the first word is the name, the others belong to it }
    Words := PythonSplit(Line, True);
    if Words = nil then
      raise EPyValueError.Create(
        'not enough values to unpack (expected at least 1, got 0)');
    I := IndexOf(Words[0], Result.Keys);
    if I < 0 then
    begin
      Add(Result.Keys, Words[0]);
      I := High(Result.Keys);
      SetLength(Result.Values, I + 1);
    end;
    Result.Values[I] := Copy(Words, 1, MaxInt);
  end;
end;

{ ---- groups ---- }

{ parses lines into 'group last first flag' }
function GroupList(const Lines: TStringArray): TGroupInfoArray;
const
  Fields: array[0..3] of string = ('group', 'last', 'first', 'flag');
var
  Words: TStringArray;
  I, K, Lacking: Integer;
  Names: string;
begin
  Result := nil;
  SetLength(Result, Length(Lines));
  for I := 0 to High(Lines) do
  begin
    Words := PythonSplit(Lines[I], True);
    if Length(Words) > 4 then
      raise EPyTypeError.CreateFmt('GroupInfo.__new__() takes 5 ' +
        'positional arguments but %d were given', [Length(Words) + 1]);
    { this many are missing }
    Lacking := 4 - Length(Words);
    if Lacking > 0 then
    begin
      Names := '';
      { build the text as Python does, with commas and an and }
      for K := Length(Words) to 3 do
      begin
        if K > Length(Words) then
        begin
          if Lacking > 2 then
            Names := Names + ',';
          Names := Names + ' ';
          if K = 3 then
            Names := Names + 'and ';
        end;
        Names := Names + '''' + Fields[K] + '''';
      end;
      if Lacking = 1 then
        Names := 'argument: ' + Names
      else
        Names := 'arguments: ' + Names;
      raise EPyTypeError.CreateFmt('GroupInfo.__new__() missing %d ' +
        'required positional %s', [Lacking, Names]);
    end;
    Result[I].Group := Words[0];
    Result[I].Last := Words[1];
    Result[I].First := Words[2];
    Result[I].Flag := Words[3];
  end;
end;

function TNntpClient.NewGroups(const DateStr, TimeStr: string;
  out Resp: string; Output: TBinaryIOBase): TGroupInfoArray;
begin
  Result := GroupList(LongCmd('NEWGROUPS ' + DateStr + ' ' + TimeStr, Resp,
    Output));
end;

function TNntpClient.NewGroupsAt(Y, Mo, D, H, Mi, S: Integer;
  out Resp: string; Output: TBinaryIOBase): TGroupInfoArray;
var
  DateStr, TimeStr: string;
begin
  { old servers want a year with two digits }
  NntpUnparseDateTime(PartsOf(Y, Mo, D, H, Mi, S), FVersion < 2, DateStr,
    TimeStr);
  Result := NewGroups(DateStr, TimeStr, Resp, Output);
end;

function TNntpClient.NewNews(const Group, DateStr, TimeStr: string;
  out Resp: string; Output: TBinaryIOBase): TStringArray;
begin
  Result := LongCmd('NEWNEWS ' + Group + ' ' + DateStr + ' ' + TimeStr,
    Resp, Output);
end;

function TNntpClient.NewNewsAt(const Group: string;
  Y, Mo, D, H, Mi, S: Integer; out Resp: string; Output: TBinaryIOBase):
  TStringArray;
var
  DateStr, TimeStr: string;
begin
  NntpUnparseDateTime(PartsOf(Y, Mo, D, H, Mi, S), FVersion < 2, DateStr,
    TimeStr);
  Result := NewNews(Group, DateStr, TimeStr, Resp, Output);
end;

function TNntpClient.ListGroups(out Resp: string;
  const GroupPattern: string; Output: TBinaryIOBase): TGroupInfoArray;
var
  Command: string;
begin
  Command := 'LIST';
  if GroupPattern <> '' then
    Command := 'LIST ACTIVE ' + GroupPattern;
  Result := GroupList(LongCmd(Command, Resp, Output));
end;

{ '^(?P<group>[^ \t]+)[ \t]+(.*)$' }
function MatchDescription(const Line: string; out Name, Desc: string):
  Boolean;
var
  P: Integer;
begin
  P := 1;
  { the name goes up to the white space }
  while (P <= Length(Line)) and not (Line[P] in [' ', #9]) do
    Inc(P);
  Name := Copy(Line, 1, P - 1);
  Result := (Name <> '') and (P <= Length(Line));
  { the rest is the description }
  while (P <= Length(Line)) and (Line[P] in [' ', #9]) do
    Inc(P);
  Desc := Copy(Line, P, MaxInt);
end;

procedure TNntpClient.Descriptions(const GroupPattern: string;
  out Resp: string; out Groups, Descs: TStringArray);
var
  Lines: TStringArray;
  Line, Name, Desc: string;
  I: Integer;
begin
  Groups := nil;
  Descs := nil;
  { Try the more std (acc. to RFC2980) LIST NEWSGROUPS first }
  Lines := LongCmd('LIST NEWSGROUPS ' + GroupPattern, Resp);
  { Now the deprecated XGTITLE. This either raises an error or succeeds
    with the same output structure as LIST NEWSGROUPS. }
  if not StartsWith(Resp, '215') then
    Lines := LongCmd('XGTITLE ' + GroupPattern, Resp);
  for Line in Lines do
    if MatchDescription(Stripped(Line), Name, Desc) then
    begin
      { a later line replaces the one before }
      I := IndexOf(Name, Groups);
      if I < 0 then
      begin
        Add(Groups, Name);
        Add(Descs, Desc);
      end
      else
        Descs[I] := Desc;
    end;
end;

function TNntpClient.Description(const Group: string): string;
var
  Lines: TStringArray;
  Resp, Line, Name: string;
begin
  Lines := LongCmd('LIST NEWSGROUPS ' + Group, Resp);
  if not StartsWith(Resp, '215') then
    Lines := LongCmd('XGTITLE ' + Group, Resp);
  for Line in Lines do
    if MatchDescription(Stripped(Line), Name, Result) then
      Exit;
  { Nothing found }
  Result := '';
end;

function TNntpClient.Group(const Name: string): TGroupResult;
var
  Words: TStringArray;
begin
  Result.Resp := ShortCmd('GROUP ' + Name);
  if not StartsWith(Result.Resp, '211') then
    raise ENNTPReplyError.Create(Result.Resp);
  Words := PythonSplit(Result.Resp, True);
  Result.Count := 0;
  Result.First := 0;
  Result.Last := 0;
  Result.Name := Name;
  { the server may leave parts out }
  if Length(Words) > 1 then
    Result.Count := IntOf(Words[1]);
  if Length(Words) > 2 then
    Result.First := IntOf(Words[2]);
  if Length(Words) > 3 then
    Result.Last := IntOf(Words[3]);
  if Length(Words) > 4 then
    Result.Name := LowerCase(Words[4]);
end;

function TNntpClient.Help(out Resp: string; Output: TBinaryIOBase):
  TStringArray;
begin
  Result := LongCmd('HELP', Resp, Output);
end;

{ ---- articles ---- }

function TNntpClient.StatParse(const Resp: string): TStatResultN;
var
  Words: TStringArray;
begin
  { all answers to these commands begin so }
  if not StartsWith(Resp, '22') then
    raise ENNTPReplyError.Create(Resp);
  Words := PythonSplit(Resp, True);
  Result.Resp := Resp;
  Result.ArtNum := IntOf(WordAt(Words, 1));
  Result.MessageId := WordAt(Words, 2);
end;

function TNntpClient.StatCmd(const Line: string): TStatResultN;
begin
  Result := StatParse(ShortCmd(Line));
end;

function TNntpClient.Stat(const MessageSpec: string): TStatResultN;
begin
  if MessageSpec <> '' then
    Result := StatCmd('STAT ' + MessageSpec)
  else
    Result := StatCmd('STAT');
end;

function TNntpClient.Next: TStatResultN;
begin
  Result := StatCmd('NEXT');
end;

function TNntpClient.Last: TStatResultN;
begin
  Result := StatCmd('LAST');
end;

function TNntpClient.ArtCmd(const Name, MessageSpec: string;
  Output: TBinaryIOBase): TArticleInfo;
var
  Command, Resp: string;
  Parsed: TStatResultN;
begin
  Command := Name;
  if MessageSpec <> '' then
    Command := Name + ' ' + MessageSpec;
  Result.Lines := LongCmd(Command, Resp, Output);
  Parsed := StatParse(Resp);
  Result.Resp := Resp;
  Result.Number := Parsed.ArtNum;
  Result.MessageId := Parsed.MessageId;
end;

function TNntpClient.Head(const MessageSpec: string; Output: TBinaryIOBase):
  TArticleInfo;
begin
  Result := ArtCmd('HEAD', MessageSpec, Output);
end;

function TNntpClient.Body(const MessageSpec: string; Output: TBinaryIOBase):
  TArticleInfo;
begin
  Result := ArtCmd('BODY', MessageSpec, Output);
end;

function TNntpClient.Article(const MessageSpec: string;
  Output: TBinaryIOBase): TArticleInfo;
begin
  Result := ArtCmd('ARTICLE', MessageSpec, Output);
end;

function TNntpClient.Slave: string;
begin
  Result := ShortCmd('SLAVE');
end;

procedure TNntpClient.Xhdr(const Hdr, Str: string; out Resp: string;
  out Nums, Vals: TStringArray; Output: TBinaryIOBase);
var
  Line: string;
  P: Integer;
begin
  Nums := nil;
  Vals := nil;
  for Line in LongCmd('XHDR ' + Hdr + ' ' + Str, Resp, Output) do
  begin
    { '^([0-9]+) ?(.*)\n?' }
    P := 1;
    while (P <= Length(Line)) and (Line[P] in ['0'..'9']) do
      Inc(P);
    { no number in front, so keep the whole line }
    if P = 1 then
    begin
      Add(Nums, Line);
      Add(Vals, '');
      Continue;
    end;
    Add(Nums, Copy(Line, 1, P - 1));
    if (P <= Length(Line)) and (Line[P] = ' ') then
      Inc(P);
    Add(Vals, Copy(Line, P, MaxInt));
  end;
end;

{ ---- overviews of the server ---- }

function TNntpClient.GetOverviewFmt: TStringArray;
var
  Lines: TStringArray;
  Resp: string;
  I: Integer;
begin
  { ask only once }
  if FOverviewFmt = nil then
    try
      Lines := LongCmd('LIST OVERVIEW.FMT', Resp);
      FOverviewFmt := NntpParseOverviewFmt(Lines);
    except
      { Not supported by server? }
      on E: ENNTPPermanentError do
      begin
        { the seven fields that all servers have }
        SetLength(FOverviewFmt, Length(DefaultOverviewFmt));
        for I := 0 to High(DefaultOverviewFmt) do
          FOverviewFmt[I] := DefaultOverviewFmt[I];
      end;
    end;
  Result := FOverviewFmt;
end;

function TNntpClient.Overview(const Line: string; out Resp: string;
  Output: TBinaryIOBase): TOverviewArray;
var
  Lines, Fmt: TStringArray;
begin
  Lines := LongCmd(Line, Resp, Output);
  Fmt := GetOverviewFmt;
  Result := NntpParseOverview(Lines, Fmt);
end;

function TNntpClient.Xover(const Start, EndNum: string; out Resp: string;
  Output: TBinaryIOBase): TOverviewArray;
begin
  Result := Overview('XOVER ' + Start + '-' + EndNum, Resp, Output);
end;

function TNntpClient.Xover(Start, EndNum: Int64; out Resp: string;
  Output: TBinaryIOBase): TOverviewArray;
begin
  Result := Xover(IntToStr(Start), IntToStr(EndNum), Resp, Output);
end;

{ falls back to XOVER if OVER isn't supported }
function TNntpClient.OverName: string;
begin
  Result := 'XOVER';
  if IndexOf('OVER', FCaps.Keys) >= 0 then
    Result := 'OVER';
end;

function TNntpClient.OverRange(Start, EndNum: Int64; out Resp: string;
  Output: TBinaryIOBase): TOverviewArray;
var
  Finish: string;
begin
  Finish := '';
  { without an end it goes up to the newest one }
  if EndNum > 0 then
    Finish := IntToStr(EndNum);
  Result := Overview(Format('%s %d-%s', [OverName, Start, Finish]), Resp,
    Output);
end;

function TNntpClient.OverId(const MessageSpec: string; out Resp: string;
  Output: TBinaryIOBase): TOverviewArray;
begin
  Result := Overview(OverName + ' ' + MessageSpec, Resp, Output);
end;

function TNntpClient.OverCurrent(out Resp: string; Output: TBinaryIOBase):
  TOverviewArray;
begin
  Result := Overview(OverName, Resp, Output);
end;

function TNntpClient.Date(out Resp: string): TDateTimeParts;
var
  Words: TStringArray;
begin
  Resp := ShortCmd('DATE');
  if not StartsWith(Resp, '111') then
    raise ENNTPReplyError.Create(Resp);
  Words := PythonSplit(Resp, True);
  { four digits for the year, two for all else }
  if (Length(Words) <> 2) or (Length(Words[1]) <> 14) then
    raise ENNTPDataError.Create(Resp);
  Result := NntpParseDateTime(Words[1]);
end;

{ ---- posting ---- }

procedure TNntpClient.BeginPost(const Command: string);
var
  Resp: string;
begin
  Resp := ShortCmd(Command);
  { Raises a specific exception if posting is not allowed }
  if not StartsWith(Resp, '3') then
    raise ENNTPReplyError.Create(Resp);
end;

{ No PutLine, because the line may have its CRLF already, and it should not
  be flushed. }
procedure TNntpClient.PostLine(Line: string);
var
  L: Integer;
begin
  { bring the line end into the right form }
  if Copy(Line, Length(Line) - 1, 2) <> CRLF then
  begin
    L := Length(Line);
    while (L > 0) and (Line[L] in [#13, #10]) do
      Dec(L);
    Line := Copy(Line, 1, L) + CRLF;
  end;
  { a line that starts with a dot gets a second one }
  if Line[1] = '.' then
    Line := '.' + Line;
  FFile.WriteStr(Line);
end;

function TNntpClient.EndPost: string;
begin
  { a lone dot ends the text }
  FFile.WriteStr('.' + CRLF);
  FFile.Flush;
  Result := GetResp;
end;

function TNntpClient.PostStream(const Command: string; Data: TBinaryIOBase):
  string;
var
  Line: TByteArray;
begin
  BeginPost(Command);
  while Data.NextLine(Line) do
    PostLine(StrOf(Line));
  Result := EndPost;
end;

function TNntpClient.Post(const Data: string): string;
begin
  Result := Post(LinesOf(Data));
end;

function TNntpClient.Post(const DataLines: TStringArray): string;
var
  Line: string;
begin
  BeginPost('POST');
  for Line in DataLines do
    PostLine(Line);
  Result := EndPost;
end;

function TNntpClient.Post(Data: TBinaryIOBase): string;
begin
  Result := PostStream('POST', Data);
end;

function TNntpClient.Ihave(const MessageId, Data: string): string;
begin
  Result := Ihave(MessageId, LinesOf(Data));
end;

function TNntpClient.Ihave(const MessageId: string;
  const DataLines: TStringArray): string;
var
  Line: string;
begin
  BeginPost('IHAVE ' + MessageId);
  for Line in DataLines do
    PostLine(Line);
  Result := EndPost;
end;

function TNntpClient.Ihave(const MessageId: string; Data: TBinaryIOBase):
  string;
begin
  Result := PostStream('IHAVE ' + MessageId, Data);
end;

{ ---- session ---- }

function TNntpClient.Quit: string;
begin
  try
    Result := ShortCmd('QUIT');
  { also when the command has failed }
  finally
    Close;
  end;
end;

{ the login and password of ~/.netrc, if there is one }
procedure FromNetrc(const Host: string; var User, Password: string);
var
  Credentials: TNetrc;
  ALogin, Account, APassword: string;
begin
  Credentials := nil;
  try
    try
      Credentials := TNetrc.CreateDefault;
    except
      { no such file }
      on E: ENetrcError do
        Exit;
    end;
    if Credentials.Authenticators(Host, ALogin, Account, APassword) then
    begin
      User := ALogin;
      Password := APassword;
    end;
  finally
    Credentials.Free;
  end;
end;

procedure TNntpClient.Login(const User, Password: string;
  Usenetrc: Boolean);
var
  Resp, Name, Secret: string;
begin
  if FAuthenticated then
    raise EPyValueError.Create('Already logged in.');
  if (User = '') and not Usenetrc then
    raise EPyValueError.Create(
      'At least one of `user` and `usenetrc` must be specified');
  Name := User;
  Secret := Password;
  { If no login/password was specified but netrc was requested, try to get
    them from ~/.netrc. Presume that if .netrc has an entry, NNRP
    authentication is required. }
  if Name = '' then
    FromNetrc(FHost, Name, Secret);
  { Perform NNTP authentication if needed. }
  if Name = '' then
    Exit;
  Resp := ShortCmd('authinfo user ' + Name);
  { 381 asks for the password }
  if StartsWith(Resp, '381') then
  begin
    if Secret = '' then
      raise ENNTPReplyError.Create(Resp);
    Resp := ShortCmd('authinfo pass ' + Secret);
    { 281 means that all is fine }
    if not StartsWith(Resp, '281') then
      raise ENNTPPermanentError.Create(Resp);
  end;
  { Capabilities might have changed after login }
  ForgetCapabilities;
  { Attempt to send mode reader if it was requested after login. Only do
    so if we're not in reader mode already. }
  if FReaderModeAfterAuth and (IndexOf('READER', FCaps.Keys) < 0) then
  begin
    SetReaderMode;
    { Capabilities might have changed after MODE READER }
    ForgetCapabilities;
  end;
end;

procedure TNntpClient.SetReaderMode;
begin
  try
    FWelcome := ShortCmd('mode reader');
  except
    { Error 5xx, probably 'not implemented' }
    on E: ENNTPPermanentError do ;
    on E: ENNTPTemporaryError do
      { Need authorization before 'mode reader' }
      if StartsWith(E.Response, '480') then
        FReaderModeAfterAuth := True
      else
        raise;
  end;
end;

procedure TNntpClient.StartTls(Context: TSSLContext);
var
  Resp: string;
  Wrapped: TPySocket;
begin
  { Per RFC 4642, STARTTLS MUST NOT be sent after authentication or if a
    TLS session already exists. }
  if FTlsOn then
    raise EPyValueError.Create('TLS is already enabled.');
  if FAuthenticated then
    raise EPyValueError.Create(
      'TLS cannot be started after authentication.');
  Resp := ShortCmd('STARTTLS');
  if not StartsWith(Resp, '382') then
    raise ENNTPError.Create('TLS failed to start.');
  { all from here on goes through the new connection }
  FFile.Close;
  { without a context make one, which does not check the server }
  if Context = nil then
  begin
    if FOwnContext = nil then
      FOwnContext := CreateUnverifiedContext;
    Context := FOwnContext;
  end;
  { the old socket goes over into the new one }
  Wrapped := Context.WrapSocket(FSock, False, FHost);
  FreeAndNil(FFile);
  FSock.Free;
  FSock := Wrapped;
  FFile := FSock.MakeBinary('rwb');
  FTlsOn := True;
  { Capabilities may change after TLS starts up, so ask for them again. }
  ForgetCapabilities;
end;

{ ---- NNTP_SSL ---- }

constructor TNntpSSLClient.Create(const AHost: string; APort: Integer;
  const User, Password: string; AContext: TSSLContext;
  Readermode, Usenetrc: Boolean; const Timeout: Double);
begin
  if AContext = nil then
  begin
    FOwnContext := CreateUnverifiedContext;
    AContext := FOwnContext;
  end;
  FContext := AContext;
  inherited Create(AHost, APort, User, Password, Readermode, Usenetrc,
    Timeout);
end;

function TNntpSSLClient.CreateSocket(const Timeout: Double): TPySocket;
var
  Plain: TPySocket;
begin
  { connect first, then start TLS on it }
  Plain := inherited CreateSocket(Timeout);
  try
    Result := FContext.WrapSocket(Plain, False, FHost);
  finally
    Plain.Free;
  end;
end;

end.
