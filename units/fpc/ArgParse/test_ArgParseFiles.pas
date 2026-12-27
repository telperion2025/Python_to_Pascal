program test_ArgParseFiles;

{$mode objfpc}{$H+}

{ argparse.FileType against results of CPython 3.12 (see
  src/argparse_files_goldens.py), and what belongs only to this port: who
  frees the files. }

uses
  SysUtils, PyTypes, PyErrors, PyIO, Codecs, Json, ArgParse, ArgParseFiles;

{$I argparse_files_goldens.inc}

var
  PassCount, FailCount: Integer;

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

procedure CheckStr(const Expected, Actual, What: string);
begin
  Check(Expected = Actual,
    What + ' (expected [' + Expected + '], got [' + Actual + '])');
end;

procedure WriteFile(const Name, Bytes: string);
var
  F: TBinaryIOBase;
begin
  F := PyIO.OpenBinary(Name, 'wb');
  try
    F.WriteStr(Bytes);
  finally
    F.Free;
  end;
end;

procedure MakeFiles;
begin
  WriteFile('in.txt', 'one'#10'two'#10);
  WriteFile('it''s', 'caf'#$C3#$A9#10);
  WriteFile('bad', #$FF#10);
  if FileExists('nope') then
    DeleteFile('nope');
end;

{ d[Name], or None }
function Item(const D: TJsonValue; const Name: string): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonNull;
  for I := 0 to High(D.Keys) do
    if D.Keys[I] = Name then
      Result := D.Values[I];
end;

{ what the file reads, as the generator does it }
function ReadAllOf(F: TIOBase): string;
var
  B: TByteArray;
  I: Integer;
begin
  Result := '';
  if F is TTextIOBase then
    try
      Exit(TTextIOBase(F).Read);
    except
      on ECodecsUnicodeDecodeError do
        Exit('UnicodeDecodeError');
    end;
  B := TBinaryIOBase(F).Read;
  { latin-1 to UTF-8 }
  for I := 0 to High(B) do
    if B[I] < 128 then
      Result := Result + Chr(B[I])
    else
      Result := Result + Chr($C0 or (B[I] shr 6)) + Chr($80 or (B[I] and 63));
end;

procedure TestGoldens;
var
  Parser: TArgumentParser;
  F: TFileTypeArgument;
  Args: TParsedArguments;
  V, Opening, Keywords, Values, Read: TJsonValue;
  Argv: TStringArray;
  Got, Expected, Mode, What: string;
  I, J: Integer;
  Stream: TIOBase;
begin
  for I := 0 to High(cFileTypeCases) do
  begin
    MakeFiles;
    V := Json.JsonParse(cFileTypeCases[I]);
    Opening := V.Items[0];
    Keywords := V.Items[1];
    What := Json.JsonDump(Opening) + ' ' + Json.JsonDump(Keywords) + ' ' +
      Json.JsonDump(V.Items[2]);
    Argv := nil;
    SetLength(Argv, Length(V.Items[2].Items));
    for J := 0 to High(Argv) do
      Argv[J] := V.Items[2].Items[J].StringValue;
    Args := nil;
    Parser := TArgumentParser.Create('P');
    try
      Parser.ExitOnError := False;
      F := TFileTypeArgument(Parser.AddArgument(['-f'], TFileTypeArgument));
      Mode := 'r';
      if Item(Opening, 'mode').Kind = jkString then
        Mode := Item(Opening, 'mode').StringValue;
      F.OpenMode := Mode;
      if Item(Opening, 'bufsize').Kind = jkNumber then
        F.BufSize := Item(Opening, 'bufsize').IntValue;
      F.FileEncoding := Item(Opening, 'encoding').StringValue;
      F.FileErrors := Item(Opening, 'errors').StringValue;
      if Item(Keywords, 'nargs').Kind = jkString then
        F.Nargs := anZeroOrMore;
      if Item(Keywords, 'default').Kind = jkString then
      begin
        F.DefaultValue := Item(Keywords, 'default').StringValue;
        F.DefaultSet := True;
      end;
      if Item(Keywords, 'choices').Kind = jkArray then
        F.Choices := ArgParse.Strings(['a']);
      if Item(Keywords, 'action').Kind = jkString then
        F.Action := aaAppend;
      try
        Args := Parser.ParseArgs(Argv);
        Values := Args.GetData('f');
        if Values.Kind <> jkArray then
          Values := Json.JsonArray([Values]);
        Read := Json.JsonArray([]);
        for J := 0 to F.FileCount(Args) - 1 do
        begin
          Stream := F.FileOf(Args, J);
          if (Pos('r', Mode) > 0) and
            (Pos('<std', Values.Items[J].StringValue) = 0) then
          begin
            SetLength(Read.Items, Length(Read.Items) + 1);
            Read.Items[High(Read.Items)] :=
              Json.JsonString(ReadAllOf(Stream));
          end;
        end;
        Got := Json.JsonDump(Json.JsonArray([Json.JsonString('ok'), Values,
          Read]));
      except
        on E: EArgumentError do
          Got := Json.JsonDump(Json.JsonArray([Json.JsonString('error'),
            Json.JsonString('ArgumentError'), Json.JsonString(E.Message)]));
        on E: EPyError do
          Got := Json.JsonDump(Json.JsonArray([Json.JsonString('error'),
            Json.JsonString(E.PyName), Json.JsonString(E.Message)]));
      end;
    finally
      Args.Free;
      Parser.Free;
    end;
    Expected := Json.JsonDump(V.Items[3]);
    { the standard streams have the encoding of the system in any case }
    if (Item(Opening, 'encoding').Kind = jkNull) or
      (Pos('<std', Expected) > 0) then
    begin
      Expected := StringReplace(Expected, 'encoding=''utf-8''',
        'encoding=''' + PyIO.DefaultEncoding + '''', [rfReplaceAll]);
      { a system with another encoding: only its name is compared, and what
        ASCII files hold }
      if (LowerCase(PyIO.DefaultEncoding) <> 'utf-8') and
        (Pos('b', Mode) = 0) and ((Pos('bad', What) > 0) or
        (Pos('it''s', What) > 0)) then
      begin
        SetLength(Expected, Pos('], [', Expected));
        SetLength(Got, Length(Expected));
      end;
    end;
    CheckStr(Expected, Got, What);
  end;
end;

procedure TestReprs;
var
  F: TFileTypeArgument;
  V, A: TJsonValue;
  I: Integer;
begin
  for I := 0 to High(cFileTypeReprs) do
  begin
    V := Json.JsonParse(cFileTypeReprs[I]);
    A := V.Items[0];
    F := TFileTypeArgument.Create(['-f'], True);
    try
      if Length(A.Items) > 0 then
        F.OpenMode := A.Items[0].StringValue;
      if Length(A.Items) > 1 then
        F.BufSize := A.Items[1].IntValue;
      if Length(A.Items) > 2 then
        F.FileEncoding := A.Items[2].StringValue;
      if Length(A.Items) > 3 then
        F.FileErrors := A.Items[3].StringValue;
      CheckStr(V.Items[1].StringValue, F.TypeRepr, 'repr');
    finally
      F.Free;
    end;
  end;
end;

{ who frees the files }
procedure TestOwnership;
var
  Parser: TArgumentParser;
  F: TFileTypeArgument;
  Args: TParsedArguments;
  Kept: TIOBase;
begin
  MakeFiles;
  Args := nil;
  Parser := TArgumentParser.Create('P');
  try
    F := TFileTypeArgument(Parser.AddArgument(['infile'],
      TFileTypeArgument));
    F.Nargs := anOneOrMore;
    F.FileEncoding := 'utf-8';
    Args := Parser.ParseArgs(ArgParse.Strings(['in.txt', 'it''s', '-']));
    Check(F.FileCount(Args) = 3, 'three files');
    Check(F.FileOf(Args, 3) = nil, 'no fourth file');
    Check(F.FileOf(Args, -1) = nil, 'nothing before the first');
    Check(F.FileOf(Args, 2) = ArgParseFiles.StandardFile(True, False),
      'the shared standard input');
    Check(TTextIOWrapper(ArgParseFiles.StandardFile(True, False)).Buffer =
      TBinaryIOBase(ArgParseFiles.StandardFile(True, True)),
      'its buffer');
    Check(F.FileOfValue(Json.JsonString('in.txt')) = nil,
      'a text that is no file');
    Kept := F.Release(Args, 1);
    Check(F.FileOf(Args, 1) = nil, 'released');
  finally
    Args.Free;
    Parser.Free;
  end;
  { the parser has gone, this file has not }
  CheckStr('caf'#$C3#$A9#10, TTextIOBase(Kept).Read, 'the released file');
  Kept.Free;
  Check(not ArgParseFiles.StandardFile(True, False).Closed,
    'the standard input stays open');
  Check(DeleteFile('in.txt') and DeleteFile('it''s') and DeleteFile('bad'),
    'the files are closed');
end;

var
  Dir, Old: string;

begin
  Old := GetCurrentDir;
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'argfiles' +
    IntToStr(GetProcessID);
  CreateDir(Dir);
  ChDir(Dir);
  try
    TestGoldens;
    TestReprs;
    TestOwnership;
  finally
    DeleteFile('nope');
    ChDir(Old);
    RemoveDir(Dir);
  end;
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
