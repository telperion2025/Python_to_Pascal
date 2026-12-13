program test_ZipImport;

{ Console test runner for ZipImport. Expected values
  from real CPython 3.12 zipimporter probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, ZipApp, ZipImport, Tempfile;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass, Scratch, Src, Arc: string;
  Zi, Zi2: TZipImporter;
  Spec: TModuleSpecInfo;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;

procedure WriteTextFile(const Path, Content: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Length(Content) > 0 then
      FS.Write(Content[1], Length(Content));
  finally
    FS.Free;
  end;
end;

function BytesText(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I + 1] := Chr(Data[I]);
end;

begin
  PassCount := 0;
  FailCount := 0;
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_zipimport_test';
  ForceDirectories(Scratch + '/src/pkg');
  ForceDirectories(Scratch + '/src/nspkg');
  Src := Scratch + '/src';
  WriteTextFile(Src + '/__main__.py', 'print(1)' + #10);
  WriteTextFile(Src + '/mod.py', 'X = 42' + #10);
  WriteTextFile(Src + '/pkg/__init__.py', 'Y = 7' + #10);
  WriteTextFile(Src + '/pkg/sub.py', 'Z = 9' + #10);
  WriteTextFile(Src + '/nspkg/thing.py', 'W = 3' + #10);
  Arc := Scratch + '/app.pyz';
  Check(CreateArchive(Src, Arc), 'archive create golden');

  Zi := TZipImporter.Create(Arc);
  CheckStr(Arc, Zi.Archive, 'archive attr golden');
  CheckStr('', Zi.Prefix, 'prefix empty golden');

  Spec := Zi.FindSpec('mod');
  Check(Spec.Found and Spec.HasOrigin, 'find_spec mod golden');
  CheckStr(Arc + '/mod.py', Spec.Origin, 'find_spec mod origin golden');
  Check(not Spec.IsNamespacePackage, 'mod not namespace golden');
  Check(Length(Spec.SubmoduleSearchLocations) = 0,
    'mod no search locations golden');

  Spec := Zi.FindSpec('pkg');
  Check(Spec.Found and Spec.HasOrigin, 'find_spec pkg golden');
  CheckStr(Arc + '/pkg/__init__.py', Spec.Origin, 'pkg origin golden');
  Check((Length(Spec.SubmoduleSearchLocations) = 1) and
    (Spec.SubmoduleSearchLocations[0] = Arc + '/pkg'),
    'pkg search locations golden');

  Spec := Zi.FindSpec('pkg.sub');
  Check(not Spec.Found, 'find_spec dotted none golden');

  Spec := Zi.FindSpec('nspkg');
  Check(Spec.Found and Spec.IsNamespacePackage, 'namespace golden');
  Check(not Spec.HasOrigin, 'namespace no origin golden');
  Check((Length(Spec.SubmoduleSearchLocations) = 1) and
    (Spec.SubmoduleSearchLocations[0] = Arc + '/nspkg'),
    'namespace locations golden');

  Spec := Zi.FindSpec('nope');
  Check(not Spec.Found, 'find_spec missing golden');

  CheckStr('X = 42' + #10, Zi.GetSource('mod'), 'get_source golden');
  CheckStr(Arc + '/mod.py', Zi.GetFilename('mod'),
    'get_filename golden');
  CheckStr(Arc + '/pkg/__init__.py', Zi.GetFilename('pkg'),
    'get_filename pkg golden');
  Check(Zi.IsPackage('pkg'), 'is_package pkg golden');
  Check(not Zi.IsPackage('mod'), 'is_package mod golden');
  CheckStr('X = 42' + #10, BytesText(Zi.GetData('mod.py')),
    'get_data rel golden');
  CheckStr('X = 42' + #10, BytesText(Zi.GetData(Arc + '/mod.py')),
    'get_data full golden');
  CheckStr('X = 42' + #10, BytesText(Zi.GetCodeBytes('mod')),
    'get_code bytes golden');

  ResetCatch;
  try Zi.GetSource('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EZipImportError', EClass, 'get_source missing class golden');
  CheckStr('can''t find module ''nope''', EMsg, 'get_source missing msg golden');

  ResetCatch;
  try Zi.IsPackage('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('can''t find module ''nope''', EMsg, 'is_package missing msg golden');

  ResetCatch;
  try Zi.GetData(Arc + '/nope.py');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EZipImportOSError', EClass, 'get_data missing class golden');
  CheckStr('[Errno 0] : ''nope.py''', EMsg, 'get_data missing msg golden');
  Zi.Free;

  { prefixed importer }
  Zi2 := TZipImporter.Create(Arc + '/pkg');
  CheckStr(Arc, Zi2.Archive, 'prefix archive golden');
  CheckStr('pkg/', Zi2.Prefix, 'prefix value golden');
  Spec := Zi2.FindSpec('sub');
  Check(Spec.Found, 'prefix find_spec golden');
  CheckStr(Arc + '/pkg/sub.py', Spec.Origin, 'prefix origin golden');
  CheckStr('Z = 9' + #10, Zi2.GetSource('sub'), 'prefix source golden');
  Zi2.Free;

  { constructor errors }
  ResetCatch;
  try Zi := TZipImporter.Create(Scratch + '/nope.pyz');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  CheckStr('EZipImportError', EClass, 'missing archive class golden');
  CheckStr('not a Zip file', EMsg, 'missing archive msg golden');

  WriteTextFile(Scratch + '/bad.pyz', 'not a zip');
  ResetCatch;
  try Zi := TZipImporter.Create(Scratch + '/bad.pyz');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'bad zip raises golden');
  CheckStr(Format('can''t read Zip file: ''%s''',
    [Scratch + '/bad.pyz']), EMsg, 'bad zip msg golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
