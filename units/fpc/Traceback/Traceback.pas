unit Traceback;

{ Traceback - Pascal port of Python's traceback module
  (subset).

  Ported from CPython 3.12 Lib/traceback.py formatting
  semantics: format_exception / format_exception_only /
  format_tb / format_stack / format_exc over explicit
  frame records, including frame-line formatting with
  source lines, SyntaxError location/caret rendering,
  and exception chaining (__context__/__cause__).

  Documented gaps and adaptations:
  - Pascal exceptions carry no traceback frames: frame
    lists are supplied by the caller in TExcInfo.Frames
    (oldest first, as extract_tb yields). There is no
    automatic capture from the runtime exception state.
  - Exception groups (BaseExceptionGroup) are not
    formatted specially (documented).
  - Truncation (limit=), FrameSummary lazy linecache
    lookup and StackSummary internals are not ported;
    source text comes from TFrameInfo.Line. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes;

type
  TFrameInfo = record
    Filename: string;
    Lineno: Integer;
    Name: string;
    Line: string;
  end;

  TFrameArray = array of TFrameInfo;

  PExcInfo = ^TExcInfo;
  TExcInfo = record
    ExcTypeName: string;
    Message: string;
    Frames: TFrameArray;
    IsSyntaxError: Boolean;
    SyntaxFilename: string;
    SyntaxLineno: Integer;
    SyntaxText: string;
    SyntaxOffset: Integer;
    SyntaxEndOffset: Integer;
    Context: PExcInfo;
    IsCause: Boolean;
  end;

function MakeExcInfo(E: Exception): TExcInfo;
function FormatFrameLine(const F: TFrameInfo): TStringArray;
function FormatTb(const Frames: TFrameArray): TStringArray;
function FormatStack(const Frames: TFrameArray): TStringArray;
function FormatExceptionOnly(const Info: TExcInfo): TStringArray;
function FormatException(const Info: TExcInfo): TStringArray;
function FormatExc(const Info: TExcInfo): string;
procedure PrintExcToStream(const Info: TExcInfo;
  OutStream: TStream);

implementation

function MakeExcInfo(E: Exception): TExcInfo;
begin
  Result.ExcTypeName := E.ClassName;
  Result.Message := E.Message;
  Result.Frames := nil;
  Result.IsSyntaxError := False;
  Result.Context := nil;
  Result.IsCause := False;
end;

procedure AppendLine(var Arr: TStringArray; const S: string);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := S;
end;

function StripWs(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and (S[A] <= ' ') do
    Inc(A);
  while (B >= A) and (S[B] <= ' ') do
    Dec(B);
  if A > B then
    Exit('');
  Result := Copy(S, A, B - A + 1);
end;

function RTrimWs(const S: string): string;
var
  B: Integer;
begin
  B := Length(S);
  while (B >= 1) and (S[B] <= ' ') do
    Dec(B);
  Result := Copy(S, 1, B);
end;

function FormatFrameLine(const F: TFrameInfo): TStringArray;
begin
  Result := nil;
  AppendLine(Result, Format('  File "%s", line %d',
    [F.Filename, F.Lineno]) +
    ', in ' + F.Name + #10);
  if Trim(F.Line) <> '' then
    AppendLine(Result, '    ' + StripWs(F.Line) + #10);
end;

function FormatTb(const Frames: TFrameArray): TStringArray;
var
  I: Integer;
  Part: TStringArray;
  J: Integer;
begin
  Result := nil;
  for I := 0 to High(Frames) do
  begin
    Part := FormatFrameLine(Frames[I]);
    for J := 0 to High(Part) do
      AppendLine(Result, Part[J]);
  end;
end;

function FormatStack(const Frames: TFrameArray): TStringArray;
begin
  Result := FormatTb(Frames);
end;

function FormatExceptionOnly(const Info: TExcInfo): TStringArray;
var
  I, Carets, Spaces: Integer;
  CaretLine: string;
begin
  Result := nil;
  if Info.IsSyntaxError then
  begin
    if Info.SyntaxFilename <> '' then
      AppendLine(Result, Format('  File "%s", line %d',
        [Info.SyntaxFilename, Info.SyntaxLineno]) + #10);
    if Info.SyntaxText <> '' then
    begin
      AppendLine(Result, '    ' + RTrimWs(Info.SyntaxText) + #10);
      if Info.SyntaxOffset > 0 then
      begin
        Spaces := 4 + (Info.SyntaxOffset - 1);
        CaretLine := '';
        for I := 1 to Spaces do
          CaretLine := CaretLine + ' ';
        Carets := 1;
        if (Info.SyntaxEndOffset > Info.SyntaxOffset) then
          Carets := Info.SyntaxEndOffset - Info.SyntaxOffset;
        for I := 1 to Carets do
          CaretLine := CaretLine + '^';
        AppendLine(Result, CaretLine + #10);
      end;
    end;
  end;
  AppendLine(Result, Info.ExcTypeName + ': ' + Info.Message + #10);
end;

procedure AppendLines(var Arr: TStringArray;
  const Src: TStringArray);
var
  I: Integer;
begin
  for I := 0 to High(Src) do
    AppendLine(Arr, Src[I]);
end;

function FormatException(const Info: TExcInfo): TStringArray;
begin
  Result := nil;
  if Info.Context <> nil then
  begin
    AppendLines(Result, FormatException(Info.Context^));
    AppendLine(Result, #10);
    if Info.IsCause then
      AppendLine(Result,
        'The above exception was the direct cause of ' +
        'the following exception:' + #10)
    else
      AppendLine(Result,
        'During handling of the above exception, ' +
        'another exception occurred:' + #10);
    AppendLine(Result, #10);
  end;
  AppendLine(Result,
    'Traceback (most recent call last):' + #10);
  AppendLines(Result, FormatTb(Info.Frames));
  AppendLines(Result, FormatExceptionOnly(Info));
end;

function FormatExc(const Info: TExcInfo): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := FormatException(Info);
  Result := '';
  for I := 0 to High(Lines) do
    Result := Result + Lines[I];
end;

procedure PrintExcToStream(const Info: TExcInfo;
  OutStream: TStream);
var
  S: string;
begin
  S := FormatExc(Info);
  if Length(S) > 0 then
    OutStream.Write(S[1], Length(S));
end;

end.
