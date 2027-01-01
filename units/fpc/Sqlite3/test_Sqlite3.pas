program test_Sqlite3;

{ Test runner of Sqlite3: the steps of src/sqlite3_goldens.py, with the
  answers of real CPython 3.12 (sqlite3_goldens.inc). A value in a step is
  a Python literal (see ParseLit); the callables are named the same as in
  the generator. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, TestKit, ServerKit, Warnings,
  DateTimeX, Math, Sqlite3;

{$I sqlite3_goldens.inc}

type
  { the objects of the literals; the class names are Python's }
  Point = class
  public
    X, Y: TSqlValue;
  end;

  Conf = class(TSqlConformable)
  public
    V: TSqlValue;
    function Conform(out Adapted: TSqlValue): Boolean; override;
  end;

  Plain = class
  end;

  { the aggregates }
  Sum = class(TSqlAggregate)
  public
    Total: TSqlValue;
    constructor Create; override;
    procedure Step(const Args: TSqlValue); override;
    function Finalize: TSqlValue; override;
  end;

  NoStep = class(TSqlAggregate)
  public
    function Finalize: TSqlValue; override;
  end;

  NoFinal = class(TSqlAggregate)
  public
    procedure Step(const Args: TSqlValue); override;
  end;

  StepRaise = class(TSqlAggregate)
  public
    procedure Step(const Args: TSqlValue); override;
    function Finalize: TSqlValue; override;
  end;

  FinalRaise = class(TSqlAggregate)
  public
    procedure Step(const Args: TSqlValue); override;
    function Finalize: TSqlValue; override;
  end;

  InitRaise = class(TSqlAggregate)
  public
    constructor Create; override;
    procedure Step(const Args: TSqlValue); override;
    function Finalize: TSqlValue; override;
  end;

  FinalBad = class(TSqlAggregate)
  public
    procedure Step(const Args: TSqlValue); override;
    function Finalize: TSqlValue; override;
  end;

  NoInverse = class(TSqlAggregate)
  public
    Total: Int64;
    procedure Step(const Args: TSqlValue); override;
    function Value: TSqlValue; override;
    function Finalize: TSqlValue; override;
  end;

  Window = class(NoInverse)
  public
    procedure Inverse(const Args: TSqlValue); override;
  end;

  ValueRaise = class(Window)
  public
    function Value: TSqlValue; override;
  end;

  { the functions and the other callables }
  TCalls = class
  public
    function FAdd(const Args: TSqlValue): TSqlValue;
    function FEcho(const Args: TSqlValue): TSqlValue;
    function FTypes(const Args: TSqlValue): TSqlValue;
    function FRaise(const Args: TSqlValue): TSqlValue;
    function FList(const Args: TSqlValue): TSqlValue;
    function FBig(const Args: TSqlValue): TSqlValue;
    function FConcat(const Args: TSqlValue): TSqlValue;
    function FBlob(const Args: TSqlValue): TSqlValue;
    function FFloat(const Args: TSqlValue): TSqlValue;
    function FNone(const Args: TSqlValue): TSqlValue;
    function FBool(const Args: TSqlValue): TSqlValue;
    function CRev(const A, B: string): TSqlValue;
    function CLen(const A, B: string): TSqlValue;
    function CRaise(const A, B: string): TSqlValue;
    function CBig(const A, B: string): TSqlValue;
    function CStr(const A, B: string): TSqlValue;
    function AuthSecret(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function AuthIgnore(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function AuthLog(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function AuthRaise(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function AuthBad(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function AuthBig(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function AuthDeny(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function PCount: TSqlValue;
    function PAbort: TSqlValue;
    function PRaise: TSqlValue;
    procedure TLog(const Statement: string);
    procedure TRaise(const Statement: string);
    function APoint(const V: TSqlValue): TSqlValue;
    function AInt(const V: TSqlValue): TSqlValue;
    function AStr(const V: TSqlValue): TSqlValue;
    function ARaise(const V: TSqlValue): TSqlValue;
    function VPoint(const Data: RawByteString): TSqlValue;
    function VUpper(const Data: RawByteString): TSqlValue;
    function VRaise(const Data: RawByteString): TSqlValue;
    function VLen(const Data: RawByteString): TSqlValue;
    function TUpper(const Data: RawByteString): TSqlValue;
    function RDict(Cursor: TSqliteCursor;
      const Row: TSqlValue): TSqlValue;
    function RFirst(Cursor: TSqliteCursor;
      const Row: TSqlValue): TSqlValue;
    function RRow(Cursor: TSqliteCursor;
      const Row: TSqlValue): TSqlValue;
    procedure Backup(Status, Remaining, PageCount: Integer);
    procedure ShowWarning(const Rec: TWarningRecord);
  end;

  ERaise = class(Exception);

  TOther = class(TThread)
  public
    Sql, Res: string;
  protected
    procedure Execute; override;
  end;

var
  Calls: TCalls;
  Con: TSqliteConnection;
  Cur: TSqliteCursor;
  MyCursors: TList;
  Blob: TSqliteBlob;
  RowV: TSqlValue;
  Log: TStringList;
  BackupSteps: TStringList;
  TmpDir: string;
  Data: RawByteString;
  Objects: TList;

const
  BIG = '1180591620717411303424';

function Track(Obj: TObject): TObject;
begin
  Objects.Add(Obj);
  Result := Obj;
end;

{ ---- the literals ---- }

function Utf8Of(CP: LongWord): string;
begin
  if CP < $80 then
    Result := Chr(CP)
  else if CP < $800 then
    Result := Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Chr($E0 or (CP shr 12)) + Chr($80 or ((CP shr 6) and $3F)) +
      Chr($80 or (CP and $3F))
  else
    Result := Chr($F0 or (CP shr 18)) + Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
end;

type
  TLit = record
    S: string;
    P: Integer;
  end;

procedure SkipBlank(var L: TLit);
begin
  while (L.P <= Length(L.S)) and (L.S[L.P] = ' ') do
    Inc(L.P);
end;

function Peek(var L: TLit): Char;
begin
  SkipBlank(L);
  if L.P <= Length(L.S) then
    Result := L.S[L.P]
  else
    Result := #0;
end;

procedure Expect(var L: TLit; C: Char);
begin
  if Peek(L) <> C then
    raise Exception.CreateFmt('literal: %s expected at %d in %s',
      [C, L.P, L.S]);
  Inc(L.P);
end;

function ParseValue(var L: TLit): TSqlValue; forward;

function ParseQuoted(var L: TLit; IsBytes: Boolean): RawByteString;
var
  Q, C: Char;
begin
  Q := L.S[L.P];
  Inc(L.P);
  Result := '';
  while L.S[L.P] <> Q do
  begin
    C := L.S[L.P];
    if C = '\' then
    begin
      Inc(L.P);
      C := L.S[L.P];
      case C of
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'r': Result := Result + #13;
        'x':
          begin
            if IsBytes then
              Result := Result + Chr(StrToInt('$' + Copy(L.S, L.P + 1, 2)))
            else
              Result := Result + Utf8Of(StrToInt('$' +
                Copy(L.S, L.P + 1, 2)));
            Inc(L.P, 2);
          end;
      else
        Result := Result + C;
      end;
    end
    else
      Result := Result + C;
    Inc(L.P);
  end;
  Inc(L.P);
end;

{ the items up to Close, after the opening bracket }
function ParseItems(var L: TLit; Close: Char; out Trailing: Boolean):
  TSqlValue;
begin
  Result := SqlTuple([]);
  Trailing := False;
  while Peek(L) <> Close do
  begin
    SqlAppend(Result, ParseValue(L));
    Trailing := False;
    if Peek(L) = ',' then
    begin
      Inc(L.P);
      Trailing := True;
    end;
  end;
  Inc(L.P);
end;

function IntItem(const V: TSqlValue; I: Integer): Integer;
begin
  if I <= High(V.Items) then
    Result := V.Items[I].I
  else
    Result := 0;
end;

function ParsePrimary(var L: TLit): TSqlValue;
var
  C: Char;
  Start: Integer;
  Name, Num: string;
  Args: TSqlValue;
  Trailing: Boolean;
  P: Point;
  Cf: Conf;
begin
  C := Peek(L);
  if (C = '''') or (C = '"') then
  begin
    Result := SqlStr(ParseQuoted(L, False));
    { 'a' 'b' is 'ab' }
    while Peek(L) in ['''', '"'] do
      Result.S := Result.S + ParseQuoted(L, False);
    Exit;
  end;
  if (C = 'b') and (L.P < Length(L.S)) and (L.S[L.P + 1] in ['''', '"']) then
  begin
    Inc(L.P);
    Exit(SqlBytes(ParseQuoted(L, True)));
  end;
  if C = '(' then
  begin
    Inc(L.P);
    Result := ParseItems(L, ')', Trailing);
    if (Length(Result.Items) = 1) and not Trailing then
      Result := Result.Items[0];
    Exit;
  end;
  if C = '[' then
  begin
    Inc(L.P);
    Result := ParseItems(L, ']', Trailing);
    Result.Kind := sqList;
    Exit;
  end;
  if C = '{' then
  begin
    Inc(L.P);
    Result := SqlDict([], []);
    while Peek(L) <> '}' do
    begin
      Name := ParsePrimary(L).S;
      Expect(L, ':');
      SetLength(Result.Keys, Length(Result.Keys) + 1);
      Result.Keys[High(Result.Keys)] := Name;
      SqlAppend(Result, ParseValue(L));
      if Peek(L) = ',' then
        Inc(L.P);
    end;
    Inc(L.P);
    Exit;
  end;
  if C in ['-', '0'..'9'] then
  begin
    Start := L.P;
    Inc(L.P);
    while (L.P <= Length(L.S)) and (L.S[L.P] in ['0'..'9', 'a'..'f', 'x',
      '.', 'E', '+', '-']) do
    begin
      if (L.S[L.P] in ['+', '-']) and not (L.S[L.P - 1] in ['e', 'E']) then
        Break;
      Inc(L.P);
    end;
    Num := Copy(L.S, Start, L.P - Start);
    if Copy(Num, 1, 2) = '0x' then
      Exit(SqlInt(StrToInt64('$' + Copy(Num, 3, MaxInt))));
    if (Pos('.', Num) > 0) or (Pos('e', Num) > 0) then
    begin
      if Num = '1e400' then
        Exit(SqlFloat(Math.Infinity));
      Exit(SqlFloat(StrToFloat(Num, DefaultFormatSettings)));
    end;
    Exit(SqlIntText(Num));
  end;
  Start := L.P;
  while (L.P <= Length(L.S)) and (L.S[L.P] in ['A'..'Z', 'a'..'z', '_'])
  do
    Inc(L.P);
  Name := Copy(L.S, Start, L.P - Start);
  if Name = 'None' then
    Exit(SqlNone);
  if Name = 'True' then
    Exit(SqlBool(True));
  if Name = 'False' then
    Exit(SqlBool(False));
  Expect(L, '(');
  Args := ParseItems(L, ')', Trailing);
  if Name = 'date' then
    Result := SqlDate(DateCreate(IntItem(Args, 0), IntItem(Args, 1),
      IntItem(Args, 2)))
  else if Name = 'datetime' then
    Result := SqlDateTime(DateTimeCreate(IntItem(Args, 0), IntItem(Args, 1),
      IntItem(Args, 2), IntItem(Args, 3), IntItem(Args, 4),
      IntItem(Args, 5), IntItem(Args, 6)))
  else if Name = 'Point' then
  begin
    P := Point(Track(Point.Create));
    P.X := Args.Items[0];
    P.Y := Args.Items[1];
    Result := SqlObject(P);
  end
  else if Name = 'Conf' then
  begin
    Cf := Conf(Track(Conf.Create));
    Cf.V := Args.Items[0];
    Result := SqlObject(Cf);
  end
  else if Name = 'Plain' then
    Result := SqlObject(Track(Plain.Create))
  else if Name = 'bytearray' then
    Result := SqlByteArray(Args.Items[0].S)
  else
    raise Exception.Create('literal: unknown name ' + Name);
end;

function ParseValue(var L: TLit): TSqlValue;
var
  N: TSqlValue;
  I: Integer;
  S: string;
begin
  Result := ParsePrimary(L);
  if Peek(L) = '*' then
  begin
    Inc(L.P);
    N := ParsePrimary(L);
    S := '';
    for I := 1 to N.I do
      S := S + Result.S;
    Result.S := S;
  end;
end;

function Lit(const S: string): TSqlValue;
var
  L: TLit;
begin
  L.S := S;
  L.P := 1;
  Result := ParseValue(L);
end;

{ ---- repr ---- }

function Rep(const V: TSqlValue): string;
var
  I: Integer;
begin
  case V.Kind of
    sqTuple, sqList:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + Rep(V.Items[I]);
        end;
        if V.Kind = sqList then
          Result := '[' + Result + ']'
        else if Length(V.Items) = 1 then
          Result := '(' + Result + ',)'
        else
          Result := '(' + Result + ')';
      end;
    sqDict:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + SqlRepr(SqlStr(V.Keys[I])) + ': ' +
            Rep(V.Items[I]);
        end;
        Result := '{' + Result + '}';
      end;
    sqObject:
      if V.Obj is Point then
        Result := 'Point(' + Rep(Point(V.Obj).X) + ', ' +
          Rep(Point(V.Obj).Y) + ')'
      else if V.Obj is Plain then
        Result := 'Plain()'
      else
        Result := SqlRepr(V);
  else
    Result := SqlRepr(V);
  end;
end;

{ what netscript prints: a str as it is }
function Res(const V: TSqlValue): string;
begin
  if V.Kind = sqStr then
    Result := V.S
  else
    Result := Rep(V);
end;

function StrList(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + SqlRepr(SqlStr(A[I]));
  end;
  Result := '[' + Result + ']';
end;

function PyNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if Copy(E.ClassName, 1, 7) = 'ECodecs' then
    Result := Copy(E.ClassName, 8, MaxInt)
  else
    Result := E.ClassName;
end;

function Tidy(const S: string): string;
var
  P, Q: Integer;
  Rest: string;
begin
  Result := '';
  Rest := S;
  P := Pos('thread id ', Rest);
  while P > 0 do
  begin
    Q := P + 10;
    while (Q <= Length(Rest)) and (Rest[Q] in ['0'..'9']) do
      Inc(Q);
    Result := Result + Copy(Rest, 1, P + 9);
    if Q > P + 10 then
      Result := Result + '<id>';
    Rest := Copy(Rest, Q, MaxInt);
    P := Pos('thread id ', Rest);
  end;
  Result := Result + Rest;
end;

function ErrorText(E: Exception): string;
begin
  Result := PyNameOf(E) + ': ' + E.Message;
  if (E is ESqliteError) and ESqliteError(E).HasErrorCode then
    Result := Result + Format(' (%d %s)', [ESqliteError(E).SqliteErrorCode,
      ESqliteError(E).SqliteErrorName]);
  Result := Tidy(Result);
end;

procedure Unraisable(E: Exception; const Where: string);
begin
  KitPrint('unraisable: ' + PyNameOf(E) + ': ' + E.Message);
end;

{ ---- the objects ---- }

function Conf.Conform(out Adapted: TSqlValue): Boolean;
begin
  Adapted := V;
  Result := V.Kind <> sqNone;
end;

{ self.total += a }
function AddValues(const A, B: TSqlValue; const Op: string): TSqlValue;
begin
  if not (B.Kind in [sqInt, sqBool, sqFloat]) then
    raise EPyTypeError.CreateFmt('unsupported operand type(s) for %s: ' +
      '''%s'' and ''%s''', [Op, SqlTypeName(A), SqlTypeName(B)]);
  if (A.Kind = sqFloat) or (B.Kind = sqFloat) then
  begin
    if A.Kind = sqFloat then
      if B.Kind = sqFloat then
        Result := SqlFloat(A.F + B.F)
      else
        Result := SqlFloat(A.F + B.I)
    else
      Result := SqlFloat(A.I + B.F);
  end
  else
    Result := SqlInt(A.I + B.I);
end;

constructor Sum.Create;
begin
  inherited Create;
  Total := SqlInt(0);
end;

procedure Sum.Step(const Args: TSqlValue);
var
  I: Integer;
begin
  for I := 0 to High(Args.Items) do
    Total := AddValues(Total, Args.Items[I], '+=');
end;

function Sum.Finalize: TSqlValue;
begin
  Result := Total;
end;

function NoStep.Finalize: TSqlValue;
begin
  Result := SqlInt(1);
end;

procedure NoFinal.Step(const Args: TSqlValue);
begin
end;

procedure StepRaise.Step(const Args: TSqlValue);
begin
  raise EPyValueError.Create('in step');
end;

function StepRaise.Finalize: TSqlValue;
begin
  Result := SqlInt(2);
end;

procedure FinalRaise.Step(const Args: TSqlValue);
begin
end;

function FinalRaise.Finalize: TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in finalize');
end;

constructor InitRaise.Create;
begin
  inherited Create;
  raise EPyValueError.Create('in init');
end;

procedure InitRaise.Step(const Args: TSqlValue);
begin
end;

function InitRaise.Finalize: TSqlValue;
begin
  Result := SqlInt(3);
end;

procedure FinalBad.Step(const Args: TSqlValue);
begin
end;

function FinalBad.Finalize: TSqlValue;
begin
  Result := SqlList([SqlInt(1), SqlInt(2)]);
end;

procedure NoInverse.Step(const Args: TSqlValue);
begin
  Inc(Total, Args.Items[0].I);
end;

function NoInverse.Value: TSqlValue;
begin
  Result := SqlInt(Total);
end;

function NoInverse.Finalize: TSqlValue;
begin
  Result := SqlInt(Total);
end;

procedure Window.Inverse(const Args: TSqlValue);
begin
  Dec(Total, Args.Items[0].I);
end;

function ValueRaise.Value: TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in value');
end;

{ ---- the callables ---- }

function TCalls.FAdd(const Args: TSqlValue): TSqlValue;
var
  I: Integer;
begin
  Result := SqlInt(0);
  for I := 0 to High(Args.Items) do
    Result := AddValues(Result, Args.Items[I], '+');
end;

function TCalls.FEcho(const Args: TSqlValue): TSqlValue;
begin
  if Length(Args.Items) > 0 then
    Result := Args.Items[0]
  else
    Result := SqlNone;
end;

function TCalls.FTypes(const Args: TSqlValue): TSqlValue;
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to High(Args.Items) do
  begin
    if I > 0 then
      S := S + ' ';
    S := S + SqlTypeName(Args.Items[I]);
  end;
  Result := SqlStr(S);
end;

function TCalls.FRaise(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('boom');
end;

function TCalls.FList(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlList([SqlInt(1)]);
end;

function TCalls.FBig(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlIntText(BIG);
end;

function StrOf(const V: TSqlValue): string;
begin
  if V.Kind = sqStr then
    Result := V.S
  else
    Result := SqlRepr(V);
end;

function TCalls.FConcat(const Args: TSqlValue): TSqlValue;
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to High(Args.Items) do
    S := S + StrOf(Args.Items[I]);
  Result := SqlStr(S);
end;

function TCalls.FBlob(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlBytes(#0#1 + StringOfChar(#0, Length(Args.Items)));
end;

function TCalls.FFloat(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlFloat(0.5);
end;

function TCalls.FNone(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlNone;
end;

function TCalls.FBool(const Args: TSqlValue): TSqlValue;
begin
  Result := SqlBool(True);
end;

function TCalls.CRev(const A, B: string): TSqlValue;
begin
  Result := SqlInt(Ord(A < B) - Ord(A > B));
end;

function CodePoints(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

function TCalls.CLen(const A, B: string): TSqlValue;
begin
  Result := SqlInt(CodePoints(A) - CodePoints(B));
end;

function TCalls.CRaise(const A, B: string): TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in collation');
end;

function TCalls.CBig(const A, B: string): TSqlValue;
begin
  if A > B then
    Result := SqlIntText(BIG)
  else if A < B then
    Result := SqlIntText('-' + BIG)
  else
    Result := SqlInt(0);
end;

function TCalls.CStr(const A, B: string): TSqlValue;
begin
  Result := SqlStr('x');
end;

function TCalls.AuthSecret(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  if (Action = SQLITE_READ) and (Arg2.Kind = sqStr) and (Arg2.S = 'secret')
  then
    Result := SqlInt(SQLITE_DENY)
  else
    Result := SqlInt(SQLITE_OK);
end;

function TCalls.AuthIgnore(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  if (Action = SQLITE_READ) and (Arg2.Kind = sqStr) and (Arg2.S = 'secret')
  then
    Result := SqlInt(SQLITE_IGNORE)
  else
    Result := SqlInt(SQLITE_OK);
end;

function TCalls.AuthLog(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  Log.Add(Format('%d %s %s %s %s', [Action, SqlRepr(Arg1), SqlRepr(Arg2),
    SqlRepr(DbName), SqlRepr(Source)]));
  Result := SqlInt(SQLITE_OK);
end;

function TCalls.AuthRaise(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in authorizer');
end;

function TCalls.AuthBad(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  Result := SqlStr('x');
end;

function TCalls.AuthBig(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  Result := SqlInt(Int64(1) shl 40);
end;

function TCalls.AuthDeny(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  Result := SqlInt(SQLITE_DENY);
end;

function TCalls.PCount: TSqlValue;
begin
  Log.Add('progress');
  Result := SqlInt(0);
end;

function TCalls.PAbort: TSqlValue;
begin
  Result := SqlInt(1);
end;

function TCalls.PRaise: TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in progress');
end;

procedure TCalls.TLog(const Statement: string);
begin
  Log.Add(Statement);
end;

procedure TCalls.TRaise(const Statement: string);
begin
  raise EPyValueError.Create('in trace');
end;

function TCalls.APoint(const V: TSqlValue): TSqlValue;
begin
  Result := SqlStr(StrOf(Point(V.Obj).X) + ';' + StrOf(Point(V.Obj).Y));
end;

function TCalls.AInt(const V: TSqlValue): TSqlValue;
begin
  Result := SqlStr('int:' + IntToStr(V.I));
end;

function TCalls.AStr(const V: TSqlValue): TSqlValue;
begin
  Result := SqlStr(UpperCase(V.S));
end;

function TCalls.ARaise(const V: TSqlValue): TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in adapter');
end;

function TCalls.VPoint(const Data: RawByteString): TSqlValue;
var
  P: Point;
  K: Integer;
begin
  K := Pos(';', Data);
  P := Point(Track(Point.Create));
  P.X := SqlInt(StrToInt(Copy(Data, 1, K - 1)));
  P.Y := SqlInt(StrToInt(Copy(Data, K + 1, MaxInt)));
  Result := SqlObject(P);
end;

function TCalls.VUpper(const Data: RawByteString): TSqlValue;
begin
  Result := SqlStr(UpperCase(Data));
end;

function TCalls.VRaise(const Data: RawByteString): TSqlValue;
begin
  Result := SqlNone;
  raise EPyValueError.Create('in converter');
end;

function TCalls.VLen(const Data: RawByteString): TSqlValue;
begin
  Result := SqlInt(Length(Data));
end;

{ b.decode('utf-8', 'replace').upper(), for ASCII and invalid bytes }
function TCalls.TUpper(const Data: RawByteString): TSqlValue;
var
  I, N, K: Integer;
  B: Byte;
  S: string;
  Ok: Boolean;
begin
  S := '';
  I := 1;
  while I <= Length(Data) do
  begin
    B := Ord(Data[I]);
    if B < $80 then
    begin
      S := S + UpCase(Data[I]);
      Inc(I);
      Continue;
    end;
    if (B >= $C2) and (B <= $DF) then
      N := 1
    else if (B >= $E0) and (B <= $EF) then
      N := 2
    else if (B >= $F0) and (B <= $F4) then
      N := 3
    else
      N := 0;
    Ok := (N > 0) and (I + N <= Length(Data));
    if Ok then
      for K := 1 to N do
        if (Ord(Data[I + K]) and $C0) <> $80 then
          Ok := False;
    if Ok then
    begin
      S := S + Copy(Data, I, N + 1);
      Inc(I, N + 1);
    end
    else
    begin
      S := S + #$EF#$BF#$BD;
      Inc(I);
    end;
  end;
  Result := SqlStr(S);
end;

function TCalls.RDict(Cursor: TSqliteCursor;
  const Row: TSqlValue): TSqlValue;
begin
  Result := SqlDict(Cursor.Description, Row.Items);
end;

function TCalls.RFirst(Cursor: TSqliteCursor;
  const Row: TSqlValue): TSqlValue;
begin
  Result := Row.Items[0];
end;

{ sqlite3.Row; the rows are freed at the end }
function TCalls.RRow(Cursor: TSqliteCursor;
  const Row: TSqlValue): TSqlValue;
begin
  Result := TSqliteRow.Factory(Cursor, Row);
  Track(Result.Obj);
end;

procedure TCalls.Backup(Status, Remaining, PageCount: Integer);
begin
  BackupSteps.Add(Format('%d %d %d', [Status, Remaining, PageCount]));
end;

procedure TCalls.ShowWarning(const Rec: TWarningRecord);
begin
  KitPrint('warn: ' + Rec.CategoryName + ': ' + Rec.Message);
end;

procedure TOther.Execute;
begin
  try
    Cur.Execute(Sql);
    Res := '';
  except
    on E: Exception do
      Res := ErrorText(E);
  end;
end;

{ ---- the verbs ---- }

procedure Drop;
var
  I: Integer;
begin
  FreeAndNil(Blob);
  for I := 0 to MyCursors.Count - 1 do
    TObject(MyCursors[I]).Free;
  MyCursors.Clear;
  Cur := nil;
  if Con <> nil then
    try
      Con.Close;
    except
      on E: ESqliteError do
        ;
    end;
  FreeAndNil(Con);
end;

function NewCursor: TSqliteCursor;
begin
  Result := Con.Cursor;
  MyCursors.Add(Result);
end;

function PathOf(const Name: string): string;
begin
  if (Copy(Name, 1, 1) = ':') or (Copy(Name, 1, 5) = 'file:') then
    Result := StringReplace(Name, 'TMP', StringReplace(TmpDir, '\', '/',
      [rfReplaceAll]), [])
  else
    Result := IncludeTrailingPathDelimiter(TmpDir) + Name;
end;

type
  { a function as the factory of connect() }
  TMaker = class
  private
    FGot: string;
  public
    function Make(const Args: TSqliteConnectArgs): TSqliteConnection;
  end;

function TMaker.Make(const Args: TSqliteConnectArgs): TSqliteConnection;
begin
  FGot := Sqlite3.SqlRepr(SqlTuple([SqlStr(Args.Database)])) + ' ' +
    Sqlite3.SqlRepr(SqlList([SqlInt(Args.DetectTypes), Args.IsolationLevel,
    SqlFloat(Args.Timeout)]));
  Result := Sqlite3.SqliteConnect(Args);
end;

function DoMaker(const A: TStringArray): string;
var
  Maker: TMaker;
  Args: TSqliteConnectArgs;
begin
  Maker := TMaker.Create;
  try
    Args := Sqlite3.SqliteConnectArgs(A[0]);
    Args.Timeout := StrToFloat(A[1]);
    Args.DetectTypes := StrToInt(A[2]);
    Args.IsolationLevel := Lit(ServerKit.KitArg(A, 3, ''''''));
    Result := '';
    try
      Sqlite3.SqliteConnect(Args, @Maker.Make).Free;
    except
      on E: Exception do
        Result := ' ' + ErrorText(E);
    end;
    Result := Maker.FGot + Result;
  finally
    Maker.Free;
  end;
end;

function DoExtension(const Name: string): string;
begin
  Result := '';
  try
    Con.LoadExtension(Name);
  except
    { its text is that of the dynamic loader }
    on E: EOperationalError do
      Result := 'OperationalError';
  end;
end;

function DoConnect(const A: TStringArray): string;
var
  I: Integer;
  K, V, Db: string;
  Detect, Cache: Integer;
  Iso, Ac: TSqlValue;
  Uri, Same: Boolean;
  Timeout: Double;
begin
  Db := ':memory:';
  Detect := 0;
  Cache := 128;
  Iso := SqlStr('');
  Ac := SqlInt(LEGACY_TRANSACTION_CONTROL);
  Uri := False;
  Same := True;
  Timeout := 5.0;
  for I := 0 to High(A) do
  begin
    K := Copy(A[I], 1, Pos('=', A[I]) - 1);
    V := Copy(A[I], Pos('=', A[I]) + 1, MaxInt);
    if K = 'db' then
      Db := V
    else if K = 'detect' then
      Detect := StrToInt(V)
    else if K = 'iso' then
      Iso := Lit(V)
    else if K = 'ac' then
      Ac := Lit(V)
    else if K = 'cache' then
      Cache := StrToInt(V)
    else if K = 'uri' then
      Uri := V = '1'
    else if K = 'timeout' then
      Timeout := StrToFloat(V, DefaultFormatSettings)
    else if K = 'same' then
      Same := V = '1';
  end;
  Drop;
  Con := SqliteConnect(PathOf(Db), Timeout, Detect, Iso, Same, nil, Cache,
    Uri, Ac);
  Cur := NewCursor;
  Result := '';
end;

function OptLit(const A: TStringArray; I: Integer;
  out V: TSqlValue): Boolean;
begin
  Result := I <= High(A);
  if Result then
    V := Lit(A[I]);
end;

function DoState: string;
var
  LastRowId: string;
begin
  if Cur.HasLastRowId then
    LastRowId := IntToStr(Cur.LastRowId)
  else
    LastRowId := 'None';
  Result := Format('rowcount=%d lastrowid=%s in_transaction=%s ' +
    'total_changes=%d', [Cur.RowCount, LastRowId,
    KitBool(Con.InTransaction), Con.TotalChanges]);
end;

function DoDescFull: string;
var
  D: TSqlValue;
  I: Integer;
begin
  if not Cur.HasDescription then
    Exit('None');
  D := SqlTuple([]);
  for I := 0 to High(Cur.Description) do
    SqlAppend(D, SqlTuple([SqlStr(Cur.Description[I]), SqlNone, SqlNone,
      SqlNone, SqlNone, SqlNone, SqlNone]));
  Result := Rep(D);
end;

function FetchAllOf(C: TSqliteCursor): string;
begin
  Result := Rep(C.FetchAll);
end;

function DoItem(const Key: string): string;
var
  K: Integer;
  Row: TSqliteRow;
begin
  Row := TSqliteRow(RowV.Obj);
  if TryStrToInt(Key, K) then
    Result := Res(Row.Item(K))
  else
    Result := Res(Row.ItemByName(Key));
end;

function DoRowEq(const Sql: string): string;
var
  Other: TSqlValue;
begin
  Con.Execute(Sql).FetchOne(Other);
  Result := KitBool(TSqliteRow(RowV.Obj).Equals(Other.Obj));
end;

function DoFunc(const A: TStringArray): string;
var
  F: TSqlFunction;
  N: string;
begin
  N := A[2];
  if N = 'add' then F := @Calls.FAdd
  else if N = 'echo' then F := @Calls.FEcho
  else if N = 'types' then F := @Calls.FTypes
  else if N = 'raise' then F := @Calls.FRaise
  else if N = 'list' then F := @Calls.FList
  else if N = 'big' then F := @Calls.FBig
  else if N = 'concat' then F := @Calls.FConcat
  else if N = 'blob' then F := @Calls.FBlob
  else if N = 'float' then F := @Calls.FFloat
  else if N = 'none' then F := @Calls.FNone
  else if N = 'bool' then F := @Calls.FBool
  else F := nil;
  Con.CreateFunction(A[0], StrToInt(A[1]), F, Length(A) > 3);
  Result := '';
end;

function AggClass(const N: string): TSqlAggregateClass;
begin
  if N = 'sum' then Result := Sum
  else if N = 'nostep' then Result := NoStep
  else if N = 'nofinal' then Result := NoFinal
  else if N = 'stepraise' then Result := StepRaise
  else if N = 'finalraise' then Result := FinalRaise
  else if N = 'initraise' then Result := InitRaise
  else if N = 'finalbad' then Result := FinalBad
  else if N = 'window' then Result := Window
  else if N = 'noinverse' then Result := NoInverse
  else if N = 'valueraise' then Result := ValueRaise
  else Result := nil;
end;

function DoColl(const A: TStringArray): string;
var
  C: TSqlCollation;
begin
  if A[1] = 'rev' then C := @Calls.CRev
  else if A[1] = 'len' then C := @Calls.CLen
  else if A[1] = 'raise' then C := @Calls.CRaise
  else if A[1] = 'big' then C := @Calls.CBig
  else if A[1] = 'str' then C := @Calls.CStr
  else C := nil;
  Con.CreateCollation(A[0], C);
  Result := '';
end;

function DoAuth(const K: string): string;
var
  F: TSqlAuthorizer;
begin
  if K = 'secret' then F := @Calls.AuthSecret
  else if K = 'ignore' then F := @Calls.AuthIgnore
  else if K = 'log' then F := @Calls.AuthLog
  else if K = 'raise' then F := @Calls.AuthRaise
  else if K = 'bad' then F := @Calls.AuthBad
  else if K = 'big' then F := @Calls.AuthBig
  else if K = 'deny' then F := @Calls.AuthDeny
  else F := nil;
  Con.SetAuthorizer(F);
  Result := '';
end;

function DoProgress(const K: string; N: Integer): string;
var
  F: TSqlProgress;
begin
  if K = 'count' then F := @Calls.PCount
  else if K = 'abort' then F := @Calls.PAbort
  else if K = 'raise' then F := @Calls.PRaise
  else F := nil;
  Con.SetProgressHandler(F, N);
  Result := '';
end;

function DoTrace(const K: string): string;
var
  F: TSqlTrace;
begin
  if K = 'log' then F := @Calls.TLog
  else if K = 'raise' then F := @Calls.TRaise
  else F := nil;
  Con.SetTraceCallback(F);
  Result := '';
end;

function TypeOfName(const N: string): TSqlType;
begin
  if N = 'Point' then Result := SqlTypeOfClass(Point)
  else if N = 'Plain' then Result := SqlTypeOfClass(Plain)
  else if N = 'int' then Result := SqlTypeOfKind(sqInt)
  else if N = 'str' then Result := SqlTypeOfKind(sqStr)
  else if N = 'float' then Result := SqlTypeOfKind(sqFloat)
  else Result := SqlTypeOfKind(sqBytes);
end;

function DoAdapter(const T, K: string): string;
var
  F: TSqlAdapter;
begin
  if K = 'point' then F := @Calls.APoint
  else if K = 'int' then F := @Calls.AInt
  else if K = 'str' then F := @Calls.AStr
  else F := @Calls.ARaise;
  RegisterAdapter(TypeOfName(T), F);
  Result := '';
end;

function DoConverter(const N, K: string): string;
var
  F: TSqlConverter;
begin
  if K = 'point' then F := @Calls.VPoint
  else if K = 'upper' then F := @Calls.VUpper
  else if K = 'len' then F := @Calls.VLen
  else F := @Calls.VRaise;
  RegisterConverter(N, F);
  Result := '';
end;

function SortedConverters: string;
var
  L: TStringList;
  A: TStringArray;
  I: Integer;
begin
  L := TStringList.Create;
  try
    for I := 0 to High(ConverterNames) do
      L.Add(ConverterNames[I]);
    L.Sort;
    A := nil;
    SetLength(A, L.Count);
    for I := 0 to L.Count - 1 do
      A[I] := L[I];
  finally
    L.Free;
  end;
  Result := StrList(A);
end;

function Joined(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + A[I];
  end;
end;

function DoBackup(const A: TStringArray): string;
var
  Target: TSqliteConnection;
  Progress: TSqlBackupProgress;
  Name: string;
  I: Integer;
  Lines: TStringArray;
begin
  Target := SqliteConnect(':memory:');
  try
    BackupSteps.Clear;
    Progress := nil;
    Name := 'main';
    for I := 1 to High(A) do
      if A[I] = 'progress' then
        Progress := @Calls.Backup
      else if Copy(A[I], 1, 5) = 'name=' then
        Name := Copy(A[I], 6, MaxInt);
    Con.Backup(Target, StrToInt(A[0]), Progress, Name);
    Lines := nil;
    for I := 0 to BackupSteps.Count - 1 do
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := BackupSteps[I];
    end;
    for Name in Target.IterDump do
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := Name;
    end;
    Result := Joined(Lines);
  finally
    Target.Free;
  end;
end;

function DoWith(const A: TStringArray): string;
begin
  Con.Enter;
  try
    Con.Execute(A[0]);
    if Length(A) > 1 then
      raise ERaise.Create('in with');
  except
    on E: Exception do
    begin
      Con.ExitContext(True);
      if E is ERaise then
        Exit('raised');
      raise;
    end;
  end;
  Con.ExitContext(False);
  Result := '';
end;

function DoConst(const N: string): string;
begin
  if N = 'PARSE_DECLTYPES' then Result := IntToStr(PARSE_DECLTYPES)
  else if N = 'PARSE_COLNAMES' then Result := IntToStr(PARSE_COLNAMES)
  else if N = 'LEGACY_TRANSACTION_CONTROL' then
    Result := IntToStr(LEGACY_TRANSACTION_CONTROL)
  else if N = 'paramstyle' then Result := paramstyle
  else if N = 'apilevel' then Result := apilevel
  else if N = 'SQLITE_OK' then Result := IntToStr(SQLITE_OK)
  else if N = 'SQLITE_DENY' then Result := IntToStr(SQLITE_DENY)
  else if N = 'SQLITE_IGNORE' then Result := IntToStr(SQLITE_IGNORE)
  else if N = 'SQLITE_READ' then Result := IntToStr(SQLITE_READ)
  else if N = 'SQLITE_SELECT' then Result := IntToStr(SQLITE_SELECT)
  else if N = 'SQLITE_INSERT' then Result := IntToStr(SQLITE_INSERT)
  else if N = 'SQLITE_LIMIT_LENGTH' then
    Result := IntToStr(SQLITE_LIMIT_LENGTH)
  else if N = 'SQLITE_LIMIT_VARIABLE_NUMBER' then
    Result := IntToStr(SQLITE_LIMIT_VARIABLE_NUMBER)
  else if N = 'SQLITE_CONSTRAINT_UNIQUE' then
    Result := IntToStr(SQLITE_CONSTRAINT_UNIQUE)
  else if N = 'SQLITE_IOERR_READ' then Result := IntToStr(SQLITE_IOERR_READ)
  else if N = 'SQLITE_DBCONFIG_ENABLE_FKEY' then
    Result := IntToStr(SQLITE_DBCONFIG_ENABLE_FKEY)
  else if N = 'SQLITE_DBCONFIG_DEFENSIVE' then
    Result := IntToStr(SQLITE_DBCONFIG_DEFENSIVE)
  else
    raise Exception.Create('const: ' + N);
end;

function SliceArg(const S: string; out Has: Boolean): Int64;
begin
  Has := S <> '';
  if Has then
    Result := StrToInt64(S)
  else
    Result := 0;
end;

function DoBlobSlice(const A: TStringArray): string;
var
  HasStart, HasStop: Boolean;
  Start, Stop, Step: Int64;
begin
  Start := SliceArg(KitArg(A, 0), HasStart);
  Stop := SliceArg(KitArg(A, 1), HasStop);
  Step := StrToInt64(KitArg(A, 2, '1'));
  Result := SqlRepr(SqlBytes(Blob.GetSlice(HasStart, Start, HasStop, Stop,
    Step)));
end;

function DoBlobSetSlice(const A: TStringArray): string;
var
  HasStart, HasStop: Boolean;
  Start, Stop: Int64;
begin
  Start := SliceArg(A[0], HasStart);
  Stop := SliceArg(A[1], HasStop);
  Blob.SetSlice(HasStart, Start, HasStop, Stop, StrToInt64(A[2]),
    Lit(A[3]).S);
  Result := '';
end;

function DoOther(const Sql: string): string;
var
  T: TOther;
begin
  T := TOther.Create(True);
  try
    T.Sql := Sql;
    T.Start;
    T.WaitFor;
    Result := T.Res;
  finally
    T.Free;
  end;
end;

function DoRowFactory(const K: string): TSqlRowFactory;
begin
  if K = 'row' then Result := @Calls.RRow
  else if K = 'dict' then Result := @Calls.RDict
  else if K = 'first' then Result := @Calls.RFirst
  else Result := nil;
end;

function DoSerialize(const A: TStringArray): string;
begin
  if Length(A) > 0 then
    Data := Con.Serialize(A[0])
  else
    Data := Con.Serialize;
  Result := Format('%d bytes, header %s', [Length(Data),
    SqlRepr(SqlBytes(Copy(Data, 1, 16)))]);
end;

procedure DoBackupClosed;
var
  Target: TSqliteConnection;
begin
  Target := SqliteConnect(':memory:');
  try
    Target.Close;
    Con.Backup(Target);
  finally
    Target.Free;
  end;
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  V: TSqlValue;
  N: Integer;
  B: TSqliteBlob;
begin
  Result := '';
  if Verb = '' then
    Drop
  else if Verb = 'connect' then
    Result := DoConnect(A)
  else if Verb = 'close' then
    Con.Close
  else if Verb = 'loadable' then
    Con.EnableLoadExtension(A[0] = '1')
  else if Verb = 'extension' then
    Result := DoExtension(A[0])
  else if Verb = 'statement' then
  begin
    Con.NewStatement(ServerKit.KitArg(A, 0)).Release;
    Result := 'Statement';
  end
  else if Verb = 'maker' then
    Result := DoMaker(A)
  else if Verb = 'commit' then
    Con.Commit
  else if Verb = 'rollback' then
    Con.Rollback
  else if Verb = 'cursor' then
    Cur := NewCursor
  else if Verb = 'curclose' then
    Cur.Close
  else if Verb = 'state' then
    Result := DoState
  else if Verb = 'intrans' then
    Result := KitBool(Con.InTransaction)
  else if Verb = 'desc' then
  begin
    if Cur.HasDescription then
      Result := StrList(Cur.Description)
    else
      Result := 'None';
  end
  else if Verb = 'descfull' then
    Result := DoDescFull
  else if Verb = 'iso' then
  begin
    if Length(A) > 0 then
      Con.SetIsolationLevel(Lit(A[0]))
    else if Con.HasIsolationLevel then
      Result := Con.IsolationLevel
    else
      Result := 'None';
  end
  else if Verb = 'ac' then
  begin
    if Length(A) > 0 then
      Con.Autocommit := Lit(A[0])
    else
      Result := Rep(Con.Autocommit);
  end
  else if Verb = 'arraysize' then
    Cur.ArraySize := StrToInt(A[0])
  else if Verb = 'exec' then
  begin
    if OptLit(A, 1, V) then
      Cur.Execute(A[0], V)
    else
      Cur.Execute(A[0]);
  end
  else if Verb = 'cexec' then
  begin
    if OptLit(A, 1, V) then
      Cur := Con.Execute(A[0], V)
    else
      Cur := Con.Execute(A[0]);
  end
  else if Verb = 'many' then
    Cur.ExecuteMany(A[0], Lit(A[1]))
  else if Verb = 'cmany' then
    Cur := Con.ExecuteMany(A[0], Lit(A[1]))
  else if Verb = 'script' then
    Cur.ExecuteScript(KitArg(A, 0))
  else if Verb = 'cscript' then
    Cur := Con.ExecuteScript(A[0])
  else if Verb = 'one' then
  begin
    if not Cur.FetchOne(RowV) then
      RowV := SqlNone;
    Result := Rep(RowV);
  end
  else if Verb = 'many_' then
  begin
    if Length(A) > 0 then
      Result := Rep(Cur.FetchMany(StrToInt(A[0])))
    else
      Result := Rep(Cur.FetchMany);
  end
  else if Verb = 'all' then
    Result := FetchAllOf(Cur)
  else if Verb = 'next' then
  begin
    if Cur.Next(RowV) then
      Result := Rep(RowV)
    else
      Result := 'StopIteration';
  end
  else if Verb = 'q' then
  begin
    if OptLit(A, 1, V) then
      Result := FetchAllOf(Cur.Execute(A[0], V))
    else
      Result := FetchAllOf(Cur.Execute(KitArg(A, 0)));
  end
  else if Verb = 'complete' then
    Result := KitBool(CompleteStatement(KitArg(A, 0)))
  else if Verb = 'other' then
    Result := DoOther(A[0])
  else if Verb = 'rowfactory' then
  begin
    Con.RowFactory := DoRowFactory(A[0]);
    Cur := NewCursor;
  end
  else if Verb = 'currowfactory' then
    Cur.RowFactory := DoRowFactory(A[0])
  else if Verb = 'textfactory' then
  begin
    if A[0] = 'str' then
      Con.TextFactoryKind := tfStr
    else if A[0] = 'bytes' then
      Con.TextFactoryKind := tfBytes
    else if A[0] = 'bytearray' then
      Con.TextFactoryKind := tfByteArray
    else
    begin
      Con.TextFactoryKind := tfCallable;
      Con.TextFactory := @Calls.TUpper;
    end;
  end
  else if Verb = 'keys' then
    Result := StrList(TSqliteRow(RowV.Obj).Keys)
  else if Verb = 'item' then
    Result := DoItem(A[0])
  else if Verb = 'rowlen' then
    Result := IntToStr(TSqliteRow(RowV.Obj).Len)
  else if Verb = 'rowtuple' then
    Result := Rep(TSqliteRow(RowV.Obj).Data)
  else if Verb = 'roweq' then
    Result := DoRowEq(A[0])
  else if Verb = 'func' then
    Result := DoFunc(A)
  else if Verb = 'agg' then
    Con.CreateAggregate(A[0], StrToInt(A[1]), AggClass(A[2]))
  else if Verb = 'window' then
    Con.CreateWindowFunction(A[0], StrToInt(A[1]), AggClass(A[2]))
  else if Verb = 'coll' then
    Result := DoColl(A)
  else if Verb = 'tb' then
    EnableCallbackTracebacks(A[0] = '1')
  else if Verb = 'auth' then
    Result := DoAuth(A[0])
  else if Verb = 'progress' then
    Result := DoProgress(A[0], StrToInt(A[1]))
  else if Verb = 'trace' then
    Result := DoTrace(A[0])
  else if Verb = 'log' then
  begin
    { the lines as Python joins them, with LF on Windows too }
    Log.LineBreak := #10;
    Result := Log.Text;
    if Result <> '' then
      SetLength(Result, Length(Result) - 1);
    Log.Clear;
  end
  else if Verb = 'logcount' then
  begin
    Result := KitBool(Log.Count > 0);
    Log.Clear;
  end
  else if Verb = 'interrupt' then
    Con.Interrupt
  else if Verb = 'adapter' then
    Result := DoAdapter(A[0], A[1])
  else if Verb = 'converter' then
    Result := DoConverter(A[0], A[1])
  else if Verb = 'adapt' then
  begin
    if OptLit(A, 1, V) then
      Result := Res(Adapt(Lit(A[0]), V))
    else
      Result := Res(Adapt(Lit(A[0])));
  end
  else if Verb = 'converters' then
    Result := SortedConverters
  else if Verb = 'blob' then
  begin
    B := Con.BlobOpen(A[0], A[1], StrToInt64(A[2]), KitArg(A, 3) = '1');
    Blob.Free;
    Blob := B;
  end
  else if Verb = 'bread' then
  begin
    if Length(A) > 0 then
      Result := SqlRepr(SqlBytes(Blob.Read(StrToInt(A[0]))))
    else
      Result := SqlRepr(SqlBytes(Blob.Read));
  end
  else if Verb = 'bwrite' then
    Blob.Write(Lit(A[0]).S)
  else if Verb = 'bseek' then
    Blob.Seek(StrToInt(A[0]), StrToInt(KitArg(A, 1, '0')))
  else if Verb = 'btell' then
    Result := IntToStr(Blob.Tell)
  else if Verb = 'blen' then
    Result := IntToStr(Blob.Len)
  else if Verb = 'bget' then
    Result := IntToStr(Blob.GetItem(StrToInt64(A[0])))
  else if Verb = 'bslice' then
    Result := DoBlobSlice(A)
  else if Verb = 'bset' then
    Blob.SetItem(StrToInt64(A[0]), Lit(A[1]))
  else if Verb = 'bsetslice' then
    Result := DoBlobSetSlice(A)
  else if Verb = 'bclose' then
    Blob.Close
  else if Verb = 'bwith' then
  begin
    Blob.Enter;
    Blob.Read(1);
    Blob.ExitContext;
  end
  else if Verb = 'dump' then
    Result := Joined(Con.IterDump)
  else if Verb = 'backup' then
    Result := DoBackup(A)
  else if Verb = 'backupself' then
    Con.Backup(Con)
  else if Verb = 'backupclosed' then
  begin
    B := nil;
    DoBackupClosed;
  end
  else if Verb = 'serialize' then
    Result := DoSerialize(A)
  else if Verb = 'deserialize' then
  begin
    if KitArg(A, 0) = 'bad' then
    begin
      V := Lit('b''not a database'' * 10');
      Con.Deserialize(V.S);
    end
    else
      Con.Deserialize(Data);
  end
  else if Verb = 'limit' then
  begin
    if Length(A) > 1 then
      N := Con.SetLimit(StrToInt(A[0]), StrToInt(A[1]))
    else
      N := Con.GetLimit(StrToInt(A[0]));
    Result := IntToStr(N);
  end
  else if Verb = 'config' then
  begin
    if Length(A) > 1 then
      Con.SetConfig(StrToInt(A[0]), A[1] = '1')
    else
      Result := KitBool(Con.GetConfig(StrToInt(A[0])));
  end
  else if Verb = 'with' then
    Result := DoWith(A)
  else if Verb = 'const' then
    Result := DoConst(A[0])
  else if Verb = 'dateticks' then
  begin
    if (DateFromTicks(0).Kind = sqDate) and
      (TimestampFromTicks(0).Kind = sqDateTime) then
      TimeFromTicks(0);
    Result := '[''date'', ''datetime'', ''time'']';
  end
  else
    raise Exception.Create('unknown verb ' + Verb);
  Result := Tidy(Result);
end;

type
  { an aggregate made by a method of an object, which gives it a factor }
  TScaledSum = class(TSqlAggregate)
  public
    Factor, Total: Int64;
    procedure Step(const Args: TSqlValue); override;
    procedure Inverse(const Args: TSqlValue); override;
    function Value: TSqlValue; override;
    function Finalize: TSqlValue; override;
  end;

  TScaledSums = class
  public
    Factor: Int64;
    function New: TSqlAggregate;
  end;

  { an object with a name of its own for its type }
  TNamed = class(TSqlConformable)
  public
    function Conform(out Adapted: TSqlValue): Boolean; override;
    function TypeName: string; override;
  end;

procedure TScaledSum.Step(const Args: TSqlValue);
begin
  Inc(Total, Args.Items[0].I * Factor);
end;

procedure TScaledSum.Inverse(const Args: TSqlValue);
begin
  Dec(Total, Args.Items[0].I * Factor);
end;

function TScaledSum.Value: TSqlValue;
begin
  Result := SqlInt(Total);
end;

function TScaledSum.Finalize: TSqlValue;
begin
  Result := SqlInt(Total);
end;

function TScaledSums.New: TSqlAggregate;
var
  A: TScaledSum;
begin
  A := TScaledSum.Create;
  A.Factor := Factor;
  Result := A;
end;

function TNamed.Conform(out Adapted: TSqlValue): Boolean;
begin
  Adapted := SqlNone;
  Result := False;
end;

function TNamed.TypeName: string;
begin
  Result := 'Named';
end;

{ aggregates made by a method and names of types, which Python code needs
  that gets at this unit through PyLibSqlite3; not in the goldens }
procedure TestFactories;
var
  C: TSqliteConnection;
  Sums: TScaledSums;
  Named: TNamed;
begin
  Sums := TScaledSums.Create;
  Named := TNamed.Create;
  C := Sqlite3.SqliteConnect(':memory:');
  try
    Sums.Factor := 10;
    C.CreateAggregate('scaled', 1, @Sums.New);
    C.CreateWindowFunction('moving', 1, @Sums.New);
    C.ExecuteScript('create table t (x); insert into t values (1), (2), ' +
      '(3);');
    CheckStr('[(60,)]', SqlRepr(C.Execute('select scaled(x) from t')
      .FetchAll), 'aggregate of a factory');
    CheckStr('[(10,), (30,), (50,)]', SqlRepr(C.Execute('select moving(x)' +
      ' over (order by x rows 1 preceding) from t').FetchAll),
      'window function of a factory');
    CheckStr('Named', SqlTypeName(SqlObject(Named)), 'TypeName');
  finally
    C.Free;
    Named.Free;
    Sums.Free;
  end;
end;

var
  I: Integer;

begin
  Calls := TCalls.Create;
  MyCursors := TList.Create;
  Objects := TList.Create;
  Log := TStringList.Create;
  BackupSteps := TStringList.Create;
  TmpDir := IncludeTrailingPathDelimiter(GetTempDir(False)) +
    'test_sqlite3_' + IntToStr(GetProcessID);
  ForceDirectories(TmpDir);
  SqliteUnraisableHook := @Unraisable;
  DefaultWarnings.SimpleFilter(waAlways);
  DefaultWarnings.OnShowWarning := @Calls.ShowWarning;
  try
    KitRun(STEPS, @Step, @ErrorText);
    TestFactories;
  finally
    Drop;
    DeleteFile(IncludeTrailingPathDelimiter(TmpDir) + 't1.db');
    DeleteFile(IncludeTrailingPathDelimiter(TmpDir) + 'conv.db');
    RemoveDir(TmpDir);
    for I := 0 to Objects.Count - 1 do
      TObject(Objects[I]).Free;
    Objects.Free;
    MyCursors.Free;
    Log.Free;
    BackupSteps.Free;
    Calls.Free;
  end;
  Halt(TestFinish);
end.
