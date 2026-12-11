program test_TestKit;

{ Console test runner for TestKit (shared test helpers).
  Exercises the positive paths; failure formatting is exercised
  implicitly by every other runner once they adopt TestKit. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit;

var
  BytesA, BytesB: TByteArray;
  StrsA, StrsB: TStringArray;

begin
  Check(True, 'check true golden');
  CheckStr('hello', 'hello', 'checkstr golden');
  CheckStr('', '', 'checkstr empty golden');
  CheckInt(42, 42, 'checkint golden');
  CheckInt64(4294967296, 4294967296, 'checkint64 golden');
  CheckBool(True, True, 'checkbool true golden');
  CheckBool(False, False, 'checkbool false golden');
  CheckNear(1.5, 1.5 + 1e-13, 'checknear golden');
  CheckNear(0, 0, 'checknear zero golden');

  SetLength(BytesA, 3);
  BytesA[0] := 104; BytesA[1] := 105; BytesA[2] := 0;
  SetLength(BytesB, 3);
  BytesB[0] := 104; BytesB[1] := 105; BytesB[2] := 0;
  CheckBytes(BytesA, BytesB, 'checkbytes golden');
  CheckBytes(nil, nil, 'checkbytes nil golden');

  SetLength(StrsA, 3);
  StrsA[0] := 'a'; StrsA[1] := ''; StrsA[2] := 'c';
  SetLength(StrsB, 3);
  StrsB[0] := 'a'; StrsB[1] := ''; StrsB[2] := 'c';
  CheckStrArray(StrsA, StrsB, 'checkstrarray golden');
  CheckStrArray(nil, nil, 'checkstrarray nil golden');

  if TestFinish <> 0 then
    Halt(1);
end.
