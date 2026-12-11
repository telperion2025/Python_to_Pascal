program bench_formatfloat;
{ Exact float formatting cost: FormatX %f/%e/%g (BigNum rational
  round-half-even) vs FPC SysUtils.Format baseline, 100k values.
  See bench/README.md for methodology. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, PyTypes, FormatX;
const
  N = 100000;
var
  Data: array of Double;
  I: Integer;
  State: Cardinal;
  T0: QWord;
  TotalLen: Int64;
  S: string;
  FS: TFormatSettings;

procedure Run(const Label_: string; Mode: Integer);
var
  J: Integer;
  Acc: Int64;
  Start: QWord;
begin
  Acc := 0;
  Start := GetTickCount64;
  for J := 0 to N - 1 do
  begin
    case Mode of
      0: S := FormatPercent('%.2f', [FmtFloat(Data[J])]);
      1: S := FormatPercent('%f', [FmtFloat(Data[J])]);
      2: S := FormatPercent('%e', [FmtFloat(Data[J])]);
      3: S := FormatPercent('%g', [FmtFloat(Data[J])]);
    else
      S := Format('%.2f', [Data[J]], FS);
    end;
    Acc := Acc + Length(S);
  end;
  WriteLn(Label_, ': ', GetTickCount64 - Start, ' ms for ', N,
    ' (len sum ', Acc, ')');
end;

begin
  SetLength(Data, N);
  State := 987654321;
  for I := 0 to N - 1 do
  begin
    State := Cardinal(UInt64(State) * UInt64(1103515245) + 12345);
    Data[I] := ((State shr 8) and $FFFFFF) / 16777216.0 * 1000.0 - 500.0;
  end;
  FS := InvariantFloatSettings;
  Run('FormatX %.2f (exact)   ', 0);
  Run('FormatX %f (exact)     ', 1);
  Run('FormatX %e (exact)     ', 2);
  Run('FormatX %g (exact)     ', 3);
  Run('SysUtils %.2f baseline ', 4);
  T0 := GetTickCount64;
  TotalLen := T0;
  WriteLn('done (', TotalLen and 0, ')');
end.
