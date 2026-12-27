program test_Enum;

{ Console test runner for Enum. Expected values from real
  CPython 3.12 enum probed 2026-12-12, plus 1500
  recorded functional-API cases in enum_goldens.inc
  and 1500 more in enum_steps.inc for the data types, boundaries,
  operators and checks (src/enum_goldens.py). Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, BigNum, StringX, Enum;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Color, Auto, Perm, P2, S, IE, Mixed, Fl: TEnumType;
  M: TEnumMember;
  Names: TStringArray;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function NamesJoined(T: TEnumType): string;
var
  Ms: TEnumMemberArray;
  J: Integer;
begin
  Ms := T.Members;
  Result := '';
  for J := 0 to High(Ms) do
  begin
    if J > 0 then
      Result := Result + ',';
    Result := Result + Ms[J].Name + '=' +
      JsonDump(Ms[J].Value, -1, True);
  end;
end;

{$I enum_goldens.inc}
{$I enum_steps.inc}

function EnSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function EnPyName(M: TEnumMember): string;
begin
  if (M = nil) or not M.HasName then
    Result := 'None'
  else
    Result := M.Name;
end;

function EnShow(M: TEnumMember): string;
begin
  Result := EnPyName(M) + '|' + M.ToStr + '|' + M.ToRepr;
end;

function EnParts(T: TEnumType; M: TEnumMember): string;
var
  Ps: TEnumMemberArray;
  J: Integer;
begin
  Ps := T.FlagParts(M);
  Result := '';
  for J := 0 to High(Ps) do
  begin
    if J > 0 then
      Result := Result + ',';
    Result := Result + EnPyName(Ps[J]);
  end;
end;

function EnBool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function EnPyExc(E: Exception): string;
begin
  if E is EEnumValueError then
    Result := 'ValueError'
  else if E is EEnumKeyError then
    Result := 'KeyError'
  else if E is EEnumTypeError then
    Result := 'TypeError'
  else if E is EEnumOverflowError then
    Result := 'OverflowError'
  else if E is EFormatterValueError then
    Result := 'ValueError'
  else if E.ClassType = EEnumError then
    Result := 'AttributeError'
  else
    Result := E.ClassName;
  Result := Result + ': ' + E.Message;
end;

function EnRunOp(T: TEnumType; const Op: string): string;
var
  F, Ns: TStringArray;
  Ms: TEnumMemberArray;
  A, B, C: TEnumMember;
  J: Integer;
begin
  F := EnSplit(Op, #1);
  if F[0] = 'N' then
    Result := EnShow(T.ByName(F[1]))
  else if F[0] = 'Vs' then
    Result := EnShow(T.ByValue(JsonString(F[1])))
  else if F[0] = 'Vi' then
    Result := EnShow(T.ByValue(JsonInt(StrToInt64(F[1]))))
  else if F[0] = 'L' then
  begin
    Ms := T.Members;
    Result := '';
    for J := 0 to High(Ms) do
    begin
      if J > 0 then
        Result := Result + ',';
      Result := Result + EnPyName(Ms[J]);
    end;
    Result := Result + ';';
    Ns := T.MemberNames;
    for J := 0 to High(Ns) do
    begin
      if J > 0 then
        Result := Result + ',';
      Result := Result + Ns[J];
    end;
  end
  else if F[0] = 'O' then
  begin
    A := T.ByName(F[1]);
    B := T.ByName(F[2]);
    C := T.Combine(A, B);
    Result := EnShow(C) + ';' + EnParts(T, C) + ';' +
      EnBool(T.FlagContains(C, A)) + ';' +
      EnBool(T.FlagContains(A, C));
  end
  else if F[0] = 'P' then
  begin
    C := T.ByValue(JsonInt(StrToInt64(F[1])));
    Result := EnShow(C) + ';' + EnParts(T, C);
  end
  else
    Result := 'BAD OP ' + F[0];
end;

procedure TestGoldens;
const
  KindNames: array[TEnumKind] of string =
    ('Enum', 'IntEnum', 'StrEnum', 'Flag', 'IntFlag');
var
  N, J: Integer;
  K, KK: TEnumKind;
  T: TEnumType;
  Defs, D, Ops, Expected: TStringArray;
  Got: string;
  DefFailed: Boolean;
begin
  for N := 0 to EnGoldenCount - 1 do
  begin
    K := enkPlain;
    for KK := Low(TEnumKind) to High(TEnumKind) do
      if KindNames[KK] = EnGoldenKinds[N] then
        K := KK;
    Expected := EnSplit(EnGoldenExpected[N], #2);
    Ops := EnSplit(EnGoldenOps[N], #2);
    T := TEnumType.Create('E', K);
    try
      DefFailed := False;
      Defs := EnSplit(EnGoldenDefs[N], #2);
      try
        for J := 0 to High(Defs) do
        begin
          D := EnSplit(Defs[J] + #1, #1);
          if D[1] = 'auto' then
            T.DefineAuto(D[0])
          else if D[1] = 'i' then
            T.Define(D[0], JsonInt(StrToInt64(D[2])))
          else
            T.Define(D[0], JsonString(D[2]));
        end;
      except
        on E: Exception do
        begin
          DefFailed := True;
          CheckStr(Expected[0], 'DEF ' + EnPyExc(E),
            Format('golden %d def', [N]));
        end;
      end;
      if DefFailed then
        Continue;
      if (Length(Expected) > 0) and (Copy(Expected[0], 1, 4) = 'DEF ') then
      begin
        CheckStr(Expected[0], '(defined)', Format('golden %d def', [N]));
        Continue;
      end;
      Check(Length(Ops) = Length(Expected),
        Format('golden %d op count', [N]));
      for J := 0 to High(Ops) do
      begin
        try
          Got := EnRunOp(T, Ops[J]);
        except
          on E: Exception do
            Got := EnPyExc(E);
        end;
        if J <= High(Expected) then
          CheckStr(Expected[J], Got,
            Format('golden %d op %d %s', [N, J, Ops[J]]));
      end;
    finally
      T.Free;
    end;
  end;
end;

{ ---- the second set of goldens ---- }

{ a member by its name, or by its value }
function StepMember(T: TEnumType; const V: TJsonValue): TEnumMember;
begin
  if V.Kind = jkString then
    Result := T.ByName(V.StringValue)
  else
    Result := T.ByValue(V);
end;

function StepNumbers(T: TEnumType; const Op: string;
  const Args: TJsonValue): string;
var
  A, B: TEnumMember;
begin
  A := StepMember(T, Args.Items[1]);
  if Length(Op) = 2 then
    case Op[1] of
      '|': B := A.BitOr(Args.Items[2]);
      '&': B := A.BitAnd(Args.Items[2]);
    else
      B := A.BitXor(Args.Items[2]);
    end
  else
  begin
    B := StepMember(T, Args.Items[2]);
    case Op[1] of
      '|': B := A.BitOr(B);
      '&': B := A.BitAnd(B);
    else
      B := A.BitXor(B);
    end;
  end;
  Result := EnShow(B);
end;

function RunStep(T: TEnumType; const Step: TJsonValue): string;
var
  Op, S: string;
  Names: TStringArray;
  Ms: TEnumMemberArray;
  M: TEnumMember;
  Checks: array of TEnumCheck;
  Plain: TJsonValue;
  I: Integer;
begin
  Op := Step.Items[0].StringValue;
  Result := 'fine';
  case Op of
    'list':
      begin
        Result := '';
        Names := T.MemberNames;
        for I := 0 to High(Names) do
        begin
          if I > 0 then
            Result := Result + ';';
          Result := Result + EnShow(T.ByName(Names[I]));
        end;
        Result := Result + '/';
        Ms := T.Members;
        for I := 0 to High(Ms) do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + Ms[I].Name;
        end;
        Result := Result + '/' + IntToStr(T.Count);
      end;
    'V':
      begin
        M := T.ByValueOrPlain(Step.Items[1], Plain);
        if M = nil then
          Result := 'plain ' + StringX.PythonReprOf(Plain)
        else
          Result := EnShow(M);
      end;
    'in': Result := EnBool(T.ContainsValue(Step.Items[1]));
    '~': Result := EnShow(StepMember(T, Step.Items[1]).Invert);
    '~~': Result := EnShow(StepMember(T, Step.Items[1]).Invert.Invert);
    'len':
      Result := IntToStr(StepMember(T, Step.Items[1]).BitCount);
    'bool': Result := EnBool(StepMember(T, Step.Items[1]).Truth);
    'it': Result := EnParts(T, StepMember(T, Step.Items[1]));
    'on':
      begin
        M := StepMember(T, Step.Items[1]);
        Result := EnBool(StepMember(T, Step.Items[2]).Contains(M));
      end;
    'fmt':
      Result := StepMember(T, Step.Items[1]).ToFormat(
        Step.Items[2].StringValue);
    'global': T.GlobalEnum(Step.Items[1].StringValue,
        Step.Items[2].BoolValue);
    'order': T.CheckOrder(Step.Items[1].StringValue);
    'unique', 'verify':
      begin
        if Op = 'unique' then
          T.CheckUnique
        else
        begin
          Checks := nil;
          SetLength(Checks, Length(Step.Items[1].Items));
          for I := 0 to High(Checks) do
          begin
            S := Step.Items[1].Items[I].StringValue;
            Checks[I] := ecUnique;
            if S = 'CONTINUOUS' then
              Checks[I] := ecContinuous
            else if S = 'NAMED_FLAGS' then
              Checks[I] := ecNamedFlags;
          end;
          T.Verify(Checks);
        end;
        Result := '<enum ''E''>';
        if T.IsFlagKind then
          Result := '<flag ''E''>';
      end;
  else
    Result := StepNumbers(T, Op, Step);
  end;
end;

function StepType(const C: TJsonValue): TEnumType;
var
  B: TFlagBoundary;
  D: TEnumDataType;
  K, S: string;
begin
  K := C.Items[0].StringValue;
  D := edObject;
  S := C.Items[1].StringValue;
  if S = 'int' then
    D := edInt
  else if S = 'str' then
    D := edStr
  else if S = 'float' then
    D := edFloat;
  B := fbStrict;
  if K = 'IntFlag' then
    B := fbKeep;
  case C.Items[2].StringValue of
    'STRICT': B := fbStrict;
    'CONFORM': B := fbConform;
    'EJECT': B := fbEject;
    'KEEP': B := fbKeep;
  end;
  if K = 'IntFlag' then
    Result := TEnumType.Create('E', enkIntFlag, B)
  else if K = 'IntEnum' then
    Result := TEnumType.Create('E', enkInt)
  else if K = 'StrEnum' then
    Result := TEnumType.Create('E', enkStr)
  else
    Result := TEnumType.CreateMixed('E', D, K = 'Flag', B);
end;

procedure TestSteps;
var
  N, I: Integer;
  C, Defs: TJsonValue;
  T: TEnumType;
  Got, Error: string;
begin
  for N := 0 to High(EnSteps) do
  begin
    C := Json.JsonParse(EnSteps[N]);
    T := StepType(C);
    try
      Defs := C.Items[3];
      Error := '';
      try
        if Defs.Kind = jkString then
          T.DefineNames(Defs.StringValue, C.Items[4].IntValue)
        else
          for I := 0 to High(Defs.Items) do
            if Length(Defs.Items[I].Items) = 1 then
              T.DefineAuto(Defs.Items[I].Items[0].StringValue)
            else
              T.Define(Defs.Items[I].Items[0].StringValue,
                Defs.Items[I].Items[1]);
      except
        on E: Exception do
          Error := EnPyExc(E);
      end;
      if (Length(C.Items[5].Items) = 0) or (Error <> '') then
      begin
        CheckStr(C.Items[6].Items[0].StringValue, Error,
          Format('step case %d definition', [N]));
        Continue;
      end;
      for I := 0 to High(C.Items[5].Items) do
      begin
        try
          Got := RunStep(T, C.Items[5].Items[I]);
        except
          on E: EEnumPlainValue do
            Got := 'plain ' + StringX.PythonReprOf(E.Value);
          on E: Exception do
            Got := EnPyExc(E);
        end;
        CheckStr(C.Items[6].Items[I].StringValue, Got,
          Format('step case %d: %s', [N,
          Json.JsonDump(C.Items[5].Items[I])]));
      end;
    finally
      T.Free;
    end;
  end;
end;

{ ---- _missing_ and _generate_next_value_ of one's own ---- }

type
  TOwnEnum = class(TEnumType)
    Other: TEnumMember;
    function GenerateNextValue(const MemberName: string;
      const Start: TJsonValue; Defined: Integer;
      const LastValues: TEnumValueArray): TJsonValue; override;
    function Missing(const V: TJsonValue): TEnumMember; override;
  end;

function TOwnEnum.GenerateNextValue(const MemberName: string;
  const Start: TJsonValue; Defined: Integer;
  const LastValues: TEnumValueArray): TJsonValue;
begin
  Result := Json.JsonString(MemberName + IntToStr(Start.IntValue) +
    IntToStr(Defined) + IntToStr(Length(LastValues)));
end;

function TOwnEnum.Missing(const V: TJsonValue): TEnumMember;
begin
  Result := nil;
  if V.Kind <> jkString then
    Exit;
  if V.StringValue = 'first' then
    Result := ByName('A')
  else if V.StringValue = 'other' then
    Result := Other
  else if V.StringValue = 'error' then
    raise EEnumKeyError.Create('''z''');
end;

procedure TestOwn;
var
  T: TOwnEnum;
  I: TEnumType;

  function Try_(const V: string): string;
  begin
    try
      Result := T.ByValue(Json.JsonString(V)).ToRepr;
    except
      on E: Exception do
        Result := EnPyExc(E);
    end;
  end;

begin
  I := TEnumType.Create('I', enkInt);
  T := TOwnEnum.Create('Z');
  try
    I.DefineNames(['A', 'B']);
    T.Other := I.ByName('A');
    T.DefineAuto('A');
    T.DefineAuto('B');
    CheckStr('A="A100",B="B111"', NamesJoined(T), 'own auto values');
    CheckStr('<Z.A: ''A100''>', Try_('first'), '_missing_: a member');
    CheckStr('TypeError: error in Z._missing_: returned <I.A: 1> instead ' +
      'of None or a valid member', Try_('other'),
      '_missing_: a member of another enum');
    CheckStr('KeyError: ''z''', Try_('error'), '_missing_: an error');
    CheckStr('ValueError: ''q'' is not a valid Z', Try_('q'),
      '_missing_: None');
    Check(T.ContainsValue(Json.JsonString('first')), 'in with _missing_');
    Check(not T.ContainsValue(Json.JsonString('q')), 'not in');
    Check(T.ByName('B').SortOrder = 1, 'sort order');
    CheckStr('[2, 8]', StringX.PythonReprOf(Json.JsonArray(
      Enum.ShowFlagValues(Json.JsonInt(10)))), 'show_flag_values');
    CheckStr('0b1 011', Enum.EnumBin(BigNum.BigFromInt64(-5)), 'bin');
    CheckStr('0b0 0000101', Enum.EnumBin(BigNum.BigFromInt64(5), 7),
      'bin with a width');
  finally
    T.Free;
    I.Free;
  end;
end;

{ members of different types with one operator }
procedure TestTwoTypes;
var
  F, G, H, N, P: TEnumType;

  function Pair(A, B: TEnumMember; Op: Char): string;
  begin
    try
      case Op of
        '|': Result := A.BitOr(B).ToRepr;
        'i': Result := EnBool(B.Contains(A));
      else
        Result := A.BitXor(B).ToRepr;
      end;
    except
      on E: Exception do
        Result := EnPyExc(E);
    end;
  end;

begin
  F := TEnumType.CreateMixed('F', edInt, True);
  G := TEnumType.Create('G', enkFlag);
  H := TEnumType.Create('H', enkIntFlag);
  N := TEnumType.Create('N', enkInt);
  P := TEnumType.Create('P');
  try
    F.DefineNames('A B C');
    G.DefineNames('A B C');
    H.DefineNames('A B C');
    N.DefineNames('A B C');
    P.DefineNames('A B C');
    CheckStr('TypeError: unsupported operand type(s) for |: ''G'' and ''F''',
      Pair(G.ByName('A'), F.ByName('A'), '|'), 'Flag | int Flag');
    CheckStr('TypeError: unsupported operand type(s) for |: ''F'' and ''G''',
      Pair(F.ByName('A'), G.ByName('A'), '|'), 'int Flag | Flag');
    CheckStr('TypeError: unsupported operand type(s) for ''in'': ''F'' and ' +
      '''G''', Pair(F.ByName('A'), G.ByName('A'), 'i'), 'in of two types');
    CheckStr('<H.A|B: 3>', Pair(H.ByName('A'), F.ByName('B'), '|'),
      'IntFlag | int Flag');
    CheckStr('<F.B|C: 6>', Pair(F.ByName('B'), H.ByName('C'), '|'),
      'int Flag | IntFlag');
    CheckStr('<H.A|B: 3>', Pair(H.ByName('A'), N.ByName('B'), '^'),
      'IntFlag ^ IntEnum');
    CheckStr('TypeError: unsupported operand type(s) for ^: ''H'' and ''P''',
      Pair(H.ByName('A'), P.ByName('B'), '^'), 'IntFlag ^ Enum');
  finally
    F.Free;
    G.Free;
    H.Free;
    N.Free;
    P.Free;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  { plain Enum with alias }
  Color := TEnumType.Create('Color', enkPlain);
  Color.Define('RED', JsonInt(1));
  Color.Define('GREEN', JsonInt(2));
  Color.Define('BLUE', JsonInt(3));
  Color.Define('CRIMSON', JsonInt(1));
  CheckStr('RED=1,GREEN=2,BLUE=3', NamesJoined(Color),
    'members golden');
  Names := Color.MemberNames;
  CheckStr('RED,GREEN,BLUE,CRIMSON',
    Names[0] + ',' + Names[1] + ',' + Names[2] + ',' + Names[3],
    'member names golden');
  Check(Color.ByName('CRIMSON') = Color.ByName('RED'),
    'alias identity golden');
  CheckStr('RED', Color.ByName('CRIMSON').Name, 'alias name golden');
  CheckStr('Color.RED', Color.ByName('RED').ToStr, 'str member golden');
  CheckStr('<Color.RED: 1>', Color.ByName('RED').ToRepr,
    'repr member golden');
  CheckStr('GREEN', Color.ByValue(JsonInt(2)).Name, 'by value golden');
  Caught := False; EMsg := ''; EClass := '';
  try Color.ByValue(JsonInt(99));
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EEnumValueError', EClass, 'by value bad class golden');
  CheckStr('99 is not a valid Color', EMsg, 'by value bad msg golden');
  Caught := False; EMsg := '';
  try Color.ByName('PINK');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EEnumKeyError', EClass, 'by name bad class golden');
  CheckStr('''PINK''', EMsg, 'by name bad msg golden');
  { unique }
  Caught := False; EMsg := '';
  try Color.CheckUnique;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'unique raises golden');
  CheckStr('duplicate values found in <enum ''Color''>: CRIMSON -> RED',
    EMsg, 'unique msg golden');
  Color.Free;

  { auto plain }
  Auto := TEnumType.Create('Auto', enkPlain);
  Auto.DefineAuto('A');
  Auto.DefineAuto('B');
  CheckStr('A=1,B=2', NamesJoined(Auto), 'auto enum golden');
  Auto.Free;
  Auto := TEnumType.Create('Auto', enkPlain);
  Auto.Define('A', JsonInt(5));
  Auto.DefineAuto('B');
  Auto.DefineAuto('C');
  CheckStr('A=5,B=6,C=7', NamesJoined(Auto), 'auto after explicit golden');
  Auto.Free;
  Auto := TEnumType.Create('Auto', enkPlain);
  Auto.DefineAuto('A');
  Auto.Define('B', JsonInt(99));
  Auto.DefineAuto('C');
  CheckStr('A=1,B=99,C=100', NamesJoined(Auto), 'auto mixed golden');
  Auto.Free;

  { IntFlag }
  Perm := TEnumType.Create('Perm', enkIntFlag);
  Perm.Define('R', JsonInt(4));
  Perm.Define('W', JsonInt(2));
  Perm.Define('X', JsonInt(1));
  CheckStr('R=4,W=2,X=1', NamesJoined(Perm), 'intflag members golden');
  M := Perm.Combine(Perm.ByName('R'), Perm.ByName('W'));
  CheckStr('R|W', M.Name, 'intflag combo name golden');
  Check(M.IntValue = 6, 'intflag combo value golden');
  CheckStr('6', M.ToStr, 'intflag combo str golden');
  CheckStr('<Perm.R|W: 6>', M.ToRepr, 'intflag combo repr golden');
  Check(Perm.FlagContains(M, Perm.ByName('R')), 'flag contains golden');
  Check(not Perm.FlagContains(M, Perm.ByName('X')),
    'flag not contains golden');
  M := Perm.ByValue(JsonInt(8));
  Check(not M.HasName, 'intflag unknown nameless golden');
  CheckStr('<Perm: 8>', M.ToRepr, 'intflag unknown repr golden');
  CheckStr('8', M.ToStr, 'intflag unknown str golden');
  M := Perm.ByValue(JsonInt(0));
  CheckStr('<Perm: 0>', M.ToRepr, 'intflag zero repr golden');
  { defined composite }
  Perm.Define('RW', JsonInt(6));
  Check(Perm.ByValue(JsonInt(6)).Name = 'RW',
    'intflag defined composite golden');
  Perm.Free;

  { plain Flag rejects unknown bits }
  P2 := TEnumType.Create('P2', enkFlag);
  P2.Define('A', JsonInt(1));
  P2.Define('B', JsonInt(2));
  CheckStr('P2.A|B',
    P2.Combine(P2.ByName('A'), P2.ByName('B')).ToStr,
    'flag combo str golden');
  CheckStr('A|B', P2.ByValue(JsonInt(3)).Name, 'flag by value combo golden');
  CheckStr('P2(0)', P2.ByValue(JsonInt(0)).ToStr, 'flag zero str golden');
  CheckStr('<P2: 0>', P2.ByValue(JsonInt(0)).ToRepr, 'flag zero repr golden');
  Caught := False; EMsg := '';
  try P2.ByValue(JsonInt(8));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'flag unknown raises golden');
  CheckStr('<flag ''P2''> invalid value 8' + #10 +
    '    given 0b0 1000' + #10 +
    '  allowed 0b0 0011', EMsg, 'flag unknown msg golden');
  P2.Free;

  { Flag auto powers }
  Fl := TEnumType.Create('Fl', enkFlag);
  Fl.DefineAuto('A');
  Fl.Define('B', JsonInt(8));
  Fl.DefineAuto('C');
  CheckStr('A=1,B=8,C=16', NamesJoined(Fl), 'flag auto mixed golden');
  Fl.Free;

  { IntEnum }
  IE := TEnumType.Create('IE', enkInt);
  IE.Define('A', JsonInt(5));
  IE.DefineAuto('B');
  Check(IE.ByName('B').IntValue = 6, 'intenum auto golden');
  CheckStr('5', IE.ByName('A').ToStr, 'intenum str golden');
  CheckStr('<IE.A: 5>', IE.ByName('A').ToRepr, 'intenum repr golden');
  IE.Free;

  { StrEnum }
  S := TEnumType.Create('S', enkStr);
  S.DefineAuto('X');
  S.Define('Y', JsonString('custom'));
  CheckStr('X="x",Y="custom"', NamesJoined(S), 'strenum members golden');
  CheckStr('x', S.ByName('X').ToStr, 'strenum str golden');
  CheckStr('x', S.ByName('X').StrValue, 'strenum value golden');
  S.Free;

  { mixed values }
  Mixed := TEnumType.Create('Mixed', enkPlain);
  Mixed.Define('A', JsonInt(1));
  Mixed.Define('B', JsonString('two'));
  Mixed.Define('C', JsonNumber(3.5));
  CheckStr('B', Mixed.ByValue(JsonString('two')).Name,
    'mixed by str golden');
  Caught := False; EMsg := '';
  try Mixed.ByValue(JsonString('beta'));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('''beta'' is not a valid Mixed', EMsg, 'mixed bad msg golden');
  Mixed.Free;

  TestGoldens;
  TestSteps;
  TestOwn;
  TestTwoTypes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
