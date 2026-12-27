program test_Code;

{ Console test runner for Code. The steps of code_goldens.inc have the
  answers of real CPython 3.12 (src/code_goldens.py), and the programs of
  compile_goldens.inc have its errors and warnings
  (src/compile_goldens.py). The consoles run
  their code with a small runner of their own (TRunner) that does what
  Python does for the few kinds of statement the goldens use. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, TestKit, ServerKit, Ast,
  Traceback, Platform, ContextLib, Warnings, Code;

{$I code_goldens.inc}
{$I compile_goldens.inc}

type
  { exec(code, locals) for the statements of the goldens }
  TRunner = class
  public
    Out: TStream;
    procedure Emit(const S: string);
    function Value(const N: TJsonValue; var Locals: TJsonValue): TJsonValue;
    function StrOf(const V: TJsonValue): string;
    procedure Stmt(const S: TJsonValue; Single: Boolean;
      var Locals: TJsonValue);
    procedure Exec(Code: TCodeObject; var Locals: TJsonValue);
  end;

  { the read function of interact }
  TLines = class
  public
    Lines: TStringArray;
    Next: Integer;
    Out: TStream;
    function Read(const Prompt: string): string;
  end;

  { sys.excepthook }
  THook = class
  public
    Out: TStream;
    procedure Hook(Exc: TExcValue);
  end;

var
  PassCount, FailCount: Integer;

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

procedure TRunner.Emit(const S: string);
begin
  if S <> '' then
    Out.WriteBuffer(S[1], Length(S));
end;

function LineOf(const N: TJsonValue): Integer;
begin
  Result := JsonGet(N, '_lineno').IntValue;
end;

function TRunner.Value(const N: TJsonValue;
  var Locals: TJsonValue): TJsonValue;
var
  I: Integer;
  Name: string;
begin
  if AstNodeType(N) = 'Name' then
  begin
    Name := AstGetField(N, 'id').StringValue;
    for I := 0 to High(Locals.Keys) do
      if Locals.Keys[I] = Name then
        Exit(Locals.Values[I]);
    raise ECodeRuntimeError.Create('NameError',
      Format('name ''%s'' is not defined', [Name]), LineOf(N));
  end;
  if (AstNodeType(N) = 'BinOp') and
    (AstNodeType(AstGetField(N, 'op')) = 'Div') and
    (AstLiteralRepr(AstLiteralEvalNode(AstGetField(N, 'right'))) = '0') then
    raise ECodeRuntimeError.Create('ZeroDivisionError', 'division by zero',
      LineOf(N));
  Result := AstLiteralEvalNode(N);
end;

function TRunner.StrOf(const V: TJsonValue): string;
begin
  if V.Kind = jkString then
    Result := V.StringValue
  else
    Result := AstLiteralRepr(V);
end;

function Truthy(const V: TJsonValue): Boolean;
begin
  case V.Kind of
    jkNull: Result := False;
    jkBool: Result := V.BoolValue;
    jkNumber: Result := V.NumberValue <> 0;
    jkString: Result := V.StringValue <> '';
    jkArray: Result := Length(V.Items) > 0;
  else
    Result := True;
  end;
end;

procedure TRunner.Stmt(const S: TJsonValue; Single: Boolean;
  var Locals: TJsonValue);
var
  K, Name, Text: string;
  V, Exc, Args: TJsonValue;
  I: Integer;
  Found: Boolean;
begin
  K := AstNodeType(S);
  if K = 'Expr' then
  begin
    V := AstGetField(S, 'value');
    if (AstNodeType(V) = 'Call') and
      (AstNodeType(AstGetField(V, 'func')) = 'Name') and
      (AstGetField(AstGetField(V, 'func'), 'id').StringValue = 'print') then
    begin
      Args := AstGetField(V, 'args');
      Text := '';
      for I := 0 to High(Args.Items) do
      begin
        if I > 0 then
          Text := Text + ' ';
        Text := Text + StrOf(Value(Args.Items[I], Locals));
      end;
      Emit(Text + #10);
      Exit;
    end;
    V := Value(V, Locals);
    { sys.displayhook }
    if Single and (V.Kind <> jkNull) then
      Emit(AstLiteralRepr(V) + #10);
  end
  else if K = 'Assign' then
  begin
    V := Value(AstGetField(S, 'value'), Locals);
    Name := AstGetField(AstGetField(S, 'targets').Items[0], 'id').StringValue;
    Found := False;
    for I := 0 to High(Locals.Keys) do
      if Locals.Keys[I] = Name then
      begin
        Locals.Values[I] := V;
        Found := True;
      end;
    if not Found then
    begin
      SetLength(Locals.Keys, Length(Locals.Keys) + 1);
      SetLength(Locals.Values, Length(Locals.Values) + 1);
      Locals.Keys[High(Locals.Keys)] := Name;
      Locals.Values[High(Locals.Values)] := V;
    end;
  end
  else if K = 'Raise' then
  begin
    Exc := AstGetField(S, 'exc');
    Text := '';
    if AstNodeType(Exc) = 'Call' then
    begin
      Text := AstGetField(AstGetField(Exc, 'args').Items[0],
        'value').StringValue;
      Exc := AstGetField(Exc, 'func');
    end;
    Name := AstGetField(Exc, 'id').StringValue;
    if Name = 'SystemExit' then
      raise ECodeSystemExit.Create(Text);
    raise ECodeRuntimeError.Create(Name, Text, LineOf(S));
  end
  else if K = 'If' then
  begin
    if Truthy(Value(AstGetField(S, 'test'), Locals)) then
      Args := AstGetField(S, 'body')
    else
      Args := AstGetField(S, 'orelse');
    for I := 0 to High(Args.Items) do
      Stmt(Args.Items[I], Single, Locals);
  end
  else if K <> 'Pass' then
    raise Exception.Create('the test runs no ' + K);
end;

procedure TRunner.Exec(Code: TCodeObject; var Locals: TJsonValue);
var
  Body: TJsonValue;
  I: Integer;
begin
  Body := AstGetField(Code.Tree, 'body');
  for I := 0 to High(Body.Items) do
    Stmt(Body.Items[I], Code.Mode = 'single', Locals);
end;

function TLines.Read(const Prompt: string): string;
begin
  if Prompt <> '' then
    Out.WriteBuffer(Prompt[1], Length(Prompt));
  if Next > High(Lines) then
    raise EPyEOFError.Create('');
  Result := Lines[Next];
  Inc(Next);
  if Result = '^C' then
    raise ECodeKeyboardInterrupt.Create('');
end;

procedure THook.Hook(Exc: TExcValue);
var
  S: string;
begin
  S := Exc.Text;
  if Exc.IsSyntaxError then
    S := Format('%s (%s, line %d)', [Exc.Msg, Exc.FileName, Exc.LineNo]);
  S := 'hook: ' + Exc.TypeName + ': ' + S + #10;
  Out.WriteBuffer(S[1], Length(S));
end;

function ErrorText(E: Exception): string;
var
  S: ESyntaxError;
begin
  if E is ESyntaxError then
  begin
    S := ESyntaxError(E);
    Result := Format('%s: %s @%d:%d:%d:%d', [Copy(S.ClassName, 2, MaxInt),
      SyntaxErrorStr(S), S.Lineno, S.Offset, S.EndLineno, S.EndOffset]);
  end
  else if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
end;

function CodeText(C: TCodeObject): string;
begin
  if C = nil then
    Exit('None');
  Result := Format('code %d', [C.Flags]);
  C.Free;
end;

function NoneOf(const S: string): string;
begin
  if S = 'None' then
    Result := NoneStr
  else
    Result := S;
end;

{ what is in sys.last_exc }
function LastText: string;
var
  E: TExcValue;
  I: Integer;
begin
  E := Traceback.LastExc;
  if E = nil then
    Exit('none');
  Result := ' ' + E.TypeName + ': ' + E.Text;
  { str() of a SyntaxError has the place too }
  if E.IsSyntaxError then
    Result := Result + ' (' + E.FileName + ', line ' + IntToStr(E.LineNo) +
      ')';
  for I := 0 to High(E.Stack) do
    Result := Result + ' ' + E.Stack[I].FileName + ':' +
      IntToStr(E.Stack[I].LineNo);
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  Out: TStringStream;
  Inp: TStringStream;
  Runner: TRunner;
  Console: TInteractiveConsole;
  Interp: TInteractiveInterpreter;
  CC: TCommandCompiler;
  Lines: TLines;
  Hook: THook;
  Res: string;
  I: Integer;
begin
  Result := '';
  if Verb = 'compile' then
  begin
    Result := CodeText(CompileSource(KitArg(A, 2), '<i>', KitArg(A, 0),
      StrToInt(KitArg(A, 1))));
    { with PyCF_ONLY_AST compile() gives the tree }
    if (StrToInt(KitArg(A, 1)) and PyCF_ONLY_AST) <> 0 then
      Result := 'ast';
    Exit;
  end;
  if Verb = 'command' then
    Exit(CodeText(CompileCommand(KitArg(A, 1), '<i>', KitArg(A, 0))));
  if Verb = 'compiler' then
  begin
    CC := TCommandCompiler.Create;
    try
      Res := '';
      for I := 1 to High(A) do
      begin
        if I > 1 then
          Res := Res + '; ';
        try
          Res := Res + CodeText(CC.Call(A[I], '<i>', A[0]));
        except
          on E: Exception do
            Res := Res + ErrorText(E);
        end;
      end;
      Result := Res + Format(' flags=%d', [CC.Compiler.Flags]);
    finally
      CC.Free;
    end;
    Exit;
  end;
  Out := TStringStream.Create('');
  Runner := TRunner.Create;
  Runner.Out := Out;
  SysStderr := Out;
  try
    if Verb = 'runsource' then
    begin
      Interp := TInteractiveInterpreter.Create;
      try
        Interp.ErrOutput := Out;
        Interp.OnExec := @Runner.Exec;
        if Interp.RunSource(KitArg(A, 1), '<input>', KitArg(A, 0)) then
          Res := 'True'
        else
          Res := 'False';
      finally
        Interp.Free;
      end;
      Exit(Out.DataString + Res);
    end;
    if (Verb = 'console') or (Verb = 'hook') or (Verb = 'last') then
    begin
      Hook := THook.Create;
      Hook.Out := Out;
      Console := TInteractiveConsole.Create;
      if Verb = 'console' then
        Inp := TStringStream.Create(KitArg(A, 2))
      else
      begin
        Inp := TStringStream.Create(KitArg(A, 0));
        if Verb = 'hook' then
          ExceptHook := @Hook.Hook;
        Traceback.LastExc := nil;
      end;
      Res := '';
      try
        Console.Input := Inp;
        Console.Output := Out;
        Console.ErrOutput := Out;
        Console.OnExec := @Runner.Exec;
        try
          if Verb = 'console' then
            Console.Interact(NoneOf(KitArg(A, 0)), NoneOf(KitArg(A, 1)))
          else
            Console.Interact('', '');
        except
          on E: ECodeSystemExit do
            Res := 'SystemExit: ' + E.Message;
        end;
      finally
        ExceptHook := nil;
        Console.Free;
        Inp.Free;
        Hook.Free;
      end;
      if Verb = 'last' then
        Res := LastText;
      Exit(Out.DataString + Res);
    end;
    if Verb = 'interact' then
    begin
      Lines := TLines.Create;
      try
        Lines.Out := Out;
        if KitArg(A, 0) <> '' then
          Lines.Lines := KitArg(A, 0).Split([#10]);
        DefaultExec := @Runner.Exec;
        Interact('', @Lines.Read, '');
      finally
        DefaultExec := nil;
        Lines.Free;
      end;
      Exit(Out.DataString);
    end;
    raise Exception.Create('unknown verb ' + Verb);
  finally
    SysStderr := nil;
    Runner.Free;
    Out.Free;
  end;
end;

{ what the goldens cannot show: the banner names this build's version }
procedure TestBanner;
var
  Out, Inp: TStringStream;
  Console: TInteractiveConsole;
begin
  Out := TStringStream.Create('');
  Inp := TStringStream.Create('');
  Console := TInteractiveConsole.Create;
  try
    Console.Input := Inp;
    Console.Output := Out;
    Console.ErrOutput := Out;
    Console.Interact;
    Check(Out.DataString = 'Python ' + SysVersion + ' on ' + SysPlatform +
      #10'Type "help", "copyright", "credits" or "license" for more ' +
      'information.'#10'(InteractiveConsole)'#10'>>> '#10 +
      'now exiting InteractiveConsole...'#10, 'banner None');
    Check(SysPs1 = '>>> ', 'sys.ps1');
    Check(SysPs2 = '... ', 'sys.ps2');
  finally
    Console.Free;
    Inp.Free;
    Out.Free;
  end;
end;

{ Compile keeps the __future__ features it has seen }
procedure TestCompile;
var
  C: TCompile;
begin
  C := TCompile.Create;
  try
    Check(C.Flags = PyCF_DONT_IMPLY_DEDENT or PyCF_ALLOW_INCOMPLETE_INPUT,
      'Compile.flags');
    C.Call('from __future__ import annotations', '<i>', 'exec').Free;
    Check(C.Flags = PyCF_DONT_IMPLY_DEDENT or PyCF_ALLOW_INCOMPLETE_INPUT or
      CO_FUTURE_ANNOTATIONS, 'Compile.flags after annotations');
  finally
    C.Free;
  end;
end;

{ compile() of a program: 'ok' or the error, then the warnings }
function Compiled(const Source: string; Action: TWarnAction): string;
var
  Log: TCatchWarnings;
  Rec: TWarningRecord;
  I: Integer;
begin
  Log := TCatchWarnings.Create(Warnings.DefaultWarnings, True);
  try
    Log.Enter;
    Warnings.DefaultWarnings.SimpleFilter(waIgnore);
    Warnings.DefaultWarnings.SimpleFilter(Action, ESyntaxWarning);
    try
      Code.CompileSource(Source, '<c>', 'exec').Free;
      Result := 'ok';
    except
      on E: ESyntaxError do
        Result := Format('%s %d %d %d %d', [E.Msg, E.Lineno, E.Offset,
          E.EndLineno, E.EndOffset]);
      on E: EPyError do
        Result := E.PyName + ': ' + E.Message;
    end;
    for I := 0 to Log.RecordCount - 1 do
    begin
      Rec := Log.GetRecord(I);
      Result := Result + Format(' [%d %s]', [Rec.Lineno, Rec.Message]);
    end;
    Log.Exit(ContextLib.EmptyExcInfo);
  finally
    Log.Free;
  end;
end;

procedure TestErrorsAndWarnings;
var
  I: Integer;
  Got, Want: string;
begin
  for I := 0 to High(COMPILES) do
  begin
    Got := Compiled(COMPILES[I, 0], waAlways);
    Check(Got = COMPILES[I, 1], COMPILES[I, 0] + #10'always: ' + Got +
      #10'wanted: ' + COMPILES[I, 1]);
    Want := COMPILES[I, 2];
    if Want = '=' then
      Want := COMPILES[I, 1];
    Got := Compiled(COMPILES[I, 0], waError);
    Check(Got = Want, COMPILES[I, 0] + #10'error: ' + Got +
      #10'wanted: ' + Want);
  end;
end;

{ the trial runs of compile_command give no warnings }
procedure TestQuietCommand;
var
  Log: TCatchWarnings;
begin
  Log := TCatchWarnings.Create(Warnings.DefaultWarnings, True);
  try
    Log.Enter;
    Warnings.DefaultWarnings.SimpleFilter(waAlways);
    Code.CompileCommand('1 is 1').Free;
    Check(Log.RecordCount = 1, 'one warning for a whole command');
    Code.CompileCommand('if 1 is 1:').Free;
    Check(Log.RecordCount = 1, 'no warning for a part of a command');
    Log.Exit(ContextLib.EmptyExcInfo);
  finally
    Log.Free;
  end;
end;

begin
  TestBanner;
  TestCompile;
  TestErrorsAndWarnings;
  TestQuietCommand;
  KitRun(STEPS, @Step, @ErrorText);
  Inc(PassCount, TestKit.PassCount);
  Inc(FailCount, TestKit.FailCount);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
