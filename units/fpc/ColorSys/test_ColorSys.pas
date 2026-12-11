program test_ColorSys;

{ Console test runner for ColorSys. Expected values from real
  CPython 3.12 colorsys output on 2026-12-11 (generated triples per
  function, tolerance 1e-12 relative to the golden magnitudes).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, ColorSys;

var
  PassCount, FailCount: Integer;
  A, B, C, TA, TB, TC: Double;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure Check3(const What: string; EA, EB, EC, AA, AB, AC: Double);
begin
  Check((Abs(AA - EA) <= 1e-12 * (1 + Abs(EA))) and
    (Abs(AB - EB) <= 1e-12 * (1 + Abs(EB))) and
    (Abs(AC - EC) <= 1e-12 * (1 + Abs(EC))), What);
end;

begin
  PassCount := 0;
  FailCount := 0;

  RgbToHsv(1.0, 0.0, 0.0, A, B, C);
  Check3('rgb_to_hsv case 0 golden', 0.0, 1.0, 1.0, A, B, C);
  RgbToHls(1.0, 0.0, 0.0, A, B, C);
  Check3('rgb_to_hls case 0 golden', 0.0, 0.5, 1.0, A, B, C);
  RgbToYiq(1.0, 0.0, 0.0, A, B, C);
  Check3('rgb_to_yiq case 0 golden', 0.3, 0.599, 0.21299999999999997, A, B, C);
  RgbToHsv(0.0, 1.0, 0.0, A, B, C);
  Check3('rgb_to_hsv case 1 golden', 0.3333333333333333, 1.0, 1.0, A, B, C);
  RgbToHls(0.0, 1.0, 0.0, A, B, C);
  Check3('rgb_to_hls case 1 golden', 0.3333333333333333, 0.5, 1.0, A, B, C);
  RgbToYiq(0.0, 1.0, 0.0, A, B, C);
  Check3('rgb_to_yiq case 1 golden', 0.59, -0.2773, -0.5250999999999999, A, B, C);
  RgbToHsv(0.0, 0.0, 1.0, A, B, C);
  Check3('rgb_to_hsv case 2 golden', 0.6666666666666666, 1.0, 1.0, A, B, C);
  RgbToHls(0.0, 0.0, 1.0, A, B, C);
  Check3('rgb_to_hls case 2 golden', 0.6666666666666666, 0.5, 1.0, A, B, C);
  RgbToYiq(0.0, 0.0, 1.0, A, B, C);
  Check3('rgb_to_yiq case 2 golden', 0.11, -0.3217, 0.3121, A, B, C);
  RgbToHsv(0.0, 0.0, 0.0, A, B, C);
  Check3('rgb_to_hsv case 3 golden', 0.0, 0.0, 0.0, A, B, C);
  RgbToHls(0.0, 0.0, 0.0, A, B, C);
  Check3('rgb_to_hls case 3 golden', 0.0, 0.0, 0.0, A, B, C);
  RgbToYiq(0.0, 0.0, 0.0, A, B, C);
  Check3('rgb_to_yiq case 3 golden', 0.0, 0.0, 0.0, A, B, C);
  RgbToHsv(1.0, 1.0, 1.0, A, B, C);
  Check3('rgb_to_hsv case 4 golden', 0.0, 0.0, 1.0, A, B, C);
  RgbToHls(1.0, 1.0, 1.0, A, B, C);
  Check3('rgb_to_hls case 4 golden', 0.0, 1.0, 0.0, A, B, C);
  RgbToYiq(1.0, 1.0, 1.0, A, B, C);
  Check3('rgb_to_yiq case 4 golden', 0.9999999999999999, 5.2180482157382354e-17, 9.880984919163892e-17, A, B, C);
  RgbToHsv(0.5, 0.5, 0.5, A, B, C);
  Check3('rgb_to_hsv case 5 golden', 0.0, 0.0, 0.5, A, B, C);
  RgbToHls(0.5, 0.5, 0.5, A, B, C);
  Check3('rgb_to_hls case 5 golden', 0.0, 0.5, 0.0, A, B, C);
  RgbToYiq(0.5, 0.5, 0.5, A, B, C);
  Check3('rgb_to_yiq case 5 golden', 0.49999999999999994, 2.6090241078691177e-17, 4.940492459581946e-17, A, B, C);
  RgbToHsv(0.2, 0.4, 0.9, A, B, C);
  Check3('rgb_to_hsv case 6 golden', 0.6190476190476191, 0.7777777777777777, 0.9, A, B, C);
  RgbToHls(0.2, 0.4, 0.9, A, B, C);
  Check3('rgb_to_hls case 6 golden', 0.6190476190476191, 0.55, 0.7777777777777776, A, B, C);
  RgbToYiq(0.2, 0.4, 0.9, A, B, C);
  Check3('rgb_to_yiq case 6 golden', 0.395, -0.28065, 0.11344999999999998, A, B, C);
  RgbToHsv(0.9, 0.85, 0.1, A, B, C);
  Check3('rgb_to_hsv case 7 golden', 0.15625, 0.888888888888889, 0.9, A, B, C);
  RgbToHls(0.9, 0.85, 0.1, A, B, C);
  Check3('rgb_to_hls case 7 golden', 0.15625, 0.5, 0.8, A, B, C);
  RgbToYiq(0.9, 0.85, 0.1, A, B, C);
  Check3('rgb_to_yiq case 7 golden', 0.7825, 0.27122500000000005, -0.22342499999999998, A, B, C);
  RgbToHsv(0.15, 0.15, 0.9, A, B, C);
  Check3('rgb_to_hsv case 8 golden', 0.6666666666666666, 0.8333333333333333, 0.9, A, B, C);
  RgbToHls(0.15, 0.15, 0.9, A, B, C);
  Check3('rgb_to_hls case 8 golden', 0.6666666666666666, 0.525, 0.7894736842105262, A, B, C);
  RgbToYiq(0.15, 0.15, 0.9, A, B, C);
  Check3('rgb_to_yiq case 8 golden', 0.2325, -0.24127500000000002, 0.23407499999999998, A, B, C);
  RgbToHsv(1.0, 0.9, 0.9, A, B, C);
  Check3('rgb_to_hsv case 9 golden', 0.0, 0.09999999999999998, 1.0, A, B, C);
  RgbToHls(1.0, 0.9, 0.9, A, B, C);
  Check3('rgb_to_hls case 9 golden', 0.0, 0.95, 1.0, A, B, C);
  RgbToYiq(1.0, 0.9, 0.9, A, B, C);
  Check3('rgb_to_yiq case 9 golden', 0.9299999999999999, 0.05990000000000002, 0.021300000000000062, A, B, C);
  RgbToHsv(0.01, 0.02, 0.03, A, B, C);
  Check3('rgb_to_hsv case 10 golden', 0.5833333333333334, 0.6666666666666666, 0.03, A, B, C);
  RgbToHls(0.01, 0.02, 0.03, A, B, C);
  Check3('rgb_to_hls case 10 golden', 0.5833333333333334, 0.02, 0.4999999999999999, A, B, C);
  RgbToYiq(0.01, 0.02, 0.03, A, B, C);
  Check3('rgb_to_yiq case 10 golden', 0.0181, -0.009207, 0.0009909999999999984, A, B, C);
  RgbToHsv(0.75, 0.25, 0.5, A, B, C);
  Check3('rgb_to_hsv case 11 golden', 0.9166666666666666, 0.6666666666666666, 0.75, A, B, C);
  RgbToHls(0.75, 0.25, 0.5, A, B, C);
  Check3('rgb_to_hls case 11 golden', 0.9166666666666666, 0.5, 0.5, A, B, C);
  RgbToYiq(0.75, 0.25, 0.5, A, B, C);
  Check3('rgb_to_yiq case 11 golden', 0.42749999999999994, 0.21907500000000005, 0.18452500000000005, A, B, C);
  HsvToRgb(0.0, 1.0, 1.0, A, B, C);
  Check3('hsv_to_rgb case 0 golden', 1.0, 0.0, 0.0, A, B, C);
  HsvToRgb(0.3333333333333333, 1.0, 1.0, A, B, C);
  Check3('hsv_to_rgb case 1 golden', 0.0, 1.0, 0.0, A, B, C);
  HsvToRgb(0.5, 1.0, 1.0, A, B, C);
  Check3('hsv_to_rgb case 2 golden', 0.0, 1.0, 1.0, A, B, C);
  HsvToRgb(0.6666666666666666, 1.0, 1.0, A, B, C);
  Check3('hsv_to_rgb case 3 golden', 0.0, 0.0, 1.0, A, B, C);
  HsvToRgb(0.15625, 0.8888888888888888, 0.9, A, B, C);
  Check3('hsv_to_rgb case 4 golden', 0.9, 0.85, 0.10000000000000005, A, B, C);
  HsvToRgb(0.25, 0.5, 0.8, A, B, C);
  Check3('hsv_to_rgb case 5 golden', 0.6000000000000001, 0.8, 0.4, A, B, C);
  HsvToRgb(0.0, 0.0, 0.4, A, B, C);
  Check3('hsv_to_rgb case 6 golden', 0.4, 0.4, 0.4, A, B, C);
  HsvToRgb(1.0, 1.0, 1.0, A, B, C);
  Check3('hsv_to_rgb case 7 golden', 1.0, 0.0, 0.0, A, B, C);
  HsvToRgb(1.25, 0.5, 0.8, A, B, C);
  Check3('hsv_to_rgb case 8 golden', 0.6000000000000001, 0.8, 0.4, A, B, C);
  HsvToRgb(-0.25, 0.5, 0.8, A, B, C);
  Check3('hsv_to_rgb case 9 golden', 0.8, 0.4, 1.0, A, B, C);
  HsvToRgb(-0.1, 0.3, 0.7, A, B, C);
  Check3('hsv_to_rgb case 10 golden', 0.7, 0.364, 0.48999999999999994, A, B, C);
  HlsToRgb(0.0, 0.5, 1.0, A, B, C);
  Check3('hls_to_rgb case 0 golden', 1.0, 0.0, 0.0, A, B, C);
  HlsToRgb(0.3333333333333333, 0.5, 1.0, A, B, C);
  Check3('hls_to_rgb case 1 golden', 0.0, 1.0, 0.0, A, B, C);
  HlsToRgb(0.5, 0.25, 0.5, A, B, C);
  Check3('hls_to_rgb case 2 golden', 0.125, 0.37499999999999994, 0.375, A, B, C);
  HlsToRgb(0.75, 0.6, 0.4, A, B, C);
  Check3('hls_to_rgb case 3 golden', 0.5999999999999999, 0.43999999999999995, 0.76, A, B, C);
  HlsToRgb(0.3, 0.4, 0.0, A, B, C);
  Check3('hls_to_rgb case 4 golden', 0.4, 0.4, 0.4, A, B, C);
  HlsToRgb(1.2, 0.5, 0.5, A, B, C);
  Check3('hls_to_rgb case 5 golden', 0.6500000000000002, 0.75, 0.25, A, B, C);
  HlsToRgb(-0.2, 0.5, 0.5, A, B, C);
  Check3('hls_to_rgb case 6 golden', 0.6499999999999999, 0.25, 0.75, A, B, C);
  HlsToRgb(0.9, 0.1, 0.9, A, B, C);
  Check3('hls_to_rgb case 7 golden', 0.19, 0.010000000000000009, 0.11799999999999998, A, B, C);
  YiqToRgb(0.3, 0.599, 0.213, A, B, C);
  Check3('yiq_to_rgb case 0 golden', 1.0, 0.0, 1.1102230246251565e-16, A, B, C);
  YiqToRgb(0.59, -0.2773, -0.5251, A, B, C);
  Check3('yiq_to_rgb case 1 golden', 0.0, 1.0, 0.0, A, B, C);
  YiqToRgb(0.5, 0.0, 0.0, A, B, C);
  Check3('yiq_to_rgb case 2 golden', 0.5, 0.5, 0.5, A, B, C);
  YiqToRgb(1.0, 1.0, 0.0, A, B, C);
  Check3('yiq_to_rgb case 3 golden', 1.0, 0.7252123537010217, 0.0, A, B, C);
  YiqToRgb(0.0, -1.0, 0.0, A, B, C);
  Check3('yiq_to_rgb case 4 golden', 0.0, 0.27478764629897834, 1.0, A, B, C);
  YiqToRgb(0.7825, 0.271225, -0.223425, A, B, C);
  Check3('yiq_to_rgb case 5 golden', 0.8999999999999999, 0.8500000000000001, 0.09999999999999998, A, B, C);

  { exact simple goldens }
  RgbToHsv(1, 0, 0, A, B, C);
  Check((A = 0) and (B = 1) and (C = 1), 'rgb_to_hsv red exact golden');
  RgbToHsv(0, 0, 0, A, B, C);
  Check((A = 0) and (B = 0) and (C = 0), 'rgb_to_hsv black exact golden');
  HsvToRgb(0, 0, 0.4, A, B, C);
  TA := 0.4;  { via Double var: bare literal in comparison folds to Single }
  Check((A = TA) and (B = TA) and (C = TA), 'hsv_to_rgb gray exact golden');
  TA := 0.3333333333333333;
  TB := 0.16666666666666666;
  TC := 0.6666666666666666;
  Check((OneThird = TA) and (OneSixth = TB) and (TwoThird = TC),
    'constants golden');

  { round trips (property checks in addition to goldens) }
  RgbToHsv(0.2, 0.4, 0.9, TA, TB, TC);
  HsvToRgb(TA, TB, TC, A, B, C);
  Check3('hsv round trip golden', 0.2, 0.4, 0.9, A, B, C);
  RgbToHls(0.75, 0.25, 0.5, TA, TB, TC);
  HlsToRgb(TA, TB, TC, A, B, C);
  Check3('hls round trip golden', 0.75, 0.25, 0.5, A, B, C);
  RgbToYiq(0.2, 0.4, 0.9, TA, TB, TC);
  YiqToRgb(TA, TB, TC, A, B, C);
  Check3('yiq round trip golden', 0.2, 0.4, 0.9, A, B, C);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
