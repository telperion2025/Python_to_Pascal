program test_GetOptX;

{ Console test runner for GetOptX. The answers of getopt_goldens.inc come
  from CPython 3.12.13 (src/getopt_goldens.py). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, Json, GetOptX;

{$I getopt_goldens.inc}

function Strings(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result[I] := V.Items[I].StringValue;
end;

function StringList(const A: array of string): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(A));
  for I := 0 to High(A) do
    Result.Items[I] := Json.JsonString(A[I]);
end;

function RunCase(const C: string): string;
var
  J, Pairs: TJsonValue;
  Opts: TOptPairArray;
  Rest: TStringArray;
  I: Integer;
begin
  J := Json.JsonParse(C);
  try
    if J.Items[0].BoolValue then
      Opts := GetOptX.GnuGetOpt(Strings(J.Items[1]), J.Items[2].StringValue,
        Strings(J.Items[3]), Rest)
    else
      Opts := GetOptX.GetOpt(Strings(J.Items[1]), J.Items[2].StringValue,
        Strings(J.Items[3]), Rest);
  except
    on E: EGetoptError do
      Exit(Json.JsonDump(StringList(['E', E.Message, E.Opt])));
  end;
  Pairs := Json.JsonArray([]);
  SetLength(Pairs.Items, Length(Opts));
  for I := 0 to High(Opts) do
    Pairs.Items[I] := StringList([Opts[I].Name, Opts[I].Value]);
  Result := Json.JsonDump(Json.JsonArray([Pairs, StringList(Rest)]));
end;

var
  I: Integer;
begin
  for I := 0 to GetoptCount - 1 do
    TestKit.CheckStr(GetoptExpected[I], RunCase(GetoptCases[I]),
      GetoptCases[I]);
  Halt(TestKit.TestFinish);
end.
