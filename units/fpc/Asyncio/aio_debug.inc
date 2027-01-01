{ Where things were made, for the texts of the debug mode, and the stacks of
  tasks (format_helpers.py and base_tasks.py) }

const
  { DEBUG_STACK_DEPTH of constants.py }
  DEBUG_STACK_DEPTH = 10;

threadvar
  { sys.set_coroutine_origin_tracking_depth; a loop in debug mode sets it }
  TrackOrigins: Boolean;

{ the calls that lead here, the last one at the end. Skip leaves out that many
  of the last ones, which are those of this unit. }
function CaptureFrames(Skip: Integer; Limit: Integer = DEBUG_STACK_DEPTH):
  TAsyncFrames;
var
  Found: array[0..63] of CodePointer;
  I, N: Integer;
begin
  Result := nil;
  if Limit > Length(Found) then
    Limit := Length(Found);
  N := CaptureBacktrace(Skip + 1, Limit, @Found[0]);
  if N <= 0 then
    Exit;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[N - 1 - I] := Found[I];
end;

{ file, line and procedure of an address; the program knows them when it was
  compiled with -gl }
procedure FramePlace(Addr: CodePointer; out FileName, Line, Name: string);
var
  Text: string;
  I: Integer;
begin
  { "  $00401234  NAME,  line 12 of unit.pas" }
  Text := Trim(BackTraceStrFunc(Addr));
  FileName := Text;
  Line := '0';
  Name := '?';
  I := Pos(' ', Text);
  if I = 0 then
    Exit;
  FileName := Copy(Text, 1, I - 1);
  Text := Trim(Copy(Text, I, MaxInt));
  I := Pos(',  line ', Text);
  if I = 0 then
  begin
    if Text <> '' then
      Name := Text;
    Exit;
  end;
  Name := Copy(Text, 1, I - 1);
  Delete(Text, 1, I + 7);
  I := Pos(' of ', Text);
  Line := Trim(Copy(Text, 1, I - 1));
  FileName := Copy(Text, I + 4, MaxInt);
end;

{ " created at FILE:LINE", '' without frames }
function CreatedAt(const Frames: TAsyncFrames): string;
var
  FileName, Line, Name: string;
begin
  Result := '';
  if Frames = nil then
    Exit;
  FramePlace(Frames[High(Frames)], FileName, Line, Name);
  Result := 'created at ' + FileName + ':' + Line;
end;

{ traceback.format_list, without the code of the lines }
function AsyncFormatFrames(const Frames: TAsyncFrames): string;
var
  FileName, Line, Name: string;
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Frames) do
  begin
    FramePlace(Frames[I], FileName, Line, Name);
    Result := Result + '  File "' + FileName + '", line ' + Line + ', in ' +
      Name + #10;
  end;
end;

{ adds where the object was made to what an exception handler gets }
procedure AddFrames(var Context: TAsyncErrorContext; const Name: string;
  const Frames: TAsyncFrames);
var
  Text, Start: string;
begin
  if Frames = nil then
    Exit;
  Start := 'Object';
  if Name = 'handle_traceback' then
    Start := 'Handle';
  Text := AsyncFormatFrames(Frames);
  AsyncAddText(Context, Name, Start + ' created at (most recent call ' +
    'last):'#10 + Copy(Text, 1, Length(Text) - 1));
end;
