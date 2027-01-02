program pyvm_run;

{ pyvm_run - runs a Python script with the machine of this library:
  pyvm_run file.py arg... runs the file as __main__, like python3.12
  file.py arg... does, and exits with its code. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyVm;

var
  FS: TFileStream;
  S: string;
  Code: Integer;

begin
  if ParamCount < 1 then
    Halt(2);
  FS := TFileStream.Create(ParamStr(1), fmOpenRead or fmShareDenyNone);
  try
    SetLength(S, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(S[1], FS.Size);
  finally
    FS.Free;
  end;
  Code := PyVm.RunMain(S, ParamStr(1));
  Halt(Code);
end.
