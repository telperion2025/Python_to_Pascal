program test_ZipPath;

{ Tests of ZipPath, against src/zippath_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PyErrors, Codecs, PyIO, Json,
  ZipFileX, ZipPath;

{$I zippath_goldens.inc}

function Utf8(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function StrOf(const V: TJsonValue): string;
begin
  Result := '';
  if V.Kind = jkString then
    Result := V.StringValue;
end;

function Strings(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I].StringValue;
end;

function JsonStrings(const A: TStringArray): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(A));
  for I := 0 to High(A) do
    Result.Items[I] := Json.JsonString(A[I]);
end;

function JsonPlaces(const A: TZipPathArray): TJsonValue;
var
  Places: TStringArray;
  I: Integer;
begin
  Places := nil;
  SetLength(Places, Length(A));
  for I := 0 to High(A) do
    Places[I] := A[I].At;
  Result := JsonStrings(Places);
end;

{ "class: message" }
function Failure(E: Exception): TJsonValue;
var
  Kind: string;
begin
  if E is EPyError then
    Kind := EPyError(E).PyName
  else
  begin
    Kind := Copy(E.ClassName, 2, MaxInt);
    if Copy(Kind, 1, 3) = 'Zip' then
      Delete(Kind, 1, 3)
    else if Copy(Kind, 1, 7) = 'PathLib' then
      Delete(Kind, 1, 7)
    else if Copy(Kind, 1, 6) = 'Codecs' then
      Delete(Kind, 1, 6);
  end;
  Result := Json.JsonString(Kind + ': ' + E.Message);
end;

function InfoItem(const P: TZipPath; What: Integer): TJsonValue;
begin
  try
    case What of
      0: Result := Json.JsonString(ZipPath.Repr(P));
      1: Result := Json.JsonString(ZipPath.ToStr(P));
      2: Result := Json.JsonString(ZipPath.Name(P));
      3: Result := Json.JsonString(ZipPath.Stem(P));
      4: Result := Json.JsonString(ZipPath.Suffix(P));
      5: Result := JsonStrings(ZipPath.Suffixes(P));
      6: Result := Json.JsonString(StringReplace(ZipPath.FileName(P),
           DirectorySeparator, '/', [rfReplaceAll]));
      7: Result := Json.JsonBool(ZipPath.IsDir(P));
      8: Result := Json.JsonBool(ZipPath.IsFile(P));
      9: Result := Json.JsonBool(ZipPath.Exists(P));
    else
      Result := Json.JsonBool(ZipPath.IsSymlink(P));
    end;
  except
    on E: Exception do
      Result := Failure(E);
  end;
end;

function Info(const P: TZipPath): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, 11);
  for I := 0 to 10 do
    Result.Items[I] := InfoItem(P, I);
end;

function Opened(const P: TZipPath; const Mode, Encoding: string): TJsonValue;
var
  F: TIOBase;
  Line: string;
begin
  F := ZipPath.Open(P, Mode, Encoding);
  try
    if F is TTextIOWrapper then
      Line := TTextIOWrapper(F).ReadLine
    else
      Line := Codecs.CodecDecodeBytes(TBinaryIOBase(F).ReadLine, 'latin-1');
    Result := Json.JsonArray([Json.JsonString(Line),
      Json.JsonBool(F.Readable), Json.JsonBool(F.Writable),
      Json.JsonBool(F.Seekable)]);
  finally
    F.Free;
  end;
end;

function Written(const P: TZipPath; const Mode, Text: string): TJsonValue;
var
  F: TIOBase;
begin
  if Pos('b', Mode) > 0 then
    F := ZipPath.Open(P, Mode)
  else
    { else a line end is two characters on Windows }
    F := ZipPath.Open(P, Mode, 'utf-8', '', #10);
  try
    if F is TTextIOWrapper then
      TTextIOWrapper(F).Write(Text)
    else
      TBinaryIOBase(F).Write(Utf8(Text));
    F.Close;
  finally
    F.Free;
  end;
  Result := Json.JsonString(ZipPath.ReadText(P, 'utf-8'));
end;

function Step(Zip: TZipFile; var P: TZipPath; const Op: TJsonValue):
  TJsonValue;
var
  Verb, Newline, Errors: string;
  Subs: TZipPathArray;
begin
  Verb := Op.Items[0].StringValue;
  case Verb of
    'join':
      begin
        P := ZipPath.JoinPath(P, Strings(Op.Items[1]));
        Result := Json.JsonString(P.At);
      end;
    'parent':
      if P.At = '' then
        Result := Json.JsonString(StringReplace(ZipPath.ParentDir(P),
          DirectorySeparator, '/', [rfReplaceAll]))
      else
      begin
        P := ZipPath.Parent(P);
        Result := Json.JsonString(P.At);
      end;
    'child':
      begin
        Subs := ZipPath.IterDir(P);
        if Subs <> nil then
          P := Subs[Round(Op.Items[1].NumberValue) mod Length(Subs)];
        Result := Json.JsonString(P.At);
      end;
    'info': Result := Info(P);
    'iter': Result := JsonPlaces(ZipPath.IterDir(P));
    'match': Result := Json.JsonBool(ZipPath.Match(P,
      Op.Items[1].StringValue));
    'glob': Result := JsonPlaces(ZipPath.Glob(P, Op.Items[1].StringValue));
    'rglob': Result := JsonPlaces(ZipPath.RGlob(P,
      Op.Items[1].StringValue));
    'rel': Result := Json.JsonString(ZipPath.RelativeTo(P,
      ZipPath.PathOf(Zip, Op.Items[1].StringValue), Strings(Op.Items[2])));
    'text':
      begin
        Errors := '';
        Newline := PyIO.NewlineNone;
        if Length(Op.Items) > 2 then
        begin
          Errors := StrOf(Op.Items[2]);
          if Op.Items[3].Kind = jkString then
            Newline := Op.Items[3].StringValue;
        end;
        Result := Json.JsonString(ZipPath.ReadText(P,
          Op.Items[1].StringValue, Errors, Newline));
      end;
    'bytes': Result := Json.JsonString(Codecs.CodecDecodeBytes(
      ZipPath.ReadBytes(P), 'latin-1'));
    'open': Result := Opened(P, Op.Items[1].StringValue,
      Op.Items[2].StringValue);
  else
    Result := Written(P, Op.Items[1].StringValue, Op.Items[2].StringValue);
  end;
end;

procedure TestGoldens;
var
  Doc, Names, Ops, Made: TJsonValue;
  Data: TMemoryStream;
  Zip: TZipFile;
  P: TZipPath;
  I, K: Integer;
begin
  for I := 0 to PathCount - 1 do
  begin
    Doc := Json.JsonParse(PathCases[I]);
    Names := Json.JsonGet(Doc, 'names');
    Ops := Json.JsonGet(Doc, 'ops');
    Data := TMemoryStream.Create;
    Zip := TZipFile.CreateStream(Data, 'w');
    try
      for K := 0 to High(Names.Items) do
        Zip.WriteStr(Names.Items[K].Items[0].StringValue,
          Utf8(Names.Items[K].Items[1].StringValue));
      if Json.JsonGet(Doc, 'mode').StringValue = 'r' then
      begin
        FreeAndNil(Zip);
        Data.Position := 0;
        Zip := TZipFile.CreateStream(Data);
      end;
      Zip.Filename := StrOf(Json.JsonGet(Doc, 'file'));
      P := ZipPath.PathOf(Zip, Json.JsonGet(Doc, 'at').StringValue);
      Made := Json.JsonArray([]);
      SetLength(Made.Items, Length(Ops.Items));
      for K := 0 to High(Ops.Items) do
        try
          Made.Items[K] := Step(Zip, P, Ops.Items[K]);
        except
          on E: Exception do
            Made.Items[K] := Failure(E);
        end;
      CheckStr(PathExpected[I], Json.JsonDump(Made), PathCases[I]);
    finally
      Zip.Free;
      Data.Free;
    end;
  end;
end;

{ what is Pascal's own, and the archive of the documentation of Path }
procedure TestHand;
var
  Data: TMemoryStream;
  Zip: TZipFile;
  Root, Q: TZipPath;
  Before: TStringArray;
begin
  Data := TMemoryStream.Create;
  Zip := TZipFile.CreateStream(Data, 'w');
  try
    Zip.WriteStr('a.txt', Utf8('content of a'));
    Zip.WriteStr('b/c.txt', Utf8('content of c'));
    Zip.WriteStr('b/d/e.txt', Utf8('content of e'));
    Zip.Filename := 'mem/abcde.zip';
    Root := ZipPath.PathOf(Zip);
    CheckStrArray(TStringArray.Create('a.txt', 'b/c.txt', 'b/d/e.txt',
      'b/', 'b/d/'), ZipPath.CompleteNames(Zip), 'the implied directories');
    Zip.NameList(Before);
    CheckInt(3, Length(Before), 'the archive keeps its own names');
    Q := ZipPath.JoinPath(Root, ['b', 'c.txt']);
    CheckStr('content of c', ZipPath.ReadText(Q, 'utf-8'), 'ReadText');
    CheckBool(True, ZipPath.SamePath(Q, ZipPath.PathOf(Zip, 'b/c.txt')),
      'the same path');
    CheckBool(False, ZipPath.SamePath(Q, Root), 'another path');
    { an archive that is being written has its new members at once }
    Q := ZipPath.JoinPath(Root, ['new.txt']);
    CheckBool(False, ZipPath.Exists(Q), 'before');
    CheckStr('"x"', Json.JsonDump(Written(Q, 'w', 'x')), 'written');
    CheckBool(True, ZipPath.Exists(Q), 'after');
    try
      ZipPath.Parent(Root);
      Check(False, 'the parent of the root');
    except
      on EPyValueError do
        Check(True, 'the parent of the root');
    end;
    try
      ZipPath.Open(ZipPath.JoinPath(Root, ['n']), 'w', '', '',
        PyIO.NewlineNone, 'secret');
      Check(False, 'a password for writing');
    except
      on E: EPyValueError do
        CheckStr('pwd is only supported for reading files', E.Message,
          'a password for writing');
    end;
  finally
    Zip.Free;
    Data.Free;
  end;
end;

begin
  TestGoldens;
  TestHand;
  Halt(TestFinish);
end.
