{ Part of Curses: the functions of _cursesmodule.c, _curses_panel.c and the
  modules of the package curses. }

{ ---- the library ---- }

type
  { one type for each number of arguments; all pass as machine words }
  TC0 = function: PtrInt; cdecl;
  TC1 = function(A: PtrInt): PtrInt; cdecl;
  TC2 = function(A, B: PtrInt): PtrInt; cdecl;
  TC3 = function(A, B, C: PtrInt): PtrInt; cdecl;
  TC4 = function(A, B, C, D: PtrInt): PtrInt; cdecl;
  TC5 = function(A, B, C, D, E: PtrInt): PtrInt; cdecl;
  TC6 = function(A, B, C, D, E, F: PtrInt): PtrInt; cdecl;
  TC7 = function(A, B, C, D, E, F, G: PtrInt): PtrInt; cdecl;
  TC9 = function(A, B, C, D, E, F, G, H, I: PtrInt): PtrInt; cdecl;
  TC10 = function(A, B, C, D, E, F, G, H, I, J: PtrInt): PtrInt; cdecl;

  TCCharArray = array of LongWord;

  { MEVENT }
  TCMouseEvent = record
    Id: SmallInt;
    X, Y, Z: LongInt;
    BState: LongWord;
  end;

const
  {$IFDEF DARWIN}
  LIBRARIES: array[0..1] of string = ('libncursesw.6.dylib',
    'libncurses.dylib');
  PANEL_LIBRARIES: array[0..1] of string = ('libpanelw.6.dylib',
    'libpanel.dylib');
  {$ELSE}
  LIBRARIES: array[0..1] of string = ('libncursesw.so.6',
    'libncursesw.so');
  PANEL_LIBRARIES: array[0..1] of string = ('libpanelw.so.6',
    'libpanelw.so');
  {$ENDIF}
  CATCHALL_NULL = 'curses function returned NULL';
  KEY_CODE_YES = $100;

var
  Tried: Boolean = False;
  Lib: TLibHandle = NilHandle;
  PanelLib: TLibHandle = NilHandle;
  Initialised: Boolean = False;
  InitialisedSetupTerm: Boolean = False;
  InitialisedColors: Boolean = False;
  ScreenEncoding: string = '';
  { all the panels, to find the object of a PANEL * }
  Panels: array of TCursesPanel;

function ECursesError.PyName: string;
begin
  Result := '_curses.error';
end;

function ECursesPanelError.PyName: string;
begin
  Result := '_curses_panel.error';
end;

function CursesAvailable: Boolean;
var
  I: Integer;
begin
  { only one attempt, whether it works or not }
  if not Tried then
  begin
    Tried := True;
    {$IFDEF UNIX}
    for I := 0 to High(LIBRARIES) do
      { the first library that can be loaded }
      if Lib = NilHandle then
        Lib := LoadLibrary(LIBRARIES[I]);
    for I := 0 to High(PANEL_LIBRARIES) do
      { the panels need the library itself }
      if (Lib <> NilHandle) and (PanelLib = NilHandle) then
        PanelLib := LoadLibrary(PANEL_LIBRARIES[I]);
    if Lib <> NilHandle then
      { Python does this at its start }
      try
        if SetLocale(LC_CTYPE) = 'C' then
          SetLocale(LC_CTYPE, '');
      except
        { an unknown locale is no reason to fail }
        on ELocaleError do ;
      end;
    {$ENDIF}
  end;
  Result := Lib <> NilHandle;
end;

{ a function or variable of the library }
function Sym(const Name: string): Pointer;
begin
  if not CursesAvailable then
    raise ECursesError.Create('there is no curses library');
  Result := GetProcAddress(Lib, Name);
  { a function may be in the panel library }
  if (Result = nil) and (PanelLib <> NilHandle) then
    Result := GetProcAddress(PanelLib, Name);
  if Result = nil then
    raise ECursesError.Create('the curses library has no ' + Name);
end;

function CallC(const Name: string; const A: array of PtrInt): PtrInt;
var
  P: Pointer;
begin
  P := Sym(Name);
  { a call needs the right number of arguments }
  case Length(A) of
    0: Result := TC0(P)();
    1: Result := TC1(P)(A[0]);
    2: Result := TC2(P)(A[0], A[1]);
    3: Result := TC3(P)(A[0], A[1], A[2]);
    4: Result := TC4(P)(A[0], A[1], A[2], A[3]);
    5: Result := TC5(P)(A[0], A[1], A[2], A[3], A[4]);
    6: Result := TC6(P)(A[0], A[1], A[2], A[3], A[4], A[5]);
    7: Result := TC7(P)(A[0], A[1], A[2], A[3], A[4], A[5], A[6]);
    9: Result := TC9(P)(A[0], A[1], A[2], A[3], A[4], A[5], A[6], A[7],
      A[8]);
  else
    Result := TC10(P)(A[0], A[1], A[2], A[3], A[4], A[5], A[6], A[7], A[8],
      A[9]);
  end;
end;

{ a pointer as an argument }
function Ref(P: Pointer): PtrInt;
begin
  Result := PtrInt(PtrUInt(P));
end;

function CallP(const Name: string; const A: array of PtrInt): Pointer;
begin
  Result := Pointer(PtrUInt(CallC(Name, A)));
end;

{ the result as an int, and as a bool, which leaves the other bits open }
function CallInt(const Name: string; const A: array of PtrInt): LongInt;
begin
  Result := LongInt(CallC(Name, A) and $FFFFFFFF);
end;

function CallBool(const Name: string; const A: array of PtrInt): Boolean;
begin
  Result := (CallC(Name, A) and $FF) <> 0;
end;

function IntVar(const Name: string): LongInt;
begin
  Result := PLongInt(Sym(Name))^;
end;

function PtrVar(const Name: string): Pointer;
begin
  Result := PPointer(Sym(Name))^;
end;

procedure CheckErr(Code: LongInt; const Name: string);
begin
  { ERR is -1 }
  if Code = ERR then
    raise ECursesError.Create(Name + '() returned ERR');
end;

procedure NeedInit;
begin
  if not Initialised then
    raise ECursesError.Create('must call initscr() first');
end;

procedure NeedColor;
begin
  if not InitialisedColors then
    raise ECursesError.Create('must call start_color() first');
end;

procedure NeedSetupTerm;
begin
  if not InitialisedSetupTerm then
    raise ECursesError.Create('must call (at least) setupterm() first');
end;

{ a function without arguments that returns OK or ERR }
procedure Simple(const Name: string);
begin
  NeedInit;
  CheckErr(CallInt(Name, []), Name);
end;

procedure OnOrOff(const Name: string; Flag: Boolean);
begin
  if Flag then
    Simple(Name)
  else
    { for example echo and noecho }
    Simple('no' + Name);
end;

{ ---- arguments ---- }

operator := (Number: Int64): TCursesArg;
begin
  Result.Kind := caInt;
  Result.Number := Number;
  Result.Text := '';
end;

operator := (const Text: string): TCursesArg;
begin
  Result.Kind := caStr;
  Result.Number := 0;
  Result.Text := Text;
end;

function CursesBytes(const Text: string): TCursesArg;
begin
  Result.Kind := caBytes;
  Result.Number := 0;
  Result.Text := Text;
end;

{ the characters of a str, with a 0 at the end. A byte that is not part of a
  character is \udcXX in Python, which does not go to the screen. }
function WideChars(const S: string): TCCharArray;
var
  I, N, More: Integer;
  C: LongWord;
begin
  Result := nil;
  { there are never more characters than bytes }
  SetLength(Result, Length(S) + 1);
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    C := Ord(S[I]);
    More := 0;
    { the first byte tells how many bytes follow }
    case C of
      $C2..$DF: More := 1;
      $E0..$EF: More := 2;
      $F0..$F4: More := 3;
      { a stray byte becomes a surrogate }
      $80..$C1, $F5..$FF: C := $DC00 + C;
    end;
    { the bits of the first byte that belong to the character }
    if More > 0 then
      C := C and ($3F shr More);
    Inc(I);
    while (More > 0) and (I <= Length(S)) and
      ((Ord(S[I]) and $C0) = $80) do
    begin
      C := (C shl 6) or (Ord(S[I]) and $3F);
      Inc(I);
      Dec(More);
    end;
    Result[N] := C;
    Inc(N);
  end;
  { the zero that C expects }
  Result[N] := 0;
  SetLength(Result, N + 1);
end;

function Utf8Of(C: LongWord): string;
begin
  if C < $80 then
    Result := Chr(C)
  else if C < $800 then
    Result := Chr($C0 or (C shr 6)) + Chr($80 or (C and $3F))
  else if C < $10000 then
    Result := Chr($E0 or (C shr 12)) + Chr($80 or ((C shr 6) and $3F)) +
      Chr($80 or (C and $3F))
  else
    Result := Chr($F0 or (C shr 18)) + Chr($80 or ((C shr 12) and $3F)) +
      Chr($80 or ((C shr 6) and $3F)) + Chr($80 or (C and $3F));
end;

procedure RaiseLength(const What: string; Count: Integer);
begin
  raise EPyTypeError.Create('expect ' + What +
    ', got a str of length ' + IntToStr(Count));
end;

const
  ONE_CHAR = 'bytes or str of length 1, or int';

function NumberToChType(Value: Int64): LongWord;
begin
  { a chtype has 32 bits without a sign }
  if (Value < 0) or (Value > High(LongWord)) then
    raise EPyOverflowError.Create('byte doesn''t fit in chtype');
  Result := Value;
end;

{ PyCurses_ConvertToChtype }
function ToChType(const Arg: TCursesArg; const Encoding: string): LongWord;
var
  Wide: TCCharArray;
  Bytes: TByteArray;
begin
  case Arg.Kind of
    caInt:
      Result := NumberToChType(Arg.Number);
    caBytes:
      begin
        { a string of bytes must hold exactly one }
        if Length(Arg.Text) <> 1 then
          raise EPyTypeError.Create('expect ' + ONE_CHAR + ', got bytes');
        Result := Ord(Arg.Text[1]);
      end;
  else
    Wide := WideChars(Arg.Text);
    { the list has one more place for the zero at the end }
    if Length(Wide) <> 2 then
      RaiseLength(ONE_CHAR, Length(Wide) - 1);
    Result := Wide[0];
    { the character has to fit one byte in the encoding of the window }
    if Result > 128 then
    begin
      Bytes := CodecEncodeText(Arg.Text, Encoding);
      { a character of several bytes gives the error for numbers }
      if Length(Bytes) <> 1 then
        NumberToChType(-1);
      Result := Bytes[0];
    end;
  end;
end;

{ PyCurses_ConvertToString }
procedure CheckText(const Arg: TCursesArg);
begin
  if Arg.Kind = caInt then
    raise EPyTypeError.Create('expect bytes or str, got int');
  { C would stop at a zero character }
  if Pos(#0, Arg.Text) = 0 then
    Exit;
  if Arg.Kind = caStr then
    { the messages differ for str and bytes }
    raise EPyValueError.Create('embedded null character');
  raise EPyValueError.Create('embedded null byte');
end;

procedure CheckColor(ColorNumber: Integer);
var
  Count: Integer;
begin
  Count := 0;
  { without a library there are no colours at all }
  if CursesAvailable then
    Count := IntVar('COLORS');
  if ColorNumber >= Count then
    raise EPyValueError.Create('Color number is greater than COLORS-1 (' +
      IntToStr(Count - 1) + ').');
end;

procedure CheckColorNumber(ColorNumber: Integer);
begin
  CheckColor(ColorNumber);
  if ColorNumber < 0 then
    raise EPyValueError.Create('Color number is less than 0.');
end;

procedure CheckPair(PairNo: Integer);
begin
  if PairNo < 0 then
    raise EPyValueError.Create('Color pair is less than 0.');
end;

procedure CheckComponent(Value: Integer);
begin
  { components go from 0 to 1000 }
  if Value > 1000 then
    raise EPyValueError.Create('Color component is greater than 1000');
  if Value < 0 then
    raise EPyValueError.Create('Color component is less than 0');
end;

procedure RaisePair(PairNo: Integer; const Name: string);
var
  Count: Integer;
begin
  Count := IntVar('COLOR_PAIRS');
  { tell a wrong number from any other error }
  if PairNo >= Count then
    raise EPyValueError.Create('Color pair is greater than COLOR_PAIRS-1 (' +
      IntToStr(Count - 1) + ').');
  raise ECursesError.Create(Name + '() returned ERR');
end;

function PairOf(Attr: Int64): Integer;
begin
  { the pair lies in the bits 8 to 15 }
  Result := (Attr and A_COLOR) shr 8;
end;

{ ---- windows ---- }

function MakeWindow(Win: Pointer; const Encoding: string = ''):
  TCursesWindow;
begin
  { for example when the window would not fit on the screen }
  if Win = nil then
    raise ECursesError.Create(CATCHALL_NULL);
  Result := TCursesWindow.Create(Win, Encoding);
end;

constructor TCursesWindow.Create(AWin: Pointer;
  const AEncoding: string);
begin
  inherited Create;
  FWin := AWin;
  FEncoding := AEncoding;
  { the encoding of the locale }
  if FEncoding = '' then
    FEncoding := GetEncoding;
  if FEncoding = '' then
    FEncoding := 'utf-8';
end;

destructor TCursesWindow.Destroy;
begin
  { the main window belongs to the library }
  if (FWin <> nil) and (FWin <> PtrVar('stdscr')) then
    CallInt('delwin', [Ref(FWin)]);
  inherited Destroy;
end;

procedure TCursesWindow.SetEncoding(const Value: string);
begin
  { it has to be ASCII }
  CodecEncodeText(Value, 'ascii');
  FEncoding := Value;
end;

procedure TCursesWindow.Check0(const Name: string);
begin
  CheckErr(CallInt(Name, [Ref(FWin)]), Name);
end;

procedure TCursesWindow.Check1(const Name: string; Value: Integer);
begin
  CheckErr(CallInt(Name, [Ref(FWin), Value]), Name);
end;

function TCursesWindow.IsPad: Boolean;
begin
  Result := CallBool('is_pad', [Ref(FWin)]);
end;

procedure TCursesWindow.GetPair(const Name: string; out Y, X: Integer);
begin
  { for example getbegy and getbegx }
  Y := CallInt('get' + Name + 'y', [Ref(FWin)]);
  X := CallInt('get' + Name + 'x', [Ref(FWin)]);
end;

procedure TCursesWindow.AddOne(const Ch: TCursesArg; Y, X: PInteger;
  Attr: Int64);
var
  Wide: TCCharArray;
  { a cchar_t and more }
  Cell: array[0..15] of LongWord;
  Value: LongWord;
  Code: LongInt;
begin
  { str goes the way of wide characters }
  if Ch.Kind = caStr then
  begin
    Wide := WideChars(Ch.Text);
    if Length(Wide) <> 2 then
      RaiseLength(ONE_CHAR, Length(Wide) - 1);
    FillChar(Cell, SizeOf(Cell), 0);
    { the attributes and the colours are separate here }
    CallInt('setcchar', [Ref(@Cell), Ref(@Wide[0]),
      PtrInt(LongWord(Attr and $FFFFFFFF)), PairOf(Attr), 0]);
    if Y <> nil then
      Code := CallInt('mvwadd_wch', [Ref(FWin), Y^, X^, Ref(@Cell)])
    else
      Code := CallInt('wadd_wch', [Ref(FWin), Ref(@Cell)]);
    CheckErr(Code, 'add_wch');
    Exit;
  end;
  { int and bytes: character and attributes in one number }
  Value := ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF);
  if Y <> nil then
    Code := CallInt('mvwaddch', [Ref(FWin), Y^, X^, PtrInt(Value)])
  else
    Code := CallInt('waddch', [Ref(FWin), PtrInt(Value)]);
  CheckErr(Code, 'addch');
end;

procedure TCursesWindow.AddCh(const Ch: TCursesArg);
begin
  AddOne(Ch, nil, nil, A_NORMAL);
end;

procedure TCursesWindow.AddCh(const Ch: TCursesArg; Attr: Int64);
begin
  AddOne(Ch, nil, nil, Attr);
end;

procedure TCursesWindow.AddCh(Y, X: Integer; const Ch: TCursesArg);
begin
  AddOne(Ch, @Y, @X, A_NORMAL);
end;

procedure TCursesWindow.AddCh(Y, X: Integer; const Ch: TCursesArg;
  Attr: Int64);
begin
  AddOne(Ch, @Y, @X, Attr);
end;

const
  { no limit for AddText }
  WHOLE = Low(Integer);

{ addstr, addnstr, insstr and insnstr }
procedure TCursesWindow.AddText(const Text: TCursesArg; N: Integer;
  Y, X: PInteger; Attr: PInt64; Insert: Boolean);
var
  Old, Code: LongInt;
  Wide: TCCharArray;
  Name, Shown: string;
  P: PtrInt;
begin
  CheckText(Text);
  { the names of the library, and those in messages }
  if Text.Kind = caStr then
  begin
    Wide := WideChars(Text.Text);
    P := Ref(@Wide[0]);
    if not Insert and (N = WHOLE) then
      Name := 'addwstr'
    else if not Insert then
      Name := 'addnwstr'
    else if N = WHOLE then
      Name := 'ins_wstr'
    else
      Name := 'ins_nwstr';
    Shown := Name;
    if Name = 'ins_wstr' then
      Shown := 'inswstr'
    else if Name = 'ins_nwstr' then
      Shown := 'insn_wstr';
  end
  else
  begin
    P := Ref(PChar(Text.Text));
    Name := 'add';
    if Insert then
      Name := 'ins';
    if N <> WHOLE then
      Name := Name + 'n';
    Name := Name + 'str';
    Shown := Name;
  end;
  Old := A_NORMAL;
  if Attr <> nil then
  begin
    { remember the attributes and set those for this text }
    Old := CallInt('getattrs', [Ref(FWin)]);
    CallInt('wattrset', [Ref(FWin), PtrInt(Attr^)]);
  end;
  if (Y <> nil) and (N <> WHOLE) then
    Code := CallInt('mvw' + Name, [Ref(FWin), Y^, X^, P, N])
  else if Y <> nil then
    Code := CallInt('mvw' + Name, [Ref(FWin), Y^, X^, P])
  else if N <> WHOLE then
    Code := CallInt('w' + Name, [Ref(FWin), P, N])
  else
    Code := CallInt('w' + Name, [Ref(FWin), P]);
  { and go back to the old ones, also after an error }
  if Attr <> nil then
    CallInt('wattrset', [Ref(FWin), Old]);
  CheckErr(Code, Shown);
end;

procedure TCursesWindow.AddNStr(const Str: TCursesArg; N: Integer);
begin
  { -1 means the whole text; WHOLE must stay out of reach }
  AddText(Str, Max(N, -1), nil, nil, nil, False);
end;

procedure TCursesWindow.AddNStr(const Str: TCursesArg; N: Integer;
  Attr: Int64);
begin
  AddText(Str, Max(N, -1), nil, nil, @Attr, False);
end;

procedure TCursesWindow.AddNStr(Y, X: Integer; const Str: TCursesArg;
  N: Integer);
begin
  AddText(Str, Max(N, -1), @Y, @X, nil, False);
end;

procedure TCursesWindow.AddNStr(Y, X: Integer; const Str: TCursesArg;
  N: Integer; Attr: Int64);
begin
  AddText(Str, Max(N, -1), @Y, @X, @Attr, False);
end;

procedure TCursesWindow.AddStr(const Str: TCursesArg);
begin
  AddText(Str, WHOLE, nil, nil, nil, False);
end;

procedure TCursesWindow.AddStr(const Str: TCursesArg; Attr: Int64);
begin
  AddText(Str, WHOLE, nil, nil, @Attr, False);
end;

procedure TCursesWindow.AddStr(Y, X: Integer; const Str: TCursesArg);
begin
  AddText(Str, WHOLE, @Y, @X, nil, False);
end;

procedure TCursesWindow.AddStr(Y, X: Integer; const Str: TCursesArg;
  Attr: Int64);
begin
  AddText(Str, WHOLE, @Y, @X, @Attr, False);
end;

procedure TCursesWindow.AttrOff(Attr: Int64);
begin
  CheckErr(CallInt('wattroff', [Ref(FWin), PtrInt(Attr)]), 'attroff');
end;

procedure TCursesWindow.AttrOn(Attr: Int64);
begin
  CheckErr(CallInt('wattron', [Ref(FWin), PtrInt(Attr)]), 'attron');
end;

procedure TCursesWindow.AttrSet(Attr: Int64);
begin
  CheckErr(CallInt('wattrset', [Ref(FWin), PtrInt(Attr)]), 'attrset');
end;

procedure TCursesWindow.Bkgd(const Ch: TCursesArg; Attr: Int64);
begin
  CheckErr(CallInt('wbkgd', [Ref(FWin),
    PtrInt(ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF))]),
    'bkgd');
end;

procedure TCursesWindow.BkgdSet(const Ch: TCursesArg; Attr: Int64);
begin
  { this function returns nothing }
  CallC('wbkgdset', [Ref(FWin),
    PtrInt(ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF))]);
end;

procedure TCursesWindow.Border;
begin
  { 0 stands for the usual character of the library }
  Border(0, 0, 0, 0, 0, 0, 0, 0);
end;

procedure TCursesWindow.Border(const Ls, Rs, Ts, Bs, Tl, Tr, Bl, Br:
  TCursesArg);
var
  C: array[0..7] of LongWord;
begin
  C[0] := ToChType(Ls, FEncoding);
  C[1] := ToChType(Rs, FEncoding);
  C[2] := ToChType(Ts, FEncoding);
  C[3] := ToChType(Bs, FEncoding);
  C[4] := ToChType(Tl, FEncoding);
  C[5] := ToChType(Tr, FEncoding);
  C[6] := ToChType(Bl, FEncoding);
  C[7] := ToChType(Br, FEncoding);
  CallInt('wborder', [Ref(FWin), PtrInt(C[0]), PtrInt(C[1]),
    PtrInt(C[2]), PtrInt(C[3]), PtrInt(C[4]), PtrInt(C[5]), PtrInt(C[6]),
    PtrInt(C[7])]);
end;

procedure TCursesWindow.Box;
begin
  Border(0, 0, 0, 0, 0, 0, 0, 0);
end;

procedure TCursesWindow.Box(const VerCh, HorCh: TCursesArg);
begin
  { the corners stay as usual }
  Border(VerCh, VerCh, HorCh, HorCh, 0, 0, 0, 0);
end;

procedure TCursesWindow.DoChgAt(N: Integer; Attr: Int64; Y, X: PInteger);
var
  Row, Col: Integer;
  Code: LongInt;
  Attrs: PtrInt;
begin
  { only the attributes, without a character }
  Attrs := PtrInt(LongWord(Attr and $FFFFFFFF) and LongWord(A_ATTRIBUTES));
  { -1 for N reaches to the end of the line }
  if Y <> nil then
  begin
    Row := Y^;
    Code := CallInt('mvwchgat', [Ref(FWin), Row, X^, N, Attrs,
      PairOf(Attr), 0]);
  end
  else
  begin
    GetYx(Row, Col);
    Code := CallInt('wchgat', [Ref(FWin), N, Attrs, PairOf(Attr), 0]);
  end;
  { mark the line, or the change would not be shown }
  CallInt('touchline', [Ref(FWin), Row, 1]);
  CheckErr(Code, 'chgat');
end;

procedure TCursesWindow.ChgAt(Attr: Int64);
begin
  DoChgAt(-1, Attr, nil, nil);
end;

procedure TCursesWindow.ChgAt(N: Integer; Attr: Int64);
begin
  DoChgAt(N, Attr, nil, nil);
end;

procedure TCursesWindow.ChgAt(Y, X: Integer; Attr: Int64);
begin
  DoChgAt(-1, Attr, @Y, @X);
end;

procedure TCursesWindow.ChgAt(Y, X, N: Integer; Attr: Int64);
begin
  DoChgAt(N, Attr, @Y, @X);
end;

procedure TCursesWindow.Clear;
begin
  CallInt('wclear', [Ref(FWin)]);
end;

procedure TCursesWindow.ClearOk(Yes: Boolean);
begin
  Check1('clearok', Ord(Yes));
end;

procedure TCursesWindow.ClrToBot;
begin
  CallInt('wclrtobot', [Ref(FWin)]);
end;

procedure TCursesWindow.ClrToEol;
begin
  CallInt('wclrtoeol', [Ref(FWin)]);
end;

procedure TCursesWindow.CurSyncUp;
begin
  CallC('wcursyncup', [Ref(FWin)]);
end;

procedure TCursesWindow.DelCh;
begin
  Check0('wdelch');
end;

procedure TCursesWindow.DelCh(Y, X: Integer);
begin
  CheckErr(CallInt('mvwdelch', [Ref(FWin), Y, X]), 'mvwdelch');
end;

procedure TCursesWindow.DeleteLn;
begin
  Check0('wdeleteln');
end;

function TCursesWindow.DerWin(BeginY, BeginX: Integer): TCursesWindow;
begin
  Result := DerWin(0, 0, BeginY, BeginX);
end;

function TCursesWindow.DerWin(NLines, NCols, BeginY, BeginX: Integer):
  TCursesWindow;
begin
  Result := MakeWindow(CallP('derwin', [Ref(FWin), NLines, NCols,
    BeginY, BeginX]));
end;

procedure TCursesWindow.EchoChar(const Ch: TCursesArg; Attr: Int64);
var
  Value: LongWord;
begin
  Value := ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF);
  { pads have a function of their own }
  if IsPad then
    CheckErr(CallInt('pechochar', [Ref(FWin), PtrInt(Value)]),
      'echochar')
  else
    CheckErr(CallInt('wechochar', [Ref(FWin), PtrInt(Value)]),
      'echochar');
end;

function TCursesWindow.Enclose(Y, X: Integer): Boolean;
begin
  Result := CallBool('wenclose', [Ref(FWin), Y, X]);
end;

procedure TCursesWindow.Erase;
begin
  Check0('werase');
end;

procedure TCursesWindow.GetBegYx(out Y, X: Integer);
begin
  GetPair('beg', Y, X);
end;

function TCursesWindow.GetBkgd: LongWord;
begin
  Result := LongWord(CallInt('getbkgd', [Ref(FWin)]));
end;

function TCursesWindow.GetCh: Integer;
begin
  Result := CallInt('wgetch', [Ref(FWin)]);
end;

function TCursesWindow.GetCh(Y, X: Integer): Integer;
begin
  Result := CallInt('mvwgetch', [Ref(FWin), Y, X]);
end;

function TCursesWindow.KeyText(Key: Integer): string;
begin
  { no key in time, with nodelay or a timeout }
  if Key = ERR then
    raise ECursesError.Create('no input');
  { a character, or the name of a special key }
  if Key <= 255 then
    Result := Utf8Of(Key)
  else
    Result := PChar(CallP('keyname', [Key]));
end;

function TCursesWindow.GetKey: string;
begin
  Result := KeyText(GetCh);
end;

function TCursesWindow.GetKey(Y, X: Integer): string;
begin
  Result := KeyText(GetCh(Y, X));
end;

procedure TCursesWindow.GetMaxYx(out Y, X: Integer);
begin
  GetPair('max', Y, X);
end;

procedure TCursesWindow.GetParYx(out Y, X: Integer);
begin
  GetPair('par', Y, X);
end;

{ getstr and instr. N is WHOLE without a limit. }
function TCursesWindow.ReadStr(const Name: string; N: Integer;
  Y, X: PInteger): string;
var
  Buf: array[0..1023] of Char;
  Code: LongInt;
begin
  { 1023 characters and a zero at the end }
  if N = WHOLE then
    N := 1023
  else if N < 0 then
    raise EPyValueError.Create('''n'' must be nonnegative');
  if N > 1023 then
    N := 1023;
  FillChar(Buf, SizeOf(Buf), 0);
  if Y <> nil then
    Code := CallInt('mvw' + Name, [Ref(FWin), Y^, X^, Ref(@Buf), N])
  else
    Code := CallInt('w' + Name, [Ref(FWin), Ref(@Buf), N]);
  { as in Python, an error reads as nothing }
  if Code = ERR then
    Exit('');
  Result := PChar(@Buf);
end;

function TCursesWindow.GetStr: string;
begin
  Result := ReadStr('getnstr', WHOLE, nil, nil);
end;

function TCursesWindow.GetStr(N: Integer): string;
begin
  Result := ReadStr('getnstr', Max(N, -1), nil, nil);
end;

function TCursesWindow.GetStr(Y, X: Integer): string;
begin
  Result := ReadStr('getnstr', WHOLE, @Y, @X);
end;

function TCursesWindow.GetStr(Y, X, N: Integer): string;
begin
  Result := ReadStr('getnstr', Max(N, -1), @Y, @X);
end;

function TCursesWindow.WideKey(Status: Integer; Key: LongWord): TCursesArg;
begin
  if Status = ERR then
    raise ECursesError.Create('no input');
  { a number for a special key, a text for a character }
  if Status = KEY_CODE_YES then
    Result := Int64(Key)
  else
    Result := Utf8Of(Key);
end;

function TCursesWindow.GetWch: TCursesArg;
var
  Key: LongWord;
  Code: LongInt;
begin
  Key := 0;
  Code := CallInt('wget_wch', [Ref(FWin), Ref(@Key)]);
  Result := WideKey(Code, Key);
end;

function TCursesWindow.GetWch(Y, X: Integer): TCursesArg;
var
  Key: LongWord;
  Code: LongInt;
begin
  Key := 0;
  Code := CallInt('mvwget_wch', [Ref(FWin), Y, X, Ref(@Key)]);
  Result := WideKey(Code, Key);
end;

procedure TCursesWindow.GetYx(out Y, X: Integer);
begin
  GetPair('cur', Y, X);
end;

{ hline and vline }
procedure TCursesWindow.Line(const Name: string; const Ch: TCursesArg;
  N: Integer; Y, X: PInteger; Attr: Int64);
var
  Value: LongWord;
begin
  Value := ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF);
  if Y <> nil then
    { this is the method of the window, not the one of System }
    Move(Y^, X^);
  CheckErr(CallInt('w' + Name, [Ref(FWin), PtrInt(Value), N]), Name);
end;

{ the library draws to the edge of the window at most }
procedure TCursesWindow.HLine(const Ch: TCursesArg; N: Integer);
begin
  Line('hline', Ch, N, nil, nil, A_NORMAL);
end;

procedure TCursesWindow.HLine(const Ch: TCursesArg; N: Integer;
  Attr: Int64);
begin
  Line('hline', Ch, N, nil, nil, Attr);
end;

procedure TCursesWindow.HLine(Y, X: Integer; const Ch: TCursesArg;
  N: Integer);
begin
  Line('hline', Ch, N, @Y, @X, A_NORMAL);
end;

procedure TCursesWindow.HLine(Y, X: Integer; const Ch: TCursesArg;
  N: Integer; Attr: Int64);
begin
  Line('hline', Ch, N, @Y, @X, Attr);
end;

procedure TCursesWindow.IdcOk(Yes: Boolean);
begin
  CallC('idcok', [Ref(FWin), Ord(Yes)]);
end;

procedure TCursesWindow.IdlOk(Yes: Boolean);
begin
  Check1('idlok', Ord(Yes));
end;

procedure TCursesWindow.ImmedOk(Yes: Boolean);
begin
  CallC('immedok', [Ref(FWin), Ord(Yes)]);
end;

function TCursesWindow.InCh: LongWord;
begin
  Result := LongWord(CallInt('winch', [Ref(FWin)]));
end;

function TCursesWindow.InCh(Y, X: Integer): LongWord;
begin
  Result := LongWord(CallInt('mvwinch', [Ref(FWin), Y, X]));
end;

procedure TCursesWindow.InsCh(const Ch: TCursesArg);
begin
  InsCh(Ch, A_NORMAL);
end;

procedure TCursesWindow.InsCh(const Ch: TCursesArg; Attr: Int64);
begin
  CheckErr(CallInt('winsch', [Ref(FWin),
    PtrInt(ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF))]),
    'insch');
end;

procedure TCursesWindow.InsCh(Y, X: Integer; const Ch: TCursesArg);
begin
  InsCh(Y, X, Ch, A_NORMAL);
end;

procedure TCursesWindow.InsCh(Y, X: Integer; const Ch: TCursesArg;
  Attr: Int64);
begin
  CheckErr(CallInt('mvwinsch', [Ref(FWin), Y, X,
    PtrInt(ToChType(Ch, FEncoding) or LongWord(Attr and $FFFFFFFF))]),
    'insch');
end;

procedure TCursesWindow.InsDelLn(NLines: Integer);
begin
  Check1('winsdelln', NLines);
end;

procedure TCursesWindow.InsertLn;
begin
  Check0('winsertln');
end;

procedure TCursesWindow.InsNStr(const Str: TCursesArg; N: Integer);
begin
  AddText(Str, Max(N, -1), nil, nil, nil, True);
end;

procedure TCursesWindow.InsNStr(const Str: TCursesArg; N: Integer;
  Attr: Int64);
begin
  AddText(Str, Max(N, -1), nil, nil, @Attr, True);
end;

procedure TCursesWindow.InsNStr(Y, X: Integer; const Str: TCursesArg;
  N: Integer);
begin
  AddText(Str, Max(N, -1), @Y, @X, nil, True);
end;

procedure TCursesWindow.InsNStr(Y, X: Integer; const Str: TCursesArg;
  N: Integer; Attr: Int64);
begin
  AddText(Str, Max(N, -1), @Y, @X, @Attr, True);
end;

procedure TCursesWindow.InsStr(const Str: TCursesArg);
begin
  AddText(Str, WHOLE, nil, nil, nil, True);
end;

procedure TCursesWindow.InsStr(const Str: TCursesArg; Attr: Int64);
begin
  AddText(Str, WHOLE, nil, nil, @Attr, True);
end;

procedure TCursesWindow.InsStr(Y, X: Integer; const Str: TCursesArg);
begin
  AddText(Str, WHOLE, @Y, @X, nil, True);
end;

procedure TCursesWindow.InsStr(Y, X: Integer; const Str: TCursesArg;
  Attr: Int64);
begin
  AddText(Str, WHOLE, @Y, @X, @Attr, True);
end;

function TCursesWindow.InStr: string;
begin
  Result := ReadStr('innstr', WHOLE, nil, nil);
end;

function TCursesWindow.InStr(N: Integer): string;
begin
  Result := ReadStr('innstr', Max(N, -1), nil, nil);
end;

function TCursesWindow.InStr(Y, X: Integer): string;
begin
  Result := ReadStr('innstr', WHOLE, @Y, @X);
end;

function TCursesWindow.InStr(Y, X, N: Integer): string;
begin
  Result := ReadStr('innstr', Max(N, -1), @Y, @X);
end;

function TCursesWindow.IsLineTouched(LineNo: Integer): Boolean;
var
  Row, Col: Integer;
begin
  { the macro of the ncurses header, which Python uses }
  GetMaxYx(Row, Col);
  { one line too many is allowed, as in Python }
  if (LineNo < 0) or (LineNo > Row) then
    raise EPyTypeError.Create(
      'is_linetouched: line number outside of boundaries');
  Result := CallBool('is_linetouched', [Ref(FWin), LineNo]);
end;

function TCursesWindow.IsWinTouched: Boolean;
begin
  Result := CallBool('is_wintouched', [Ref(FWin)]);
end;

procedure TCursesWindow.Keypad(Yes: Boolean);
begin
  Check1('keypad', Ord(Yes));
end;

procedure TCursesWindow.LeaveOk(Yes: Boolean);
begin
  Check1('leaveok', Ord(Yes));
end;

procedure TCursesWindow.Move(NewY, NewX: Integer);
begin
  CheckErr(CallInt('wmove', [Ref(FWin), NewY, NewX]), 'wmove');
end;

procedure TCursesWindow.MvDerWin(Y, X: Integer);
begin
  CheckErr(CallInt('mvderwin', [Ref(FWin), Y, X]), 'mvderwin');
end;

procedure TCursesWindow.MvWin(NewY, NewX: Integer);
begin
  CheckErr(CallInt('mvwin', [Ref(FWin), NewY, NewX]), 'mvwin');
end;

procedure TCursesWindow.NoDelay(Yes: Boolean);
begin
  Check1('nodelay', Ord(Yes));
end;

procedure TCursesWindow.NoTimeout(Yes: Boolean);
begin
  Check1('notimeout', Ord(Yes));
end;

procedure TCursesWindow.NoutRefresh;
begin
  { a pad has to know which part goes where on the screen }
  if IsPad then
    raise ECursesError.Create(
      'noutrefresh() called for a pad requires 6 arguments');
  Check0('wnoutrefresh');
end;

procedure TCursesWindow.NoutRefresh(PMinRow, PMinCol, SMinRow, SMinCol,
  SMaxRow, SMaxCol: Integer);
begin
  { only pads take the six numbers }
  if not IsPad then
    raise EPyTypeError.Create('noutrefresh() takes no arguments (6 given)');
  CheckErr(CallInt('pnoutrefresh', [Ref(FWin), PMinRow, PMinCol, SMinRow,
    SMinCol, SMaxRow, SMaxCol]), 'pnoutrefresh');
end;

procedure TCursesWindow.CopyTo(const Name: string; Dest: TCursesWindow;
  const Area: array of Integer; Over: Integer);
begin
  { the whole overlap of both windows, or a given area }
  if Length(Area) = 0 then
    CheckErr(CallInt(Name, [Ref(FWin), Ref(Dest.FWin)]), Name)
  else
    CheckErr(CallInt('copywin', [Ref(FWin), Ref(Dest.FWin), Area[0],
      Area[1], Area[2], Area[3], Area[4], Area[5], Over]), 'copywin');
end;

procedure TCursesWindow.Overlay(Dest: TCursesWindow);
begin
  CopyTo('overlay', Dest, [], 1);
end;

procedure TCursesWindow.Overlay(Dest: TCursesWindow; SMinRow, SMinCol,
  DMinRow, DMinCol, DMaxRow, DMaxCol: Integer);
begin
  CopyTo('overlay', Dest, [SMinRow, SMinCol, DMinRow, DMinCol, DMaxRow,
    DMaxCol], 1);
end;

procedure TCursesWindow.Overwrite(Dest: TCursesWindow);
begin
  CopyTo('overwrite', Dest, [], 0);
end;

procedure TCursesWindow.Overwrite(Dest: TCursesWindow; SMinRow, SMinCol,
  DMinRow, DMinCol, DMaxRow, DMaxCol: Integer);
begin
  CopyTo('overwrite', Dest, [SMinRow, SMinCol, DMinRow, DMinCol, DMaxRow,
    DMaxCol], 0);
end;

{ a FILE * for getwin() and putwin() }
function OpenTemp: Pointer;
begin
  Result := CallP('tmpfile', []);
  if Result = nil then
    raise EPyOSError.Create('tmpfile() failed');
end;

procedure TCursesWindow.PutWin(Dest: TStream);
var
  F: Pointer;
  Buf: array[0..4095] of Byte;
  N: PtrInt;
begin
  F := OpenTemp;
  try
    { the library writes to C files only }
    CheckErr(CallInt('putwin', [Ref(FWin), Ref(F)]), 'putwin');
    CallC('rewind', [Ref(F)]);
    repeat
      N := CallC('fread', [Ref(@Buf), 1, SizeOf(Buf), Ref(F)]);
      if N > 0 then
        Dest.WriteBuffer(Buf, N);
    { until the file has ended }
    until N <= 0;
  finally
    CallInt('fclose', [Ref(F)]);
  end;
end;

procedure TCursesWindow.RedrawLn(Beg, Num: Integer);
begin
  CheckErr(CallInt('wredrawln', [Ref(FWin), Beg, Num]), 'redrawln');
end;

procedure TCursesWindow.RedrawWin;
begin
  Check0('redrawwin');
end;

procedure TCursesWindow.Refresh;
begin
  { a pad has to know which part goes where on the screen }
  if IsPad then
    raise ECursesError.Create('refresh() for a pad requires 6 arguments');
  CheckErr(CallInt('wrefresh', [Ref(FWin)]), 'prefresh');
end;

procedure TCursesWindow.Refresh(PMinRow, PMinCol, SMinRow, SMinCol, SMaxRow,
  SMaxCol: Integer);
begin
  { only pads take the six numbers }
  if not IsPad then
    raise EPyTypeError.Create('refresh() takes no arguments (6 given)');
  CheckErr(CallInt('prefresh', [Ref(FWin), PMinRow, PMinCol, SMinRow,
    SMinCol, SMaxRow, SMaxCol]), 'prefresh');
end;

procedure TCursesWindow.Resize(NLines, NCols: Integer);
begin
  CheckErr(CallInt('wresize', [Ref(FWin), NLines, NCols]), 'wresize');
end;

procedure TCursesWindow.Scroll;
begin
  Scroll(1);
end;

procedure TCursesWindow.Scroll(NLines: Integer);
begin
  CheckErr(CallInt('wscrl', [Ref(FWin), NLines]), 'scroll');
end;

procedure TCursesWindow.ScrollOk(Yes: Boolean);
begin
  Check1('scrollok', Ord(Yes));
end;

procedure TCursesWindow.SetScrReg(Top, Bottom: Integer);
begin
  CheckErr(CallInt('wsetscrreg', [Ref(FWin), Top, Bottom]),
    'wsetscrreg');
end;

procedure TCursesWindow.StandEnd;
begin
  CallInt('wstandend', [Ref(FWin)]);
end;

procedure TCursesWindow.StandOut;
begin
  CallInt('wstandout', [Ref(FWin)]);
end;

function TCursesWindow.SubPad(BeginY, BeginX: Integer): TCursesWindow;
begin
  Result := SubWin(0, 0, BeginY, BeginX);
end;

function TCursesWindow.SubPad(NLines, NCols, BeginY, BeginX: Integer):
  TCursesWindow;
begin
  Result := SubWin(NLines, NCols, BeginY, BeginX);
end;

function TCursesWindow.SubWin(BeginY, BeginX: Integer): TCursesWindow;
begin
  Result := SubWin(0, 0, BeginY, BeginX);
end;

function TCursesWindow.SubWin(NLines, NCols, BeginY, BeginX: Integer):
  TCursesWindow;
var
  Name: string;
begin
  Name := 'subwin';
  { a part of a pad is a pad as well }
  if IsPad then
    Name := 'subpad';
  Result := MakeWindow(CallP(Name, [Ref(FWin), NLines, NCols,
    BeginY, BeginX]), FEncoding);
end;

procedure TCursesWindow.SyncDown;
begin
  CallC('wsyncdown', [Ref(FWin)]);
end;

procedure TCursesWindow.SyncOk(Yes: Boolean);
begin
  Check1('syncok', Ord(Yes));
end;

procedure TCursesWindow.SyncUp;
begin
  CallC('wsyncup', [Ref(FWin)]);
end;

procedure TCursesWindow.Timeout(Delay: Integer);
begin
  CallC('wtimeout', [Ref(FWin), Delay]);
end;

procedure TCursesWindow.TouchLine(Start, Count: Integer);
begin
  TouchLine(Start, Count, True);
end;

procedure TCursesWindow.TouchLine(Start, Count: Integer; Changed: Boolean);
begin
  CheckErr(CallInt('wtouchln', [Ref(FWin), Start, Count, Ord(Changed)]),
    'touchline');
end;

procedure TCursesWindow.TouchWin;
begin
  Check0('touchwin');
end;

procedure TCursesWindow.UntouchWin;
begin
  Check0('untouchwin');
end;

procedure TCursesWindow.VLine(const Ch: TCursesArg; N: Integer);
begin
  Line('vline', Ch, N, nil, nil, A_NORMAL);
end;

procedure TCursesWindow.VLine(const Ch: TCursesArg; N: Integer;
  Attr: Int64);
begin
  Line('vline', Ch, N, nil, nil, Attr);
end;

procedure TCursesWindow.VLine(Y, X: Integer; const Ch: TCursesArg;
  N: Integer);
begin
  Line('vline', Ch, N, @Y, @X, A_NORMAL);
end;

procedure TCursesWindow.VLine(Y, X: Integer; const Ch: TCursesArg;
  N: Integer; Attr: Int64);
begin
  Line('vline', Ch, N, @Y, @X, Attr);
end;

{ ---- the functions of the module ---- }

procedure NCursesVersion(out Major, Minor, Patch: Integer);
var
  S: string;
  P: Integer;
begin
  { ncurses 6.4.20240113 }
  S := PChar(CallP('curses_version', []));
  { cut off the name in front of the number }
  Delete(S, 1, Pos(' ', S));
  P := Pos('.', S);
  Major := StrToIntDef(Copy(S, 1, P - 1), 0);
  Delete(S, 1, P);
  P := Pos('.', S);
  Minor := StrToIntDef(Copy(S, 1, P - 1), 0);
  Patch := StrToIntDef(Copy(S, P + 1, MaxInt), 0);
end;

procedure SetAcs;
type
  PAcsMap = ^TAcsMap;
  TAcsMap = array[Char] of LongWord;
var
  M: PAcsMap;
begin
  { the characters go by the letters of the VT100 }
  M := Sym('acs_map');
  ACS_ULCORNER := M^['l'];
  ACS_LLCORNER := M^['m'];
  ACS_URCORNER := M^['k'];
  ACS_LRCORNER := M^['j'];
  ACS_LTEE := M^['t'];
  ACS_RTEE := M^['u'];
  ACS_BTEE := M^['v'];
  ACS_TTEE := M^['w'];
  ACS_HLINE := M^['q'];
  ACS_VLINE := M^['x'];
  ACS_PLUS := M^['n'];
  ACS_S1 := M^['o'];
  ACS_S9 := M^['s'];
  ACS_DIAMOND := M^['`'];
  ACS_CKBOARD := M^['a'];
  ACS_DEGREE := M^['f'];
  ACS_PLMINUS := M^['g'];
  ACS_BULLET := M^['~'];
  ACS_LARROW := M^[','];
  ACS_RARROW := M^['+'];
  ACS_DARROW := M^['.'];
  ACS_UARROW := M^['-'];
  ACS_BOARD := M^['h'];
  ACS_LANTERN := M^['i'];
  ACS_BLOCK := M^['0'];
  { other names: B for blank and S for single, from the top round }
  ACS_BSSB := ACS_ULCORNER;
  ACS_SSBB := ACS_LLCORNER;
  ACS_BBSS := ACS_URCORNER;
  ACS_SBBS := ACS_LRCORNER;
  ACS_SBSS := ACS_RTEE;
  ACS_SSSB := ACS_LTEE;
  ACS_SSBS := ACS_BTEE;
  ACS_BSSS := ACS_TTEE;
  ACS_BSBS := ACS_HLINE;
  ACS_SBSB := ACS_VLINE;
  ACS_SSSS := ACS_PLUS;
  ACS_S3 := M^['p'];
  ACS_S7 := M^['r'];
  ACS_LEQUAL := M^['y'];
  ACS_GEQUAL := M^['z'];
  ACS_PI := M^['{'];
  ACS_NEQUAL := M^['|'];
  ACS_STERLING := M^['}'];
end;

function InitScr: TCursesWindow;
var
  Win: Pointer;
  Term: string;
begin
  { we call setupterm() here because it raises an error instead of calling
    exit() in error cases. }
  Term := PChar(CallP('getenv', [Ref(PChar('TERM'))]));
  { as in Python, setupterm() then fails with a clear message }
  if Term = '' then
    Term := 'unknown';
  SetupTerm(Term, 1);
  { a second call only refreshes the screen }
  if Initialised then
  begin
    CallInt('wrefresh', [Ref(PtrVar('stdscr'))]);
    Exit(MakeWindow(PtrVar('stdscr')));
  end;
  Win := CallP('initscr', []);
  if Win = nil then
    raise ECursesError.Create(CATCHALL_NULL);
  { from here on, NeedInit is content }
  Initialised := True;
  { known only once the terminal is open }
  SetAcs;
  LINES := IntVar('LINES');
  COLS := IntVar('COLS');
  Result := MakeWindow(Win);
  { the encoding for functions without a window }
  ScreenEncoding := Result.Encoding;
end;

procedure EndWin;
begin
  Simple('endwin');
end;

{ the start of wrapper(), and its end }
function BeginWrapper: TCursesWindow;
begin
  Result := InitScr;
  try
    { Turn off echoing of keys, and enter cbreak mode, where no buffering is
      performed on keyboard input }
    NoEcho;
    CBreak;
    { In keypad mode, escape sequences for special keys (like the cursor
      keys) will be interpreted and a special value like KEY_LEFT will be
      returned }
    Result.Keypad(True);
    { Start color, too. Harmless if the terminal doesn't have color; user
      can test with HasColors later on. }
    try
      StartColor;
    except
      on ECursesError do ;
    end;
  except
    { the terminal must not stay in a strange state }
    EndWin;
    Result.Free;
    raise;
  end;
end;

procedure EndWrapper(StdScr: TCursesWindow);
begin
  { Set everything back to normal }
  try
    StdScr.Keypad(False);
    Echo;
    NoCBreak;
    EndWin;
  { even if something above failed }
  finally
    StdScr.Free;
  end;
end;

procedure Wrapper(Func: TCursesMain);
var
  StdScr: TCursesWindow;
begin
  StdScr := BeginWrapper;
  try
    Func(StdScr);
  { also after an exception in Func }
  finally
    EndWrapper(StdScr);
  end;
end;

procedure Wrapper(Func: TCursesMainMethod);
var
  StdScr: TCursesWindow;
begin
  StdScr := BeginWrapper;
  try
    Func(StdScr);
  finally
    EndWrapper(StdScr);
  end;
end;

procedure SetupTerm(const Term: string; Fd: Integer);
var
  Status: LongInt;
  P: PtrInt;
begin
  { -1 stands for the standard output }
  if Fd = -1 then
    Fd := 1;
  P := 0;
  { 0 lets the library look at TERM itself }
  if Term <> '' then
    P := Ref(PChar(Term));
  Status := 0;
  { only the first call has an effect }
  if not InitialisedSetupTerm then
    if CallInt('setupterm', [P, Fd, Ref(@Status)]) = ERR then
      { the status tells what was missing }
      case Status of
        0: raise ECursesError.Create('setupterm: could not find terminal');
        -1: raise ECursesError.Create(
          'setupterm: could not find terminfo database');
      else
        raise ECursesError.Create('setupterm: unknown error');
      end;
  InitialisedSetupTerm := True;
end;

function NewPad(NLines, NCols: Integer): TCursesWindow;
begin
  NeedInit;
  Result := MakeWindow(CallP('newpad', [NLines, NCols]));
end;

function NewWin(NLines, NCols, BeginY, BeginX: Integer): TCursesWindow;
begin
  NeedInit;
  Result := MakeWindow(CallP('newwin', [NLines, NCols, BeginY,
    BeginX]));
end;

function GetWin(Source: TStream): TCursesWindow;
var
  F: Pointer;
  Buf: array[0..4095] of Byte;
  N: Integer;
begin
  NeedInit;
  F := OpenTemp;
  try
    repeat
      N := Source.Read(Buf, SizeOf(Buf));
      if N > 0 then
        { the library reads from C files only }
        if CallC('fwrite', [Ref(@Buf), 1, N, Ref(F)]) <> N then
          raise EPyOSError.Create('cannot write a temporary file');
    until N <= 0;
    { back to the beginning for reading }
    CallC('rewind', [Ref(F)]);
    Result := MakeWindow(CallP('getwin', [Ref(F)]));
  finally
    CallInt('fclose', [Ref(F)]);
  end;
end;

function BaudRate: Integer;
begin
  NeedInit;
  Result := CallInt('baudrate', []);
end;

procedure Beep;
begin
  Simple('beep');
end;

function CanChangeColor: Boolean;
begin
  NeedInit;
  Result := CallBool('can_change_color', []);
end;

procedure CBreak(Flag: Boolean);
begin
  OnOrOff('cbreak', Flag);
end;

function HasExtendedColorSupport: Boolean;
begin
  Result := CursesAvailable and
    { the library of ncurses 6 has functions with more colours }
    (GetProcAddress(Lib, 'init_extended_pair') <> nil);
end;

procedure ColorContent(ColorNumber: Integer; out R, G, B: Integer);
var
  I: array[0..2] of LongInt;
  S: array[0..2] of SmallInt;
begin
  R := 0;
  G := 0;
  B := 0;
  CheckColorNumber(ColorNumber);
  NeedInit;
  NeedColor;
  if HasExtendedColorSupport then
  begin
    CheckErr(CallInt('extended_color_content', [ColorNumber, Ref(@I[0]),
      Ref(@I[1]), Ref(@I[2])]), 'extended_color_content');
    R := I[0];
    G := I[1];
    B := I[2];
  end
  else
  begin
    CheckErr(CallInt('color_content', [ColorNumber, Ref(@S[0]),
      Ref(@S[1]), Ref(@S[2])]), 'color_content');
    R := S[0];
    G := S[1];
    B := S[2];
  end;
end;

function ColorPair(PairNumber: Integer): Integer;
begin
  NeedInit;
  NeedColor;
  { the pair goes to the bits 8 to 15 }
  Result := (Int64(PairNumber) shl 8) and A_COLOR;
end;

function CursSet(Visibility: Integer): Integer;
begin
  NeedInit;
  { the old state is the result }
  Result := CallInt('curs_set', [Visibility]);
  CheckErr(Result, 'curs_set');
end;

procedure DefProgMode;
begin
  Simple('def_prog_mode');
end;

procedure DefShellMode;
begin
  Simple('def_shell_mode');
end;

procedure DelayOutput(Ms: Integer);
begin
  NeedInit;
  CheckErr(CallInt('delay_output', [Ms]), 'delay_output');
end;

procedure DoUpdate;
begin
  Simple('doupdate');
end;

procedure Echo(Flag: Boolean);
begin
  OnOrOff('echo', Flag);
end;

function EraseChar: Char;
begin
  NeedInit;
  Result := Chr(CallC('erasechar', []) and $FF);
end;

procedure Filter;
begin
  CallC('filter', []);
end;

procedure Flash;
begin
  Simple('flash');
end;

procedure FlushInp;
begin
  NeedInit;
  CallInt('flushinp', []);
end;

function GetEscDelay: Integer;
begin
  Result := IntVar('ESCDELAY');
end;

function GetMouse: TMouseEvent;
var
  E: TCMouseEvent;
begin
  NeedInit;
  { the library fills only what it knows }
  E := Default(TCMouseEvent);
  CheckErr(CallInt('getmouse', [Ref(@E)]), 'getmouse');
  Result.Id := E.Id;
  Result.X := E.X;
  Result.Y := E.Y;
  Result.Z := E.Z;
  Result.BState := E.BState;
end;

procedure GetSyx(out Y, X: Integer);
var
  W: PtrInt;
begin
  Y := 0;
  X := 0;
  NeedInit;
  W := Ref(PtrVar('newscr'));
  if W = 0 then
    Exit;
  { "leave the cursor" is written as -1, -1 }
  if CallBool('is_leaveok', [W]) then
  begin
    Y := -1;
    X := -1;
  end
  else
  begin
    Y := CallInt('getcury', [W]);
    X := CallInt('getcurx', [W]);
  end;
end;

function GetTabSize: Integer;
begin
  Result := IntVar('TABSIZE');
end;

procedure HalfDelay(Tenths: Byte);
begin
  NeedInit;
  CheckErr(CallInt('halfdelay', [Tenths]), 'halfdelay');
end;

function HasColors: Boolean;
begin
  NeedInit;
  Result := CallBool('has_colors', []);
end;

function HasIc: Boolean;
begin
  NeedInit;
  Result := CallBool('has_ic', []);
end;

function HasIl: Boolean;
begin
  NeedInit;
  Result := CallBool('has_il', []);
end;

function HasKey(Key: Integer): Boolean;
begin
  NeedInit;
  Result := CallInt('has_key', [Key]) <> 0;
end;

{ ---- curses.has_key ---- }

const
  CapabilityNames: array[0..148] of record
    Key: Integer;
    Cap: string;
  end = (
    (Key: KEY_A1; Cap: 'ka1'),
    (Key: KEY_A3; Cap: 'ka3'),
    (Key: KEY_B2; Cap: 'kb2'),
    (Key: KEY_BACKSPACE; Cap: 'kbs'),
    (Key: KEY_BEG; Cap: 'kbeg'),
    (Key: KEY_BTAB; Cap: 'kcbt'),
    (Key: KEY_C1; Cap: 'kc1'),
    (Key: KEY_C3; Cap: 'kc3'),
    (Key: KEY_CANCEL; Cap: 'kcan'),
    (Key: KEY_CATAB; Cap: 'ktbc'),
    (Key: KEY_CLEAR; Cap: 'kclr'),
    (Key: KEY_CLOSE; Cap: 'kclo'),
    (Key: KEY_COMMAND; Cap: 'kcmd'),
    (Key: KEY_COPY; Cap: 'kcpy'),
    (Key: KEY_CREATE; Cap: 'kcrt'),
    (Key: KEY_CTAB; Cap: 'kctab'),
    (Key: KEY_DC; Cap: 'kdch1'),
    (Key: KEY_DL; Cap: 'kdl1'),
    (Key: KEY_DOWN; Cap: 'kcud1'),
    (Key: KEY_EIC; Cap: 'krmir'),
    (Key: KEY_END; Cap: 'kend'),
    (Key: KEY_ENTER; Cap: 'kent'),
    (Key: KEY_EOL; Cap: 'kel'),
    (Key: KEY_EOS; Cap: 'ked'),
    (Key: KEY_EXIT; Cap: 'kext'),
    (Key: KEY_F0; Cap: 'kf0'),
    (Key: KEY_F1; Cap: 'kf1'),
    (Key: KEY_F10; Cap: 'kf10'),
    (Key: KEY_F11; Cap: 'kf11'),
    (Key: KEY_F12; Cap: 'kf12'),
    (Key: KEY_F13; Cap: 'kf13'),
    (Key: KEY_F14; Cap: 'kf14'),
    (Key: KEY_F15; Cap: 'kf15'),
    (Key: KEY_F16; Cap: 'kf16'),
    (Key: KEY_F17; Cap: 'kf17'),
    (Key: KEY_F18; Cap: 'kf18'),
    (Key: KEY_F19; Cap: 'kf19'),
    (Key: KEY_F2; Cap: 'kf2'),
    (Key: KEY_F20; Cap: 'kf20'),
    (Key: KEY_F21; Cap: 'kf21'),
    (Key: KEY_F22; Cap: 'kf22'),
    (Key: KEY_F23; Cap: 'kf23'),
    (Key: KEY_F24; Cap: 'kf24'),
    (Key: KEY_F25; Cap: 'kf25'),
    (Key: KEY_F26; Cap: 'kf26'),
    (Key: KEY_F27; Cap: 'kf27'),
    (Key: KEY_F28; Cap: 'kf28'),
    (Key: KEY_F29; Cap: 'kf29'),
    (Key: KEY_F3; Cap: 'kf3'),
    (Key: KEY_F30; Cap: 'kf30'),
    (Key: KEY_F31; Cap: 'kf31'),
    (Key: KEY_F32; Cap: 'kf32'),
    (Key: KEY_F33; Cap: 'kf33'),
    (Key: KEY_F34; Cap: 'kf34'),
    (Key: KEY_F35; Cap: 'kf35'),
    (Key: KEY_F36; Cap: 'kf36'),
    (Key: KEY_F37; Cap: 'kf37'),
    (Key: KEY_F38; Cap: 'kf38'),
    (Key: KEY_F39; Cap: 'kf39'),
    (Key: KEY_F4; Cap: 'kf4'),
    (Key: KEY_F40; Cap: 'kf40'),
    (Key: KEY_F41; Cap: 'kf41'),
    (Key: KEY_F42; Cap: 'kf42'),
    (Key: KEY_F43; Cap: 'kf43'),
    (Key: KEY_F44; Cap: 'kf44'),
    (Key: KEY_F45; Cap: 'kf45'),
    (Key: KEY_F46; Cap: 'kf46'),
    (Key: KEY_F47; Cap: 'kf47'),
    (Key: KEY_F48; Cap: 'kf48'),
    (Key: KEY_F49; Cap: 'kf49'),
    (Key: KEY_F5; Cap: 'kf5'),
    (Key: KEY_F50; Cap: 'kf50'),
    (Key: KEY_F51; Cap: 'kf51'),
    (Key: KEY_F52; Cap: 'kf52'),
    (Key: KEY_F53; Cap: 'kf53'),
    (Key: KEY_F54; Cap: 'kf54'),
    (Key: KEY_F55; Cap: 'kf55'),
    (Key: KEY_F56; Cap: 'kf56'),
    (Key: KEY_F57; Cap: 'kf57'),
    (Key: KEY_F58; Cap: 'kf58'),
    (Key: KEY_F59; Cap: 'kf59'),
    (Key: KEY_F6; Cap: 'kf6'),
    (Key: KEY_F60; Cap: 'kf60'),
    (Key: KEY_F61; Cap: 'kf61'),
    (Key: KEY_F62; Cap: 'kf62'),
    (Key: KEY_F63; Cap: 'kf63'),
    (Key: KEY_F7; Cap: 'kf7'),
    (Key: KEY_F8; Cap: 'kf8'),
    (Key: KEY_F9; Cap: 'kf9'),
    (Key: KEY_FIND; Cap: 'kfnd'),
    (Key: KEY_HELP; Cap: 'khlp'),
    (Key: KEY_HOME; Cap: 'khome'),
    (Key: KEY_IC; Cap: 'kich1'),
    (Key: KEY_IL; Cap: 'kil1'),
    (Key: KEY_LEFT; Cap: 'kcub1'),
    (Key: KEY_LL; Cap: 'kll'),
    (Key: KEY_MARK; Cap: 'kmrk'),
    (Key: KEY_MESSAGE; Cap: 'kmsg'),
    (Key: KEY_MOVE; Cap: 'kmov'),
    (Key: KEY_NEXT; Cap: 'knxt'),
    (Key: KEY_NPAGE; Cap: 'knp'),
    (Key: KEY_OPEN; Cap: 'kopn'),
    (Key: KEY_OPTIONS; Cap: 'kopt'),
    (Key: KEY_PPAGE; Cap: 'kpp'),
    (Key: KEY_PREVIOUS; Cap: 'kprv'),
    (Key: KEY_PRINT; Cap: 'kprt'),
    (Key: KEY_REDO; Cap: 'krdo'),
    (Key: KEY_REFERENCE; Cap: 'kref'),
    (Key: KEY_REFRESH; Cap: 'krfr'),
    (Key: KEY_REPLACE; Cap: 'krpl'),
    (Key: KEY_RESTART; Cap: 'krst'),
    (Key: KEY_RESUME; Cap: 'kres'),
    (Key: KEY_RIGHT; Cap: 'kcuf1'),
    (Key: KEY_SAVE; Cap: 'ksav'),
    (Key: KEY_SBEG; Cap: 'kBEG'),
    (Key: KEY_SCANCEL; Cap: 'kCAN'),
    (Key: KEY_SCOMMAND; Cap: 'kCMD'),
    (Key: KEY_SCOPY; Cap: 'kCPY'),
    (Key: KEY_SCREATE; Cap: 'kCRT'),
    (Key: KEY_SDC; Cap: 'kDC'),
    (Key: KEY_SDL; Cap: 'kDL'),
    (Key: KEY_SELECT; Cap: 'kslt'),
    (Key: KEY_SEND; Cap: 'kEND'),
    (Key: KEY_SEOL; Cap: 'kEOL'),
    (Key: KEY_SEXIT; Cap: 'kEXT'),
    (Key: KEY_SF; Cap: 'kind'),
    (Key: KEY_SFIND; Cap: 'kFND'),
    (Key: KEY_SHELP; Cap: 'kHLP'),
    (Key: KEY_SHOME; Cap: 'kHOM'),
    (Key: KEY_SIC; Cap: 'kIC'),
    (Key: KEY_SLEFT; Cap: 'kLFT'),
    (Key: KEY_SMESSAGE; Cap: 'kMSG'),
    (Key: KEY_SMOVE; Cap: 'kMOV'),
    (Key: KEY_SNEXT; Cap: 'kNXT'),
    (Key: KEY_SOPTIONS; Cap: 'kOPT'),
    (Key: KEY_SPREVIOUS; Cap: 'kPRV'),
    (Key: KEY_SPRINT; Cap: 'kPRT'),
    (Key: KEY_SR; Cap: 'kri'),
    (Key: KEY_SREDO; Cap: 'kRDO'),
    (Key: KEY_SREPLACE; Cap: 'kRPL'),
    (Key: KEY_SRIGHT; Cap: 'kRIT'),
    (Key: KEY_SRSUME; Cap: 'kRES'),
    (Key: KEY_SSAVE; Cap: 'kSAV'),
    (Key: KEY_SSUSPEND; Cap: 'kSPD'),
    (Key: KEY_STAB; Cap: 'khts'),
    (Key: KEY_SUNDO; Cap: 'kUND'),
    (Key: KEY_SUSPEND; Cap: 'kspd'),
    (Key: KEY_UNDO; Cap: 'kund'),
    (Key: KEY_UP; Cap: 'kcuu1'));

function HasKeyEmulated(Key: Integer): Boolean;
var
  I: Integer;
  Value: string;
begin
  Result := False;
  for I := 0 to High(CapabilityNames) do
    if CapabilityNames[I].Key = Key then
      { an empty string is false, too }
      Exit(TigetStr(CapabilityNames[I].Cap, Value) and (Value <> ''));
end;

procedure InitColor(ColorNumber, R, G, B: Integer);
var
  Name: string;
begin
  CheckColorNumber(ColorNumber);
  CheckComponent(R);
  CheckComponent(G);
  CheckComponent(B);
  NeedInit;
  NeedColor;
  Name := 'init_color';
  if HasExtendedColorSupport then
    Name := 'init_extended_color';
  CheckErr(CallInt(Name, [ColorNumber, R, G, B]), Name);
end;

procedure InitPair(PairNumber, Fg, Bg: Integer);
var
  Name: string;
begin
  CheckPair(PairNumber);
  CheckColor(Fg);
  CheckColor(Bg);
  NeedInit;
  NeedColor;
  Name := 'init_pair';
  if HasExtendedColorSupport then
    Name := 'init_extended_pair';
  { -1 is the default colour of the terminal }
  if CallInt(Name, [PairNumber, Max(Fg, -1), Max(Bg, -1)]) = ERR then
    RaisePair(PairNumber, Name);
end;

procedure IntrFlush(Flag: Boolean);
begin
  NeedInit;
  { the window is ignored by the library }
  CheckErr(CallInt('intrflush', [0, Ord(Flag)]), 'intrflush');
end;

function IsEndWin: Boolean;
begin
  NeedInit;
  Result := CallBool('isendwin', []);
end;

function IsTermResized(NLines, NCols: Integer): Boolean;
begin
  NeedInit;
  Result := CallBool('is_term_resized', [NLines, NCols]);
end;

function KeyName(Key: Integer): string;
begin
  NeedInit;
  if Key < 0 then
    raise EPyValueError.Create('invalid key number');
  Result := PChar(CallP('keyname', [Key]));
end;

function KillChar: Char;
begin
  Result := Chr(CallC('killchar', []) and $FF);
end;

function LongName: string;
begin
  NeedInit;
  Result := PChar(CallP('longname', []));
end;

procedure Meta(Yes: Boolean);
begin
  NeedInit;
  CheckErr(CallInt('meta', [Ref(PtrVar('stdscr')), Ord(Yes)]), 'meta');
end;

procedure MouseInterval(Interval: Integer);
begin
  NeedInit;
  CheckErr(CallInt('mouseinterval', [Interval]), 'mouseinterval');
end;

procedure MouseMask(NewMask: LongWord; out AvailMask, OldMask: LongWord);
var
  Old: LongWord;
begin
  AvailMask := 0;
  OldMask := 0;
  NeedInit;
  Old := 0;
  { the mask that the library can really deliver }
  AvailMask := LongWord(CallInt('mousemask', [PtrInt(NewMask),
    Ref(@Old)]));
  OldMask := Old;
end;

function MouseMask(NewMask: LongWord): LongWord;
var
  Old: LongWord;
begin
  MouseMask(NewMask, Result, Old);
end;

function NapMs(Ms: Integer): Integer;
begin
  NeedInit;
  Result := CallInt('napms', [Ms]);
end;

procedure Nl(Flag: Boolean);
begin
  OnOrOff('nl', Flag);
end;

procedure NoCBreak;
begin
  Simple('nocbreak');
end;

procedure NoEcho;
begin
  Simple('noecho');
end;

procedure NoNl;
begin
  Simple('nonl');
end;

procedure NoQiFlush;
begin
  NeedInit;
  CallC('noqiflush', []);
end;

procedure NoRaw;
begin
  Simple('noraw');
end;

procedure PairContent(PairNumber: Integer; out Fg, Bg: Integer);
var
  F, B: LongInt;
  SF, SB: SmallInt;
begin
  Fg := 0;
  Bg := 0;
  CheckPair(PairNumber);
  NeedInit;
  NeedColor;
  F := 0;
  B := 0;
  if HasExtendedColorSupport then
  begin
    if CallInt('extended_pair_content', [PairNumber, Ref(@F),
      Ref(@B)]) = ERR then
      RaisePair(PairNumber, 'extended_pair_content');
  end
  else
  begin
    { the older function works with 16 bits }
    SF := 0;
    SB := 0;
    if CallInt('pair_content', [PairNumber, Ref(@SF), Ref(@SB)]) =
      ERR then
      RaisePair(PairNumber, 'pair_content');
    F := SF;
    B := SB;
  end;
  Fg := F;
  Bg := B;
end;

function PairNumber(Attr: Int64): Integer;
begin
  NeedInit;
  NeedColor;
  Result := PairOf(Attr);
end;

{ What is byte for bytes, and character for str }
procedure CheckNoNull(const S: string; const What: string = 'byte');
begin
  if Pos(#0, S) > 0 then
    raise EPyValueError.Create('embedded null ' + What);
end;

procedure PutP(const Str: string);
begin
  CheckNoNull(Str);
  CheckErr(CallInt('putp', [Ref(PChar(Str))]), 'putp');
end;

procedure QiFlush(Flag: Boolean);
begin
  if not Flag then
  begin
    NoQiFlush;
    Exit;
  end;
  NeedInit;
  CallC('qiflush', []);
end;

procedure Raw(Flag: Boolean);
begin
  OnOrOff('raw', Flag);
end;

procedure ResetProgMode;
begin
  Simple('reset_prog_mode');
end;

procedure ResetShellMode;
begin
  Simple('reset_shell_mode');
end;

procedure ResetTty;
begin
  Simple('resetty');
end;

procedure UpdateLinesCols;
begin
  LINES := IntVar('LINES');
  COLS := IntVar('COLS');
end;

procedure ResizeTerm(NLines, NCols: SmallInt);
begin
  NeedInit;
  CheckErr(CallInt('resizeterm', [NLines, NCols]), 'resizeterm');
  UpdateLinesCols;
end;

procedure ResizeTermOnly(NLines, NCols: SmallInt);
begin
  NeedInit;
  CheckErr(CallInt('resize_term', [NLines, NCols]), 'resize_term');
  UpdateLinesCols;
end;

procedure SaveTty;
begin
  Simple('savetty');
end;

procedure SetEscDelay(Ms: Integer);
begin
  if Ms <= 0 then
    raise EPyValueError.Create('ms must be > 0');
  CheckErr(CallInt('set_escdelay', [Ms]), 'set_escdelay');
end;

procedure SetSyx(Y, X: Integer);
var
  W: PtrInt;
  Leave: Boolean;
begin
  NeedInit;
  W := Ref(PtrVar('newscr'));
  if W = 0 then
    Exit;
  { -1, -1 means "leave the cursor" }
  Leave := (Y = -1) and (X = -1);
  CallInt('leaveok', [W, Ord(Leave)]);
  if not Leave then
    CallInt('wmove', [W, Y, X]);
end;

procedure SetTabSize(Size: Integer);
begin
  if Size <= 0 then
    raise EPyValueError.Create('size must be > 0');
  CheckErr(CallInt('set_tabsize', [Size]), 'set_tabsize');
end;

procedure StartColor;
begin
  Simple('start_color');
  { from here on, NeedColor is content }
  InitialisedColors := True;
  COLORS := IntVar('COLORS');
  COLOR_PAIRS := IntVar('COLOR_PAIRS');
end;

function TermAttrs: LongWord;
begin
  NeedInit;
  Result := LongWord(CallInt('termattrs', []));
end;

function TermName: string;
begin
  NeedInit;
  Result := PChar(CallP('termname', []));
end;

function TigetFlag(const CapName: string): Integer;
begin
  CheckNoNull(CapName, 'character');
  NeedSetupTerm;
  Result := CallInt('tigetflag', [Ref(PChar(CapName))]);
end;

function TigetNum(const CapName: string): Integer;
begin
  CheckNoNull(CapName, 'character');
  NeedSetupTerm;
  Result := CallInt('tigetnum', [Ref(PChar(CapName))]);
end;

function TigetStr(const CapName: string; out Value: string): Boolean;
var
  P: PtrInt;
begin
  Value := '';
  CheckNoNull(CapName, 'character');
  NeedSetupTerm;
  P := CallC('tigetstr', [Ref(PChar(CapName))]);
  { 0: absent; -1: no string at all }
  Result := (P <> 0) and (P <> -1);
  if Result then
    Value := PChar(P);
end;

function TParm(const Str: string; I1, I2, I3, I4, I5, I6, I7, I8, I9:
  Integer): string;
var
  P: PtrInt;
begin
  CheckNoNull(Str);
  NeedSetupTerm;
  P := CallC('tparm', [Ref(PChar(Str)), I1, I2, I3, I4, I5, I6, I7, I8,
    I9]);
  if P = 0 then
    raise ECursesError.Create('tparm() returned NULL');
  Result := PChar(P);
end;

procedure TypeAhead(Fd: Integer);
begin
  NeedInit;
  CheckErr(CallInt('typeahead', [Fd]), 'typeahead');
end;

function UnCtrl(const Ch: TCursesArg): string;
begin
  NeedInit;
  Result := PChar(CallP('unctrl', [PtrInt(ToChType(Ch, ScreenEncoding))]));
end;

procedure UngetCh(const Ch: TCursesArg);
begin
  NeedInit;
  CheckErr(CallInt('ungetch', [PtrInt(ToChType(Ch, ScreenEncoding))]),
    'ungetch');
end;

procedure UngetMouse(Id, X, Y, Z: Integer; BState: LongWord);
var
  E: TCMouseEvent;
begin
  NeedInit;
  E := Default(TCMouseEvent);
  E.Id := Id;
  E.X := X;
  E.Y := Y;
  E.Z := Z;
  E.BState := BState;
  CheckErr(CallInt('ungetmouse', [Ref(@E)]), 'ungetmouse');
end;

procedure UngetWch(const Ch: TCursesArg);
var
  Wide: TCCharArray;
  Value: LongInt;
begin
  NeedInit;
  { bytes are not allowed here }
  case Ch.Kind of
    caBytes:
      raise EPyTypeError.Create(
        'expect str of length 1 or int, got bytes');
    caStr:
      begin
        Wide := WideChars(Ch.Text);
        if Length(Wide) <> 2 then
          RaiseLength('str of length 1 or int', Length(Wide) - 1);
        Value := Wide[0];
      end;
  else
    if (Ch.Number < Low(LongInt)) or (Ch.Number > High(LongInt)) then
      raise EPyOverflowError.Create('character doesn''t fit in wchar_t');
    Value := Ch.Number;
  end;
  CheckErr(CallInt('unget_wch', [Value]), 'unget_wch');
end;

procedure UseDefaultColors;
begin
  NeedInit;
  NeedColor;
  CheckErr(CallInt('use_default_colors', []), 'use_default_colors');
end;

procedure UseEnv(Flag: Boolean);
begin
  CallC('use_env', [Ord(Flag)]);
end;

{ ---- curses.panel ---- }

procedure CheckPanel(Code: LongInt; const Name: string);
begin
  if Code = ERR then
    raise ECursesPanelError.Create(Name + '() returned ERR');
end;

{ the object of a PANEL *; nil is none }
function FindPanel(P: PtrInt; const Name: string): TCursesPanel;
var
  I: Integer;
begin
  Result := nil;
  { no panel there }
  if P = 0 then
    Exit;
  { each panel is known here from its creation to its end }
  for I := 0 to High(Panels) do
    if Ref(Panels[I].FPanel) = P then
      Exit(Panels[I]);
  raise EPyRuntimeError.Create(Name + ': can''t find Panel Object');
end;

constructor TCursesPanel.Create(AWindow: TCursesWindow);
begin
  inherited Create;
  FPanel := CallP('new_panel', [Ref(AWindow.FWin)]);
  { no panel was made, so there is nothing to register }
  if FPanel = nil then
    raise ECursesPanelError.Create(CATCHALL_NULL);
  FWindow := AWindow;
  SetLength(Panels, Length(Panels) + 1);
  Panels[High(Panels)] := Self;
end;

destructor TCursesPanel.Destroy;
var
  I: Integer;
begin
  if FPanel <> nil then
    CallInt('del_panel', [Ref(FPanel)]);
  { take it out of the list }
  for I := High(Panels) downto 0 do
    if Panels[I] = Self then
      Delete(Panels, I, 1);
  inherited Destroy;
end;

function TCursesPanel.Above: TCursesPanel;
begin
  Result := FindPanel(CallC('panel_above', [Ref(FPanel)]),
    'panel_above');
end;

function TCursesPanel.Below: TCursesPanel;
begin
  Result := FindPanel(CallC('panel_below', [Ref(FPanel)]),
    'panel_below');
end;

procedure TCursesPanel.Bottom;
begin
  CheckPanel(CallInt('bottom_panel', [Ref(FPanel)]), 'bottom');
end;

function TCursesPanel.Hidden: Boolean;
begin
  Result := CallInt('panel_hidden', [Ref(FPanel)]) <> 0;
end;

procedure TCursesPanel.Hide;
begin
  CheckPanel(CallInt('hide_panel', [Ref(FPanel)]), 'hide');
end;

procedure TCursesPanel.Move(Y, X: Integer);
begin
  CheckPanel(CallInt('move_panel', [Ref(FPanel), Y, X]), 'move_panel');
end;

procedure TCursesPanel.Replace(AWindow: TCursesWindow);
begin
  CheckPanel(CallInt('replace_panel', [Ref(FPanel),
    Ref(AWindow.FWin)]), 'replace_panel');
  { the old window is no longer used by the panel }
  FWindow := AWindow;
end;

procedure TCursesPanel.SetUserPtr(Ptr: Pointer);
begin
  NeedInit;
  FUserPtr := Ptr;
end;

procedure TCursesPanel.Show;
begin
  CheckPanel(CallInt('show_panel', [Ref(FPanel)]), 'show');
end;

procedure TCursesPanel.Top;
begin
  CheckPanel(CallInt('top_panel', [Ref(FPanel)]), 'top');
end;

function TCursesPanel.UserPtr: Pointer;
begin
  NeedInit;
  { as in Python, reading before setting is an error }
  if FUserPtr = nil then
    raise ECursesPanelError.Create('no userptr set');
  Result := FUserPtr;
end;

function NewPanel(Window: TCursesWindow): TCursesPanel;
begin
  Result := TCursesPanel.Create(Window);
end;

function BottomPanel: TCursesPanel;
begin
  NeedInit;
  { the one above "nothing" is the lowest }
  Result := FindPanel(CallC('panel_above', [0]), 'panel_above');
end;

function TopPanel: TCursesPanel;
begin
  NeedInit;
  { the one below "nothing" is the highest }
  Result := FindPanel(CallC('panel_below', [0]), 'panel_below');
end;

procedure UpdatePanels;
begin
  NeedInit;
  CallC('update_panels', []);
end;

{ ---- curses.textpad ---- }

procedure TextRectangle(Win: TCursesWindow; UlY, UlX, LrY, LrX: Integer);
begin
  { the sides first, then the corners }
  Win.VLine(UlY + 1, UlX, Int64(ACS_VLINE), LrY - UlY - 1);
  Win.HLine(UlY, UlX + 1, Int64(ACS_HLINE), LrX - UlX - 1);
  Win.HLine(LrY, UlX + 1, Int64(ACS_HLINE), LrX - UlX - 1);
  Win.VLine(UlY + 1, LrX, Int64(ACS_VLINE), LrY - UlY - 1);
  Win.AddCh(UlY, UlX, Int64(ACS_ULCORNER));
  Win.AddCh(UlY, LrX, Int64(ACS_URCORNER));
  Win.AddCh(LrY, LrX, Int64(ACS_LRCORNER));
  Win.AddCh(LrY, UlX, Int64(ACS_LLCORNER));
end;

constructor TTextbox.Create(AWin: TCursesWindow; AInsertMode: Boolean);
begin
  inherited Create;
  FWin := AWin;
  InsertMode := AInsertMode;
  UpdateMaxYx;
  StripSpaces := True;
  FLastCmd := -1;
  FWin.Keypad(True);
end;

procedure TTextbox.UpdateMaxYx;
begin
  FWin.GetMaxYx(FMaxY, FMaxX);
  { the largest numbers of row and column, not the counts }
  Dec(FMaxY);
  Dec(FMaxX);
end;

{ Go to the location of the first blank on the given line, returning the
  index of the last non-blank character. }
function TTextbox.EndOfLine(Y: Integer): Integer;
begin
  UpdateMaxYx;
  Result := FMaxX;
  while True do
  begin
    { look for the last character that is no blank }
    if AsciiAscii(FWin.InCh(Y, Result)) <> ASCII_SP then
      Exit(Min(FMaxX, Result + 1));
    { an empty line }
    if Result = 0 then
      Exit;
    Dec(Result);
  end;
end;

procedure TTextbox.InsertPrintableChar(Key: Int64);
var
  Y, X, BackY, BackX: Integer;
  OldKey: Int64;
begin
  UpdateMaxYx;
  FWin.GetYx(Y, X);
  BackY := -1;
  BackX := 0;
  OldKey := 0;
  while (Y < FMaxY) or (X < FMaxX) do
  begin
    { in insert mode the old character moves on to the right }
    if InsertMode then
      OldKey := FWin.InCh;
    { The try-catch ignores the error we trigger from some curses versions by
      trying to write into the lowest-rightmost spot in the window. }
    try
      FWin.AddCh(Key);
    except
      on ECursesError do ;
    end;
    { nothing left to move }
    if not InsertMode or not AsciiIsPrint(OldKey) then
      Break;
    Key := OldKey;
    FWin.GetYx(Y, X);
    { Remember where to put the cursor back since we are in insert_mode }
    if BackY < 0 then
    begin
      BackY := Y;
      BackX := X;
    end;
  end;
  { the cursor goes behind the new character }
  if BackY >= 0 then
    FWin.Move(BackY, BackX);
end;

function TTextbox.DoCommand(Key: Integer): Boolean;
var
  Y, X: Integer;
begin
  Result := True;
  UpdateMaxYx;
  FWin.GetYx(Y, X);
  FLastCmd := Key;
  if AsciiIsPrint(Key) then
  begin
    { not in the last corner of the window }
    if (Y < FMaxY) or (X < FMaxX) then
      InsertPrintableChar(Key);
    Exit;
  end;
  case Key of
    ASCII_SOH:                                               { ^a }
      FWin.Move(Y, 0);
    ASCII_STX, KEY_LEFT, ASCII_BS, KEY_BACKSPACE, ASCII_DEL:
      begin
        { to the left, or to the end of the line above }
        if X > 0 then
          FWin.Move(Y, X - 1)
        else if Y = 0 then
          { nothing }
        else if StripSpaces then
          FWin.Move(Y - 1, EndOfLine(Y - 1))
        else
          FWin.Move(Y - 1, FMaxX);
        { the other keys also delete }
        if (Key <> ASCII_STX) and (Key <> KEY_LEFT) then
          FWin.DelCh;
      end;
    ASCII_EOT:                                               { ^d }
      FWin.DelCh;
    ASCII_ENQ:                                               { ^e }
      if StripSpaces then
        FWin.Move(Y, EndOfLine(Y))
      else
        FWin.Move(Y, FMaxX);
    ASCII_ACK, KEY_RIGHT:                                    { ^f }
      { to the right, or to the beginning of the next line }
      if X < FMaxX then
        FWin.Move(Y, X + 1)
      else if Y <> FMaxY then
        FWin.Move(Y + 1, 0);
    ASCII_BEL:                                               { ^g }
      Result := False;
    ASCII_NL:                                                { ^j }
      { a box of a single line is finished by the return key }
      if FMaxY = 0 then
        Result := False
      else if Y < FMaxY then
        FWin.Move(Y + 1, 0);
    ASCII_VT:                                                { ^k }
      { an empty line is taken out as a whole }
      if (X = 0) and (EndOfLine(Y) = 0) then
        FWin.DeleteLn
      else
      begin
        { first undo the effect of EndOfLine }
        FWin.Move(Y, X);
        FWin.ClrToEol;
      end;
    ASCII_FF:                                                { ^l }
      FWin.Refresh;
    ASCII_SO, KEY_DOWN:                                      { ^n }
      if Y < FMaxY then
      begin
        FWin.Move(Y + 1, X);
        { not behind the end of a shorter line }
        if X > EndOfLine(Y + 1) then
          FWin.Move(Y + 1, EndOfLine(Y + 1));
      end;
    ASCII_SI:                                                { ^o }
      FWin.InsertLn;
    ASCII_DLE, KEY_UP:                                       { ^p }
      if Y > 0 then
      begin
        FWin.Move(Y - 1, X);
        { not behind the end of a shorter line }
        if X > EndOfLine(Y - 1) then
          FWin.Move(Y - 1, EndOfLine(Y - 1));
      end;
  end;
end;

function TTextbox.Gather: string;
var
  Y, X, Stop: Integer;
begin
  Result := '';
  UpdateMaxYx;
  for Y := 0 to FMaxY do
  begin
    FWin.Move(Y, 0);
    Stop := EndOfLine(Y);
    { an empty line adds nothing }
    if (Stop = 0) and StripSpaces then
      Continue;
    for X := 0 to FMaxX do
    begin
      if StripSpaces and (X > Stop) then
        Break;
      { only the character, without its attributes }
      Result := Result + Chr(AsciiAscii(FWin.InCh(Y, X)));
    end;
    { a single line has no line feed at the end }
    if FMaxY > 0 then
      Result := Result + #10;
  end;
end;

function TTextbox.DoEdit(Validate: TTextboxValidate;
  Method: TTextboxValidateMethod): string;
var
  Key: Integer;
begin
  while True do
  begin
    Key := FWin.GetCh;
    { the function of the caller may change a key or swallow it }
    if Validate <> nil then
      Key := Validate(Key)
    else if Method <> nil then
      Key := Method(Key);
    { 0: the key was swallowed }
    if Key = 0 then
      Continue;
    { the end key }
    if not DoCommand(Key) then
      Break;
    FWin.Refresh;
  end;
  Result := Gather;
end;

function TTextbox.Edit(Validate: TTextboxValidate): string;
begin
  Result := DoEdit(Validate, nil);
end;

function TTextbox.Edit(Validate: TTextboxValidateMethod): string;
begin
  Result := DoEdit(nil, Validate);
end;

{ ---- curses.ascii ---- }

function AsciiIsAlnum(C: Int64): Boolean;
begin
  Result := AsciiIsAlpha(C) or AsciiIsDigit(C);
end;

function AsciiIsAlpha(C: Int64): Boolean;
begin
  Result := AsciiIsUpper(C) or AsciiIsLower(C);
end;

function AsciiIsAscii(C: Int64): Boolean;
begin
  Result := (C >= 0) and (C <= 127);
end;

function AsciiIsBlank(C: Int64): Boolean;
begin
  Result := (C = 9) or (C = 32);
end;

function AsciiIsCntrl(C: Int64): Boolean;
begin
  Result := ((C >= 0) and (C <= 31)) or (C = 127);
end;

function AsciiIsCtrl(C: Int64): Boolean;
begin
  Result := (C >= 0) and (C < 32);
end;

function AsciiIsDigit(C: Int64): Boolean;
begin
  Result := (C >= 48) and (C <= 57);
end;

function AsciiIsGraph(C: Int64): Boolean;
begin
  Result := (C >= 33) and (C <= 126);
end;

function AsciiIsLower(C: Int64): Boolean;
begin
  Result := (C >= 97) and (C <= 122);
end;

function AsciiIsMeta(C: Int64): Boolean;
begin
  Result := C > 127;
end;

function AsciiIsPrint(C: Int64): Boolean;
begin
  Result := (C >= 32) and (C <= 126);
end;

function AsciiIsPunct(C: Int64): Boolean;
begin
  { what can be seen and is neither letter nor digit }
  Result := AsciiIsGraph(C) and not AsciiIsAlnum(C);
end;

function AsciiIsSpace(C: Int64): Boolean;
begin
  Result := ((C >= 9) and (C <= 13)) or (C = 32);
end;

function AsciiIsUpper(C: Int64): Boolean;
begin
  Result := (C >= 65) and (C <= 90);
end;

function AsciiIsXDigit(C: Int64): Boolean;
begin
  Result := AsciiIsDigit(C) or ((C >= 65) and (C <= 70)) or
    ((C >= 97) and (C <= 102));
end;

function AsciiAscii(C: Int64): Int64;
begin
  { take away the highest bit }
  Result := C and $7F;
end;

function AsciiCtrl(C: Int64): Int64;
begin
  { the key together with Ctrl }
  Result := C and $1F;
end;

function AsciiAlt(C: Int64): Int64;
begin
  { the key together with Alt }
  Result := C or $80;
end;

function AsciiUnCtrl(C: Int64): string;
begin
  if C = $7F then
    Result := '^?'
  else if AsciiIsPrint(C and $7F) then
    Result := Chr(C and $7F)
  else
    { for example ^A for 1 }
    Result := '^' + Chr(((C and $7F) or $20) + $20);
  { a "!" stands for the highest bit }
  if (C and $80) <> 0 then
    Result := '!' + Result;
end;

{ _ctoi(): the number of the one character of a str }
function CharToInt(const C: string): Int64;
var
  Cps: PyTypes.TIntArray;
begin
  Cps := PyStr.CodePoints(C);
  if Length(Cps) <> 1 then
    raise EPyTypeError.CreateFmt('ord() expected a character, but string ' +
      'of length %d found', [Length(Cps)]);
  Result := Cps[0];
end;

function CharOfInt(C: Int64): string;
var
  Cps: PyTypes.TIntArray;
begin
  Cps := nil;
  SetLength(Cps, 1);
  Cps[0] := C;
  Result := PyStr.FromCodePoints(Cps);
end;

function AsciiIsAlnum(const C: string): Boolean;
begin
  Result := AsciiIsAlnum(CharToInt(C));
end;

function AsciiIsAlpha(const C: string): Boolean;
begin
  Result := AsciiIsAlpha(CharToInt(C));
end;

function AsciiIsAscii(const C: string): Boolean;
begin
  Result := AsciiIsAscii(CharToInt(C));
end;

function AsciiIsBlank(const C: string): Boolean;
begin
  Result := AsciiIsBlank(CharToInt(C));
end;

function AsciiIsCntrl(const C: string): Boolean;
begin
  Result := AsciiIsCntrl(CharToInt(C));
end;

function AsciiIsCtrl(const C: string): Boolean;
begin
  Result := AsciiIsCtrl(CharToInt(C));
end;

function AsciiIsDigit(const C: string): Boolean;
begin
  Result := AsciiIsDigit(CharToInt(C));
end;

function AsciiIsGraph(const C: string): Boolean;
begin
  Result := AsciiIsGraph(CharToInt(C));
end;

function AsciiIsLower(const C: string): Boolean;
begin
  Result := AsciiIsLower(CharToInt(C));
end;

function AsciiIsMeta(const C: string): Boolean;
begin
  Result := AsciiIsMeta(CharToInt(C));
end;

function AsciiIsPrint(const C: string): Boolean;
begin
  Result := AsciiIsPrint(CharToInt(C));
end;

function AsciiIsPunct(const C: string): Boolean;
begin
  Result := AsciiIsPunct(CharToInt(C));
end;

function AsciiIsSpace(const C: string): Boolean;
begin
  Result := AsciiIsSpace(CharToInt(C));
end;

function AsciiIsUpper(const C: string): Boolean;
begin
  Result := AsciiIsUpper(CharToInt(C));
end;

function AsciiIsXDigit(const C: string): Boolean;
begin
  Result := AsciiIsXDigit(CharToInt(C));
end;

function AsciiAscii(const C: string): string;
begin
  Result := CharOfInt(AsciiAscii(CharToInt(C)));
end;

function AsciiCtrl(const C: string): string;
begin
  Result := CharOfInt(AsciiCtrl(CharToInt(C)));
end;

function AsciiAlt(const C: string): string;
begin
  Result := CharOfInt(AsciiAlt(CharToInt(C)));
end;

function AsciiUnCtrl(const C: string): string;
begin
  Result := AsciiUnCtrl(CharToInt(C));
end;
