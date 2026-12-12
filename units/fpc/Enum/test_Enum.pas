program test_Enum;

{ Console test runner for Enum. Expected values from real
  CPython 3.12 enum probed 2026-12-12. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, Enum;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Color, Auto, Perm, P2, S, IE, Mixed, Fl: TEnumType;
  M: TEnumMember;
  Names: TStringArray;
  I: Integer;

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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
