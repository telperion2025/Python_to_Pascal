unit ArgParseFiles;

{ ArgParseFiles - argparse.FileType, for arguments that are files.

  Translated from class FileType of CPython 3.12.13 Lib/argparse.py (PSF).
  It is a unit of its own, so that ArgParse does not bring PyIO into programs
  without such arguments.

  Use it as the class of the argument:

      F := TFileTypeArgument(Parser.AddArgument(['infile'],
        TFileTypeArgument));
      Args := Parser.ParseArgs(ArgList);
      WriteLn(TTextIOBase(F.FileOf(Args)).Read);

  Differences from Python:
    - A value in the namespace is a text, the repr() of the file; FileOf gives
      the file that belongs to it.
    - The files belong to the argument, which closes and frees them when its
      parser is freed. Set OwnsFiles to False to keep them, or take one with
      Release.
    - '-' stands for a stream over the standard input or output of the
      program. It is made at the first use and is shared by all arguments.
    - Python 3.14 deprecates FileType: it opens files, also with mode 'w',
      before all arguments are checked.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyIO, Json, ArgParse;

type
  TFileTypeArgument = class(TArgument)
  private
    FMode, FEncoding, FErrors: string;
    FBufSize: Integer;
    FFiles: array of TIOBase;
    FOwnsFiles: Boolean;
    function IndexOfValue(const Value: TArgData): Integer;
    procedure SetMode(const Value: string);
    procedure SetBufSize(Value: Integer);
    procedure SetEncoding(const Value: string);
    procedure SetErrors(const Value: string);
  public
    constructor Create(const ANames: array of string; AOptional: Boolean);
      override;
    destructor Destroy; override;
    { FileType.__call__: opens the file with this name }
    function ConvertText(const Text: string): TArgData; override;
    { FileType.__repr__ }
    function TypeRepr: string;
    { how many files the argument has in Args }
    function FileCount(Args: TParsedArguments): Integer;
    { the file at place Index of the argument in Args, nil if there is none }
    function FileOf(Args: TParsedArguments; Index: Integer = 0): TIOBase;
    { the file of a value, for an action of one's own }
    function FileOfValue(const Value: TArgData): TIOBase;
    { FileOf, and from now on the file is the caller's to free }
    function Release(Args: TParsedArguments; Index: Integer = 0): TIOBase;
    { the arguments of open(); '' is None }
    property OpenMode: string read FMode write SetMode;
    property BufSize: Integer read FBufSize write SetBufSize;
    property FileEncoding: string read FEncoding write SetEncoding;
    property FileErrors: string read FErrors write SetErrors;
    property OwnsFiles: Boolean read FOwnsFiles write FOwnsFiles;
  end;

{ sys.stdin, sys.stdout and their buffer, as '-' gives them }
function StandardFile(Input, Binary: Boolean): TIOBase;

implementation

uses
  PyErrors, StringX;

var
  { by input or output, then by text or binary }
  StdFiles: array[Boolean, Boolean] of TIOBase;
  StdLock: TRTLCriticalSection;

function StandardFile(Input, Binary: Boolean): TIOBase;
var
  Fd: PtrInt;
  Mode: string;
begin
  EnterCriticalSection(StdLock);
  try
    if StdFiles[Input, Binary] = nil then
    begin
      if Input then
      begin
        Fd := StdInputHandle;
        Mode := 'r';
      end
      else
      begin
        Fd := StdOutputHandle;
        Mode := 'w';
      end;
      { the text stream stands on the binary one, so that both read on where
        the other has stopped; the descriptor stays open }
      if Binary then
        StdFiles[Input, True] := PyIO.IoOpenFd(Fd, Mode + 'b', -1, '', '',
          PyIO.NewlineNone, False)
      else
      begin
        StdFiles[Input, False] := TTextIOWrapper.Create(
          TBinaryIOBase(ArgParseFiles.StandardFile(Input, True)));
        TTextIOWrapper(StdFiles[Input, False]).OwnsBuffer := False;
        TTextIOWrapper(StdFiles[Input, False]).SetMode(Mode);
      end;
    end;
    Result := StdFiles[Input, Binary];
  finally
    LeaveCriticalSection(StdLock);
  end;
end;

{ is this one of the shared streams? }
function IsStandard(F: TIOBase): Boolean;
var
  Input, Binary: Boolean;
begin
  Result := False;
  for Input := False to True do
    for Binary := False to True do
      if F = StdFiles[Input, Binary] then
        Result := True;
end;

{ repr(); the streams have no names here, but they do in Python }
function FileRepr(F: TIOBase): string;
var
  P, Q: Integer;
  Name: string;
begin
  Result := F.Repr;
  if not IsStandard(F) then
    Exit;
  if (F = StdFiles[True, False]) or (F = StdFiles[True, True]) then
    Name := '<stdin>'
  else
    Name := '<stdout>';
  P := Pos(' name=', Result) + Length(' name=');
  Q := P;
  while not (Result[Q] in [' ', '>']) do
    Inc(Q);
  Result := Copy(Result, 1, P - 1) + '''' + Name + '''' +
    Copy(Result, Q, MaxInt);
end;

constructor TFileTypeArgument.Create(const ANames: array of string;
  AOptional: Boolean);
begin
  inherited Create(ANames, AOptional);
  FMode := 'r';
  FBufSize := -1;
  FOwnsFiles := True;
  TypeName := TypeRepr;
end;

destructor TFileTypeArgument.Destroy;
var
  I: Integer;
begin
  if FOwnsFiles then
    for I := 0 to High(FFiles) do
      if not IsStandard(FFiles[I]) then
        FreeAndNil(FFiles[I]);
  inherited Destroy;
end;

{ messages show how the type was made, so its name follows the properties }
procedure TFileTypeArgument.SetMode(const Value: string);
begin
  FMode := Value;
  TypeName := TypeRepr;
end;

procedure TFileTypeArgument.SetBufSize(Value: Integer);
begin
  FBufSize := Value;
  TypeName := TypeRepr;
end;

procedure TFileTypeArgument.SetEncoding(const Value: string);
begin
  FEncoding := Value;
  TypeName := TypeRepr;
end;

procedure TFileTypeArgument.SetErrors(const Value: string);
begin
  FErrors := Value;
  TypeName := TypeRepr;
end;

function TFileTypeArgument.TypeRepr: string;
begin
  Result := 'FileType(' + StringX.PythonReprOf(Json.JsonString(FMode));
  if FBufSize <> -1 then
    Result := Result + ', ' + IntToStr(FBufSize);
  if FEncoding <> '' then
    Result := Result + ', encoding=' +
      StringX.PythonReprOf(Json.JsonString(FEncoding));
  if FErrors <> '' then
    Result := Result + ', errors=' +
      StringX.PythonReprOf(Json.JsonString(FErrors));
  Result := Result + ')';
end;

function TFileTypeArgument.ConvertText(const Text: string): TArgData;
var
  F: TIOBase;
begin
  { the special argument "-" means sys.std(in,out) }
  if Text = '-' then
  begin
    if Pos('r', FMode) > 0 then
      F := ArgParseFiles.StandardFile(True, Pos('b', FMode) > 0)
    else if (Pos('w', FMode) > 0) or (Pos('a', FMode) > 0) or
      (Pos('x', FMode) > 0) then
      F := ArgParseFiles.StandardFile(False, Pos('b', FMode) > 0)
    else
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('argument "-" with mode ' +
        StringX.PythonReprOf(Json.JsonString(FMode)));
  end
  else
    { all other arguments are used as file names }
    try
      F := PyIO.IoOpen(Text, FMode, FBufSize, FEncoding, FErrors);
    except
      on E: EPyOSError do
        { DOWNPORT: raise -> error code }
        raise EArgumentTypeError.Create('can''t open ''' + Text + ''': ' +
          E.Message);
    end;
  SetLength(FFiles, Length(FFiles) + 1);
  FFiles[High(FFiles)] := F;
  Result := Json.JsonString(FileRepr(F));
  { a text does not use this field: here it tells which file it is }
  Result.IntValue := Length(FFiles);
end;

function TFileTypeArgument.IndexOfValue(const Value: TArgData): Integer;
begin
  Result := -1;
  if (Value.Kind = jkString) and (Value.IntValue >= 1) and
    (Value.IntValue <= Length(FFiles)) then
    Result := Integer(Value.IntValue) - 1;
end;

function TFileTypeArgument.FileOfValue(const Value: TArgData): TIOBase;
var
  I: Integer;
begin
  Result := nil;
  I := IndexOfValue(Value);
  if I >= 0 then
    Result := FFiles[I];
end;

function TFileTypeArgument.FileCount(Args: TParsedArguments): Integer;
var
  Data: TArgData;
begin
  Data := Args.GetData(Dest);
  if Data.Kind = jkArray then
    Result := Length(Data.Items)
  else
    Result := Ord(IndexOfValue(Data) >= 0);
end;

function TFileTypeArgument.FileOf(Args: TParsedArguments;
  Index: Integer): TIOBase;
var
  Data: TArgData;
begin
  Data := Args.GetData(Dest);
  if Data.Kind = jkArray then
  begin
    if (Index < 0) or (Index > High(Data.Items)) then
      Exit(nil);
    Data := Data.Items[Index];
  end
  else if Index <> 0 then
    Exit(nil);
  Result := FileOfValue(Data);
end;

function TFileTypeArgument.Release(Args: TParsedArguments;
  Index: Integer): TIOBase;
var
  I: Integer;
begin
  Result := FileOf(Args, Index);
  if (Result <> nil) and not IsStandard(Result) then
    for I := 0 to High(FFiles) do
      if FFiles[I] = Result then
        FFiles[I] := nil;
end;

{ at the end: write what is waiting, then free the text streams first }
procedure FreeStandard;
var
  Input, Binary: Boolean;
begin
  for Binary := False to True do
    for Input := False to True do
    begin
      try
        if (StdFiles[Input, Binary] <> nil) and
          not StdFiles[Input, Binary].Closed then
          StdFiles[Input, Binary].Flush;
      except
        { nobody reads the output any more: there is no one to tell }
        on EPyError do;
      end;
      FreeAndNil(StdFiles[Input, Binary]);
    end;
end;

initialization
  InitCriticalSection(StdLock);

finalization
  FreeStandard;
  DoneCriticalSection(StdLock);

end.
