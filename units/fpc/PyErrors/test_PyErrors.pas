program test_PyErrors;

{ Console test runner for PyErrors. Expected values from real CPython
  3.12.3 on Linux (OSError(n, os.strerror(n), "a'b")); the errno table
  is glibc's, so the table rows run on Linux only. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyErrors, TestKit;

{$IFDEF LINUX}
type
  TRow = record
    N: Integer;
    C, S: string;
  end;

const
  ROWS: array[0..30] of TRow = (
    (N: 1; C: 'PermissionError'; S: '[Errno 1] Operation not permitted: "a''b"'),
    (N: 2; C: 'FileNotFoundError'; S: '[Errno 2] No such file or directory: "a''b"'),
    (N: 3; C: 'ProcessLookupError'; S: '[Errno 3] No such process: "a''b"'),
    (N: 4; C: 'InterruptedError'; S: '[Errno 4] Interrupted system call: "a''b"'),
    (N: 5; C: 'OSError'; S: '[Errno 5] Input/output error: "a''b"'),
    (N: 9; C: 'OSError'; S: '[Errno 9] Bad file descriptor: "a''b"'),
    (N: 10; C: 'ChildProcessError'; S: '[Errno 10] No child processes: "a''b"'),
    (N: 11; C: 'BlockingIOError'; S: '[Errno 11] Resource temporarily unavailable: "a''b"'),
    (N: 12; C: 'OSError'; S: '[Errno 12] Cannot allocate memory: "a''b"'),
    (N: 13; C: 'PermissionError'; S: '[Errno 13] Permission denied: "a''b"'),
    (N: 17; C: 'FileExistsError'; S: '[Errno 17] File exists: "a''b"'),
    (N: 20; C: 'NotADirectoryError'; S: '[Errno 20] Not a directory: "a''b"'),
    (N: 21; C: 'IsADirectoryError'; S: '[Errno 21] Is a directory: "a''b"'),
    (N: 22; C: 'OSError'; S: '[Errno 22] Invalid argument: "a''b"'),
    (N: 24; C: 'OSError'; S: '[Errno 24] Too many open files: "a''b"'),
    (N: 29; C: 'OSError'; S: '[Errno 29] Illegal seek: "a''b"'),
    (N: 32; C: 'BrokenPipeError'; S: '[Errno 32] Broken pipe: "a''b"'),
    (N: 98; C: 'OSError'; S: '[Errno 98] Address already in use: "a''b"'),
    (N: 99; C: 'OSError'; S: '[Errno 99] Cannot assign requested address: "a''b"'),
    (N: 103; C: 'ConnectionAbortedError'; S: '[Errno 103] Software caused connection abort: "a''b"'),
    (N: 104; C: 'ConnectionResetError'; S: '[Errno 104] Connection reset by peer: "a''b"'),
    (N: 106; C: 'OSError'; S: '[Errno 106] Transport endpoint is already connected: "a''b"'),
    (N: 107; C: 'OSError'; S: '[Errno 107] Transport endpoint is not connected: "a''b"'),
    (N: 108; C: 'BrokenPipeError'; S: '[Errno 108] Cannot send after transport endpoint shutdown: "a''b"'),
    (N: 110; C: 'TimeoutError'; S: '[Errno 110] Connection timed out: "a''b"'),
    (N: 111; C: 'ConnectionRefusedError'; S: '[Errno 111] Connection refused: "a''b"'),
    (N: 114; C: 'BlockingIOError'; S: '[Errno 114] Operation already in progress: "a''b"'),
    (N: 115; C: 'BlockingIOError'; S: '[Errno 115] Operation now in progress: "a''b"'),
    (N: 133; C: 'OSError'; S: '[Errno 133] Memory page has hardware error: "a''b"'),
    (N: 134; C: 'OSError'; S: '[Errno 134] Unknown error 134: "a''b"'),
    (N: -1; C: 'OSError'; S: '[Errno -1] Unknown error -1: "a''b"'));
{$ENDIF}

var
  {$IFDEF LINUX}
  I: Integer;
  {$ENDIF}
  E: EPyOSError;
  X: EPyError;
begin
  {$IFDEF LINUX}
  for I := 0 to High(ROWS) do
  begin
    E := PyOSError(ROWS[I].N, '"a''b"');
    CheckStr(ROWS[I].C, E.PyName, 'class of errno ' + IntToStr(ROWS[I].N));
    CheckStr(ROWS[I].S, E.Message, 'text of errno ' + IntToStr(ROWS[I].N));
    E.Free;
  end;
  {$ENDIF}
  E := PyOSError(PY_ENOENT, '''x''', '''y''');
  CheckStr('[Errno 2] No such file or directory: ''x'' -> ''y''',
    E.Message, 'two filenames');
  CheckStr('FileNotFoundError', E.PyName, 'ENOENT class');
  E.Free;
  E := PyOSError(PY_ECONNREFUSED);
  Check(E is EPyConnectionError, 'refused is a ConnectionError');
  CheckInt(PY_ECONNREFUSED, E.Errno, 'errno attribute');
  E.Free;
  E := PyBlockingIOError(PY_EAGAIN, 'write could not complete', 7);
  CheckStr('BlockingIOError', E.PyName, 'blocking class');
  CheckInt(7, E.CharactersWritten, 'characters_written');
  E.Free;
  E := EPyOSError.Create('plain');
  Check(not E.HasErrno, 'OSError(text) has no errno');
  CheckStr('plain', E.Message, 'OSError(text) str');
  E.Free;
  {$IFDEF WINDOWS}
  E := PyWindowsError(10061);
  CheckStr('ConnectionRefusedError', E.PyName, 'WSAECONNREFUSED class');
  CheckStr('[WinError 10061]', Copy(E.Message, 1, 16), 'WinError prefix');
  CheckInt(10061, E.Errno, 'WSA codes are their own errno');
  E.Free;
  {$ENDIF}
  X := EPyKeyError.Create('k');
  Check((X is EPyLookupError) and (X.PyName = 'KeyError'), 'KeyError');
  X.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
