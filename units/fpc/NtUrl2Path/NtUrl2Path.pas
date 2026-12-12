unit NtUrl2Path;

{ NtUrl2Path - Pascal port of Python's nturl2path module.

  Transliterated from CPython 3.12 Lib/nturl2path.py:
  url2pathname() (///, //localhost/ and '|' drive handling)
  and pathname2url() (backslash conversion, //?/ and //?/UNC/
  prefixes, drive quoting) on top of the UrlParser unit's
  quote/unquote (urllib.parse).

  Documented adaptations:
  - CPython raises OSError('Bad URL: ...') /
    OSError('Bad path: ...'); here both raise
    ENtUrl2PathError with the same message text. The
    IndexError CPython propagates for an empty drive
    component ('string index out of range') also maps to
    ENtUrl2PathError with that message (documented). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  ENtUrl2PathError = class(Exception);

function Url2Pathname(const Url: string): string;
function Pathname2Url(const P: string): string;

implementation

uses
  PyTypes, UrlParser;

function SplitAll(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) do
    if S[I] = Sep then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
end;

function SplitMax(const S: string; Sep: Char;
  MaxSplit: Integer): TStringArray;
var
  I, Start, Splits: Integer;
begin
  Result := nil;
  Start := 1;
  Splits := 0;
  for I := 1 to Length(S) do
    if (S[I] = Sep) and (Splits < MaxSplit) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
      Inc(Splits);
    end;
  SetLength(Result, Length(Result) + 1);
  Result[High(Result)] := Copy(S, Start, Length(S) - Start + 1);
end;

function IsAsciiLetter(C: Char): Boolean;
begin
  Result := ((C >= 'A') and (C <= 'Z')) or
    ((C >= 'a') and (C <= 'z'));
end;

function Url2Pathname(const Url: string): string;
var
  U, Drive, Tail: string;
  Comp: TStringArray;
begin
  U := Url;
  if Copy(U, 1, 3) = '///' then
    U := Copy(U, 3, Length(U) - 2)
  else if Copy(U, 1, 12) = '//localhost/' then
    U := Copy(U, 12, Length(U) - 11);
  if Copy(U, 1, 3) = '///' then
    U := Copy(U, 2, Length(U) - 1);
  U := StringReplace(U, ':', '|', [rfReplaceAll]);
  if Pos('|', U) = 0 then
    Exit(Unquote(StringReplace(U, '/', '\', [rfReplaceAll])));
  Comp := SplitAll(U, '|');
  if Length(Comp) <> 2 then
    raise ENtUrl2PathError.Create('Bad URL: ' + U);
  if Comp[0] = '' then
    raise ENtUrl2PathError.Create('string index out of range');
  if not IsAsciiLetter(Comp[0][Length(Comp[0])]) then
    raise ENtUrl2PathError.Create('Bad URL: ' + U);
  Drive := UpCase(Comp[0][Length(Comp[0])]);
  Tail := Unquote(StringReplace(Comp[1], '/', '\',
    [rfReplaceAll]));
  Result := Drive + ':' + Tail;
end;

function Pathname2Url(const P: string): string;
var
  PP, Drive, Tail: string;
  Comp: TStringArray;
begin
  PP := StringReplace(P, '\', '/', [rfReplaceAll]);
  if Copy(PP, 1, 4) = '//?/' then
  begin
    PP := Copy(PP, 5, Length(PP) - 4);
    if UpperCase(Copy(PP, 1, 4)) = 'UNC/' then
      PP := '//' + Copy(PP, 5, Length(PP) - 4)
    else if (Length(PP) < 2) or (PP[2] <> ':') then
      raise ENtUrl2PathError.Create('Bad path: ' + PP);
  end;
  if Pos(':', PP) = 0 then
    Exit(Quote(PP));
  Comp := SplitMax(PP, ':', 2);
  if (Length(Comp) <> 2) or (Length(Comp[0]) > 1) then
    raise ENtUrl2PathError.Create('Bad path: ' + PP);
  Drive := Quote(UpperCase(Comp[0]));
  Tail := Quote(Comp[1]);
  Result := '///' + Drive + ':' + Tail;
end;

end.
