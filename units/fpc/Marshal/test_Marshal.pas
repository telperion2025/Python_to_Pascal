program test_Marshal;

{ Console test runner for Marshal. The bytes in marshal_goldens.inc are those
  of CPython 3.12 (src/marshal_goldens.py). Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, Codecs, PyCodes, PyCompiler, Marshal,
  Sys,  TestKit;

{$I marshal_goldens.inc}

var
  Events: string;

function Hex(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
end;

function UnHex(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(S) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

procedure TestValues;
var
  I, Version: Integer;
  Value: TPyConst;
  Stream: TMemoryStream;
  What: string;
begin
  for I := 0 to High(VALUES) do
    for Version := 0 to 4 do
    begin
      What := Copy(VALUES[I, 0], 1, 60) + ', version ' + IntToStr(Version);
      Value := Marshal.Loads(UnHex(VALUES[I, Version + 1]));
      TestKit.CheckStr(VALUES[I, 0], PyCodes.ConstRepr(Value),
        'loads: ' + What);
      TestKit.CheckStr(VALUES[I, 1], Hex(Marshal.Dumps(Value, 0)),
        'dumps in version 0: ' + What);
      TestKit.CheckStr(VALUES[I, Version + 1],
        Hex(Marshal.Dumps(Value, Version)), 'dumps: ' + What);
      { the same with a stream that holds more than the value }
      Stream := TMemoryStream.Create;
      try
        Marshal.Dump(Value, Stream, Version);
        Stream.WriteByte(1);
        Stream.Position := 0;
        TestKit.CheckStr(VALUES[I, 0], PyCodes.ConstRepr(
          Marshal.Load(Stream)), 'load: ' + What);
        TestKit.CheckInt(1, Stream.Size - Stream.Position,
          'what is left: ' + What);
      finally
        Stream.Free;
      end;
    end;
end;

procedure TestPrograms;
var
  I: Integer;
  Code, Again: TPyCode;
begin
  for I := 0 to High(PROGRAMS) do
  begin
    Code := PyCompiler.CompileCode(PROGRAMS[I, 0], '<c>', 'exec');
    Again := nil;
    try
      TestKit.CheckStr(PROGRAMS[I, 1], Hex(Marshal.Dumps(Code)),
        'dumps: ' + PROGRAMS[I, 0]);
      Again := Marshal.LoadsCode(UnHex(PROGRAMS[I, 1]));
      TestKit.Check(Again.Equals(Code), 'loads: ' + PROGRAMS[I, 0]);
      TestKit.CheckStr(PROGRAMS[I, 1], Hex(Marshal.Dumps(Again)),
        'and dumps: ' + PROGRAMS[I, 0]);
    finally
      Code.Free;
      Again.Free;
    end;
  end;
end;

procedure TestBad;
var
  I: Integer;
  Value: TPyConst;
  Kind, Text: string;
begin
  for I := 0 to High(BAD) do
  begin
    Kind := 'ok';
    try
      Value := Marshal.Loads(UnHex(BAD[I, 0]));
      Text := PyCodes.ConstRepr(Value);
      PyCodes.ConstFree(Value);
    except
      on E: EPyError do
      begin
        Kind := E.PyName;
        Text := E.Message;
      end;
      on E: ECodecsUnicodeDecodeError do
      begin
        Kind := 'UnicodeDecodeError';
        Text := E.Message;
      end;
    end;
    TestKit.CheckStr(BAD[I, 1] + ': ' + BAD[I, 2], Kind + ': ' + Text,
      'bytes ' + BAD[I, 0]);
  end;
end;

procedure NoteEvent(const Event: string; const Args: array of const);
begin
  if Copy(Event, 1, 8) = 'marshal.' then
    Events := Events + Event + ';';
end;

procedure TestRest;
var
  Value: TPyConst;
  Stream: TMemoryStream;
  Text: string;
  I: Integer;
begin
  Text := '';
  Value := PyCodes.ConstNone;
  for I := 1 to 2100 do
    Value := PyCodes.ConstItems(pcList, [Value]);
  try
    Marshal.Dumps(Value);
  except
    on E: EPyValueError do
      Text := E.Message;
  end;
  TestKit.CheckStr('object too deeply nested to marshal', Text,
    'a deep list');
  Text := '';
  try
    Marshal.Loads(StringReplace(StringOfChar('x', 2100), 'x',
      '['#1#0#0#0, [rfReplaceAll]) + 'N');
  except
    on E: EPyValueError do
      Text := E.Message;
  end;
  TestKit.CheckStr('recursion limit exceeded', Text, 'deep bytes');
  Text := '';
  try
    Marshal.LoadsCode('N', 'a.pyc');
  except
    on E: EPyTypeError do
      Text := E.Message;
  end;
  TestKit.CheckStr('Non-code object in ''a.pyc''', Text, 'no code');
  { a stream that ends too soon }
  Stream := TMemoryStream.Create;
  try
    Text := '';
    try
      Marshal.Load(Stream);
    except
      on E: EPyEOFError do
        Text := E.Message;
    end;
    TestKit.CheckStr('EOF read where object expected', Text, 'nothing');
    Stream.WriteBuffer('i'#1, 2);
    Stream.Position := 0;
    Text := '';
    try
      Marshal.Load(Stream);
    except
      on E: EPyEOFError do
        Text := E.Message;
    end;
    TestKit.CheckStr('EOF read where not expected', Text, 'half an int');
    { the events for auditing }
    Sys.SysAddAuditHook(@NoteEvent);
    Stream.Clear;
    Marshal.Dump(PyCodes.ConstInt(1), Stream);
    Stream.Position := 0;
    Marshal.Load(Stream);
    Marshal.Loads(Marshal.Dumps(PyCodes.ConstNone));
  finally
    Stream.Free;
  end;
  TestKit.CheckStr('marshal.dumps;marshal.load;marshal.dumps;marshal.loads;',
    Events, 'the events');
end;

begin
  TestValues;
  TestPrograms;
  TestBad;
  TestRest;
  Halt(TestKit.TestFinish);
end.
