program test_Postgres;

{ Tests of the unit Postgres. A server made of a few prepared answers checks
  the ways to log in and what happens when the line breaks. Where the
  programs of PostgreSQL are installed a server of its own is started in a
  new directory, and everything else is tried with it; the variable
  POSTGRES_BIN tells where the programs are if they are elsewhere. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$ifdef unix}cthreads, BaseUnix,{$endif}
  Classes, SysUtils, Math, DateUtils, Process, PyTypes, SocketX, HashLib,
  Base64X, Tables, TablesText, TablesSql, Postgres, PostgresTables,
  TestKit;

type
  TLoginKind = (lkTrust, lkPlain, lkMd5, lkScram, lkWrongSign, lkUnknown,
    lkRefused, lkGarbled, lkCut);

  { answers one client }
  TPretender = class(TThread)
  private
    FListener, FClient: TPySocket;
    FKind: TLoginKind;
    function ReadBytes(Count: Integer): string;
    function ReadBlock: string;
    procedure Say(Kind: Char; const Data: string);
    procedure Serve;
  protected
    procedure Execute; override;
  public
    Port: Integer;
    { the password that it got }
    Fault, Startup, Asked: string;
    constructor Create(Kind: TLoginKind);
    destructor Destroy; override;
  end;

function Number4(V: LongWord): string;
begin
  Result := Chr(V shr 24) + Chr(V shr 16 and 255) + Chr(V shr 8 and 255) +
    Chr(V and 255);
end;

constructor TPretender.Create(Kind: TLoginKind);
begin
  FKind := Kind;
  FListener := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := FListener.GetSockName.Port;
  inherited Create(False);
end;

destructor TPretender.Destroy;
begin
  inherited Destroy;
  FListener.Close;
  FListener.Free;
end;

function TPretender.ReadBytes(Count: Integer): string;
var
  Part: string;
begin
  Result := '';
  while Length(Result) < Count do
  begin
    Part := FClient.RecvStr(Count - Length(Result));
    if Part = '' then
      raise Exception.Create('the client has gone');
    Result := Result + Part;
  end;
end;

{ without its kind }
function TPretender.ReadBlock: string;
var
  S: string;
begin
  S := ReadBytes(5);
  Result := ReadBytes(Ord(S[4]) * 256 + Ord(S[5]) - 4);
end;

procedure TPretender.Say(Kind: Char; const Data: string);
begin
  FClient.SendAllStr(Kind + Number4(Length(Data) + 4) + Data);
end;

function Digest(const S: string): string;
var
  H: THashState;
begin
  H := HashLib.Md5(HashLib.StrToBytes(S));
  Result := H.HexDigest;
  H.Free;
end;

function Hmac(const Key: TByteArray; const S: string): TByteArray;
begin
  Result := HashLib.HmacDigest(Key, HashLib.StrToBytes(S), haSHA256);
end;

procedure TPretender.Serve;
var
  S, First, Last, Nonce, Middle, All: string;
  Salted, Key, Stored: TByteArray;
  H: THashState;
  I: Integer;
begin
  S := ReadBytes(4);
  Startup := ReadBytes(Ord(S[3]) * 256 + Ord(S[4]) - 4);
  if Length(Startup) = 4 then
  begin
    { asks for TLS }
    FClient.SendAllStr('N');
    S := ReadBytes(4);
    Startup := ReadBytes(Ord(S[3]) * 256 + Ord(S[4]) - 4);
  end;
  case FKind of
    lkPlain:
      begin
        Say('R', Number4(3));
        Asked := ReadBlock;
      end;
    lkMd5:
      begin
        Say('R', Number4(5) + #1#2#0#255);
        Asked := ReadBlock;
      end;
    lkScram, lkWrongSign:
      begin
        Say('R', Number4(10) + 'SCRAM-SHA-256-PLUS'#0'SCRAM-SHA-256'#0#0);
        S := ReadBlock;
        First := Copy(S, Pos('n,,', S) + 3, Length(S));
        Nonce := Copy(First, 6, Length(First)) + 'more';
        Middle := 'r=' + Nonce + ',s=c2FsdHk=,i=4096';
        Say('R', Number4(11) + Middle);
        Last := ReadBlock;
        I := Pos(',p=', Last);
        All := First + ',' + Middle + ',' + Copy(Last, 1, I - 1);
        Salted := HashLib.Pbkdf2Hmac('sha256', HashLib.StrToBytes('secret'),
          HashLib.StrToBytes('salty'), 4096, 32);
        Key := Hmac(Salted, 'Client Key');
        H := HashLib.Sha256(Key);
        Stored := H.Digest;
        H.Free;
        Stored := Hmac(Stored, All);
        for I := 0 to High(Stored) do
          Stored[I] := Stored[I] xor Key[I];
        if Pos(',p=' + Base64X.B64Encode(Stored), Last) = 0 then
          Asked := 'wrong proof'
        else
          Asked := 'right proof';
        if FKind = lkWrongSign then
          All := All + 'x';
        Say('R', Number4(12) + 'v=' + Base64X.B64Encode(Hmac(Hmac(Salted,
          'Server Key'), All)));
      end;
    lkUnknown:
      begin
        Say('R', Number4(7));
        Exit;
      end;
    lkRefused:
      begin
        Say('E', 'SFATAL'#0'VFATAL'#0'C28P01'#0 +
          'Mpassword authentication failed for user "ann"'#0#0);
        Exit;
      end;
    lkGarbled:
      begin
        FClient.SendAllStr('HTTP/1.1 400 Bad Request'#13#10);
        Exit;
      end;
  end;
  Say('R', Number4(0));
  Say('S', 'server_version'#0'16.1'#0);
  Say('S', 'TimeZone'#0'UTC'#0);
  Say('S', 'TimeZone'#0'CET'#0);
  Say('K', Number4(77) + Number4(5));
  Say('Z', 'I');
  if FKind = lkCut then
  begin
    ReadBlock;
    { half of an answer }
    FClient.SendAllStr('T' + Number4(200) + 'abc');
    Exit;
  end;
  ReadBlock;
  Say('N', 'SNOTICE'#0'VNOTICE'#0'C00000'#0'Mhello'#0#0);
  Say('C', 'SELECT 0'#0);
  Say('Z', 'I');
  ReadBlock;
end;

procedure TPretender.Execute;
begin
  FClient := FListener.Accept;
  try
    try
      Serve;
    except
      on E: Exception do
        Fault := E.Message;
    end;
    FClient.Close;
  finally
    FClient.Free;
  end;
end;

type
  TNotices = class
    Text: string;
    procedure Take(const Severity, AText: string);
  end;

procedure TNotices.Take(const Severity, AText: string);
begin
  Text := Text + Severity + ': ' + AText + ';';
end;

{ logs in as ann; the result is the class and text of the error, or what
  the server tells }
function LogIn(Kind: TLoginKind; out Asked: string;
  Mode: TPgSslMode = psDisable): string;
var
  Server: TPretender;
  Db: TPgConnection;
  Notices: TNotices;
begin
  Server := TPretender.Create(Kind);
  Notices := TNotices.Create;
  Db := nil;
  try
    try
      Db := TPgConnection.Create('127.0.0.1', 'abq', 'ann', 'secret',
        Server.Port, Mode, 20);
      Db.OnNotice := @Notices.Take;
      Db.Execute('SELECT');
      Result := Format('%d %s %s %s', [Db.BackendPid,
        Db.Parameter('server_version'), Db.Parameter('TimeZone'),
        Notices.Text]);
    except
      on E: EPgError do
      begin
        Result := E.ClassName + ' ' + E.SqlState + ': ' + E.Message;
        if (Db <> nil) and Db.Connected then
          Result := Result + ' (still connected)';
      end;
    end;
  finally
    Db.Free;
    Notices.Free;
    Server.WaitFor;
    Asked := Server.Asked;
    TestKit.Check(Pos(#0'user'#0'ann'#0'database'#0'abq'#0, #0 +
      Copy(Server.Startup, 5, 200)) > 0, 'the first message');
    Server.Free;
  end;
end;

procedure TestLogIn;
const
  cFine = '77 16.1 CET NOTICE: hello;';
var
  Asked: string;
begin
  TestKit.CheckStr(cFine, LogIn(lkTrust, Asked), 'without a password');
  TestKit.CheckStr(cFine, LogIn(lkTrust, Asked, psPrefer), 'no TLS there');
  TestKit.CheckStr(cFine, LogIn(lkPlain, Asked), 'plain password');
  TestKit.CheckStr('secret'#0, Asked, 'plain password sent');
  TestKit.CheckStr(cFine, LogIn(lkMd5, Asked), 'MD5');
  TestKit.CheckStr('md5' + Digest(Digest('secretann') + #1#2#0#255) + #0,
    Asked, 'MD5 sent');
  TestKit.CheckStr(cFine, LogIn(lkScram, Asked), 'SCRAM');
  TestKit.CheckStr('right proof', Asked, 'SCRAM sent');
  TestKit.CheckStr('EPgOperationalError : incorrect server signature',
    LogIn(lkWrongSign, Asked), 'a server that does not know the password');
  TestKit.CheckStr('EPgOperationalError : the server asks for a way to ' +
    'log in that is not known here', LogIn(lkUnknown, Asked), 'GSSAPI');
  TestKit.CheckStr('EPgOperationalError 28P01: password authentication ' +
    'failed for user "ann"', LogIn(lkRefused, Asked), 'refused');
  TestKit.CheckStr('EPgOperationalError : ', Copy(LogIn(lkGarbled, Asked),
    1, 22), 'another kind of server');
  TestKit.CheckStr('EPgOperationalError : server closed the connection ' +
    'unexpectedly', LogIn(lkCut, Asked), 'half an answer');
end;

{ ---- values }

procedure TestValues;
var
  V: TPgValue;
  Text: string;

  procedure Refused(const Expected: string);
  begin
    TestKit.CheckStr(Expected, Text, 'refused');
    Text := '';
  end;

begin
  Text := '';
  V := '2024-02-29';
  TestKit.CheckNear(EncodeDate(2024, 2, 29), V.AsDateTime, 'a date', 0);
  V := '2024-02-29 13:45:10.5';
  TestKit.CheckNear(EncodeDate(2024, 2, 29) + EncodeTime(13, 45, 10, 500),
    V.AsDateTime, 'date and time', 1E-9);
  V := '2024-03-01 00:30:00+05:30';
  TestKit.CheckNear(EncodeDate(2024, 2, 29) + EncodeTime(19, 0, 0, 0),
    V.AsDateTime, 'with an offset', 1E-9);
  V := '2024-03-01 00:30:00-08';
  TestKit.CheckNear(EncodeDate(2024, 3, 1) + EncodeTime(8, 30, 0, 0),
    V.AsDateTime, 'with an offset of hours', 1E-9);
  V := '08:30:00';
  TestKit.CheckNear(EncodeTime(8, 30, 0, 0), V.AsDateTime, 'a time', 1E-9);
  V := Int64(-5);
  TestKit.CheckStr('-5', V.Text, 'Int64');
  V := 0.1;
  TestKit.CheckStr('0.1', V.Text, 'Double');
  V := True;
  TestKit.Check(V.AsBool, 'Boolean');
  V := Postgres.PgBytes(TByteArray.Create(0, 171, 255));
  TestKit.CheckStr('\x00abff', V.Text, 'bytes');
  TestKit.CheckInt(171, V.AsBytes[1], 'bytes back');
  TestKit.CheckStr('"a""b"', Postgres.PgName('a"b'), 'a name');
  TestKit.CheckStr('a\tb\nc\\', Postgres.PgCopyField('a'#9'b'#10'c\'),
    'COPY');
  for Text in TStringArray.Create('2024-02-30', '2024-2-3', 'infinity',
    '2024-02-28x', '12:30') do
  begin
    V := Text;
    try
      V.AsDateTime;
      TestKit.Check(False, 'taken as a date: ' + Text);
    except
      on E: EPgDataError do
        TestKit.CheckStr('"' + Text + '" is not a date or a time',
          E.Message, 'no date');
    end;
  end;
  Text := '';
  try
    Postgres.PgNull.AsInt;
  except
    on E: EPgDataError do
      Text := E.Message;
  end;
  Refused('"NULL" is not a whole number');
end;

{ ---- a real server }

var
  Bin, Base: string;
  AsUser: TStringArray;

{ runs a program of PostgreSQL; False if it fails }
function Run(const Name: string; const Args: array of string): Boolean;
var
  P: TProcess;
  I: Integer;
begin
  P := TProcess.Create(nil);
  try
    P.Executable := Bin + Name;
    if AsUser <> nil then
    begin
      P.Executable := AsUser[0];
      for I := 1 to High(AsUser) do
        P.Parameters.Add(AsUser[I]);
      P.Parameters.Add(Bin + Name);
    end;
    for I := 0 to High(Args) do
      P.Parameters.Add(Args[I]);
    P.CurrentDirectory := '/';
    P.Options := [poWaitOnExit, poNoConsole];
    P.Execute;
    Result := P.ExitStatus = 0;
  finally
    P.Free;
  end;
end;

function FindPrograms: Boolean;
var
  Version: Integer;
begin
  Bin := GetEnvironmentVariable('POSTGRES_BIN');
  if Bin <> '' then
    Bin := IncludeTrailingPathDelimiter(Bin);
  if Bin = '' then
    Bin := ExtractFilePath(ExeSearch('initdb', GetEnvironmentVariable(
      'PATH')));
  for Version := 25 downto 12 do
    if (Bin = '') and FileExists(Format('/usr/lib/postgresql/%d/bin/initdb',
      [Version])) then
      Bin := Format('/usr/lib/postgresql/%d/bin/', [Version]);
  Result := Bin <> '';
  {$ifdef unix}
  { the server refuses to run as root }
  if Result and (FpGetUID = 0) then
  begin
    AsUser := TStringArray.Create('/usr/sbin/runuser', '-u', 'postgres',
      '--');
    Result := FileExists(AsUser[0]);
  end;
  {$endif}
end;

procedure Raises(Db: TPgConnection; const Sql: string; const Expected:
  string);
var
  Text: string;
begin
  Text := 'nothing';
  try
    Db.Execute(Sql);
  except
    on E: EPgError do
      Text := E.ClassName + ' ' + E.SqlState + ': ' + E.Message;
  end;
  TestKit.CheckStr(Expected, Text, Sql);
end;

procedure TestStatements(Db: TPgConnection);
var
  R: TPgResult;
  Rows: array of TPgRow;
  I: Integer;
  Text, Odd_: string;
begin
  R := Db.Execute('SELECT 1 AS a, NULL AS b, ''x''::text AS c, 2.50 AS d, ' +
    'true AS e');
  TestKit.CheckInt(1, Length(R.Rows), 'one row');
  TestKit.CheckInt(1, R.At(0, 'a').AsInt, 'integer');
  TestKit.Check(R.At(0, 'b').IsNull, 'NULL');
  TestKit.CheckStr('x', R.At(0, 2).AsStr, 'text');
  TestKit.CheckNear(2.5, R.At(0, 'd').AsFloat, 'numeric', 0);
  TestKit.Check(R.At(0, 'e').AsBool, 'boolean');
  TestKit.CheckInt(23, R.Columns[0].TypeOid, 'type of a column');
  Db.Execute('CREATE TABLE plots (id integer PRIMARY KEY, name text, ' +
    'height double precision, day date, seen timestamptz, data bytea); ' +
    'CREATE TABLE labs (id char(1) PRIMARY KEY)');
  { quotes, backslashes, what looks like SQL, and other letters }
  Odd_ := 'O''Brien "x" \ %s $1; DROP TABLE plots; -- Größe 漢'#10#9;
  R := Db.Execute('INSERT INTO plots VALUES (%s, %s, %s, %s, %s, %s)', [1,
    Odd_, 1.25, Postgres.PgDate(EncodeDate(2024, 2, 29)),
    Postgres.PgTimestamp(EncodeDate(2024, 2, 29) + 0.5),
    Postgres.PgBytes(TByteArray.Create(0, 1, 255))]);
  TestKit.CheckStr('INSERT 0 1', R.Tag, 'tag');
  TestKit.CheckInt(1, R.RowCount, 'rows inserted');
  R := Db.ExecuteNamed('SELECT *, 7 %% 4 AS rest FROM plots WHERE ' +
    'id = %(id)s AND (name = %(name)s OR %(id)s = 9)', ['name', Odd_, 'id',
    1]);
  TestKit.CheckStr(Odd_, R.At(0, 'name').AsStr, 'text back');
  TestKit.CheckNear(1.25, R.At(0, 'height').AsFloat, 'float back', 0);
  TestKit.CheckNear(EncodeDate(2024, 2, 29), R.At(0, 'day').AsDateTime,
    'date back', 0);
  TestKit.CheckNear(EncodeDate(2024, 2, 29) + 0.5,
    R.At(0, 'seen').AsDateTime, 'timestamp back', 1E-9);
  TestKit.CheckInt(255, R.At(0, 'data').AsBytes[2], 'bytes back');
  TestKit.CheckInt(3, R.At(0, 'rest').AsInt, 'percent sign');
  R := Db.Execute('SELECT * FROM plots WHERE id = %s', [2]);
  TestKit.CheckInt(0, Length(R.Rows), 'no row');
  TestKit.CheckInt(6, Length(R.Columns), 'but columns');
  { NULL as a value; and several statements, of which the last one counts }
  Db.Execute('UPDATE plots SET height = %s', [Postgres.PgNull]);
  R := Db.Execute('SELECT 1; SELECT count(height) AS n FROM plots');
  TestKit.CheckInt(0, R.At(0, 'n').AsInt, 'NULL was stored');

  { errors, after which the connection goes on }
  Raises(Db, 'SELEKT 1', 'EPgProgrammingError 42601: syntax error at or ' +
    'near "SELEKT"');
  Raises(Db, 'SELECT * FROM nowhere', 'EPgProgrammingError 42P01: ' +
    'relation "nowhere" does not exist');
  Raises(Db, 'SELECT 1/0', 'EPgDataError 22012: division by zero');
  Text := '';
  try
    Db.Execute('INSERT INTO plots (id) VALUES (%s)', [1]);
  except
    on E: EPgIntegrityError do
      Text := E.SqlState + '/' + E.Constraint + '/' + E.TableName + '/' +
        E.Detail;
  end;
  TestKit.CheckStr('23505/plots_pkey/plots/Key (id)=(1) already exists.',
    Text, 'a key that is there');
  Text := '';
  try
    Db.Execute('SELECT %s', [1, 2]);
  except
    on E: EPgProgrammingError do
      Text := E.Message;
  end;
  TestKit.CheckStr('the query has 1 placeholders but 2 parameters were ' +
    'passed', Text, 'too many values');
  Text := '';
  try
    Db.ExecuteNamed('SELECT %(x)s', ['y', 1]);
  except
    on E: EPgProgrammingError do
      Text := E.Message;
  end;
  TestKit.CheckStr('query parameter missing: x', Text, 'missing value');

  { many rows }
  Rows := nil;
  SetLength(Rows, 2500);
  for I := 0 to High(Rows) do
    Rows[I] := Postgres.PgRow([I + 10, 'plot ' + IntToStr(I), I / 4]);
  TestKit.CheckInt(2500, Db.ExecuteMany('INSERT INTO plots (id, name, ' +
    'height) VALUES (%s, %s, %s)', Rows), 'ExecuteMany');
  R := Db.Execute('SELECT id, height FROM plots WHERE id >= 10 ORDER BY id');
  TestKit.CheckInt(2500, Length(R.Rows), 'many rows');
  TestKit.CheckNear(2499 / 4, R.At(2499, 1).AsFloat, 'the last one', 0);
  { one of them fails: none is stored }
  for I := 0 to High(Rows) do
    Rows[I][0] := I + 5000;
  Rows[2400][0] := 12;
  Text := '';
  try
    Db.ExecuteMany('INSERT INTO plots (id, name, height) VALUES (%s, %s, ' +
      '%s)', Rows);
  except
    on E: EPgIntegrityError do
      Text := E.SqlState;
  end;
  TestKit.CheckStr('23505', Text, 'ExecuteMany fails');
  TestKit.CheckInt(0, Db.Execute('SELECT count(*) FROM plots WHERE ' +
    'id >= 5000').At(0, 0).AsInt, 'and stores nothing');
end;

procedure TestTransactions(Db: TPgConnection);
var
  Text: string;
begin
  Db.StartTransaction;
  Db.Execute('INSERT INTO labs VALUES (%s)', ['A']);
  Db.Rollback;
  TestKit.CheckInt(0, Db.Execute('SELECT count(*) FROM labs').At(0,
    0).AsInt, 'taken back');
  Db.StartTransaction;
  Db.Execute('INSERT INTO labs VALUES (%s)', ['A']);
  Db.Commit;
  TestKit.CheckInt(1, Db.Execute('SELECT count(*) FROM labs').At(0,
    0).AsInt, 'kept');
  Db.StartTransaction;
  Raises(Db, 'SELECT 1/0', 'EPgDataError 22012: division by zero');
  TestKit.Check(Db.InTransaction, 'still in it');
  Raises(Db, 'SELECT 1', 'EPgError 25P02: current transaction ' +
    'is aborted, commands ignored until end of transaction block');
  Text := '';
  try
    Db.Commit;
  except
    on E: EPgInterfaceError do
      Text := E.Message;
  end;
  TestKit.CheckStr('The transaction had failed and was taken back', Text,
    'COMMIT after an error');
  TestKit.Check(not Db.InTransaction, 'over');
end;

procedure TestCopy(Db: TPgConnection);
var
  Data, Text: string;
  I: Integer;
begin
  Db.Execute('CREATE TABLE sheet (a integer, b text)');
  Data := '';
  for I := 1 to 20000 do
    Data := Data + IntToStr(I) + #9 + Postgres.PgCopyField('t'#9 +
      IntToStr(I)) + #10;
  TestKit.CheckInt(20000, Db.CopyIn('COPY sheet FROM STDIN', Data),
    'COPY in');
  TestKit.Check(Db.CopyOut('COPY (SELECT * FROM sheet ORDER BY a) TO ' +
    'STDOUT') = Data, 'COPY out');
  Text := '';
  try
    Db.CopyIn('COPY sheet FROM STDIN', 'x'#9'y'#10);
  except
    on E: EPgDataError do
      Text := E.Message;
  end;
  TestKit.CheckStr('invalid input syntax for type integer: "x"', Text,
    'COPY of nonsense');
  Raises(Db, 'COPY sheet FROM STDIN', 'EPgOperationalError 57014: COPY ' +
    'from stdin failed: use CopyIn for COPY FROM STDIN');
end;

procedure TestTables(Db: TPgConnection);
var
  T, Got: TTable;
  C: TTableColumn;
  Text: string;
  I: Integer;
begin
  T := TablesText.TableFromCsv('n,x,name,flag'#10'1,0.1,"a'#9'\N",True'#10 +
    '-7,,,False'#10'3,1e300,"Größe, ""x""",True'#10);
  C := Default(TTableColumn);
  C.Name := 'at';
  C.Kind := tckDate;
  C.Ints := TTableIntData.Create(-1, cTableMissing, 1709210710123456);
  Tables.TablePutColumn(T, C);
  C.Name := 'whole';
  C.Kind := tckInt;
  C.Ints := TTableIntData.Create(High(Int64), cTableMissing, 0);
  Tables.TablePutColumn(T, C);
  PostgresTables.TableToPg(Db, T, 'My "table"');
  Got := PostgresTables.TableFromPg(Db.Execute('SELECT * FROM ' +
    Postgres.PgName('My "table"')));
  TestKit.CheckStr(TablesText.TableToCsv(T), TablesText.TableToCsv(Got),
    'a table and back');
  for I := 0 to High(T.Columns) do
    TestKit.Check(T.Columns[I].Kind = Got.Columns[I].Kind, 'kind of ' +
      T.Columns[I].Name);
  Text := '';
  try
    PostgresTables.TableToPg(Db, T, 'My "table"');
  except
    on E: ETableError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Table ''My "table"'' already exists.', Text, 'teFail');
  TestKit.Check(not Db.InTransaction, 'transaction over');
  PostgresTables.TableToPg(Db, T, 'My "table"', teAppend);
  TestKit.CheckInt(6, Db.Execute('SELECT count(*) FROM "My ""table"""').At(0,
    0).AsInt, 'teAppend');
  PostgresTables.TableToPg(Db, T, 'My "table"', teReplace);
  TestKit.CheckInt(3, Db.Execute('SELECT count(*) FROM "My ""table"""').At(0,
    0).AsInt, 'teReplace');
  TestKit.Check(PostgresTables.PgTableExists(Db, 'My "table"') and
    not PostgresTables.PgTableExists(Db, 'other'), 'PgTableExists');
end;

procedure TestNotify(Db, Other: TPgConnection);
var
  Got: TPgNotifyArray;
  Notices: TNotices;
begin
  Db.Execute('LISTEN news');
  TestKit.Check(not Db.WaitNotify(0), 'no message yet');
  Other.Execute('SELECT pg_notify(''news'', %s)', ['hello']);
  TestKit.Check(Db.WaitNotify(20), 'a message');
  Got := Db.TakeNotifies;
  TestKit.CheckInt(1, Length(Got), 'messages');
  TestKit.CheckStr('news/hello', Got[0].Channel + '/' + Got[0].Payload,
    'the message');
  TestKit.CheckInt(Other.BackendPid, Got[0].Pid, 'who sent it');
  Notices := TNotices.Create;
  Db.OnNotice := @Notices.Take;
  Db.Execute('DROP TABLE IF EXISTS nowhere');
  Db.OnNotice := nil;
  TestKit.CheckStr('NOTICE: table "nowhere" does not exist, skipping;',
    Notices.Text, 'a notice');
  Notices.Free;
end;

procedure TestServer;
var
  Db, Other: TPgConnection;
  Sock: TPySocket;
  Port: Integer;
  Text, Password: string;
begin
  Sock := SocketX.CreateServer(SocketX.InetAddr('127.0.0.1', 0));
  Port := Sock.GetSockName.Port;
  Sock.Close;
  Sock.Free;
  Base := Format('%spgtest%d_%d', [GetTempDir, GetProcessID, Port]);
  Password := 'pass_word';
  if not Run('initdb', ['-D', Base, '-U', 'ann', '--no-sync', '-E', 'UTF8',
    '--locale=C', '-A', 'trust']) then
  begin
    TestKit.Check(False, 'initdb');
    Exit;
  end;
  Db := nil;
  Other := nil;
  try
    if not Run('pg_ctl', ['-D', Base, '-w', '-l', Base + '/log', '-o',
      Format('-p %d -k %s -c listen_addresses=127.0.0.1 -c fsync=off ' +
      '-c timezone=UTC', [Port, Base]), 'start']) then
    begin
      TestKit.Check(False, 'pg_ctl start');
      Exit;
    end;
    Db := TPgConnection.Create('127.0.0.1', 'postgres', 'ann', '', Port,
      psPrefer, 60);
    TestKit.Check(StrToIntDef(Copy(Db.Parameter('server_version'), 1, 2),
      0) >= 12, 'version of the server');
    TestStatements(Db);
    TestTransactions(Db);
    TestCopy(Db);
    TestTables(Db);
    Other := TPgConnection.Create('127.0.0.1', 'postgres', 'ann', '', Port,
      psDisable, 60);
    TestNotify(Db, Other);

    { passwords of both kinds, checked by the server }
    Db.Execute('SET password_encryption = ''md5''; CREATE ROLE old LOGIN ' +
      'PASSWORD ''' + Password + '''; SET password_encryption = ' +
      '''scram-sha-256''; CREATE ROLE new LOGIN PASSWORD ''' + Password +
      '''');
    Db.Execute('COPY (SELECT ''host all old 127.0.0.1/32 md5'' UNION ALL ' +
      'SELECT ''host all new 127.0.0.1/32 scram-sha-256'' UNION ALL ' +
      'SELECT ''host all ann 127.0.0.1/32 trust'') TO ''' + Base +
      '/pg_hba.conf''');
    Db.Execute('SELECT pg_reload_conf()');
    Sleep(300);
    for Text in TStringArray.Create('old', 'new') do
    begin
      FreeAndNil(Other);
      Other := TPgConnection.Create('127.0.0.1', 'postgres', Text,
        Password, Port, psDisable, 60);
      TestKit.CheckStr(Text, Other.Execute('SELECT current_user').At(0,
        0).AsStr, 'logged in as ' + Text);
    end;
    Text := '';
    try
      FreeAndNil(Other);
      Other := TPgConnection.Create('127.0.0.1', 'postgres', 'new', 'x',
        Port, psDisable, 60);
    except
      on E: EPgOperationalError do
        Text := E.SqlState + ' ' + E.Message;
    end;
    TestKit.CheckStr('28P01 password authentication failed for user "new"',
      Text, 'wrong password');

    { a connection that the server ends }
    Other := TPgConnection.Create('127.0.0.1', 'postgres', 'ann', '', Port,
      psDisable, 60);
    Db.Execute('SELECT pg_terminate_backend(%s, 10000)', [
      Other.BackendPid]);
    Text := '';
    try
      Other.Execute('SELECT 1');
    except
      on E: EPgOperationalError do
        Text := E.SqlState;
    end;
    TestKit.Check((Text = '57P01') or (Text = ''), 'ended: ' + Text);
    TestKit.Check(not Other.Connected, 'not connected any more');
    Text := '';
    try
      Other.Execute('SELECT 1');
    except
      on E: EPgInterfaceError do
        Text := E.Message;
    end;
    TestKit.CheckStr('connection already closed', Text, 'after that');
  finally
    Other.Free;
    Db.Free;
    Run('pg_ctl', ['-D', Base, '-m', 'immediate', '-w', 'stop']);
    Bin := '/bin/';
    Run('rm', ['-rf', Base]);
  end;
end;

begin
  TestValues;
  TestLogIn;
  if FindPrograms then
    TestServer
  else
    WriteLn('PostgreSQL is not installed: tried without a real server');
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
