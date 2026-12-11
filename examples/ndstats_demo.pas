program ndstats_demo;

{ NDArray + Statistics demo: reductions over an array and
  the scalar Statistics functions on the same data. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, NDArray, Statistics, Json;

var
  A, RowMeans: TNDArray;
  Data: array[0..11] of Double = (
    1, 2, 3, 4,
    5, 6, 7, 8,
    9, 10, 11, 12);

begin
  A := NDArrayFromFlat(Data, [3, 4]);
  RowMeans := NDArrayMeanAxis(A, 1);
  WriteLn('shape: ', NDArrayShapeDim(A, 0), 'x',
    NDArrayShapeDim(A, 1));
  WriteLn('sum: ', Json.PythonFloatRepr(NDArraySumAll(A)));
  WriteLn('mean: ', Json.PythonFloatRepr(NDArrayMeanAll(A)));
  WriteLn('row means: ',
    Json.PythonFloatRepr(NDArrayGet(RowMeans, [0])), ', ',
    Json.PythonFloatRepr(NDArrayGet(RowMeans, [1])), ', ',
    Json.PythonFloatRepr(NDArrayGet(RowMeans, [2])));
  WriteLn('Statistics.Mean: ', Json.PythonFloatRepr(Mean(Data)));
  WriteLn('Statistics.Median: ',
    Json.PythonFloatRepr(Median(Data)));
  WriteLn('Statistics.Variance: ',
    Json.PythonFloatRepr(Variance(Data)));
end.
