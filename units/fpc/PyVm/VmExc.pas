unit VmExc;

{ VmExc - the exceptions of the virtual machine, and tracebacks.

  A translation of Objects/exceptions.c, Python/traceback.c and of what
  Python/pythonrun.c prints for an exception, of CPython v3.12.13. The
  classes are the variables exXxx of VmCore; this unit makes them.

  TVmExc.Extra has the fields that only some classes have, in this order:
  - AttributeError: name, obj
  - NameError: name
  - ImportError: msg, name, path, name_from
  - StopIteration: value
  - SystemExit: code
  - OSError: errno, strerror, filename, filename2, characters_written,
    winerror
  - SyntaxError: msg, filename, lineno, offset, text, end_lineno,
    end_offset, print_file_and_line
  - UnicodeError classes: encoding, object, start, end, reason
  - BaseExceptionGroup: message, exceptions }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

type
  TVmTraceback = class(TVmObj)
  public
    NextTb, Frame: TRef;
    LastI, Line: Integer;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tyTraceback: TVmType;
  { what print_exception needs to know of a code object: the file, the name
    and the place (-1: not known) of the instruction at LastI; set by
    VmFunc }
  FramePlace: procedure(Frame: TVmObj; LastI: Integer; out FileName,
    Name: string; out Line, EndLine, Col, EndCol: Integer) = nil;

{ PyTraceBack_Here: puts the place in front of the traceback of E }
procedure AddTrace(E: TVmExc; Frame: TVmObj; LastI, Line: Integer);
{ OSError(Errno, strerror, Filename): of the subclass that belongs to it;
  Filename may be nil }
function OSErr(Errno: Integer; Filename: TVmObj): EVmError;
{ an exception of a unit of this library (EPyError and its descendants, and
  those of SysUtils) as one of Python; an EVmError stays what it is }
function FromPascal(E: Exception): EVmError;
{ the text that Python prints for an exception that nobody catches }
function ExceptionText(E: TVmObj): string;
procedure InitExc;

implementation

procedure TVmTraceback.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmTraceback.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

procedure AddTrace(E: TVmExc; Frame: TVmObj; LastI, Line: Integer);
begin
  raise VmCore.SystemErr('not written');
end;

function OSErr(Errno: Integer; Filename: TVmObj): EVmError;
begin
  raise VmCore.SystemErr('not written');
end;

function FromPascal(E: Exception): EVmError;
begin
  raise VmCore.SystemErr('not written');
end;

function ExceptionText(E: TVmObj): string;
begin
  raise VmCore.SystemErr('not written');
end;

procedure InitExc;
begin
  raise VmCore.SystemErr('not written');
end;

end.
