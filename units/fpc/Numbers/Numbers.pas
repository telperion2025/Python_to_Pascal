unit Numbers;

{ Numbers - Pascal port of Python's numbers module.

  CPython 3.12 Lib/numbers.py itself, run by the object model of the
  PyObjects unit: numbers_source.inc is that file (written by
  src/numbers_goldens.py), and the Numbers unit gives it to the model
  as the module numbers, which PyModule('numbers') and an import in a
  module the model runs load the first time. So the tower Number ->
  Complex -> Real -> Rational -> Integral, its docstrings, its abstract
  methods (and object() refusing to instantiate an ABC that has some),
  __slots__ and Number.__hash__ = None are those of CPython, and the
  registrations at the end of numbers.py (complex, float, int) are run
  by the Abc unit's ABCMeta.register.

  NumberClass ... IntegralClass are the five classes; IsNumberValue ...
  IsIntegralValue are isinstance(value, numbers.X) for a value of the
  TJsonValue model, through the Abc checks.

  Documented gaps and adaptations:
  - The model does not run function bodies, so the concrete methods
    numbers.py defines (Complex.__bool__, Real.__complex__, real, imag,
    conjugate, __divmod__, Rational.__float__, Integral.__index__,
    __float__, numerator, denominator, ...) are there as functions and
    properties but are not run.
  - There is no complex or Fraction value in the value model: a float
    value is Real and not Rational, an int or bool value is Integral.

  The Pascal API of the earlier port stays as a thin layer: TNumber,
  TComplex, TReal, TRational and TIntegral stand for the five classes
  of the model (AbcBindPascalClass), so a Pascal subclass of one is a
  subclass of it there; RegisterNumberVirtual is Base.register(Sub);
  IsNumberClass ... IsIntegralClass are issubclass, False for nil (an
  addition: issubclass(None, ...) raises TypeError). The Pascal
  classes can be instantiated, as before. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Json, PyObjects;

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

{ the module numbers of the model, and its classes }
function NumbersModule: TPyObj;
function NumberClass: TPyObj;
function ComplexClass: TPyObj;
function RealClass: TPyObj;
function RationalClass: TPyObj;
function IntegralClass: TPyObj;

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

{ the source of the Python module, which runs as it is }
{$I numbers_source.inc}

function NumbersModule: TPyObj;
begin
  Result := PyModule('numbers');
end;

function NumberClass: TPyObj;
begin
  Result := PyGetAttr(NumbersModule, 'Number');
end;

function ComplexClass: TPyObj;
begin
  Result := PyGetAttr(NumbersModule, 'Complex');
end;

function RealClass: TPyObj;
begin
  Result := PyGetAttr(NumbersModule, 'Real');
end;

function RationalClass: TPyObj;
begin
  Result := PyGetAttr(NumbersModule, 'Rational');
end;

function IntegralClass: TPyObj;
begin
  Result := PyGetAttr(NumbersModule, 'Integral');
end;

function RegisterNumberVirtual(Base, Sub: TClass): TClass;
begin
  Result := ABCRegister(Base, Sub);
end;

function IsClassOf(C: TClass; Cls: TPyObj): Boolean;
begin
  if C = nil then
    Exit(False);
  { the class of the model that stands for this class }
  Result := PyIsSubclass(AbcClassOf(C), Cls);
end;

function IsNumberClass(C: TClass): Boolean;
begin
  Result := IsClassOf(C, NumberClass);
end;

function IsComplexClass(C: TClass): Boolean;
begin
  Result := IsClassOf(C, ComplexClass);
end;

function IsRealClass(C: TClass): Boolean;
begin
  Result := IsClassOf(C, RealClass);
end;

function IsRationalClass(C: TClass): Boolean;
begin
  Result := IsClassOf(C, RationalClass);
end;

function IsIntegralClass(C: TClass): Boolean;
begin
  Result := IsClassOf(C, IntegralClass);
end;

{ type(V) of the model, made without an object for the common kinds }
function TypeOfValue(const V: TJsonValue): TPyObj;
begin
  case V.Kind of
    { these have no object of their own, so look at the kind }
    jkBool: Result := PyGetAttr(PyBuiltins, 'bool');
    jkString: Result := PyGetAttr(PyBuiltins, 'str');
    jkNumber:
      if V.IsInt then
        Result := PyGetAttr(PyBuiltins, 'int')
      else
        Result := PyGetAttr(PyBuiltins, 'float');
  else
    Result := PyTypeOf(PyData(V));
  end;
end;

{ isinstance(V, Cls): for an object whose __class__ is its type, the
  same as issubclass(type(V), Cls) }
function IsValueOf(const V: TJsonValue; Cls: TPyObj): Boolean;
begin
  Result := PyIsSubclass(TypeOfValue(V), Cls);
end;

function IsIntegralValue(const V: TJsonValue): Boolean;
begin
  Result := IsValueOf(V, IntegralClass);
end;

function IsRationalValue(const V: TJsonValue): Boolean;
begin
  Result := IsValueOf(V, RationalClass);
end;

function IsRealValue(const V: TJsonValue): Boolean;
begin
  Result := IsValueOf(V, RealClass);
end;

function IsComplexValue(const V: TJsonValue): Boolean;
begin
  Result := IsValueOf(V, ComplexClass);
end;

function IsNumberValue(const V: TJsonValue): Boolean;
begin
  Result := IsValueOf(V, NumberClass);
end;

initialization
  { the module is made at the first use }
  PyRegisterModuleSource('numbers', 'numbers.py', NUMBERS_SOURCE);
  { each Pascal class belongs to a class of the module }
  AbcBindPascalClass(TNumber, @NumberClass);
  AbcBindPascalClass(TComplex, @ComplexClass);
  AbcBindPascalClass(TReal, @RealClass);
  AbcBindPascalClass(TRational, @RationalClass);
  AbcBindPascalClass(TIntegral, @IntegralClass);
end.
