unit TkFont;

{ TkFont - Free Pascal port of Python's tkinter.font: named fonts.

  Translated from CPython 3.12, Lib/tkinter/font.py.

  Adaptations:
  - The keyword arguments root, font, name and exists are parameters, and
    options are pairs: TFont.Create(Root, ['family', 'Courier', 'size', 12]).
    CreateFrom takes a font description, as 'Courier 20 bold' or
    TkTuple(['Courier', 20, 'bold']).
  - A font belongs to its root, which frees it. Freeing it before deletes
    the Tk font; so does Python when the last reference goes.
  - nametofont is NameToFont; families and names are FontFamilies and
    FontNames. __eq__ is SameFont. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Tkinter;

const
  NORMAL = 'normal';
  ROMAN = 'roman';
  BOLD = 'bold';
  ITALIC = 'italic';

type
  { tkinter.font.Font }
  TFont = class(TTkObject)
  private
    FTk: TTkApp;
    FName: string;
    FDeleteFont: Boolean;
    function GetItem(const Key: string): TTkValue;
    procedure SetItem(const Key: string; const Value: TTkValue);
    procedure Init(Root: TMisc; const Spec: TTkValueArray;
      const AName: string; Exists: Boolean);
  public
    { Root nil: the default root; AName '': font1, font2 and so on }
    constructor Create(Root: TMisc; const Pairs: array of TTkValue;
      const AName: string = ''; Exists: Boolean = False);
    { a named font like the one that Font describes }
    constructor CreateFrom(Root: TMisc; const Font: TTkValue;
      const AName: string = ''; Exists: Boolean = False);
    destructor Destroy; override;
    function TclName: string; override;
    { repr() }
    function FontRepr: string;
    function SameFont(Other: TFont): Boolean;
    function Copy: TFont;
    { the attributes that the font really has: a dict, or one of them }
    function Actual(DisplayOf: TMisc = nil): TTkValue;
    function Actual(const Option: string; DisplayOf: TMisc = nil): TTkValue;
    function CGet(const Option: string): TTkValue;
    procedure Configure(const Pairs: array of TTkValue);
    procedure Config(const Pairs: array of TTkValue);
    function Configure: TTkValue;
    { the width of a text }
    function Measure(const Text: string; DisplayOf: TMisc = nil): Integer;
    { ascent, descent, linespace and fixed: a dict, or one of them }
    function Metrics(DisplayOf: TMisc = nil): TTkValue;
    function Metrics(const Option: string; DisplayOf: TMisc = nil): Integer;
    property Name: string read FName;
    property Items[const Key: string]: TTkValue read GetItem
      write SetItem; default;
  end;

{ a font that Tk knows by its name, as TkDefaultFont }
function NameToFont(const Name: string; Root: TMisc = nil): TFont;
function FontFamilies(Root: TMisc = nil;
  DisplayOf: TMisc = nil): TStringArray;
function FontNames(Root: TMisc = nil): TStringArray;

implementation

uses
  SysUtils, Csv;

{ for the names of new fonts }
var
  Counter: Integer = 0;

function NameToFont(const Name: string; Root: TMisc): TFont;
begin
  Result := TFont.Create(Root, [], Name, True);
end;

{ the options as arguments with a minus sign }
{ _set }
function SetArgs(const Options: TTkValue): TTkValueArray;
var
  N: Integer;
begin
  Result := nil;
  SetLength(Result, 2 * Options.Count);
  for N := 0 to Options.Count - 1 do
  begin
    Result[2 * N] := '-' + Options.KeyAt(N);
    Result[2 * N + 1] := Options.ValueAt(N).AsStr;
  end;
end;

{ the way back }
{ _mkdict }
function MakeDict(const Args: TTkValue): TTkValue;
var
  N: Integer;
begin
  Result := TkDict([]);
  for N := 0 to Length(Args.Items) div 2 - 1 do
    Result.Put(System.Copy(Args.Items[2 * N].AsStr, 2, MaxInt),
      Args.Items[2 * N + 1]);
end;

{ for programs with windows on several screens }
function OfDisplay(DisplayOf: TMisc): TTkValueArray;
begin
  Result := nil;
  if DisplayOf <> nil then
    Result := TkArray(['-displayof', DisplayOf]);
end;

constructor TFont.Create(Root: TMisc; const Pairs: array of TTkValue;
  const AName: string; Exists: Boolean);
begin
  inherited Create;
  Init(Root, SetArgs(TkCnfMerge(Pairs)), AName, Exists);
end;

{ a font with all its settings written out }
constructor TFont.CreateFrom(Root: TMisc; const Font: TTkValue;
  const AName: string; Exists: Boolean);
begin
  inherited Create;
  if Root = nil then
    Root := GetDefaultRoot('use font');
  { get actual settings corresponding to the given font }
  Init(Root, Root.Tk.SplitList(Root.Tk.Call(['font', 'actual',
    Font])).Items, AName, Exists);
end;

procedure TFont.Init(Root: TMisc; const Spec: TTkValueArray;
  const AName: string; Exists: Boolean);
var
  Known: Boolean;
  S: string;
begin
  if Root = nil then
    Root := GetDefaultRoot('use font');
  FTk := Root.Tk;
  FName := AName;
  { a new name; Tk needs one for each font }
  if FName = '' then
  begin
    Inc(Counter);
    FName := 'font' + IntToStr(Counter);
  end;
  if Exists then
  begin
    { confirm font exists }
    Known := False;
    for S in FTk.SplitStrings(FTk.Call(['font', 'names'])) do
      Known := Known or (S = FName);
    if not Known then
      raise ETclError.Create('named font ' + FName +
        ' does not already exist');
    { if font config info supplied, apply it }
    if Length(Spec) > 0 then
      FTk.CallArray(TkConcat(['font', 'configure', FName], Spec));
  end
  else
  begin
    { create new font (raises TclError if the font exists) }
    FTk.CallArray(TkConcat(['font', 'create', FName], Spec));
    { a font that was made here is deleted with the object }
    FDeleteFont := True;
  end;
  { the root window frees the object at the latest }
  SetOwner(Root.Root);
end;

destructor TFont.Destroy;
begin
  if FDeleteFont then
    try
      FTk.Call(['font', 'delete', FName]);
    except
      { the window may have been closed before }
      on ETclError do
        ;
    end;
  inherited Destroy;
end;

function TFont.TclName: string;
begin
  Result := FName;
end;

function TFont.FontRepr: string;
begin
  Result := '<tkinter.font.Font object ' + PyStrRepr(FName) + '>';
end;

{ the same font if the name and the interpreter are the same }
function TFont.SameFont(Other: TFont): Boolean;
begin
  Result := (Other <> nil) and (FName = Other.FName) and (FTk = Other.FTk);
end;

function TFont.GetItem(const Key: string): TTkValue;
begin
  Result := CGet(Key);
end;

procedure TFont.SetItem(const Key: string; const Value: TTkValue);
begin
  Configure([Key, Value]);
end;

{ a new font with the settings of this one }
function TFont.Copy: TFont;
begin
  Result := TFont.Create(Owner, [Actual]);
end;

{ what the screen really shows, not what was asked for }
function TFont.Actual(DisplayOf: TMisc): TTkValue;
begin
  Result := MakeDict(FTk.SplitList(FTk.CallArray(TkConcat(['font',
    'actual', FName], OfDisplay(DisplayOf)))));
end;

function TFont.Actual(const Option: string; DisplayOf: TMisc): TTkValue;
begin
  Result := FTk.CallArray(TkConcat(TkConcat(['font', 'actual', FName],
    OfDisplay(DisplayOf)), ['-' + Option]));
end;

function TFont.CGet(const Option: string): TTkValue;
begin
  Result := FTk.Call(['font', 'config', FName, '-' + Option]);
end;

procedure TFont.Configure(const Pairs: array of TTkValue);
begin
  if Length(Pairs) > 0 then
    FTk.CallArray(TkConcat(['font', 'config', FName],
      SetArgs(TkCnfMerge(Pairs))));
end;

procedure TFont.Config(const Pairs: array of TTkValue);
begin
  Configure(Pairs);
end;

function TFont.Configure: TTkValue;
begin
  Result := MakeDict(FTk.SplitList(FTk.Call(['font', 'config', FName])));
end;

{ the width of the text in pixels }
function TFont.Measure(const Text: string; DisplayOf: TMisc): Integer;
begin
  Result := FTk.GetInt(FTk.CallArray(TkConcat(TkConcat(['font', 'measure',
    FName], OfDisplay(DisplayOf)), [Text])));
end;

{ all sizes of the font as numbers }
function TFont.Metrics(DisplayOf: TMisc): TTkValue;
var
  Res: TTkValue;
  N: Integer;
begin
  Res := MakeDict(FTk.SplitList(FTk.CallArray(TkConcat(['font', 'metrics',
    FName], OfDisplay(DisplayOf)))));
  Result := TkDict([]);
  for N := 0 to Res.Count - 1 do
    Result.Put(Res.KeyAt(N), FTk.GetInt(Res.ValueAt(N)));
end;

function TFont.Metrics(const Option: string; DisplayOf: TMisc): Integer;
begin
  Result := FTk.GetInt(FTk.CallArray(TkConcat(TkConcat(['font', 'metrics',
    FName], OfDisplay(DisplayOf)), ['-' + Option])));
end;

function FontFamilies(Root, DisplayOf: TMisc): TStringArray;
begin
  if Root = nil then
    Root := GetDefaultRoot('use font.families()');
  Result := Root.Tk.SplitStrings(Root.Tk.CallArray(TkConcat(['font',
    'families'], OfDisplay(DisplayOf))));
end;

function FontNames(Root: TMisc): TStringArray;
begin
  if Root = nil then
    Root := GetDefaultRoot('use font.names()');
  Result := Root.Tk.SplitStrings(Root.Tk.Call(['font', 'names']));
end;

end.
