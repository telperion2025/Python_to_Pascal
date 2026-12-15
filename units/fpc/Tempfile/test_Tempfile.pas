program test_Tempfile;

{ Console test runner for Tempfile. Naming/message behaviour
  probed from real CPython 3.12 tempfile 2026-12-11 (random
  suffixes are shape-checked, never golden-compared).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Tempfile, Shutil
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

var
  Scratch, P1, P2, EMsg: string;
  Caught: Boolean;
  Fd: Integer;
  NT: TNamedTemporaryFile;
  TD: TTemporaryDirectory;
  FS: TFileStream;
  Data: TByteArray;

function IsLowerAlnum(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    if not (((S[I] >= 'a') and (S[I] <= 'z')) or
      ((S[I] >= '0') and (S[I] <= '9'))) then
      Exit(False);
end;

function BaseName(const P: string): string;
var
  I: Integer;
begin
  Result := P;
  for I := Length(P) downto 1 do
    if (P[I] = '/') {$IFDEF WINDOWS}or (P[I] = '\'){$ENDIF} then
    begin
      Result := System.Copy(P, I + 1, Length(P) - I);
      Exit;
    end;
end;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

begin
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_tempfile_test';
  if DirectoryExists(Scratch) then
    RmTree(Scratch, True);
  ForceDirectories(Scratch);

  { gettempdir: exists, no trailing delimiter }
  P1 := GetTempDir;
  Check(DirectoryExists(P1), 'gettempdir exists golden');
  Check((Length(P1) = 1) or (P1[Length(P1)] <> PathDelim),
    'gettempdir no trailing slash golden');

  { mkstemp path shape + existence + uniqueness }
  P1 := MkstempPath('.txt', 'pre_', Scratch);
  Check(FileExists(P1), 'mkstemp exists golden');
  CheckStr('pre_', System.Copy(BaseName(P1), 1, 4), 'mkstemp prefix golden');
  CheckStr('.txt', System.Copy(BaseName(P1),
    Length(BaseName(P1)) - 3, 4), 'mkstemp suffix golden');
  CheckInt(4 + 8 + 4, Length(BaseName(P1)), 'mkstemp name len golden');
  Check(IsLowerAlnum(System.Copy(BaseName(P1), 5, 8)),
    'mkstemp random chars golden');
  P2 := MkstempPath('.txt', 'pre_', Scratch);
  Check(P1 <> P2, 'mkstemp unique golden');
  DeleteFile(P1);
  DeleteFile(P2);

  { mkstemp fd variant }
  Mkstemp('', 'fd_', Scratch, Fd, P1);
  Check(Fd >= 0, 'mkstemp fd golden');
  Check(FileExists(P1), 'mkstemp fd file golden');
  {$IFDEF UNIX}
  BaseUnix.FpClose(Fd);
  {$ENDIF}
  DeleteFile(P1);

  { mkdtemp }
  P1 := Mkdtemp('_suf', 'd_', Scratch);
  Check(DirectoryExists(P1), 'mkdtemp exists golden');
  CheckStr('d_', System.Copy(BaseName(P1), 1, 2), 'mkdtemp prefix golden');
  CheckStr('_suf', System.Copy(BaseName(P1),
    Length(BaseName(P1)) - 3, 4), 'mkdtemp suffix golden');
  CheckInt(2 + 8 + 4, Length(BaseName(P1)), 'mkdtemp name len golden');
  RmTree(P1, False);

  { mkstemp in a missing directory: CPython 3.12 raises
    FileNotFoundError "[Errno 2] ..." with the random name. }
  ResetCatch;
  try
    P1 := MkstempPath('', 'tmp', Scratch + '/no_such_dir');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'mkstemp missing dir raises golden');
  Check(Pos('[Errno 2] No such file or directory:', EMsg) = 1,
    'mkstemp missing dir msg prefix golden');

  { mkdtemp in a missing directory: CPython 3.12 raises the same
    FileNotFoundError at once (it only retries FileExistsError). }
  ResetCatch;
  try
    P1 := Mkdtemp('', 'tmp', Scratch + '/no_such_dir');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'mkdtemp missing dir raises golden');
  Check(Pos('[Errno 2] No such file or directory:', EMsg) = 1,
    'mkdtemp missing dir msg prefix golden');

  { NamedTemporaryFile: write/read, delete-on-close default }
  NT := TNamedTemporaryFile.Create('.log', 'nt_', Scratch);
  NT.WriteText('hello-tf');
  Data := NT.ReadAllBytes;
  CheckInt(8, Length(Data), 'named write len golden');
  P2 := '';
  for Fd := 0 to High(Data) do
    P2 := P2 + Chr(Data[Fd]);
  CheckStr('hello-tf', P2, 'named readback golden');
  P1 := NT.Name;
  Check(FileExists(P1), 'named exists while open golden');
  NT.Close;
  Check(not FileExists(P1), 'named deleted on close golden');
  NT.Free;

  { NamedTemporaryFile with DeleteOnClose=False persists }
  NT := TNamedTemporaryFile.Create('', 'keep_', Scratch, False);
  P1 := NT.Name;
  NT.Close;
  NT.Free;
  Check(FileExists(P1), 'named keep-on-close golden');
  DeleteFile(P1);

  { TemporaryDirectory: cleanup removes the tree }
  TD := TTemporaryDirectory.Create('', 'td_', Scratch);
  P1 := TD.Name;
  Check(DirectoryExists(P1), 'tempdir exists golden');
  TD.Cleanup;
  Check(not DirectoryExists(P1), 'tempdir cleanup golden');
  ResetCatch;
  try
    TD.Cleanup;
  except
    on E: Exception do
      Caught := True;
  end;
  Check(not Caught, 'tempdir double cleanup golden');
  TD.Free;

  { TemporaryDirectory destructor cleans up silently }
  TD := TTemporaryDirectory.Create('', 'td2_', Scratch);
  P1 := TD.Name;
  TD.Free;
  Check(not DirectoryExists(P1), 'tempdir destructor cleanup golden');

  { TemporaryFileStream: unnamed writable stream }
  FS := TemporaryFileStream;
  FS.WriteBuffer('xyz', 3);
  FS.Seek(0, soFromBeginning);
  CheckInt(3, Integer(FS.Size), 'temporaryfile size golden');
  FS.Free;

  RmTree(Scratch, False);
  Check(not DirectoryExists(Scratch), 'cleanup golden');

  if TestFinish <> 0 then
    Halt(1);
end.
