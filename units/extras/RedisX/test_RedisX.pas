program test_RedisX;

{ Console test runner for RedisX (units/extras). A thread plays the server
  with the bytes that a real one has sent (src/redisx_goldens.py), and
  checks that the requests are those of redis-py. Where redis-server is
  installed, pipelines and channels are tried with it, too. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Process, PyTypes, TestKit, PyArgs, SocketX, RedisX;

{$I redisx_goldens.inc}

type
  { answers the requests of the table in turn }
  TPlayer = class(TThread)
  private
    FListener: TPySocket;
  protected
    procedure Execute; override;
  public
    Port: Integer;
    { the first request that was wrong }
    Wrong: string;
    constructor Create;
    destructor Destroy; override;
  end;

constructor TPlayer.Create;
begin
  FListener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := FListener.GetSockName.Port;
  inherited Create(False);
end;

destructor TPlayer.Destroy;
begin
  inherited Destroy;
  FListener.Free;
end;

procedure TPlayer.Execute;
var
  Sock: TPySocket;
  I, P: Integer;
  Got, Part: RawByteString;
begin
  Sock := FListener.Accept;
  try
    for I := 0 to High(REDIS_GOLDENS) do
    begin
      Got := '';
      while Length(Got) < Length(REDIS_GOLDENS[I].Sent) do
      begin
        Part := Sock.RecvStr(4096);
        if Part = '' then
          Break;
        Got := Got + Part;
      end;
      if (Got <> REDIS_GOLDENS[I].Sent) and (Wrong = '') then
        Wrong := Format('request %d: ', [I]) + Got;
      if Got = '' then
        Break;
      { in two parts, to see that the client waits for the rest }
      P := Length(REDIS_GOLDENS[I].Got) div 2;
      Sock.SendAllStr(Copy(REDIS_GOLDENS[I].Got, 1, P));
      if I mod 10 = 0 then
        Sleep(5);
      Sock.SendAllStr(Copy(REDIS_GOLDENS[I].Got, P + 1, MaxInt));
    end;
  finally
    Sock.Close;
    Sock.Free;
  end;
end;

var
  Step: Integer = 0;

procedure Want(const Got: string);
begin
  TestKit.CheckStr(REDIS_GOLDENS[Step].Want, Got, 'step ' + IntToStr(Step));
  Inc(Step);
end;

procedure Want(N: Int64);
begin
  Want(IntToStr(N));
end;

procedure WantBool(B: Boolean; const IfNot: string = 'False');
begin
  if B then
    Want('True')
  else
    Want(IfNot);
end;

function Quoted(const S: string): string;
begin
  Result := PyArgs.PyRepr(S);
end;

function List(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Quoted(A[I]);
  end;
end;

procedure TestRecorded;
var
  Player: TPlayer;
  R: TRedis;
  S, T: string;
  X: Double;
  Item: TRedisPair;
  Many: TRedisReplyArray;
  Pairs: TRedisPairArray;
  Scores: TRedisScoreArray;
  Names: TStringArray;
  I: Integer;

  procedure WantText(Found: Boolean);
  begin
    if Found then
      Want(Quoted(S))
    else
      Want('None');
  end;

begin
  Player := TPlayer.Create;
  R := TRedis.Create('127.0.0.1', Player.Port, 0, '', '', 20);
  try
    WantBool(R.Ping);
    WantBool(R.Set_('quote.1', 'Früh "auf"'#13#10, 60));
    WantText(R.Get('quote.1', S));
    WantText(R.Get('nothing', S));
    WantBool(R.Set_('quote.1', 'x', 0, [rsNx]), 'None');
    WantBool(R.Set_('other', 'x', 0, [rsXx]), 'None');
    WantBool(R.PSet('milli', 'y', 90000));
    WantBool(R.Set_('quote.1', 'z', 0, [rsKeepTtl]));
    Want(R.Ttl('quote.1'));
    Want(R.Ttl('nothing'));
    WantBool(R.Expire('quote.1', 100));
    WantBool(R.Persist('quote.1'));
    Want(R.Ttl('quote.1'));
    Want(R.Exists(['quote.1', 'nothing']));
    Want(R.Del(['quote.1', 'milli', 'nothing']));
    Want(R.Incr('n'));
    Want(R.Incr('n', 10));
    Want(R.Decr('n', 3));
    Want(PyArgs.PyRepr(R.IncrByFloat('n', 0.5)));
    Want(R.Append('n', '!'));
    Want(R.StrLen('n'));
    try
      Want(R.Incr('n'));
    except
      on E: ERedisResponseError do Want('ResponseError: ' + E.Message);
    end;
    R.MSet(['a', '1', 'b', 'two']);
    WantBool(True);
    Many := R.MGet(['a', 'none', 'b']);
    TestKit.Check(Many[1].Kind = rkNone, 'a key that is not there');
    Want('[' + Quoted(Many[0].Text) + ', None, ' + Quoted(Many[2].Text) +
      ']');
    Want(Quoted(R.TypeOf_('a')));
    R.Rename('a', 'c');
    WantBool(True);
    try
      R.Rename('a', 'c');
      Want('');
    except
      on E: ERedisResponseError do Want('ResponseError: ' + E.Message);
    end;
    Names := R.Keys('[bc]');
    T := Names[0];
    Names[0] := Names[1];
    Names[1] := T;
    Want('[' + List(Names) + ']');
    Want(R.DbSize);

    Want(R.HSet('h', 'name', 'Ann'));
    Want(R.HSetAll('h', ['age', '30', 'town', '']));
    WantText(R.HGet('h', 'name', S));
    WantText(R.HGet('h', 'no', S));
    Pairs := R.HGetAll('h');
    T := '';
    for I := 0 to High(Pairs) do
    begin
      if I > 0 then
        T := T + ', ';
      T := T + '(' + Quoted(Pairs[I].Name) + ', ' + Quoted(Pairs[I].Value) +
        ')';
    end;
    Want('[' + T + ']');
    TestKit.CheckInt(0, Length(R.HGetAll('no')), 'no hash');
    Want('{}');
    Want(R.HDel('h', ['town', 'no']));
    WantBool(R.HExists('h', 'age'));
    Want('[' + List(R.HKeys('h')) + ']');
    Want('[' + List(R.HVals('h')) + ']');
    Want(R.HLen('h'));
    Want(R.HIncrBy('h', 'age', 5));

    Want(R.RPush('l', ['b', 'c', 'd']));
    Want(R.LPush('l', ['a']));
    Want('[' + List(R.LRange('l', 0, -1)) + ']');
    Want(R.LLen('l'));
    WantText(R.LPop('l', S));
    WantText(R.RPop('l', S));
    WantText(R.LIndex('l', 0, S));
    R.LSet('l', 0, 'B');
    WantBool(True);
    Want(R.LRem('l', 0, 'c'));
    R.LTrim('l', 0, 0);
    WantBool(True);
    TestKit.Check(R.BLPop(['l'], 1, Item), 'BLPop');
    Want('(' + Quoted(Item.Name) + ', ' + Quoted(Item.Value) + ')');
    WantText(R.LPop('l', S));

    Want(R.SAdd('s', ['x', 'y', 'x']));
    Want(R.SAdd('t', ['y', 'z']));
    Want(Ord(R.SIsMember('s', 'x')));
    Want(R.SCard('s'));
    Want('{' + List(R.SInter(['s', 't'])) + '}');
    Want(R.SRem('s', ['x', 'q']));
    Want('{' + List(R.SMembers('s')) + '}');
    Want(Length(R.SUnion(['s', 't'])));
    Want('{' + List(R.SDiff(['t', 's'])) + '}');

    Want(R.ZAdd('z', ['ann', 'bob', 'eve'], [3, 1.5, 2]));
    TestKit.Check(R.ZScore('z', 'bob', X), 'ZScore');
    Want(PyArgs.PyRepr(X));
    WantBool(R.ZScore('z', 'no', X), 'None');
    Want('[' + List(R.ZRange('z', 0, -1)) + ']');
    Want('[' + List(R.ZRevRange('z', 0, 1)) + ']');
    Scores := R.ZRangeWithScores('z', 0, -1);
    T := '';
    for I := 0 to High(Scores) do
    begin
      if I > 0 then
        T := T + ', ';
      T := T + '(' + Quoted(Scores[I].Name) + ', ' +
        PyArgs.PyRepr(Scores[I].Score) + ')';
    end;
    Want('[' + T + ']');
    Want('[' + List(R.ZRangeByScore('z', 1.5, 2)) + ']');
    Want(R.ZRank('z', 'eve'));
    TestKit.CheckInt(-1, R.ZRank('z', 'no'), 'no rank');
    Want('None');
    Want(PyArgs.PyRepr(R.ZIncrBy('z', 2, 'bob')));
    Want(R.ZCard('z'));
    Want(R.ZRem('z', ['bob']));
    try
      Want(R.LPush('z', ['a']));
    except
      on E: ERedisResponseError do Want('ResponseError: ' + E.Message);
    end;
    Want(Quoted(R.Eval('redis.call(''SET'', KEYS[1], ARGV[1]) return ' +
      'redis.call(''GET'', KEYS[1])', ['e'], ['from Lua']).Text));
    Want(R.Publish('news', 'nobody hears'));
    try
      R.Command(['NONSENSE', '1']);
      Want('');
    except
      on E: ERedisResponseError do Want('ResponseError: ' + E.Message);
    end;
    R.FlushDb;
    WantBool(True);

    { the server has gone now }
    T := '';
    try
      R.Ping;
    except
      on E: ERedisConnectionError do T := 'lost';
    end;
    TestKit.CheckStr('lost', T, 'the connection is lost');
    Player.WaitFor;
    TestKit.CheckStr('', Player.Wrong, 'the requests are those of redis-py');
    TestKit.CheckInt(Length(REDIS_GOLDENS), Step, 'all steps');
  finally
    R.Free;
    Player.Free;
  end;
end;

procedure TestArguments;
var
  R: TRedis;
  Count: Integer;

  procedure Bad(Options: TRedisSetOptions; Ex: Int64);
  begin
    try
      R.Set_('k', 'v', Ex, Options);
    except
      on E: ERedisDataError do Inc(Count);
    end;
  end;

var
  Msg: string;
  Sock: TPySocket;
  Port: Integer;
begin
  { a port where nobody listens }
  Sock := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := Sock.GetSockName.Port;
  Sock.Close;
  Sock.Free;
  R := TRedis.Create('127.0.0.1', Port);
  try
    Count := 0;
    Bad([rsNx, rsXx], 0);
    Bad([rsKeepTtl], 5);
    Bad([], -1);
    TestKit.CheckInt(3, Count, 'bad arguments');
    Msg := '';
    try
      R.Ping;
    except
      on E: ERedisConnectionError do Msg := Copy(E.Message, 1, 19);
    end;
    TestKit.CheckStr('Error connecting to', Msg, 'nobody there');
  finally
    R.Free;
  end;
end;

procedure TestServer(const Exe: string);
var
  Server: TProcess;
  R, Other: TRedis;
  Pipe: TRedisPipeline;
  Replies: TRedisReplyArray;
  Sub: TRedisPubSub;
  M: TRedisMessage;
  Sock: TPySocket;
  Port, I: Integer;
  Msg, Config: string;
  Item: TRedisPair;
  Lines: TStringList;
begin
  Config := '';
  Sock := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := Sock.GetSockName.Port;
  Sock.Close;
  Sock.Free;
  Server := TProcess.Create(nil);
  R := TRedis.Create('127.0.0.1', Port, 1, 'secret', '', 20);
  Other := TRedis.Create('127.0.0.1', Port, 1, 'secret');
  Pipe := nil;
  Sub := nil;
  try
    Server.Executable := Exe;
    Config := GetTempFileName('', 'redis');
    Lines := TStringList.Create;
    Lines.AddStrings(['port ' + IntToStr(Port), 'bind 127.0.0.1',
      'requirepass secret', 'save ""', 'logfile /dev/null']);
    Lines.SaveToFile(Config);
    Lines.Free;
    Server.Parameters.Add(Config);
    Server.Options := [poNoConsole];
    Server.Execute;
    for I := 1 to 200 do
    begin
      try
        if R.Ping then
          Break;
      except
        on E: ERedisConnectionError do ;
      end;
      Sleep(50);
    end;
    TestKit.Check(R.Ping, 'a real server');

    Pipe := TRedisPipeline.Create(R);
    Pipe.Add(['SET', 'a', '1']);
    Pipe.Add(['INCRBY', 'a', '5']);
    Pipe.Add(['GET', 'a']);
    TestKit.CheckInt(3, Pipe.Count, 'commands in the pipeline');
    Replies := Pipe.Execute;
    TestKit.CheckInt(3, Length(Replies), 'replies');
    TestKit.CheckStr('6', Replies[2].Text, 'the last reply');
    TestKit.CheckInt(0, Pipe.Count, 'empty again');
    { an error does not stop the others }
    Pipe.Add(['LPUSH', 'a', 'x']);
    Pipe.Add(['SET', 'b', '2']);
    Replies := Pipe.Execute(False);
    TestKit.Check(Replies[0].Kind = rkError, 'an error in the replies');
    TestKit.CheckStr('2', R.Get('b'), 'the next one was carried out');
    { a command that is refused at once ends the transaction }
    Pipe.Add(['SET', 'b', '3']);
    Pipe.Add(['NONSENSE']);
    Msg := '';
    try
      Pipe.Execute;
    except
      on E: ERedisResponseError do Msg := Copy(E.Message, 1, 15);
    end;
    TestKit.CheckStr('unknown command', Msg, 'refused');
    TestKit.CheckStr('2', R.Get('b'), 'nothing was carried out');
    { watched keys }
    Pipe.Watch(['a']);
    Pipe.Add(['SET', 'a', '7']);
    Pipe.Execute;
    TestKit.CheckStr('7', R.Get('a'), 'nobody has changed it');
    Pipe.Watch(['a']);
    Other.Incr('a');
    Pipe.Add(['SET', 'a', '100']);
    Msg := '';
    try
      Pipe.Execute;
    except
      on E: ERedisWatchError do Msg := E.Message;
    end;
    TestKit.CheckStr('Watched variable changed.', Msg, 'a watched key');
    TestKit.CheckStr('8', R.Get('a'), 'the change of the other one stays');
    FreeAndNil(Pipe);
    Pipe := TRedisPipeline.Create(R, False);
    for I := 1 to 500 do
      Pipe.Add(['SET', 'key' + IntToStr(I), StringOfChar('x', I)]);
    TestKit.CheckInt(500, Length(Pipe.Execute), 'a long pipeline');
    TestKit.CheckInt(500, Length(R.ScanKeys('key*', 50)), 'ScanKeys');
    TestKit.CheckInt(300, Length(R.Get('key300')), 'a long value');
    TestKit.Check(not R.BLPop(['none'], 0.1, Item), 'BLPop has waited');

    Sub := TRedisPubSub.Create(R);
    Sub.Subscribe(['news', 'weather']);
    Sub.PSubscribe(['sport.*']);
    for I := 1 to 3 do
    begin
      TestKit.Check(Sub.GetMessage(10, M), 'the subscription');
      TestKit.CheckStr(IntToStr(I), M.Data, 'number of subscriptions');
    end;
    TestKit.CheckStr('psubscribe', M.Kind, 'to a pattern');
    TestKit.CheckInt(1, R.Publish('news', 'hello'), 'one has heard it');
    TestKit.CheckInt(1, R.Publish('sport.golf', 'par'), 'and this');
    R.Publish('other', 'not for us');
    TestKit.Check(Sub.GetMessage(10, M), 'a message');
    TestKit.CheckStr('message news hello', M.Kind + ' ' + M.Channel + ' ' +
      M.Data, 'the message');
    TestKit.Check(Sub.GetMessage(10, M), 'another message');
    TestKit.CheckStr('pmessage sport.* sport.golf par', M.Kind + ' ' +
      M.Pattern + ' ' + M.Channel + ' ' + M.Data, 'by a pattern');
    TestKit.Check(not Sub.GetMessage(0.05, M), 'no more');
    Sub.IgnoreSubscribeMessages := True;
    Sub.Unsubscribe(['news']);
    R.Publish('weather', 'rain');
    TestKit.Check(Sub.GetMessage(10, M), 'after Unsubscribe');
    TestKit.CheckStr('rain', M.Data, 'the message that matters');

    { a wrong password }
    Other.Free;
    Other := TRedis.Create('127.0.0.1', Port, 0, 'wrong');
    Msg := '';
    try
      Other.Ping;
    except
      on E: ERedisAuthenticationError do Msg := E.ClassName;
    end;
    TestKit.CheckStr('ERedisAuthenticationError', Msg, 'a wrong password');
  finally
    Pipe.Free;
    Sub.Free;
    R.Free;
    Other.Free;
    if Server.Running then
      Server.Terminate(0);
    Server.Free;
    DeleteFile(Config);
  end;
end;

var
  Exe: string;
begin
  TestRecorded;
  TestArguments;
  Exe := ExeSearch('redis-server', GetEnvironmentVariable('PATH'));
  if Exe <> '' then
    TestServer(Exe)
  else
    WriteLn('no redis-server here: pipelines and channels were not tried');
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
