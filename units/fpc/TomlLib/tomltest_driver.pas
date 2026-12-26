program tomltest_driver;

{ toml-test decoder driver: reads TOML from stdin, writes toml-test
  tagged JSON to stdout; exits non-zero on parse error.
  Used by src/run_toml_test.py (official BurntSushi toml-test suite).
  Not a unit test runner (does not match test_*.pas). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Math, PyTypes, Json, TomlLib;

{ all of standard input, as bytes }
function ReadStdinAll: string;
var
  Stream: THandleStream;
  Buf: array[0..8191] of Byte;
  Chunk: string;
  N: Integer;
begin
  Result := '';
  Stream := THandleStream.Create(0);
  try
    repeat
      N := Stream.Read(Buf, SizeOf(Buf));
      if N > 0 then
      begin
        SetLength(Chunk, N);
        Move(Buf[0], Chunk[1], N);
        Result := Result + Chunk;
      end;
    until N <= 0;
  finally
    Stream.Free;
  end;
end;

{ the form that the test suite wants: a type and a text }
function Tagged(const Typ, Val: string): TJsonValue;
begin
  Result := JsonObject(['type', 'value'],
    [JsonString(Typ), JsonString(Val)]);
end;

{ the type is seen from the text }
function EncodeDatetime(const S: string): TJsonValue;
var
  TPos, I: Integer;
  Typ: string;
begin
  TPos := Pos('T', S);
  if TPos > 0 then
  begin
    Typ := 'datetime-local';
    { an offset after the time makes it a full date and time }
    for I := TPos to Length(S) do
      if S[I] in ['Z', '+', '-'] then
      begin
        Typ := 'datetime';
        Break;
      end;
    Result := Tagged(Typ, S);
  end
  else if Length(S) = 10 then
    Result := Tagged('date-local', S)
  else
    Result := Tagged('time-local', S);
end;

{ the value and all below it }
function EncodeValue(const V: TTomlValue): TJsonValue;
var
  I: Integer;
  Items: array of TJsonValue;
  Keys: TStringArray;
  Vals: array of TJsonValue;
  FStr: string;
begin
  case V.Kind of
    tkString:
      Result := Tagged('string', V.S);
    tkInt:
      Result := Tagged('integer', IntToStr(V.I));
    tkFloat:
      begin
        { the suite has its own names for these }
        if IsNaN(V.F) then
          FStr := 'nan'
        else if IsInfinite(V.F) then
        begin
          if V.F > 0 then
            FStr := 'inf'
          else
            FStr := '-inf';
        end
        else
          FStr := PythonFloatRepr(V.F);
        Result := Tagged('float', FStr);
      end;
    tkBool:
      if V.B then
        Result := Tagged('bool', 'true')
      else
        Result := Tagged('bool', 'false');
    tkDateTime:
      Result := EncodeDatetime(V.S);
    tkArray:
      { arrays and tables have no tag }
      begin
        SetLength(Items, Length(V.Items));
        for I := 0 to High(V.Items) do
          Items[I] := EncodeValue(V.Items[I]);
        Result := JsonArray(Items);
      end;
  else
    { tkTable }
    begin
      SetLength(Keys, Length(V.Keys));
      SetLength(Vals, Length(V.Vals));
      for I := 0 to High(V.Keys) do
      begin
        Keys[I] := V.Keys[I];
        Vals[I] := EncodeValue(V.Vals[I]);
      end;
      Result := JsonObject(Keys, Vals);
    end;
  end;
end;

var
  Text: string;
  V: TTomlValue;
{ the exit code tells the suite if the document is valid }
begin
  Text := ReadStdinAll;
  try
    V := TomlLoads(Text);
  except
    on E: ETomllibError do
    begin
      WriteLn(ErrOutput, E.Message);
      Halt(1);
    end;
  end;
  WriteLn(JsonDump(EncodeValue(V), -1, True, False));
end.
