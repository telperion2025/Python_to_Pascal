program test_ImportlibResources;

{ Test of ImportlibResources. The steps in importlibresources_goldens.inc
  come from src/resources_goldens.py, with the answers of CPython 3.12.13.
  ImportKit has the verbs of Importlib, and this program those of
  importlib.resources and those that make archives. }

{$mode objfpc}{$H+}
{$modeswitch arrayoperators}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, StringX, Binascii, TestKit,
  ServerKit, Importlib, ImportKit, ZipImport, PathLib, ImportlibResources;

{$I importlibresources_goldens.inc}

const
  DOSTIME = 4 shl 11 or 5 shl 5 or 3;
  DOSDATE = (2001 - 1980) shl 9 or 2 shl 5 or 3;

var
  Comment, Body, Central: RawByteString;
  Count: Integer;

{ ---- archives, as in test_ZipImport ---- }

function LE(V: Int64; Size: Integer): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Size - 1 do
    Result := Result + Chr((V shr (8 * I)) and $FF);
end;

procedure Add(const Name: string; const Data: RawByteString);
var
  Head: RawByteString;
begin
  Head := LE(20, 2) + LE(0, 2) + LE(0, 2) + LE(DOSTIME, 2) +
    LE(DOSDATE, 2) + LE(Crc32(Bytes(Data), 0), 4) + LE(Length(Data), 4) +
    LE(Length(Data), 4) + LE(Length(Name), 2) + LE(0, 2);
  Central := Central + 'PK'#1#2#20#0 + Head + LE(0, 10) +
    LE(Length(Body), 4) + Name;
  Body := Body + 'PK'#3#4 + Head + Name + Data;
  Inc(Count);
end;

{ ---- the values ---- }

{ repr() with < for the backslash, which looks like the path separator of
  Windows }
function RR(const S: string): string;
begin
  Result := StringReplace(S, '\', '<', [rfReplaceAll]);
end;

function StrRepr(const S: string): string;
begin
  Result := RR(PythonReprStr(S));
end;

function BytesRepr(const B: TByteArray): string;
var
  S: string;
begin
  S := Raw(B);
  Result := KitBytesList([S]);
  Result := RR(Copy(Result, 2, Length(Result) - 2));
end;

function Tv(const Name: string): ITraversable;
begin
  Result := GetVar(Name) as ITraversable;
end;

function Rd(const Name: string): IResourceReader;
begin
  Result := GetVar(Name) as IResourceReader;
end;

function Kind(const T: ITraversable): string;
var
  P: IPathTraversable;
begin
  if Supports(T, IPathTraversable, P) then
    Result := 'Path'
  else if T.TypeName = 'Path' then
    Result := 'ZipPath'
  else
    Result := T.TypeName;
end;

function Show(const T: ITraversable): string;
begin
  Result := Kind(T) + ' ' + PythonReprStr(T.Name);
end;

function Keep(const Name: string; const T: ITraversable): string;
begin
  SetVar(Name, T);
  Result := Show(T);
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  S: string;
begin
  for I := 1 to High(A) do
  begin
    S := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > S) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := S;
  end;
end;

function Joined(A: TStringArray): string;
var
  I: Integer;
begin
  SortStrings(A);
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + A[I];
  end;
end;

function ShowDir(const T: ITraversable): string;
var
  Items: TTraversableArray;
  Names: TStringArray;
  I: Integer;
begin
  Items := T.IterDir;
  Names := nil;
  for I := 0 to High(Items) do
    Names := Names + [Show(Items[I])];
  Result := Joined(Names);
end;

function ReadStream(S: TStream; Binary: Boolean): string;
var
  B: TByteArray;
begin
  B := nil;
  try
    SetLength(B, S.Size);
    if Length(B) > 0 then
      S.ReadBuffer(B[0], Length(B));
  finally
    S.Free;
  end;
  if Binary then
    Result := BytesRepr(B)
  else
    Result := StrRepr(Raw(B));
end;

function Slashed(const S: string): string;
begin
  Result := StringReplace(S, '\', '/', [rfReplaceAll]);
end;

{ files_of: the files below P, with their contents }
procedure FilesBelow(const P: TPath; const Rel: string;
  var Out: TStringArray);
var
  Items: TPathArray;
  I: Integer;
  Name: string;
begin
  Items := PathIterDir(P);
  for I := 0 to High(Items) do
  begin
    Name := Rel + PurePathName(Items[I].Pure);
    if PathIsDir(Items[I]) then
      FilesBelow(Items[I], Name + '/', Out)
    else
      Out := Out + [Name + '=' + BytesRepr(PathReadBytes(Items[I]))];
  end;
end;

function FilesOf(const P: TPath): string;
var
  Out: TStringArray;
  I: Integer;
begin
  Out := nil;
  FilesBelow(P, '', Out);
  SortStrings(Out);
  Result := '';
  for I := 0 to High(Out) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + Out[I];
  end;
end;

function IsOwn(const P: TPath): Boolean;
begin
  Result := Pos(Slashed(Temp), Slashed(PathStr(P))) = 1;
end;

function OwnText(const P: TPath): string;
begin
  if IsOwn(P) then
    Result := 'own'
  else
    Result := 'temp';
end;

function AsFileStep(const T: ITraversable): string;
var
  R: IResourcePath;
  P: TPath;
  What, Name: string;
begin
  R := AsFile(T);
  P := R.Path;
  if PathIsDir(P) then
    What := 'dir ' + FilesOf(P)
  else
    What := 'file ' + BytesRepr(PathReadBytes(P));
  Name := PurePathName(P.Pure);
  Result := Format('Path %s ends=%d %s', [OwnText(P),
    Ord(Copy(Name, Length(Name) - Length(T.Name) + 1, MaxInt) = T.Name),
    What]);
  R := nil;
  Result := Result + ' after=' + IntToStr(Ord(PathExists(P)));
end;

function PathStep(const Package, Name: string): string;
var
  R: IResourcePath;
  P: TPath;
begin
  R := ImportlibResources.Path(Package, Name);
  P := R.Path;
  Result := 'Path ' + OwnText(P) + ' ' + BytesRepr(PathReadBytes(P));
  R := nil;
  Result := Result + ' after=' + IntToStr(Ord(PathExists(P)));
end;

{ ---- a reader of the old kind ---- }

type
  TDictReader = class(TResourceReader)
    Keys, Values: TStringArray;
    function OpenResource(const Resource: string): TStream; override;
    function ResourcePath(const Resource: string): string; override;
    function IsResource(const Path: string): Boolean; override;
    function Contents: TStringArray; override;
  end;

  TDictLoader = class(TLoader, IResourceLoader)
    Keys, Values: TStringArray;
    function GetResourceReader(const Name: string): IResourceReader;
  end;

function TDictReader.OpenResource(const Resource: string): TStream;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    if Keys[I] = Resource then
      Exit(TStringStream.Create(Values[I]));
  raise EPyFileNotFoundError.Create(Resource);
end;

function TDictReader.ResourcePath(const Resource: string): string;
begin
  Result := '';
  raise EPyFileNotFoundError.Create(Resource);
end;

function TDictReader.IsResource(const Path: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Keys) do
    if Keys[I] = Path then
      Exit(True);
  Result := False;
end;

function TDictReader.Contents: TStringArray;
begin
  Result := Copy(Keys);
end;

function TDictLoader.GetResourceReader(const Name: string): IResourceReader;
var
  R: TDictReader;
begin
  R := TDictReader.Create;
  R.Keys := Keys;
  R.Values := Values;
  Result := R;
end;

procedure DictModule(const A: TStringArray);
var
  L: TDictLoader;
  I, J: Integer;
begin
  L := TDictLoader.Create;
  for I := 1 to High(A) do
  begin
    J := Pos('=', A[I]);
    L.Keys := L.Keys + [Copy(A[I], 1, J - 1)];
    L.Values := L.Values + [Copy(A[I], J + 1, MaxInt)];
  end;
  SysModules.SetItem(A[0], ModuleFromSpec(SpecFromLoader(A[0], L)));
end;

{ ---- the verbs ---- }

function Rest(const A: TStringArray; From: Integer): TStringArray;
begin
  Result := Copy(A, From, MaxInt);
end;

function ReaderStep(const Name, Module: string): string;
var
  R: IResourceReader;
begin
  R := GetResourceReader(SysModules.Get(Module));
  SetVar(Name, R);
  if R = nil then
    Result := 'None'
  else
    Result := R.TypeName;
end;

function NsReaderStep(const A: TStringArray): string;
var
  P: ISearchPath;
  R: IResourceReader;
begin
  P := SysModules.Get(A[1]).Path;
  if KitArg(A, 2) <> '' then
    P := TPathList.Create(P.Items);
  R := TNamespaceReader.Create(P);
  SetVar(A[0], R);
  Result := R.TypeName;
end;

function Act(const Verb: string; const A: TStringArray): string;
var
  T: ITraversable;
  Binary: Boolean;
begin
  Result := '';
  case Verb of
    'closed': ClearZipDirectoryCache;
    'reset': CloseAll;
    'zip':
      begin
        Comment := KitArg(A, 0);
        Body := '';
        Central := '';
        Count := 0;
      end;
    'add': Add(A[0], KitArg(A, 1));
    'write': WriteTempFile(A[0], KitArg(A, 1) + Body + Central +
      'PK'#5#6 + LE(0, 4) + LE(Count, 2) + LE(Count, 2) +
      LE(Length(Central), 4) + LE(Length(Body), 4) + LE(Length(Comment), 2) +
      Comment);
    'files': Result := Keep(A[0], Files(A[1]));
    'tjoin': Result := Keep(A[0], Tv(A[1]).JoinPath(Rest(A, 2)));
    'tdiv': Result := Keep(A[0], Tv(A[1]).JoinPath([A[2]]));
    'tshow': Result := Show(Tv(A[0]));
    'tdir': Result := ShowDir(Tv(A[0]));
    'tisdir': Result := KitBool(Tv(A[0]).IsDir);
    'tisfile': Result := KitBool(Tv(A[0]).IsFile);
    'tname': Result := PythonReprStr(Tv(A[0]).Name);
    'tstr': Result := Tv(A[0]).Str;
    'trepr': Result := Tv(A[0]).Repr;
    'tbytes': Result := BytesRepr(Tv(A[0]).ReadBytes);
    'ttext': Result := StrRepr(Tv(A[0]).ReadText(KitArg(A, 1)));
    'topen':
      begin
        T := Tv(A[0]);
        Binary := Pos('b', KitArg(A, 1, 'r')) > 0;
        Result := ReadStream(T.Open(KitArg(A, 1, 'r')), Binary);
      end;
    'tasfile': Result := AsFileStep(Tv(A[0]));
    'reader': Result := ReaderStep(A[0], A[1]);
    'rcontents': Result := Joined(Rd(A[0]).Contents);
    'ris': Result := KitBool(Rd(A[0]).IsResource(A[1]));
    'rpath': Result := Rd(A[0]).ResourcePath(A[1]);
    'ropen': Result := ReadStream(Rd(A[0]).OpenResource(A[1]), True);
    'rfiles': Result := Keep(A[0],
      (Rd(A[1]) as ITraversableResources).Files);
    'multi': Result := Keep(A[0], TMultiplexedPath.Create(Rest(A, 1)));
    'nsreader': Result := NsReaderStep(A);
    'dictmod': DictModule(A);
    'lcontents': Result := Joined(Contents(A[0]));
    'lis': Result := KitBool(IsResource(A[0], A[1]));
    'lreadbin': Result := BytesRepr(ReadBinary(A[0], A[1]));
    'lopenbin': Result := ReadStream(OpenBinary(A[0], A[1]), True);
    'lread': Result := StrRepr(ImportlibResources.ReadText(A[0], A[1],
      KitArg(A, 2, 'utf-8'), KitArg(A, 3, 'strict')));
    'lopentext': Result := ReadStream(OpenText(A[0], A[1],
      KitArg(A, 2, 'utf-8'), KitArg(A, 3, 'strict')), False);
    'lpath': Result := PathStep(A[0], A[1]);
    'norm': Result := NormalizePath(A[0]);
  else
    raise Exception.Create('unknown verb ' + Verb);
  end;
end;

{ the errors of pathlib as Python names them }
function Perform(const Verb: string; const A: TStringArray): string;
begin
  try
    Result := Act(Verb, A);
  except
    on E: EPathLibOSError do
      case E.Errno of
        2: raise EPyFileNotFoundError.Create(E.Message);
        20: raise EPyNotADirectoryError.Create(E.Message);
        21: raise EPyIsADirectoryError.Create(E.Message);
      else
        raise EPyOSError.Create(E.Message);
      end;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  ExtraVerbs := @Perform;
  StartImportKit;
  RunSteps(STEPS);
  EndImportKit;
  Halt(TestFinish);
end.
