program test_LineCache;

{ Console test runner for LineCache. The steps in linecache_goldens.inc ran in
  real CPython 3.12 first; src/linecache_goldens.py explains them. Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, PyTypes, PyErrors, StringX,
  TestKit, ServerKit, LineCache;

{$I linecache_goldens.inc}

var
  Dir: string;

function Full(const Name: string): string;
begin
  Result := StringReplace(Name, '<dir>', Dir, [rfReplaceAll]);
end;

function LoadModule(const Name: string; out Source: string): Boolean;
begin
  Source := '';
  Result := Name <> 'none';
  if Name = 'fails' then
    raise EPyImportError.Create(Name);
  if Result and (Name <> 'empty') then
    Source := 'one ' + Name + #13#10'two'#13'three'#11'four'#$C2#$85 +
      'five'#$E2#$80#$A8'six'#10#10'seven';
end;

procedure RemoveTree(const Name: string);
var
  R: TSearchRec;
begin
  if FindFirst(Name + '/*', faAnyFile, R) = 0 then
  begin
    repeat
      if (R.Name = '.') or (R.Name = '..') then
        Continue;
      if (R.Attr and faDirectory) <> 0 then
        RemoveTree(Name + '/' + R.Name)
      else
        DeleteFile(Name + '/' + R.Name);
    until FindNext(R) <> 0;
    FindClose(R);
  end;
  RemoveDir(Name);
end;

procedure WriteFile(const Name, Content: string);
var
  F: File;
begin
  ForceDirectories(ExtractFileDir(Name));
  Assign(F, Name);
  Rewrite(F, 1);
  if Content <> '' then
    BlockWrite(F, Content[1], Length(Content));
  Close(F);
end;

procedure EndAll;
begin
  if Dir <> '' then
    RemoveTree(Dir);
  Dir := StringReplace(GetTempFileName('', 'lines'), '\', '/',
    [rfReplaceAll]);
  DeleteFile(Dir);
  CreateDir(Dir);
  ClearCache;
  SearchPath := nil;
end;

function DoStep(const Verb: string; const A: TStringArray): string;
var
  Name: string;
  I: Integer;
begin
  Result := '';
  Name := Full(KitArg(A, 0));
  case Verb of
    '': EndAll;
    'file': WriteFile(Dir + '/' + Name, KitArg(A, 1));
    'touch': FileSetDate(Name, DateTimeToFileDate(EncodeDate(1990, 1, 1)));
    'remove': DeleteFile(Name);
    'line': Result := PythonReprStr(GetLine(Name, StrToInt(A[1])));
    'lines': Result := KitStrList(GetLines(Name));
    'update': Result := KitStrList(UpdateCache(Name));
    'check':
      if A = nil then
        CheckCache
      else
        CheckCache(Name);
    'clear': ClearCache;
    'cached': Result := KitBool(IsCached(Name));
    'lazy': Result := KitBool(LazyCache(Name, KitArg(A, 1), @LoadModule));
    'path':
      begin
        SearchPath := Copy(A);
        for I := 0 to High(SearchPath) do
          SearchPath[I] := Full(SearchPath[I]);
      end;
    'encoding': Result := DetectEncoding(KitArg(A, 0), KitArg(A, 1));
  else
    Result := 'unknown verb';
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  CheckInt(1, Length(SearchPath), 'the search path at the start');
  EndAll;
  KitRun(STEPS, @DoStep);
  RemoveTree(Dir);
  Halt(TestFinish);
end.
