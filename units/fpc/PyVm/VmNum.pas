unit VmNum;

{ VmNum - int, bool, float and complex of the virtual machine.

  A translation of Objects/longobject.c, boolobject.c, floatobject.c and
  complexobject.c of CPython v3.12.13, over the units BigNum and CMath. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, BigNum, VmCore;

type
  TVmComplex = class(TVmObj)
  public
    Re, Im: Double;
  end;

var
  tyComplex: TVmType;

function NewComplex(Re, Im: Double): TRef;
{ int(S, Base), with its ValueError }
function IntFromText(const S: string; Base: Integer): TRef;
{ float(S), with its ValueError }
function FloatFromText(const S: string): TRef;
{ repr() of a float and of a complex }
function FloatText(V: Double): string;
function ComplexText(Re, Im: Double): string;
{ _Py_HashDouble }
function HashDouble(V: Double): Int64;
{ PyLong_FromDouble: OverflowError and ValueError for inf and nan }
function IntFromDouble(V: Double): TRef;
{ divmod(A, B) of two ints, with ZeroDivisionError }
procedure IntDivMod(A, B: TVmObj; out Q, R: TRef);
procedure InitNum;

implementation

function NewComplex(Re, Im: Double): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function IntFromText(const S: string; Base: Integer): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function FloatFromText(const S: string): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function FloatText(V: Double): string;
begin
  raise VmCore.SystemErr('not written');
end;

function ComplexText(Re, Im: Double): string;
begin
  raise VmCore.SystemErr('not written');
end;

function HashDouble(V: Double): Int64;
begin
  raise VmCore.SystemErr('not written');
end;

function IntFromDouble(V: Double): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure IntDivMod(A, B: TVmObj; out Q, R: TRef);
begin
  raise VmCore.SystemErr('not written');
end;

procedure InitNum;
begin
  raise VmCore.SystemErr('not written');
end;

end.
