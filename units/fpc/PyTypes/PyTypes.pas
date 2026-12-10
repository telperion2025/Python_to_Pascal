unit PyTypes;

{ PyTypes - shared dynamic-array types for the FPC reference units.

  Single canonical definitions so that e.g. Statistics.TDoubleArray,
  MathX.TDoubleArray and PyTypes.TDoubleArray are one identical type
  (aliases), not merely look-alike declarations. Units re-export these
  under their historical names via `TDoubleArray = PyTypes.TDoubleArray;`
  so existing qualified names keep working while values move freely
  between units (including `var` parameters and SysUtils results such
  as `'a b'.Split(' ')`).

  Original infrastructure (MIT); not derived from CPython source. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

type
  TByteArray = array of Byte;
  TDoubleArray = array of Double;
  TIntArray = array of Integer;
  TInt64Array = array of Int64;
  TUInt64Array = array of UInt64;
  { Identical to SysUtils.TStringArray, so Split results and helpers
    taking TStringArray interchange. }
  TStringArray = SysUtils.TStringArray;

implementation

end.
