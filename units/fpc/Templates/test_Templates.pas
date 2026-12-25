program test_Templates;

{ Console test runner for Templates. What the templates should give was
  recorded from jinja2 (src/templates_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Json, Templates;

type
  TCase = record
    { ' ' no option, t TrimBlocks, l LstripBlocks, b both, k
      KeepTrailingNewline, s StrictUndefined, e AutoEscape }
    Option: Char;
    Source: string;
    { #0 and a word for an error }
    Want: string;
  end;

{$I templates_goldens.inc}

var
  Values: TJsonValue;

function NewEnv(Option: Char): TTemplateEnv;
var
  I: Integer;
begin
  Result := TTemplateEnv.Create;
  Result.TrimBlocks := Option in ['t', 'b'];
  Result.LstripBlocks := Option in ['l', 'b'];
  Result.KeepTrailingNewline := Option = 'k';
  Result.StrictUndefined := Option = 's';
  Result.AutoEscape := Option = 'e';
  for I := 0 to High(FILES) do
    Result.AddTemplate(FILES[I, 0], FILES[I, 1]);
end;

{ the text, or #0 and the kind of the error }
function Outcome(Env: TTemplateEnv; const Source: string): string;
begin
  try
    Result := Env.RenderText(Source, Values);
  except
    on E: ETemplateSyntax do
      Result := #0'syntax';
    on E: ETemplateNotFound do
      Result := #0'notfound';
    on E: EUndefined do
      Result := #0'undefined';
    on E: ETemplateError do
      Result := #0'error';
  end;
end;

procedure TestGoldens;
var
  I: Integer;
  Env: TTemplateEnv;
begin
  for I := 0 to High(CASES) do
  begin
    Env := NewEnv(CASES[I].Option);
    TestKit.CheckStr(CASES[I].Want, Outcome(Env, CASES[I].Source),
      CASES[I].Option + CASES[I].Source);
    Env.Free;
  end;
end;

function Quoted(const Args: TTemplateArgs): TJsonValue;
begin
  Result := Json.JsonString(Args.Text(1, 'mark', '"') +
    Templates.TextOf(Args.Values[0]) + Args.Text(1, 'mark', '"'));
end;

function IsPrivate(const Args: TTemplateArgs): Boolean;
begin
  Result := Copy(Args.Text(0, 'ip', ''), 1, 3) = '10.';
end;

procedure TestOwn;
var
  Env: TTemplateEnv;
  T: TTemplate;
begin
  Env := NewEnv(' ');
  Env.AddFilter('quoted', @Quoted);
  Env.AddTest('private', @IsPrivate);
  Env.SetGlobal('company', Json.JsonString('ACME'));
  TestKit.CheckStr('"core-1" *7* ACME 2', Env.RenderText('{{ name|quoted }}' +
    ' {{ n | quoted(mark="*") }} {{ company }} {{ interfaces | ' +
    'selectattr("ip", "private") | list | length }}', Values), 'own');
  { data comes before globals }
  TestKit.CheckStr('mine', Env.RenderText('{{ company }}', Json.JsonParse(
    '{"company": "mine"}')), 'global');
  { a template can be used again, and what it sets is gone }
  T := Env.FromText('{{ a is defined }}{% set a = 1 %}{{ a }}');
  TestKit.CheckStr('False1', T.Render(Values), 'once');
  TestKit.CheckStr('False1', T.Render(Values), 'twice');
  T.Free;
  { a new source for an old name }
  Env.AddTemplate('x', 'one');
  TestKit.CheckStr('one', Env.Render('x', Values), 'before');
  Env.AddTemplate('x', 'two');
  TestKit.CheckStr('two', Env.Render('x', Values), 'after');
  Env.Free;
  TestKit.CheckStr('a 1', Templates.RenderTemplate('a {{ b }}',
    Json.JsonParse('{"b": 1}')), 'RenderTemplate');
  TestKit.CheckStr('&lt;<', Templates.TextOf(Templates.SafeText('&lt;<')),
    'SafeText');
  TestKit.Check(not Templates.IsUndefined(Json.JsonNull), 'None is defined');
end;

procedure TestErrors;
var
  Env: TTemplateEnv;
  Got: string;
begin
  Env := NewEnv(' ');
  Env.AddTemplate('bad', 'a'#10'{# x'#10' #}{% raw %}'#10'{% endraw %}'#10 +
    '{{ "'#10'" }}{% nope %}');
  Got := '';
  try
    Env.Render('bad', Values);
  except
    on E: ETemplateSyntax do
      Got := E.TemplateName + ' ' + IntToStr(E.Line) + ' ' + E.Message;
  end;
  TestKit.CheckStr('bad 6 Encountered unknown tag ''nope''. (line 6)', Got,
    'line');
  Got := '';
  try
    Env.RenderText('{{ d.nope.more }}', Values);
  except
    on E: EUndefined do
      Got := E.Message;
  end;
  TestKit.CheckStr('''dict object'' has no attribute ''nope''', Got,
    'attribute');
  TestKit.CheckStr(#0'error', Outcome(Env, '{{ n | nofilter }}'), 'filter');
  TestKit.CheckStr(#0'error', Outcome(Env, '{{ n is notest }}'), 'test');
  { these would not end }
  Env.AddTemplate('self', '{% include "self" %}');
  TestKit.CheckStr(#0'error', Outcome(Env, '{% include "self" %}'),
    'includes itself');
  TestKit.CheckStr(#0'error', Outcome(Env, '{% macro f() %}{{ f() }}' +
    '{% endmacro %}{{ f() }}'), 'calls itself');
  TestKit.CheckStr(#0'error', Outcome(Env, '{{ range(1000000000) }}'),
    'long range');
  Env.Free;
end;

procedure TestFiles;
var
  Env: TTemplateEnv;
  Dir, Got: string;

  procedure Save(const Name, Text: string);
  var
    F: TFileStream;
  begin
    F := TFileStream.Create(Dir + PathDelim + Name, fmCreate);
    F.WriteBuffer(Text[1], Length(Text));
    F.Free;
  end;

begin
  Dir := GetTempDir(False) + 'templates_' + IntToStr(GetProcessID);
  ForceDirectories(Dir + PathDelim + 'sub');
  Save('main.j2', '{% include "sub/part.j2" %} {{ n }}');
  Save('sub' + PathDelim + 'part.j2', 'part');
  Env := TTemplateEnv.Create;
  Env.Directory := Dir + PathDelim + 'sub';
  Got := 'found';
  try
    Env.Render('../main.j2', Values);
  except
    on ETemplateNotFound do
      Got := 'not found';
  end;
  TestKit.CheckStr('not found', Got, 'outside of the directory');
  Env.Directory := Dir;
  TestKit.CheckStr('part 7', Env.Render('main.j2', Values), 'files');
  Env.Free;
  DeleteFile(Dir + PathDelim + 'main.j2');
  DeleteFile(Dir + PathDelim + 'sub' + PathDelim + 'part.j2');
  RemoveDir(Dir + PathDelim + 'sub');
  RemoveDir(Dir);
end;

begin
  Values := Json.JsonParse(DATA);
  TestGoldens;
  TestOwn;
  TestErrors;
  TestFiles;
  Halt(TestKit.TestFinish);
end.
