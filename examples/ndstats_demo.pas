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
  A := NDArray.NDArrayFromFlat(Data, [3, 4]);
  RowMeans := NDArray.NDArrayMeanAxis(A, 1);
  WriteLn('shape: ', NDArray.NDArrayShapeDim(A, 0), 'x',
    NDArray.NDArrayShapeDim(A, 1));
  WriteLn('sum: ', Json.PythonFloatRepr(NDArray.NDArraySumAll(A)));
  WriteLn('mean: ', Json.PythonFloatRepr(NDArray.NDArrayMeanAll(A)));
  WriteLn('row means: ',
    Json.PythonFloatRepr(NDArray.NDArrayGet(RowMeans, [0])), ', ',
    Json.PythonFloatRepr(NDArray.NDArrayGet(RowMeans, [1])), ', ',
    Json.PythonFloatRepr(NDArray.NDArrayGet(RowMeans, [2])));
  WriteLn('Statistics.Mean: ', Json.PythonFloatRepr(Statistics.Mean(Data)));
  WriteLn('Statistics.Median: ',
    Json.PythonFloatRepr(Statistics.Median(Data)));
  WriteLn('Statistics.Variance: ',
    Json.PythonFloatRepr(Statistics.Variance(Data)));
end.
