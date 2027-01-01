unit PickleCopyReg;

{ PickleCopyReg - the extension registry of the unit CopyReg for pickles.

  With this unit in the uses clause of a program, the unit PickleObjects
  writes a class that CopyReg.AddExtension has given a number as that number
  (EXT1, EXT2 or EXT4), and reads such numbers. It is a unit of its own,
  because CopyReg brings the model of Python objects with it, which most
  programs don't need. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{ the number of a class, 0 if it has none }
function ExtensionCode(const AModule, AName: string): Int64;
{ the class with a number }
function ExtensionName(Code: Int64; out AModule, AName: string): Boolean;

implementation

uses
  CopyReg, PickleObjects;

function ExtensionCode(const AModule, AName: string): Int64;
begin
  if not CopyReg.ExtensionCodeFor(AModule, AName, Result) then
    Result := 0;
end;

function ExtensionName(Code: Int64; out AModule, AName: string): Boolean;
var
  Key: CopyReg.TExtensionKey;
begin
  Result := CopyReg.ExtensionKeyFor(Code, Key);
  AModule := Key.ModuleName;
  AName := Key.ObjName;
end;

initialization
  PickleObjects.PickleExtensionCode := @ExtensionCode;
  PickleObjects.PickleExtensionName := @ExtensionName;
end.
