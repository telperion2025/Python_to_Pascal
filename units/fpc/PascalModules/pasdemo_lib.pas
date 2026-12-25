library pasdemo_lib;

{ pasdemo_lib - a Pascal library that importlib loads as the module
  pasdemo (see PascalModules): it exports PascalInit_pasdemo, which fills
  the module. Built with -dNOINIT it exports nothing, for the test of a
  library without an init procedure. An FPC addition, for the tests. }

{$mode objfpc}{$H+}

uses
  cmem, SysUtils, Importlib, PasDemoApi;

type
  TGreeter = class(TInterfacedObject, IPasDemoGreeter)
    function Greet(const Who: string): string;
    function Add(A, B: Int64): Int64;
  end;

function TGreeter.Greet(const Who: string): string;
begin
  Result := 'Hello, ' + Who + ', from Pascal';
end;

function TGreeter.Add(A, B: Int64): Int64;
begin
  Result := A + B;
end;

{$IFNDEF NOINIT}
procedure PascalInit_pasdemo(const Module: IModule); cdecl;
begin
  Module.SetAttr('__doc__', ModuleStr('A module written in Pascal.'));
  { the library fills the module with these values }
  Module.SetAttr('answer', ModuleInt(42));
  Module.SetAttr('names', ModuleList(['alpha', 'beta']));
  Module.SetAttr('greeter', ModuleObj(TGreeter.Create as IPasDemoGreeter));
end;

exports
  PascalInit_pasdemo;
{$ENDIF}

begin
end.
