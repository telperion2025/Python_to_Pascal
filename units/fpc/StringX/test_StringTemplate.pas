program test_StringTemplate;

{ Console test runner for StringTemplate, and for Capwords of StringX. The
  cases of string_template_goldens.inc are from real CPython 3.12
  (src/string_template_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, TestKit, StringX, Re, StringTemplate;

{$I string_template_goldens.inc}

var
  Keys, Values: TStringArray;

function MakeTemplate(const Line, Text: string): TPatternTemplate;
var
  A: TStringArray;
begin
  A := Line.Split([#1]);
  Result := TPatternTemplate.Create(Text);
  Result.Delimiter := A[0];
  Result.IdPattern := A[1];
  Result.BraceIdPattern := A[2];
  Result.Flags := StrToInt(A[3]);
  Result.Pattern := A[4];
end;

function Run(T: TTemplate; const Method: string): string;
var
  Name: string;
begin
  try
    case Method of
      'substitute': Result := T.Substitute(Keys, Values);
      'safe_substitute': Result := T.SafeSubstitute(Keys, Values);
      'is_valid':
        if T.IsValid then
          Result := 'True'
        else
          Result := 'False';
      'get_identifiers':
        begin
          Result := 'ids';
          for Name in T.GetIdentifiers do
            Result := Result + #2 + Name;
        end;
    end;
  except
    on E: EStringTemplateKeyError do
      Result := '!KeyError ' + E.KeyName;
    on E: EStringTemplateError do
      Result := '!ValueError ' + E.Message;
  end;
end;

procedure TestCases;
var
  I: Integer;
  A: TStringArray;
  T: TTemplate;
begin
  for I := 0 to High(NAMES) do
  begin
    A := NAMES[I].Split([#1]);
    Keys := Concat(Keys, [A[0]]);
    Values := Concat(Values, [A[1]]);
  end;
  for I := 0 to High(CASES) do
  begin
    A := CASES[I].Split([#1]);
    T := MakeTemplate(CLASSES[StrToInt(A[0])], A[2]);
    CheckStr(A[3], Run(T, A[1]), IntToStr(I) + ' ' + A[1] + ' class ' + A[0]);
    T.Free;
    { the default class without Re }
    if A[0] = '0' then
    begin
      T := TTemplate.Create(A[2]);
      CheckStr(A[3], Run(T, A[1]), IntToStr(I) + ' ' + A[1] + ' TTemplate');
      T.Free;
    end;
  end;
end;

procedure TestWords;
var
  I: Integer;
  A: TStringArray;
begin
  for I := 0 to High(WORDS) do
  begin
    A := WORDS[I].Split([#1]);
    if A[1] = '' then
      CheckStr(A[2], StringX.Capwords(A[0]), 'capwords ' + A[0])
    else
      CheckStr(A[2], StringX.Capwords(A[0], A[1]), 'capwords ' + A[0]);
  end;
end;

procedure TestOthers;
var
  T: TPatternTemplate;
begin
  T := TPatternTemplate.Create('$a %a');
  CheckStr('A1 %a', T.Substitute(Keys, Values), 'the defaults');
  { a change after the first use }
  T.Delimiter := '%';
  CheckStr('$a A1', T.Substitute(Keys, Values), 'another delimiter');
  T.Pattern := '(?P<named>a)';
  try
    T.IsValid;
    Check(False, 'a missing group');
  except
    on E: EPyIndexError do
      CheckStr('no such group', E.Message, 'a missing group');
  end;
  T.Pattern := '(';
  try
    T.IsValid;
    Check(False, 'a wrong pattern');
  except
    on EReError do
      Check(True, 'a wrong pattern');
  end;
  T.Free;
end;

begin
  TestCases;
  TestWords;
  TestOthers;
  Halt(TestFinish);
end.
