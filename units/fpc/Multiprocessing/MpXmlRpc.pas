unit MpXmlRpc;

{ MpXmlRpc - the part of CPython 3.12 Lib/multiprocessing/connection.py
  that sends values as XML-RPC instead of pickles, for the unit
  Multiprocessing. To use the unit is enough: a manager then knows the
  serializer with the name xmlrpclib.

    uses Multiprocessing, MpXmlRpc;

    Manager := TMpManager.Create(Address, 'secret', nil, 1.0, 'xmlrpclib');

  It is a unit of its own, so that programs without it do not need the
  units for HTTP and XML.

  As in Python, only simple values can be sent: a tuple arrives as a list,
  the keys of a dict must be strings, and integers have 32 bits. Two things
  are different. What was bytes arrives as bytes, not as the class Binary.
  And an exception in the manager arrives as that exception. In Python its
  class is lost on the way, so that the program gets the TypeError
  "exceptions must derive from BaseException"; also an iterator of a
  manager works here and not there. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Pickle;

{ one value as the parameter of a packet without a method }
function MpXmlDumps(const V: TPickleValue): TByteArray;
function MpXmlLoads(const Data: TByteArray): TPickleValue;

implementation

uses
  BigNum, XmlRpc, Multiprocessing;

function ToXml(const V: TPickleValue): TXmlRpcValue;
var
  I: Integer;
  Item: TXmlRpcValue;
begin
  case V.Kind of
    pkNone: Result := XmlRpc.XrMkNone;
    pkBool: Result := XmlRpc.XrMkBool(V.BoolValue);
    pkInt: Result := XmlRpc.XrIntStr(BigNum.BigToString(V.IntValue));
    pkFloat: Result := XmlRpc.XrMkFloat(V.FloatValue);
    pkStr: Result := XmlRpc.XrMkStr(V.StringValue);
    pkBytes, pkByteArray: Result := XmlRpc.XrMkBytes(V.DataValue);
    pkDateTime: Result := XmlRpc.XrMkDateTimeObj(V.DTYear, V.DTMonth,
        V.DTDay, V.DTHour, V.DTMinute, V.DTSecond);
    pkList, pkTuple:
      begin
        Result := XmlRpc.XrMkList;
        for I := 0 to High(V.Items) do
        begin
          Item := ToXml(V.Items[I]);
          XmlRpc.XrListAppend(Result, Item);
        end;
      end;
    pkDict:
      begin
        Result := XmlRpc.XrMkStruct;
        for I := 0 to High(V.Keys) do
        begin
          if V.Keys[I].Kind <> pkStr then
            raise EPyTypeError.Create('dictionary key must be string');
          Item := ToXml(V.DictValues[I]);
          XmlRpc.XrStructSet(Result, V.Keys[I].StringValue, Item);
        end;
      end;
  else
    raise EPyTypeError.Create('cannot marshal <class ''' +
      Multiprocessing.MpTypeName(V) + '''> objects');
  end;
end;

function FromXml(const V: TXmlRpcValue): TPickleValue;
var
  I: Integer;
  Item, Key: TPickleValue;
  T: TXmlRpcValue;
begin
  Result := Pickle.PickleNone;
  case V.Kind of
    xrBool: Result := Pickle.PickleBool(V.BoolValue);
    xrInt: Result := Pickle.PickleBigInt(BigNum.BigFromString(V.IntValue));
    xrFloat: Result := Pickle.PickleFloat(V.FloatValue);
    xrStr: Result := Pickle.PickleStr(V.StrValue);
    xrBytes, xrBinary: Result := Pickle.PickleBytes(V.BytesValue);
    xrList, xrTuple:
      begin
        Result := Pickle.PickleList;
        for I := 0 to High(V.Items) do
        begin
          Item := FromXml(V.Items[I]);
          Pickle.PickleListAppend(Result, Item);
        end;
      end;
    xrStruct:
      begin
        Result := Pickle.PickleDict;
        for I := 0 to High(V.StructKeys) do
        begin
          Key := Pickle.PickleStr(V.StructKeys[I]);
          Item := FromXml(V.StructValues[I]);
          Pickle.PickleDictSet(Result, Key, Item);
        end;
      end;
    xrDateTime:
      begin
        T := XmlRpc.XrDateTimeTuple(V);
        Result.Kind := pkDateTime;
        Result.DTYear := T.DTYear;
        Result.DTMonth := T.DTMonth;
        Result.DTDay := T.DTDay;
        Result.DTHour := T.DTHour;
        Result.DTMinute := T.DTMinute;
        Result.DTSecond := T.DTSecond;
      end;
  end;
end;

function MpXmlDumps(const V: TPickleValue): TByteArray;
var
  Item: TXmlRpcValue;
  S: string;
begin
  Item := ToXml(V);
  S := XmlRpc.XmlRpcDumps([Item], '', False, '', True);
  Result := nil;
  SetLength(Result, Length(S));
  Move(S[1], Result[0], Length(S));
end;

function MpXmlLoads(const Data: TByteArray): TPickleValue;
var
  S: string;
  Values: TXmlRpcValueArray;
begin
  SetString(S, PChar(Data), Length(Data));
  Values := XmlRpc.XmlRpcLoads(S);
  if Length(Values) <> 1 then
    raise EPyValueError.Create('one value expected');
  Result := FromXml(Values[0]);
end;

initialization
  Multiprocessing.MpRegisterSerializer('xmlrpclib', @MpXmlDumps,
    @MpXmlLoads);
end.
