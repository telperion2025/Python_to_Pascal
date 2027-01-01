unit XmlRpcValues;

{ XmlRpcValues - own infrastructure for the tests of XmlRpc and
  XmlRpcServer, not a Python port: reads a value from the notation of their
  golden steps, which src/xmlrpc_goldens.py describes. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, XmlRpc;

{ the value that Spec describes }
function XrValue(const Spec: string): TXmlRpcValue;
{ the elements of the list that Spec describes }
function XrValues(const Spec: string): TXmlRpcValueArray;

implementation

uses
  Csv;

{ reads the short notation from S, at place P }
type
  TValueReader = record
    S: string;
    P: Integer;
    function Quoted: string;
    function One: TXmlRpcValue;
  end;

function StrToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

{ a text up to the next quote of the same kind; there are no escapes }
function TValueReader.Quoted: string;
var
  Q: Char;
  Start: Integer;
begin
  Q := S[P];
  Start := P + 1;
  repeat
    Inc(P);
  until S[P] = Q;
  Result := Copy(S, Start, P - Start);
  Inc(P);
end;

{ one value, with its items when it is a list or a struct }
function TValueReader.One: TXmlRpcValue;
var
  Kind: Char;
  Start: Integer;
  Key: string;
  K, V: TXmlRpcValue;
begin
  { separators mean nothing }
  while S[P] in [' ', ',', ':'] do
    Inc(P);
  Kind := S[P];
  if Kind in ['[', '(', '{'] then
  begin
    Inc(P);
    case Kind of
      '[': Result := XmlRpc.XrMkList;
      '(': Result := XmlRpc.XrMkTuple([]);
    else
      Result := XmlRpc.XrMkStruct;
    end;
    { items up to the closing bracket }
    while not (S[P] in [']', ')', '}']) do
      if Kind <> '{' then
      begin
        V := One();
        XrListAppend(Result, V);
      end
      else
      begin
        { a struct has a key before each value }
        K := One();
        V := One();
        XmlRpc.XrStructSet(Result, K, V);
      end;
    Inc(P);
    Exit;
  end;
  if Kind in ['''', '"'] then
    Exit(XrMkStr(Quoted));
  { a letter and a quoted text: one of the special types }
  if Copy(S, P + 1, 1) = '''' then
  begin
    Inc(P);
    Key := Quoted;
    case Kind of
      'b': Result := XrBytesStr(Key);
      'B': Result := XrMkBinary(StrToBytes(Key));
      'D': Result := XrDateTimeStr(Key);
      'E': Result := XrDecimalStr(Key);
    { any other letter gives a datetime }
    else
      Result := XrDateTimeTuple(XrDateTimeStr(Key));
    end;
    Exit;
  end;
  { a word: a constant or a number }
  Start := P;
  while (P <= Length(S)) and not (S[P] in [' ', ',', ':', ']', ')', '}']) do
    Inc(P);
  Key := Copy(S, Start, P - Start);
  case Key of
    'N': Result := XrMkNone;
    'T': Result := XrMkBool(True);
    'F': Result := XrMkBool(False);
  else
    { a point, an exponent, inf or nan makes it a float }
    if (LastDelimiter('.en', Key) > 0) then
      Result := XrMkFloat(PyFloatFromStr(Key))
    else
      Result := XrIntStr(Key);
  end;
end;

{ the value that Spec describes }
function XrValue(const Spec: string): TXmlRpcValue;
var
  R: TValueReader;
begin
  R.S := Spec;
  R.P := 1;
  Result := R.One;
end;

{ the items of a list, as an array for the parameters of a call }
function XrValues(const Spec: string): TXmlRpcValueArray;
var
  V: TXmlRpcValue;
begin
  V := XrValue(Spec);
  Result := XrItems(V);
end;

end.
