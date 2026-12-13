program test_Code;

{ Console test runner for Code. Expected values from
  real CPython 3.12 code/codeop probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, Ast, Code;

type
  TRunner = class
    Reran: Integer;
    LastMode: string;
    procedure Run(const C: TJsonValue; const Mode: string);
  end;

procedure TRunner.Run(const C: TJsonValue;
  const Mode: string);
var
  Dump: string;
begin
  Inc(Reran);
  LastMode := Mode;
  Dump := AstDump(C);
  if Pos('op=Div()', Dump) > 0 then
    if Pos('Constant(value=0)', Dump) > 0 then
      raise ECodeRuntimeError.Create(
        'ZeroDivisionError', 'division by zero', 1);
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  ELineno, EOffset: Integer;
  Runner: TRunner;
  OutS, InS: TStringStream;
  Con: TInteractiveConsole;
  Code1: TJsonValue;
  CC: TCommandCompiler;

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

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False;
  EMsg := '';
  EClass := '';
  ELineno := 0;
  EOffset := 0;
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
  if E is ESyntaxError then
  begin
    EMsg := ESyntaxError(E).Msg;
    ELineno := ESyntaxError(E).Lineno;
    EOffset := ESyntaxError(E).Offset;
  end;
end;

procedure CheckErr(const ExpMsg, ExpClass,
  What: string);
begin
  Check(Caught and (EMsg = ExpMsg) and
    (EClass = ExpClass),
    What + Format(
      ' (expected [%s] [%s], got [%s] [%s])',
      [ExpClass, ExpMsg, EClass, EMsg]));
end;

begin
  PassCount := 0;
  FailCount := 0;
  Runner := TRunner.Create;
  Runner.Reran := 0;
  Runner.LastMode := '';

  { compile_command incompleteness (CPython probes) }
  Check(CompileCommand('x = (1,', '<input>', 'exec').Kind = jkNull,
    'incomplete paren comma');
  Check(CompileCommand('x = (1', '<input>', 'exec').Kind = jkNull,
    'incomplete paren');
  Check(CompileCommand('x = [1', '<input>', 'exec').Kind = jkNull,
    'incomplete bracket');
  Check(CompileCommand('x = {1', '<input>', 'exec').Kind = jkNull,
    'incomplete brace');
  Check(CompileCommand('def f():', '<input>', 'exec').Kind = jkNull,
    'incomplete def');
  Check(CompileCommand('def f():' + #10, '<input>',
    'exec').Kind = jkNull, 'incomplete def newline');
  Check(CompileCommand('x = """abc', '<input>',
    'exec').Kind = jkNull, 'incomplete triple string');
  Check(CompileCommand('x = 1 + \' + #10, '<input>',
    'exec').Kind = jkNull, 'incomplete continuation');
  Check(CompileCommand('', '<input>', 'exec').Kind = jkObject,
    'empty compiles');
  Check(CompileCommand('   ', '<input>', 'single').Kind = jkObject,
    'blank single compiles');
  Check(CompileCommand('if x:', '<input>', 'exec').Kind = jkNull,
    'incomplete if');
  Check(CompileCommand('if x:' + #10 + '    pass', '<input>',
    'exec').Kind = jkObject, 'complete if exec');
  Check(CompileCommand('# comment', '<input>',
    'exec').Kind = jkObject, 'comment compiles');
  Check(CompileCommand('f(', '<input>', 'eval').Kind = jkNull,
    'incomplete call eval');

  ResetCatch;
  try
    CompileCommand('x = (1,', '<input>', 'eval');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'invalid syntax') and
    (ELineno = 1) and (EOffset = 3),
    'eval assign syntax error');

  ResetCatch;
  try
    CompileCommand('x = "a', '<input>', 'exec');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and
    (EMsg = 'unterminated string literal (detected at line 1)'),
    'unterminated single string raises');

  ResetCatch;
  try
    CompileCommand('x=1', '<input>', 'bogus');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('compile() mode must be ''exec'', ''eval'' or ''single''',
    'ECodeValueError', 'invalid mode');

  CC := TCommandCompiler.Create;
  Check(CC.Flags = 0, 'compiler flags default');
  Check(CC.Compile('x=1', '<input>', 'exec').Kind = jkObject,
    'command compiler compiles');
  Check(CC.Compile('x = (1,', '<input>',
    'exec').Kind = jkNull, 'command compiler incomplete');

  { interactive push sequence (CPython transcript) }
  OutS := TStringStream.Create('');
  Con := TInteractiveConsole.Create(@Runner.Run, OutS, nil);
  Check(not Con.Push('x = 1'), 'push assign done');
  Check(Runner.Reran = 1, 'runner ran assign');
  Check(Con.Push('def f():'), 'push def more');
  Check(Runner.Reran = 1, 'runner not yet for def');
  Check(Con.Push('    return x'), 'push body more');
  Check(not Con.Push(''), 'push blank finishes');
  Check(Runner.Reran = 2, 'runner ran def');
  Check(Runner.LastMode = 'single', 'runner mode single');
  Check(not Con.Push('1/0'), 'push div0 done');
  CheckStr(
    'Traceback (most recent call last):' + #10 +
    '  File "<console>", line 1, in <module>' + #10 +
    'ZeroDivisionError: division by zero' + #10,
    OutS.DataString, 'runtime traceback transcript');
  OutS.Clear;
  Check(not Con.Push('x = = 1'), 'push syntax error done');
  CheckStr(
    '  File "<console>", line 1' + #10 +
    '    x = = 1' + #10 +
    '        ^' + #10 +
    'SyntaxError: invalid syntax' + #10,
    OutS.DataString, 'syntax error transcript');
  Con.Free;

  { interact transcript }
  OutS.Clear;
  InS := TStringStream.Create(
    'x = 1' + #10 +
    'def f():' + #10 +
    '    return x' + #10 +
    #10 +
    'x = = 1' + #10 +
    '1/0' + #10);
  Con := TInteractiveConsole.Create(@Runner.Run, OutS, InS);
  Con.Interact;
  CheckStr(
    '>>> >>> ... ... >>> ' +
    '  File "<console>", line 1' + #10 +
    '    x = = 1' + #10 +
    '        ^' + #10 +
    'SyntaxError: invalid syntax' + #10 +
    '>>> ' +
    'Traceback (most recent call last):' + #10 +
    '  File "<console>", line 1, in <module>' + #10 +
    'ZeroDivisionError: division by zero' + #10 +
    '>>> ' + #10 +
    'now exiting InteractiveConsole...' + #10,
    OutS.DataString, 'interact transcript');
  Con.Free;
  InS.Free;
  OutS.Free;
  CC.Free;
  Runner.Free;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
