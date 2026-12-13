program test_Importlib;

{ Console test runner for Importlib. Expected values from
  real CPython 3.12 importlib probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, Tempfile, Importlib;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Root: string;
  S: TImpModuleSpec;
  SrcText: string;
  ModRec: TJsonValue;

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
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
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

function StrBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

procedure WriteTextFile(const Path, Content: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Length(Content) > 0 then
      FS.Write(Content[1], Length(Content));
  finally
    FS.Free;
  end;
end;

function J(const Path: string): string;
begin
  Result := Root + '/' + Path;
end;

begin
  PassCount := 0;
  FailCount := 0;
  Root := Mkdtemp('', 'imp_test_');
  ForceDirectories(J('pkg/sub'));
  ForceDirectories(J('ns/part'));
  WriteTextFile(J('mod.py'), 'X = 1' + #10);
  WriteTextFile(J('pkg/__init__.py'), '');
  WriteTextFile(J('pkg/core.py'), 'Y = 2' + #10);
  WriteTextFile(J('pkg/sub/__init__.py'), '');
  WriteTextFile(J('ns/part/__init__.py'), '');

  S := FindSpec('mod', [Root]);
  Check(S.Found, 'mod found');
  CheckStr(J('mod.py'), S.Origin, 'mod origin');
  CheckStr('source', S.LoaderKind, 'mod loader');
  CheckStr('', S.Parent, 'mod parent empty');
  CheckStr(J('__pycache__/mod.cpython-312.pyc'), S.Cached,
    'mod cached');
  Check(not S.HasSearchLocations, 'mod not package');

  S := FindSpec('pkg', [Root]);
  CheckStr(J('pkg/__init__.py'), S.Origin, 'pkg origin');
  CheckStr('pkg', S.Parent, 'pkg parent self');
  Check(S.HasSearchLocations and
    (S.SearchLocations[0] = J('pkg')), 'pkg locations');

  S := FindSpec('pkg.core', [Root]);
  CheckStr(J('pkg/core.py'), S.Origin, 'pkg.core origin');
  CheckStr('pkg', S.Parent, 'pkg.core parent');

  S := FindSpec('pkg.sub', [Root]);
  CheckStr(J('pkg/sub/__init__.py'), S.Origin,
    'pkg.sub origin');
  CheckStr('pkg.sub', S.Parent, 'pkg.sub parent self');

  S := FindSpec('ns', [Root]);
  Check(S.Found, 'ns found');
  CheckStr('namespace', S.LoaderKind, 'ns loader');
  Check(not S.HasOrigin, 'ns no origin');
  Check(S.HasSearchLocations and
    (S.SearchLocations[0] = J('ns')), 'ns locations');

  S := FindSpec('ns.part', [Root]);
  CheckStr(J('ns/part/__init__.py'), S.Origin,
    'ns.part origin');

  S := FindSpec('nope', [Root]);
  Check(not S.Found, 'nope not found');

  ResetCatch;
  try
    FindSpec('mod.sub', [Root]);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('__path__ attribute not found on ''mod'' while ' +
    'trying to find ''mod.sub''',
    'EImportModuleNotFound', 'not a package error');

  ResetCatch;
  try
    FindSpec('nope.sub', [Root]);
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('No module named ''nope''',
    'EImportModuleNotFound', 'missing parent error');

  S := SpecFromFileLocation('m', '/x/y.txt', nil, False);
  Check(not S.Found, 'spec txt none');
  S := SpecFromFileLocation('m', '/x/y', nil, False);
  Check(not S.Found, 'spec no suffix none');
  S := SpecFromFileLocation('m', '/x/y.py',
    ['/x/pkg'], True);
  CheckStr('/x/y.py', S.Origin, 'spec py origin');
  CheckStr('source', S.LoaderKind, 'spec py loader');
  CheckStr('/x/__pycache__/y.cpython-312.pyc', S.Cached,
    'spec py cached');
  CheckStr('m', S.Parent, 'spec py parent self (package)');
  S := SpecFromFileLocation('m', '/x/y.pyc', nil, False);
  CheckStr('sourceless', S.LoaderKind, 'spec pyc loader');
  CheckStr('/x/y.pyc', S.Cached, 'spec pyc cached=origin');
  CheckStr('', S.Parent, 'spec pyc parent empty');
  S := SpecFromFileLocation('pkg.sub', '/x/y.py',
    nil, False);
  CheckStr('pkg', S.Parent, 'spec dotted parent');

  CheckStr('/tmp/pkg/__pycache__/core.cpython-312.pyc',
    CacheFromSource('/tmp/pkg/core.py'), 'cache default');
  CheckStr('/tmp/pkg/__pycache__/core.cpython-312.pyc',
    CacheFromSource('/tmp/pkg/core.py', 1), 'cache debug true');
  CheckStr('/tmp/pkg/__pycache__/core.cpython-312.opt-1.pyc',
    CacheFromSource('/tmp/pkg/core.py', 0), 'cache debug false');
  CheckStr('/tmp/pkg/__pycache__/core.cpython-312.opt-0.pyc',
    CacheFromSource('/tmp/pkg/core.py', -1, '0'), 'cache opt0');
  CheckStr('/tmp/pkg/__pycache__/core.cpython-312.opt-2.pyc',
    CacheFromSource('/tmp/pkg/core.py', -1, '2'), 'cache opt2');
  CheckStr('/tmp/pkg/core.py',
    SourceFromCache(
      '/tmp/pkg/__pycache__/core.cpython-312.opt-1.pyc'),
    'from cache opt1');
  ResetCatch;
  try
    SourceFromCache('/tmp/pkg/__pycache__/core.pyc');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('expected only 2 or 3 dots in ''core.pyc''',
    'EImportLibValueError', 'from cache legacy dots');
  ResetCatch;
  try
    SourceFromCache('/x/y.pyc');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('__pycache__ not bottom-level directory in ''/x/y.pyc''',
    'EImportLibValueError', 'from cache not pycache');

  CheckStr('pkg.core', ResolveName('.core', 'pkg'),
    'resolve dot');
  CheckStr('pkg.sub', ResolveName('..sub', 'pkg.core'),
    'resolve dotdot');
  CheckStr('plain', ResolveName('plain', 'pkg'),
    'resolve plain');
  ResetCatch;
  try
    ResolveName('.x', '');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('no package specified for ''.x'' (required for ' +
    'relative module names)',
    'EImportLibError', 'resolve no package');
  ResetCatch;
  try
    ResolveName('...x', 'pkg');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('attempted relative import beyond top-level package',
    'EImportLibError', 'resolve beyond top');

  CheckStr('x=1' + #10,
    DecodeSource([Byte($EF), Byte($BB), Byte($BF),
      Byte(Ord('x')), Byte(Ord('=')), Byte(Ord('1')),
      Byte(10)]),
    'decode bom');
  ResetCatch;
  try
    { coding: bogus-enc }
    DecodeSource(
      StrBytes('# coding: bogus-enc' + #10 + 'x=1' + #10));
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('unknown encoding: bogus-enc',
    'EImportSyntaxError', 'decode unknown encoding');

  S := FindSpec('mod', [Root]);
  Check(TryGetSource(S, SrcText) and
    (SrcText = 'X = 1' + #10), 'get source mod');
  S := FindSpec('ns', [Root]);
  Check(not TryGetSource(S, SrcText), 'namespace no source');
  ModRec := ModuleFromSpec(FindSpec('pkg.core', [Root]));
  CheckStr('pkg.core',
    JsonGet(ModRec, '__name__').StringValue, 'module name');
  CheckStr(J('pkg/core.py'),
    JsonGet(ModRec, '__file__').StringValue, 'module file');
  CheckStr('pkg',
    JsonGet(ModRec, '__package__').StringValue,
    'module package');

  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
