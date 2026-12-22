program tracedemo;

{ The stacks of a running program. test_Traceback compiles this with debug
  information, runs it and compares the output with tracedemo.txt. Its lines
  are in that file, so change both together. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, PyIO, PyErrors, Traceback;

type
  TThing = class
    procedure Work(N: Integer);
  end;

procedure Show(const Title: string; const Lines: array of string);
var
  I: Integer;
begin
  WriteLn('== ', Title);
  for I := 0 to High(Lines) do
    Write(Lines[I]);
  Flush(Output);
end;

procedure Leaf;
begin
  Show('format_stack', FormatStack);
  Show('format_stack(1)', FormatStack(1));
  Show('format_stack(-1)', FormatStack(-1));
  WriteLn('== print_stack');
  Flush(Output);
  PrintStack(2, nil);
end;

procedure Middle;
begin
  Leaf;
end;

procedure Fails(N: Integer);
begin
  if N = 0 then
    raise EPyValueError.Create('at the end');
  Fails(N - 1);
  WriteLn('not reached');
end;

procedure TThing.Work(N: Integer);
begin
  Fails(N);
  WriteLn('not reached');
end;

var
  Thing: TThing;

procedure Nested;
begin
  try
    Fails(0);
  except
    on EPyValueError do
    begin
      StrToInt('x');
      WriteLn('not reached');
    end;
  end;
end;

procedure Context;
begin
  try
    Fails(0);
  except
    try
      Thing.Work(0);
    except
      Show('context', FormatExc);
      Show('without the context', FormatExc(NoLimit, False));
    end;
  end;
end;

{ On Windows the debug information of Context reaches into this one. }
procedure Between;
begin
  WriteLn('not called');
  WriteLn('not called');
end;

procedure Reraise;
begin
  try
    Fails(1);
  except
    raise;
  end;
end;

var
  Exc: TExcValue;
  Frame: TFrameSummary;
begin
  Middle;
  Thing := TThing.Create;
  try
    Thing.Work(1);
  except
    on E: Exception do
    begin
      Show('format_exception', FormatException(E));
      Show('format_exception with a limit', FormatException(E, -1));
      Show('format_tb', FormatTb(2));
      Show('format_exception_only', FormatExceptionOnly(E));
      Exc := ExcValueOf(E);
      Exc.AddNote('a note');
      Exc.SetCause(Exc.Another('KeyError', '''k'''));
      Show('notes and a cause', FormatException(Exc));
      Exc.Free;
    end;
  end;
  try
    Thing.Work(9);
  except
    Show('recursion', FormatExc);
  end;
  Context;
  Thing.Free;
  try
    Nested;
  except
    WriteLn('== print_exc');
    Flush(Output);
    PrintExc;
  end;
  try
    Reraise;
  except
    Show('raised again', FormatExc);
  end;
  Show('after it', FormatExc);
  if ParamCount > 0 then
    Between;
  Frame := FrameOfAddress(@Fails);
  Show('an address', [FrameRepr(Frame), #10]);
end.
