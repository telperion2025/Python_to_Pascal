program test_ZipImport;

{ Test of ZipImport. The steps in zipimport_goldens.inc come from
  src/zipimport_goldens.py, with the answers of CPython 3.12. ImportKit has
  the verbs of Importlib, and this program those that make archives. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, StringX, Binascii, TestKit, ServerKit,
  Importlib, ImportKit, ZipImport;

{$I zipimport_goldens.inc}

const
  DOSTIME = 4 shl 11 or 5 shl 5 or 3;
  DOSDATE = (2001 - 1980) shl 9 or 2 shl 5 or 3;

type
  TTmRec = record
    Sec, Min, Hour, MDay, Mon, Year, WDay, YDay, IsDst: LongInt;
    Rest: array[0..7] of Int64;
  end;

{$IFDEF WINDOWS}
function c_mktime(var Tm: TTmRec): Int64; cdecl;
  external 'msvcrt.dll' name '_mktime64';
{$ELSE}
function c_mktime(var Tm: TTmRec): PtrInt; cdecl;
  external 'c' name 'mktime';
{$ENDIF}

var
  Comment, Body, Central: RawByteString;
  Count: Integer;

function LE(V: Int64; Size: Integer): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Size - 1 do
    Result := Result + Chr((V shr (8 * I)) and $FF);
end;

procedure Add(const Name: string; Data: RawByteString; const Method: string;
  Flags: Integer);
var
  Head: RawByteString;
  Size, Code: Integer;
  Crc: LongWord;
begin
  Size := Length(Data);
  Crc := Crc32(Bytes(Data), 0);
  Code := 8;
  if Method = 'stored' then
    Code := 0
  else if Method = 'deflated' then
    Data := #1 + LE(Size, 2) + LE(Size xor $FFFF, 2) + Data
  else
    Size := 0;
  Head := LE(20, 2) + LE(Flags, 2) + LE(Code, 2) + LE(DOSTIME, 2) +
    LE(DOSDATE, 2) + LE(Crc, 4) + LE(Length(Data), 4) + LE(Size, 4) +
    LE(Length(Name), 2) + LE(0, 2);
  Central := Central + 'PK'#1#2#20#0 + Head + LE(0, 10) +
    LE(Length(Body), 4) + Name;
  Body := Body + 'PK'#3#4 + Head + Name + Data;
  Inc(Count);
end;

{ the time of the entries }
function EntryTime: Int64;
var
  Tm: TTmRec;
begin
  FillChar(Tm, SizeOf(Tm), 0);
  Tm.Year := 101;
  Tm.Mon := 1;
  Tm.MDay := 3;
  Tm.Hour := 4;
  Tm.Min := 5;
  Tm.Sec := 6;
  Tm.IsDst := -1;
  Result := c_mktime(Tm);
end;

procedure AddPyc(const A: TStringArray);
var
  Args: TStringArray;
begin
  Args := Copy(A);
  if (Length(Args) > 3) and (Args[3][1] = 'T') then
    Args[3] := IntToStr(EntryTime +
      StrToInt('0' + StringReplace(Copy(Args[3], 2, 9), '-1', '', [])) -
      Ord(Args[3] = 'T-1'));
  Add(A[0], PycData(Args), 'stored', 0);
end;

procedure PatchFile(const Path: string; Offset: Integer;
  const Data: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Temp + '/' + Path, fmOpenReadWrite);
  F.Position := F.Size - Offset;
  F.WriteBuffer(Data[1], Length(Data));
  F.Free;
end;

procedure CutFile(const Path: string; N: Integer);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Temp + '/' + Path, fmOpenReadWrite);
  F.Size := F.Size - N;
  F.Free;
end;

function Lines(const L: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + PythonReprStr(L[I]);
  end;
end;

{ names in an archive, with / as separator and < before the escapes }
function ShowNames(const L: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(L) do
    Result := Result + #10 + StringReplace(PythonReprStr(StringReplace(L[I],
      PathDelim, '/', [rfReplaceAll])), '\', '<', [rfReplaceAll]);
  Delete(Result, 1, 1);
end;

function Importer(const Name: string): TZipImporter;
begin
  Result := (GetVar(Name) as ILoader) as TZipImporter;
end;

function EntryRepr(Z: TZipImporter; const Name: string): string;
var
  E: TZipTocEntry;
begin
  Z.Files.TryGet(StringReplace(Name, '/', PathDelim, [rfReplaceAll]), E);
  Result := Format('(%s, %d, %d, %d, %d, %d, %d)', [PythonReprStr(E.Path),
    E.Compress, E.DataSize, E.FileSize, E.FileOffset, E.Time, E.Date]);
end;

function Perform(const Verb: string; const A: TStringArray): string;
var
  Z: TZipImporter;
  Spec: IModuleSpec;
begin
  Result := '';
  case Verb of
    'zip':
      begin
        Comment := KitArg(A, 0);
        Body := '';
        Central := '';
        Count := 0;
      end;
    'add': Add(A[0], KitArg(A, 1), KitArg(A, 2, 'stored'),
      StrToInt(KitArg(A, 3, '0')));
    'addpyc': AddPyc(A);
    'write': WriteTempFile(A[0], KitArg(A, 1) + Body + Central + 'PK'#5#6 +
      LE(0, 4) + LE(Count, 2) + LE(Count, 2) + LE(Length(Central), 4) +
      LE(Length(Body), 4) + LE(Length(Comment), 2) + Comment);
    'patch': PatchFile(A[0], StrToInt(A[1]), A[2]);
    'cut': CutFile(A[0], StrToInt(A[1]));
    'importer':
      begin
        Z := TZipImporter.Create(KitArg(A, 1));
        SetVar(A[0], Z as ILoader);
        Result := Z.Repr + ' archive=' + PythonReprStr(Z.Archive) +
          ' prefix=' + PythonReprStr(Z.Prefix);
      end;
    'names': Result := ShowNames(Importer(A[0]).Files.Names);
    'entry': Result := EntryRepr(Importer(A[0]), A[1]);
    'dircache': Result := Lines(ZipDirectoryCacheKeys);
    'dirclear': ClearZipDirectoryCache;
    'invalid': Importer(A[0]).InvalidateCaches;
    'findin':
      begin
        Spec := Importer(A[0]).FindSpec(A[1], nil);
        SetVar('spec', Spec);
        Result := ShowSpec('spec');
      end;
    'closed': ClearZipDirectoryCache;
  else
    raise Exception.Create('unknown verb ' + Verb);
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
