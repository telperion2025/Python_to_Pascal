program test_ImportlibMetadata;

{ Test of ImportlibMetadata. The steps in importlibmetadata_goldens.inc
  come from src/metadata_goldens.py, with the answers of CPython 3.12.13.
  ImportKit has the verbs of Importlib, and this program those of
  importlib.metadata and those that make archives. }

{$mode objfpc}{$H+}
{$modeswitch arrayoperators}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, StringX, Json, Csv, Binascii,
  TestKit, ServerKit, Email, Importlib, ImportKit, ZipImport, PathLib,
  ImportlibMetadata;

{$I importlibmetadata_goldens.inc}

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

function OptRepr(const S: TOptStr): string;
begin
  if S.Has then
    Result := StrRepr(S.S)
  else
    Result := 'None';
end;

function ListRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(A[I]);
  end;
  Result := RR(Result + ']');
end;

function BytesRepr(const B: TByteArray): string;
begin
  Result := KitBytesList([Raw(B)]);
  Result := RR(Copy(Result, 2, Length(Result) - 2));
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

function JoinLines(const A: TStringArray; const Sep: string = #10): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function Dist(const Name: string): IDistribution;
begin
  Result := GetVar(Name) as IDistribution;
end;

function EP(const Name: string): IEntryPoint;
begin
  Result := GetVar(Name) as IEntryPoint;
end;

function Keep(const Name: string; const D: IDistribution): string;
begin
  SetVar(Name, D);
  Result := D.TypeName;
end;

{ key=value arguments }
procedure Params(const A: TStringArray; From: Integer;
  out Keys, Values: TStringArray);
var
  I, J: Integer;
begin
  Keys := nil;
  Values := nil;
  for I := From to High(A) do
  begin
    J := Pos('=', A[I]);
    Keys := Keys + [Copy(A[I], 1, J - 1)];
    Values := Values + [Copy(A[I], J + 1, MaxInt)];
  end;
end;

function OptText(const S: TOptStr): string;
begin
  if S.Has then
    Result := S.S
  else
    Result := 'None';
end;

function ShowEP(const E: IEntryPoint): string;
begin
  Result := E.Repr + ' dist=';
  if E.Dist = nil then
    Result := Result + 'None'
  else
    Result := Result + OptText(E.Dist.Name);
end;

function ShowEPs(const E: TEntryPoints; Sorted: Boolean): string;
var
  L: TStringArray;
  I: Integer;
begin
  L := nil;
  for I := 0 to High(E.Items) do
    if Sorted then
      L := L + [ShowEP(E.Items[I])]
    else
      L := L + [E.Items[I].Repr];
  if Sorted then
    SortStrings(L);
  Result := JoinLines(L);
end;

function Fetch(const D: IDistribution; const Filename: string): string;
var
  Text: string;
begin
  if D.ReadText(Filename, Text) then
    Result := StrRepr(Text)
  else
    Result := 'None';
end;

function ShowFiles(const D: IDistribution): string;
var
  L: TPackagePathArray;
  Lines: TStringArray;
  I: Integer;
  H, Size: string;
begin
  if not D.Files(L) then
    Exit('None');
  Lines := nil;
  for I := 0 to High(L) do
  begin
    H := 'None';
    if L[I].HasHash then
      H := FileHashRepr(L[I].Hash);
    Size := 'None';
    if L[I].HasSize then
      Size := IntToStr(L[I].Size);
    Lines := Lines + [PurePathAsPosix(L[I].Path) + ' ' + H + ' ' + Size];
  end;
  Result := JoinLines(Lines);
end;

function FileOf(const D: IDistribution; I: Integer): TPackagePath;
var
  L: TPackagePathArray;
begin
  D.Files(L);
  Result := L[I];
end;

function ShowMeta(const D: IDistribution): string;
var
  M: IPackageMetadata;
  K: TStringArray;
  I: Integer;
begin
  M := D.Metadata;
  K := M.Keys;
  Result := '';
  for I := 0 to High(K) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + K[I] + '=' + OptRepr(M[K[I]]);
  end;
end;

function ShowAll(const D: IDistribution; const Key: string): string;
var
  V: TStringArray;
begin
  if D.Metadata.GetAll(Key, V) then
    Result := ListRepr(V)
  else
    Result := 'None';
end;

function ShowRequires(const D: IDistribution): string;
var
  R: TStringArray;
begin
  if D.Requires(R) then
    Result := ListRepr(R)
  else
    Result := 'None';
end;

function ShowDists(const A: TStringArray): string;
var
  C: TDistributionContext;
  Found: TDistributionArray;
  L: TStringArray;
  I: Integer;
  N: TOptStr;
begin
  C := NewContext;
  if KitArg(A, 0) <> '' then
  begin
    C.Name := A[0];
    C.HasName := True;
  end;
  if Length(A) > 1 then
  begin
    C.PathItems := Copy(A, 1, MaxInt);
    C.HasPath := True;
  end;
  Found := Distributions(C);
  L := nil;
  for I := 0 to High(Found) do
  begin
    N := Found[I].Name;
    L := L + [OptText(N) + ' ' + OptText(Found[I].Version)];
  end;
  SortStrings(L);
  Result := JoinLines(L, ', ');
end;

function ShowPkgs: string;
var
  P: TStringArray;
  D: TStringsArray;
  L, V: TStringArray;
  I: Integer;
begin
  PackagesDistributions(P, D);
  L := nil;
  for I := 0 to High(P) do
  begin
    V := Copy(D[I]);
    SortStrings(V);
    L := L + [P[I] + '=' + ListRepr(V)];
  end;
  SortStrings(L);
  Result := JoinLines(L);
end;

function ShowFileList(const Name: string): string;
var
  L: TPackagePathArray;
  Lines: TStringArray;
  I: Integer;
begin
  if not Files(Name, L) then
    Exit('None');
  Lines := nil;
  for I := 0 to High(L) do
    Lines := Lines + [PurePathAsPosix(L[I].Path)];
  Result := JoinLines(Lines, ', ');
end;

function ShowEPInfo(const E: IEntryPoint): string;
var
  A: string;
begin
  Result := PythonReprStr(E.Module) + ' ';
  if E.Attr(A) then
    Result := Result + PythonReprStr(A)
  else
    Result := Result + 'None';
  Result := Result + ' ' + ListRepr(E.Extras) + ' ' + E.Repr;
end;

function ShowLoad(const E: IEntryPoint): string;
var
  V: TModuleValue;
  M: IModule;
begin
  V := E.Load;
  case V.Kind of
    mvObject:
      if Supports(V.Obj, IModule, M) then
        Result := M.Name
      else
        Result := '<object>';
    mvInt: Result := IntToStr(V.Int);
    mvStr: Result := StrRepr(V.Str);
    mvNone: Result := 'None';
  else
    Result := ListRepr(V.List);
  end;
end;

function KeepEPs(const Name: string; const E: TEntryPoints): string;
var
  H: TStringList;
  I: Integer;
begin
  { keeps them as a list of entry points in a module }
  H := TStringList.Create;
  try
    for I := 0 to High(E.Items) do
      SetVar(Name + '#' + IntToStr(I), E.Items[I]);
    SetVar(Name + '#n', TPathList.Create([IntToStr(Length(E.Items))]));
  finally
    H.Free;
  end;
  Result := ShowEPs(E, False);
end;

function EPs(const Name: string): TEntryPoints;
var
  N, I: Integer;
begin
  N := StrToInt((GetVar(Name + '#n') as ISearchPath).Items[0]);
  Result.Items := nil;
  for I := 0 to N - 1 do
    Result.Items := Result.Items + [EP(Name + '#' + IntToStr(I))];
end;

function ShowSectioned(const Text: string): string;
var
  P: TPairArray;
  L: TStringArray;
  I: Integer;
begin
  P := SectionedRead(Text);
  L := nil;
  for I := 0 to High(P) do
    L := L + [PairRepr(P[I])];
  Result := JoinLines(L);
end;

function ShowPairs(const Text: string): string;
var
  P: TSectionPairArray;
  L: TStringArray;
  I: Integer;
begin
  P := SectionPairs(Text);
  L := nil;
  for I := 0 to High(P) do
    L := L + ['Pair(name=' + PythonReprStr(P[I].Name) + ', value=' +
      PairRepr(P[I].Value) + ')'];
  Result := JoinLines(L);
end;

function Act(const Verb: string; const A: TStringArray): string;
var
  K, V: TStringArray;
  S: string;
  Got: TOptStr;
  E1, E2: IEntryPoint;
begin
  Result := '';
  case Verb of
    'closed':
      begin
        ClearZipDirectoryCache;
        InvalidateMetadataCaches;
      end;
    'reset':
      begin
        { the lookups keep archives open, which Windows cannot remove }
        InvalidateMetadataCaches;
        CloseAll;
        InvalidateCaches;
      end;
    'invalid': InvalidateCaches;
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
    'dist': Result := Keep(A[0], Distribution(KitArg(A, 1)));
    'at': Result := Keep(A[0], TDistribution.At(A[1]));
    'dists': Result := ShowDists(A);
    'dname': Result := OptRepr(Dist(A[0]).Name);
    'dversion': Result := OptRepr(Dist(A[0]).Version);
    'dnorm': Result := StrRepr(Dist(A[0]).NormalizedName);
    'dmeta': Result := ShowMeta(Dist(A[0]));
    'dget': Result := OptRepr(Dist(A[0]).Metadata[A[1]]);
    'dgetall': Result := ShowAll(Dist(A[0]), A[1]);
    'dhas': Result := KitBool(Dist(A[0]).Metadata.Contains(A[1]));
    'dlen': Result := IntToStr(Dist(A[0]).Metadata.Len);
    'djson': Result := RR(PythonReprOf(Dist(A[0]).Metadata.Json));
    'deps': Result := ShowEPs(Dist(A[0]).EntryPoints, True);
    'dfiles': Result := ShowFiles(Dist(A[0]));
    'dfiletext': Result := StrRepr(PackagePathReadText(FileOf(Dist(A[0]),
      StrToInt(A[1]))));
    'dfilebin': Result := BytesRepr(PackagePathReadBinary(FileOf(Dist(A[0]),
      StrToInt(A[1]))));
    'dfileloc': Result := PackagePathLocate(FileOf(Dist(A[0]),
      StrToInt(A[1]))).Str;
    'dreq': Result := ShowRequires(Dist(A[0]));
    'dtext': Result := Fetch(Dist(A[0]), KitArg(A, 1));
    'dloc': Result := Dist(A[0]).LocateFile(A[1]).Str;
    'version': Result := OptRepr(Version(A[0]));
    'requires': Result := ShowRequires(Distribution(A[0]));
    'files': Result := ShowFileList(A[0]);
    'metadata':
      begin
        Got := Metadata(A[0])['Name'];
        S := OptText(Got);
        Result := S + ' ' + OptText(Metadata(A[0])['Version']);
      end;
    'eps':
      begin
        Params(A, 0, K, V);
        Result := ShowEPs(EntryPoints(K, V), True);
      end;
    'pkgs': Result := ShowPkgs;
    'ep': SetVar(A[0], NewEntryPoint(A[1], A[2], A[3]));
    'epshow': Result := ShowEPInfo(EP(A[0]));
    'epmatch':
      begin
        Params(A, 1, K, V);
        Result := KitBool(EP(A[0]).Matches(K, V));
      end;
    'epitem': Result := StrRepr(EP(A[0]).Item(StrToInt(A[1])));
    'epset': EP(A[0]).SetAttr('name', 'x');
    'epcmp':
      begin
        E1 := EP(A[0]);
        E2 := EP(A[1]);
        Result := KitBool(E1.Less(E2)) + ' ' + KitBool(E1.Equal(E2)) + ' ' +
          KitBool(E2.Less(E1));
      end;
    'epload': Result := ShowLoad(EP(A[0]));
    'epstext': Result := KeepEPs(A[0], EntryPointsFromTextFor(KitArg(A, 1),
      nil));
    'epsget': Result := EntryPointsGet(EPs(A[0]), A[1]).Repr;
    'epsselect':
      begin
        Params(A, 1, K, V);
        Result := ShowEPs(EntryPointsSelect(EPs(A[0]), K, V), False);
      end;
    'epsnames': Result := ListRepr(EntryPointsNames(EPs(A[0])));
    'epsgroups': Result := ListRepr(EntryPointsGroups(EPs(A[0])));
    'sectioned': Result := ShowSectioned(A[0]);
    'pairs': Result := ShowPairs(A[0]);
    'norm': Result := PreparedNormalize(A[0]);
    'legacy': Result := PreparedLegacyNormalize(A[0]);
    'stem':
      if NameFromStem(A[0], S) then
        Result := StrRepr(S)
      else
        Result := 'None';
    'reqtext': Result := ListRepr(DepsFromRequiresText(KitArg(A, 0)));
    'fhash': Result := FileHashRepr(FileHashOf(A[0]));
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
