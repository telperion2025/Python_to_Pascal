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

{ A few widgets, for every version of Tk. What is expected is among the
  recorded steps. }
procedure TestWidgets;
var
  C: TkTix.TControl;
  B: TkTix.TComboBox;
  H: TkTix.THList;
  N: TkTix.TNoteBook;
begin
  FreeAndNil(Root);
  Root := TkTix.TTk.Create;
  C := TkTix.TControl.Create(Root, ['label', 'Number', 'integer', 1,
    'max', 5, 'min', 0, 'value', 3]);
  C.Pack;
  C.Increment;
  CheckStr('4', C['value'].AsStr, 'Control.Increment');
  C.Increment;
  C.Increment;
  CheckStr('5', C['value'].AsStr, 'Control does not go over its maximum');
  CheckStr('Number', C.Subs['label']['text'].AsStr, 'the label of Control');
  B := TkTix.TComboBox.Create(Root, ['label', 'Month:', 'dropdown', 1]);
  B.Pack;
  B.Insert('end', 'January');
  B.Insert(0, 'December');
  B.Pick(1);
  CheckStr('January', B['value'].AsStr, 'ComboBox.Pick');
  CheckStr('January', (B.Subs['entry'] as Tkinter.TEntry).Get,
    'the entry of ComboBox');
  H := TkTix.THList.Create(Root, ['separator', '.']);
  H.Pack;
  H.Add('a', ['text', 'first']);
  H.Add('a.b', ['text', 'second', 'data', 'my data']);
  CheckStr('my data', H.InfoData('a.b').AsStr, 'HList.InfoData');
  Check(H.InfoExists('a.b'), 'HList.InfoExists');
  Check(not H.InfoExists('q'), 'HList.InfoExists without the entry');
  N := TkTix.TNoteBook.Create(Root, []);
  N.Pack;
  N.Add('one', ['label', 'One']);
  N.Add('two', ['label', 'Two']);
  N.RaisePage('two');
  CheckStr('two', N.Raised, 'NoteBook.Raised');
  Root.Update;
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
  else
  begin
    if StepsFit then
      RunSteps
    else
      WriteLn('The recorded steps need Tk 8.6.14 on X11 with a screen ' +
        'of 1280x1024; skipped.');
    TestWidgets;
  end;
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
