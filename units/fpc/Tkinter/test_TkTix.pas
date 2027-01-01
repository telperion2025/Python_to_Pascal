program test_TkTix;

{ Tests of the unit TkTix.

  tix_steps.inc has steps in Pascal, each with the Python line that it
  stands for and what CPython 3.12.13 with Tix 8.4.3 and Tk 8.6.14 on Linux
  (X11) did for that line; src/tix_goldens.py recorded them. test_Tkinter
  explains the steps.

  Without a display or Tix nothing is tested but the functions for values,
  since hardly any system has Tix today. With TIX_TEST_REQUIRED=1 in the
  environment that is an error. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}
{$DEFINE TEST_TIX}

uses
  {$ifdef unix}cthreads,{$endif}
  Classes, SysUtils, PyTypes, PyErrors, Json, TestKit, TclTk, Tkinter,
  TkTix;

{$I tkinter_harness.inc}

{ Tix is there, and the recorded steps fit to it }
function HaveTix: Boolean;
begin
  Result := False;
  try
    FreeAndNil(Root);
    Root := TkTix.TTk.Create;
    Result := Root.Tk.Eval('package require Tix') = '8.4.3';
  except
    on E: ETclError do
      WriteLn('Tix: ', E.Message);
  end;
end;

var
  Why: string = '';

begin
  Hooks := THooks.Create;
  CheckStr('{{*} {* - All files}} {{*.pas} {*.pas - Pascal}} ',
    TkTix.FileTypeList(TkDict(['*', 'All files', '*.pas', 'Pascal'])),
    'FileTypeList');
  Root := nil;
  if not TclTkAvailable then
    Why := 'Tcl/Tk is not installed'
  else if not HaveTix then
    Why := 'there is no display, or no Tix 8.4.3'
  else if not StepsFit then
    Why := 'the steps need Tk 8.6.14 with a screen of 1280x1024'
  else
    RunSteps;
  if Why <> '' then
  begin
    WriteLn('No windows tested: ', Why, '.');
    Check(GetEnvironmentVariable('TIX_TEST_REQUIRED') <> '1',
      'Tix can be tested');
  end;
  FreeAndNil(Root);
  Hooks.Free;
  Halt(TestFinish);
end.
