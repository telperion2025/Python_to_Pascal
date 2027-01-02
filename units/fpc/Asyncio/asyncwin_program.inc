{ The programs of asyncwin_goldens.inc, over the proactor loop, and what
  their child processes do }

function SelectorLoop: TAsyncLoop;
begin
  Result := TAsyncNetLoop.Create;
end;

function ProactorLoop: TAsyncLoop;
begin
  Result := TAsyncProactorLoop.Create;
end;

{ ---- a child process: the verbs of CHILD in src/asyncwin_goldens.py ---- }

procedure PutText(Handle: THandle; const S: RawByteString);
begin
  if S <> '' then
    FileWrite(Handle, S[1], Length(S));
end;

{ one piece of the input, '' at the end }
function GetPiece(Size: Integer): RawByteString;
var
  N: LongInt;
begin
  SetLength(Result, Size);
  N := FileRead(StdInputHandle, Result[1], Size);
  if N < 0 then
    N := 0;
  SetLength(Result, N);
end;

{ up to the end of a line, or all when Line is False }
function GetInput(Line: Boolean): RawByteString;
var
  Piece: RawByteString;
begin
  Result := '';
  repeat
    if Line then
      Piece := GetPiece(1)
    else
      Piece := GetPiece(65536);
    Result := Result + Piece;
  until (Piece = '') or (Line and (Piece = #10));
end;

function c_CommandLineToArgvW(Line: PWideChar; out Count: LongInt): PPWideChar;
  stdcall; external 'shell32.dll' name 'CommandLineToArgvW';
function c_GetCommandLineW: PWideChar;
  stdcall; external 'kernel32.dll' name 'GetCommandLineW';

{ the arguments; ParamStr does not know that \" is a quote }
function ChildArgs: TStringArray;
var
  Args: PPWideChar;
  I, N: LongInt;
begin
  Result := nil;
  { Windows frees the list when the child ends }
  Args := c_CommandLineToArgvW(c_GetCommandLineW, N);
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := UTF8Encode(UnicodeString(Args[I]));
end;

procedure RunChild;
var
  Args: TStringArray;
  Piece: RawByteString;
  I, Code: Integer;
begin
  Code := 0;
  Args := ChildArgs;
  case Args[2] of
    'cat':
      repeat
        Piece := GetPiece(65536);
        PutText(StdOutputHandle, Piece);
      until Piece = '';
    'echo':
      begin
        Piece := '';
        for I := 3 to High(Args) do
        begin
          if I > 3 then
            Piece := Piece + ' ';
          Piece := Piece + Args[I];
        end;
        PutText(StdOutputHandle, Piece + #10);
      end;
    'both':
      begin
        PutText(StdOutputHandle, GetInput(False));
        PutText(StdErrorHandle, 'err'#10);
        Code := 3;
      end;
    'outerr':
      begin
        PutText(StdOutputHandle, 'out'#10);
        PutText(StdErrorHandle, 'err'#10);
      end;
    'env':
      PutText(StdOutputHandle, GetCurrentDir + #10 +
        GetEnvironmentVariable('A') + GetEnvironmentVariable('B') + #10);
    'exit':
      Code := StrToInt(Args[3]);
    'sleep':
      Sleep(1000 * StrToInt(Args[3]));
    'read':
      begin
        PutText(StdOutputHandle, GetInput(True));
        PutText(StdErrorHandle, 'err'#10);
        Code := 5;
      end;
  end;
  Halt(Code);
end;

{ test_Asyncio win N runs one program and shows its log }
procedure TestWinPrograms;
var
  I: Integer;
  P: TNetProgram;
  Logger: TLogLogger;
  Handler: TNetLogHandler;
  Got, Source: string;
begin
  NetLoopFactory := @ProactorLoop;
  Logger := LogGetLogger('asyncio');
  Logger.Propagate := False;
  Handler := TNetLogHandler.Create;
  Logger.AddHandler(Handler);
  for I := 0 to High(WIN_STEPS) do
  begin
    if (ParamCount > 1) and (IntToStr(I) <> ParamStr(2)) then
      Continue;
    Source := WIN_STEPS[I].C;
    P := TNetProgram.Create(Source);
    try
      Got := P.Run;
    finally
      P.Free;
    end;
    if ParamCount > 1 then
      WriteLn(Source, #10, Got);
    CheckStr(Portable(WIN_STEPS[I].R), Portable(Got), 'win ' + IntToStr(I) +
      ' ' + Copy(Source, 1, 60));
  end;
  Logger.RemoveHandler(Handler);
  Handler.Free;
end;
