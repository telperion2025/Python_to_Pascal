unit TkForms;

{ TkForms - fields for forms that check what is typed, for the unit Tkinter.

  After chapters 4, 5, 6 and 9 of "Python GUI Programming with Tkinter",
  second edition, where these widgets are built; own code. ValidatedMixin is
  TFieldChecker, LabelInput with FieldTypes is TLabelInput with a
  TFieldSpec, DataRecordForm is TEntryForm.

    Form := TEntryForm.Create(Root);
    Form.AddField('Date', DateField).Grid(['row', 0, 'column', 0]);
    Form.AddField('Lab', ButtonsField(['A', 'B', 'C']))
      .Grid(['row', 0, 'column', 1]);
    Low := Form.AddField('Min height', DecimalField('0', '1000', '0.01'));
    High := Form.AddField('Max height', DecimalField('0', '1000', '0.01'));
    Low.Spin.LowerLimitOf(High.Spin);
    Form.Pack([]);
    ...
    if Form.Check then
      Save(Form['Date'], Form['Min height']);

  A key that cannot be part of a right value does nothing. When a field is
  left its text is checked; what is wrong stands in red below the field.
  Fields have to be filled, unless their specification says Optional.

  Differences from the book: text pasted into a field is taken if all of it
  fits; an increment of 10 allows whole numbers; the limits of one number
  field are set by another field directly, not through a variable; the
  value of a field is text, 'True' or 'False' for a check box. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Tkinter, TkTtk;

type
  { a key press or a paste that would change the text }
  TKeyTry = record
    Current, Proposed: string;
    { what is put in or taken out, and where: from 0 }
    Part: string;
    Index: Integer;
    Deleting: Boolean;
  end;
  { False: the key does nothing }
  TKeyCheck = function(const Key: TKeyTry): Boolean of object;
  { '', or what is wrong with the text }
  TTextCheck = function: string of object;

  { Adds checks to an entry, combobox or spinbox. It belongs to whoever made
    it, and has to live as long as the widget. }
  TFieldChecker = class
  private
    FWidget: TWidget;
    FError: string;
    FOnKey: TKeyCheck;
    FOnLeave: TTextCheck;
    FOnChecked: TTkCommandMethod;
    function Called(const Args: array of TTkValue): TTkValue;
    procedure SetError(const Text: string);
  public
    { either check may be nil }
    constructor Create(AWidget: TWidget; OnKey: TKeyCheck;
      OnLeave: TTextCheck);
    { trigger_focusout_validation: checks the text as it is now }
    function Check: Boolean;
    { of the last check; a key press clears it }
    property Error: string read FError;
    { called after each check }
    property OnChecked: TTkCommandMethod read FOnChecked write FOnChecked;
  end;

  { an entry that may not be empty }
  TRequiredEntry = class(TkTtk.TEntry)
  private
    FChecker: TFieldChecker;
    FOptional: Boolean;
    function LeaveCheck: string;
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    destructor Destroy; override;
    property Checker: TFieldChecker read FChecker;
    property Optional: Boolean read FOptional write FOptional;
  end;

  { an entry for a date as 2024-03-15 }
  TDateEntry = class(TkTtk.TEntry)
  private
    FChecker: TFieldChecker;
    FOptional: Boolean;
    function KeyCheck(const Key: TKeyTry): Boolean;
    function LeaveCheck: string;
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    destructor Destroy; override;
    property Checker: TFieldChecker read FChecker;
    property Optional: Boolean read FOptional write FOptional;
  end;

  { a combobox that takes only its values: typing completes the one that is
    left, and deleting empties it }
  TValidatedCombobox = class(TkTtk.TCombobox)
  private
    FChecker: TFieldChecker;
    FOptional: Boolean;
    function KeyCheck(const Key: TKeyTry): Boolean;
    function LeaveCheck: string;
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    destructor Destroy; override;
    property Checker: TFieldChecker read FChecker;
    property Optional: Boolean read FOptional write FOptional;
  end;

  { a spinbox for numbers from Low to High with as many decimals as the
    increment has; the options from, to and increment set them }
  TValidatedSpinbox = class(TkTtk.TSpinbox)
  private
    FChecker: TFieldChecker;
    FOptional: Boolean;
    FDecimals: Integer;
    { those whose limits this one sets, and those that set its limits }
    FLowerOf, FUpperOf, FSources: array of TValidatedSpinbox;
    function KeyCheck(const Key: TKeyTry): Boolean;
    function LeaveCheck: string;
    procedure Pass(Event: TTkEvent);
    procedure NewLimit(const Option: string; Value: Double);
    procedure Forget(Other: TValidatedSpinbox);
  public
    constructor Create(AMaster: TMisc; const Pairs: array of TTkValue);
    destructor Destroy; override;
    { When this one is left with a right value, that becomes the least or
      the greatest value of Other, which is checked anew. }
    procedure LowerLimitOf(Other: TValidatedSpinbox);
    procedure UpperLimitOf(Other: TValidatedSpinbox);
    procedure PassLimits;
    property Checker: TFieldChecker read FChecker;
    property Optional: Boolean read FOptional write FOptional;
  end;

  { radio buttons side by side, one of which has to be chosen }
  TValidatedRadioGroup = class(TkTtk.TFrame)
  private
    FVariable: TVariable;
    FButtons: array of TkTtk.TRadiobutton;
    FError: string;
    FOptional: Boolean;
    FOnChecked: TTkCommandMethod;
    procedure Left_;
  public
    { Variable nil: the group makes one }
    constructor Create(AMaster: TMisc; Variable: TVariable;
      const Values: array of string);
    function Check: Boolean;
    procedure Enable(Enabled: Boolean);
    property Variable: TVariable read FVariable;
    property Error: string read FError;
    property Optional: Boolean read FOptional write FOptional;
    property OnChecked: TTkCommandMethod read FOnChecked write FOnChecked;
  end;

  { a text of several lines that follows a variable, and the variable it }
  TBoundText = class(TText)
  private
    FVariable: TVariable;
    FTrace: string;
    FBusy: Boolean;
    procedure FromVariable;
    procedure ToVariable;
  protected
    procedure CloseWindow; override;
  public
    constructor Create(AMaster: TMisc; Variable: TVariable;
      const Pairs: array of TTkValue);
    property Variable: TVariable read FVariable;
  end;

  TFieldKind = (fkText, fkDate, fkChoice, fkButtons, fkLongText, fkNumber,
    fkCheck);
  TFieldSpec = record
    Kind: TFieldKind;
    Optional: Boolean;
    { of fkChoice and fkButtons }
    Values: TStringArray;
    { of fkNumber; '' for no limit }
    Low, High, Increment: string;
    { of fkLongText, in characters }
    Width, Height: Integer;
    function AsOptional: TFieldSpec;
  end;

  { a caption, the field below it, and below that what is wrong }
  TLabelInput = class(TkTtk.TFrame)
  private
    FSpec: TFieldSpec;
    FCaption: string;
    FInput: TWidget;
    FVariable: TVariable;
    FFault: TkTtk.TLabel;
    FChecker: TFieldChecker;
    FGroup: TValidatedRadioGroup;
    FDisabledBy: TVariable;
    FTrace: string;
    procedure Checked;
    procedure SwitchChanged;
    function GetError: string;
    function GetText: string;
    procedure SetText(const Text: string);
    function GetEnabled: Boolean;
    procedure SetEnabled(Value: Boolean);
    function GetSpin: TValidatedSpinbox;
  protected
    procedure CloseWindow; override;
  public
    constructor Create(AMaster: TMisc; const Caption: string;
      const Spec: TFieldSpec);
    { True if the text is right; else Error tells and is shown }
    function Check: Boolean;
    { the field is empty and out of use while the check box is set }
    procedure DisableBy(Switch: TLabelInput);
    { the widget inside }
    property Input: TWidget read FInput;
    { of a number field }
    property Spin: TValidatedSpinbox read GetSpin;
    property Variable: TVariable read FVariable;
    property Caption: string read FCaption;
    property Error: string read GetError;
    property Text: string read GetText write SetText;
    property Enabled: Boolean read GetEnabled write SetEnabled;
  end;

  { fields by their captions }
  TEntryForm = class(TkTtk.TFrame)
  private
    FFields: array of TLabelInput;
    function GetField(const Caption: string): TLabelInput;
    function GetText(const Caption: string): string;
    procedure SetText(const Caption, Text: string);
  public
    { Parent: the form, or a frame in it }
    function AddField(const Caption: string; const Spec: TFieldSpec;
      Parent: TMisc = nil): TLabelInput;
    { the captions, in the order they were added }
    function Captions: TStringArray;
    { checks all fields }
    function Check: Boolean;
    { after Check: 'Caption: what is wrong' }
    function Faults: TStringArray;
    { empties all fields but the ones named }
    procedure Reset(const Keep: array of string);
    procedure Reset;
    property Fields[const Caption: string]: TLabelInput read GetField;
    property Texts[const Caption: string]: string read GetText
      write SetText; default;
  end;

function TextField: TFieldSpec;
function DateField: TFieldSpec;
function LongTextField(Width: Integer = 60; Height: Integer = 5):
  TFieldSpec;
function CheckField: TFieldSpec;
function ChoiceField(const Values: array of string): TFieldSpec;
function ButtonsField(const Values: array of string): TFieldSpec;
{ Increment also tells how many decimals are allowed }
function DecimalField(const Low, High, Increment: string): TFieldSpec;
function WholeField(const Low, High: string): TFieldSpec;

implementation

uses
  SysUtils, Math, Json;

const
  cRequired = 'A value is required';

{ ---- TFieldChecker }

constructor TFieldChecker.Create(AWidget: TWidget; OnKey: TKeyCheck;
  OnLeave: TTextCheck);
begin
  inherited Create;
  FWidget := AWidget;
  FOnKey := OnKey;
  FOnLeave := OnLeave;
  FWidget.Configure(['validate', 'all', 'validatecommand',
    TkTuple([FWidget.RegisterFunc(@Called), '%P', '%s', '%S', '%V', '%i',
    '%d'])]);
end;

procedure TFieldChecker.SetError(const Text: string);
begin
  FError := Text;
  if Text = '' then
    FWidget.Configure(['foreground', ''])
  else
    FWidget.Configure(['foreground', 'red']);
  if FOnChecked <> nil then
    FOnChecked();
end;

function TFieldChecker.Called(const Args: array of TTkValue): TTkValue;
var
  Key: TKeyTry;
  Event: string;
begin
  Result := True;
  if FWidget.CGet('state').AsStr = 'disabled' then
    Exit;
  Event := Args[3].AsStr;
  if Event = 'focusout' then
    Result := Check
  else if Event = 'key' then
  begin
    if FError <> '' then
      SetError('');
    Key.Proposed := Args[0].AsStr;
    Key.Current := Args[1].AsStr;
    Key.Part := Args[2].AsStr;
    Key.Index := Args[4].AsInt;
    Key.Deleting := Args[5].AsStr = '0';
    if FOnKey <> nil then
      Result := FOnKey(Key);
  end;
end;

function TFieldChecker.Check: Boolean;
var
  Text: string;
begin
  Text := '';
  if (FOnLeave <> nil) and (FWidget.CGet('state').AsStr <> 'disabled') then
    Text := FOnLeave();
  SetError(Text);
  Result := Text = '';
end;

{ ---- TRequiredEntry }

constructor TRequiredEntry.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  inherited Create(AMaster, Pairs);
  FChecker := TFieldChecker.Create(Self, nil, @LeaveCheck);
end;

destructor TRequiredEntry.Destroy;
begin
  inherited Destroy;
  FChecker.Free;
end;

function TRequiredEntry.LeaveCheck: string;
begin
  Result := '';
  if not FOptional and (Get() = '') then
    Result := cRequired;
end;

{ ---- TDateEntry }

constructor TDateEntry.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  inherited Create(AMaster, Pairs);
  FChecker := TFieldChecker.Create(Self, @KeyCheck, @LeaveCheck);
end;

destructor TDateEntry.Destroy;
begin
  inherited Destroy;
  FChecker.Free;
end;

function TDateEntry.KeyCheck(const Key: TKeyTry): Boolean;
var
  I: Integer;
begin
  Result := True;
  if Key.Deleting then
    Exit;
  for I := 1 to Length(Key.Part) do
    case Key.Index + I of
      5, 8: Result := Result and (Key.Part[I] = '-');
      1..4, 6, 7, 9, 10: Result := Result and (Key.Part[I] in ['0'..'9']);
    else
      Result := False;
    end;
end;

function TDateEntry.LeaveCheck: string;
var
  Text: string;
  Parts: TStringArray;
  Day: TDateTime;
  Year, Month, DayOf: Integer;
begin
  Text := Get();
  if Text = '' then
  begin
    if FOptional then
      Exit('');
    Exit(cRequired);
  end;
  Result := 'Invalid date';
  Parts := Text.Split(['-']);
  if (Length(Parts) = 3) and (Length(Parts[0]) = 4) then
    if TryStrToInt(Parts[0], Year) and TryStrToInt(Parts[1], Month) and
      TryStrToInt(Parts[2], DayOf) then
      if (Year in [1..255]) or ((Year > 255) and (Year <= 9999)) then
        if (Month in [1..12]) and (DayOf in [1..31]) then
          if TryEncodeDate(Year, Month, DayOf, Day) then
            Result := '';
end;

{ ---- TValidatedCombobox }

constructor TValidatedCombobox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
begin
  inherited Create(AMaster, Pairs);
  FChecker := TFieldChecker.Create(Self, @KeyCheck, @LeaveCheck);
end;

destructor TValidatedCombobox.Destroy;
begin
  inherited Destroy;
  FChecker.Free;
end;

function TValidatedCombobox.KeyCheck(const Key: TKeyTry): Boolean;
var
  All: TTkValue;
  I, Found: Integer;
  One: string;
begin
  if Key.Deleting then
  begin
    SetValue('');
    Exit(True);
  end;
  Found := 0;
  One := '';
  All := CGet('values');
  for I := 0 to All.Count - 1 do
    if LowerCase(All[I].AsStr).StartsWith(LowerCase(Key.Proposed)) then
    begin
      Inc(Found);
      One := All[I].AsStr;
      { the whole text of one is that one, though others go on }
      if SameText(One, Key.Proposed) and (Found > 1) then
        Exit(True);
    end;
  Result := Found > 1;
  if Found = 1 then
  begin
    { the key itself is no longer needed }
    SetValue(One);
    ICursor('end');
  end;
end;

function TValidatedCombobox.LeaveCheck: string;
var
  All: TTkValue;
  I: Integer;
begin
  if Get() = '' then
  begin
    if FOptional then
      Exit('');
    Exit(cRequired);
  end;
  { a text may be the beginning of several values }
  All := CGet('values');
  for I := 0 to All.Count - 1 do
    if All[I].AsStr = Get() then
      Exit('');
  Result := 'Not one of the values';
end;

{ ---- TValidatedSpinbox }

{ digits after the point that are not 0 at the end }
function DecimalsOf(const Number: string): Integer;
var
  Text: string;
begin
  if Pos('.', Number) = 0 then
    Exit(0);
  Text := Number;
  while Text[Length(Text)] = '0' do
    SetLength(Text, Length(Text) - 1);
  Result := Length(Text) - Pos('.', Text);
end;

{ False: no number }
function NumberOf(const Text: string; out Value: Double): Boolean;
var
  I: Integer;
  Digits: Boolean;
begin
  Value := 0;
  Digits := False;
  for I := 1 to Length(Text) do
    if Text[I] in ['0'..'9'] then
      Digits := True
    else if not (Text[I] = '.') and not ((Text[I] = '-') and (I = 1)) then
      Exit(False);
  if not Digits or (Length(Text) - Length(Text.Replace('.', '')) > 1) then
    Exit(False);
  Value := Json.PythonFloatParse(Text);
  Result := True;
end;

constructor TValidatedSpinbox.Create(AMaster: TMisc;
  const Pairs: array of TTkValue);
var
  Cnf: TTkValue;
begin
  Cnf := TkCnfMerge(Pairs);
  if not Cnf.HasKey('from') and not Cnf.HasKey('from_') then
    Cnf.Put('from', '-Infinity');
  if not Cnf.HasKey('to') then
    Cnf.Put('to', 'Infinity');
  if Cnf.HasKey('increment') then
    FDecimals := DecimalsOf(Cnf['increment'].AsStr);
  inherited Create(AMaster, [Cnf]);
  FChecker := TFieldChecker.Create(Self, @KeyCheck, @LeaveCheck);
  Bind('<FocusOut>', @Pass, True);
end;

destructor TValidatedSpinbox.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FLowerOf) do
    FLowerOf[I].Forget(Self);
  for I := 0 to High(FUpperOf) do
    FUpperOf[I].Forget(Self);
  for I := 0 to High(FSources) do
    FSources[I].Forget(Self);
  inherited Destroy;
  FChecker.Free;
end;

procedure TValidatedSpinbox.Forget(Other: TValidatedSpinbox);
var
  I: Integer;
begin
  for I := High(FLowerOf) downto 0 do
    if FLowerOf[I] = Other then
      System.Delete(FLowerOf, I, 1);
  for I := High(FUpperOf) downto 0 do
    if FUpperOf[I] = Other then
      System.Delete(FUpperOf, I, 1);
  for I := High(FSources) downto 0 do
    if FSources[I] = Other then
      System.Delete(FSources, I, 1);
end;

function TValidatedSpinbox.KeyCheck(const Key: TKeyTry): Boolean;
var
  I, Points: Integer;
  Value: Double;
begin
  if Key.Deleting then
    Exit(True);
  Points := 0;
  for I := 1 to Length(Key.Proposed) do
    case Key.Proposed[I] of
      '0'..'9': ;
      '-':
        if (I > 1) or (CGet('from').AsFloat >= 0) then
          Exit(False);
      '.':
        begin
          Inc(Points);
          if (Points > 1) or (FDecimals = 0) or
            (Length(Key.Proposed) - I > FDecimals) then
            Exit(False);
        end;
    else
      Exit(False);
    end;
  Result := True;
  { '-' and '.' may become a number }
  if NumberOf(Key.Proposed, Value) then
    Result := Value <= CGet('to').AsFloat;
end;

function TValidatedSpinbox.LeaveCheck: string;
var
  Value: Double;
  Text: string;
begin
  Text := Get();
  if FOptional and (Text = '') then
    Exit('');
  if Text = '' then
    Exit(cRequired);
  if not NumberOf(Text, Value) then
    Exit('Invalid number string: ' + Text);
  Result := '';
  if Value < CGet('from').AsFloat then
    Result := 'Value is too low (min ' +
      Json.PythonFloatRepr(CGet('from').AsFloat) + ')';
  if Value > CGet('to').AsFloat then
    Result := 'Value is too high (max ' +
      Json.PythonFloatRepr(CGet('to').AsFloat) + ')';
end;

procedure TValidatedSpinbox.LowerLimitOf(Other: TValidatedSpinbox);
begin
  System.Insert(Other, FLowerOf, Length(FLowerOf));
  System.Insert(Self, Other.FSources, Length(Other.FSources));
end;

procedure TValidatedSpinbox.UpperLimitOf(Other: TValidatedSpinbox);
begin
  System.Insert(Other, FUpperOf, Length(FUpperOf));
  System.Insert(Self, Other.FSources, Length(Other.FSources));
end;

procedure TValidatedSpinbox.Pass(Event: TTkEvent);
begin
  if Event.Widget = Self then
    PassLimits;
end;

procedure TValidatedSpinbox.PassLimits;
var
  Value: Double;
  I: Integer;
begin
  if (LeaveCheck <> '') or not NumberOf(Get(), Value) then
    Exit;
  for I := 0 to High(FLowerOf) do
    FLowerOf[I].NewLimit('from', Value);
  for I := 0 to High(FUpperOf) do
    FUpperOf[I].NewLimit('to', Value);
end;

procedure TValidatedSpinbox.NewLimit(const Option: string; Value: Double);
var
  Before: string;
begin
  { Tk moves a value outside of the limits to the nearest one, where the
    user should see that it is wrong }
  Before := Get();
  Configure([Option, Value]);
  if Get() <> Before then
    SetValue(Before);
  if Before <> '' then
    FChecker.Check;
end;

{ ---- TValidatedRadioGroup }

constructor TValidatedRadioGroup.Create(AMaster: TMisc;
  Variable: TVariable; const Values: array of string);
var
  I: Integer;
begin
  inherited Create(AMaster, []);
  FVariable := Variable;
  if FVariable = nil then
    FVariable := TStringVar.Create(Self);
  SetLength(FButtons, Length(Values));
  for I := 0 to High(Values) do
  begin
    FButtons[I] := TkTtk.TRadiobutton.Create(Self, ['value', Values[I],
      'text', Values[I], 'variable', FVariable]);
    FButtons[I].Pack(['side', 'left', 'ipadx', 10, 'ipady', 2, 'expand',
      True, 'fill', 'x']);
    FButtons[I].Bind('<FocusOut>', @Left_);
  end;
end;

procedure TValidatedRadioGroup.Left_;
begin
  Check;
end;

function TValidatedRadioGroup.Check: Boolean;
begin
  FError := '';
  if FButtons <> nil then
    if not FOptional and (FVariable.Get.AsStr = '') and
      not FButtons[0].Instate(['disabled']) then
      FError := cRequired;
  Result := FError = '';
  if FOnChecked <> nil then
    FOnChecked();
end;

procedure TValidatedRadioGroup.Enable(Enabled: Boolean);
var
  Button: TkTtk.TRadiobutton;
begin
  for Button in FButtons do
    if Enabled then
      Button.State(['!disabled'])
    else
      Button.State(['disabled']);
end;

{ ---- traces that end with the widget, whether or not the variable lives }

function Follow(W: TMisc; Variable: TVariable; const Callback: TTkValue):
  string;
begin
  Result := W.RegisterFunc(Callback);
  W.Tk.Call(['trace', 'add', 'variable', Variable.TclName, 'write',
    TkTuple([Result])]);
end;

procedure Unfollow(W: TMisc; const VariableName: string; var Trace: string);
begin
  if Trace = '' then
    Exit;
  try
    W.Tk.Call(['trace', 'remove', 'variable', VariableName, 'write',
      TkTuple([Trace])]);
  except
    on ETclError do
      ;
  end;
  Trace := '';
end;

{ ---- TBoundText }

constructor TBoundText.Create(AMaster: TMisc; Variable: TVariable;
  const Pairs: array of TTkValue);
begin
  inherited Create(AMaster, Pairs);
  FVariable := Variable;
  Insert('1.0', FVariable.Get.AsStr);
  EditModified(False);
  FTrace := Follow(Self, FVariable, @FromVariable);
  Bind('<<Modified>>', @ToVariable);
end;

procedure TBoundText.CloseWindow;
begin
  if FTrace <> '' then
    Unfollow(Self, FVariable.TclName, FTrace);
  inherited CloseWindow;
end;

procedure TBoundText.FromVariable;
begin
  if FBusy then
    Exit;
  FBusy := True;
  try
    Delete('1.0', 'end');
    Insert('1.0', FVariable.Get.AsStr);
  finally
    FBusy := False;
  end;
end;

procedure TBoundText.ToVariable;
begin
  if not EditModified then
    Exit;
  if not FBusy then
  begin
    FBusy := True;
    try
      FVariable.SetValue(Get('1.0', 'end-1c'));
    finally
      FBusy := False;
    end;
  end;
  EditModified(False);
end;

{ ---- the specifications }

function SpecOf(Kind: TFieldKind): TFieldSpec;
begin
  Result := Default(TFieldSpec);
  Result.Kind := Kind;
end;

function TFieldSpec.AsOptional: TFieldSpec;
begin
  Result := Self;
  Result.Optional := True;
end;

function TextField: TFieldSpec;
begin
  Result := SpecOf(fkText);
end;

function DateField: TFieldSpec;
begin
  Result := SpecOf(fkDate);
end;

function LongTextField(Width, Height: Integer): TFieldSpec;
begin
  Result := SpecOf(fkLongText);
  Result.Width := Width;
  Result.Height := Height;
end;

function CheckField: TFieldSpec;
begin
  Result := SpecOf(fkCheck);
end;

function ChoiceField(const Values: array of string): TFieldSpec;
var
  Text: string;
begin
  Result := SpecOf(fkChoice);
  for Text in Values do
    Insert(Text, Result.Values, Length(Result.Values));
end;

function ButtonsField(const Values: array of string): TFieldSpec;
begin
  Result := ChoiceField(Values);
  Result.Kind := fkButtons;
end;

function DecimalField(const Low, High, Increment: string): TFieldSpec;
begin
  Result := SpecOf(fkNumber);
  Result.Low := Low;
  Result.High := High;
  Result.Increment := Increment;
end;

function WholeField(const Low, High: string): TFieldSpec;
begin
  Result := DecimalField(Low, High, '1');
end;

{ ---- TLabelInput }

constructor TLabelInput.Create(AMaster: TMisc; const Caption: string;
  const Spec: TFieldSpec);
var
  Cnf: TTkValue;
  Entry: TRequiredEntry;
  Date: TDateEntry;
  Box: TValidatedCombobox;
  Number: TValidatedSpinbox;
begin
  inherited Create(AMaster, []);
  FSpec := Spec;
  FCaption := Caption;
  if Spec.Kind = fkCheck then
    FVariable := TBooleanVar.Create(Self)
  else
    FVariable := TStringVar.Create(Self);
  if Spec.Kind <> fkCheck then
    TkTtk.TLabel.Create(Self, ['text', Caption]).Grid(['row', 0, 'column',
      0, 'sticky', 'we']);
  case Spec.Kind of
    fkText:
      begin
        Entry := TRequiredEntry.Create(Self, ['textvariable', FVariable]);
        Entry.Optional := Spec.Optional;
        FChecker := Entry.Checker;
        FInput := Entry;
      end;
    fkDate:
      begin
        Date := TDateEntry.Create(Self, ['textvariable', FVariable]);
        Date.Optional := Spec.Optional;
        FChecker := Date.Checker;
        FInput := Date;
      end;
    fkChoice:
      begin
        Box := TValidatedCombobox.Create(Self, ['textvariable', FVariable,
          'values', Spec.Values]);
        Box.Optional := Spec.Optional;
        FChecker := Box.Checker;
        FInput := Box;
      end;
    fkNumber:
      begin
        Cnf := TkDict(['textvariable', FVariable]);
        if Spec.Low <> '' then
          Cnf.Put('from', Spec.Low);
        if Spec.High <> '' then
          Cnf.Put('to', Spec.High);
        if Spec.Increment <> '' then
          Cnf.Put('increment', Spec.Increment);
        Number := TValidatedSpinbox.Create(Self, [Cnf]);
        Number.Optional := Spec.Optional;
        FChecker := Number.Checker;
        FInput := Number;
      end;
    fkButtons:
      begin
        FGroup := TValidatedRadioGroup.Create(Self, FVariable, Spec.Values);
        FGroup.Optional := Spec.Optional;
        FGroup.OnChecked := @Checked;
        FInput := FGroup;
      end;
    fkLongText:
      FInput := TBoundText.Create(Self, FVariable, ['width', Spec.Width,
        'height', Spec.Height, 'wrap', 'word']);
    fkCheck:
      FInput := TkTtk.TCheckbutton.Create(Self, ['text', Caption,
        'variable', FVariable]);
  end;
  if FChecker <> nil then
    FChecker.OnChecked := @Checked;
  FInput.Grid(['row', 1, 'column', 0, 'sticky', 'we']);
  GridColumnConfigure(0, ['weight', 1]);
  FFault := TkTtk.TLabel.Create(Self, ['foreground', 'red']);
  FFault.Grid(['row', 2, 'column', 0, 'sticky', 'we']);
end;

procedure TLabelInput.CloseWindow;
begin
  if FTrace <> '' then
    Unfollow(Self, FDisabledBy.TclName, FTrace);
  inherited CloseWindow;
end;

function TLabelInput.GetError: string;
begin
  Result := '';
  if FChecker <> nil then
    Result := FChecker.Error
  else if FGroup <> nil then
    Result := FGroup.Error;
end;

procedure TLabelInput.Checked;
begin
  FFault.Configure(['text', GetError]);
end;

function TLabelInput.Check: Boolean;
begin
  Result := True;
  if FChecker <> nil then
    Result := FChecker.Check
  else if FGroup <> nil then
    Result := FGroup.Check;
end;

function TLabelInput.GetText: string;
begin
  if FSpec.Kind = fkCheck then
    Result := BoolToStr(FVariable.Get.AsStr = '1', 'True', 'False')
  else
    Result := FVariable.Get.AsStr;
end;

procedure TLabelInput.SetText(const Text: string);
begin
  if FSpec.Kind = fkCheck then
    FVariable.SetValue(SameText(Text, 'True') or (Text = '1'))
  else
    FVariable.SetValue(Text);
end;

function TLabelInput.GetSpin: TValidatedSpinbox;
begin
  Result := FInput as TValidatedSpinbox;
end;

function TLabelInput.GetEnabled: Boolean;
begin
  if FGroup <> nil then
    Result := (FGroup.FButtons = nil) or
      not FGroup.FButtons[0].Instate(['disabled'])
  else
    Result := FInput.CGet('state').AsStr <> 'disabled';
end;

procedure TLabelInput.SetEnabled(Value: Boolean);
begin
  if FGroup <> nil then
    FGroup.Enable(Value)
  else if Value then
    FInput.Configure(['state', 'normal'])
  else
    FInput.Configure(['state', 'disabled']);
end;

procedure TLabelInput.DisableBy(Switch: TLabelInput);
begin
  if FTrace <> '' then
    Unfollow(Self, FDisabledBy.TclName, FTrace);
  FDisabledBy := Switch.Variable;
  FTrace := Follow(Self, FDisabledBy, @SwitchChanged);
  SwitchChanged;
end;

procedure TLabelInput.SwitchChanged;
begin
  if FDisabledBy.Get.AsStr = '1' then
  begin
    { a text cannot be emptied once it is disabled }
    SetText('');
    SetEnabled(False);
    Check;
  end
  else
    SetEnabled(True);
end;

{ ---- TEntryForm }

function TEntryForm.AddField(const Caption: string; const Spec: TFieldSpec;
  Parent: TMisc): TLabelInput;
var
  I: Integer;
begin
  for I := 0 to High(FFields) do
    if FFields[I].Caption = Caption then
      raise EArgumentException.CreateFmt('There is a field %s already',
        [Caption]);
  if Parent = nil then
    Parent := Self;
  Result := TLabelInput.Create(Parent, Caption, Spec);
  Insert(Result, FFields, Length(FFields));
end;

function TEntryForm.GetField(const Caption: string): TLabelInput;
var
  I: Integer;
begin
  for I := 0 to High(FFields) do
    if FFields[I].Caption = Caption then
      Exit(FFields[I]);
  raise EArgumentException.CreateFmt('There is no field %s', [Caption]);
end;

function TEntryForm.GetText(const Caption: string): string;
begin
  Result := GetField(Caption).Text;
end;

procedure TEntryForm.SetText(const Caption, Text: string);
begin
  GetField(Caption).Text := Text;
end;

function TEntryForm.Captions: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FFields));
  for I := 0 to High(FFields) do
    Result[I] := FFields[I].Caption;
end;

function TEntryForm.Check: Boolean;
var
  I: Integer;
begin
  Result := True;
  { all of them, so that each shows its fault }
  for I := 0 to High(FFields) do
    if not FFields[I].Check then
      Result := False;
end;

function TEntryForm.Faults: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FFields) do
    if FFields[I].Error <> '' then
      Insert(FFields[I].Caption + ': ' + FFields[I].Error, Result,
        Length(Result));
end;

procedure TEntryForm.Reset(const Keep: array of string);
var
  I: Integer;
  Caption: string;
  Kept: Boolean;
begin
  for I := 0 to High(FFields) do
  begin
    Kept := False;
    for Caption in Keep do
      Kept := Kept or (Caption = FFields[I].Caption);
    if not Kept then
      FFields[I].Text := '';
    { faults of the record before }
    if FFields[I].FChecker <> nil then
      FFields[I].FChecker.SetError('')
    else if FFields[I].FGroup <> nil then
      FFields[I].FGroup.FError := '';
    FFields[I].Checked;
  end;
end;

procedure TEntryForm.Reset;
begin
  Reset([]);
end;

end.
