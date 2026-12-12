unit Numbers;

{ Numbers - Pascal port of Python's numbers module
  (subset).

  Ported from CPython 3.12 Lib/numbers.py documented
  behaviour: the abstract numeric tower
  Number -> Complex -> Real -> Rational -> Integral as
  Pascal classes, virtual registration of concrete
  numeric classes through the Abc unit's registry, and
  value-kind checks (isinstance against the tower) for
  TJsonValue numbers: bool/int are Integral (hence
  Rational/Real/Complex/Number), float is Real (not
  Rational), and every numeric value is Complex/Number.

  Documented gaps and adaptations:
  - The abstract arithmetic methods of the CPython ABCs
    (toindex, __complex__, from_float, as_integer_ratio,
    is_integer, ...) are not ported; the Pascal classes
    are markers and registrations are checked against
    them. Concrete numeric classes register with
    RegisterNumberVirtual (backed by the Abc registry).
  - There is no complex or Fraction value kind in the
    value model: float values are Real, and Rational
    membership is exactly Integral membership here.
  - TNumber and friends are ordinary Pascal classes and
    can be instantiated directly (CPython's ABCs cannot
    be instantiated without all abstract methods). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json;

type
  ENumbersError = class(Exception);

  TNumber = class
  end;
  TComplex = class(TNumber)
  end;
  TReal = class(TComplex)
  end;
  TRational = class(TReal)
  end;
  TIntegral = class(TRational)
  end;

function RegisterNumberVirtual(Base, Sub: TClass): TClass;
function IsNumberClass(C: TClass): Boolean;
function IsComplexClass(C: TClass): Boolean;
function IsRealClass(C: TClass): Boolean;
function IsRationalClass(C: TClass): Boolean;
function IsIntegralClass(C: TClass): Boolean;

function IsNumberValue(const V: TJsonValue): Boolean;
function IsComplexValue(const V: TJsonValue): Boolean;
function IsRealValue(const V: TJsonValue): Boolean;
function IsRationalValue(const V: TJsonValue): Boolean;
function IsIntegralValue(const V: TJsonValue): Boolean;

implementation

uses
  Abc;

function RegisterNumberVirtual(Base, Sub: TClass): TClass;
begin
  Result := ABCRegister(Base, Sub);
end;

function IsNumberClass(C: TClass): Boolean;
begin
  if C = nil then
    Exit(False);
  Result := ABCIsSubclass(C, TNumber);
end;

function IsComplexClass(C: TClass): Boolean;
begin
  if C = nil then
    Exit(False);
  Result := ABCIsSubclass(C, TComplex);
end;

function IsRealClass(C: TClass): Boolean;
begin
  if C = nil then
    Exit(False);
  Result := ABCIsSubclass(C, TReal);
end;

function IsRationalClass(C: TClass): Boolean;
begin
  if C = nil then
    Exit(False);
  Result := ABCIsSubclass(C, TRational);
end;

function IsIntegralClass(C: TClass): Boolean;
begin
  if C = nil then
    Exit(False);
  Result := ABCIsSubclass(C, TIntegral);
end;

function IsIntegralValue(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) or
    ((V.Kind = jkNumber) and V.IsInt);
end;

function IsRationalValue(const V: TJsonValue): Boolean;
begin
  { no Fraction kind in the value model: rationals are
    exactly the integral values }
  Result := IsIntegralValue(V);
end;

function IsRealValue(const V: TJsonValue): Boolean;
begin
  Result := IsIntegralValue(V) or
    ((V.Kind = jkNumber) and not V.IsInt);
end;

function IsComplexValue(const V: TJsonValue): Boolean;
begin
  Result := IsRealValue(V);
end;

function IsNumberValue(const V: TJsonValue): Boolean;
begin
  Result := IsComplexValue(V);
end;

end.
