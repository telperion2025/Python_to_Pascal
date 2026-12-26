unit Postgres;

{ Postgres - a client for PostgreSQL in the shape of psycopg, without
  libpq.

    Db := TPgConnection.Create('localhost', 'abq', 'abq_app', Password);
    Db.StartTransaction;
    Db.Execute('INSERT INTO labs (id, name) VALUES (%s, %s)', [1, 'North']);
    Db.Commit;
    Found := Db.ExecuteNamed('SELECT * FROM labs WHERE id = %(id)s',
      ['id', 1]);
    for I := 0 to High(Found.Rows) do
      WriteLn(Found.At(I, 'name').AsStr);

  Values never become part of the text of a statement: they travel beside
  it, so that nothing has to be quoted. %s and %(name)s stand for values as
  in psycopg, and a percent sign that is meant as one is written %%; in a
  statement without values it is written once.

  Without StartTransaction each call is carried out at once, as with
  autocommit in psycopg. A call without values may hold several statements;
  the result is that of the last one.

  Passwords: SCRAM-SHA-256, MD5 and plain text. TLS is used if the server
  offers it (psPrefer), always (psRequire), or always and with a valid
  certificate (psVerify).

  Differences from psycopg: no cursors on the server, no large objects, no
  connection through a file. Arrays, JSON, intervals and other types come as
  the text that the server gives.

  Also here: COPY from and to the client, and messages by NOTIFY. The unit
  PostgresTables reads and writes tables. For the components of Free Pascal
  see TablesSqlDb instead.

  Own implementation after the chapter "Frontend/Backend Protocol" of the
  documentation of PostgreSQL 16 and RFC 5802. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, SocketX, Ssl;

const
  PG_PORT = 5432;

type
  { an error that the server reports; Message is its text }
  EPgError = class(Exception)
  public
    { five characters, such as 23505 }
    SqlState: string;
    Severity, Detail, Hint, Constraint, TableName, ColumnName: string;
    { in the statement, from 1; 0 if it is not known }
    Position: Integer;
  end;
  EPgErrorClass = class of EPgError;
  { no connection, or it was lost }
  EPgOperationalError = class(EPgError);
  { a value that a constraint forbids }
  EPgIntegrityError = class(EPgError);
  { a value of the wrong kind or range }
  EPgDataError = class(EPgError);
  { a mistake in the statement, or no right to it }
  EPgProgrammingError = class(EPgError);
  { this unit was used wrongly }
  EPgInterfaceError = class(EPgError);

  TPgValue = record
    IsNull: Boolean;
    { as the server writes it }
    Text: string;
    function AsStr: string;
    function AsInt: Int64;
    function AsFloat: Double;
    function AsBool: Boolean;
    { a date, a time or both; with an offset it becomes UTC }
    function AsDateTime: TDateTime;
    { of a column bytea }
    function AsBytes: TByteArray;
    class operator :=(const A: string): TPgValue;
    class operator :=(A: Int64): TPgValue;
    class operator :=(A: Double): TPgValue;
    class operator :=(A: Boolean): TPgValue;
  end;
  TPgRow = array of TPgValue;

  TPgColumn = record
    Name: string;
    { the oid of its type: 23 is integer, 25 text ... }
    TypeOid: Integer;
  end;

  TPgResult = record
    Columns: array of TPgColumn;
    Rows: array of TPgRow;
    { rows that were changed or read }
    RowCount: Int64;
    { such as INSERT 0 1 }
    Tag: string;
    { -1 if there is none }
    function IndexOf(const Column: string): Integer;
    function At(Row: Integer; const Column: string): TPgValue;
    function At(Row, Column: Integer): TPgValue;
  end;

  TPgNotify = record
    Channel, Payload: string;
    Pid: Integer;
  end;
  TPgNotifyArray = array of TPgNotify;

  TPgSslMode = (psDisable, psPrefer, psRequire, psVerify);
  TPgNotice = procedure(const Severity, Text: string) of object;

  TPgConnection = class
  private
    type
      TBlock = record
        Kind: Char;
        Data: string;
      end;
    var
      FSock: TPySocket;
      FTls: TSSLContext;
      FBuffer: string;
      FAt: Integer;
      FUser, FPassword: string;
      { I: no transaction, T: in one, E: in one that has failed }
      FState: Char;
      FPid: Integer;
      FParameters: TStringArray;
      FNotifies: TPgNotifyArray;
      FOnNotice: TPgNotice;
    procedure Fill;
    procedure Send(const Data: string);
    function Next: TBlock;
    { answers that may come at any time; False if B is none }
    function Aside(const B: TBlock): Boolean;
    procedure Lost(const Text: string);
    procedure SecureLine(const Host: string; Mode: TPgSslMode);
    procedure LogIn;
    procedure Scram(const Offered: string);
    { reads up to ReadyForQuery, then raises what the server reported }
    function Answer(const CopyData: string = ''; Give: Boolean = False;
      Taken: PString = nil): TPgResult;
    procedure Usable;
    function Bound(const Sql: string; const Values: array of TPgValue):
      TPgResult;
    function GetConnected: Boolean;
  public
    { Timeout in seconds, for connecting and for each answer; 0: none }
    constructor Create(const Host, Database, User: string;
      const Password: string = ''; Port: Integer = PG_PORT;
      SslMode: TPgSslMode = psPrefer; Timeout: Double = 0);
    destructor Destroy; override;
    procedure Close;

    function Execute(const Sql: string): TPgResult;
    { Values take the places of %s }
    function Execute(const Sql: string; const Values: array of TPgValue):
      TPgResult;
    { Pairs: a name, its value, a name ... for %(name)s }
    function ExecuteNamed(const Sql: string; const Pairs: array of
      TPgValue): TPgResult;
    { The same statement for each row of values, all or none of them; the
      result is the number of rows changed. }
    function ExecuteMany(const Sql: string; const Rows: array of TPgRow):
      Int64;

    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
    function InTransaction: Boolean;

    { COPY ... FROM STDIN; the result is the number of rows }
    function CopyIn(const Sql, Data: string): Int64;
    { COPY ... TO STDOUT }
    function CopyOut(const Sql: string): string;

    { True once a message has come for a channel after LISTEN; waits up to
      Seconds for it, 0: only looks }
    function WaitNotify(Seconds: Double): Boolean;
    { the messages so far, which are then forgotten }
    function TakeNotifies: TPgNotifyArray;

    { what the server tells about itself: server_version, TimeZone ... }
    function Parameter(const Name: string): string;
    property BackendPid: Integer read FPid;
    property Connected: Boolean read GetConnected;
    property OnNotice: TPgNotice read FOnNotice write FOnNotice;
  end;

function PgNull: TPgValue;
function PgDate(Value: TDateTime): TPgValue;
function PgTimestamp(Value: TDateTime): TPgValue;
function PgBytes(const Data: TByteArray): TPgValue;
function PgRow(const Values: array of TPgValue): TPgRow;
{ names of tables and columns that come from outside: sql.Identifier }
function PgName(const Name: string): string;
{ a field of the text form of COPY }
function PgCopyField(const Value: TPgValue): string;

implementation

uses
  Math, DateUtils, StrUtils, PyErrors, HashLib, Base64X, Secrets, Json;

{ ---- numbers in the protocol: the largest byte first }

function Int32Text(Value: LongInt): string;
var
  V: LongWord;
begin
  { as an unsigned number, so that the shifts bring in zeros }
  V := LongWord(Value);
  Result := Chr(V shr 24) + Chr((V shr 16) and $FF) + Chr((V shr 8) and
    $FF) + Chr(V and $FF);
end;

function Int16Text(Value: Integer): string;
begin
  Result := Chr((Value shr 8) and $FF) + Chr(Value and $FF);
end;

{ Reads a block of an answer }
type
  TReader = record
    Data: string;
    At: Integer;
    function Bytes(Count: Integer): string;
    function Int16: Integer;
    function Int32: LongInt;
    { up to a zero }
    function Text: string;
  end;

procedure Garbled;
begin
  raise EPgInterfaceError.Create('The answer of the server is not in the ' +
    'protocol');
end;

function TReader.Bytes(Count: Integer): string;
begin
  { a count from the server is checked before it is used }
  if (Count < 0) or (Count > Length(Data) - At + 1) then
    Garbled;
  Result := Copy(Data, At, Count);
  Inc(At, Count);
end;

function TReader.Int16: Integer;
var
  S: string;
begin
  S := Bytes(2);
  Result := Ord(S[1]) shl 8 or Ord(S[2]);
end;

function TReader.Int32: LongInt;
var
  S: string;
begin
  S := Bytes(4);
  { the first byte is the largest; the sign comes with the last conversion }
  Result := LongInt(LongWord(Ord(S[1])) shl 24 or LongWord(Ord(S[2])) shl 16
    or LongWord(Ord(S[3])) shl 8 or LongWord(Ord(S[4])));
end;

function TReader.Text: string;
var
  Last: Integer;
begin
  { texts in the protocol end with a zero byte }
  Last := Pos(#0, Data, At);
  { no zero byte: the block is cut off }
  if Last = 0 then
    Garbled;
  Result := Copy(Data, At, Last - At);
  At := Last + 1;
end;

function ReaderOf(const Data: string): TReader;
begin
  Result.Data := Data;
  Result.At := 1;
end;

{ ---- values }

class operator TPgValue.:=(const A: string): TPgValue;
begin
  Result.IsNull := False;
  Result.Text := A;
end;

class operator TPgValue.:=(A: Int64): TPgValue;
begin
  Result.IsNull := False;
  Result.Text := IntToStr(A);
end;

class operator TPgValue.:=(A: Double): TPgValue;
begin
  Result.IsNull := False;
  { the names PostgreSQL uses for the special numbers }
  if Math.IsNan(A) then
    Result.Text := 'NaN'
  else if Math.IsInfinite(A) then
    Result.Text := IfThen(A > 0, 'Infinity', '-Infinity')
  else
    { the shortest text that gives the same number again }
    Result.Text := Json.PythonFloatRepr(A);
end;

class operator TPgValue.:=(A: Boolean): TPgValue;
begin
  Result.IsNull := False;
  { t and f are the text form of boolean }
  Result.Text := IfThen(A, 't', 'f');
end;

function PgNull: TPgValue;
begin
  Result.IsNull := True;
  Result.Text := '';
end;

function PgDate(Value: TDateTime): TPgValue;
begin
  { the assignment turns the text into a value that is not NULL }
  Result := FormatDateTime('yyyy"-"mm"-"dd', Value);
end;

function PgTimestamp(Value: TDateTime): TPgValue;
begin
  { in the ISO form, with milliseconds }
  Result := FormatDateTime('yyyy"-"mm"-"dd" "hh":"nn":"ss"."zzz', Value);
end;

function PgBytes(const Data: TByteArray): TPgValue;
var
  I: Integer;
  S: string;
begin
  { the hex form of bytea }
  S := '\x';
  for I := 0 to High(Data) do
    S := S + LowerCase(HexStr(Data[I], 2));
  Result := S;
end;

function PgRow(const Values: array of TPgValue): TPgRow;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function PgName(const Name: string): string;
begin
  { the statement would end there for the server }
  if Pos(#0, Name) > 0 then
    raise EPgInterfaceError.Create('A name cannot hold a zero byte');
  { in double quotes any character is allowed; a quote inside is doubled }
  Result := '"' + StringReplace(Name, '"', '""', [rfReplaceAll]) + '"';
end;

function PgCopyField(const Value: TPgValue): string;
begin
  { \N without quotes is NULL in the text form of COPY }
  if Value.IsNull then
    Exit('\N');
  { the backslash first, or those added for the others would be doubled again
    }
  Result := StringReplace(Value.Text, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, #9, '\t', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '\n', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '\r', [rfReplaceAll]);
end;

procedure NoSuchValue(const Text, Kind: string);
var
  E: EPgDataError;
begin
  E := EPgDataError.CreateFmt('"%s" is not %s', [Text, Kind]);
  raise E;
end;

procedure NotNull(const V: TPgValue; const Kind: string);
begin
  { NULL has no number, date or truth value }
  if V.IsNull then
    NoSuchValue('NULL', Kind);
end;

function TPgValue.AsStr: string;
begin
  Result := Text;
end;

function TPgValue.AsInt: Int64;
begin
  NotNull(Self, 'a whole number');
  if not TryStrToInt64(Text, Result) then
    NoSuchValue(Text, 'a whole number');
end;

function TPgValue.AsFloat: Double;
var
  Fault: Integer;
begin
  NotNull(Self, 'a number');
  { the special numbers have names that Val does not know }
  if Text = 'NaN' then
    Exit(Math.NaN);
  if Text = 'Infinity' then
    Exit(Math.Infinity);
  if Text = '-Infinity' then
    Exit(Math.NegInfinity);
  { Val checks the form only }
  Val(Text, Result, Fault);
  if Fault <> 0 then
    NoSuchValue(Text, 'a number');
  { this reading is exact to the last bit, as in Python }
  Result := Json.PythonFloatParse(Text);
end;

function TPgValue.AsBool: Boolean;
begin
  NotNull(Self, 'a truth value');
  if (Text <> 't') and (Text <> 'f') then
    NoSuchValue(Text, 'a truth value');
  Result := Text = 't';
end;

function TPgValue.AsDateTime: TDateTime;
var
  At: Integer;

  { a number of Count digits, after the character Before }
  function Part(Before: Char; Count: Integer; out Value: Integer): Boolean;
  var
    I: Integer;
  begin
    Value := 0;
    { #0 stands for no character before the number }
    if Before <> #0 then
    begin
      { on a failure the character is not used up; if only digits are missing,
        it is }
      if (At > Length(Text)) or (Text[At] <> Before) then
        Exit(False);
      Inc(At);
    end;
    for I := 0 to Count - 1 do
    begin
      if (At + I > Length(Text)) or not (Text[At + I] in ['0'..'9']) then
        Exit(False);
      Value := Value * 10 + Ord(Text[At + I]) - 48;
    end;
    Inc(At, Count);
    Result := True;
  end;

var
  Year, Month, Day, Hour, Minute, Second, Offset, Part_, Turn: Integer;
  Fraction, Scale, OfDay: Double;
  Date: TDateTime;
  Good: Boolean;
begin
  NotNull(Self, 'a date or a time');
  At := 1;
  Date := 0;
  Good := True;
  { a date in front: four digits and a dash; a time alone starts with two
    digits }
  if (Length(Text) >= 10) and (Text[5] = '-') then
  begin
    { and stops at the first part that fails, TryEncodeDate refuses such as 30
      February }
    Good := Part(#0, 4, Year) and Part('-', 2, Month) and
      Part('-', 2, Day) and TryEncodeDate(Year, Month, Day, Date);
    if Good and (At <= Length(Text)) then
      { a blank or a T between date and time }
      if Text[At] in [' ', 'T'] then
        Inc(At)
      else
        Good := False;
    { a date alone is midnight }
    if Good and (At > Length(Text)) then
      Exit(Date);
  end;
  { the time, with two digits for each part }
  Good := Good and Part(#0, 2, Hour) and Part(':', 2, Minute) and
    Part(':', 2, Second);
  if not Good then
    NoSuchValue(Text, 'a date or a time');
  { the digits after the point, each worth a tenth of the one before }
  Fraction := 0;
  if (At <= Length(Text)) and (Text[At] = '.') then
  begin
    Inc(At);
    Scale := 0.1;
    while (At <= Length(Text)) and (Text[At] in ['0'..'9']) do
    begin
      Fraction := Fraction + Scale * (Ord(Text[At]) - 48);
      Scale := Scale / 10;
      Inc(At);
    end;
  end;
  { seconds since midnight }
  OfDay := Hour * 3600.0 + Minute * 60.0 + Second + Fraction;
  { an offset from UTC follows a timestamp with time zone }
  if (At <= Length(Text)) and (Text[At] in ['+', '-']) then
  begin
    { the offset is hours, perhaps minutes, perhaps seconds }
    Turn := IfThen(Text[At] = '+', 1, -1);
    Inc(At);
    if not Part(#0, 2, Offset) then
      NoSuchValue(Text, 'a date or a time');
    Offset := Offset * 3600;
    if Part(':', 2, Part_) then
      Inc(Offset, Part_ * 60);
    if Part(':', 2, Part_) then
      Inc(Offset, Part_);
    { the offset is taken off, so the result is in UTC }
    OfDay := OfDay - Turn * Offset;
  end;
  { something is left that does not belong to a time }
  if At <= Length(Text) then
    NoSuchValue(Text, 'a date or a time');
  { milliseconds are the finest step here; a value beyond the day goes into
    the next one }
  Result := DateUtils.IncMilliSecond(Date, Round(OfDay * 1000));
end;

function TPgValue.AsBytes: TByteArray;
var
  I, V: Integer;
begin
  NotNull(Self, 'bytes');
  Result := nil;
  { only the hex form is read, the default since PostgreSQL 9 }
  if (Copy(Text, 1, 2) <> '\x') or Odd(Length(Text)) then
    NoSuchValue(Text, 'bytes');
  { two digits for each byte, without the two characters of the prefix }
  SetLength(Result, Length(Text) div 2 - 1);
  for I := 0 to High(Result) do
  begin
    if not TryStrToInt('$' + Copy(Text, 2 * I + 3, 2), V) then
      NoSuchValue(Text, 'bytes');
    Result[I] := V;
  end;
end;

{ ---- TPgResult }

function TPgResult.IndexOf(const Column: string): Integer;
begin
  { with the names as the server sent them; the first of equal names wins }
  for Result := 0 to High(Columns) do
    if Columns[Result].Name = Column then
      Exit;
  Result := -1;
end;

function TPgResult.At(Row, Column: Integer): TPgValue;
begin
  { rows and columns count from 0 }
  if (Row < 0) or (Row > High(Rows)) then
    raise EPgInterfaceError.CreateFmt('There is no row %d', [Row]);
  if (Column < 0) or (Column > High(Rows[Row])) then
    raise EPgInterfaceError.CreateFmt('There is no column %d', [Column]);
  Result := Rows[Row][Column];
end;

function TPgResult.At(Row: Integer; const Column: string): TPgValue;
begin
  if IndexOf(Column) < 0 then
    raise EPgInterfaceError.CreateFmt('There is no column %s', [Column]);
  Result := At(Row, IndexOf(Column));
end;

{ ---- errors of the server }

function ErrorOf(const Data: string): EPgError;
var
  R: TReader;
  Code, State, Text, Value, Severity_, Detail_, Hint_, Position_,
    Constraint_, Table_, Column_: string;
  Kind: EPgErrorClass;
begin
  State := '';
  Text := '';
  Severity_ := '';
  Detail_ := '';
  Hint_ := '';
  Position_ := '';
  Constraint_ := '';
  Table_ := '';
  Column_ := '';
  R := ReaderOf(Data);
  { the answer is a list of fields: one letter, a text, and a zero byte at the
    end of all }
  repeat
    Code := R.Bytes(1);
    if Code = #0 then
      Break;
    Value := R.Text;
    case Code[1] of
      { V is the severity in English, S the same in the language of the
        server; V is preferred }
      'V': Severity_ := Value;
      'S':
        if Severity_ = '' then
          Severity_ := Value;
      'C': State := Value;
      'M': Text := Value;
      'D': Detail_ := Value;
      'H': Hint_ := Value;
      'P': Position_ := Value;
      'n': Constraint_ := Value;
      't': Table_ := Value;
      'c': Column_ := Value;
    end;
  until False;
  { the first two characters of SQLSTATE are the class of the error }
  { the classes of psycopg }
  Kind := EPgError;
  case Copy(State, 1, 2) of
    { 22 bad data, 21 wrong number of rows }
    '22', '21': Kind := EPgDataError;
    { 23 a constraint does not hold }
    '23': Kind := EPgIntegrityError;
    { connection, log-in, resources, state of the object, cancelled, system }
    '08', '28', '53', '55', '57', '58': Kind := EPgOperationalError;
    { unknown database or schema, syntax or rights, a check of a view }
    '3D', '3F', '42', '44': Kind := EPgProgrammingError;
    { the transaction was rolled back, such as after a deadlock }
    '40': Kind := EPgOperationalError;
  end;
  Result := Kind.Create(Text);
  Result.SqlState := State;
  Result.Severity := Severity_;
  Result.Detail := Detail_;
  Result.Hint := Hint_;
  Result.Constraint := Constraint_;
  Result.TableName := Table_;
  Result.ColumnName := Column_;
  { the place in the statement, counted from 1; 0 if the server named none }
  Result.Position := StrToIntDef(Position_, 0);
end;

{ ---- the connection }

constructor TPgConnection.Create(const Host, Database, User, Password:
  string; Port: Integer; SslMode: TPgSslMode; Timeout: Double);
var
  Limit: Double;
  Start: string;
begin
  inherited Create;
  { the first byte of the buffer that is not used yet }
  FAt := 1;
  { I: no transaction is open }
  FState := 'I';
  FUser := User;
  FPassword := Password;
  Limit := Timeout;
  { 0 or less is no limit }
  if Limit <= 0 then
    Limit := SocketX.TimeoutNone;
  { a zero byte would end the name in the first message and start another
    setting }
  if Pos(#0, User + Database) > 0 then
    raise EPgInterfaceError.Create('A name cannot hold a zero byte');
  try
    FSock := SocketX.CreateConnection(Host, Port, Limit);
    { small messages go out at once, without waiting for more }
    FSock.SetSockOpt(SocketX.IPPROTO_TCP, SocketX.TCP_NODELAY, 1);
  except
    on E: Exception do
      raise EPgOperationalError.CreateFmt('connection to server at "%s", ' +
        'port %d failed: %s', [Host, Port, E.Message]);
  end;
  try
    { TLS comes before anything else, so that no name is sent in the clear }
    if SslMode <> psDisable then
      SecureLine(Host, SslMode);
    { 196608 is 3 shl 16, version 3.0 of the protocol; then pairs of name and
      value, and a zero byte at the end }
    Start := Int32Text(196608) + 'user'#0 + User + #0'database'#0 +
      Database + #0'client_encoding'#0'UTF8'#0'DateStyle'#0'ISO, YMD'#0#0;
    { this first message has no letter in front; its length counts itself }
    Send(Int32Text(Length(Start) + 4) + Start);
    LogIn;
  finally
    { it is not needed any more }
    FPassword := '';
  end;
end;

destructor TPgConnection.Destroy;
begin
  Close;
  FTls.Free;
  inherited Destroy;
end;

procedure TPgConnection.Close;
begin
  { a second Close does nothing }
  if FSock <> nil then
  begin
    try
      { X says goodbye; if the line is gone, that does not matter }
      FSock.SendAllStr('X' + Int32Text(4));
    except
      on Exception do
        ;
    end;
    try
      FSock.Close;
    except
      on Exception do
        ;
    end;
    FreeAndNil(FSock);
  end;
  FState := 'I';
end;

function TPgConnection.GetConnected: Boolean;
begin
  Result := FSock <> nil;
end;

{ An answer that is cut off cannot be told from the next one: the
  connection is given up. }
procedure TPgConnection.Lost(const Text: string);
begin
  if FSock <> nil then
  begin
    try
      FSock.Close;
    except
      on Exception do
        ;
    end;
    FreeAndNil(FSock);
  end;
  FState := 'I';
  raise EPgOperationalError.Create(Text);
end;

procedure TPgConnection.Usable;
begin
  if FSock = nil then
    raise EPgInterfaceError.Create('connection already closed');
end;

procedure TPgConnection.Send(const Data: string);
begin
  try
    FSock.SendAllStr(Data);
  except
    { half a message may have gone out, so the connection cannot be used
      further }
    on E: Exception do
      Lost('could not send data to server: ' + E.Message);
  end;
end;

procedure TPgConnection.Fill;
var
  Part: RawByteString;
begin
  Part := '';
  try
    Part := FSock.RecvStr(65536);
  except
    on E: EPyTimeoutError do
      Lost('timeout while waiting for the server');
    on E: Exception do
      Lost('could not receive data from server: ' + E.Message);
  end;
  { no bytes without an error: the other side has closed }
  if Part = '' then
    Lost('server closed the connection unexpectedly');
  { what is used up is removed only now, not after each block }
  if FAt > 1 then
  begin
    Delete(FBuffer, 1, FAt - 1);
    FAt := 1;
  end;
  FBuffer := FBuffer + Part;
end;

function TPgConnection.Next: TBlock;
var
  Size: LongInt;
  R: TReader;
begin
  repeat
    { a letter and four bytes of length are the head of each block }
    while Length(FBuffer) - FAt + 1 < 5 do
      Fill;
    Result.Kind := FBuffer[FAt];
    R := ReaderOf(Copy(FBuffer, FAt + 1, 4));
    Size := R.Int32;
    { the length counts its own four bytes }
    if Size < 4 then
      Lost('the server speaks another protocol');
    { wait for the rest of the block }
    while Length(FBuffer) - FAt < Size do
      Fill;
    Result.Data := Copy(FBuffer, FAt + 5, Size - 4);
    { Size does not count the letter }
    Inc(FAt, Size + 1);
  { messages that may come at any time are handled there and not given back }
  until not Aside(Result);
end;

function TPgConnection.Aside(const B: TBlock): Boolean;
var
  R: TReader;
  Notice: EPgError;
  N: TPgNotify;
  Name, Value: string;
  I: Integer;
begin
  Result := True;
  R := ReaderOf(B.Data);
  case B.Kind of
    { S: a setting of the server, sent at the start and after each change }
    'S':
      begin
        Name := R.Text;
        Value := R.Text;
        { the names are at even places, each value behind its name }
        for I := 0 to High(FParameters) div 2 do
          if (FParameters <> nil) and (FParameters[2 * I] = Name) then
          begin
            FParameters[2 * I + 1] := Value;
            Exit;
          end;
        SetLength(FParameters, Length(FParameters) + 2);
        FParameters[High(FParameters) - 1] := Name;
        FParameters[High(FParameters)] := Value;
      end;
    { N: a notice, with the same fields as an error }
    'N':
      begin
        Notice := ErrorOf(B.Data);
        try
          if FOnNotice <> nil then
            FOnNotice(Notice.Severity, Notice.Message);
        finally
          Notice.Free;
        end;
      end;
    { A: a NOTIFY of some connection }
    'A':
      begin
        N.Pid := R.Int32;
        N.Channel := R.Text;
        N.Payload := R.Text;
        SetLength(FNotifies, Length(FNotifies) + 1);
        FNotifies[High(FNotifies)] := N;
      end;
  else
    { it belongs to the answer; the caller has to look at it }
    Result := False;
  end;
end;

procedure TPgConnection.SecureLine(const Host: string; Mode: TPgSslMode);
var
  Plain: TPySocket;
  Reply: string;
begin
  { without OpenSSL, prefer goes on without TLS, the other modes give up }
  if not Ssl.SslAvailable then
  begin
    if Mode = psPrefer then
      Exit;
    Lost('TLS is asked for, but there is no OpenSSL library');
  end;
  { 80877103 is the code that asks for TLS in place of a version }
  Send(Int32Text(8) + Int32Text(80877103));
  Reply := '';
  try
    { one byte only: what follows belongs to TLS }
    Reply := FSock.RecvStr(1);
  except
    on E: Exception do
      Lost('could not receive data from server: ' + E.Message);
  end;
  { S: the server is ready for TLS. N: it has none }
  if Reply = 'S' then
  begin
    { only verify checks the certificate and the name; the others protect
      against listening only }
    if Mode = psVerify then
      FTls := Ssl.CreateDefaultContext
    else
      FTls := Ssl.CreateUnverifiedContext;
    Plain := FSock;
    try
      { the new socket has taken over the line }
      FSock := FTls.WrapSocket(Plain, False, Host);
      Plain.Free;
    except
      on E: Exception do
        Lost('TLS: ' + E.Message);
    end;
  end
  { only prefer goes on in the clear }
  else if Mode <> psPrefer then
    Lost('server does not support SSL, but SSL was required');
end;

function Block(Kind: Char; const Data: string): string;
begin
  { a letter, the length with its own four bytes, the data }
  Result := Kind + Int32Text(Length(Data) + 4) + Data;
end;

function Md5Text(const S: string): string;
var
  H: THashState;
begin
  H := HashLib.Md5(HashLib.StrToBytes(S));
  try
    Result := H.HexDigest;
  finally
    H.Free;
  end;
end;

procedure TPgConnection.LogIn;
var
  B: TBlock;
  R: TReader;
  E: EPgError;
begin
  repeat
    B := Next;
    case B.Kind of
      { R: how to log in; the number says which way }
      'R':
        begin
          R := ReaderOf(B.Data);
          case R.Int32 of
            { 0: done, or no password needed }
            0: ;
            { 3: the password as it is }
            3: Send(Block('p', FPassword + #0));
            { 5: MD5 of the MD5 of password and user, with four bytes from the
              server }
            5: Send(Block('p', 'md5' + Md5Text(Md5Text(FPassword + FUser) +
              R.Bytes(4)) + #0));
            { 10: SCRAM, the way of all newer servers }
            10: Scram(B.Data);
          else
            Lost('the server asks for a way to log in that is not known ' +
              'here');
          end;
        end;
      { K: the number of the server process }
      'K':
        begin
          R := ReaderOf(B.Data);
          FPid := R.Int32;
        end;
      { E: refused, such as for a wrong password; the server closes the line }
      'E':
        begin
          E := ErrorOf(B.Data);
          FSock.Close;
          FreeAndNil(FSock);
          raise E;
        end;
      { Z: ready for statements }
      'Z':
        begin
          FState := ReaderOf(B.Data).Bytes(1)[1];
          Exit;
        end;
      { a server that knows only an older protocol }
      'v': ;
    else
      Lost('the server speaks another protocol');
    end;
  until False;
end;

{ the value after Name= in the text of SCRAM }
function ScramPart(const Text: string; Name: Char): string;
var
  Part: string;
begin
  { the parts are separated by commas, each a letter, = and the value }
  for Part in Text.Split([',']) do
    if Copy(Part, 1, 2) = Name + '=' then
      Exit(Copy(Part, 3, Length(Part)));
  Result := '';
end;

procedure TPgConnection.Scram(const Offered: string);

  function Step(Expected: LongInt): string;
  var
    B: TBlock;
    R: TReader;
    E: EPgError;
  begin
    B := Next;
    { the server says here that the password is wrong }
    if B.Kind = 'E' then
    begin
      E := ErrorOf(B.Data);
      FSock.Close;
      FreeAndNil(FSock);
      raise E;
    end;
    { 11 is the challenge of the server, 12 its last word }
    R := ReaderOf(B.Data);
    if (B.Kind <> 'R') or (R.Int32 <> Expected) then
      Lost('the server speaks another protocol');
    Result := Copy(R.Data, 5, Length(R.Data));
  end;

  function Hmac(const Key: TByteArray; const Text: string): TByteArray;
  begin
    Result := HashLib.HmacDigest(Key, HashLib.StrToBytes(Text),
      HashLib.haSha256);
  end;

var
  Nonce, First, FromServer, Last, All, ServerNonce: string;
  Salted, ClientKey, Stored, Proof, Sign: TByteArray;
  H: THashState;
  I, Rounds: Integer;
begin
  { the server lists the ways it knows, each ended by a zero byte }
  if Pos('SCRAM-SHA-256'#0, Offered) = 0 then
    Lost('the server asks for a way to log in that is not known here');
  { random bytes, so that no answer can be used a second time }
  Nonce := Base64X.B64Encode(Secrets.TokenBytes(18));
  First := 'n=,r=' + Nonce;
  { n,, says that there is no binding to the TLS channel }
  Send(Block('p', 'SCRAM-SHA-256'#0 + Int32Text(Length(First) + 3) + 'n,,' +
    First));
  { the nonce, the salt and the number of rounds of the server }
  FromServer := Step(11);
  ServerNonce := ScramPart(FromServer, 'r');
  Rounds := StrToIntDef(ScramPart(FromServer, 'i'), 0);
  { the nonce must start with ours; the limit on the rounds stops a server
    that would keep us busy for hours }
  if (Copy(ServerNonce, 1, Length(Nonce)) <> Nonce) or (Rounds < 1) or
    (Rounds > 100000000) then
    Lost('invalid SCRAM response (nonce mismatch)');
  { many rounds make it slow to guess the password from what is stored }
  Salted := HashLib.Pbkdf2Hmac('sha256', HashLib.StrToBytes(FPassword),
    Base64X.B64Decode(ScramPart(FromServer, 's')),
    Rounds, 32);
  { biws is n,, in Base64 }
  Last := 'c=biws,r=' + ServerNonce;
  { the proof covers the whole conversation }
  All := First + ',' + FromServer + ',' + Last;
  ClientKey := Hmac(Salted, 'Client Key');
  { the server keeps only this hash of the key, not the key }
  H := HashLib.Sha256(ClientKey);
  try
    Stored := H.Digest;
  finally
    H.Free;
  end;
  Proof := Hmac(Stored, All);
  { the server can take the signature off again and check the key by its hash
    }
  for I := 0 to High(Proof) do
    Proof[I] := Proof[I] xor ClientKey[I];
  Send(Block('p', Last + ',p=' + Base64X.B64Encode(Proof)));
  { the server proves that it knows the password, too }
  FromServer := Step(12);
  Sign := Hmac(Hmac(Salted, 'Server Key'), All);
  { a false server could not make this signature }
  if ScramPart(FromServer, 'v') <> Base64X.B64Encode(Sign)
    then
    Lost('incorrect server signature');
end;

function TPgConnection.Parameter(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  { name and value take turns }
  I := 0;
  while I < Length(FParameters) do
  begin
    if FParameters[I] = Name then
      Exit(FParameters[I + 1]);
    Inc(I, 2);
  end;
end;

{ ---- statements }

function TPgConnection.Answer(const CopyData: string; Give: Boolean;
  Taken: PString): TPgResult;
var
  B: TBlock;
  R: TReader;
  I, Count, Size, RowsRead: Integer;
  Fault: EPgError;
  Row: TPgRow;
  Words_: TStringArray;
  Done: Int64;
begin
  Result := Default(TPgResult);
  Fault := nil;
  RowsRead := 0;
  Done := 0;
  try
    { blocks until the server is ready again }
    repeat
      B := Next;
      R := ReaderOf(B.Data);
      case B.Kind of
        { T: the columns of a result; a new result replaces the one before }
        'T':
          begin
            Result.Columns := nil;
            Result.Rows := nil;
            RowsRead := 0;
            { the number of columns, then for each its name and 18 bytes about
              it }
            Count := R.Int16;
            SetLength(Result.Columns, Count);
            for I := 0 to Count - 1 do
            begin
              Result.Columns[I].Name := R.Text;
              { the number of the table and of the column in it: not used }
              R.Bytes(6);
              Result.Columns[I].TypeOid := R.Int32;
              { size, modifier and format: not used, all values come as text }
              R.Bytes(8);
            end;
          end;
        { D: one row }
        'D':
          begin
            Row := nil;
            SetLength(Row, R.Int16);
            for I := 0 to High(Row) do
            begin
              Size := R.Int32;
              { a length of -1 is NULL, 0 an empty text }
              Row[I].IsNull := Size = -1;
              if Size > 0 then
                Row[I].Text := R.Bytes(Size);
            end;
            { the room is doubled, so that many rows do not mean many copies }
            if RowsRead = Length(Result.Rows) then
              SetLength(Result.Rows, Math.Max(16, 2 * RowsRead));
            Result.Rows[RowsRead] := Row;
            Inc(RowsRead);
          end;
        { C: the statement is done; its tag is such as INSERT 0 5 or SELECT 3
          }
        'C':
          begin
            Result.Tag := R.Text;
            Words_ := Result.Tag.Split([' ']);
            { the last word is the number of rows, if there is one }
            Result.RowCount := StrToInt64Def(Words_[High(Words_)], 0);
            { the sum, for several statements in one go }
            Inc(Done, Result.RowCount);
            { a statement without a table }
            if (Words_[0] <> 'SELECT') and (Words_[0] <> 'FETCH') and
              (RowsRead = 0) and (Result.Rows <> nil) then
              Result.Rows := nil;
          end;
        { G: the server waits for the data of COPY }
        'G':
          if Give then
          begin
            { in pieces, for a block has a limited size }
            I := 1;
            while I <= Length(CopyData) do
            begin
              Send(Block('d', Copy(CopyData, I, 65536)));
              Inc(I, 65536);
            end;
            { c: that was all }
            Send(Block('c', ''));
          end
          else
            { f: without data the COPY is given up, or the server would wait
              for ever }
            Send(Block('f', 'use CopyIn for COPY FROM STDIN'#0));
        { d: a piece of the output of COPY }
        'd':
          if Taken <> nil then
            Taken^ := Taken^ + B.Data;
        'E':
          begin
            { the first one tells most }
            if Fault = nil then
              Fault := ErrorOf(B.Data);
          end;
        { Z: the end of the answer; the letter is the state of the transaction
          }
        'Z':
          begin
            FState := R.Bytes(1)[1];
            Break;
          end;
        { parse, bind and close done, no data, empty statement, end of a part:
          nothing to do }
        '1', '2', '3', 'n', 'I', 's', 'H', 'c', 't': ;
      else
        Lost('the server speaks another protocol');
      end;
    until False;
  except
    on Exception do
    begin
      { the error that was read is more useful than the lost line }
      { the server says goodbye before it closes the line }
      if (Fault <> nil) and (FSock = nil) then
        raise Fault;
      Fault.Free;
      { the answer was not read to its end, so the connection cannot go on }
      if FSock <> nil then
      begin
        FSock.Close;
        FreeAndNil(FSock);
        FState := 'I';
      end;
      raise;
    end;
  end;
  { the room that was too much goes }
  SetLength(Result.Rows, RowsRead);
  { for data given by the caller, the rows of all statements together }
  if Give then
    Result.RowCount := Done;
  { only now, for the connection is ready for the next statement }
  if Fault <> nil then
    raise Fault;
end;

procedure CheckText(const Sql: string);
begin
  if Pos(#0, Sql) > 0 then
    raise EPgInterfaceError.Create('A statement cannot hold a zero byte');
end;

function TPgConnection.Execute(const Sql: string): TPgResult;
begin
  Usable;
  CheckText(Sql);
  { Q: a simple statement; it may hold several, separated by semicolons }
  Send(Block('Q', Sql + #0));
  Result := Answer;
end;

{ Parse, with the types left to the server }
function ParseBlock(const Sql: string): string;
begin
  { no name, the statement, and no types }
  Result := Block('P', #0 + Sql + #0 + Int16Text(0));
end;

function BindBlock(const Values: array of TPgValue): string;
var
  I: Integer;
begin
  { the count is sent in two bytes }
  if Length(Values) > 65535 then
    raise EPgInterfaceError.Create('More than 65535 values');
  { no name for portal and statement, all values as text }
  Result := #0#0 + Int16Text(0) + Int16Text(Length(Values));
  for I := 0 to High(Values) do
    if Values[I].IsNull then
      { a length of -1 means NULL }
      Result := Result + Int32Text(-1)
    else
    begin
      if Pos(#0, Values[I].Text) > 0 then
        raise EPgDataError.Create('A text in PostgreSQL cannot hold a ' +
          'zero byte');
      Result := Result + Int32Text(Length(Values[I].Text)) + Values[I].Text;
    end;
  { the results come as text, too }
  Result := Block('B', Result + Int16Text(0));
end;

function TPgConnection.Bound(const Sql: string; const Values: array of
  TPgValue): TPgResult;
var
  Data: string;
begin
  Usable;
  CheckText(Sql);
  { all at once, so that the server is asked only one time }
  { parse, bind, describe, execute without a limit of rows, and synchronise }
  Data := ParseBlock(Sql) + BindBlock(Values) + Block('D', 'P'#0) +
    Block('E', #0 + Int32Text(0)) + Block('S', '');
  Send(Data);
  Result := Answer;
end;

{ $1, $2 ... for %s, and % for %%. Count: how many %s there are }
function Numbered(const Sql: string; out Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  Count := 0;
  I := 1;
  while I <= Length(Sql) do
  begin
    if Sql[I] <> '%' then
      Result := Result + Sql[I]
    else
    begin
      { the character after the percent sign decides }
      Inc(I);
      case Copy(Sql, I, 1) of
        '%': Result := Result + '%';
        's':
          begin
            Inc(Count);
            Result := Result + '$' + IntToStr(Count);
          end;
        '(': raise EPgProgrammingError.Create('%(name)s is for ' +
          'ExecuteNamed');
      { the same message as in psycopg }
      else
        raise EPgProgrammingError.Create('only %s and %% are allowed ' +
          'after a percent sign, not ''%' + Copy(Sql, I, 1) + '''');
      end;
    end;
    Inc(I);
  end;
end;

function TPgConnection.Execute(const Sql: string; const Values: array of
  TPgValue): TPgResult;
var
  Text: string;
  Count: Integer;
begin
  Text := Numbered(Sql, Count);
  { a wrong count is noticed before anything is sent }
  if Count <> Length(Values) then
    raise EPgProgrammingError.CreateFmt('the query has %d placeholders but' +
      ' %d parameters were passed', [Count, Length(Values)]);
  Result := Bound(Text, Values);
end;

function TPgConnection.ExecuteNamed(const Sql: string; const Pairs: array of
  TPgValue): TPgResult;
var
  Used: TPgRow;
  { of each pair, 0 while it is not used }
  Numbers: array of Integer;
  I, K, Last: Integer;
  Text, Name: string;
begin
  { names and values take turns }
  if Odd(Length(Pairs)) then
    raise EPgInterfaceError.Create('A name without a value');
  Used := nil;
  Numbers := nil;
  SetLength(Numbers, Length(Pairs) div 2);
  Text := '';
  I := 1;
  while I <= Length(Sql) do
  begin
    if Sql[I] <> '%' then
      Text := Text + Sql[I]
    { %% is a percent sign }
    else if Copy(Sql, I + 1, 1) = '%' then
    begin
      Text := Text + '%';
      Inc(I);
    end
    else
    begin
      { the name ends at the next )s }
      Last := Pos(')s', Sql, I);
      if (Copy(Sql, I + 1, 1) <> '(') or (Last = 0) then
        raise EPgProgrammingError.Create('only %(name)s and %% are ' +
          'allowed after a percent sign');
      Name := Copy(Sql, I + 2, Last - I - 2);
      { the last pair with this name wins, as in a Python dict }
      K := High(Numbers);
      while K >= 0 do
      begin
        if Pairs[2 * K].Text = Name then
          Break;
        Dec(K);
      end;
      if K < 0 then
        raise EPgProgrammingError.CreateFmt('query parameter missing: %s',
          [Name]);
      { a name that comes again uses the same number, and the value is sent
        once }
      if Numbers[K] = 0 then
      begin
        SetLength(Used, Length(Used) + 1);
        Used[High(Used)] := Pairs[2 * K + 1];
        Numbers[K] := Length(Used);
      end;
      Text := Text + '$' + IntToStr(Numbers[K]);
      { the place of the s; the step below goes past it }
      I := Last + 1;
    end;
    Inc(I);
  end;
  Result := Bound(Text, Used);
end;

function TPgConnection.ExecuteMany(const Sql: string; const Rows: array of
  TPgRow): Int64;
const
  cAtOnce = 1000;
var
  Text, Data: string;
  I, Count: Integer;
  Own: Boolean;
begin
  Usable;
  CheckText(Sql);
  Text := Numbered(Sql, Count);
  { all rows are checked before anything is sent }
  for I := 0 to High(Rows) do
    if Length(Rows[I]) <> Count then
      raise EPgProgrammingError.CreateFmt('the query has %d placeholders ' +
        'but %d parameters were passed', [Count, Length(Rows[I])]);
  Result := 0;
  if Length(Rows) = 0 then
    Exit;
  { all rows or none, unless the caller has its own transaction }
  Own := not InTransaction;
  if Own then
    StartTransaction;
  try
    I := 0;
    while I < Length(Rows) do
    begin
      { the answers have to be read before the pipe to the server is full }
      { parse once for each group, then bind and execute for each row }
      if I mod cAtOnce = 0 then
        Data := ParseBlock(Text);
      { no answer is waited for between the rows }
      Data := Data + BindBlock(Rows[I]) + Block('E', #0 + Int32Text(0));
      Inc(I);
      if (I mod cAtOnce = 0) or (I = Length(Rows)) then
      begin
        Send(Data + Block('S', ''));
        { the rows of the whole group }
        Inc(Result, Answer('', True).RowCount);
      end;
    end;
    if Own then
      Commit;
  except
    on Exception do
    begin
      { a lost connection has rolled back already }
      if Own and Connected then
        Rollback;
      raise;
    end;
  end;
end;

function TPgConnection.InTransaction: Boolean;
begin
  { I: none, T: open, E: open but failed }
  Result := FState <> 'I';
end;

procedure TPgConnection.StartTransaction;
begin
  Usable;
  if InTransaction then
    raise EPgInterfaceError.Create('There is a transaction already');
  Execute('BEGIN');
end;

procedure TPgConnection.Commit;
begin
  Usable;
  { without a transaction there is nothing to do }
  if not InTransaction then
    Exit;
  { COMMIT of a transaction that has failed takes it back without a word }
  if FState = 'E' then
  begin
    Execute('ROLLBACK');
    raise EPgInterfaceError.Create('The transaction had failed and was ' +
      'taken back');
  end;
  Execute('COMMIT');
end;

procedure TPgConnection.Rollback;
begin
  Usable;
  if InTransaction then
    Execute('ROLLBACK');
end;

function TPgConnection.CopyIn(const Sql, Data: string): Int64;
begin
  Usable;
  CheckText(Sql);
  { a COPY is a simple statement that is answered with G }
  Send(Block('Q', Sql + #0));
  Result := Answer(Data, True).RowCount;
end;

function TPgConnection.CopyOut(const Sql: string): string;
begin
  Usable;
  CheckText(Sql);
  Result := '';
  Send(Block('Q', Sql + #0));
  { the pieces are added to Result as they come }
  Answer('', False, @Result);
end;

function TPgConnection.WaitNotify(Seconds: Double): Boolean;
var
  Limit, Before: Double;
  Until_: TDateTime;
  Part: RawByteString;
  Size: Integer;
  B: TBlock;
begin
  Usable;
  { the end of the wait; a day has 86400 seconds }
  Until_ := Now + Seconds / 86400;
  Before := FSock.GetTimeout;
  { a notification that is there already ends the wait at once }
  while (FNotifies = nil) and (FSock <> nil) do
  begin
    { whole blocks that are there already }
    if Length(FBuffer) - FAt + 1 >= 5 then
    begin
      Size := ReaderOf(Copy(FBuffer, FAt + 1, 4)).Int32;
      if Length(FBuffer) - FAt >= Size then
      begin
        B.Kind := FBuffer[FAt];
        B.Data := Copy(FBuffer, FAt + 5, Size - 4);
        Inc(FAt, Size + 1);
        { only messages outside an answer may come now }
        if not Aside(B) then
          Lost(IfThen(B.Kind = 'E', 'the server has ended the connection',
            'the server speaks another protocol'));
        { a block may be followed by another }
        Continue;
      end;
    end;
    { at least a millisecond, for 0 would not be a time limit }
    Limit := Math.Max(0.001, (Until_ - Now) * 86400);
    Part := '';
    try
      FSock.SetTimeout(Limit);
      try
        Part := FSock.RecvStr(65536);
      finally
        { the old limit is put back even after an error }
        FSock.SetTimeout(Before);
      end;
    except
      on EPyTimeoutError do
      begin
        { time is over; otherwise the socket woke up a little early }
        if Now >= Until_ then
          Break;
        Continue;
      end;
      on E: Exception do
        Lost('could not receive data from server: ' + E.Message);
    end;
    if Part = '' then
      Lost('server closed the connection unexpectedly');
    { perhaps only a part of a block; the loop looks again }
    FBuffer := FBuffer + Part;
  end;
  Result := FNotifies <> nil;
end;

function TPgConnection.TakeNotifies: TPgNotifyArray;
begin
  { each notification is given out once }
  Result := FNotifies;
  FNotifies := nil;
end;

end.
