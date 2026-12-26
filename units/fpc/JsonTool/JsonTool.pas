unit JsonTool;

{ JsonTool - Free Pascal port of Python's json.tool, the command
  "python -m json.tool" that checks and formats JSON.

  Translated from CPython Lib/json/tool.py (v3.12.13) over the units Json
  and ArgParse. JsonToolMain is the command: it reads the arguments of the
  program, standard input and the files, and ends the program with Python's
  exit status. JsonToolOutput is the same thing as a function.

  Adaptations:
  - The whole output is made before anything is written; Python writes line
    by line with --json-lines, with the same result. As in Python, the
    lines before a wrong one are written.
  - The int of --indent has 64 bits.
  - A program that reads the output and stops early (BrokenPipeError) is
    not handled. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{ main() with these arguments, where InputText is the content of standard
  input. The result is the text for standard output, which is empty if an
  output file is named; ErrorText is for standard error. ExitCode is 0, 1
  for a text that is no JSON, and 2 for a wrong command line. Files that
  cannot be written raise EPyOSError. }
function JsonToolOutput(const Args: array of string;
  const InputText: RawByteString; out ErrorText: string;
  out ExitCode: Integer): string;

{ the command itself }
procedure JsonToolMain;

implementation

uses
  SysUtils, Classes, PyTypes, PyErrors, PyIO, Codecs, ArgParse, Json;

type
  { what the command line says }
  TToolOptions = record
    InFile, OutFile: string;
    SortKeys, EnsureAscii, JsonLines, Compact: Boolean;
    { no indent, a number of spaces, or a tab }
    HasIndent: Boolean;
    Indent: string;
  end;

{ FileType: the name of a file that can be opened }
function CheckFile(const Text: string): TArgData;
begin
  Result := Json.JsonString(Text);
  { standard input }
  if Text = '-' then
    Exit;
  try
    PyIO.IoOpen(Text, 'rb').Free;
  except
    on E: EPyOSError do
      raise EArgumentTypeError.Create('can''t open ''' + Text + ''': ' +
        E.Message);
  end;
end;

{ the names and the help text of the Python command }
function MakeParser: TArgumentParser;
var
  Arg: TArgument;
  Group: TMutuallyExclusiveGroup;
begin
  Result := TArgumentParser.Create('python -m json.tool',
    'A simple command line interface for json module to validate and ' +
    'pretty-print JSON objects.');
  Arg := Result.AddArgument(['infile']);
  Arg.Nargs := anOptional;
  Arg.TypeFunc := @CheckFile;
  Arg.HelpText := 'a JSON file to be validated or pretty-printed';
  Arg := Result.AddArgument(['outfile']);
  Arg.Nargs := anOptional;
  Arg.HelpText := 'write the output of infile to outfile';
  Arg := Result.AddArgument(['--sort-keys']);
  Arg.Action := aaStoreTrue;
  Arg.HelpText := 'sort the output of dictionaries alphabetically by key';
  Arg := Result.AddArgument(['--no-ensure-ascii']);
  Arg.Dest := 'ensure_ascii';
  Arg.Action := aaStoreFalse;
  Arg.HelpText := 'disable escaping of non-ASCII characters';
  Arg := Result.AddArgument(['--json-lines']);
  Arg.Action := aaStoreTrue;
  Arg.HelpText := 'parse input using the JSON Lines format. Use with ' +
    '--no-indent or --compact to produce valid JSON Lines output.';
  Group := Result.AddMutuallyExclusiveGroup;
  Arg := Group.AddArgument(['--indent']);
  Arg.ArgType := atInteger;
  Arg.DefaultData := Json.JsonInt(4);
  Arg.HelpText := 'separate items with newlines and use this number ' +
    'of spaces for indentation';
  { these two give another value to the same option }
  Arg := Group.AddArgument(['--tab']);
  Arg.Action := aaStoreConst;
  Arg.Dest := 'indent';
  Arg.ConstData := Json.JsonString(#9);
  Arg.HelpText := 'separate items with newlines and use tabs for ' +
    'indentation';
  Arg := Group.AddArgument(['--no-indent']);
  Arg.Action := aaStoreConst;
  Arg.Dest := 'indent';
  Arg.ConstData := Json.JsonNull;
  Arg.HelpText := 'separate items with spaces rather than newlines';
  Arg := Group.AddArgument(['--compact']);
  Arg.Action := aaStoreTrue;
  Arg.HelpText := 'suppress all whitespace separation (most compact)';
end;

{ parse_args(), and the content of the input file }
function ParseCommandLine(const Args: array of string;
  out Data: RawByteString): TToolOptions;
var
  Parser: TArgumentParser;
  Parsed: TParsedArguments;
  Indent: TArgData;
  List: TStringArray;
  Source: TBinaryIOBase;
  I: Integer;
  Spaces: Int64;
begin
  Data := '';
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Parsed := nil;
  Parser := MakeParser;
  try
    Parsed := Parser.ParseArgs(List);
    Result.InFile := Parsed.GetString('infile');
    Result.OutFile := Parsed.GetString('outfile');
    Result.SortKeys := Parsed.GetBoolean('sort_keys');
    Result.EnsureAscii := Parsed.GetBoolean('ensure_ascii');
    Result.JsonLines := Parsed.GetBoolean('json_lines');
    Result.Compact := Parsed.GetBoolean('compact');
    { a number of spaces, the text itself, or None }
    Indent := Parsed.GetData('indent');
    Result.HasIndent := (Indent.Kind <> jkNull) and not Result.Compact;
    Result.Indent := Indent.StringValue;
    if Indent.Kind = jkNumber then
    begin
      Spaces := Indent.IntValue;
      if Spaces < 0 then
        Spaces := 0;
      Result.Indent := StringOfChar(' ', Spaces);
    end;
    { '-' is standard input for FileType }
    if Result.InFile = '-' then
      Result.InFile := '';
    if Result.InFile = '' then
      Exit;
    Source := TBinaryIOBase(PyIO.IoOpen(Result.InFile, 'rb'));
    try
      Data := PyIO.BytesToRaw(Source.Read);
    finally
      Source.Free;
    end;
  finally
    Parsed.Free;
    Parser.Free;
  end;
end;

{ the text of a file opened with the encoding UTF-8 }
function DecodeInput(const Data: RawByteString): string;
begin
  { this raises an error for bytes that are no UTF-8 }
  Result := Codecs.CodecDecodeBytes(PyIO.BytesOf(Data));
  { universal newlines }
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

{ the output for all of the input; OutText keeps what was done before an
  error }
procedure FormatInput(const Data: RawByteString; const O: TToolOptions;
  var OutText: string);
var
  Enc: TJsonEncoder;
  Text, Line: string;
  Start, Stop: Integer;
begin
  Enc := TJsonEncoder.Create;
  try
    Enc.SortKeys := O.SortKeys;
    Enc.EnsureAscii := O.EnsureAscii;
    if O.HasIndent then
      Enc.SetIndent(O.Indent);
    if O.Compact then
      Enc.SetSeparators(',', ':');
    Text := DecodeInput(Data);
    if not O.JsonLines then
    begin
      OutText := Enc.Encode(Json.JsonParse(Text)) + #10;
      Exit;
    end;
    { each line with its line end, as a file gives them }
    Start := 1;
    while Start <= Length(Text) do
    begin
      Stop := Pos(#10, Text, Start);
      if Stop = 0 then
        Stop := Length(Text);
      Line := Copy(Text, Start, Stop - Start + 1);
      OutText := OutText + Enc.Encode(Json.JsonParse(Line)) + #10;
      Start := Stop + 1;
    end;
  finally
    Enc.Free;
  end;
end;

{ main() after the arguments }
function RunTool(const O: TToolOptions; const Data: RawByteString;
  out ErrorText: string; out ExitCode: Integer): string;
var
  Target: TBinaryIOBase;
  OpenFile: Boolean;
begin
  Result := '';
  ErrorText := '';
  ExitCode := 0;
  OpenFile := O.OutFile <> '';
  try
    FormatInput(Data, O, Result);
  { "except ValueError" }
  except
    on E: EJsonError do
      ErrorText := E.Message + #10;
    on E: ECodecsUnicodeDecodeError do
      ErrorText := E.Message + #10;
  end;
  if ErrorText <> '' then
  begin
    ExitCode := 1;
    { a whole text is read before the output file is opened }
    OpenFile := OpenFile and O.JsonLines;
  end;
  if O.OutFile = '' then
    Exit;
  if OpenFile then
  begin
    Target := TBinaryIOBase(PyIO.IoOpen(O.OutFile, 'wb'));
    try
      Target.WriteStr(Result);
      Target.Close;
    finally
      Target.Free;
    end;
  end;
  Result := '';
end;

function JsonToolOutput(const Args: array of string;
  const InputText: RawByteString; out ErrorText: string;
  out ExitCode: Integer): string;
var
  O: TToolOptions;
  Data: RawByteString;
begin
  ErrorText := '';
  try
    O := ParseCommandLine(Args, Data);
  { the help goes to the output, a wrong argument to standard error }
  except
    on E: EArgParseHelp do
    begin
      ExitCode := 0;
      Exit(E.Message);
    end;
    on E: EArgumentError do
    begin
      ErrorText := E.StderrText;
      ExitCode := 2;
      Exit('');
    end;
  end;
  if O.InFile = '' then
    Data := InputText;
  Result := RunTool(O, Data, ErrorText, ExitCode);
end;

procedure JsonToolMain;
var
  Args: TStringArray;
  InputText: TBytesStream;
  Source: THandleStream;
  Data: RawByteString;
  ErrorText: string;
  O: TToolOptions;
  Got: LongInt;
  Buffer: array[0..8191] of Byte;
  I, Code: Integer;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  try
    O := ParseCommandLine(Args, Data);
  except
    on E: EArgParseHelp do
    begin
      Write(E.Message);
      Halt(0);
    end;
    on E: EArgumentError do
    begin
      Write(ErrOutput, E.StderrText);
      Halt(2);
    end;
  end;
  { standard input is read only if no file is given }
  if O.InFile = '' then
  begin
    InputText := TBytesStream.Create;
    Source := THandleStream.Create(StdInputHandle);
    try
      repeat
        Got := Source.Read(Buffer, SizeOf(Buffer));
        if Got > 0 then
          InputText.WriteBuffer(Buffer, Got);
      until Got <= 0;
      SetString(Data, PAnsiChar(InputText.Memory), InputText.Size);
    finally
      Source.Free;
      InputText.Free;
    end;
  end;
  Write(RunTool(O, Data, ErrorText, Code));
  if Code <> 0 then
  begin
    { the output first, so that both appear in the right order }
    Flush(Output);
    Write(ErrOutput, ErrorText);
    Halt(Code);
  end;
end;

end.
