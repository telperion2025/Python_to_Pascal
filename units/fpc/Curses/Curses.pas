unit Curses;

{ Curses - Pascal port of CPython 3.12 Lib/curses
  (terminfo subset): compiled-terminfo parsing and the
  tparm parameterized-string engine over injected bytes.

  Deviations:
  - No terminal backend: initscr/newendwin/window APIs
    and DB searching setupterm(name) are not ported.
    SetupTermFromBytes parses an injected compiled
    terminfo entry (the role of setupterm's DB read);
    SetupTermByName raises ECursesError.
  - tparm parameters are passed as TStringArray cells
    (numeric directives parse the string as an integer;
    %s uses it verbatim) instead of C varargs.
  - Capability lookup resolves terminfo codes (the
    short names like 'cup') to the standard long-name
    tables generated from term.h, using code tables
    extracted from terminfo(5); long names do not
    resolve for standard capabilities, matching
    ncurses tigetstr/tigetnum/tigetflag. Unknown
    codes yield the same empty results (None/-2/-1).
  - Cancelled string capabilities (offset -1) read as
    absent, matching curses.tigetstr's Python mapping.
  - Constant values follow the oracle linked ncurses
    build; see cursesconsts.inc. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ECursesError = class(Exception);

{$I cursesconsts.inc}
{$I cursescaps.inc}
{$I cursesaliases.inc}

type
  TTerminfo = class
  private
    FNames: string;
    FBools: array of Byte;
    FNums: array of Int64;
    FStrVals: TStringArray;
    FStrPresent: array of Boolean;
    FExtBoolNames: TStringArray;
    FExtBoolVals: array of Byte;
    FExtNumNames: TStringArray;
    FExtNumVals: array of Int64;
    FExtStrNames: TStringArray;
    FExtStrVals: TStringArray;
    FExtStrPresent: array of Boolean;
    function FindStd(const Cap: string;
      Section: Integer): Integer;
    function FindExt(const Cap: string;
      Section: Integer): Integer;
  public
    constructor Create;
    property Names: string read FNames;
    procedure Parse(const Data: TByteArray);
    function TigetStr(const Cap: string;
      out Value: string): Boolean;
    function TigetNum(const Cap: string): Int64;
    function TigetFlag(const Cap: string): Integer;
  end;

function SetupTermFromBytes(const Data: TByteArray): TTerminfo;
procedure SetupTermByName(const Name: string;
  Fd: Longint);
function TParm(const Fmt: string;
  const Params: TStringArray): string;

implementation

uses
  StringX;

function ReadU16LE(const Data: TByteArray;
  Off: Integer): Integer;
begin
  Result := Integer(Data[Off]) or
    (Integer(Data[Off + 1]) shl 8);
end;

function ReadI16LE(const Data: TByteArray;
  Off: Integer): Int64;
var
  V: Integer;
begin
  V := ReadU16LE(Data, Off);
  if V >= 32768 then
    V := V - 65536;
  Result := V;
end;

function ReadI32LE(const Data: TByteArray;
  Off: Integer): Int64;
var
  U: UInt32;
begin
  U := UInt32(Data[Off]) or
    (UInt32(Data[Off + 1]) shl 8) or
    (UInt32(Data[Off + 2]) shl 16) or
    (UInt32(Data[Off + 3]) shl 24);
  Result := Int64(Int32(U));
end;

function ExtractCString(const Data: TByteArray;
  Base, Off: Integer): string;
var
  I: Integer;
begin
  Result := '';
  I := Base + Off;
  while (I < System.Length(Data)) and (Data[I] <> 0) do
  begin
    Result := Result + Chr(Data[I]);
    Inc(I);
  end;
end;

constructor TTerminfo.Create;
begin
  inherited Create;
  FNames := '';
  FBools := nil;
  FNums := nil;
  FStrVals := nil;
  FStrPresent := nil;
  FExtBoolNames := nil;
  FExtBoolVals := nil;
  FExtNumNames := nil;
  FExtNumVals := nil;
  FExtStrNames := nil;
  FExtStrVals := nil;
  FExtStrPresent := nil;
end;

procedure TTerminfo.Parse(const Data: TByteArray);
var
  Magic, NameSize, BoolCount, NumCount, StrCount,
  StrTableSize, Pos2, I, Wide, NumSize, StrBase,
  ExtBoolCount, ExtNumCount, ExtStrCount, ExtOffCount,
  ExtTableSize, ExtBoolBase, ExtNumBase, ExtStrBase,
  ExtTableBase, NamesBase, Off: Integer;
  RawNames: string;
  P: Integer;
  function ReadName: string;
  var
    S: string;
  begin
    S := '';
    while (P < System.Length(Data)) and (Data[P] <> 0) do
    begin
      S := S + Chr(Data[P]);
      Inc(P);
    end;
    Inc(P);
    Result := S;
  end;
begin
  if System.Length(Data) < 12 then
    raise ECursesError.Create('invalid terminfo data');
  Magic := ReadU16LE(Data, 0);
  if (Magic <> 282) and (Magic <> 542) then
    raise ECursesError.Create(
      'invalid terminfo magic number');
  Wide := Ord(Magic = 542);
  NameSize := ReadU16LE(Data, 2);
  BoolCount := ReadU16LE(Data, 4);
  NumCount := ReadU16LE(Data, 6);
  StrCount := ReadU16LE(Data, 8);
  StrTableSize := ReadU16LE(Data, 10);
  if 12 + NameSize + BoolCount > System.Length(Data) then
    raise ECursesError.Create('truncated terminfo data');
  RawNames := '';
  for I := 0 to NameSize - 1 do
  begin
    if Data[12 + I] = 0 then
      Break;
    RawNames := RawNames + Chr(Data[12 + I]);
  end;
  FNames := RawNames;
  Pos2 := 12 + NameSize;
  SetLength(FBools, BoolCount);
  for I := 0 to BoolCount - 1 do
    FBools[I] := Data[Pos2 + I];
  Pos2 := Pos2 + BoolCount;
  if (Pos2 mod 2) <> 0 then
    Inc(Pos2);
  if Wide <> 0 then
    NumSize := 4
  else
    NumSize := 2;
  if Pos2 + NumCount * NumSize + StrCount * 2 >
    System.Length(Data) then
    raise ECursesError.Create('truncated terminfo data');
  SetLength(FNums, NumCount);
  for I := 0 to NumCount - 1 do
    if Wide <> 0 then
      FNums[I] := ReadI32LE(Data, Pos2 + I * 4)
    else
      FNums[I] := ReadI16LE(Data, Pos2 + I * 2);
  Pos2 := Pos2 + NumCount * NumSize;
  StrBase := Pos2 + StrCount * 2;
  SetLength(FStrVals, StrCount);
  SetLength(FStrPresent, StrCount);
  for I := 0 to StrCount - 1 do
  begin
    Off := Integer(ReadI16LE(Data, Pos2 + I * 2));
    if Off >= 0 then
    begin
      FStrPresent[I] := True;
      FStrVals[I] := ExtractCString(Data, StrBase, Off);
    end
    else
    begin
      FStrPresent[I] := False;
      FStrVals[I] := '';
    end;
  end;
  Pos2 := StrBase + StrTableSize;
  FExtBoolNames := nil;
  FExtBoolVals := nil;
  FExtNumNames := nil;
  FExtNumVals := nil;
  FExtStrNames := nil;
  FExtStrVals := nil;
  FExtStrPresent := nil;
  if Pos2 + 10 > System.Length(Data) then
    Exit;
  ExtBoolCount := ReadU16LE(Data, Pos2);
  ExtNumCount := ReadU16LE(Data, Pos2 + 2);
  ExtStrCount := ReadU16LE(Data, Pos2 + 4);
  ExtOffCount := ReadU16LE(Data, Pos2 + 6);
  ExtTableSize := ReadU16LE(Data, Pos2 + 8);
  ExtBoolBase := Pos2 + 10;
  Pos2 := ExtBoolBase + ExtBoolCount;
  if (Pos2 mod 2) <> 0 then
    Inc(Pos2);
  ExtNumBase := Pos2;
  Pos2 := Pos2 + ExtNumCount * NumSize;
  ExtStrBase := Pos2;
  Pos2 := Pos2 + ExtOffCount * 2;
  ExtTableBase := Pos2;
  Pos2 := Pos2 + ExtTableSize;
  if ExtBoolBase + ExtBoolCount > System.Length(Data) then
    Exit;
  SetLength(FExtBoolVals, ExtBoolCount);
  for I := 0 to ExtBoolCount - 1 do
    FExtBoolVals[I] := Data[ExtBoolBase + I];
  SetLength(FExtNumVals, ExtNumCount);
  for I := 0 to ExtNumCount - 1 do
    if Wide <> 0 then
      FExtNumVals[I] := ReadI32LE(Data, ExtNumBase + I * 4)
    else
      FExtNumVals[I] := ReadI16LE(Data, ExtNumBase + I * 2);
  SetLength(FExtStrVals, ExtOffCount);
  SetLength(FExtStrPresent, ExtOffCount);
  for I := 0 to ExtOffCount - 1 do
  begin
    Off := Integer(ReadI16LE(Data, ExtStrBase + I * 2));
    if Off >= 0 then
    begin
      FExtStrPresent[I] := True;
      FExtStrVals[I] := ExtractCString(Data, ExtTableBase, Off);
    end
    else
    begin
      FExtStrPresent[I] := False;
      FExtStrVals[I] := '';
    end;
  end;
  NamesBase := Pos2;
  P := NamesBase;
  SetLength(FExtBoolNames, ExtBoolCount);
  for I := 0 to ExtBoolCount - 1 do
    FExtBoolNames[I] := ReadName;
  SetLength(FExtNumNames, ExtNumCount);
  for I := 0 to ExtNumCount - 1 do
    FExtNumNames[I] := ReadName;
  SetLength(FExtStrNames, ExtStrCount);
  for I := 0 to ExtStrCount - 1 do
    FExtStrNames[I] := ReadName;
end;

function IndexInTable(const Table: TStringArray;
  Count: Integer; const Cap: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to Count - 1 do
    if Table[I] = Cap then
      Exit(I);
end;

function LookupCode(const Cap: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to CapAliasCount - 1 do
    if CapAliasCodes[I] = Cap then
      Exit(CapAliasNames[I]);
end;

function TTerminfo.FindStd(const Cap: string;
  Section: Integer): Integer;
var
  Canonical: string;
begin
  Canonical := LookupCode(Cap);
  if Canonical = '' then
    Exit(-1);
  case Section of
    0: Result := IndexInTable(
      BooleanNames, BooleanNamesCount, Canonical);
    1: Result := IndexInTable(
      NumberNames, NumberNamesCount, Canonical);
  else
    Result := IndexInTable(
      StringNames, StringNamesCount, Canonical);
  end;
end;

function TTerminfo.FindExt(const Cap: string;
  Section: Integer): Integer;
begin
  case Section of
    0: Result := IndexInTable(FExtBoolNames,
      System.Length(FExtBoolNames), Cap);
    1: Result := IndexInTable(FExtNumNames,
      System.Length(FExtNumNames), Cap);
  else
    Result := IndexInTable(FExtStrNames,
      System.Length(FExtStrNames), Cap);
  end;
end;

function TTerminfo.TigetStr(const Cap: string;
  out Value: string): Boolean;
var
  Idx: Integer;
begin
  Value := '';
  Idx := FindStd(Cap, 2);
  if Idx >= 0 then
  begin
    if (Idx < System.Length(FStrPresent)) and
      FStrPresent[Idx] then
    begin
      Value := FStrVals[Idx];
      Exit(True);
    end;
    Exit(False);
  end;
  Idx := FindExt(Cap, 2);
  if (Idx >= 0) and (Idx < System.Length(FExtStrPresent)) and
    FExtStrPresent[Idx] then
  begin
    Value := FExtStrVals[Idx];
    Exit(True);
  end;
  Result := False;
end;

function TTerminfo.TigetNum(const Cap: string): Int64;
var
  Idx: Integer;
begin
  Idx := FindStd(Cap, 1);
  if Idx >= 0 then
  begin
    if Idx < System.Length(FNums) then
      Exit(FNums[Idx]);
    Exit(-2);
  end;
  Idx := FindExt(Cap, 1);
  if Idx >= 0 then
    Exit(FExtNumVals[Idx]);
  Result := -2;
end;

function TTerminfo.TigetFlag(const Cap: string): Integer;
var
  Idx: Integer;
begin
  Idx := FindStd(Cap, 0);
  if Idx >= 0 then
  begin
    if Idx < System.Length(FBools) then
      Exit(Integer(FBools[Idx]));
    Exit(-1);
  end;
  Idx := FindExt(Cap, 0);
  if Idx >= 0 then
    Exit(Integer(FExtBoolVals[Idx]));
  Result := -1;
end;

function SetupTermFromBytes(
  const Data: TByteArray): TTerminfo;
begin
  Result := TTerminfo.Create;
  try
    Result.Parse(Data);
  except
    Result.Free;
    raise;
  end;
end;

procedure SetupTermByName(const Name: string;
  Fd: Longint);
begin
  raise ECursesError.Create(
    'setupterm: terminfo database lookup not available');
end;

{ ---- tparm engine ---- }

type
  TParmCell = record
    IsStr: Boolean;
    I: Int64;
    S: string;
  end;
  TParmFrame = record
    ParentActive: Boolean;
    CondTrue: Boolean;
    Phase: Integer;  { 0 evaluating, 1 then-branch, 2 else-branch }
  end;

function ParseParmInt(const S: string): Int64;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: UInt64;
begin
  Result := 0;
  T := S;
  I := 1;
  Neg := False;
  while (I <= System.Length(T)) and (T[I] = ' ') do
    Inc(I);
  if (I <= System.Length(T)) and
    ((T[I] = '-') or (T[I] = '+')) then
  begin
    Neg := T[I] = '-';
    Inc(I);
  end;
  Acc := 0;
  while (I <= System.Length(T)) and
    (T[I] >= '0') and (T[I] <= '9') do
  begin
    Acc := Acc * 10 + UInt64(Ord(T[I]) - 48);
    Inc(I);
  end;
  if Neg then
    Result := -Int64(Acc)
  else
    Result := Int64(Acc);
end;

function FormatDecimalW(V: Int64; Width: Integer;
  ZeroPad: Boolean): string;
var
  Digits, Sign: string;
  AV: UInt64;
  Pad: Integer;
begin
  if V < 0 then
  begin
    Sign := '-';
    AV := UInt64(-V);
  end
  else
  begin
    Sign := '';
    AV := UInt64(V);
  end;
  Digits := '';
  if AV = 0 then
    Digits := '0'
  else
    while AV > 0 do
    begin
      Digits := Chr(48 + Integer(AV mod 10)) + Digits;
      AV := AV div 10;
    end;
  Pad := Width - (System.Length(Sign) + System.Length(Digits));
  Result := Sign;
  while Pad > 0 do
  begin
    if ZeroPad then
      Result := Result + '0'
    else
      Result := Result + ' ';
    Dec(Pad);
  end;
  Result := Result + Digits;
end;

function FormatBaseW(V: Int64; Width: Integer;
  ZeroPad: Boolean; Base: Integer;
  Upper: Boolean): string;
const
  HD: string = '0123456789abcdef';
  HU: string = '0123456789ABCDEF';
var
  Digits: string;
  AV: UInt64;
  Pad: Integer;
begin
  AV := UInt64(V);
  Digits := '';
  if AV = 0 then
    Digits := '0'
  else
    while AV > 0 do
    begin
      if Upper then
        Digits := HU[Integer(AV mod UInt64(Base)) + 1] + Digits
      else
        Digits := HD[Integer(AV mod UInt64(Base)) + 1] + Digits;
      AV := AV div UInt64(Base);
    end;
  Pad := Width - System.Length(Digits);
  Result := '';
  while Pad > 0 do
  begin
    if ZeroPad then
      Result := Result + '0'
    else
      Result := Result + ' ';
    Dec(Pad);
  end;
  Result := Result + Digits;
end;

function TParm(const Fmt: string;
  const Params: TStringArray): string;
var
  Cells: array of TParmCell;
  Vars: array[0..51] of TParmCell;
  Stack: array of TParmCell;
  Frames: array of TParmFrame;
  Out2: string;
  I, J, N, Width, VI: Integer;
  ZeroPad, Active: Boolean;
  C, D: Char;
  V, A2, B2: Int64;
  DigitsW: string;
  function CurActive: Boolean;
  var
    F: TParmFrame;
  begin
    if System.Length(Frames) = 0 then
      Exit(True);
    F := Frames[High(Frames)];
    if not F.ParentActive then
      Exit(False);
    case F.Phase of
      0: Result := True;
      1: Result := F.CondTrue;
    else
      Result := not F.CondTrue;
    end;
  end;
  procedure PushCell(const Cell: TParmCell);
  var
    M: Integer;
  begin
    M := System.Length(Stack);
    SetLength(Stack, M + 1);
    Stack[M] := Cell;
  end;
  procedure PushInt(X: Int64);
  var
    Cell: TParmCell;
  begin
    Cell.IsStr := False;
    Cell.I := X;
    Cell.S := '';
    PushCell(Cell);
  end;
  function PopCell: TParmCell;
  var
    M: Integer;
  begin
    M := System.Length(Stack);
    if M = 0 then
    begin
      Result.IsStr := False;
      Result.I := 0;
      Result.S := '';
      Exit;
    end;
    Result := Stack[M - 1];
    SetLength(Stack, M - 1);
  end;
  function PopInt: Int64;
  var
    Cell: TParmCell;
  begin
    Cell := PopCell;
    if Cell.IsStr then
      Result := ParseParmInt(Cell.S)
    else
      Result := Cell.I;
  end;
  function PopStr: string;
  var
    Cell: TParmCell;
  begin
    Cell := PopCell;
    if Cell.IsStr then
      Result := Cell.S
    else
      Result := IntToStr(Cell.I);
  end;
begin
  SetLength(Cells, System.Length(Params));
  for I := 0 to High(Params) do
  begin
    Cells[I].IsStr := True;
    Cells[I].S := Params[I];
    Cells[I].I := ParseParmInt(Params[I]);
  end;
  for I := 0 to 51 do
  begin
    Vars[I].IsStr := False;
    Vars[I].I := 0;
    Vars[I].S := '';
  end;
  Stack := nil;
  for I := High(Params) downto 0 do
    PushCell(Cells[I]);
  Frames := nil;
  Out2 := '';
  I := 1;
  N := System.Length(Fmt);
  while I <= N do
  begin
    C := Fmt[I];
    if C <> '%' then
    begin
      if CurActive then
        Out2 := Out2 + C;
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > N then
    begin
      if CurActive then
        Out2 := Out2 + '%';
      Break;
    end;
    D := Fmt[I];
    Active := CurActive;
    if D = '%' then
    begin
      if Active then
        Out2 := Out2 + '%';
      Inc(I);
    end
    else if D = 'p' then
    begin
      Inc(I);
      if I <= N then
      begin
        VI := Ord(Fmt[I]) - 49;
        if Active and (VI >= 0) and (VI <= 8) then
        begin
          if VI < System.Length(Cells) then
            PushCell(Cells[VI])
          else
            PushInt(0);
        end;
        Inc(I);
      end;
    end
    else if D = 'i' then
    begin
      if Active then
      begin
        if System.Length(Cells) > 0 then
        begin
          Inc(Cells[0].I);
          Cells[0].S := IntToStr(Cells[0].I);
        end;
        if System.Length(Cells) > 1 then
        begin
          Inc(Cells[1].I);
          Cells[1].S := IntToStr(Cells[1].I);
        end;
      end;
      Inc(I);
    end
    else if D = 'P' then
    begin
      Inc(I);
      if I <= N then
      begin
        VI := Ord(Fmt[I]);
        if VI >= 97 then
          VI := VI - 97
        else
          VI := VI - 65 + 26;
        if Active and (VI >= 0) and (VI <= 51) then
          Vars[VI] := PopCell;
        Inc(I);
      end;
    end
    else if D = 'g' then
    begin
      Inc(I);
      if I <= N then
      begin
        VI := Ord(Fmt[I]);
        if VI >= 97 then
          VI := VI - 97
        else
          VI := VI - 65 + 26;
        if Active and (VI >= 0) and (VI <= 51) then
          PushCell(Vars[VI]);
        Inc(I);
      end;
    end
    else if D = '''' then
    begin
      Inc(I);
      if I <= N then
      begin
        if Active then
          PushInt(Byte(Fmt[I]));
        Inc(I);
        if (I <= N) and (Fmt[I] = '''') then
          Inc(I);
      end;
    end
    else if D = '{' then
    begin
      V := 0;
      Inc(I);
      while (I <= N) and (Fmt[I] >= '0') and
        (Fmt[I] <= '9') do
      begin
        V := V * 10 + (Ord(Fmt[I]) - 48);
        Inc(I);
      end;
      if (I <= N) and (Fmt[I] = '}') then
        Inc(I);
      if Active then
        PushInt(V);
    end
    else if D = '?' then
    begin
      SetLength(Frames, System.Length(Frames) + 1);
      Frames[High(Frames)].ParentActive := Active;
      Frames[High(Frames)].CondTrue := False;
      Frames[High(Frames)].Phase := 0;
      Inc(I);
    end
    else if D = 't' then
    begin
      if (System.Length(Frames) > 0) and
        Frames[High(Frames)].ParentActive then
        Frames[High(Frames)].CondTrue := PopInt <> 0;
      if System.Length(Frames) > 0 then
        Frames[High(Frames)].Phase := 1;
      Inc(I);
    end
    else if D = 'e' then
    begin
      if System.Length(Frames) > 0 then
        Frames[High(Frames)].Phase := 2;
      Inc(I);
    end
    else if D = ';' then
    begin
      if System.Length(Frames) > 0 then
        SetLength(Frames, System.Length(Frames) - 1);
      Inc(I);
    end
    else if Active and ((D = '+') or (D = '-') or
      (D = '*') or (D = '/') or (D = 'm') or
      (D = '&') or (D = '|') or (D = '^') or
      (D = '=') or (D = '<') or (D = '>') or
      (D = 'A') or (D = 'O')) then
    begin
      B2 := PopInt;
      A2 := PopInt;
      case D of
        '+': V := A2 + B2;
        '-': V := A2 - B2;
        '*': V := A2 * B2;
        '/': if B2 <> 0 then V := A2 div B2 else V := 0;
        'm': if B2 <> 0 then V := A2 mod B2 else V := 0;
        '&': V := A2 and B2;
        '|': V := A2 or B2;
        '^': V := A2 xor B2;
        '=': V := Ord(A2 = B2);
        '<': V := Ord(A2 < B2);
        '>': V := Ord(A2 > B2);
        'A': V := Ord((A2 <> 0) and (B2 <> 0));
        'O': V := Ord((A2 <> 0) or (B2 <> 0));
      else
        V := 0;
      end;
      PushInt(V);
      Inc(I);
    end
    else if Active and (D = '~') then
    begin
      PushInt(not PopInt);
      Inc(I);
    end
    else if Active and (D = '!') then
    begin
      PushInt(Ord(PopInt = 0));
      Inc(I);
    end
    else if D = 'l' then
    begin
      if Active then
        raise ECursesError.Create(
          'tparm() returned NULL');
      Inc(I);
    end
    else if (D = 'd') or (D = 'o') or
      (D = 'x') or (D = 'X') or (D = 'c') or (D = 's') or
      (D = '0') or ((D >= '1') and (D <= '9')) then
    begin
      ZeroPad := False;
      Width := 0;
      if (D >= '0') and (D <= '9') then
      begin
        DigitsW := '';
        while (I <= N) and (Fmt[I] >= '0') and
          (Fmt[I] <= '9') do
        begin
          DigitsW := DigitsW + Fmt[I];
          Inc(I);
        end;
        if (System.Length(DigitsW) > 1) and
          (DigitsW[1] = '0') then
          ZeroPad := True;
        Width := Integer(ParseParmInt(DigitsW));
        if I <= N then
          D := Fmt[I]
        else
          D := #0;
      end;
      if Active then
      begin
        case D of
          'd':
            Out2 := Out2 + FormatDecimalW(PopInt, Width,
              ZeroPad);
          'o':
            Out2 := Out2 + FormatBaseW(PopInt, Width,
              ZeroPad, 8, False);
          'x':
            Out2 := Out2 + FormatBaseW(PopInt, Width,
              ZeroPad, 16, False);
          'X':
            Out2 := Out2 + FormatBaseW(PopInt, Width,
              ZeroPad, 16, True);
          'c':
            Out2 := Out2 + Chr(PopInt and 255);
          's':
            Out2 := Out2 + PopStr;
        else
          ;
        end;
      end;
      Inc(I);
    end
    else
    begin
      Inc(I);
    end;
  end;
  Result := Out2;
end;

end.
