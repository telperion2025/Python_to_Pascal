program test_PlistLib;

{ Console test runner for PlistLib. Goldens from real
  CPython 3.12 plistlib (probed 2026-12-11): XML dumps are
  byte-exact text, binary dumps are byte-exact hex.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PlistLib, MathX,
  PyErrors, Tempfile;

{$I plistlib_goldens.inc}

const
  Hdr = '<?xml version="1.0" encoding="UTF-8"?>' + #10 +
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" ' +
    '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">' + #10;

var
  V, W, Got: TPlistValue;
  I: Integer;
  Caught: Boolean;
  EMsg, EClass, ScratchFile: string;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

function HexOf(const Data: TByteArray): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + HexD[Data[I] shr 4] + HexD[Data[I] and 15];
end;

function BytesFromHex(const H: string): TByteArray;
var
  I, Hi, Lo: Integer;
  C: Char;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to Length(Result) - 1 do
  begin
    C := LowerCase(H[I * 2 + 1]);
    if C <= '9' then
      Hi := Ord(C) - Ord('0')
    else
      Hi := Ord(C) - Ord('a') + 10;
    C := LowerCase(H[I * 2 + 2]);
    if C <= '9' then
      Lo := Ord(C) - Ord('0')
    else
      Lo := Ord(C) - Ord('a') + 10;
    Result[I] := Byte(Hi * 16 + Lo);
  end;
end;

function BytesOf(const Arr: array of Byte): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Arr));
  for I := 0 to High(Arr) do
    Result[I] := Arr[I];
end;

procedure CheckRoundtrip(const Val: TPlistValue;
  const What: string);
var
  Back: TPlistValue;
begin
  Back := PlistLoadFromText(PlistDumpToText(Val, True));
  Check(PlistEqual(Val, Back), What + ' xml roundtrip');
  Back := PlistLoadFromBytes(
    PlistDumpToBytes(Val, True, True));
  Check(PlistEqual(Val, Back), What + ' binary roundtrip');
end;

function TextBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

{ integers, as CPython reads and writes them }
procedure TestIntegers;
var
  G: TPlistGolden;
  Got, Again: string;
  V, L: TPlistValue;
begin
  for G in PLIST_GOLDENS do
  begin
    try
      if (G.Kind = 'xml') or (G.Kind = 'bin') then
      begin
        if G.Kind = 'xml' then
          V := PlistLib.PlistLoadFromText('<plist><integer>' + G.Text +
            '</integer></plist>')
        else
          V := PlistLib.PlistLoadFromBytes(BytesFromHex(
            '62706c6973743030' + G.Text + '08' + '000000000000' + '0101' +
            '0000000000000001' + '0000000000000000' +
            IntToHex(8 + Length(G.Text) div 2, 16)));
        try
          Again := HexOf(PlistLib.PlistDumpToBytes(V, True));
        except
          on EPyOverflowError do
            Again := 'OverflowError';
        end;
        Got := PlistLib.PlistIntText(V) + ' ' + Again;
      end
      else
      begin
        L := PlistLib.PlistArray;
        PlistLib.PlistArrayAppend(L, PlistLib.PlistBigInt(G.Text));
        PlistLib.PlistArrayAppend(L, PlistLib.PlistBigInt(G.Text));
        PlistLib.PlistArrayAppend(L, PlistLib.PlistInt(7));
        if G.Kind = 'dumpxml' then
          Got := PlistLib.PlistDumpToText(L)
        else
          Got := HexOf(PlistLib.PlistDumpToBytes(L, True));
      end;
    except
      on E: EPyOverflowError do
        Got := 'OverflowError: ' + E.Message;
      on E: EPlistError do
        Got := 'ValueError: ' + E.Message;
    end;
    CheckStr(G.Answer, Got, G.Kind + ' ' + Copy(G.Text, 1, 60));
  end;
end;

begin
  TestIntegers;
  { simple dict: XML + binary byte-exact (probed) }
  V := PlistDict;
  PlistDictSet(V, 'a', PlistInt(1));
  PlistDictSet(V, 'b', PlistString('text'));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>a</key>' + #10 +
    #9 + '<integer>1</integer>' + #10 +
    #9 + '<key>b</key>' + #10 +
    #9 + '<string>text</string>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'simple xml golden');
  CheckStr('62706c6973743030d2010203045161516210015474657874' +
    '080d0f1113' + '0000000000000101' + '0000000000000005' +
    '00000000000000000000000000000018',
    HexOf(PlistDumpToBytes(V, True, True)),
    'simple binary golden');
  CheckRoundtrip(V, 'simple');

  { nested (probed) }
  V := PlistDict;
  W := PlistArray;
  PlistArrayAppend(W, PlistInt(1));
  PlistArrayAppend(W, PlistFloat(2.5));
  PlistArrayAppend(W, PlistBool(True));
  PlistArrayAppend(W, PlistBool(False));
  PlistArrayAppend(W, PlistString('x'));
  PlistDictSet(V, 'arr', W);
  W := PlistDict;
  PlistDictSet(W, 'k', PlistString('v'));
  PlistDictSet(V, 'd', W);
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>arr</key>' + #10 +
    #9 + '<array>' + #10 +
    #9 + #9 + '<integer>1</integer>' + #10 +
    #9 + #9 + '<real>2.5</real>' + #10 +
    #9 + #9 + '<true/>' + #10 +
    #9 + #9 + '<false/>' + #10 +
    #9 + #9 + '<string>x</string>' + #10 +
    #9 + '</array>' + #10 +
    #9 + '<key>d</key>' + #10 +
    #9 + '<dict>' + #10 +
    #9 + #9 + '<key>k</key>' + #10 +
    #9 + #9 + '<string>v</string>' + #10 +
    #9 + '</dict>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'nested xml golden');
  CheckStr('62706c6973743030d201020309536172725164a50405060708100123400400000000000009085178d10a0b516b5176080d1113191b242526282b2d0000000000000101000000000000000c0000000000000000000000000000002f',
    HexOf(PlistDumpToBytes(V, True, True)),
    'nested binary golden');
  CheckRoundtrip(V, 'nested');

  { data (probed) }
  V := PlistDict;
  PlistDictSet(V, 'blob',
    PlistData(BytesOf([$00, $01, $02, Ord('b'), Ord('i'),
      Ord('n'), Ord('a'), Ord('r'), Ord('y'), $FF])));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>blob</key>' + #10 +
    #9 + '<data>' + #10 +
    #9 + 'AAECYmluYXJ5/w==' + #10 +
    #9 + '</data>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'data xml golden');
  CheckStr('62706c6973743030d1010254626c6f624a00010262696e6172' +
    '79ff080b10' + '0000000000000101' + '0000000000000003' +
    '0000000000000000000000000000001b',
    HexOf(PlistDumpToBytes(V, True, True)),
    'data binary golden');
  CheckRoundtrip(V, 'data');

  { date (probed) }
  V := PlistDict;
  PlistDictSet(V, 'when', PlistDate('2020-01-02T03:04:05Z'));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>when</key>' + #10 +
    #9 + '<date>2020-01-02T03:04:05Z</date>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'date xml golden');
  CheckStr('62706c6973743030d10102547768656e3341c1deca92800000' +
    '080b10' + '0000000000000101' + '0000000000000003' +
    '00000000000000000000000000000019',
    HexOf(PlistDumpToBytes(V, True, True)),
    'date binary golden');
  CheckRoundtrip(V, 'date');

  { fractional date: binary roundtrip keeps microseconds,
    XML drops them (CPython _date_to_string) }
  V := PlistDict;
  PlistDictSet(V, 'd', PlistDate('2020-01-02T03:04:05.5Z'));
  W := PlistLoadFromBytes(PlistDumpToBytes(V, True, True));
  Check(PlistDictGet(W, 'd', Got) and
    (Got.DateValue = '2020-01-02T03:04:05.5Z'),
    'date fractional binary golden');
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>d</key>' + #10 +
    #9 + '<date>2020-01-02T03:04:05Z</date>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'date fractional xml truncates');

  { floats (probed) }
  V := PlistDict;
  PlistDictSet(V, 'pi', PlistFloat(3.141592653589793));
  PlistDictSet(V, 'neg0', PlistFloat(-0.0));
  PlistDictSet(V, 'big', PlistFloat(1e308));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>big</key>' + #10 +
    #9 + '<real>1e+308</real>' + #10 +
    #9 + '<key>neg0</key>' + #10 +
    #9 + '<real>-0.0</real>' + #10 +
    #9 + '<key>pi</key>' + #10 +
    #9 + '<real>3.141592653589793</real>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'floats xml golden');
  CheckStr('62706c6973743030d301020304050653626967546e65673052' +
    '7069237fe1ccf385ebc8a023800000000000000023400921fb54442d1' +
    '8080f13181b242d' + '0000000000000101' +
    '0000000000000007' + '00000000000000000000000000000036',
    HexOf(PlistDumpToBytes(V, True, True)),
    'floats binary golden');
  CheckRoundtrip(V, 'floats');

  { NaN (probed) }
  V := PlistDict;
  PlistDictSet(V, 'n', PlistFloat(MathX.NaN));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>n</key>' + #10 +
    #9 + '<real>nan</real>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'nan xml golden');
  CheckStr('62706c6973743030d10102516e237ff8000000000000080b0d' +
    '0000000000000101' + '0000000000000003' +
    '00000000000000000000000000000016',
    HexOf(PlistDumpToBytes(V, True, True)), 'nan binary golden');
  CheckRoundtrip(V, 'nan (PlistEqual treats NaN=NaN)');

  { empty containers (probed) }
  V := PlistDict;
  PlistDictSet(V, 'dict', PlistDict);
  PlistDictSet(V, 'arr', PlistArray);
  PlistDictSet(V, 's', PlistString(''));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>arr</key>' + #10 +
    #9 + '<array/>' + #10 +
    #9 + '<key>dict</key>' + #10 +
    #9 + '<dict/>' + #10 +
    #9 + '<key>s</key>' + #10 +
    #9 + '<string></string>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, True), 'empty xml golden');
  CheckRoundtrip(V, 'empty');

  { unicode (probed hex; strings built from UTF-8 bytes) }
  V := PlistDict;
  PlistDictSet(V, 'emoji', PlistString(
    Chr($F0) + Chr($9F) + Chr($98) + Chr($80)));
  PlistDictSet(V, 'acc', PlistString(
    'caf' + Chr($C3) + Chr($A9)));
  CheckStr('62706c6973743030d2010203045361636355656d6f6a696400' +
    '630061006600e962d83dde00080d111720' +
    '0000000000000101' + '0000000000000005' +
    '00000000000000000000000000000025',
    HexOf(PlistDumpToBytes(V, True, True)),
    'unicode binary golden');
  CheckRoundtrip(V, 'unicode');

  { root string / array (probed binary) }
  CheckStr('62706c69737430305d6a757374206120737472696e67080000' +
    '000000000101' + '0000000000000001' +
    '00000000000000000000000000000016',
    HexOf(PlistDumpToBytes(PlistString('just a string'),
      True, True)), 'root str binary golden');
  V := PlistArray;
  PlistArrayAppend(V, PlistInt(1));
  PlistArrayAppend(V, PlistString('two'));
  PlistArrayAppend(V, PlistFloat(3.0));
  CheckStr('62706c6973743030a301020310015374776f234008000000000000080c0e12000000000000010100000000000000040000000000000000000000000000001b',
    HexOf(PlistDumpToBytes(V, True, True)),
    'root arr binary golden');
  CheckRoundtrip(V, 'rootarr');

  { size forms (probed) }
  V := PlistDict;
  PlistDictSet(V, 's', PlistString(StringOfChar('x', 20)));
  CheckStr('62706c6973743030d1010251735f10147878787878787878787878787878787878787878080b0d0000000000000101000000000000000300000000000000000000000000000024',
    HexOf(PlistDumpToBytes(V, True, True)),
    'longstr binary golden');
  V := PlistArray;
  for I := 0 to 19 do
    PlistArrayAppend(V, PlistInt(I));
  CheckStr('62706c6973743030af10140102030405060708090a0b0c0d0e0f10111213141000100110021003100410051006100710081009100a100b100c100d100e100f1010101110121013081f21232527292b2d2f31333537393b3d3f4143450000000000000101000000000000001500000000000000000000000000000047',
    HexOf(PlistDumpToBytes(V, True, True)),
    'arr20 binary golden');
  CheckRoundtrip(V, 'arr20');

  { int boundaries (probed binary hex) }
  V := PlistDict;
  PlistDictSet(V, 'x', PlistInt(Low(Int64)));
  CheckStr('62706c6973743030d101025178138000000000000000080b0d' +
    '0000000000000101' + '0000000000000003' +
    '00000000000000000000000000000016',
    HexOf(PlistDumpToBytes(V, True, True)), 'intmin binary golden');
  V := PlistDict;
  PlistDictSet(V, 'x', PlistInt(9223372036854775807));
  CheckStr('62706c6973743030d101025178137fffffffffffffff080b0d' +
    '0000000000000101' + '0000000000000003' +
    '00000000000000000000000000000016',
    HexOf(PlistDumpToBytes(V, True, True)), 'intmax binary golden');

  { UID binary (probed) + XML dump raises }
  V := PlistDict;
  PlistDictSet(V, 'ref', PlistUID(42));
  CheckStr('62706c6973743030d1010253726566802a080b0f' +
    '0000000000000101' + '0000000000000003' +
    '00000000000000000000000000000011',
    HexOf(PlistDumpToBytes(V, True, True)), 'uid binary golden');
  W := PlistLoadFromBytes(
    BytesFromHex('62706c6973743030d1010253726566802a080b0f' +
      '0000000000000101' + '0000000000000003' +
      '00000000000000000000000000000011'));
  Check(PlistDictGet(W, 'ref', Got) and (Got.Kind = pkUID) and
    (Got.UIDValue = 42), 'uid load golden');
  ResetCatch;
  try
    W := PlistLoadFromText(PlistDumpToText(V, True));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  Check(Caught, 'uid xml dump raises golden');

  { None binary (probed hex) }
  W := PlistLoadFromBytes(BytesFromHex(
    '62706c6973743030000800000000000001010000000000000001' +
    '00000000000000000000000000000009'));
  Check(W.Kind = pkNull, 'none binary load golden');
  CheckStr('62706c697374303000080000000000000101000000000000000100000000000000000000000000000009',
    HexOf(PlistDumpToBytes(PlistNull, True, True)),
    'none binary dump golden');

  { sort_keys=False preserves insertion order (probed) }
  V := PlistDict;
  PlistDictSet(V, 'b', PlistInt(1));
  PlistDictSet(V, 'a', PlistInt(2));
  CheckStr(Hdr + '<plist version="1.0">' + #10 +
    '<dict>' + #10 +
    #9 + '<key>b</key>' + #10 +
    #9 + '<integer>1</integer>' + #10 +
    #9 + '<key>a</key>' + #10 +
    #9 + '<integer>2</integer>' + #10 +
    '</dict>' + #10 +
    '</plist>' + #10,
    PlistDumpToText(V, False), 'nosort xml golden');

  { load errors (probed messages) }
  ResetCatch;
  try W := PlistLoadFromBytes(TextBytes('garbage'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('EPlistError', EClass, 'garbage class golden');
  CheckStr('Invalid file', EMsg, 'garbage msg golden');

  ResetCatch;
  try
    W := PlistLoadFromText(
      '<plist><integer>abc</integer></plist>');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('invalid literal for int() with base 10: ''abc''',
    EMsg, 'bad int msg golden');

  W := PlistLoadFromText('<plist><integer>0x1F</integer></plist>');
  Check((W.Kind = pkInt) and (W.IntValue = 31),
    'hex int load golden');

  ResetCatch;
  try
    W := PlistLoadFromText(
      '<plist><dict><key>k</key></dict></plist>');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('missing value for key ''k'' at line 1', EMsg,
    'missing value msg golden');

  ResetCatch;
  try
    W := PlistLoadFromText(
      '<?xml version="1.0"?>' +
      '<!DOCTYPE plist [<!ENTITY x "y">]>' +
      '<plist><string>hi</string></plist>');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('XML entity declarations are not supported ' +
    'in plist files', EMsg, 'entity decl msg golden');

  ResetCatch;
  try
    W := PlistLoadFromBytes(BytesFromHex('62706c69737430300102'));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('Invalid file', EMsg, 'truncated binary msg golden');

  { empty plist element -> null (probed: CPython None) }
  W := PlistLoadFromText('<plist version="1.0"/>');
  Check(W.Kind = pkNull, 'empty plist null golden');

  { control char in string dump raises (probed) }
  ResetCatch;
  try
    W := PlistLoadFromText(PlistDumpToText(
      PlistString('a' + Chr(1) + 'b'), True));
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  Check(Caught, 'control char raises golden');

  { file IO roundtrip }
  ScratchFile := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_plistlib_probe.plist';
  V := PlistDict;
  PlistDictSet(V, 'k', PlistString('v'));
  PlistDumpToFile(V, ScratchFile, True);
  W := PlistLoadFromFile(ScratchFile);
  Check(PlistEqual(V, W), 'file binary roundtrip golden');
  PlistDumpToFile(V, ScratchFile, False);
  W := PlistLoadFromFile(ScratchFile);
  Check(PlistEqual(V, W), 'file xml roundtrip golden');
  DeleteFile(ScratchFile);

  ResetCatch;
  try
    W := PlistLoadFromFile(
      IncludeTrailingPathDelimiter(GetTempDir) +
      'fpc_plistlib_missing.plist');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  Check(Caught and (Pos('No such file', EMsg) > 0),
    'missing file raises golden');

  { a 32-bit real has its first byte in front, as everything in the file }
  W := PlistLib.PlistLoadFromBytes(BytesFromHex('62706c6973743030' +
    '223fc0000008000000000000010100000000000000010000000000000000' +
    '000000000000000d'));
  Check((W.Kind = pkFloat) and (W.FloatValue = 1.5), '32-bit real golden');
  { the fraction of a second keeps the zeros at its start }
  W := PlistLib.PlistDate('2020-01-01T00:00:00.050000Z');
  CheckStr('2020-01-01T00:00:00.05Z', PlistLib.PlistLoadFromBytes(
    PlistLib.PlistDumpToBytes(W, True, True)).DateValue,
    'binary date with a small fraction');

  if TestFinish <> 0 then
    Halt(1);
end.
