program bench_re;
{ re benchmark: log-line parsing (findall), whitespace collapse (sub)
  and split over deterministic generated text. Python counterpart:
  bench_re.py with the same LCG data. See bench/README.md. }
{$mode objfpc}{$H+}
uses SysUtils, Re;
const
  N = 50000;
var
  Lines: array of string;
  Text: string;
  I: Integer;
  State: Cardinal;
  T0: QWord;
  TotalMs: Int64;
  Count: Int64;
  Found: TReStringMatches;
  Out2: TStringArray;
  Subbed: string;

function NextRand: Cardinal;
begin
  State := Cardinal(UInt64(State) * UInt64(1103515245) + 12345);
  Result := (State shr 8) and $FFFFFF;
end;

begin
  SetLength(Lines, N);
  State := 987654321;
  Text := '';
  for I := 0 to N - 1 do
  begin
    Lines[I] := '2026-12-11T10:00:00 INFO worker-' +
      IntToStr(NextRand mod 64) + ' processed item ' +
      IntToStr(NextRand mod 100000) + ' in ' +
      IntToStr(NextRand mod 900 + 10) + 'ms status=ok';
    Text := Text + Lines[I] + '   ';
  end;

  T0 := GetTickCount64;
  Count := 0;
  for I := 0 to N - 1 do
  begin
    Found := ReFindAllGroups('^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2}:\d{2}) (\w+) worker-(\d+) processed item (\d+) in (\d+)ms',
      Lines[I]);
    Count := Count + Length(Found);
  end;
  TotalMs := GetTickCount64 - T0;

  T0 := GetTickCount64;
  Subbed := ReSub('\s+', ' ', Text);
  WriteLn('re_sub_ms=', GetTickCount64 - T0, ' len=', Length(Subbed));

  T0 := GetTickCount64;
  Out2 := ReSplit('\s+', Text);
  WriteLn('re_split_ms=', GetTickCount64 - T0, ' parts=', Length(Out2));

  WriteLn('re_findall_ms=', TotalMs, ' lines=', N, ' matched=', Count);
  WriteLn('checksum=', Length(Subbed) + Length(Out2) + Count);
end.
