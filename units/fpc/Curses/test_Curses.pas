program test_Curses;

{ Console test runner for Curses. Expected values
  from real CPython 3.12 curses (ncurses) probed
  2026-12-14 against the embedded xterm entry. The steps in
  curses_goldens.inc, for the parts that need the library, ran in real
  CPython 3.12 first; src/curses_goldens.py explains them. They run on
  Linux, each script in a process with a terminal of its own.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses
  {$IFDEF LINUX} BaseUnix, Unix, {$ENDIF} SysUtils, Classes, PyTypes,
  PyErrors, StringX, ServerKit, Locale, Curses;
{$I curses_goldens.inc}

var Acc: string;
var PassCount, FailCount: Integer;
var Term2: TTerminfo;
var Term: TTerminfo;
var SVal: string;
var HasVal: Boolean;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function Hex2(V: Integer): string;
const HD: string = '0123456789abcdef';
begin
  Result := HD[(V shr 4) + 1] + HD[(V and 15) + 1];
end;
function BytesReprOfStr(const B: string): string;
var J, V: Integer; Q: Char; HasSq, HasDq: Boolean;
begin
  HasSq := False; HasDq := False;
  for J := 1 to System.Length(B) do
  begin
    if B[J] = Chr(39) then HasSq := True;
    if B[J] = '"' then HasDq := True;
  end;
  if HasSq and (not HasDq) then Q := '"' else Q := Chr(39);
  Result := 'b' + Q;
  for J := 1 to System.Length(B) do
  begin
    V := Byte(B[J]);
    if V = Byte(Q) then Result := Result + '\' + Q
    else if V = 92 then Result := Result + '\\'
    else if V = 10 then Result := Result + '\n'
    else if V = 13 then Result := Result + '\r'
    else if V = 9 then Result := Result + '\t'
    else if (V >= 32) and (V < 127) then Result := Result + Chr(V)
    else Result := Result + '\x' + Hex2(V);
  end;
  Result := Result + Q;
end;
function FirstTermName: string;
var P: Integer;
begin
  P := Pos('|', Term.Names);
  if P > 0 then
    Result := Copy(Term.Names, 1, P - 1)
  else
    Result := Term.Names;
end;
function ErrCat(E: Exception): string;
begin
  if E is ECursesError then Result := 'error ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
procedure Chk(const Got, Exp: string);
begin
  if Got <> Exp then
  begin
    Inc(FailCount);
    WriteLn('FAIL');
    WriteLn(' exp=[', Exp, ']');
    WriteLn(' got=[', Got, ']');
  end
  else
    Inc(PassCount);
end;


{ ---- what needs the library ---- }

type
  TNamed = record
    Name: string;
    Obj: TObject;
  end;

var
  Named: array of TNamed;
  Master: LongInt = -1;
  WrapText: string;

function Lookup(const Name: string): TObject;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Named) do
    if Named[I].Name = Name then
      Result := Named[I].Obj;
  if Result = nil then
    raise Exception.Create('nothing named ' + Name);
end;

procedure Keep(const Name: string; Obj: TObject);
var
  I: Integer;
begin
  for I := High(Named) downto 0 do
    if Named[I].Name = Name then
    begin
      Named[I].Obj.Free;
      Delete(Named, I, 1);
    end;
  if Obj = nil then
    Exit;
  SetLength(Named, Length(Named) + 1);
  Named[High(Named)].Name := Name;
  Named[High(Named)].Obj := Obj;
end;

{ the module's variables }
function Variable(const Name: string): Int64;
begin
  case Name of
    'LINES': Result := LINES;
    'COLS': Result := COLS;
    'COLORS': Result := COLORS;
    'COLOR_PAIRS': Result := COLOR_PAIRS;
    'A_BOLD': Result := A_BOLD;
    'ACS_ULCORNER': Result := ACS_ULCORNER;
    'ACS_LLCORNER': Result := ACS_LLCORNER;
    'ACS_URCORNER': Result := ACS_URCORNER;
    'ACS_LRCORNER': Result := ACS_LRCORNER;
    'ACS_LTEE': Result := ACS_LTEE;
    'ACS_RTEE': Result := ACS_RTEE;
    'ACS_BTEE': Result := ACS_BTEE;
    'ACS_TTEE': Result := ACS_TTEE;
    'ACS_HLINE': Result := ACS_HLINE;
    'ACS_VLINE': Result := ACS_VLINE;
    'ACS_PLUS': Result := ACS_PLUS;
    'ACS_S1': Result := ACS_S1;
    'ACS_S3': Result := ACS_S3;
    'ACS_S7': Result := ACS_S7;
    'ACS_S9': Result := ACS_S9;
    'ACS_DIAMOND': Result := ACS_DIAMOND;
    'ACS_CKBOARD': Result := ACS_CKBOARD;
    'ACS_DEGREE': Result := ACS_DEGREE;
    'ACS_PLMINUS': Result := ACS_PLMINUS;
    'ACS_BULLET': Result := ACS_BULLET;
    'ACS_LARROW': Result := ACS_LARROW;
    'ACS_RARROW': Result := ACS_RARROW;
    'ACS_DARROW': Result := ACS_DARROW;
    'ACS_UARROW': Result := ACS_UARROW;
    'ACS_BOARD': Result := ACS_BOARD;
    'ACS_LANTERN': Result := ACS_LANTERN;
    'ACS_BLOCK': Result := ACS_BLOCK;
    'ACS_LEQUAL': Result := ACS_LEQUAL;
    'ACS_GEQUAL': Result := ACS_GEQUAL;
    'ACS_PI': Result := ACS_PI;
    'ACS_NEQUAL': Result := ACS_NEQUAL;
    'ACS_STERLING': Result := ACS_STERLING;
    'ACS_BSSB': Result := ACS_BSSB;
    'ACS_SSBB': Result := ACS_SSBB;
    'ACS_BBSS': Result := ACS_BBSS;
    'ACS_SBBS': Result := ACS_SBBS;
    'ACS_SBSS': Result := ACS_SBSS;
    'ACS_SSSB': Result := ACS_SSSB;
    'ACS_SSBS': Result := ACS_SSBS;
    'ACS_BSSS': Result := ACS_BSSS;
    'ACS_BSBS': Result := ACS_BSBS;
    'ACS_SBSB': Result := ACS_SBSB;
    'ACS_SSSS': Result := ACS_SSSS;
  else
    raise Exception.Create('unknown variable ' + Name);
  end;
end;

{ numbers and variables with + between them }
function Number(const S: string): Int64;
var
  Part: string;
begin
  Result := 0;
  for Part in S.Split(['+']) do
    if (Part <> '') and (Part[1] in ['A'..'Z']) then
      Result := Result + Variable(Part)
    else
      Result := Result + StrToInt64(Part);
end;

{ an argument of a step }
function Value(const S: string): TCursesArg;
begin
  if Copy(S, 1, 1) = '''' then
    Result := Copy(S, 2, MaxInt)
  else if Copy(S, 1, 1) = '"' then
    Result := CursesBytes(Copy(S, 2, MaxInt))
  else
    Result := Number(S);
end;

{ ---- results as Python writes them ---- }

function BoolText(B: Boolean): string;
begin
  Result := KitBool(B);
end;

function PairText(Y, X: Integer): string;
begin
  Result := '(' + IntToStr(Y) + ', ' + IntToStr(X) + ')';
end;

function WideText(const Key: TCursesArg): string;
begin
  if Key.Kind = caInt then
    Result := IntToStr(Key.Number)
  else
    Result := PythonReprStr(Key.Text);
end;

function PanelText(P: TCursesPanel): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Named) do
    if Named[I].Obj = P then
      Result := '@' + Named[I].Name;
end;

{ ---- methods ---- }

function ShotOf(W: TCursesWindow): string;
var
  Y, X, Rows, Cols2, I: Integer;
  Row: string;
  Lines2: TStringArray;
begin
  W.GetYx(Y, X);
  W.GetMaxYx(Rows, Cols2);
  Lines2 := nil;
  SetLength(Lines2, Rows);
  for I := 0 to Rows - 1 do
  begin
    Row := W.InStr(I, 0);
    while (Row <> '') and (Row[Length(Row)] = ' ') do
      SetLength(Row, Length(Row) - 1);
    Lines2[I] := Row;
  end;
  W.Move(Y, X);
  while (Length(Lines2) > 1) and (Trim(Lines2[High(Lines2)]) = '') do
    SetLength(Lines2, Length(Lines2) - 1);
  Result := '';
  for Row in Lines2 do
    Result := Result + Row + '|'#10;
  Result := PythonReprStr(Result);
end;

function CellsOf(W: TCursesWindow; Y, X, N: Integer): string;
var
  Row, Col, I: Integer;
begin
  W.GetYx(Row, Col);
  Result := '';
  for I := 0 to N - 1 do
    Result := Result + ' ' + LowerCase(IntToHex(W.InCh(Y, X + I), 1));
  W.Move(Row, Col);
  Result := PythonReprStr(Copy(Result, 2, MaxInt));
end;

{ methods with a character or string: addch(y, x, ch, attr) and others. N is
  the number of arguments without a place and attributes. }
function WindowText(W: TCursesWindow; const Verb: string;
  const A: TStringArray; N: Integer): Boolean;
var
  Ch: TCursesArg;
  Y, X, Count: Integer;
  Attr: Int64;
  Place, HasAttr: Boolean;
  First: Integer;
begin
  Result := True;
  Place := Length(A) >= N + 2;
  HasAttr := Odd(Length(A) - N);
  Y := 0;
  X := 0;
  First := 0;
  if Place then
  begin
    Y := StrToInt(A[0]);
    X := StrToInt(A[1]);
    First := 2;
  end;
  Ch := Value(A[First]);
  Count := 0;
  if N = 2 then
    Count := StrToInt(A[First + 1]);
  Attr := 0;
  if HasAttr then
    Attr := Number(A[High(A)]);
  case Verb of
    'addch':
      if Place and HasAttr then W.AddCh(Y, X, Ch, Attr)
      else if Place then W.AddCh(Y, X, Ch)
      else if HasAttr then W.AddCh(Ch, Attr)
      else W.AddCh(Ch);
    'insch':
      if Place and HasAttr then W.InsCh(Y, X, Ch, Attr)
      else if Place then W.InsCh(Y, X, Ch)
      else if HasAttr then W.InsCh(Ch, Attr)
      else W.InsCh(Ch);
    'addstr':
      if Place and HasAttr then W.AddStr(Y, X, Ch, Attr)
      else if Place then W.AddStr(Y, X, Ch)
      else if HasAttr then W.AddStr(Ch, Attr)
      else W.AddStr(Ch);
    'insstr':
      if Place and HasAttr then W.InsStr(Y, X, Ch, Attr)
      else if Place then W.InsStr(Y, X, Ch)
      else if HasAttr then W.InsStr(Ch, Attr)
      else W.InsStr(Ch);
    'addnstr':
      if Place and HasAttr then W.AddNStr(Y, X, Ch, Count, Attr)
      else if Place then W.AddNStr(Y, X, Ch, Count)
      else if HasAttr then W.AddNStr(Ch, Count, Attr)
      else W.AddNStr(Ch, Count);
    'insnstr':
      if Place and HasAttr then W.InsNStr(Y, X, Ch, Count, Attr)
      else if Place then W.InsNStr(Y, X, Ch, Count)
      else if HasAttr then W.InsNStr(Ch, Count, Attr)
      else W.InsNStr(Ch, Count);
    'hline':
      if Place and HasAttr then W.HLine(Y, X, Ch, Count, Attr)
      else if Place then W.HLine(Y, X, Ch, Count)
      else if HasAttr then W.HLine(Ch, Count, Attr)
      else W.HLine(Ch, Count);
    'vline':
      if Place and HasAttr then W.VLine(Y, X, Ch, Count, Attr)
      else if Place then W.VLine(Y, X, Ch, Count)
      else if HasAttr then W.VLine(Ch, Count, Attr)
      else W.VLine(Ch, Count);
    'echochar': W.EchoChar(Ch, Attr);
    'bkgd': W.Bkgd(Ch, Attr);
    'bkgdset': W.BkgdSet(Ch, Attr);
  else
    Result := False;
  end;
end;

{ Made is a new window }
function WindowStep(W: TCursesWindow; const Verb: string;
  const A: TStringArray; out Made: TObject): string;
var
  N: array[0..8] of Int64;
  I, Y, X, Count: Integer;
  C: array[0..7] of TCursesArg;

  function I0(K: Integer): Integer;
  begin
    Result := N[K];
  end;

  function Flag: Boolean;
  begin
    Result := N[0] <> 0;
  end;

begin
  Result := '';
  Made := nil;
  Count := Length(A);
  case Verb of
    'addch', 'insch', 'addstr', 'insstr', 'echochar', 'bkgd', 'bkgdset':
      begin
        WindowText(W, Verb, A, 1);
        Exit;
      end;
    'addnstr', 'insnstr', 'hline', 'vline':
      begin
        WindowText(W, Verb, A, 2);
        Exit;
      end;
    'border', 'box':
      begin
        for I := 0 to 7 do
          C[I] := 0;
        for I := 0 to High(A) do
          C[I] := Value(A[I]);
        if (Verb = 'box') and (Count = 0) then
          W.Box
        else if Verb = 'box' then
          W.Box(C[0], C[1])
        else if Count = 0 then
          W.Border
        else
          W.Border(C[0], C[1], C[2], C[3], C[4], C[5], C[6], C[7]);
        Exit;
      end;
    'overlay', 'overwrite':
      begin
        for I := 1 to High(A) do
          N[I] := Number(A[I]);
        Made := Lookup(Copy(A[0], 2, 10));
        if (Verb = 'overlay') and (Count = 1) then
          W.Overlay(TCursesWindow(Made))
        else if Verb = 'overlay' then
          W.Overlay(TCursesWindow(Made), I0(1), I0(2), I0(3), I0(4), I0(5),
            I0(6))
        else if Count = 1 then
          W.Overwrite(TCursesWindow(Made))
        else
          W.Overwrite(TCursesWindow(Made), I0(1), I0(2), I0(3), I0(4),
            I0(5), I0(6));
        Made := nil;
        Exit;
      end;
    'set_encoding':
      begin
        W.Encoding := A[0];
        Exit;
      end;
  end;
  for I := 0 to High(N) do
    N[I] := 0;
  for I := 0 to High(A) do
    N[I] := Number(A[I]);
  case Verb of
    'shot': Result := ShotOf(W);
    'cells': Result := CellsOf(W, I0(0), I0(1), I0(2));
    'encoding': Result := PythonReprStr(W.Encoding);
    'attroff': W.AttrOff(N[0]);
    'attron': W.AttrOn(N[0]);
    'attrset': W.AttrSet(N[0]);
    'chgat':
      case Count of
        1: W.ChgAt(N[0]);
        2: W.ChgAt(I0(0), N[1]);
        3: W.ChgAt(I0(0), I0(1), N[2]);
      else
        W.ChgAt(I0(0), I0(1), I0(2), N[3]);
      end;
    'clear': W.Clear;
    'clearok': W.ClearOk(Flag);
    'clrtobot': W.ClrToBot;
    'clrtoeol': W.ClrToEol;
    'cursyncup': W.CurSyncUp;
    'delch':
      if Count = 0 then W.DelCh else W.DelCh(I0(0), I0(1));
    'deleteln': W.DeleteLn;
    'derwin':
      if Count = 2 then Made := W.DerWin(I0(0), I0(1))
      else Made := W.DerWin(I0(0), I0(1), I0(2), I0(3));
    'subwin':
      if Count = 2 then Made := W.SubWin(I0(0), I0(1))
      else Made := W.SubWin(I0(0), I0(1), I0(2), I0(3));
    'subpad':
      if Count = 2 then Made := W.SubPad(I0(0), I0(1))
      else Made := W.SubPad(I0(0), I0(1), I0(2), I0(3));
    'enclose': Result := BoolText(W.Enclose(I0(0), I0(1)));
    'erase': W.Erase;
    'getbegyx', 'getmaxyx', 'getparyx', 'getyx':
      begin
        case Verb of
          'getbegyx': W.GetBegYx(Y, X);
          'getmaxyx': W.GetMaxYx(Y, X);
          'getparyx': W.GetParYx(Y, X);
        else
          W.GetYx(Y, X);
        end;
        Result := PairText(Y, X);
      end;
    'getbkgd': Result := IntToStr(W.GetBkgd);
    'getch':
      if Count = 0 then Result := IntToStr(W.GetCh)
      else Result := IntToStr(W.GetCh(I0(0), I0(1)));
    'getkey':
      if Count = 0 then Result := PythonReprStr(W.GetKey)
      else Result := PythonReprStr(W.GetKey(I0(0), I0(1)));
    'get_wch':
      if Count = 0 then Result := WideText(W.GetWch)
      else Result := WideText(W.GetWch(I0(0), I0(1)));
    'getstr':
      case Count of
        0: Result := PythonReprBytes(W.GetStr);
        1: Result := PythonReprBytes(W.GetStr(I0(0)));
        2: Result := PythonReprBytes(W.GetStr(I0(0), I0(1)));
      else
        Result := PythonReprBytes(W.GetStr(I0(0), I0(1), I0(2)));
      end;
    'instr':
      case Count of
        0: Result := PythonReprBytes(W.InStr);
        1: Result := PythonReprBytes(W.InStr(I0(0)));
        2: Result := PythonReprBytes(W.InStr(I0(0), I0(1)));
      else
        Result := PythonReprBytes(W.InStr(I0(0), I0(1), I0(2)));
      end;
    'idcok': W.IdcOk(Flag);
    'idlok': W.IdlOk(Flag);
    'immedok': W.ImmedOk(Flag);
    'insdelln': W.InsDelLn(I0(0));
    'insertln': W.InsertLn;
    'is_linetouched': Result := BoolText(W.IsLineTouched(I0(0)));
    'is_wintouched': Result := BoolText(W.IsWinTouched);
    'keypad': W.Keypad(Flag);
    'leaveok': W.LeaveOk(Flag);
    'move': W.Move(I0(0), I0(1));
    'mvderwin': W.MvDerWin(I0(0), I0(1));
    'mvwin': W.MvWin(I0(0), I0(1));
    'nodelay': W.NoDelay(Flag);
    'notimeout': W.NoTimeout(Flag);
    'noutrefresh':
      if Count = 0 then W.NoutRefresh
      else W.NoutRefresh(I0(0), I0(1), I0(2), I0(3), I0(4), I0(5));
    'redrawln': W.RedrawLn(I0(0), I0(1));
    'redrawwin': W.RedrawWin;
    'refresh':
      if Count = 0 then W.Refresh
      else W.Refresh(I0(0), I0(1), I0(2), I0(3), I0(4), I0(5));
    'resize': W.Resize(I0(0), I0(1));
    'scroll':
      if Count = 0 then W.Scroll else W.Scroll(I0(0));
    'scrollok': W.ScrollOk(Flag);
    'setscrreg': W.SetScrReg(I0(0), I0(1));
    'standend': W.StandEnd;
    'standout': W.StandOut;
    'syncdown': W.SyncDown;
    'syncok': W.SyncOk(Flag);
    'syncup': W.SyncUp;
    'timeout': W.Timeout(I0(0));
    'touchline':
      if Count = 2 then W.TouchLine(I0(0), I0(1))
      else W.TouchLine(I0(0), I0(1), N[2] <> 0);
    'touchwin': W.TouchWin;
    'untouchwin': W.UntouchWin;
  else
    Result := 'unknown method';
  end;
end;

function PanelStep(P: TCursesPanel; const Verb: string;
  const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  case Verb of
    'above': Result := PanelText(P.Above);
    'below': Result := PanelText(P.Below);
    'bottom': P.Bottom;
    'hidden': Result := BoolText(P.Hidden);
    'hide': P.Hide;
    'move': P.Move(StrToInt(A[0]), StrToInt(A[1]));
    'replace': P.Replace(Lookup(Copy(A[0], 2, 10)) as TCursesWindow);
    'show': P.Show;
    'top': P.Top;
    'userptr': P.UserPtr;
    'window':
      for I := 0 to High(Named) do
        if Named[I].Obj = P.Window then
          Result := '@' + Named[I].Name;
  else
    Result := 'unknown method';
  end;
end;

function TextboxStep(T: TTextbox; const Verb: string;
  const A: TStringArray): string;
begin
  Result := '';
  case Verb of
    'do_command': Result := IntToStr(Ord(T.DoCommand(StrToInt(A[0]))));
    'edit': Result := PythonReprStr(T.Edit);
    'gather': Result := PythonReprStr(T.Gather);
    'insert_mode': T.InsertMode := A[0] <> '0';
    'stripspaces': T.StripSpaces := A[0] <> '0';
    'lastcmd':
      if T.LastCmd >= 0 then
        Result := IntToStr(T.LastCmd);
  else
    Result := 'unknown method';
  end;
end;

{ ---- functions ---- }

procedure Wrapped(StdScr: TCursesWindow);
begin
  StdScr.AddStr(0, 0, 'wrapped');
  WrapText := '((' + PythonReprBytes(StdScr.InStr(0, 0, 7)) + ', ' +
    IntToStr(StdScr.GetCh) + '), 5, ';
  if Named <> nil then
    raise EPyValueError.Create(Named[0].Name);
end;

function DoWrap(const Text: string): string;
begin
  if Text <> '' then
    Keep(Text, TObject.Create);
  try
    Wrapper(@Wrapped);
  finally
    if Text <> '' then
      Keep(Text, nil);
  end;
  Result := WrapText + BoolText(IsEndWin) + ')';
end;

function CopyOf(W: TCursesWindow): TCursesWindow;
var
  S: TMemoryStream;
begin
  S := TMemoryStream.Create;
  try
    W.PutWin(S);
    S.Position := 0;
    Result := GetWin(S);
  finally
    S.Free;
  end;
end;

procedure DoType(const Text: string);
begin
  {$IFDEF UNIX}
  if FpWrite(Master, PChar(Text)^, Length(Text)) <> Length(Text) then
    raise Exception.Create('cannot type');
  {$ENDIF}
end;

{ with a str instead of a number }
function AsciiText(const Name, C: string): string;
begin
  case Name of
    'isalnum': Result := KitBool(AsciiIsAlnum(C));
    'isalpha': Result := KitBool(AsciiIsAlpha(C));
    'isascii': Result := KitBool(AsciiIsAscii(C));
    'isblank': Result := KitBool(AsciiIsBlank(C));
    'iscntrl': Result := KitBool(AsciiIsCntrl(C));
    'isctrl': Result := KitBool(AsciiIsCtrl(C));
    'isdigit': Result := KitBool(AsciiIsDigit(C));
    'isgraph': Result := KitBool(AsciiIsGraph(C));
    'islower': Result := KitBool(AsciiIsLower(C));
    'ismeta': Result := KitBool(AsciiIsMeta(C));
    'isprint': Result := KitBool(AsciiIsPrint(C));
    'ispunct': Result := KitBool(AsciiIsPunct(C));
    'isspace': Result := KitBool(AsciiIsSpace(C));
    'isupper': Result := KitBool(AsciiIsUpper(C));
    'isxdigit': Result := KitBool(AsciiIsXDigit(C));
    'ascii': Result := PythonReprStr(AsciiAscii(C));
    'ctrl': Result := PythonReprStr(AsciiCtrl(C));
    'alt': Result := PythonReprStr(AsciiAlt(C));
    'unctrl': Result := PythonReprStr(AsciiUnCtrl(C));
  else
    Result := '?';
  end;
end;

{ the keys that the emulation of has_key() finds }
function EmulatedKeys: string;
var
  I: Integer;
begin
  Result := '';
  for I := -1 to 699 do
    if HasKeyEmulated(I) then
      Result := Result + ' ' + IntToStr(I);
  Result := PythonReprStr(Copy(Result, 2, MaxInt));
end;

function CharBytes(C: Char): string;
begin
  Result := PythonReprBytes(C);
end;

function FunctionStep(const Verb: string; const A: TStringArray;
  out Made: TObject): string;
var
  N: array[0..9] of Int64;
  I, X, Y, Z: Integer;
  Text, S: string;
  M: TMouseEvent;
  Avail, Old: LongWord;

  function I0(K: Integer): Integer;
  begin
    Result := N[K];
  end;

  function Flag: Boolean;
  begin
    Result := (A = nil) or (N[0] <> 0);
  end;

begin
  Result := '';
  Made := nil;
  Text := KitArg(A, 0);
  { the functions with a text or an object }
  case Verb of
    'type': DoType(Text);
    'get': Result := IntToStr(Variable(Text));
    'ascii_text': Result := AsciiText(Text, KitArg(A, 1));
    'wrap': Result := DoWrap(Text);
    'copy': Made := CopyOf(Lookup(Copy(Text, 2, 10)) as TCursesWindow);
    'del': Keep(Text, nil);
    'setupterm':
      if A = nil then SetupTerm else SetupTerm(Copy(Text, 2, MaxInt));
    'tigetflag': Result := IntToStr(TigetFlag(Copy(Text, 2, MaxInt)));
    'tigetnum': Result := IntToStr(TigetNum(Copy(Text, 2, MaxInt)));
    'tigetstr':
      if TigetStr(Copy(Text, 2, MaxInt), S) then
        Result := PythonReprBytes(S);
    'putp': PutP(Copy(Text, 2, MaxInt));
    'unctrl': Result := PythonReprBytes(UnCtrl(Value(Text)));
    'ungetch': UngetCh(Value(Text));
    'unget_wch': UngetWch(Value(Text));
    'new_panel':
      Made := NewPanel(Lookup(Copy(Text, 2, 10)) as TCursesWindow);
    'textbox':
      Made := TTextbox.Create(Lookup(Copy(Text, 2, 10)) as TCursesWindow,
        Length(A) > 1);
    'rectangle':
      TextRectangle(Lookup(Copy(Text, 2, 10)) as TCursesWindow,
        StrToInt(A[1]), StrToInt(A[2]), StrToInt(A[3]), StrToInt(A[4]));
    'tparm':
      begin
        for I := 0 to High(N) do
          N[I] := Number(KitArg(A, I + 1, '0'));
        Result := PythonReprBytes(TParm(Copy(Text, 2, MaxInt), I0(0), I0(1),
          I0(2), I0(3), I0(4), I0(5), I0(6), I0(7), I0(8)));
      end;
  else
    for I := 0 to High(N) do
      N[I] := Number(KitArg(A, I, '0'));
    case Verb of
      'initscr': Made := InitScr;
      'endwin': EndWin;
      'newwin':
        if Length(A) = 2 then Made := NewWin(I0(0), I0(1))
        else Made := NewWin(I0(0), I0(1), I0(2), I0(3));
      'newpad': Made := NewPad(I0(0), I0(1));
      'baudrate': Result := IntToStr(BaudRate);
      'beep': Curses.Beep;
      'can_change_color': Result := BoolText(CanChangeColor);
      'cbreak': CBreak(Flag);
      'color_content':
        begin
          ColorContent(I0(0), X, Y, Z);
          Result := '(' + IntToStr(X) + ', ' + IntToStr(Y) + ', ' +
            IntToStr(Z) + ')';
        end;
      'color_pair': Result := IntToStr(ColorPair(I0(0)));
      'curs_set': Result := IntToStr(CursSet(I0(0)));
      'def_prog_mode': DefProgMode;
      'def_shell_mode': DefShellMode;
      'delay_output': DelayOutput(I0(0));
      'doupdate': DoUpdate;
      'echo': Echo(Flag);
      'erasechar': Result := CharBytes(EraseChar);
      'filter': Filter;
      'flash': Flash;
      'flushinp': FlushInp;
      'get_escdelay': Result := IntToStr(GetEscDelay);
      'getmouse':
        begin
          M := GetMouse;
          Result := '(' + IntToStr(M.Id) + ', ' + IntToStr(M.X) + ', ' +
            IntToStr(M.Y) + ', ' + IntToStr(M.Z) + ', ' +
            IntToStr(M.BState) + ')';
        end;
      'getsyx':
        begin
          GetSyx(Y, X);
          Result := PairText(Y, X);
        end;
      'get_tabsize': Result := IntToStr(GetTabSize);
      'halfdelay': HalfDelay(N[0]);
      'has_colors': Result := BoolText(HasColors);
      'has_extended_color_support':
        Result := BoolText(HasExtendedColorSupport);
      'has_ic': Result := BoolText(HasIc);
      'has_il': Result := BoolText(HasIl);
      'has_key': Result := BoolText(HasKey(I0(0)));
      'has_keys': Result := EmulatedKeys;
      'has_key_emulated': Result := BoolText(HasKeyEmulated(I0(0)));
      'init_color': InitColor(I0(0), I0(1), I0(2), I0(3));
      'init_pair': InitPair(I0(0), I0(1), I0(2));
      'intrflush': IntrFlush(Flag);
      'isendwin': Result := BoolText(IsEndWin);
      'is_term_resized':
        Result := BoolText(IsTermResized(I0(0), I0(1)));
      'keyname': Result := PythonReprBytes(KeyName(I0(0)));
      'killchar': Result := CharBytes(KillChar);
      'longname': Result := PythonReprBytes(LongName);
      'meta': Meta(Flag);
      'mouseinterval': MouseInterval(I0(0));
      'mousemask':
        begin
          MouseMask(N[0], Avail, Old);
          Result := '(' + IntToStr(Avail) + ', ' + IntToStr(Old) + ')';
        end;
      'napms': Result := IntToStr(NapMs(I0(0)));
      'nl': Nl(Flag);
      'nocbreak': NoCBreak;
      'noecho': NoEcho;
      'nonl': NoNl;
      'noqiflush': NoQiFlush;
      'noraw': NoRaw;
      'pair_content':
        begin
          PairContent(I0(0), X, Y);
          Result := PairText(X, Y);
        end;
      'pair_number': Result := IntToStr(PairNumber(N[0]));
      'qiflush': QiFlush(Flag);
      'raw': Raw(Flag);
      'reset_prog_mode': ResetProgMode;
      'reset_shell_mode': ResetShellMode;
      'resetty': ResetTty;
      'resizeterm': ResizeTerm(N[0], N[1]);
      'resize_term': ResizeTermOnly(N[0], N[1]);
      'savetty': SaveTty;
      'set_escdelay': SetEscDelay(I0(0));
      'set_tabsize': SetTabSize(I0(0));
      'setsyx': SetSyx(I0(0), I0(1));
      'start_color': StartColor;
      'termattrs': Result := IntToStr(TermAttrs);
      'termname': Result := PythonReprBytes(TermName);
      'typeahead': TypeAhead(I0(0));
      'ungetmouse': UngetMouse(I0(0), I0(1), I0(2), I0(3), N[4]);
      'update_lines_cols': UpdateLinesCols;
      'use_default_colors': UseDefaultColors;
      'use_env': UseEnv(Flag);
      'top_panel': Result := PanelText(TopPanel);
      'bottom_panel': Result := PanelText(BottomPanel);
      'update_panels': UpdatePanels;
    else
      Result := 'unknown function';
    end;
  end;
end;

function LibraryStep(const Step: string; const A: TStringArray): string;
var
  Verb, New: string;
  Obj, Made: TObject;
  P: Integer;
begin
  Verb := Step;
  P := Pos('=', Verb);
  New := Copy(Verb, 1, P - 1);
  Delete(Verb, 1, P);
  P := Pos('.', Verb);
  Made := nil;
  if P = 0 then
    Result := FunctionStep(Verb, A, Made)
  else
  begin
    Obj := Lookup(Copy(Verb, 1, P - 1));
    Delete(Verb, 1, P);
    if Obj is TCursesWindow then
      Result := WindowStep(TCursesWindow(Obj), Verb, A, Made)
    else if Obj is TCursesPanel then
      Result := PanelStep(TCursesPanel(Obj), Verb, A)
    else
      Result := TextboxStep(Obj as TTextbox, Verb, A);
  end;
  if New <> '' then
    Keep(New, Made)
  else if Made <> nil then
  begin
    Result := '<window>';
    Made.Free;
  end;
end;

function LibraryError(E: Exception): string;
begin
  Result := '';
  if (E is ECursesError) or (E is ECursesPanelError) then
    Result := 'error: ' + E.Message;
end;

procedure Compare(const Title, Step, Want, Got: string);
begin
  if Got = Want then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL ', Title, ': ', Step);
    WriteLn('  got:  ', Got);
    WriteLn('  want: ', Want);
  end;
end;

function AsciiStep(const Name: string): string;
var
  I: Integer;

  function One: string;
  begin
    case Name of
      'isalnum': Result := KitBool(AsciiIsAlnum(I));
      'isalpha': Result := KitBool(AsciiIsAlpha(I));
      'isascii': Result := KitBool(AsciiIsAscii(I));
      'isblank': Result := KitBool(AsciiIsBlank(I));
      'iscntrl': Result := KitBool(AsciiIsCntrl(I));
      'isctrl': Result := KitBool(AsciiIsCtrl(I));
      'isdigit': Result := KitBool(AsciiIsDigit(I));
      'isgraph': Result := KitBool(AsciiIsGraph(I));
      'islower': Result := KitBool(AsciiIsLower(I));
      'ismeta': Result := KitBool(AsciiIsMeta(I));
      'isprint': Result := KitBool(AsciiIsPrint(I));
      'ispunct': Result := KitBool(AsciiIsPunct(I));
      'isspace': Result := KitBool(AsciiIsSpace(I));
      'isupper': Result := KitBool(AsciiIsUpper(I));
      'isxdigit': Result := KitBool(AsciiIsXDigit(I));
      'ascii': Result := IntToStr(AsciiAscii(I));
      'ctrl': Result := IntToStr(AsciiCtrl(I));
      'alt': Result := IntToStr(AsciiAlt(I));
      'unctrl': Result := AsciiUnCtrl(I);
    else
      Result := '?';
    end;
  end;

begin
  Result := '';
  for I := -1 to 299 do
    Result := Result + ' ' + One;
  Result := PythonReprStr(Copy(Result, 2, MaxInt));
end;

procedure TestAscii;
var
  I: Integer;
begin
  for I := 0 to High(STEPS) do
    if Copy(STEPS[I].C, 1, 11) = 'ascii_text|' then
      Compare('ASCII', STEPS[I].C, STEPS[I].R,
        KitRunStep(STEPS[I].C, @LibraryStep, @LibraryError))
    else
    if Copy(STEPS[I].C, 1, 6) = 'ascii|' then
      Compare('ASCII', STEPS[I].C, STEPS[I].R,
        AsciiStep(Copy(STEPS[I].C, 7, 100)));
end;

{$IFDEF LINUX}
function c_setenv(Name, Text: PChar; Overwrite: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';
function c_unsetenv(Name: PChar): LongInt; cdecl;
  external 'c' name 'unsetenv';

procedure SendText(Fd: LongInt; const S: string);
var
  N: LongInt;
begin
  N := Length(S);
  FpWrite(Fd, N, SizeOf(N));
  if N > 0 then
    FpWrite(Fd, S[1], N);
end;

{ the process of a script: runs the steps and sends the answers }
procedure RunChild(First, Last: Integer; const Term, Dir: string;
  Slave, Dest: LongInt);
var
  Size: array[0..3] of Word;
  I: Integer;
begin
  FpSetsid;
  FpIOCtl(Slave, $540E { TIOCSCTTY }, nil);
  Size[0] := 24;
  Size[1] := 80;
  Size[2] := 0;
  Size[3] := 0;
  FpIOCtl(Slave, $5414 { TIOCSWINSZ }, @Size);
  for I := 0 to 2 do
    FpDup2(Slave, I);
  c_setenv('TERM', PChar(Term), 1);
  c_setenv('TERMINFO', PChar(Dir), 1);
  c_setenv('LC_ALL', 'C.UTF-8', 1);
  c_unsetenv('LINES');
  c_unsetenv('COLUMNS');
  c_unsetenv('ESCDELAY');
  c_unsetenv('NCURSES_NO_UTF8_ACS');
  { as Python does at its start }
  SetLocale(LC_CTYPE, '');
  for I := First to Last do
    SendText(Dest, KitRunStep(STEPS[I].C, @LibraryStep, @LibraryError));
end;

function OpenTerminal(out Slave: LongInt): LongInt;
var
  Unlock, Number: LongInt;
begin
  Result := FpOpen('/dev/ptmx', O_RDWR or O_NOCTTY);
  Unlock := 0;
  FpIOCtl(Result, $40045431 { TIOCSPTLCK }, @Unlock);
  Number := 0;
  FpIOCtl(Result, $80045430 { TIOCGPTN },
    @Number);
  Slave := FpOpen('/dev/pts/' + IntToStr(Number), O_RDWR or O_NOCTTY);
end;

procedure RunScript(First, Last: Integer; const Title, Term, Dir: string);
var
  Slave, Count, Used: LongInt;
  Pipes: TFilDes;
  Pid: TPid;
  Status: cint;
  Fds: array[0..1] of TPollFd;
  Buf: array[0..4095] of Char;
  Data, Got: string;
  I: Integer;
begin
  Master := OpenTerminal(Slave);
  if (Master < 0) or (Slave < 0) then
  begin
    Compare(Title, 'a terminal', 'opened', 'none');
    Exit;
  end;
  FpPipe(Pipes);
  Flush(Output);
  Pid := FpFork;
  if Pid = 0 then
  begin
    FpClose(Pipes[0]);
    try
      RunChild(First, Last, Term, Dir, Slave, Pipes[1]);
    except
      FpExit(1);
    end;
    FpExit(0);
  end;
  FpClose(Pipes[1]);
  FpClose(Slave);
  { what the script writes on the terminal is dropped }
  Data := '';
  Fds[0].fd := Pipes[0];
  Fds[0].events := POLLIN;
  Fds[1].fd := Master;
  Fds[1].events := POLLIN;
  while True do
  begin
    Fds[0].revents := 0;
    Fds[1].revents := 0;
    if FpPoll(@Fds[0], 2, 30000) <= 0 then
    begin
      FpKill(Pid, SIGKILL);
      Break;
    end;
    if Fds[1].revents <> 0 then
      if FpRead(Master, Buf, SizeOf(Buf)) <= 0 then
        Fds[1].fd := -1;
    if Fds[0].revents = 0 then
      Continue;
    Count := FpRead(Pipes[0], Buf, SizeOf(Buf));
    if Count <= 0 then
      Break;
    SetString(Got, PChar(@Buf), Count);
    Data := Data + Got;
  end;
  FpClose(Pipes[0]);
  FpClose(Master);
  Status := 0;
  FpWaitPid(Pid, Status, 0);
  Used := 0;
  for I := First to Last do
  begin
    Got := '(the script stopped)';
    if Used + 4 <= Length(Data) then
    begin
      Move(Data[Used + 1], Count, 4);
      Got := Copy(Data, Used + 5, Count);
      Inc(Used, 4 + Count);
    end;
    Compare(Title, STEPS[I].C, STEPS[I].R, Got);
  end;
end;

procedure TestLibrary;
var
  I, First: Integer;
  Dir, Title, Term, Name: string;
  F: TFileStream;
  Major, Minor, Patch: Integer;
begin
  if not CursesAvailable then
  begin
    WriteLn('  skipped: what needs the library, there is no libncursesw');
    Exit;
  end;
  NCursesVersion(Major, Minor, Patch);
  Chk(BoolToStr((Major >= 6) and (Patch > 20000000), 'yes', 'no'), 'yes');
  Dir := GetTempFileName('', 'terms');
  DeleteFile(Dir);
  for I := 0 to High(TERMINFO) do
  begin
    Name := Dir + '/' + TERMINFO[I].C[1];
    ForceDirectories(Name);
    F := TFileStream.Create(Name + '/' + TERMINFO[I].C, fmCreate);
    F.WriteBuffer(TERMINFO[I].R[1], Length(TERMINFO[I].R));
    F.Free;
  end;
  I := 0;
  while I <= High(STEPS) do
  begin
    Title := STEPS[I].R;
    First := I + 1;
    I := First;
    while (I <= High(STEPS)) and (STEPS[I].C <> '') do
      Inc(I);
    Term := 'xterm-256color';
    if Title[Length(Title)] = ')' then
      Term := Copy(Title, Pos('(', Title) + 1,
        Length(Title) - Pos('(', Title) - 1);
    if Copy(Title, 1, 5) <> 'ASCII' then
      RunScript(First, I - 1, Title, Term, Dir);
  end;
  for I := 0 to High(TERMINFO) do
  begin
    DeleteFile(Dir + '/' + TERMINFO[I].C[1] + '/' + TERMINFO[I].C);
    RemoveDir(Dir + '/' + TERMINFO[I].C[1]);
  end;
  RemoveDir(Dir);
end;
{$ELSE}
{ as in Python for Windows, but with a reason }
procedure TestNoLibrary;
begin
  {$IFDEF WINDOWS}
  Chk(BoolToStr(CursesAvailable, 'yes', 'no'), 'no');
  Compare('No library', 'initscr', 'error: there is no curses library',
    KitRunStep('initscr', @LibraryStep, @LibraryError));
  Compare('No library', 'beep', 'error: must call initscr() first',
    KitRunStep('beep', @LibraryStep, @LibraryError));
  Compare('No library', 'tigetnum',
    'error: must call (at least) setupterm() first',
    KitRunStep('tigetnum|''cols', @LibraryStep, @LibraryError));
  {$ENDIF}
end;
{$ENDIF}

{ a chain of conditions, as in setaf of xterm-256color }
procedure TestTParmChain;
const
  NUMBERS: array[0..4] of string = ('0', '1', '15', '16', '255');
var
  Number: string;
begin
  Acc := '';
  for Number in NUMBERS do
    AddLog(Curses.TParm('[%?%p1%{8}%<%t3%p1%d%e%p1%{16}%<%t9%p1%{8}%-%d' +
      '%e38;5;%p1%d%;m', [Number]));
  Chk(Acc, '[30m'#10'[31m'#10'[97m'#10'[38;5;16m'#10'[38;5;255m');
end;

begin
  PassCount := 0;
  FailCount := 0;
  Term := SetupTermFromBytes(StrBytesOf('' + Chr(26) + '' + Chr(1) + '0' + Chr(0) + '&' + Chr(0) + '' + Chr(15) + '' + Chr(0) + '' + Chr(157) + '' + Chr(1) + '' + Chr(16) + '' + Chr(6) + 'xterm|xterm terminal emulator (X Window System)' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + 'P' + Chr(0) + '' + Chr(8) + '' + Chr(0) + '' + Chr(24) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(8) + '' + Chr(0) + '@' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(4) + '' + Chr(0) + '' + Chr(6) + '' + Chr(0) + '' + Chr(8) + '' + Chr(0) + '' + Chr(25) + '' + Chr(0) + '' + Chr(30) + '' + Chr(0) + '&' + Chr(0) + '*' + Chr(0) + '.' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '9' + Chr(0) + 'J' + Chr(0) + 'L' + Chr(0) + 'P' + Chr(0) + 'W' + Chr(0) + '' + Chr(255) + '' + Chr(255) + 'Y' + Chr(0) + 'f' + Chr(0) + '' + Chr(255) + '' + Chr(255) + 'j' + Chr(0) + 'n' + Chr(0) + 'x' + Chr(0) + '|' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(128) + '' + Chr(0) + '' + Chr(132) + '' + Chr(0) + '' + Chr(137) + '' + Chr(0) + '' + Chr(142) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(160) + '' + Chr(0) + '' + Chr(165) + '' + Chr(0) + '' + Chr(170) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(175) + '' + Chr(0) + '' + Chr(180) + '' + Chr(0) + '' + Chr(185) + '' + Chr(0) + '' + Chr(190) + '' + Chr(0) + '' + Chr(199) + '' + Chr(0) + '' + Chr(203) + '' + Chr(0) + '' + Chr(210) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(228) + '' + Chr(0) + '' + Chr(233) + '' + Chr(0) + '' + Chr(239) + '' + Chr(0) + '' + Chr(245) + '' + Chr(0) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(7) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(25) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(29) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(31) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '$' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '(' + Chr(1) + ',' + Chr(1) + '2' + Chr(1) + '6' + Chr(1) + ':' + Chr(1) + '>' + Chr(1) + 'D' + Chr(1) + 'J' + Chr(1) + 'P' + Chr(1) + 'V' + Chr(1) + '' + Chr(92) + '' + Chr(1) + '`' + Chr(1) + '' + Chr(255) + '' + Chr(255) + 'e' + Chr(1) + '' + Chr(255) + '' + Chr(255) + 'i' + Chr(1) + 'n' + Chr(1) + 's' + Chr(1) + 'w' + Chr(1) + '~' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(133) + '' + Chr(1) + '' + Chr(137) + '' + Chr(1) + '' + Chr(145) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(153) + '' + Chr(1) + '' + Chr(162) + '' + Chr(1) + '' + Chr(171) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(174) + '' + Chr(1) + '' + Chr(183) + '' + Chr(1) + '' + Chr(192) + '' + Chr(1) + '' + Chr(201) + '' + Chr(1) + '' + Chr(210) + '' + Chr(1) + '' + Chr(219) + '' + Chr(1) + '' + Chr(228) + '' + Chr(1) + '' + Chr(237) + '' + Chr(1) + '' + Chr(246) + '' + Chr(1) + '' + Chr(255) + '' + Chr(1) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(8) + '' + Chr(2) + '' + Chr(12) + '' + Chr(2) + '' + Chr(17) + '' + Chr(2) + '' + Chr(22) + '' + Chr(2) + '*' + Chr(2) + '-' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '?' + Chr(2) + 'B' + Chr(2) + 'M' + Chr(2) + 'P' + Chr(2) + 'R' + Chr(2) + 'U' + Chr(2) + '' + Chr(178) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(181) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(183) + '' + Chr(2) + '' + Chr(187) + '' + Chr(2) + '' + Chr(191) + '' + Chr(2) + '' + Chr(195) + '' + Chr(2) + '' + Chr(199) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(203) + '' + Chr(2) + '' + Chr(255) + '' + Chr(255) + '' + Chr(0) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(4) + '' + Chr(3) + '' + Chr(10) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(16) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(20) + '' + Chr(3) + '' + Chr(24) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(28) + '' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '#' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '*' + Chr(3) + '1' + Chr(3) + '8' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '?' + Chr(3) + '' + Chr(255) + '' + Chr(255) + 'F' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + 'M' + Chr(3) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + 'T' + Chr(3) + 'Z' + Chr(3) + '`' + Chr(3) + 'g' + Chr(3) + 'n' + Chr(3) + 'u' + Chr(3) + '|' + Chr(3) + '' + Chr(132) + '' + Chr(3) + '' + Chr(140) + '' + Chr(3) + '' + Chr(148) + '' + Chr(3) + '' + Chr(156) + '' + Chr(3) + '' + Chr(164) + '' + Chr(3) + '' + Chr(172) + '' + Chr(3) + '' + Chr(180) + '' + Chr(3) + '' + Chr(188) + '' + Chr(3) + '' + Chr(195) + '' + Chr(3) + '' + Chr(202) + '' + Chr(3) + '' + Chr(209) + '' + Chr(3) + '' + Chr(216) + '' + Chr(3) + '' + Chr(224) + '' + Chr(3) + '' + Chr(232) + '' + Chr(3) + '' + Chr(240) + '' + Chr(3) + '' + Chr(248) + '' + Chr(3) + '' + Chr(0) + '' + Chr(4) + '' + Chr(8) + '' + Chr(4) + '' + Chr(16) + '' + Chr(4) + '' + Chr(24) + '' + Chr(4) + '' + Chr(31) + '' + Chr(4) + '&' + Chr(4) + '-' + Chr(4) + '4' + Chr(4) + '<' + Chr(4) + 'D' + Chr(4) + 'L' + Chr(4) + 'T' + Chr(4) + '' + Chr(92) + '' + Chr(4) + 'd' + Chr(4) + 'l' + Chr(4) + 't' + Chr(4) + '{' + Chr(4) + '' + Chr(130) + '' + Chr(4) + '' + Chr(137) + '' + Chr(4) + '' + Chr(144) + '' + Chr(4) + '' + Chr(152) + '' + Chr(4) + '' + Chr(160) + '' + Chr(4) + '' + Chr(168) + '' + Chr(4) + '' + Chr(176) + '' + Chr(4) + '' + Chr(184) + '' + Chr(4) + '' + Chr(192) + '' + Chr(4) + '' + Chr(200) + '' + Chr(4) + '' + Chr(208) + '' + Chr(4) + '' + Chr(215) + '' + Chr(4) + '' + Chr(222) + '' + Chr(4) + '' + Chr(229) + '' + Chr(4) + '' + Chr(234) + '' + Chr(4) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(241) + '' + Chr(4) + '' + Chr(252) + '' + Chr(4) + '' + Chr(1) + '' + Chr(5) + '' + Chr(20) + '' + Chr(5) + '' + Chr(24) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '!' + Chr(5) + 'g' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(173) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(178) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(184) + '' + Chr(5) + '' + Chr(201) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(219) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(223) + '' + Chr(5) + '' + Chr(233) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(243) + '' + Chr(5) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(255) + '' + Chr(10) + '' + Chr(6) + '' + Chr(13) + '' + Chr(6) + '' + Chr(27) + '[Z' + Chr(0) + '' + Chr(7) + '' + Chr(0) + '' + Chr(13) + '' + Chr(0) + '' + Chr(27) + '[%i%p1%d;%p2%dr' + Chr(0) + '' + Chr(27) + '[3g' + Chr(0) + '' + Chr(27) + '[H' + Chr(27) + '[2J' + Chr(0) + '' + Chr(27) + '[K' + Chr(0) + '' + Chr(27) + '[J' + Chr(0) + '' + Chr(27) + '[%i%p1%dG' + Chr(0) + '' + Chr(27) + '[%i%p1%d;%p2%dH' + Chr(0) + '' + Chr(10) + '' + Chr(0) + '' + Chr(27) + '[H' + Chr(0) + '' + Chr(27) + '[?25l' + Chr(0) + '' + Chr(8) + '' + Chr(0) + '' + Chr(27) + '[?12l' + Chr(27) + '[?25h' + Chr(0) + '' + Chr(27) + '[C' + Chr(0) + '' + Chr(27) + '[A' + Chr(0) + '' + Chr(27) + '[?12;25h' + Chr(0) + '' + Chr(27) + '[P' + Chr(0) + '' + Chr(27) + '[M' + Chr(0) + '' + Chr(27) + '(0' + Chr(0) + '' + Chr(27) + '[5m' + Chr(0) + '' + Chr(27) + '[1m' + Chr(0) + '' + Chr(27) + '[?1049h' + Chr(27) + '[22;0;0t' + Chr(0) + '' + Chr(27) + '[2m' + Chr(0) + '' + Chr(27) + '[4h' + Chr(0) + '' + Chr(27) + '[8m' + Chr(0) + '' + Chr(27) + '[7m' + Chr(0) + '' + Chr(27) + '[7m' + Chr(0) + '' + Chr(27) + '[4m' + Chr(0) + '' + Chr(27) + '[%p1%dX' + Chr(0) + '' + Chr(27) + '(B' + Chr(0) + '' + Chr(27) + '(B' + Chr(27) + '[m' + Chr(0) + '' + Chr(27) + '[?1049l' + Chr(27) + '[23;0;0t' + Chr(0) + '' + Chr(27) + '[4l' + Chr(0) + '' + Chr(27) + '[27m' + Chr(0) + '' + Chr(27) + '[24m' + Chr(0) + '' + Chr(27) + '[?5h$<100/>' + Chr(27) + '[?5l' + Chr(0) + '' + Chr(27) + '[!p' + Chr(27) + '[?3;4l' + Chr(27) + '[4l' + Chr(27) + '>' + Chr(0) + '' + Chr(27) + '[L' + Chr(0) + '' + Chr(127) + '' + Chr(0) + '' + Chr(27) + '[3~' + Chr(0) + '' + Chr(27) + 'OB' + Chr(0) + '' + Chr(27) + 'OP' + Chr(0) + '' + Chr(27) + '[21~' + Chr(0) + '' + Chr(27) + 'OQ' + Chr(0) + '' + Chr(27) + 'OR' + Chr(0) + '' + Chr(27) + 'OS' + Chr(0) + '' + Chr(27) + '[15~' + Chr(0) + '' + Chr(27) + '[17~' + Chr(0) + '' + Chr(27) + '[18~' + Chr(0) + '' + Chr(27) + '[19~' + Chr(0) + '' + Chr(27) + '[20~' + Chr(0) + '' + Chr(27) + 'OH' + Chr(0) + '' + Chr(27) + '[2~' + Chr(0) + '' + Chr(27) + 'OD' + Chr(0) + '' + Chr(27) + '[6~' + Chr(0) + '' + Chr(27) + '[5~' + Chr(0) + '' + Chr(27) + 'OC' + Chr(0) + '' + Chr(27) + '[1;2B' + Chr(0) + '' + Chr(27) + '[1;2A' + Chr(0) + '' + Chr(27) + 'OA' + Chr(0) + '' + Chr(27) + '[?1l' + Chr(27) + '>' + Chr(0) + '' + Chr(27) + '[?1h' + Chr(27) + '=' + Chr(0) + '' + Chr(27) + '[?1034l' + Chr(0) + '' + Chr(27) + '[?1034h' + Chr(0) + '' + Chr(27) + 'E' + Chr(0) + '' + Chr(27) + '[%p1%dP' + Chr(0) + '' + Chr(27) + '[%p1%dM' + Chr(0) + '' + Chr(27) + '[%p1%dB' + Chr(0) + '' + Chr(27) + '[%p1%d@' + Chr(0) + '' + Chr(27) + '[%p1%dS' + Chr(0) + '' + Chr(27) + '[%p1%dL' + Chr(0) + '' + Chr(27) + '[%p1%dD' + Chr(0) + '' + Chr(27) + '[%p1%dC' + Chr(0) + '' + Chr(27) + '[%p1%dT' + Chr(0) + '' + Chr(27) + '[%p1%dA' + Chr(0) + '' + Chr(27) + '[i' + Chr(0) + '' + Chr(27) + '[4i' + Chr(0) + '' + Chr(27) + '[5i' + Chr(0) + '%p1%c' + Chr(27) + '[%p2%{1}%-%db' + Chr(0) + '' + Chr(27) + 'c' + Chr(0) + '' + Chr(27) + '[!p' + Chr(27) + '[?3;4l' + Chr(27) + '[4l' + Chr(27) + '>' + Chr(0) + '' + Chr(27) + '8' + Chr(0) + '' + Chr(27) + '[%i%p1%dd' + Chr(0) + '' + Chr(27) + '7' + Chr(0) + '' + Chr(10) + '' + Chr(0) + '' + Chr(27) + 'M' + Chr(0) + '%?%p9%t' + Chr(27) + '(0%e' + Chr(27) + '(B%;' + Chr(27) + '[0%?%p6%t;1%;%?%p5%t;2%;%?%p2%t;4%;%?%p1%p3%|%t;7%;%?%p4%t;5%;%?%p7%t;8%;m' + Chr(0) + '' + Chr(27) + 'H' + Chr(0) + '' + Chr(9) + '' + Chr(0) + '' + Chr(27) + 'Ow' + Chr(0) + '' + Chr(27) + 'Oy' + Chr(0) + '' + Chr(27) + 'Ou' + Chr(0) + '' + Chr(27) + 'Oq' + Chr(0) + '' + Chr(27) + 'Os' + Chr(0) + '``aaffggiijjkkllmmnnooppqqrrssttuuvvwwxxyyzz{{||}}~~' + Chr(0) + '' + Chr(27) + '[Z' + Chr(0) + '' + Chr(27) + '[?7h' + Chr(0) + '' + Chr(27) + '[?7l' + Chr(0) + '' + Chr(27) + 'OE' + Chr(0) + '' + Chr(27) + 'OF' + Chr(0) + '' + Chr(27) + 'OM' + Chr(0) + '' + Chr(27) + '[3;2~' + Chr(0) + '' + Chr(27) + '[1;2F' + Chr(0) + '' + Chr(27) + '[1;2H' + Chr(0) + '' + Chr(27) + '[2;2~' + Chr(0) + '' + Chr(27) + '[1;2D' + Chr(0) + '' + Chr(27) + '[6;2~' + Chr(0) + '' + Chr(27) + '[5;2~' + Chr(0) + '' + Chr(27) + '[1;2C' + Chr(0) + '' + Chr(27) + '[23~' + Chr(0) + '' + Chr(27) + '[24~' + Chr(0) + '' + Chr(27) + '[1;2P' + Chr(0) + '' + Chr(27) + '[1;2Q' + Chr(0) + '' + Chr(27) + '[1;2R' + Chr(0) + '' + Chr(27) + '[1;2S' + Chr(0) + '' + Chr(27) + '[15;2~' + Chr(0) + '' + Chr(27) + '[17;2~' + Chr(0) + '' + Chr(27) + '[18;2~' + Chr(0) + '' + Chr(27) + '[19;2~' + Chr(0) + '' + Chr(27) + '[20;2~' + Chr(0) + '' + Chr(27) + '[21;2~' + Chr(0) + '' + Chr(27) + '[23;2~' + Chr(0) + '' + Chr(27) + '[24;2~' + Chr(0) + '' + Chr(27) + '[1;5P' + Chr(0) + '' + Chr(27) + '[1;5Q' + Chr(0) + '' + Chr(27) + '[1;5R' + Chr(0) + '' + Chr(27) + '[1;5S' + Chr(0) + '' + Chr(27) + '[15;5~' + Chr(0) + '' + Chr(27) + '[17;5~' + Chr(0) + '' + Chr(27) + '[18;5~' + Chr(0) + '' + Chr(27) + '[19;5~' + Chr(0) + '' + Chr(27) + '[20;5~' + Chr(0) + '' + Chr(27) + '[21;5~' + Chr(0) + '' + Chr(27) + '[23;5~' + Chr(0) + '' + Chr(27) + '[24;5~' + Chr(0) + '' + Chr(27) + '[1;6P' + Chr(0) + '' + Chr(27) + '[1;6Q' + Chr(0) + '' + Chr(27) + '[1;6R' + Chr(0) + '' + Chr(27) + '[1;6S' + Chr(0) + '' + Chr(27) + '[15;6~' + Chr(0) + '' + Chr(27) + '[17;6~' + Chr(0) + '' + Chr(27) + '[18;6~' + Chr(0) + '' + Chr(27) + '[19;6~' + Chr(0) + '' + Chr(27) + '[20;6~' + Chr(0) + '' + Chr(27) + '[21;6~' + Chr(0) + '' + Chr(27) + '[23;6~' + Chr(0) + '' + Chr(27) + '[24;6~' + Chr(0) + '' + Chr(27) + '[1;3P' + Chr(0) + '' + Chr(27) + '[1;3Q' + Chr(0) + '' + Chr(27) + '[1;3R' + Chr(0) + '' + Chr(27) + '[1;3S' + Chr(0) + '' + Chr(27) + '[15;3~' + Chr(0) + '' + Chr(27) + '[17;3~' + Chr(0) + '' + Chr(27) + '[18;3~' + Chr(0) + '' + Chr(27) + '[19;3~' + Chr(0) + '' + Chr(27) + '[20;3~' + Chr(0) + '' + Chr(27) + '[21;3~' + Chr(0) + '' + Chr(27) + '[23;3~' + Chr(0) + '' + Chr(27) + '[24;3~' + Chr(0) + '' + Chr(27) + '[1;4P' + Chr(0) + '' + Chr(27) + '[1;4Q' + Chr(0) + '' + Chr(27) + '[1;4R' + Chr(0) + '' + Chr(27) + '[1K' + Chr(0) + '' + Chr(27) + '[?69l' + Chr(0) + '' + Chr(27) + '[%i%d;%dR' + Chr(0) + '' + Chr(27) + '[6n' + Chr(0) + '' + Chr(27) + '[?%[;0123456789]c' + Chr(0) + '' + Chr(27) + '[c' + Chr(0) + '' + Chr(27) + '[39;49m' + Chr(0) + '' + Chr(27) + '[3%?%p1%{1}%=%t4%e%p1%{3}%=%t6%e%p1%{4}%=%t1%e%p1%{6}%=%t3%e%p1%d%;m' + Chr(0) + '' + Chr(27) + '[4%?%p1%{1}%=%t4%e%p1%{3}%=%t6%e%p1%{4}%=%t1%e%p1%{6}%=%t3%e%p1%d%;m' + Chr(0) + '' + Chr(27) + '[3m' + Chr(0) + '' + Chr(27) + '[23m' + Chr(0) + '' + Chr(27) + '[?69h' + Chr(27) + '[%i%p1%ds' + Chr(0) + '' + Chr(27) + '[?69h' + Chr(27) + '[%i;%p1%ds' + Chr(0) + '' + Chr(27) + '[<' + Chr(0) + '' + Chr(27) + '[3%p1%dm' + Chr(0) + '' + Chr(27) + '[4%p1%dm' + Chr(0) + '' + Chr(27) + '[?69h' + Chr(27) + '[%i%p1%d;%p2%ds' + Chr(0) + '' + Chr(27) + 'l' + Chr(0) + '' + Chr(27) + 'm' + Chr(0) + '' + Chr(3) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + 'V' + Chr(0) + '' + Chr(175) + '' + Chr(0) + 'V' + Chr(4) + '' + Chr(1) + '' + Chr(1) + '' + Chr(1) + '' + Chr(0) + '' + Chr(0) + '' + Chr(0) + '' + Chr(9) + '' + Chr(0) + '' + Chr(18) + '' + Chr(0) + '' + Chr(25) + '' + Chr(0) + '%' + Chr(0) + '*' + Chr(0) + '<' + Chr(0) + 'C' + Chr(0) + 'J' + Chr(0) + 'O' + Chr(0) + 'U' + Chr(0) + '_' + Chr(0) + '' + Chr(127) + '' + Chr(0) + '' + Chr(133) + '' + Chr(0) + '' + Chr(142) + '' + Chr(0) + '' + Chr(151) + '' + Chr(0) + '' + Chr(158) + '' + Chr(0) + '' + Chr(165) + '' + Chr(0) + '' + Chr(172) + '' + Chr(0) + '' + Chr(179) + '' + Chr(0) + '' + Chr(186) + '' + Chr(0) + '' + Chr(193) + '' + Chr(0) + '' + Chr(200) + '' + Chr(0) + '' + Chr(207) + '' + Chr(0) + '' + Chr(214) + '' + Chr(0) + '' + Chr(221) + '' + Chr(0) + '' + Chr(228) + '' + Chr(0) + '' + Chr(235) + '' + Chr(0) + '' + Chr(242) + '' + Chr(0) + '' + Chr(249) + '' + Chr(0) + '' + Chr(0) + '' + Chr(1) + '' + Chr(7) + '' + Chr(1) + '' + Chr(14) + '' + Chr(1) + '' + Chr(21) + '' + Chr(1) + '' + Chr(28) + '' + Chr(1) + '#' + Chr(1) + '*' + Chr(1) + '1' + Chr(1) + '8' + Chr(1) + '?' + Chr(1) + 'F' + Chr(1) + 'M' + Chr(1) + 'T' + Chr(1) + '[' + Chr(1) + 'b' + Chr(1) + 'i' + Chr(1) + 'p' + Chr(1) + 'w' + Chr(1) + '~' + Chr(1) + '' + Chr(133) + '' + Chr(1) + '' + Chr(140) + '' + Chr(1) + '' + Chr(147) + '' + Chr(1) + '' + Chr(154) + '' + Chr(1) + '' + Chr(161) + '' + Chr(1) + '' + Chr(168) + '' + Chr(1) + '' + Chr(175) + '' + Chr(1) + '' + Chr(182) + '' + Chr(1) + '' + Chr(189) + '' + Chr(1) + '' + Chr(196) + '' + Chr(1) + '' + Chr(203) + '' + Chr(1) + '' + Chr(210) + '' + Chr(1) + '' + Chr(217) + '' + Chr(1) + '' + Chr(224) + '' + Chr(1) + '' + Chr(231) + '' + Chr(1) + '' + Chr(238) + '' + Chr(1) + '' + Chr(245) + '' + Chr(1) + '' + Chr(252) + '' + Chr(1) + '' + Chr(3) + '' + Chr(2) + '' + Chr(7) + '' + Chr(2) + '' + Chr(11) + '' + Chr(2) + '' + Chr(15) + '' + Chr(2) + '' + Chr(19) + '' + Chr(2) + '' + Chr(23) + '' + Chr(2) + '' + Chr(27) + '' + Chr(2) + '' + Chr(31) + '' + Chr(2) + '#' + Chr(2) + '''' + Chr(2) + '+' + Chr(2) + '/' + Chr(2) + '3' + Chr(2) + '7' + Chr(2) + ';' + Chr(2) + 'A' + Chr(2) + '[' + Chr(2) + '`' + Chr(2) + '' + Chr(133) + '' + Chr(2) + '' + Chr(0) + '' + Chr(0) + '' + Chr(3) + '' + Chr(0) + '' + Chr(6) + '' + Chr(0) + '' + Chr(9) + '' + Chr(0) + '' + Chr(12) + '' + Chr(0) + '' + Chr(15) + '' + Chr(0) + '' + Chr(18) + '' + Chr(0) + '' + Chr(21) + '' + Chr(0) + '' + Chr(24) + '' + Chr(0) + '' + Chr(27) + '' + Chr(0) + '' + Chr(30) + '' + Chr(0) + '!' + Chr(0) + '$' + Chr(0) + '''' + Chr(0) + '*' + Chr(0) + '-' + Chr(0) + '0' + Chr(0) + '3' + Chr(0) + '6' + Chr(0) + ';' + Chr(0) + '@' + Chr(0) + 'E' + Chr(0) + 'J' + Chr(0) + 'O' + Chr(0) + 'S' + Chr(0) + 'X' + Chr(0) + ']' + Chr(0) + 'b' + Chr(0) + 'g' + Chr(0) + 'l' + Chr(0) + 'r' + Chr(0) + 'x' + Chr(0) + '~' + Chr(0) + '' + Chr(132) + '' + Chr(0) + '' + Chr(138) + '' + Chr(0) + '' + Chr(144) + '' + Chr(0) + '' + Chr(150) + '' + Chr(0) + '' + Chr(156) + '' + Chr(0) + '' + Chr(162) + '' + Chr(0) + '' + Chr(168) + '' + Chr(0) + '' + Chr(173) + '' + Chr(0) + '' + Chr(178) + '' + Chr(0) + '' + Chr(183) + '' + Chr(0) + '' + Chr(188) + '' + Chr(0) + '' + Chr(193) + '' + Chr(0) + '' + Chr(199) + '' + Chr(0) + '' + Chr(205) + '' + Chr(0) + '' + Chr(211) + '' + Chr(0) + '' + Chr(217) + '' + Chr(0) + '' + Chr(223) + '' + Chr(0) + '' + Chr(229) + '' + Chr(0) + '' + Chr(235) + '' + Chr(0) + '' + Chr(241) + '' + Chr(0) + '' + Chr(247) + '' + Chr(0) + '' + Chr(253) + '' + Chr(0) + '' + Chr(3) + '' + Chr(1) + '' + Chr(9) + '' + Chr(1) + '' + Chr(15) + '' + Chr(1) + '' + Chr(21) + '' + Chr(1) + '' + Chr(27) + '' + Chr(1) + '!' + Chr(1) + '''' + Chr(1) + '-' + Chr(1) + '3' + Chr(1) + '9' + Chr(1) + '=' + Chr(1) + 'B' + Chr(1) + 'G' + Chr(1) + 'L' + Chr(1) + 'Q' + Chr(1) + 'V' + Chr(1) + 'Z' + Chr(1) + '^' + Chr(1) + 'b' + Chr(1) + 'f' + Chr(1) + 'j' + Chr(1) + 'p' + Chr(1) + 'v' + Chr(1) + '|' + Chr(1) + '' + Chr(130) + '' + Chr(1) + '' + Chr(136) + '' + Chr(1) + '' + Chr(142) + '' + Chr(1) + '' + Chr(148) + '' + Chr(1) + '' + Chr(153) + '' + Chr(1) + '' + Chr(159) + '' + Chr(1) + '' + Chr(164) + '' + Chr(1) + '' + Chr(167) + '' + Chr(1) + '' + Chr(172) + '' + Chr(1) + '' + Chr(175) + '' + Chr(1) + '' + Chr(27) + '[?2004l' + Chr(0) + '' + Chr(27) + '[?2004h' + Chr(0) + '' + Chr(27) + ']112' + Chr(7) + '' + Chr(0) + '' + Chr(27) + ']12;%p1%s' + Chr(7) + '' + Chr(0) + '' + Chr(27) + '[3J' + Chr(0) + '' + Chr(27) + ']52;%p1%s;%p2%s' + Chr(7) + '' + Chr(0) + '' + Chr(27) + '[201~' + Chr(0) + '' + Chr(27) + '[200~' + Chr(0) + '' + Chr(27) + '[>c' + Chr(0) + '' + Chr(27) + '[2 q' + Chr(0) + '' + Chr(27) + '[%p1%d q' + Chr(0) + '' + Chr(27) + '[?1006;1000%?%p1%{1}%=%th%el%;' + Chr(0) + '' + Chr(27) + '[>0q' + Chr(0) + '' + Chr(27) + '[?1004l' + Chr(0) + '' + Chr(27) + '[?1004h' + Chr(0) + '' + Chr(27) + '[3;3~' + Chr(0) + '' + Chr(27) + '[3;4~' + Chr(0) + '' + Chr(27) + '[3;5~' + Chr(0) + '' + Chr(27) + '[3;6~' + Chr(0) + '' + Chr(27) + '[3;7~' + Chr(0) + '' + Chr(27) + '[1;2B' + Chr(0) + '' + Chr(27) + '[1;3B' + Chr(0) + '' + Chr(27) + '[1;4B' + Chr(0) + '' + Chr(27) + '[1;5B' + Chr(0) + '' + Chr(27) + '[1;6B' + Chr(0) + '' + Chr(27) + '[1;7B' + Chr(0) + '' + Chr(27) + '[1;3F' + Chr(0) + '' + Chr(27) + '[1;4F' + Chr(0) + '' + Chr(27) + '[1;5F' + Chr(0) + '' + Chr(27) + '[1;6F' + Chr(0) + '' + Chr(27) + '[1;7F' + Chr(0) + '' + Chr(27) + '[1;3H' + Chr(0) + '' + Chr(27) + '[1;4H' + Chr(0) + '' + Chr(27) + '[1;5H' + Chr(0) + '' + Chr(27) + '[1;6H' + Chr(0) + '' + Chr(27) + '[1;7H' + Chr(0) + '' + Chr(27) + '[2;3~' + Chr(0) + '' + Chr(27) + '[2;4~' + Chr(0) + '' + Chr(27) + '[2;5~' + Chr(0) + '' + Chr(27) + '[2;6~' + Chr(0) + '' + Chr(27) + '[2;7~' + Chr(0) + '' + Chr(27) + '[1;3D' + Chr(0) + '' + Chr(27) + '[1;4D' + Chr(0) + '' + Chr(27) + '[1;5D' + Chr(0) + '' + Chr(27) + '[1;6D' + Chr(0) + '' + Chr(27) + '[1;7D' + Chr(0) + '' + Chr(27) + '[6;3~' + Chr(0) + '' + Chr(27) + '[6;4~' + Chr(0) + '' + Chr(27) + '[6;5~' + Chr(0) + '' + Chr(27) + '[6;6~' + Chr(0) + '' + Chr(27) + '[6;7~' + Chr(0) + '' + Chr(27) + '[5;3~' + Chr(0) + '' + Chr(27) + '[5;4~' + Chr(0) + '' + Chr(27) + '[5;5~' + Chr(0) + '' + Chr(27) + '[5;6~' + Chr(0) + '' + Chr(27) + '[5;7~' + Chr(0) + '' + Chr(27) + '[1;3C' + Chr(0) + '' + Chr(27) + '[1;4C' + Chr(0) + '' + Chr(27) + '[1;5C' + Chr(0) + '' + Chr(27) + '[1;6C' + Chr(0) + '' + Chr(27) + '[1;7C' + Chr(0) + '' + Chr(27) + '[1;2A' + Chr(0) + '' + Chr(27) + '[1;3A' + Chr(0) + '' + Chr(27) + '[1;4A' + Chr(0) + '' + Chr(27) + '[1;5A' + Chr(0) + '' + Chr(27) + '[1;6A' + Chr(0) + '' + Chr(27) + '[1;7A' + Chr(0) + '' + Chr(27) + 'Ox' + Chr(0) + '' + Chr(27) + 'Ot' + Chr(0) + '' + Chr(27) + 'Ov' + Chr(0) + '' + Chr(27) + 'Or' + Chr(0) + '' + Chr(27) + 'OE' + Chr(0) + '' + Chr(27) + 'Ok' + Chr(0) + '' + Chr(27) + 'Ol' + Chr(0) + '' + Chr(27) + 'Oo' + Chr(0) + '' + Chr(27) + 'On' + Chr(0) + '' + Chr(27) + 'Oj' + Chr(0) + '' + Chr(27) + 'Om' + Chr(0) + '' + Chr(27) + 'Op' + Chr(0) + '' + Chr(27) + '[I' + Chr(0) + '' + Chr(27) + '[O' + Chr(0) + '' + Chr(27) + '[29m' + Chr(0) + '' + Chr(27) + '' + Chr(92) + '[>41;[1-6][0-9][0-9];0c' + Chr(0) + '' + Chr(27) + '[9m' + Chr(0) + '' + Chr(27) + '[<%i%p3%d;%p1%d;%p2%d;%?%p4%tM%em%;' + Chr(0) + '' + Chr(27) + 'P>' + Chr(92) + '|XTerm' + Chr(92) + '(([1-9][0-9]+)' + Chr(92) + ')' + Chr(27) + '' + Chr(92) + '' + Chr(92) + '' + Chr(0) + 'AX' + Chr(0) + 'XF' + Chr(0) + 'XT' + Chr(0) + 'BD' + Chr(0) + 'BE' + Chr(0) + 'Cr' + Chr(0) + 'Cs' + Chr(0) + 'E3' + Chr(0) + 'Ms' + Chr(0) + 'PE' + Chr(0) + 'PS' + Chr(0) + 'RV' + Chr(0) + 'Se' + Chr(0) + 'Ss' + Chr(0) + 'XM' + Chr(0) + 'XR' + Chr(0) + 'fd' + Chr(0) + 'fe' + Chr(0) + 'kDC3' + Chr(0) + 'kDC4' + Chr(0) + 'kDC5' + Chr(0) + 'kDC6' + Chr(0) + 'kDC7' + Chr(0) + 'kDN' + Chr(0) + 'kDN3' + Chr(0) + 'kDN4' + Chr(0) + 'kDN5' + Chr(0) + 'kDN6' + Chr(0) + 'kDN7' + Chr(0) + 'kEND3' + Chr(0) + 'kEND4' + Chr(0) + 'kEND5' + Chr(0) + 'kEND6' + Chr(0) + 'kEND7' + Chr(0) + 'kHOM3' + Chr(0) + 'kHOM4' + Chr(0) + 'kHOM5' + Chr(0) + 'kHOM6' + Chr(0) + 'kHOM7' + Chr(0) + 'kIC3' + Chr(0) + 'kIC4' + Chr(0) + 'kIC5' + Chr(0) + 'kIC6' + Chr(0) + 'kIC7' + Chr(0) + 'kLFT3' + Chr(0) + 'kLFT4' + Chr(0) + 'kLFT5' + Chr(0) + 'kLFT6' + Chr(0) + 'kLFT7' + Chr(0) + 'kNXT3' + Chr(0) + 'kNXT4' + Chr(0) + 'kNXT5' + Chr(0) + 'kNXT6' + Chr(0) + 'kNXT7' + Chr(0) + 'kPRV3' + Chr(0) + 'kPRV4' + Chr(0) + 'kPRV5' + Chr(0) + 'kPRV6' + Chr(0) + 'kPRV7' + Chr(0) + 'kRIT3' + Chr(0) + 'kRIT4' + Chr(0) + 'kRIT5' + Chr(0) + 'kRIT6' + Chr(0) + 'kRIT7' + Chr(0) + 'kUP' + Chr(0) + 'kUP3' + Chr(0) + 'kUP4' + Chr(0) + 'kUP5' + Chr(0) + 'kUP6' + Chr(0) + 'kUP7' + Chr(0) + 'ka2' + Chr(0) + 'kb1' + Chr(0) + 'kb3' + Chr(0) + 'kc2' + Chr(0) + 'kp5' + Chr(0) + 'kpADD' + Chr(0) + 'kpCMA' + Chr(0) + 'kpDIV' + Chr(0) + 'kpDOT' + Chr(0) + 'kpMUL' + Chr(0) + 'kpSUB' + Chr(0) + 'kpZRO' + Chr(0) + 'kxIN' + Chr(0) + 'kxOUT' + Chr(0) + 'rmxx' + Chr(0) + 'rv' + Chr(0) + 'smxx' + Chr(0) + 'xm' + Chr(0) + 'xr' + Chr(0) + ''));
  Acc := '';
  try
    HasVal := Term.TigetStr('cup', SVal);
    if HasVal then AddLog('str ' + 'cup' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cup' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('clear', SVal);
    if HasVal then AddLog('str ' + 'clear' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'clear' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('home', SVal);
    if HasVal then AddLog('str ' + 'home' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'home' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cub1', SVal);
    if HasVal then AddLog('str ' + 'cub1' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cub1' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cuu1', SVal);
    if HasVal then AddLog('str ' + 'cuu1' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cuu1' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('bold', SVal);
    if HasVal then AddLog('str ' + 'bold' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'bold' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('sgr0', SVal);
    if HasVal then AddLog('str ' + 'sgr0' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'sgr0' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('rep', SVal);
    if HasVal then AddLog('str ' + 'rep' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'rep' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cvvis', SVal);
    if HasVal then AddLog('str ' + 'cvvis' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cvvis' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('cubf', SVal);
    if HasVal then AddLog('str ' + 'cubf' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'cubf' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('mc5', SVal);
    if HasVal then AddLog('str ' + 'mc5' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'mc5' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('protr', SVal);
    if HasVal then AddLog('str ' + 'protr' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'protr' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('ll', SVal);
    if HasVal then AddLog('str ' + 'll' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'll' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    HasVal := Term.TigetStr('co', SVal);
    if HasVal then AddLog('str ' + 'co' + ' ' + BytesReprOfStr(SVal)) else AddLog('str ' + 'co' + ' None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'str cup b''' + Chr(92) + 'x1b[%i%p1%d;%p2%dH''' + Chr(10) + 'str clear b''' + Chr(92) + 'x1b[H' + Chr(92) + 'x1b[2J''' + Chr(10) + 'str home b''' + Chr(92) + 'x1b[H''' + Chr(10) + 'str cub1 b''' + Chr(92) + 'x08''' + Chr(10) + 'str cuu1 b''' + Chr(92) + 'x1b[A''' + Chr(10) + 'str bold b''' + Chr(92) + 'x1b[1m''' + Chr(10) + 'str sgr0 b''' + Chr(92) + 'x1b(B' + Chr(92) + 'x1b[m''' + Chr(10) + 'str rep b''%p1%c' + Chr(92) + 'x1b[%p2%{1}%-%db''' + Chr(10) + 'str cvvis b''' + Chr(92) + 'x1b[?12;25h''' + Chr(10) + 'str cubf None' + Chr(10) + 'str mc5 b''' + Chr(92) + 'x1b[5i''' + Chr(10) + 'str protr None' + Chr(10) + 'str ll None' + Chr(10) + 'str co None');
  Acc := '';
  try
    AddLog('num ' + 'cols' + ' ' + IntToStr(Term.TigetNum('cols')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'lines' + ' ' + IntToStr(Term.TigetNum('lines')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'colors' + ' ' + IntToStr(Term.TigetNum('colors')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'pairs' + ' ' + IntToStr(Term.TigetNum('pairs')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'll' + ' ' + IntToStr(Term.TigetNum('ll')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'co' + ' ' + IntToStr(Term.TigetNum('co')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('num ' + 'zzzz' + ' ' + IntToStr(Term.TigetNum('zzzz')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'am' + ' ' + IntToStr(Term.TigetFlag('am')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'bce' + ' ' + IntToStr(Term.TigetFlag('bce')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'xsb' + ' ' + IntToStr(Term.TigetFlag('xsb')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'gnu_has_meta_key' + ' ' + IntToStr(Term.TigetFlag('gnu_has_meta_key')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'zzzz' + ' ' + IntToStr(Term.TigetFlag('zzzz')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('flag ' + 'auto_left_margin' + ' ' + IntToStr(Term.TigetFlag('auto_left_margin')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'num cols 80' + Chr(10) + 'num lines 24' + Chr(10) + 'num colors 8' + Chr(10) + 'num pairs 64' + Chr(10) + 'num ll -2' + Chr(10) + 'num co -2' + Chr(10) + 'num zzzz -2' + Chr(10) + 'flag am 1' + Chr(10) + 'flag bce 1' + Chr(10) + 'flag xsb 0' + Chr(10) + 'flag gnu_has_meta_key -1' + Chr(10) + 'flag zzzz -1' + Chr(10) + 'flag auto_left_margin -1');
  Acc := '';
  try
    AddLog('tparm ' + BytesReprOfStr('%i%p1%d') + ' -> ' + BytesReprOfStr(TParm('%i%p1%d', ['2'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('' + Chr(27) + '[%i%p1%d;%p2%dH') + ' -> ' + BytesReprOfStr(TParm('' + Chr(27) + '[%i%p1%d;%p2%dH', ['3', '4'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%{8}%/%d') + ' -> ' + BytesReprOfStr(TParm('%p1%{8}%/%d', ['17'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%{2}%*%d') + ' -> ' + BytesReprOfStr(TParm('%p1%{2}%*%d', ['21'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%''A''%+%d') + ' -> ' + BytesReprOfStr(TParm('%p1%''A''%+%d', ['1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%2d') + ' -> ' + BytesReprOfStr(TParm('%p1%2d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%02d') + ' -> ' + BytesReprOfStr(TParm('%p1%02d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%03d') + ' -> ' + BytesReprOfStr(TParm('%p1%03d', ['1234'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%3d') + ' -> ' + BytesReprOfStr(TParm('%p1%3d', ['7'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%x') + ' -> ' + BytesReprOfStr(TParm('%p1%x', ['255'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%X') + ' -> ' + BytesReprOfStr(TParm('%p1%X', ['255'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%o') + ' -> ' + BytesReprOfStr(TParm('%p1%o', ['8'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%c') + ' -> ' + BytesReprOfStr(TParm('%p1%c', ['65'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%+%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%+%d', ['20', '22'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%-%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%-%d', ['20', '22'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%/%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%/%d', ['17', '5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%m%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%m%d', ['17', '5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%~%d') + ' -> ' + BytesReprOfStr(TParm('%p1%~%d', ['0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%!%d') + ' -> ' + BytesReprOfStr(TParm('%p1%!%d', ['0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%=%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%=%d', ['3', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%<%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%<%d', ['3', '4'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%&%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%&%d', ['6', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%|%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%|%d', ['6', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%^%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%^%d', ['6', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%A%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%A%d', ['1', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%p2%O%d') + ' -> ' + BytesReprOfStr(TParm('%p1%p2%O%d', ['1', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%p2%>%tbig%esmall%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%p2%>%tbig%esmall%;', ['5', '3'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%p2%>%tbig%esmall%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%p2%>%tbig%esmall%;', ['3', '5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%t%?%p2%tboth%enone%;%eonly1%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%t%?%p2%tboth%enone%;%eonly1%;', ['1', '1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%t%?%p2%tboth%enone%;%eonly1%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%t%?%p2%tboth%enone%;%eonly1%;', ['1', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%?%p1%t%?%p2%tboth%enone%;%eonly1%;') + ' -> ' + BytesReprOfStr(TParm('%?%p1%t%?%p2%tboth%enone%;%eonly1%;', ['0', '0'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%Pa%ga%d') + ' -> ' + BytesReprOfStr(TParm('%p1%Pa%ga%d', ['9'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%i%p1%d%p2%d') + ' -> ' + BytesReprOfStr(TParm('%i%p1%d%p2%d', ['1', '2'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%''A''%+%c') + ' -> ' + BytesReprOfStr(TParm('%p1%''A''%+%c', ['1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%q%d') + ' -> ' + BytesReprOfStr(TParm('%q%d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%10d') + ' -> ' + BytesReprOfStr(TParm('%p1%10d', ['5'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%lx') + ' -> ' + BytesReprOfStr(TParm('%p1%lx', ['255'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('100%%') + ' -> ' + BytesReprOfStr(TParm('100%%', [])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p9%d') + ' -> ' + BytesReprOfStr(TParm('%p9%d', ['1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%d') + ' -> ' + BytesReprOfStr(TParm('%p1%d', ['-7'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('tparm ' + BytesReprOfStr('%p1%u') + ' -> ' + BytesReprOfStr(TParm('%p1%u', ['-1'])));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'tparm b''%i%p1%d'' -> b''3''' + Chr(10) + 'tparm b''' + Chr(92) + 'x1b[%i%p1%d;%p2%dH'' -> b''' + Chr(92) + 'x1b[4;5H''' + Chr(10) + 'tparm b''%p1%{8}%/%d'' -> b''2''' + Chr(10) + 'tparm b''%p1%{2}%*%d'' -> b''42''' + Chr(10) + 'tparm b"%p1%''A''%+%d" -> b''66''' + Chr(10) + 'tparm b''%p1%2d'' -> b'' 5''' + Chr(10) + 'tparm b''%p1%02d'' -> b''05''' + Chr(10) + 'tparm b''%p1%03d'' -> b''1234''' + Chr(10) + 'tparm b''%p1%3d'' -> b''  7''' + Chr(10) + 'tparm b''%p1%x'' -> b''ff''' + Chr(10) + 'tparm b''%p1%X'' -> b''FF''' + Chr(10) + 'tparm b''%p1%o'' -> b''10''' + Chr(10) + 'tparm b''%p1%c'' -> b''A''' + Chr(10) + 'tparm b''%p1%p2%+%d'' -> b''42''' + Chr(10) + 'tparm b''%p1%p2%-%d'' -> b''-2''' + Chr(10) + 'tparm b''%p1%p2%/%d'' -> b''3''' + Chr(10) + 'tparm b''%p1%p2%m%d'' -> b''2''' + Chr(10) + 'tparm b''%p1%~%d'' -> b''-1''' + Chr(10) + 'tparm b''%p1%!%d'' -> b''1''' + Chr(10) + 'tparm b''%p1%p2%=%d'' -> b''1''' + Chr(10) + 'tparm b''%p1%p2%<%d'' -> b''1''' + Chr(10) + 'tparm b''%p1%p2%&%d'' -> b''2''' + Chr(10) + 'tparm b''%p1%p2%|%d'' -> b''7''' + Chr(10) + 'tparm b''%p1%p2%^%d'' -> b''5''' + Chr(10) + 'tparm b''%p1%p2%A%d'' -> b''0''' + Chr(10) + 'tparm b''%p1%p2%O%d'' -> b''1''' + Chr(10) + 'tparm b''%?%p1%p2%>%tbig%esmall%;'' -> b''big''' + Chr(10) + 'tparm b''%?%p1%p2%>%tbig%esmall%;'' -> b''small''' + Chr(10) + 'tparm b''%?%p1%t%?%p2%tboth%enone%;%eonly1%;'' -> b''both''' + Chr(10) + 'tparm b''%?%p1%t%?%p2%tboth%enone%;%eonly1%;'' -> b''none''' + Chr(10) + 'tparm b''%?%p1%t%?%p2%tboth%enone%;%eonly1%;'' -> b''only1''' + Chr(10) + 'tparm b''%p1%Pa%ga%d'' -> b''9''' + Chr(10) + 'tparm b''%i%p1%d%p2%d'' -> b''23''' + Chr(10) + 'tparm b"%p1%''A''%+%c" -> b''B''' + Chr(10) + 'tparm b''%q%d'' -> b''5''' + Chr(10) + 'tparm b''%p1%10d'' -> b''         5''' + Chr(10) + 'ERR error tparm() returned NULL' + Chr(10) + 'tparm b''100%%'' -> b''100%''' + Chr(10) + 'tparm b''%p9%d'' -> b''0''' + Chr(10) + 'tparm b''%p1%d'' -> b''-7''' + Chr(10) + 'tparm b''%p1%u'' -> b''''');
  Acc := '';
  try
    AddLog(Format('consts KEY_UP=%d COLOR_RED=%d A_BOLD=%d KEY_F1=%d', [KEY_UP, COLOR_RED, A_BOLD, KEY_F1]));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'consts KEY_UP=259 COLOR_RED=1 A_BOLD=2097152 KEY_F1=265');

  { Manual: %s string parameters (Pascal adaptation;
    CPython's wrapper rejects str args for tparm). }
  Acc := '';
  AddLog('tparm ' + BytesReprOfStr(
    TParm('%p1%s-%p2%s', ['a', 'b'])));
  Chk(Acc, 'tparm b''a-b''');
  TestTParmChain;
  { Manual: names field carries the full alias list. }
  Chk(Copy(Term.Names, 1, 5), 'xterm');
  { Manual: truncated terminfo data is rejected. }
  Acc := '';
  try
    Term2 := SetupTermFromBytes(StrBytesOf('short'));
    AddLog('parse ok');
    Term2.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  Chk(Acc, 'ERR error invalid terminfo data');
  Term.Free;
  TestAscii;
  {$IFDEF LINUX}
  TestLibrary;
  {$ELSE}
  TestNoLibrary;
  {$ENDIF}
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
