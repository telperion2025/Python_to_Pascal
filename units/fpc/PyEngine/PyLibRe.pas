unit PyLibRe;

{ PyLibRe - the unit Re as the module re of an embedded Python.

  Own infrastructure of this library (MIT), no port of a Python module.

    Py := TMicroPyEngine.Create;
    PyLibRe.Install(Py);
    Py.Exec('import re; print(re.findall(r"\d+", "a1b22"))');

  It works with every TPyEngine. What Python code gets is the module re of
  CPython 3.12, with these differences:
  - Flags are ints, so repr(re.I) is 2.
  - The error of a pattern is re.error, whose class is written in Python
    and has msg, pattern, pos, lineno and colno.
  - re.compile gives a new object for the same pattern; the two are equal.
  - re.Scanner and re.template are not there. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyEngine;

{ makes the module re }
procedure Install(Py: TPyEngine);

implementation

uses
  PyErrors, Re, ReParser;

type
  TPatternObject = class(TPyObject)
  private
    { belongs to the cache of the unit Re }
    FPattern: TRePattern;
    function Text(const V: TPyValue): string;
    function Wrap(const S: string): TPyValue;
    function Find(A: TPyArgs): TPyValue;
    function FindAll(A: TPyArgs): TPyValue;
    function Substitute(A: TPyArgs): TPyValue;
    function Split(A: TPyArgs): TPyValue;
  public
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function Repr: string; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
    function Binary(Op: TPyOp; const Other: TPyValue; Reversed: Boolean;
      out R: TPyValue): Boolean; override;
  end;

  TMatchObject = class(TPyObject)
  private
    FMatch: TReMatch;
    FPattern: TPatternObject;
    { keep the pattern and the text alive }
    FPatternValue, FSubject: TPyValue;
    { the number of the group that V names }
    function GroupIndex(const V: TPyValue): Integer;
    function Group(Index: Integer; const Default: TPyValue): TPyValue;
  public
    destructor Destroy; override;
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
      override;
    function Repr: string; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
  end;

  { the matches one after the other: for finditer, scanner, sub and split }
  TScannerObject = class(TPyObject)
  private
    FScanner: TRePatternScanner;
    FPattern: TPatternObject;
    FPatternValue, FSubject: TPyValue;
    { the next match, or None }
    function Step(Search: Boolean): TPyValue;
  public
    destructor Destroy; override;
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function Next(out R: TPyValue): Boolean; override;
  end;

  { the result of finditer }
  TIteratorObject = class(TPyObject)
  private
    FScanner: TPyValue;
  public
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Next(out R: TPyValue): Boolean; override;
  end;

  { goes from character places to byte places in a text; only forwards }
  TPlace = record
    IsBytes: Boolean;
    Chars, Bytes: Integer;
    function ByteOf(const S: string; CharPos: Integer): Integer;
  end;

const
  cErrorClass =
    'class error(Exception):'#10 +
    '    def __init__(self, msg, pattern=None, pos=None):'#10 +
    '        self.msg = msg'#10 +
    '        self.pattern = pattern'#10 +
    '        self.pos = pos'#10 +
    '        self.lineno = self.colno = None'#10 +
    '        if pattern is not None and pos is not None:'#10 +
    '            msg = "%s at position %d" % (msg, pos)'#10 +
    '            nl = "\n" if isinstance(pattern, str) else b"\n"'#10 +
    '            self.lineno = pattern[:pos].count(nl) + 1'#10 +
    '            self.colno = pos - pattern[:pos].rfind(nl)'#10 +
    '            if nl in pattern:'#10 +
    '                msg = "%s (line %d, column %d)" % (msg, '#10 +
    '                    self.lineno, self.colno)'#10 +
    '        super().__init__(msg)'#10;

function TPlace.ByteOf(const S: string; CharPos: Integer): Integer;
begin
  if IsBytes then
    Exit(CharPos);
  while (Chars < CharPos) and (Bytes < Length(S)) do
  begin
    Inc(Bytes);
    { over the rest of the character }
    while (Bytes < Length(S)) and (Ord(S[Bytes + 1]) and $C0 = $80) do
      Inc(Bytes);
    Inc(Chars);
  end;
  Result := Bytes;
end;

function MakePlace(IsBytes: Boolean): TPlace;
begin
  Result.IsBytes := IsBytes;
  Result.Chars := 0;
  Result.Bytes := 0;
end;

{ a place given to a method: the unit Re takes -1 for the end }
function PlaceArg(A: TPyArgs; I, Default: Integer): Integer;
var
  V: Int64;
begin
  V := A.Int(I, Default);
  if A[I].IsMissing then
    Exit(Default);
  if V < 0 then
    V := 0
  else if V > High(Integer) then
    V := High(Integer);
  Result := V;
end;

{ ---- TPatternObject ---- }

class function TPatternObject.PyName: string;
begin
  Result := 'Pattern';
end;

class procedure TPatternObject.PyDefine(C: TPyClass);
begin
  C.Methods(['match', 'search', 'fullmatch', 'finditer', 'findall', 'sub',
    'subn', 'split', 'scanner']);
end;

{ the text or the bytes of V, which must fit the pattern }
function TPatternObject.Text(const V: TPyValue): string;
begin
  if V.Kind = pvStr then
  begin
    if FPattern.IsBytes then
      raise EPyTypeError.Create(
        'cannot use a bytes pattern on a string-like object');
  end
  else if not (V.Kind in [pvBytes, pvByteArray]) then
    raise EPyTypeError.CreateFmt(
      'expected string or bytes-like object, got ''%s''', [V.TypeName])
  else if not FPattern.IsBytes then
    raise EPyTypeError.Create(
      'cannot use a string pattern on a bytes-like object');
  Result := V.S;
end;

function TPatternObject.Wrap(const S: string): TPyValue;
begin
  if FPattern.IsBytes then
    Result := PyEngine.PyBytes(S)
  else
    Result := PyEngine.PyStr(S);
end;

function MakeMatch(P: TPatternObject; M: TReMatch;
  const Subject: TPyValue): TPyValue;
var
  O: TMatchObject;
begin
  if M = nil then
    Exit(PyEngine.PyNone);
  O := TMatchObject.Create;
  Result := PyEngine.PyObj(O);
  O.FMatch := M;
  O.FPattern := P;
  O.FPatternValue := PyEngine.PyObj(P);
  O.FSubject := Subject;
end;

function MakeScanner(P: TPatternObject; const Subject: TPyValue;
  Pos, EndPos: Integer): TPyValue;
var
  O: TScannerObject;
begin
  O := TScannerObject.Create;
  Result := PyEngine.PyObj(O);
  O.FPattern := P;
  O.FPatternValue := PyEngine.PyObj(P);
  O.FSubject := Subject;
  O.FScanner := P.FPattern.Scanner(P.Text(Subject), Pos, EndPos);
end;

{ match, search, fullmatch, finditer and scanner }
function TPatternObject.Find(A: TPyArgs): TPyValue;
var
  S: string;
  Pos, EndPos: Integer;
  Iterator: TIteratorObject;
begin
  A.Bind(['string', 'pos', 'endpos'], 1);
  S := Text(A[0]);
  Pos := PlaceArg(A, 1, 0);
  EndPos := PlaceArg(A, 2, -1);
  case A.Name of
    'match':
      Result := MakeMatch(Self, FPattern.Match(S, Pos, EndPos), A[0]);
    'search':
      Result := MakeMatch(Self, FPattern.Search(S, Pos, EndPos), A[0]);
    'fullmatch':
      Result := MakeMatch(Self, FPattern.FullMatch(S, Pos, EndPos), A[0]);
    'scanner':
      Result := MakeScanner(Self, A[0], Pos, EndPos);
  else
    Iterator := TIteratorObject.Create;
    Result := PyEngine.PyObj(Iterator);
    Iterator.FScanner := MakeScanner(Self, A[0], Pos, EndPos);
  end;
end;

function TPatternObject.FindAll(A: TPyArgs): TPyValue;
var
  S: string;
  Pos, EndPos, I, J: Integer;
  Texts: TReStringMatches;
  Found: array of string;
  Row: TPyValue;
begin
  A.Bind(['string', 'pos', 'endpos'], 1);
  S := Text(A[0]);
  Pos := PlaceArg(A, 1, 0);
  EndPos := PlaceArg(A, 2, -1);
  Result := PyEngine.PyList([]);
  if FPattern.Groups <= 1 then
  begin
    Found := FPattern.FindAll(S, Pos, EndPos);
    SetLength(Result.Items, Length(Found));
    for I := 0 to High(Found) do
      Result.Items[I] := Wrap(Found[I]);
    Exit;
  end;
  Texts := FPattern.FindAllGroups(S, Pos, EndPos);
  SetLength(Result.Items, Length(Texts));
  for I := 0 to High(Texts) do
  begin
    Row := PyEngine.PyTuple([]);
    SetLength(Row.Items, Length(Texts[I]));
    for J := 0 to High(Texts[I]) do
      Row.Items[J] := Wrap(Texts[I][J]);
    Result.Items[I] := Row;
  end;
end;

{ sub and subn }
function TPatternObject.Substitute(A: TPyArgs): TPyValue;
var
  S, Changed, Part: string;
  Max, Done, Last, First: Integer;
  Scanner, M, V: TPyValue;
  Place: TPlace;
begin
  A.Bind(['repl', 'string', 'count'], 2);
  S := Text(A[1]);
  Max := PlaceArg(A, 2, 0);
  if not A[0].Callable then
    FPattern.Subn(Text(A[0]), S, Max, Changed, Done)
  else
  begin
    { a function gets matches that it may keep }
    Changed := '';
    Done := 0;
    Last := 0;
    Place := MakePlace(FPattern.IsBytes);
    Scanner := MakeScanner(Self, A[1], 0, -1);
    while (Max = 0) or (Done < Max) do
    begin
      M := TScannerObject(Scanner.Obj).Step(True);
      if M.IsNone then
        Break;
      First := Place.ByteOf(S, TMatchObject(M.Obj).FMatch.Start);
      Part := Copy(S, Last + 1, First - Last);
      Last := Place.ByteOf(S, TMatchObject(M.Obj).FMatch.EndOf);
      V := A[0].Call([M]);
      { None puts in nothing }
      if not V.IsNone then
        Part := Part + Text(V);
      Changed := Changed + Part;
      Inc(Done);
    end;
    Changed := Changed + Copy(S, Last + 1, Length(S));
  end;
  Result := Wrap(Changed);
  if A.Name = 'subn' then
    Result := PyEngine.PyTuple([Result, Done]);
end;

{ The texts between the matches and the groups. The unit Re gives '' for a
  group that took no part, so this goes through the matches. }
function TPatternObject.Split(A: TPyArgs): TPyValue;
var
  S: string;
  Max, Done, Last, First, I: Integer;
  Scanner, M: TPyValue;
  Place: TPlace;

  procedure Add(const V: TPyValue);
  begin
    Insert(V, Result.Items, Length(Result.Items));
  end;

begin
  A.Bind(['string', 'maxsplit'], 1);
  S := Text(A[0]);
  { a negative number means no split at all }
  Max := A.Int(1, 0);
  Result := PyEngine.PyList([]);
  Done := 0;
  Last := 0;
  Place := MakePlace(FPattern.IsBytes);
  Scanner := MakeScanner(Self, A[0], 0, -1);
  while (Max = 0) or (Done < Max) do
  begin
    M := TScannerObject(Scanner.Obj).Step(True);
    if M.IsNone then
      Break;
    First := Place.ByteOf(S, TMatchObject(M.Obj).FMatch.Start);
    Add(Wrap(Copy(S, Last + 1, First - Last)));
    Last := Place.ByteOf(S, TMatchObject(M.Obj).FMatch.EndOf);
    for I := 1 to FPattern.Groups do
      Add(TMatchObject(M.Obj).Group(I, PyEngine.PyNone));
    Inc(Done);
  end;
  Add(Wrap(Copy(S, Last + 1, Length(S))));
end;

function TPatternObject.Method(A: TPyArgs): TPyValue;
begin
  case A.Name of
    'findall':
      Result := FindAll(A);
    'sub', 'subn':
      Result := Substitute(A);
    'split':
      Result := Split(A);
  else
    Result := Find(A);
  end;
end;

function TPatternObject.GetAttr(const Name: string; out V: TPyValue): Boolean;
var
  I: Integer;
begin
  Result := True;
  case Name of
    'pattern':
      V := Wrap(FPattern.PatternStr);
    'flags':
      V := FPattern.Flags;
    'groups':
      V := FPattern.Groups;
    'groupindex':
      begin
        V := PyEngine.PyDict([]);
        for I := 1 to High(FPattern.IndexGroup) do
          if FPattern.IndexGroup[I] <> '' then
          begin
            Insert(PyEngine.PyStr(FPattern.IndexGroup[I]), V.Items,
              Length(V.Items));
            Insert(PyEngine.PyInt(I), V.Items, Length(V.Items));
          end;
      end;
  else
    Result := False;
  end;
end;

function TPatternObject.Repr: string;
const
  cBits: array[0..6] of Integer = (RE_IGNORECASE, RE_LOCALE, RE_MULTILINE,
    RE_DOTALL, RE_UNICODE, RE_VERBOSE, RE_ASCII);
  cNames: array[0..6] of string = ('IGNORECASE', 'LOCALE', 'MULTILINE',
    'DOTALL', 'UNICODE', 'VERBOSE', 'ASCII');
var
  Flags, I: Integer;
  Names: string;
begin
  Flags := FPattern.Flags;
  { what a str pattern has anyway }
  if not FPattern.IsBytes and
    (Flags and (RE_ASCII or RE_LOCALE or RE_UNICODE) = RE_UNICODE) then
    Flags := Flags and not RE_UNICODE;
  Names := '';
  for I := 0 to High(cBits) do
    if Flags and cBits[I] <> 0 then
    begin
      if Names <> '' then
        Names := Names + '|';
      Names := Names + 're.' + cNames[I];
    end;
  Result := Copy(Wrap(FPattern.PatternStr).Repr, 1, 200);
  if Names <> '' then
    Result := Result + ', ' + Names;
  Result := 're.compile(' + Result + ')';
end;

function TPatternObject.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  Result := Op = opHash;
  if Result then
    R := Int64(PtrUInt(FPattern) shr 4);
end;

function TPatternObject.Binary(Op: TPyOp; const Other: TPyValue;
  Reversed: Boolean; out R: TPyValue): Boolean;
begin
  Result := (Op = opEq) and (Other.Kind = pvObject) and
    (Other.Obj is TPatternObject);
  if Result then
    R := (FPattern.PatternStr = TPatternObject(Other.Obj).FPattern.PatternStr)
      and (FPattern.Flags = TPatternObject(Other.Obj).FPattern.Flags) and
      (FPattern.IsBytes = TPatternObject(Other.Obj).FPattern.IsBytes);
end;

{ ---- TMatchObject ---- }

destructor TMatchObject.Destroy;
begin
  FMatch.Free;
  inherited Destroy;
end;

class function TMatchObject.PyName: string;
begin
  Result := 'Match';
end;

class procedure TMatchObject.PyDefine(C: TPyClass);
begin
  C.Methods(['group', 'groups', 'groupdict', 'start', 'end', 'span',
    'expand']);
end;

function TMatchObject.GroupIndex(const V: TPyValue): Integer;
var
  I: Integer;
begin
  if V.Kind in [pvInt, pvBool] then
  begin
    if (V.I >= 0) and (V.I <= FPattern.FPattern.Groups) then
      Exit(V.I);
  end
  else if V.Kind = pvStr then
    for I := 1 to High(FPattern.FPattern.IndexGroup) do
      if FPattern.FPattern.IndexGroup[I] = V.S then
        Exit(I);
  raise EPyIndexError.Create('no such group');
end;

function TMatchObject.Group(Index: Integer;
  const Default: TPyValue): TPyValue;
begin
  if FMatch.Matched(Index) then
    Result := FPattern.Wrap(FMatch.Group(Index))
  else
    Result := Default;
end;

function TMatchObject.Method(A: TPyArgs): TPyValue;
var
  I, Index: Integer;
  Default: TPyValue;
begin
  case A.Name of
    'group':
      begin
        A.CheckCount(0, MaxInt);
        if A.Count = 0 then
          Exit(Group(0, PyEngine.PyNone));
        if A.Count = 1 then
          Exit(Group(GroupIndex(A[0]), PyEngine.PyNone));
        Result := PyEngine.PyTuple([]);
        SetLength(Result.Items, A.Count);
        for I := 0 to A.Count - 1 do
          Result.Items[I] := Group(GroupIndex(A[I]), PyEngine.PyNone);
      end;
    'groups', 'groupdict':
      begin
        A.Bind(['default'], 0);
        Default := A[0];
        if Default.IsMissing then
          Default := PyEngine.PyNone;
        if A.Name = 'groups' then
        begin
          Result := PyEngine.PyTuple([]);
          SetLength(Result.Items, FPattern.FPattern.Groups);
          for I := 1 to FPattern.FPattern.Groups do
            Result.Items[I - 1] := Group(I, Default);
          Exit;
        end;
        Result := PyEngine.PyDict([]);
        for I := 1 to High(FPattern.FPattern.IndexGroup) do
          if FPattern.FPattern.IndexGroup[I] <> '' then
          begin
            Insert(PyEngine.PyStr(FPattern.FPattern.IndexGroup[I]),
              Result.Items, Length(Result.Items));
            Insert(Group(I, Default), Result.Items, Length(Result.Items));
          end;
      end;
    'expand':
      begin
        A.Bind(['template'], 1);
        Result := FPattern.Wrap(FMatch.Expand(FPattern.Text(A[0])));
      end;
  else
    A.CheckCount(0, 1);
    Index := 0;
    if A.Count = 1 then
      Index := GroupIndex(A[0]);
    case A.Name of
      'start': Result := FMatch.Start(Index);
      'end': Result := FMatch.EndOf(Index);
    else
      Result := PyEngine.PyTuple([FMatch.Start(Index), FMatch.EndOf(Index)]);
    end;
  end;
end;

function TMatchObject.GetAttr(const Name: string; out V: TPyValue): Boolean;
var
  I: Integer;
begin
  Result := True;
  V := PyEngine.PyNone;
  case Name of
    'string':
      V := FSubject;
    're':
      V := FPatternValue;
    'pos':
      V := FMatch.Pos;
    'endpos':
      V := FMatch.EndPos;
    'lastindex':
      if FMatch.LastIndex > 0 then
        V := FMatch.LastIndex;
    'lastgroup':
      if FMatch.LastGroup <> '' then
        V := FMatch.LastGroup;
    'regs':
      begin
        V := PyEngine.PyTuple([]);
        SetLength(V.Items, FPattern.FPattern.Groups + 1);
        for I := 0 to FPattern.FPattern.Groups do
          V.Items[I] := PyEngine.PyTuple([FMatch.Start(I), FMatch.EndOf(I)]);
      end;
  else
    Result := False;
  end;
end;

function TMatchObject.GetItem(const Key: TPyValue;
  out R: TPyValue): Boolean;
begin
  R := Group(GroupIndex(Key), PyEngine.PyNone);
  Result := True;
end;

function TMatchObject.Repr: string;
begin
  Result := Format('<re.Match object; span=(%d, %d), match=%s>',
    [FMatch.Start, FMatch.EndOf, Group(0, PyEngine.PyNone).Repr]);
end;

{ a match is true and, as it has no length, says so itself }
function TMatchObject.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  Result := Op = opBool;
  if Result then
    R := True;
end;

{ ---- TScannerObject and TIteratorObject ---- }

destructor TScannerObject.Destroy;
begin
  FScanner.Free;
  inherited Destroy;
end;

class function TScannerObject.PyName: string;
begin
  Result := 'SRE_Scanner';
end;

class procedure TScannerObject.PyDefine(C: TPyClass);
begin
  C.Methods(['match', 'search']);
end;

function TScannerObject.Step(Search: Boolean): TPyValue;
var
  M: TReMatch;
begin
  if Search then
    M := FScanner.Search
  else
    M := FScanner.Match;
  Result := MakeMatch(FPattern, M, FSubject);
end;

function TScannerObject.Method(A: TPyArgs): TPyValue;
begin
  A.CheckCount(0, 0);
  Result := Step(A.Name = 'search');
end;

function TScannerObject.GetAttr(const Name: string; out V: TPyValue): Boolean;
begin
  Result := Name = 'pattern';
  if Result then
    V := FPatternValue;
end;

function TScannerObject.Next(out R: TPyValue): Boolean;
begin
  R := Step(True);
  Result := not R.IsNone;
end;

class function TIteratorObject.PyName: string;
begin
  Result := 'callable_iterator';
end;

class procedure TIteratorObject.PyDefine(C: TPyClass);
begin
  C.CanIterate := True;
end;

function TIteratorObject.Next(out R: TPyValue): Boolean;
begin
  Result := FScanner.Obj.Next(R);
end;

{ ---- the functions of the module ---- }

{ the pattern object for argument I, with the flags of argument FlagsArg }
function CompileArg(A: TPyArgs; I, FlagsArg: Integer): TPyValue;
var
  O: TPatternObject;
  Flags: Integer;
begin
  Flags := A.Int(FlagsArg, 0);
  if (A[I].Kind = pvObject) and (A[I].Obj is TPatternObject) then
  begin
    if Flags <> 0 then
      raise EPyValueError.Create(
        'cannot process flags argument with a compiled pattern');
    Exit(A[I]);
  end;
  if not (A[I].Kind in [pvStr, pvBytes]) then
    raise EPyTypeError.Create(
      'first argument must be string or compiled pattern');
  O := TPatternObject.Create;
  Result := PyEngine.PyObj(O);
  if A[I].Kind = pvBytes then
    O.FPattern := Re.ReCompileBytes(A[I].S, Flags)
  else
    O.FPattern := Re.ReCompile(A[I].S, Flags);
end;

function DoCompile(A: TPyArgs): TPyValue;
begin
  A.Bind(['pattern', 'flags'], 1);
  Result := CompileArg(A, 0, 1);
end;

{ calls a method of the pattern: the arguments From to UpTo behind it }
function Forward(A: TPyArgs; FlagsArg, From, UpTo: Integer): TPyValue;
var
  Pattern: TPyValue;
  Rest: TPyArgs;
  I: Integer;
begin
  Pattern := CompileArg(A, 0, FlagsArg);
  Rest := TPyArgs.Create(A.Engine, A.Name);
  try
    for I := From to UpTo do
      if not A[I].IsMissing then
        Insert(A[I], Rest.Items, Length(Rest.Items));
    Result := Pattern.Obj.Method(Rest);
  finally
    Rest.Free;
  end;
end;

{ match, search, fullmatch, findall and finditer }
function DoFind(A: TPyArgs): TPyValue;
begin
  A.Bind(['pattern', 'string', 'flags'], 2);
  Result := Forward(A, 2, 1, 1);
end;

{ sub and subn }
function DoSub(A: TPyArgs): TPyValue;
begin
  A.Bind(['pattern', 'repl', 'string', 'count', 'flags'], 3);
  Result := Forward(A, 4, 1, 3);
end;

function DoSplit(A: TPyArgs): TPyValue;
begin
  A.Bind(['pattern', 'string', 'maxsplit', 'flags'], 2);
  Result := Forward(A, 3, 1, 2);
end;

function DoEscape(A: TPyArgs): TPyValue;
begin
  A.Bind(['pattern'], 1);
  if A[0].Kind in [pvBytes, pvByteArray] then
    Result := PyEngine.PyBytes(Re.ReEscape(A[0].S))
  else
    Result := Re.ReEscape(A.Str(0));
end;

function DoPurge(A: TPyArgs): TPyValue;
begin
  A.CheckCount(0, 0);
  Re.RePurge;
  Result := PyEngine.PyNone;
end;

{ ---- errors ---- }

function ErrorHook(Engine: TPyEngine; E: Exception;
  out Exc: TPyValue): Boolean;
var
  R: ReParser.EReError;
  Pattern, Pos: TPyValue;
begin
  Result := E is ReParser.EReError;
  if not Result then
    Exit;
  R := ReParser.EReError(E);
  { these two are no re.error in Python }
  if (System.Pos('no such group', R.MsgText) = 1) or
    (System.Pos('unknown group name', R.MsgText) = 1) and
    (R.ErrPos < 0) then
  begin
    Exc := Engine.Builtin('IndexError').Call([R.MsgText]);
    Exit;
  end;
  Pattern := PyEngine.PyNone;
  Pos := PyEngine.PyNone;
  if R.ErrPos >= 0 then
  begin
    Pattern := R.PatternText;
    Pos := R.ErrPos;
  end;
  Exc := Engine.Module('re').Module.Attr('error').Call(
    [R.MsgText, Pattern, Pos]);
end;

procedure Install(Py: TPyEngine);
const
  cNames: array[0..6] of string = ('ASCII', 'IGNORECASE', 'LOCALE',
    'MULTILINE', 'DOTALL', 'VERBOSE', 'UNICODE');
  cLetters: array[0..6] of string = ('A', 'I', 'L', 'M', 'S', 'X', 'U');
  cBits: array[0..6] of Integer = (RE_ASCII, RE_IGNORECASE, RE_LOCALE,
    RE_MULTILINE, RE_DOTALL, RE_VERBOSE, RE_UNICODE);
var
  M: TPyModule;
  I: Integer;
begin
  M := Py.Module('re');
  M.Source(cErrorClass);
  Py.AddErrorHook(@ErrorHook);
  M.AddClass(TPatternObject);
  M.AddClass(TMatchObject);
  M.Func('compile', @DoCompile);
  M.Func('match', @DoFind);
  M.Func('search', @DoFind);
  M.Func('fullmatch', @DoFind);
  M.Func('findall', @DoFind);
  M.Func('finditer', @DoFind);
  M.Func('sub', @DoSub);
  M.Func('subn', @DoSub);
  M.Func('split', @DoSplit);
  M.Func('escape', @DoEscape);
  M.Func('purge', @DoPurge);
  M.Value('NOFLAG', 0);
  M.Value('DEBUG', RE_DEBUG);
  for I := 0 to High(cNames) do
  begin
    M.Value(cNames[I], cBits[I]);
    M.Value(cLetters[I], cBits[I]);
  end;
end;

end.
