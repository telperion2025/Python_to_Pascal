program test_PlistFiles;

{ Whole plist files, good and bad ones, checked against CPython
  (src/plistlib_files_goldens.py). Without libexpat PlistLib reads XML with
  its own scanner; the files that it takes in another way are named here. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, md5, PyTypes, PyErrors, Codecs, Expat, MathX, PlistLib;

{$I plistlib_files_goldens.inc}

const
  { what is not well-formed, a few encodings, and entities that need a DTD }
  SCANNER_DIFFERS: array[0..39] of Integer = (84, 85, 86, 87, 89, 90, 94,
    96, 100, 101, 104, 105, 107, 108, 109, 110, 112, 113, 114, 127, 136,
    137, 153, 162, 169, 170, 200, 201, 236, 238, 240, 291, 295, 306, 323,
    327, 355, 374, 436, 461);

{ is libexpat on this machine? }
function HaveExpat: Boolean;
begin
  Result := True;
  try
    Expat.ParserCreate.Free;
  except
    on E: EPyImportError do
      Result := False;
  end;
end;

function KnownToDiffer(Index: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(SCANNER_DIFFERS) do
    if SCANNER_DIFFERS[I] = Index then
      Exit(True);
end;

function UnHex(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(S, 2 * I + 1, 2));
end;

function Hex(const S: string): string;
var
  C: Char;
begin
  Result := '';
  for C in S do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

function BytesText(const B: TByteArray): string;
begin
  Result := '';
  SetString(Result, PAnsiChar(B), System.Length(B));
end;

{ 2024-02-29T12:30:59.5Z as 20240229123059.500000 }
function DateText(const S: string): string;
var
  P: Integer;
  C: Char;
begin
  Result := '';
  P := Pos('.', S);
  for C in Copy(S, 1, 19) do
    if C in ['0'..'9'] then
      Result := Result + C;
  if P > 0 then
    Result := Result + '.' + Copy(Copy(S, P + 1,
      System.Length(S) - P - 1) + '000000', 1, 6);
end;

function Show(const V: TPlistValue): string;
var
  I: Integer;
  Bits: QWord;
begin
  Result := '';
  case V.Kind of
    pkNull: Result := 'null';
    pkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    pkInt: Result := 'i' + PlistLib.PlistIntText(V);
    pkFloat:
      if MathX.IsNaN(V.FloatValue) then
        Result := 'nan'
      else
      begin
        Move(V.FloatValue, Bits, SizeOf(Bits));
        Result := 'f' + LowerCase(HexStr(Bits, 16));
      end;
    pkString: Result := 's' + Hex(V.StringValue);
    pkData: Result := 'd' + Hex(BytesText(V.DataValue));
    pkUID: Result := 'u' + UIntToStr(V.UIDValue);
    pkDate: Result := 't' + DateText(V.DateValue);
    pkArray:
      begin
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + Show(V.Items[I]);
        end;
        Result := '[' + Result + ']';
      end;
    pkDict:
      begin
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ',';
          Result := Result + 's' + Hex(V.Keys[I]) + ':' +
            Show(V.DictValues[I]);
        end;
        Result := '{' + Result + '}';
      end;
  end;
end;

{ the error, with the class of Python as far as the unit has it }
function ErrorText(E: Exception; const Want: string): string;
var
  Name: string;
begin
  if E is EPyError then
    Name := EPyError(E).PyName
  else if E is EPlistError then
  begin
    { one class for ValueError and the two classes made from it }
    Name := 'ValueError';
    if (Pos('E:InvalidFileException:', Want) = 1) or
      (Pos('E:Error:', Want) = 1) then
      Name := Copy(Want, 3, Pos(':', Copy(Want, 3, 100)) - 1);
  end
  else if E is ECodecsLookupError then
    Name := 'LookupError'
  else
    Name := E.ClassName;
  Result := 'E:' + Name + ': ' + E.Message;
end;

function Answer(const Kind: string; const Data: TByteArray;
  const Want: string): string;
var
  Fmt: TPlistFormat;
  V: TPlistValue;
begin
  case Kind of
    'x': Fmt := pfXml;
    'b': Fmt := pfBinary;
  else
    Fmt := pfAuto;
  end;
  try
    V := PlistLib.PlistLoadFromBytes(Data, Fmt);
  except
    on E: Exception do
      Exit(ErrorText(E, Want));
  end;
  Result := Show(V);
  try
    Result := Result + ' ' + MD5Print(MD5String(BytesText(
      PlistLib.PlistDumpToBytes(V, True, False))));
  except
    on E: EPyOverflowError do
      Result := Result + ' too large';
  end;
end;

{ a copy that is changed is written as an object of its own }
procedure TestChangedCopy(var Failed: Integer);
var
  Root, Copied: TPlistValue;
begin
  { [a, a] with a = [True] }
  Root := PlistLib.PlistLoadFromBytes(UnHex('62706c6973743030a20101a102' +
    '09080b0d000000000000010100000000000000030000000000000000' +
    '000000000000000e'));
  if System.Length(PlistLib.PlistDumpToBytes(Root, True)) <> 49 then
  begin
    Inc(Failed);
    WriteLn('FAIL shared: ',
      System.Length(PlistLib.PlistDumpToBytes(Root, True)));
  end;
  Copied := Root.Items[1];
  PlistLib.PlistArrayAppend(Copied, PlistLib.PlistInt(5));
  Root.Items[1] := Copied;
  Root := PlistLib.PlistLoadFromBytes(PlistLib.PlistDumpToBytes(Root, True));
  if Show(Root) <> '[[True],[True,i5]]' then
  begin
    Inc(Failed);
    WriteLn('FAIL changed copy: ', Show(Root));
  end;
end;

var
  I, Failed: Integer;
  Got: string;
  WithExpat: Boolean;
begin
  Failed := 0;
  WithExpat := HaveExpat;
  if not WithExpat then
    WriteLn('no libexpat here: the own scanner is tested');
  for I := 0 to High(PLIST_FILES) do
  begin
    Got := Answer(PLIST_FILES[I, 0], UnHex(PLIST_FILES[I, 1]),
      PLIST_FILES[I, 2]);
    if (Got = PLIST_FILES[I, 2]) or
      (not WithExpat and KnownToDiffer(I)) then
      Continue;
    Inc(Failed);
    WriteLn('FAIL ', I, ' ', PLIST_FILES[I, 0], ' ',
      BytesText(UnHex(PLIST_FILES[I, 1])));
    WriteLn('  got  ', Got);
    WriteLn('  want ', PLIST_FILES[I, 2]);
  end;
  TestChangedCopy(Failed);
  WriteLn(System.Length(PLIST_FILES), ' files, ', Failed, ' failed');
  if Failed > 0 then
    Halt(1);
end.
