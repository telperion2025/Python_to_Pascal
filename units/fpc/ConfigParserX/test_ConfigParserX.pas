program test_ConfigParserX;

{ Console test runner for ConfigParserX. Expected values from
  real CPython 3.12 configparser (probed 2026-12-11).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, ConfigParserX;

var
  CP, C2, C3, C4: TConfigParser;
  Names, Keys, Vals, ReadList: TStringArray;
  EMsg: string;
  Caught: Boolean;
  TmpPath: string;
  FS: TFileStream;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

begin
  { basic parse }
  CP := TConfigParser.Create;
  CP.ReadString('[s]' + #10 +
    'a = 1' + #10 +
    'b: two' + #10 +
    '# comment' + #10 +
    '; semi' + #10 +
    'key with spaces = v' + #10 +
    'multi = line1' + #10 +
    '    line2' + #10 +
    #9 + 'line3' + #10 +
    'empty =' + #10);
  CP.Sections(Names);
  CheckStrArray(['s'], Names, 'sections golden');
  CP.Options('s', Names);
  CheckStrArray(['a', 'b', 'key with spaces', 'multi', 'empty'],
    Names, 'options golden');
  CheckStr('1', CP.Get('s', 'a'), 'get = golden');
  CheckStr('two', CP.Get('s', 'b'), 'get : golden');
  CheckStr('line1' + #10 + 'line2' + #10 + 'line3',
    CP.Get('s', 'multi'), 'multiline golden');
  CheckStr('', CP.Get('s', 'empty'), 'empty value golden');
  CheckStr('1', CP.Get('s', 'A'), 'option case-insens golden');

  ResetCatch;
  try CP.Get('s', 'zz');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ENoOptionError:No option ''zz'' in section: ''s''', EMsg,
    'no option msg golden');
  ResetCatch;
  try CP.Get('nope', 'x');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ENoSectionError:No section: ''nope''', EMsg,
    'no section msg golden');
  CheckStr('FB', CP.GetFallback('s', 'zz', 'FB'),
    'fallback missing opt golden');
  CheckStr('FB', CP.GetFallback('nope', 'x', 'FB'),
    'fallback missing sect golden');
  Check(not CP.HasOption('nope', 'x'), 'has_option missing sect golden');
  ResetCatch;
  try CP.Options('nope', Names);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ENoSectionError:No section: ''nope''', EMsg,
    'options missing sect msg golden');
  CP.Free;

  { typed getters }
  C2 := TConfigParser.Create;
  C2.ReadString('[s]' + #10 + 'i = 42' + #10 + 'f = 1.5' + #10 +
    'b = yes' + #10 + 'b2 = Off' + #10 + 'bad = maybe' + #10);
  CheckInt64(42, C2.GetInt('s', 'i'), 'getint golden');
  Check(Abs(C2.GetFloat('s', 'f') - 1.5) < 1e-12, 'getfloat golden');
  Check(C2.GetBoolean('s', 'b'), 'getboolean yes golden');
  Check(not C2.GetBoolean('s', 'b2'), 'getboolean Off golden');
  ResetCatch;
  try C2.GetBoolean('s', 'bad');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Not a boolean: maybe', EMsg, 'getboolean bad msg golden');
  ResetCatch;
  try C2.GetInt('s', 'f');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('invalid literal for int() with base 10: ''1.5''', EMsg,
    'getint bad msg golden');
  CheckInt64(7, C2.GetIntFallback('s', 'zz', 7),
    'getint fallback golden');
  C2.Free;

  { defaults + basic interpolation }
  C3 := TConfigParser.Create;
  C3.ReadString('[DEFAULT]' + #10 +
    'base = hello' + #10 +
    'greeting = %(base)s world' + #10 +
    '[s]' + #10 +
    'name = bob' + #10 +
    'msg = %(greeting)s, %(name)s!' + #10 +
    'pct = 100%%' + #10);
  CheckStr('hello world, bob!', C3.Get('s', 'msg'),
    'interp basic golden');
  CheckStr('hello world', C3.Get('s', 'greeting'),
    'interp default chain golden');
  CheckStr('100%', C3.Get('s', 'pct'), 'interp percent escape golden');
  C3.Options('s', Names);
  CheckStrArray(['name', 'msg', 'pct', 'base', 'greeting'], Names,
    'options includes defaults golden');
  C3.ItemsSection('s', Keys, Vals);
  CheckStr('hello world, bob!', Vals[1], 'items interpolated golden');
  Check(not C3.HasSection('DEFAULT'), 'has_section DEFAULT false golden');
  C3.Defaults(Keys, Vals);
  CheckStrArray(['base', 'greeting'], Keys, 'defaults keys golden');
  CheckStr('%(base)s world', Vals[1], 'defaults raw golden');
  C3.Free;

  { interpolation errors }
  CP := TConfigParser.Create;
  CP.ReadString('[s]' + #10 + 'ref = %(missing)s' + #10 +
    'badpct = 100%' + #10 + 'badref = %(unclosed' + #10);
  ResetCatch;
  try CP.Get('s', 'ref');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Bad value substitution: option ''ref'' in section ''s'' contains an interpolation key ''missing'' which is not a valid option name. Raw value: ''%(missing)s''',
    EMsg, 'interp missing msg golden');
  ResetCatch;
  try CP.Get('s', 'badpct');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('''%'' must be followed by ''%'' or ''('', found: ''%''', EMsg,
    'interp bare percent msg golden');
  ResetCatch;
  try CP.Get('s', 'badref');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('bad interpolation variable reference ''%(unclosed''', EMsg,
    'interp bad ref msg golden');
  CP.Free;

  CP := TConfigParser.Create;
  CP.ReadString('[s]' + #10 + 'a = %(b)s' + #10 + 'b = %(a)s' + #10);
  ResetCatch;
  try CP.Get('s', 'a');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EInterpolationDepthError:Recursion limit exceeded in value substitution: option ''a'' in section ''s'' contains an interpolation key which cannot be substituted in 10 steps. Raw value: ''%(b)s''',
    EMsg, 'interp depth msg golden');
  CP.Free;

  { extended interpolation }
  C4 := TConfigParser.Create(ciExtended);
  C4.ReadString('[s]' + #10 + 'x = 5' + #10 + 'y = ${x}0' + #10 +
    'z = ${s:x}' + #10 + 'w = $$5' + #10 + 'v = ${missing}' + #10 +
    'u = ${s:missing:def}' + #10);
  CheckStr('50', C4.Get('s', 'y'), 'ext y golden');
  CheckStr('5', C4.Get('s', 'z'), 'ext z golden');
  CheckStr('$5', C4.Get('s', 'w'), 'ext dollar escape golden');
  ResetCatch;
  try C4.Get('s', 'v');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Bad value substitution: option ''v'' in section ''s'' contains an interpolation key ''missing'' which is not a valid option name. Raw value: ''${missing}''',
    EMsg, 'ext missing msg golden');
  ResetCatch;
  try C4.Get('s', 'u');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('More than one '':'' found: ''''', EMsg,
    'ext multi-colon msg golden');
  C4.Free;

  { parse errors }
  ResetCatch;
  try
    CP := TConfigParser.Create;
    CP.ReadString('a = 1' + #10);
    CP.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EMissingSectionHeaderError:File contains no section headers.' + #10 +
    'file: ''<string>'', line: 1' + #10 + '''a = 1\n''',
    EMsg, 'no header msg golden');

  ResetCatch;
  try
    CP := TConfigParser.Create;
    CP.ReadString('[s]' + #10 + 'a=1' + #10 + '[s]' + #10 + 'b=2' + #10);
    CP.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EDuplicateSectionError:While reading from ''<string>'' [line  3]: section ''s'' already exists',
    EMsg, 'dup section msg golden');

  ResetCatch;
  try
    CP := TConfigParser.Create;
    CP.ReadString('[s]' + #10 + 'a=1' + #10 + 'a=2' + #10);
    CP.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EDuplicateOptionError:While reading from ''<string>'' [line  3]: option ''a'' in section ''s'' already exists',
    EMsg, 'dup option msg golden');

  CP := TConfigParser.Create;
  CP.StrictMode := False;
  CP.ReadString('[s]' + #10 + 'a=1' + #10 + 'a=2' + #10);
  CheckStr('2', CP.Get('s', 'a'), 'nonstrict dup last wins golden');
  CP.Free;

  ResetCatch;
  try
    CP := TConfigParser.Create;
    CP.ReadString('[s]' + #10 + 'keyonly' + #10);
    CP.Free;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EParsingError:Source contains parsing errors: ''<string>''' + #10 +
    #9 + '[line  2]: ''keyonly\n''', EMsg, 'parsing error msg golden');

  { inline comments }
  CP := TConfigParser.Create;
  CP.ReadString('[s]' + #10 + 'a = 1 ; comment' + #10 +
    'b = x # hash' + #10);
  CheckStr('1 ; comment', CP.Get('s', 'a'), 'inline kept default golden');
  CheckStr('x # hash', CP.Get('s', 'b'), 'inline hash kept golden');
  CP.Free;
  CP := TConfigParser.Create;
  CP.InlineCommentPrefixes := ';';
  CP.ReadString('[s]' + #10 + 'a = 1 ; comment' + #10 +
    'b = x;y' + #10);
  CheckStr('1', CP.Get('s', 'a'), 'inline stripped golden');
  CheckStr('x;y', CP.Get('s', 'b'), 'inline nospace kept golden');
  CP.Free;

  { write format }
  CP := TConfigParser.Create;
  CP.ReadString('[s1]' + #10 + 'a = 1' + #10 + 'multi = l1' + #10 +
    '    l2' + #10 + '[s2]' + #10 + 'b = two' + #10);
  CheckStr('[s1]' + #10 + 'a = 1' + #10 + 'multi = l1' + #10 + #9 + 'l2' + #10 +
    #10 + '[s2]' + #10 + 'b = two' + #10 + #10,
    CP.WriteToString, 'write format golden');

  { mutation API }
  ResetCatch;
  try CP.AddSection('s1');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Section ''s1'' already exists', EMsg,
    'add existing section msg golden');
  ResetCatch;
  try CP.AddSection('DEFAULT');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Invalid section name: ''DEFAULT''', EMsg,
    'add DEFAULT msg golden');
  ResetCatch;
  try CP.SetValue('nope', 'x', '1');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('No section: ''nope''', EMsg, 'set missing section msg golden');
  CP.SetValue('s1', 'NewKey', 'v');
  CheckStr('v', CP.Get('s1', 'newkey'), 'set/get case golden');
  CP.SetValue('DEFAULT', 'd', '9');
  CheckStr('9', CP.Get('s2', 'd'), 'set DEFAULT visible golden');
  Check(CP.RemoveOption('s1', 'a'), 'remove option golden');
  Check(CP.RemoveSection('s2'), 'remove section golden');
  Check(not CP.RemoveSection('s2'), 'remove section again golden');
  CP.Free;

  { set() interpolation validation }
  CP := TConfigParser.Create;
  ResetCatch;
  try
    CP.AddSection('s');
    CP.SetValue('s', 'x', '100%');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('invalid interpolation syntax', EMsg) = 1,
    'set bad interpolation golden');
  CP.Free;

  { read files }
  TmpPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_configparser_test.ini';
  FS := TFileStream.Create(TmpPath, fmCreate);
  try
    EMsg := '[fromfile]' + #10 + 'v = 7' + #10;
    FS.WriteBuffer(EMsg[1], Length(EMsg));
  finally
    FS.Free;
  end;
  CP := TConfigParser.Create;
  ReadList := CP.ReadFiles([TmpPath, '/nope/missing.ini']);
  CheckStrArray([TmpPath], ReadList, 'read files list golden');
  CheckStr('7', CP.Get('fromfile', 'v'), 'read file value golden');
  CP.Free;
  DeleteFile(TmpPath);
  CP := TConfigParser.Create;
  ReadList := CP.ReadFiles(['/nope/definitely_missing.ini']);
  CheckInt(0, Length(ReadList), 'read missing silent golden');
  CP.Free;

  { read_dict adaptation }
  CP := TConfigParser.Create;
  CP.ReadDictSection('DEFAULT', ['g'], ['hi']);
  CP.ReadDictSection('sect', ['a'], ['1']);
  CheckStr('hi', CP.Get('sect', 'g'), 'read_dict default golden');
  CheckStr('1', CP.Get('sect', 'a'), 'read_dict section golden');
  CP.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
