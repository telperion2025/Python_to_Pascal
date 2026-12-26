program ndstats_demo;

{ NDArray + Statistics demo: reductions over an array and
  the scalar Statistics functions on the same data. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, NDArray, Statistics, Json;

var
  A, RowMeans: TNDArray;
  { 12 numbers in one row, as they are in memory }
  Data: array[0..11] of Double = (
    1, 2, 3, 4,
    5, 6, 7, 8,
    9, 10, 11, 12);

begin
  { the same numbers as a table of 3 rows and 4 columns }
  A := NDArray.NDArrayFromFlat(Data, [3, 4]);
  { axis 1 are the columns: one mean remains for each row }
  RowMeans := NDArray.NDArrayMeanAxis(A, 1);
  WriteLn('shape: ', NDArray.NDArrayShapeDim(A, 0), 'x',
    NDArray.NDArrayShapeDim(A, 1));
  { PythonFloatRepr prints the fewest digits that give the same number, as
    Python does }
  WriteLn('sum: ', Json.PythonFloatRepr(NDArray.NDArraySumAll(A)));
  WriteLn('mean: ', Json.PythonFloatRepr(NDArray.NDArrayMeanAll(A)));
  WriteLn('row means: ',
    Json.PythonFloatRepr(NDArray.NDArrayGet(RowMeans, [0])), ', ',
    Json.PythonFloatRepr(NDArray.NDArrayGet(RowMeans, [1])), ', ',
    Json.PythonFloatRepr(NDArray.NDArrayGet(RowMeans, [2])));
  { the functions of the unit Statistics take the plain array }
  WriteLn('Statistics.Mean: ', Json.PythonFloatRepr(Statistics.Mean(Data)));
  WriteLn('Statistics.Median: ',
    Json.PythonFloatRepr(Statistics.Median(Data)));
  { the variance of a sample: divided by 11, not 12 }
  WriteLn('Statistics.Variance: ',
    Json.PythonFloatRepr(Statistics.Variance(Data)));
end.
