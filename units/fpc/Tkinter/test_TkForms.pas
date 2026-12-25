program test_TkForms;

{ Tests of the units TkForms and TkCharts. They need a display, as
  test_Tkinter does; without one or without Tk nothing is tested, which is
  an error with TKINTER_TEST_REQUIRED=1 in the environment. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$ifdef unix}cthreads,{$endif}
  SysUtils, PyTypes, MathX, TestKit, TclTk, Tkinter, TkForms, TkCharts;

type
  THooks = class
    procedure Report(ARoot: TTk; E: Exception);
  end;

var
  Root: TTk;

procedure THooks.Report(ARoot: TTk; E: Exception);
begin
  TestKit.Check(False, 'a handler raised ' + E.ClassName + ': ' +
    E.Message);
end;

{ types into the field, a key for each character; '<' is BackSpace }
procedure TypeIn(W: TWidget; const Text: string);
var
  I: Integer;
begin
  W.FocusForce;
  Root.Update;
  for I := 1 to Length(Text) do
  begin
    case Text[I] of
      '<': W.EventGenerate('<Key>', ['keysym', 'BackSpace']);
      '-': W.EventGenerate('<Key>', ['keysym', 'minus']);
      '.': W.EventGenerate('<Key>', ['keysym', 'period']);
      ' ': W.EventGenerate('<Key>', ['keysym', 'space']);
    else
      W.EventGenerate('<Key>', ['keysym', Text[I]]);
    end;
    Root.Update;
  end;
end;

{ Types and leaves. Expected: the text and, after a bar, the error }
procedure CheckTyped(Field: TLabelInput; const Text, Expected: string);
begin
  Field.Text := '';
  TypeIn(Field.Input, Text);
  Field.Check;
  TestKit.CheckStr(Expected, Field.Text + '|' + Field.Error,
    Field.Caption + ' "' + Text + '"');
end;

procedure TestFields;
var
  Form: TEntryForm;
  Date, Time, Lab, Low, High, Middle, Fault, Notes, Count, Name_, Signed:
    TLabelInput;
  Text: string;
begin
  Form := TEntryForm.Create(Root);
  Form.Pack(['fill', 'both']);
  Date := Form.AddField('Date', DateField);
  Time := Form.AddField('Time', ChoiceField(['8:00', '12:00', '16:00',
    '20:00', '2']));
  Lab := Form.AddField('Lab', ButtonsField(['A', 'B', 'C']));
  Low := Form.AddField('Min', DecimalField('0', '1000', '0.01'));
  High := Form.AddField('Max', DecimalField('0', '1000', '0.010'));
  Middle := Form.AddField('Middle', DecimalField('0', '1000', '0.01'));
  Low.Spin.LowerLimitOf(High.Spin);
  Low.Spin.LowerLimitOf(Middle.Spin);
  High.Spin.UpperLimitOf(Low.Spin);
  High.Spin.UpperLimitOf(Middle.Spin);
  Count := Form.AddField('Count', WholeField('5', '20'));
  Signed := Form.AddField('Signed', DecimalField('-5', '', '0.5'));
  Fault := Form.AddField('Fault', CheckField);
  Name_ := Form.AddField('Name', TextField);
  Notes := Form.AddField('Notes', LongTextField(30, 3));
  Date.Pack([]);
  Time.Pack([]);
  Lab.Pack([]);
  Low.Pack([]);
  High.Pack([]);
  Middle.Pack([]);
  Count.Pack([]);
  Signed.Pack([]);
  Fault.Pack([]);
  Name_.Pack([]);
  Notes.Pack([]);
  Root.Update;

  CheckTyped(Date, '2024-02-29', '2024-02-29|');
  CheckTyped(Date, '20a240-02-290', '2024-02-29|');
  CheckTyped(Date, '2023-02-29', '2023-02-29|Invalid date');
  CheckTyped(Date, '2023-0<', '2023-|Invalid date');
  CheckTyped(Date, '', '|A value is required');
  CheckTyped(Time, '8', '8:00|');
  CheckTyped(Time, '9', '|A value is required');
  CheckTyped(Time, '8<', '|A value is required');
  { '2' is one of the values and the beginning of another }
  CheckTyped(Time, '2', '2|');
  CheckTyped(Time, '20', '20:00|');
  CheckTyped(Count, '12', '12|');
  CheckTyped(Count, '1.2', '12|');
  CheckTyped(Count, '-250', '20|');
  CheckTyped(Count, '4', '4|Value is too low (min 5.0)');
  CheckTyped(Signed, '-3.55', '-3.5|');
  CheckTyped(Signed, '3-.', '3.|');
  CheckTyped(Signed, '-', '-|Invalid number string: -');
  CheckTyped(Signed, '99999', '99999|');
  CheckTyped(Signed, '-6', '-6|Value is too low (min -5.0)');
  CheckTyped(Name_, 'a b', 'a b|');
  CheckTyped(Name_, '', '|A value is required');
  CheckTyped(High, '1.234', '1.23|');

  { the limits of the heights, set when the field is left }
  High.Text := '';
  TypeIn(Low.Input, '10.5');
  TypeIn(High.Input, '9');
  TypeIn(Middle.Input, '11');
  TestKit.CheckStr('Value is too low (min 10.5)', High.Error, 'above Min');
  TestKit.CheckStr('', Middle.Error, 'no limit from a wrong field');
  High.Text := '';
  TypeIn(High.Input, '10.75');
  TypeIn(Name_.Input, 'x');
  TestKit.CheckStr('', High.Error, 'in the limits');
  TestKit.CheckStr('11|Value is too high (max 10.75)', Middle.Text + '|' +
    Middle.Error, 'a new limit leaves the value as it is');
  TestKit.CheckStr('red', Middle.Input.CGet('foreground').AsStr, 'colour');

  { a group of buttons }
  TestKit.Check(not Lab.Check, 'no button');
  TestKit.CheckStr('A value is required', Lab.Error, 'text for no button');
  Lab.Text := 'B';
  TestKit.Check(Lab.Check, 'a button');

  { a check box that puts fields out of use }
  Count.DisableBy(Fault);
  Lab.DisableBy(Fault);
  Count.Text := '7';
  Fault.Text := 'True';
  TestKit.CheckStr('True', Fault.Text, 'check box');
  TestKit.Check(not Count.Enabled and not Lab.Enabled, 'out of use');
  TestKit.CheckStr('|', Count.Text + Lab.Text + '|' + Count.Error +
    Lab.Error, 'empty but not wrong');
  Fault.Text := 'False';
  TestKit.Check(Count.Enabled and Lab.Enabled, 'in use again');

  { the long text and its variable }
  TBoundText(Notes.Input).Insert('end', 'line'#10'two');
  Root.Update;
  TestKit.CheckStr('line'#10'two', Notes.Text, 'from the widget');
  Notes.Text := 'new';
  Root.Update;
  TestKit.CheckStr('new', TBoundText(Notes.Input).Get('1.0', 'end-1c'),
    'to the widget');

  { the whole form }
  TestKit.Check(not Form.Check, 'faults');
  TestKit.CheckStr('Date: A value is required/Lab: A value is required/' +
    'Middle: Value is too high (max 10.75)/Count: A value is required/Signed: Value is too low ' +
    '(min -5.0)', string.Join('/', Form.Faults), 'the faults');
  Form['Signed'] := '1';
  Form.Reset(['Date', 'Lab']);
  TestKit.CheckStr('', string.Join('/', Form.Faults), 'after Reset');
  TestKit.CheckStr('/', Form['Signed'] + '/' + Form['Notes'], 'emptied');
  Text := '';
  try
    Form['Nothing'] := '1';
  except
    on E: EArgumentException do
      Text := E.Message;
  end;
  TestKit.CheckStr('There is no field Nothing', Text, 'wrong name');

  { fields that may be empty, and one that dies before its switch and its
    neighbours }
  Name_ := Form.AddField('Mail', TextField.AsOptional);
  TestKit.Check(Name_.Check, 'optional');
  High.Free;
  TypeIn(Low.Input, '5');
  Low.Spin.PassLimits;
  Lab.Free;
  Fault.Text := 'True';
  Root.Update;
  Form.DestroyWidget;
end;

{ the number of items with a tag }
function CountOf(Chart: TChartView; const Tag: string): Integer;
begin
  Result := Length(Chart.FindWithTag(Tag));
end;

procedure TestCharts;
var
  Chart: TChartView;
  Text: string;
  Box: TDoubleArray;
  I, Before: Integer;
begin
  Chart := TChartView.Create(Root, 500, 300);
  Chart.Pack(['fill', 'both', 'expand', True]);
  Chart.Title := 'Growth';
  Chart.XTitle := 'Day';
  Chart.YTitle := 'Height';
  Chart.AddLine('Lab A', TDoubleArray.Create(0, 1, 2, 3, 4),
    TDoubleArray.Create(1, 2, MathX.NaN, 4, 5));
  Chart.AddLine('Lab B', TDoubleArray.Create(0, 4),
    TDoubleArray.Create(5, 1), True);
  Chart.AddPoints('Lab A', TDoubleArray.Create(0, 1),
    TDoubleArray.Create(1, 2));
  Root.Update;
  TestKit.CheckInt(CountOf(Chart, 'series'), 5, 'three lines, two points');
  TestKit.CheckInt(CountOf(Chart, 'legend'), 4, 'two names');
  TestKit.CheckInt(CountOf(Chart, 'title') + CountOf(Chart, 'xtitle') +
    CountOf(Chart, 'ytitle'), 3, 'titles');
  Box := Chart.Coords([Chart.FindWithTag('series')[0]]);
  TestKit.CheckInt(Length(Box), 4, 'a line up to the gap');
  TestKit.Check((Box[0] < Box[2]) and (Box[1] > Box[3]), 'rightward, up');
  TestKit.CheckStr('Lab A: 1, 2', Chart.TextNear(Round(Box[2]) + 3,
    Round(Box[3]) - 2), 'near a value');
  TestKit.CheckInt(CountOf(Chart, 'tip'), 3, 'ring, box and text');
  TestKit.CheckStr('', Chart.TextNear(499, 1), 'near nothing');
  TestKit.CheckInt(CountOf(Chart, 'tip'), 0, 'gone again');

  { a new size }
  Before := Round(Box[2]);
  Chart.Configure(['width', 900]);
  Root.Geometry('900x300');
  for I := 1 to 20 do
  begin
    Root.Update;
    if Chart.WinfoWidth > 600 then
      Break;
    SysUtils.Sleep(20);
  end;
  Root.Update;
  Box := Chart.Coords([Chart.FindWithTag('series')[0]]);
  TestKit.Check(Box[2] > Before + 20, 'drawn anew for a wider window');

  { bars }
  Chart.ClearSeries;
  Chart.SetCategories(['a', 'b', 'c']);
  Chart.AddBars('x', TDoubleArray.Create(0, 1, 2),
    TDoubleArray.Create(3, -1, 2));
  Chart.AddBars('y', TDoubleArray.Create(0, 1, 2),
    TDoubleArray.Create(1, 1, 1));
  Root.Update;
  TestKit.CheckInt(CountOf(Chart, 'series'), 6, 'bars');
  TestKit.CheckInt(CountOf(Chart, 'xlabel'), 3, 'their labels');
  Box := Chart.Coords([Chart.FindWithTag('series')[1]]);
  TestKit.CheckStr('x: b, -1', Chart.TextNear(Round((Box[0] + Box[2]) / 2),
    Round(Box[3])), 'a bar downward');

  { sizes, and what is refused }
  Chart.ClearSeries;
  Chart.SetCategories([]);
  Chart.AddPoints('', TDoubleArray.Create(1, 2), TDoubleArray.Create(1, 2),
    TDoubleArray.Create(1, 4));
  Root.Update;
  Box := Chart.Coords([Chart.FindWithTag('series')[1]]);
  TestKit.CheckNear(40, Box[2] - Box[0], 'the largest', 1E-6);
  TestKit.CheckInt(CountOf(Chart, 'legend'), 0, 'no name, no legend');
  Text := '';
  try
    Chart.AddLine('', TDoubleArray.Create(1, 2), TDoubleArray.Create(1));
  except
    on E: EArgumentException do
      Text := E.Message;
  end;
  TestKit.CheckStr('2 values of X and 1 of Y', Text, 'lengths');
  { no values at all }
  Chart.ClearSeries;
  Root.Update;
  TestKit.CheckInt(CountOf(Chart, 'series'), 0, 'empty');
end;

var
  Hooks: THooks;
  Why: string;
begin
  Why := '';
  Root := nil;
  if not TclTk.TclTkAvailable then
    Why := 'Tcl/Tk is not installed'
  else
    try
      Root := TTk.Create;
    except
      on E: Exception do
        Why := E.Message;
    end;
  if Root = nil then
  begin
    WriteLn('Skipped: ', Why);
    if GetEnvironmentVariable('TKINTER_TEST_REQUIRED') = '1' then
      Halt(1);
  end
  else
  begin
    Hooks := THooks.Create;
    Root.OnCallbackException := @Hooks.Report;
    TestFields;
    TestCharts;
    Root.Free;
    Hooks.Free;
  end;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
