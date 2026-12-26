unit RedisX;

{ RedisX - a client for Redis servers in the style of the Python package
  redis-py (original implementation, units/extras).

  TRedis has a method for the usual commands on texts, numbers, hashes,
  lists, sets and sorted sets, which gives a Pascal value, and Command for
  all others. TRedisPipeline sends many commands at once, as one
  transaction if wanted, and TRedisPubSub receives the messages of
  channels.

    Cache := TRedis.Create('localhost');
    if not Cache.Get('quote.7', Quote) then
    begin
      Quote := QuoteFromDatabase(7);
      Cache.Set_('quote.7', Quote, 60);
    end;

  All texts are bytes and go through unchanged. The connection is made
  with the first command, and again after it was lost. One TRedis is for
  one thread.

  Differences: protocol version 2 only, no pool of connections, no
  cluster and no sentinel; no TLS; key and value names are texts, and
  numbers have to be turned into them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, SocketX;

const
  REDIS_PORT = 6379;
  { TTL of a key that never expires, and of one that is not there }
  REDIS_NO_EXPIRY = -1;
  REDIS_NO_KEY = -2;

type
  ERedisError = class(Exception);
  { no connection, or it was lost }
  ERedisConnectionError = class(ERedisError);
  ERedisTimeoutError = class(ERedisError);
  ERedisAuthenticationError = class(ERedisConnectionError);
  { the answer is not in the protocol }
  ERedisInvalidResponse = class(ERedisError);
  { the server refuses the command }
  ERedisResponseError = class(ERedisError);
  { somebody else has changed a watched key }
  ERedisWatchError = class(ERedisError);
  { arguments that make no sense }
  ERedisDataError = class(ERedisError);

  TRedisKind = (rkNone, rkStatus, rkText, rkInt, rkList, rkError);

  TRedisReply = record
    Kind: TRedisKind;
    { of a status, a text or an error }
    Text: string;
    Int: Int64;
    Items: array of TRedisReply;
  end;
  TRedisReplyArray = array of TRedisReply;

  TRedisPair = record
    Name, Value: string;
  end;
  TRedisPairArray = array of TRedisPair;

  TRedisScore = record
    Name: string;
    Score: Double;
  end;
  TRedisScoreArray = array of TRedisScore;

  TRedisSetOption = (
    { only if the key is not there yet }
    rsNx,
    { only if it is there }
    rsXx,
    { leaves the time after which it expires }
    rsKeepTtl);
  TRedisSetOptions = set of TRedisSetOption;

  TRedis = class
  private
    FHost: string;
    FPort, FDb: Integer;
    FPassword, FUser: string;
    FTimeout: Double;
    FSock: TPySocket;
    FBuffer: string;
    FAt: Integer;
    procedure Connect;
    procedure Fill;
    function Line: string;
    function Bytes(Count: Integer): string;
    procedure Send(const Data: string);
    function ReadReply: TRedisReply;
    function Checked(const R: TRedisReply): TRedisReply;
    function Strings(const R: TRedisReply): TStringArray;
    function Number(const R: TRedisReply): Int64;
    function TextReply(const R: TRedisReply; out Value: string): Boolean;
    function WithKeys(const Name: string; const Names: array of string):
      TRedisReply;
  public
    { Timeout in seconds for connecting and for each answer, 0 for none. }
    constructor Create(const Host: string = 'localhost';
      Port: Integer = REDIS_PORT; Db: Integer = 0;
      const Password: string = ''; const User: string = '';
      Timeout: Double = 0);
    destructor Destroy; override;
    procedure Close;
    { Any command. An error of the server raises ERedisResponseError. }
    function Command(const Args: array of string): TRedisReply;

    { ---- the server ---- }
    function Ping: Boolean;
    function DbSize: Int64;
    procedure FlushDb;
    { Names and Args in Lua: KEYS[1], ARGV[1] }
    function Eval(const Script: string; const Names, Args: array of string):
      TRedisReply;
    { How many have received the message. }
    function Publish(const Channel, Message: string): Int64;

    { ---- keys ---- }
    { False if there is no such key. }
    function Get(const Key: string; out Value: string): Boolean;
    function Get(const Key: string): string;
    { Ex: seconds after which the key goes away, 0 for never. False if an
      option forbade it. }
    function Set_(const Key, Value: string; Ex: Int64 = 0;
      Options: TRedisSetOptions = []): Boolean;
    { the same with milliseconds }
    function PSet(const Key, Value: string; Px: Int64;
      Options: TRedisSetOptions = []): Boolean;
    { How many there were. }
    function Del(const Names: array of string): Int64;
    function Exists(const Names: array of string): Int64;
    function Expire(const Key: string; Seconds: Int64): Boolean;
    function Persist(const Key: string): Boolean;
    { Seconds, REDIS_NO_EXPIRY or REDIS_NO_KEY. }
    function Ttl(const Key: string): Int64;
    function Incr(const Key: string; By: Int64 = 1): Int64;
    function Decr(const Key: string; By: Int64 = 1): Int64;
    function IncrByFloat(const Key: string; By: Double): Double;
    { The new length. }
    function Append(const Key, Value: string): Int64;
    function StrLen(const Key: string): Int64;
    { Name, value, name, value ... }
    procedure MSet(const NamesAndValues: array of string);
    { A reply of the kind rkNone for each key that is not there. }
    function MGet(const Names: array of string): TRedisReplyArray;
    function TypeOf_(const Key: string): string;
    procedure Rename(const Key, NewKey: string);
    { All keys that fit; the server does nothing else meanwhile. }
    function Keys(const Pattern: string = '*'): TStringArray;
    { The same in many small steps. }
    function ScanKeys(const Pattern: string = '*'; Count: Integer = 100):
      TStringArray;

    { ---- hashes ---- }
    { How many fields are new. }
    function HSet(const Key, Field, Value: string): Int64;
    function HSetAll(const Key: string;
      const FieldsAndValues: array of string): Int64;
    function HGet(const Key, Field: string; out Value: string): Boolean;
    function HGetAll(const Key: string): TRedisPairArray;
    function HDel(const Key: string; const Fields: array of string): Int64;
    function HExists(const Key, Field: string): Boolean;
    function HKeys(const Key: string): TStringArray;
    function HVals(const Key: string): TStringArray;
    function HLen(const Key: string): Int64;
    function HIncrBy(const Key, Field: string; By: Int64 = 1): Int64;

    { ---- lists ---- }
    { The new length. }
    function LPush(const Key: string; const Values: array of string): Int64;
    function RPush(const Key: string; const Values: array of string): Int64;
    function LPop(const Key: string; out Value: string): Boolean;
    function RPop(const Key: string; out Value: string): Boolean;
    { Waits until one of the lists has something, at most so many seconds,
      or without end with 0. }
    function BLPop(const Names: array of string; Timeout: Double;
      out Item: TRedisPair): Boolean;
    function LRange(const Key: string; First, Last: Int64): TStringArray;
    function LLen(const Key: string): Int64;
    function LIndex(const Key: string; Index: Int64; out Value: string):
      Boolean;
    procedure LSet(const Key: string; Index: Int64; const Value: string);
    function LRem(const Key: string; Count: Int64; const Value: string):
      Int64;
    procedure LTrim(const Key: string; First, Last: Int64);

    { ---- sets ---- }
    function SAdd(const Key: string; const Values: array of string): Int64;
    function SRem(const Key: string; const Values: array of string): Int64;
    function SIsMember(const Key, Value: string): Boolean;
    function SCard(const Key: string): Int64;
    function SMembers(const Key: string): TStringArray;
    function SInter(const Names: array of string): TStringArray;
    function SUnion(const Names: array of string): TStringArray;
    function SDiff(const Names: array of string): TStringArray;

    { ---- sorted sets ---- }
    function ZAdd(const Key, Member: string; Score: Double): Int64;
    function ZAdd(const Key: string; const Members: array of string;
      const Scores: array of Double): Int64;
    function ZScore(const Key, Member: string; out Score: Double): Boolean;
    function ZRange(const Key: string; First, Last: Int64): TStringArray;
    function ZRevRange(const Key: string; First, Last: Int64): TStringArray;
    function ZRangeWithScores(const Key: string; First, Last: Int64):
      TRedisScoreArray;
    function ZRangeByScore(const Key: string; Min, Max: Double):
      TStringArray;
    { -1 if there is no such member. }
    function ZRank(const Key, Member: string): Int64;
    function ZIncrBy(const Key: string; Amount: Double;
      const Member: string): Double;
    function ZCard(const Key: string): Int64;
    function ZRem(const Key: string; const Members: array of string): Int64;
    property Host: string read FHost;
    property Port: Integer read FPort;
  end;

  { commands that are sent together }
  TRedisPipeline = class
  private
    FClient: TRedis;
    FCommands: array of TStringArray;
    FTransaction, FWatching: Boolean;
  public
    { Transaction: nobody else's command comes between them. }
    constructor Create(AClient: TRedis; ATransaction: Boolean = True);
    destructor Destroy; override;
    { Execute raises ERedisWatchError if one of these keys is changed by
      somebody else from now on. Read what is needed after this. }
    procedure Watch(const Keys: array of string);
    procedure Unwatch;
    procedure Add(const Args: array of string);
    function Count: Integer;
    { The replies in the same order. The first error is raised, unless
      RaiseOnError is False; the commands after it were carried out. }
    function Execute(RaiseOnError: Boolean = True): TRedisReplyArray;
    procedure Reset;
  end;

  TRedisMessage = record
    { 'message', 'pmessage', 'subscribe', 'unsubscribe', ... }
    Kind: string;
    { '' unless it came by a pattern }
    Pattern: string;
    Channel: string;
    Data: string;
  end;

  { listens to channels, over a connection of its own }
  TRedisPubSub = class
  private
    FClient: TRedis;
    procedure Send(const Name: string; const Channels: array of string);
  public
    IgnoreSubscribeMessages: Boolean;
    { To the same server as AClient. }
    constructor Create(AClient: TRedis; AIgnoreSubscribeMessages: Boolean =
      False);
    destructor Destroy; override;
    procedure Subscribe(const Channels: array of string);
    procedure Unsubscribe(const Channels: array of string);
    { Patterns such as 'news.*'. }
    procedure PSubscribe(const Patterns: array of string);
    procedure PUnsubscribe(const Patterns: array of string);
    { Waits at most so many seconds; False if nothing came. }
    function GetMessage(Timeout: Double; out Message: TRedisMessage):
      Boolean;
  end;

{ A command as the protocol has it. }
function RedisPack(const Args: array of string): string;

implementation

uses
  Json, PyErrors;

const
  CRLF = #13#10;

function RedisPack(const Args: array of string): string;
var
  I: Integer;
begin
  { the number of arguments, then each with its length in bytes, so any byte
    may be in it }
  Result := '*' + IntToStr(Length(Args)) + CRLF;
  for I := 0 to High(Args) do
    Result := Result + '$' + IntToStr(Length(Args[I])) + CRLF + Args[I] +
      CRLF;
end;

function Joined(const First: array of string;
  const Rest: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(First) + Length(Rest));
  for I := 0 to High(First) do
    Result[I] := First[I];
  for I := 0 to High(Rest) do
    Result[Length(First) + I] := Rest[I];
end;

function FloatText(X: Double): string;
begin
  { a whole number without .0, as Redis writes it }
  if (Abs(X) < 1e15) and (Frac(X) = 0) then
    Result := IntToStr(Trunc(X))
  else
    { otherwise the shortest text that gives the same number again }
    Result := Json.PythonFloatRepr(X);
end;

{ ---- TRedis ---- }

constructor TRedis.Create(const Host: string; Port, Db: Integer;
  const Password, User: string; Timeout: Double);
begin
  { only the settings are kept; the connection is made with the first command
    }
  inherited Create;
  FHost := Host;
  FPort := Port;
  FDb := Db;
  FPassword := Password;
  FUser := User;
  FTimeout := Timeout;
end;

destructor TRedis.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TRedis.Close;
begin
  if FSock <> nil then
  begin
    FSock.Close;
    FreeAndNil(FSock);
  end;
  { what was not read yet belongs to the old connection }
  FBuffer := '';
  FAt := 1;
end;

procedure TRedis.Connect;
var
  Limit: Double;
begin
  { already connected }
  if FSock <> nil then
    Exit;
  FBuffer := '';
  FAt := 1;
  Limit := FTimeout;
  { 0 or less is no limit }
  if Limit <= 0 then
    Limit := SocketX.TimeoutNone;
  try
    FSock := SocketX.CreateConnection(FHost, FPort, Limit);
    { small commands go out at once }
    FSock.SetSockOpt(SocketX.IPPROTO_TCP, SocketX.TCP_NODELAY, 1);
  except
    on E: Exception do
      raise ERedisConnectionError.CreateFmt(
        'Error connecting to %s:%d. %s', [FHost, FPort, E.Message]);
  end;
  try
    if FPassword <> '' then
    begin
      { a user name needs Redis 6 or newer }
      if FUser <> '' then
        Send(RedisPack(['AUTH', FUser, FPassword]))
      else
        Send(RedisPack(['AUTH', FPassword]));
      Checked(ReadReply);
    end;
    { 0 is the database that a new connection has }
    if FDb <> 0 then
    begin
      Send(RedisPack(['SELECT', IntToStr(FDb)]));
      Checked(ReadReply);
    end;
  except
    { a wrong password or database: the connection is of no use }
    on E: ERedisResponseError do
    begin
      Close;
      raise ERedisAuthenticationError.Create(E.Message);
    end;
    on E: Exception do
    begin
      Close;
      raise;
    end;
  end;
end;

{ An answer that did not come in time could be taken for that of the next
  command, so that the connection is given up. }
procedure TRedis.Fill;
var
  Part: RawByteString;
begin
  if FAt > 1 then
  begin
    { drop what is used up }
    Delete(FBuffer, 1, FAt - 1);
    FAt := 1;
  end;
  Part := '';
  try
    Part := FSock.RecvStr(65536);
  except
    on E: EPyTimeoutError do
    begin
      Close;
      raise ERedisTimeoutError.CreateFmt('Timeout reading from %s:%d',
        [FHost, FPort]);
    end;
    on E: Exception do
    begin
      Close;
      raise ERedisConnectionError.CreateFmt(
        'Error while reading from %s:%d : %s', [FHost, FPort, E.Message]);
    end;
  end;
  { no bytes without an error: the other side has closed }
  if Part = '' then
  begin
    Close;
    raise ERedisConnectionError.Create('Connection closed by server.');
  end;
  FBuffer := FBuffer + Part;
end;

function TRedis.Line: string;
var
  P, From: Integer;
begin
  From := FAt;
  repeat
    P := Pos(CRLF, FBuffer, From);
    if P = 0 then
    begin
      { the CR may be there already }
      From := Length(FBuffer) - FAt + 1;
      Fill;
      if From < 1 then
        From := 1;
    end;
  until P > 0;
  Result := Copy(FBuffer, FAt, P - FAt);
  { past CR and LF }
  FAt := P + 2;
end;

function TRedis.Bytes(Count: Integer): string;
begin
  { the text and its CR and LF have to be there }
  while Length(FBuffer) - FAt + 1 < Count + 2 do
    Fill;
  Result := Copy(FBuffer, FAt, Count);
  Inc(FAt, Count + 2);
end;

procedure TRedis.Send(const Data: string);
begin
  try
    FSock.SendAllStr(Data);
  except
    on E: EPyTimeoutError do
    begin
      Close;
      raise ERedisTimeoutError.Create('Timeout writing to socket');
    end;
    on E: Exception do
    begin
      Close;
      raise ERedisConnectionError.CreateFmt(
        'Error while writing to socket. %s', [E.Message]);
    end;
  end;
end;

function TRedis.ReadReply: TRedisReply;
var
  L: string;
  N, I: Int64;
  C: Char;
begin
  Result := Default(TRedisReply);
  { the first character tells the kind of the reply }
  L := Line;
  C := #0;
  if L <> '' then
    C := L[1];
  Delete(L, 1, 1);
  N := 0;
  { these three have a number behind the character }
  if (C in [':', '$', '*']) and not TryStrToInt64(L, N) then
    C := #0;
  case C of
    { + is a status such as OK, - an error }
    '+', '-':
      begin
        Result.Kind := rkStatus;
        Result.Text := L;
        if C = '-' then
          Result.Kind := rkError;
      end;
    ':':
      begin
        Result.Kind := rkInt;
        Result.Int := N;
      end;
    '$':
      { -1 is nil: the kind stays rkNone }
      if N >= 0 then
      begin
        Result.Kind := rkText;
        Result.Text := Bytes(N);
      end;
    '*':
      if N >= 0 then
      begin
        Result.Kind := rkList;
        { the items are whole replies themselves, also lists }
        for I := 1 to N do
          Insert(ReadReply(), Result.Items, I - 1);
      end;
  else
    { after this nobody can know where the next reply starts }
    Close;
    raise ERedisInvalidResponse.CreateFmt('Protocol Error: %s%s', [C, L]);
  end;
end;

function TRedis.Checked(const R: TRedisReply): TRedisReply;
begin
  if R.Kind = rkError then
    { the prefix ERR says nothing; others, such as WRONGTYPE, are kept }
    if Copy(R.Text, 1, 4) = 'ERR ' then
      raise ERedisResponseError.Create(Copy(R.Text, 5, MaxInt))
    else
      raise ERedisResponseError.Create(R.Text);
  Result := R;
end;

function TRedis.Command(const Args: array of string): TRedisReply;
begin
  if Length(Args) = 0 then
    raise ERedisDataError.Create('a command needs a name');
  { does nothing when there is a connection }
  Connect;
  Send(RedisPack(Args));
  Result := Checked(ReadReply);
end;

function TRedis.WithKeys(const Name: string; const Names: array of string):
  TRedisReply;
begin
  Result := Command(Joined([Name], Names));
end;

function TRedis.Strings(const R: TRedisReply): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(R.Items));
  for I := 0 to High(R.Items) do
    Result[I] := R.Items[I].Text;
end;

function TRedis.Number(const R: TRedisReply): Int64;
begin
  if R.Kind <> rkInt then
    raise ERedisInvalidResponse.Create('the reply is no number');
  Result := R.Int;
end;

function TRedis.TextReply(const R: TRedisReply; out Value: string):
  Boolean;
begin
  Value := R.Text;
  { nil is a missing key, which is not the same as an empty text }
  Result := R.Kind <> rkNone;
end;

function TRedis.Ping: Boolean;
begin
  Result := Command(['PING']).Text = 'PONG';
end;

function TRedis.DbSize: Int64;
begin
  Result := Number(Command(['DBSIZE']));
end;

procedure TRedis.FlushDb;
begin
  Command(['FLUSHDB']);
end;

function TRedis.Eval(const Script: string; const Names,
  Args: array of string): TRedisReply;
begin
  { the number of the names tells the script where the arguments start }
  Result := Command(Joined(Joined(['EVAL', Script, IntToStr(Length(Names))],
    Names), Args));
end;

function TRedis.Publish(const Channel, Message: string): Int64;
begin
  Result := Number(Command(['PUBLISH', Channel, Message]));
end;

function TRedis.Get(const Key: string; out Value: string): Boolean;
begin
  Result := TextReply(Command(['GET', Key]), Value);
end;

function TRedis.Get(const Key: string): string;
begin
  { a missing key gives an empty text }
  Get(Key, Result);
end;

function SetArgs(const Key, Value, Mark: string; Time: Int64;
  Options: TRedisSetOptions): TStringArray;
begin
  { a time of 0 means none }
  if Time < 0 then
    raise ERedisDataError.Create('invalid expire time');
  { only if new and only if there: never both }
  if [rsNx, rsXx] <= Options then
    raise ERedisDataError.Create('rsNx and rsXx exclude each other');
  if (rsKeepTtl in Options) and (Time > 0) then
    raise ERedisDataError.Create('rsKeepTtl and a time exclude each other');
  Result := Joined(['SET', Key], [Value]);
  if Time > 0 then
    Result := Joined(Result, [Mark, IntToStr(Time)]);
  if rsNx in Options then
    Result := Joined(Result, ['NX']);
  if rsXx in Options then
    Result := Joined(Result, ['XX']);
  if rsKeepTtl in Options then
    Result := Joined(Result, ['KEEPTTL']);
end;

function TRedis.Set_(const Key, Value: string; Ex: Int64;
  Options: TRedisSetOptions): Boolean;
begin
  { with NX or XX the reply is nil when nothing was set }
  Result := Command(SetArgs(Key, Value, 'EX', Ex, Options)).Kind = rkStatus;
end;

function TRedis.PSet(const Key, Value: string; Px: Int64;
  Options: TRedisSetOptions): Boolean;
begin
  Result := Command(SetArgs(Key, Value, 'PX', Px, Options)).Kind = rkStatus;
end;

function TRedis.Del(const Names: array of string): Int64;
begin
  Result := Number(WithKeys('DEL', Names));
end;

function TRedis.Exists(const Names: array of string): Int64;
begin
  Result := Number(WithKeys('EXISTS', Names));
end;

function TRedis.Expire(const Key: string; Seconds: Int64): Boolean;
begin
  { 0 when there is no such key }
  Result := Number(Command(['EXPIRE', Key, IntToStr(Seconds)])) = 1;
end;

function TRedis.Persist(const Key: string): Boolean;
begin
  Result := Number(Command(['PERSIST', Key])) = 1;
end;

function TRedis.Ttl(const Key: string): Int64;
begin
  { seconds left; -1 without a limit, -2 without the key }
  Result := Number(Command(['TTL', Key]));
end;

function TRedis.Incr(const Key: string; By: Int64): Int64;
begin
  Result := Number(Command(['INCRBY', Key, IntToStr(By)]));
end;

function TRedis.Decr(const Key: string; By: Int64): Int64;
begin
  Result := Number(Command(['DECRBY', Key, IntToStr(By)]));
end;

function TRedis.IncrByFloat(const Key: string; By: Double): Double;
begin
  { Redis answers with a text, for its numbers have no fraction }
  Result := Json.PythonFloatParse(Command(['INCRBYFLOAT', Key,
    FloatText(By)]).Text);
end;

function TRedis.Append(const Key, Value: string): Int64;
begin
  Result := Number(Command(['APPEND', Key, Value]));
end;

function TRedis.StrLen(const Key: string): Int64;
begin
  Result := Number(Command(['STRLEN', Key]));
end;

procedure TRedis.MSet(const NamesAndValues: array of string);
begin
  WithKeys('MSET', NamesAndValues);
end;

function TRedis.MGet(const Names: array of string): TRedisReplyArray;
var
  R: TRedisReply;
  I: Integer;
begin
  R := WithKeys('MGET', Names);
  Result := nil;
  { a missing key is an item of the kind rkNone }
  SetLength(Result, Length(R.Items));
  for I := 0 to High(R.Items) do
    Result[I] := R.Items[I];
end;

function TRedis.TypeOf_(const Key: string): string;
begin
  Result := Command(['TYPE', Key]).Text;
end;

procedure TRedis.Rename(const Key, NewKey: string);
begin
  Command(['RENAME', Key, NewKey]);
end;

function TRedis.Keys(const Pattern: string): TStringArray;
begin
  Result := Strings(Command(['KEYS', Pattern]));
end;

function TRedis.ScanKeys(const Pattern: string; Count: Integer):
  TStringArray;
var
  Cursor: string;
  R: TRedisReply;
begin
  Result := nil;
  { the server gives a part and a cursor for the next one, which is 0 at the
    end }
  Cursor := '0';
  repeat
    { COUNT is only a hint for the size of a part }
    R := Command(['SCAN', Cursor, 'MATCH', Pattern, 'COUNT',
      IntToStr(Count)]);
    { the cursor and the list of names; a name can come more than once }
    if Length(R.Items) <> 2 then
      raise ERedisInvalidResponse.Create('SCAN has two results');
    Cursor := R.Items[0].Text;
    Result := Joined(Result, Strings(R.Items[1]));
  until Cursor = '0';
end;

function TRedis.HSet(const Key, Field, Value: string): Int64;
begin
  Result := Number(Command(['HSET', Key, Field, Value]));
end;

function TRedis.HSetAll(const Key: string;
  const FieldsAndValues: array of string): Int64;
begin
  { fields and values take turns }
  if (Length(FieldsAndValues) = 0) or Odd(Length(FieldsAndValues)) then
    raise ERedisDataError.Create('each field needs a value');
  Result := Number(Command(Joined(['HSET', Key], FieldsAndValues)));
end;

function TRedis.HGet(const Key, Field: string; out Value: string): Boolean;
begin
  Result := TextReply(Command(['HGET', Key, Field]), Value);
end;

function PairsOf(const R: TRedisReply): TRedisPairArray;
var
  I: Integer;
begin
  Result := nil;
  { name and value take turns in the reply }
  SetLength(Result, Length(R.Items) div 2);
  for I := 0 to High(Result) do
  begin
    Result[I].Name := R.Items[2 * I].Text;
    Result[I].Value := R.Items[2 * I + 1].Text;
  end;
end;

function TRedis.HGetAll(const Key: string): TRedisPairArray;
begin
  Result := PairsOf(Command(['HGETALL', Key]));
end;

function TRedis.HDel(const Key: string; const Fields: array of string):
  Int64;
begin
  Result := Number(Command(Joined(['HDEL', Key], Fields)));
end;

function TRedis.HExists(const Key, Field: string): Boolean;
begin
  Result := Number(Command(['HEXISTS', Key, Field])) = 1;
end;

function TRedis.HKeys(const Key: string): TStringArray;
begin
  Result := Strings(Command(['HKEYS', Key]));
end;

function TRedis.HVals(const Key: string): TStringArray;
begin
  Result := Strings(Command(['HVALS', Key]));
end;

function TRedis.HLen(const Key: string): Int64;
begin
  Result := Number(Command(['HLEN', Key]));
end;

function TRedis.HIncrBy(const Key, Field: string; By: Int64): Int64;
begin
  Result := Number(Command(['HINCRBY', Key, Field, IntToStr(By)]));
end;

function TRedis.LPush(const Key: string; const Values: array of string):
  Int64;
begin
  Result := Number(Command(Joined(['LPUSH', Key], Values)));
end;

function TRedis.RPush(const Key: string; const Values: array of string):
  Int64;
begin
  Result := Number(Command(Joined(['RPUSH', Key], Values)));
end;

function TRedis.LPop(const Key: string; out Value: string): Boolean;
begin
  Result := TextReply(Command(['LPOP', Key]), Value);
end;

function TRedis.RPop(const Key: string; out Value: string): Boolean;
begin
  Result := TextReply(Command(['RPOP', Key]), Value);
end;

function TRedis.BLPop(const Names: array of string; Timeout: Double;
  out Item: TRedisPair): Boolean;
var
  R: TRedisReply;
begin
  Connect;
  { the server waits, and so has this side to }
  { 0 waits for ever }
  if (FTimeout > 0) and ((Timeout = 0) or (Timeout >= FTimeout)) then
    FSock.SetTimeout(SocketX.TimeoutNone);
  try
    R := Command(Joined(Joined(['BLPOP'], Names), [FloatText(Timeout)]));
  finally
    { the normal limit again, even after an error; the connection may be gone
      }
    if (FTimeout > 0) and (FSock <> nil) then
      FSock.SetTimeout(FTimeout);
  end;
  { nil when nothing came in time }
  Result := (R.Kind = rkList) and (Length(R.Items) = 2);
  Item.Name := '';
  Item.Value := '';
  if Result then
  begin
    Item.Name := R.Items[0].Text;
    Item.Value := R.Items[1].Text;
  end;
end;

function TRedis.LRange(const Key: string; First, Last: Int64):
  TStringArray;
begin
  Result := Strings(Command(['LRANGE', Key, IntToStr(First),
    IntToStr(Last)]));
end;

function TRedis.LLen(const Key: string): Int64;
begin
  Result := Number(Command(['LLEN', Key]));
end;

function TRedis.LIndex(const Key: string; Index: Int64;
  out Value: string): Boolean;
begin
  Result := TextReply(Command(['LINDEX', Key, IntToStr(Index)]), Value);
end;

procedure TRedis.LSet(const Key: string; Index: Int64;
  const Value: string);
begin
  Command(['LSET', Key, IntToStr(Index), Value]);
end;

function TRedis.LRem(const Key: string; Count: Int64;
  const Value: string): Int64;
begin
  Result := Number(Command(['LREM', Key, IntToStr(Count), Value]));
end;

procedure TRedis.LTrim(const Key: string; First, Last: Int64);
begin
  Command(['LTRIM', Key, IntToStr(First), IntToStr(Last)]);
end;

function TRedis.SAdd(const Key: string; const Values: array of string):
  Int64;
begin
  Result := Number(Command(Joined(['SADD', Key], Values)));
end;

function TRedis.SRem(const Key: string; const Values: array of string):
  Int64;
begin
  Result := Number(Command(Joined(['SREM', Key], Values)));
end;

function TRedis.SIsMember(const Key, Value: string): Boolean;
begin
  Result := Number(Command(['SISMEMBER', Key, Value])) = 1;
end;

function TRedis.SCard(const Key: string): Int64;
begin
  Result := Number(Command(['SCARD', Key]));
end;

function TRedis.SMembers(const Key: string): TStringArray;
begin
  Result := Strings(Command(['SMEMBERS', Key]));
end;

function TRedis.SInter(const Names: array of string): TStringArray;
begin
  Result := Strings(WithKeys('SINTER', Names));
end;

function TRedis.SUnion(const Names: array of string): TStringArray;
begin
  Result := Strings(WithKeys('SUNION', Names));
end;

function TRedis.SDiff(const Names: array of string): TStringArray;
begin
  Result := Strings(WithKeys('SDIFF', Names));
end;

function TRedis.ZAdd(const Key, Member: string; Score: Double): Int64;
begin
  Result := ZAdd(Key, [Member], [Score]);
end;

function TRedis.ZAdd(const Key: string; const Members: array of string;
  const Scores: array of Double): Int64;
var
  Args: TStringArray;
  I: Integer;
begin
  if (Length(Members) = 0) or (Length(Members) <> Length(Scores)) then
    raise ERedisDataError.Create('each member needs a score');
  Args := Joined(['ZADD'], [Key]);
  for I := 0 to High(Members) do
    Args := Joined(Args, [FloatText(Scores[I]), Members[I]]);
  Result := Number(Command(Args));
end;

function TRedis.ZScore(const Key, Member: string; out Score: Double):
  Boolean;
var
  S: string;
begin
  Score := 0;
  Result := TextReply(Command(['ZSCORE', Key, Member]), S);
  if Result then
    Score := Json.PythonFloatParse(S);
end;

function TRedis.ZRange(const Key: string; First, Last: Int64):
  TStringArray;
begin
  { First and Last count from 0, negative ones from the end }
  Result := Strings(Command(['ZRANGE', Key, IntToStr(First),
    IntToStr(Last)]));
end;

function TRedis.ZRevRange(const Key: string; First, Last: Int64):
  TStringArray;
begin
  Result := Strings(Command(['ZREVRANGE', Key, IntToStr(First),
    IntToStr(Last)]));
end;

function TRedis.ZRangeWithScores(const Key: string; First, Last: Int64):
  TRedisScoreArray;
var
  P: TRedisPairArray;
  I: Integer;
begin
  P := PairsOf(Command(['ZRANGE', Key, IntToStr(First), IntToStr(Last),
    'WITHSCORES']));
  Result := nil;
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
  begin
    Result[I].Name := P[I].Name;
    Result[I].Score := Json.PythonFloatParse(P[I].Value);
  end;
end;

function TRedis.ZRangeByScore(const Key: string; Min, Max: Double):
  TStringArray;
begin
  Result := Strings(Command(['ZRANGEBYSCORE', Key, FloatText(Min),
    FloatText(Max)]));
end;

function TRedis.ZRank(const Key, Member: string): Int64;
var
  R: TRedisReply;
begin
  R := Command(['ZRANK', Key, Member]);
  { -1: no such member }
  Result := -1;
  if R.Kind = rkInt then
    Result := R.Int;
end;

function TRedis.ZIncrBy(const Key: string; Amount: Double;
  const Member: string): Double;
begin
  Result := Json.PythonFloatParse(Command(['ZINCRBY', Key,
    FloatText(Amount), Member]).Text);
end;

function TRedis.ZCard(const Key: string): Int64;
begin
  Result := Number(Command(['ZCARD', Key]));
end;

function TRedis.ZRem(const Key: string; const Members: array of string):
  Int64;
begin
  Result := Number(Command(Joined(['ZREM', Key], Members)));
end;

{ ---- TRedisPipeline ---- }

constructor TRedisPipeline.Create(AClient: TRedis; ATransaction: Boolean);
begin
  inherited Create;
  FClient := AClient;
  FTransaction := ATransaction;
end;

destructor TRedisPipeline.Destroy;
begin
  try
    Reset;
  except
    { the server forgets the keys with the connection }
    on E: ERedisError do FClient.Close;
  end;
  inherited Destroy;
end;

procedure TRedisPipeline.Watch(const Keys: array of string);
begin
  { a WATCH counts only before the commands }
  if FCommands <> nil then
    raise ERedisError.Create('Cannot issue a WATCH after a MULTI');
  FClient.WithKeys('WATCH', Keys);
  FWatching := True;
end;

procedure TRedisPipeline.Unwatch;
begin
  if FWatching then
    FClient.Command(['UNWATCH']);
  FWatching := False;
end;

{ the commands are only kept here }
procedure TRedisPipeline.Add(const Args: array of string);
begin
  if Length(Args) = 0 then
    raise ERedisDataError.Create('a command needs a name');
  { a copy of the arguments }
  Insert(Joined(Args, []), FCommands, Length(FCommands));
end;

function TRedisPipeline.Count: Integer;
begin
  Result := Length(FCommands);
end;

procedure TRedisPipeline.Reset;
begin
  FCommands := nil;
  Unwatch;
end;

function TRedisPipeline.Execute(RaiseOnError: Boolean): TRedisReplyArray;
var
  Data, Text: string;
  R: TRedisReply;
  I, N: Integer;
  Multi: Boolean;
begin
  Result := nil;
  N := Length(FCommands);
  if N = 0 then
  begin
    { nothing to do, but the watched keys are let go }
    Unwatch;
    Exit;
  end;
  { watched keys have a meaning only for a transaction }
  Multi := FTransaction or FWatching;
  Data := '';
  for I := 0 to N - 1 do
    { all commands go out together, so the way to the server is made only once
      }
    Data := Data + RedisPack(FCommands[I]);
  if Multi then
    { the server runs what is between MULTI and EXEC without others in between
      }
    Data := RedisPack(['MULTI']) + Data + RedisPack(['EXEC']);
  { forgotten before the sending: an error does not leave them for a second
    try }
  FCommands := nil;
  { EXEC ends the watching in any case }
  FWatching := False;
  FClient.Connect;
  FClient.Send(Data);
  if Multi then
  begin
    { the OK for MULTI }
    FClient.Checked(FClient.ReadReply);
    { each is QUEUED or refused at once; all have to be read }
    Text := '';
    for I := 1 to N do
    begin
      R := FClient.ReadReply;
      { the first refusal tells most }
      if (R.Kind = rkError) and (Text = '') then
        Text := R.Text;
    end;
    { the reply to EXEC: a list with the replies of all commands }
    R := FClient.ReadReply;
    if R.Kind = rkError then
    begin
      { the reason is in the refusal, not in the error of EXEC }
      if Text <> '' then
        R.Text := Text;
      FClient.Checked(R);
    end;
    { nil: a watched key was changed by somebody else, nothing was done }
    if R.Kind = rkNone then
      raise ERedisWatchError.Create('Watched variable changed.');
    SetLength(Result, Length(R.Items));
    for I := 0 to High(R.Items) do
      Result[I] := R.Items[I];
  end
  else
  begin
    SetLength(Result, N);
    { every reply is read, errors too, so that the next command finds its own
      }
    for I := 0 to N - 1 do
      Result[I] := FClient.ReadReply;
  end;
  { the first error, only after all replies were read }
  if RaiseOnError then
    for I := 0 to High(Result) do
      FClient.Checked(Result[I]);
end;

{ ---- TRedisPubSub ---- }

constructor TRedisPubSub.Create(AClient: TRedis;
  AIgnoreSubscribeMessages: Boolean);
begin
  inherited Create;
  { a connection of its own, for after SUBSCRIBE no other commands are allowed
    }
  FClient := TRedis.Create(AClient.FHost, AClient.FPort, AClient.FDb,
    AClient.FPassword, AClient.FUser, AClient.FTimeout);
  IgnoreSubscribeMessages := AIgnoreSubscribeMessages;
end;

destructor TRedisPubSub.Destroy;
begin
  FClient.Free;
  inherited Destroy;
end;

procedure TRedisPubSub.Send(const Name: string;
  const Channels: array of string);
begin
  FClient.Connect;
  { the answers come as messages, so nothing is read here }
  FClient.Send(RedisPack(Joined([Name], Channels)));
end;

procedure TRedisPubSub.Subscribe(const Channels: array of string);
begin
  Send('SUBSCRIBE', Channels);
end;

procedure TRedisPubSub.Unsubscribe(const Channels: array of string);
begin
  Send('UNSUBSCRIBE', Channels);
end;

procedure TRedisPubSub.PSubscribe(const Patterns: array of string);
begin
  Send('PSUBSCRIBE', Patterns);
end;

procedure TRedisPubSub.PUnsubscribe(const Patterns: array of string);
begin
  Send('PUNSUBSCRIBE', Patterns);
end;

function TRedisPubSub.GetMessage(Timeout: Double;
  out Message: TRedisMessage): Boolean;
var
  R: TRedisReply;
  Last: Integer;
begin
  Message := Default(TRedisMessage);
  Result := False;
  repeat
    if FClient.FSock = nil then
      raise ERedisError.Create('pubsub connection not set: did you forget ' +
        'to call subscribe() or psubscribe()?');
    { nothing is left from the last reading }
    if FClient.FAt > Length(FClient.FBuffer) then
    begin
      { waits for the first byte only; the rest of a message follows }
      { a limit of 0 would mean something else for the socket }
      if Timeout <= 0 then
        Timeout := 0.0001;
      FClient.FSock.SetTimeout(Timeout);
      try
        FClient.FBuffer := FClient.FSock.RecvStr(65536);
        FClient.FAt := 1;
      except
        on E: EPyTimeoutError do Exit(False);
      end;
      if FClient.FBuffer = '' then
      begin
        FClient.Close;
        raise ERedisConnectionError.Create('Connection closed by server.');
      end;
      { the normal limit for the rest of the message }
      if FClient.FTimeout > 0 then
        FClient.FSock.SetTimeout(FClient.FTimeout)
      else
        FClient.FSock.SetTimeout(SocketX.TimeoutNone);
    end;
    R := FClient.Checked(FClient.ReadReply);
    Last := High(R.Items);
    { kind, channel and data; with a pattern there are four parts }
    if Last < 2 then
      raise ERedisInvalidResponse.Create('this is no message');
    Message.Kind := R.Items[0].Text;
    Message.Pattern := '';
    if Message.Kind = 'pmessage' then
      Message.Pattern := R.Items[1].Text;
    { counted from the end, for that is the same with and without a pattern }
    Message.Channel := R.Items[Last - 1].Text;
    Message.Data := R.Items[Last].Text;
    { for a subscription the last part is the number of channels }
    if R.Items[Last].Kind = rkInt then
      Message.Data := IntToStr(R.Items[Last].Int);
    Result := (Message.Kind = 'message') or (Message.Kind = 'pmessage') or
      not IgnoreSubscribeMessages;
  { messages about subscriptions are skipped if that is wanted }
  until Result;
end;

end.
