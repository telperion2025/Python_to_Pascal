program test_JsonTool;

{ JsonTool against the goldens of src/json_tool_goldens.py: "python -m
  json.tool" with many command lines and inputs. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyIO, Codecs, Json, JsonTool;

{$I json_tool_goldens.inc}

var
  PassCount: Integer = 0;
  FailCount: Integer = 0;

procedure WriteBytes(const Name: string; const Data: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Name, fmCreate);
  try
    if Data <> '' then
      F.WriteBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
end;

function ReadBytes(const Name: string): RawByteString;
var
  F: TFileStream;
begin
  Result := '';
  F := TFileStream.Create(Name, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ the bytes that were read as Latin-1 }
function Latin1Bytes(const S: string): RawByteString;
begin
  Result := PyIO.BytesToRaw(Codecs.CodecEncodeText(S, 'latin-1'));
end;

function RunCase(const V: TJsonValue): string;
var
  Args: TStringArray;
  Data: RawByteString;
  Output, ErrorText, Name: string;
  Code, I: Integer;
  Answer: array[0..3] of TJsonValue;
begin
  Args := nil;
  SetLength(Args, Length(V.Items[0].Items));
  for I := 0 to High(Args) do
    Args[I] := V.Items[0].Items[I].StringValue;
  Data := Latin1Bytes(V.Items[1].StringValue);
  for Name in TStringArray.Create('in.json', 'out.json', '-') do
    if FileExists(Name) then
      DeleteFile(Name);
  WriteBytes('in.json', Data);
  Output := JsonTool.JsonToolOutput(Args, Data, ErrorText, Code);
  Answer[0] := Json.JsonInt(Code);
  Answer[1] := Json.JsonString(Output);
  Answer[2] := Json.JsonString(ErrorText);
  Answer[3] := Json.JsonNull;
  for Name in TStringArray.Create('out.json', '-') do
    if FileExists(Name) then
      Answer[3] := Json.JsonString(ReadBytes(Name));
  Result := Json.JsonDump(Json.JsonArray(Answer));
end;

var
  I: Integer;
  Got, Folder, Home: string;
begin
  { the width of the help }
  Folder := IncludeTrailingPathDelimiter(GetTempDir) + 'jsontool' +
    IntToStr(GetProcessID);
  Home := GetCurrentDir;
  ForceDirectories(Folder);
  SetCurrentDir(Folder);
  for I := 0 to High(ToolCases) div 2 do
  begin
    try
      Got := RunCase(Json.JsonParse(ToolCases[2 * I]));
    except
      on E: Exception do
        Got := E.ClassName + ': ' + E.Message;
    end;
    if Got = ToolCases[2 * I + 1] then
      Inc(PassCount)
    else
    begin
      Inc(FailCount);
      WriteLn('FAIL: ', ToolCases[2 * I], #10'  want ',
        ToolCases[2 * I + 1], #10'  got  ', Got);
    end;
  end;
  DeleteFile('in.json');
  DeleteFile('out.json');
  DeleteFile('-');
  SetCurrentDir(Home);
  RemoveDir(Folder);
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
