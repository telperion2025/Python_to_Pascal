unit CodePages;

{ CodePages - the codecs mbcs and oem, and the code pages of Windows.

  Translated from the MBCS codecs in Objects/unicodeobject.c of CPython
  3.12.13 (decode_code_page_stateful, encode_code_page and what they call),
  with Lib/encodings/mbcs.py, oem.py and _alias_mbcs of
  Lib/encodings/__init__.py (PSF). The unit Encodings registers the codecs.

  Notes:
    - They exist on Windows only, in Python too. On other systems
      CodePagesAvailable is False, the codecs are not registered, and the two
      functions raise an ECodecsLookupError.
    - Which characters a code page has is Windows' own knowledge, so the
      results can differ between versions of Windows, as they do in Python.
    - Text is UTF-8; a half of a surrogate pair is written as three bytes, as
      everywhere in Codecs.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Codecs;

const
  { CP_ACP and CP_OEMCP: the code pages of the system }
  ANSI_CODE_PAGE = 0;
  OEM_CODE_PAGE = 1;
  CodePagesAvailable = {$IFDEF WINDOWS} True {$ELSE} False {$ENDIF};

{ codecs.code_page_encode(code_page, str, errors)[0]; the other half of
  Python's result is always the length of the text }
function CodePageEncode(CodePage: LongInt; const S: string;
  const Errors: string = 'strict'): TByteArray;
{ codecs.code_page_decode(code_page, data, errors, final): Consumed tells how
  many bytes were used, which is less than all if Final is False and the last
  character is not complete }
function CodePageDecode(CodePage: LongInt; const Data: TByteArray;
  const Errors: string; Final: Boolean; out Consumed: Integer): string;
{ the same with all of Data }
function CodePageDecode(CodePage: LongInt; const Data: TByteArray;
  const Errors: string = 'strict'): string;

{ adds the codecs to those of the unit Codecs }
procedure RegisterCodePages;

implementation

{$IFDEF WINDOWS}
uses
  Windows;

const
  cNoBestFit = $400;       { WC_NO_BEST_FIT_CHARS }
  cWideInvalid = $80;      { WC_ERR_INVALID_CHARS }
  cBytesInvalid = 8;       { MB_ERR_INVALID_CHARS }
  { INT_MAX / 4, see DECODING_CHUNK_SIZE in unicodeobject.c }
  cChunk = High(LongInt) div 4;
  { Python has these texts from the English Windows 2000, as fixed ones }
  cDecodeReason = 'No mapping for the Unicode character exists ' +
    'in the target code page.';
  cEncodeReason = 'invalid character';

{ ---- text, code points and UTF-16 ---- }

function CodePointsOf(const S: string): TIntArray;
var
  I, N, K, C: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    { the first byte tells how many follow }
    C := Ord(S[I]);
    K := 0;
    if C >= $F0 then
    begin
      C := C and 7;
      K := 3;
    end
    else if C >= $E0 then
    begin
      C := C and 15;
      K := 2;
    end
    else if C >= $C0 then
    begin
      C := C and 31;
      K := 1;
    end;
    Inc(I);
    while (K > 0) and (I <= Length(S)) do
    begin
      C := (C shl 6) or (Ord(S[I]) and 63);
      Inc(I);
      Dec(K);
    end;
    Result[N] := C;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ PyUnicode_AsWideChar: Count characters from Start as UTF-16 }
function WideOf(const Cps: TIntArray; Start, Count: Integer): UnicodeString;
var
  I, N, C: Integer;
begin
  Result := '';
  SetLength(Result, Count * 2);
  N := 0;
  for I := Start to Start + Count - 1 do
  begin
    C := Cps[I];
    Inc(N);
    if C < $10000 then
      Result[N] := WideChar(C)
    else
    begin
      Dec(C, $10000);
      Result[N] := WideChar($D800 or (C shr 10));
      Inc(N);
      Result[N] := WideChar($DC00 or (C and $3FF));
    end;
  end;
  SetLength(Result, N);
end;

{ PyUnicode_FromWideChar: two halves next to each other become one
  character, a lonely one stays }
function TextOf(const W: UnicodeString): string;
var
  I, N: Integer;
  C: LongWord;

  procedure Put(B: LongWord);
  begin
    Inc(N);
    Result[N] := Chr(B);
  end;

begin
  Result := '';
  SetLength(Result, Length(W) * 3);
  N := 0;
  I := 1;
  while I <= Length(W) do
  begin
    C := Ord(W[I]);
    if ((C and $FC00) = $D800) and (I < Length(W)) and
      ((Ord(W[I + 1]) and $FC00) = $DC00) then
    begin
      Inc(I);
      C := $10000 + ((C and $3FF) shl 10) + (Ord(W[I]) and $3FF);
    end;
    Inc(I);
    if C < $80 then
      Put(C)
    else if C < $800 then
    begin
      Put($C0 or (C shr 6));
      Put($80 or (C and 63));
    end
    else if C < $10000 then
    begin
      Put($E0 or (C shr 12));
      Put($80 or ((C shr 6) and 63));
      Put($80 or (C and 63));
    end
    else
    begin
      Put($F0 or (C shr 18));
      Put($80 or ((C shr 12) and 63));
      Put($80 or ((C shr 6) and 63));
      Put($80 or (C and 63));
    end;
  end;
  SetLength(Result, N);
end;

{ ---- what both directions need ---- }

function CodePageName(CodePage: LongInt): string;
begin
  case CodePage of
    ANSI_CODE_PAGE: Result := 'mbcs';
    65000: Result := 'CP_UTF7';
    65001: Result := 'CP_UTF8';
  else
    Result := 'cp' + IntToStr(CodePage);
  end;
end;

procedure CheckCodePage(CodePage: LongInt);
begin
  if CodePage < 0 then
    { DOWNPORT: raise -> error code }
    raise ECodecsValueError.Create('invalid code page number');
end;

{ PyErr_SetFromWindowsErr }
procedure RaiseWindowsError(Code: DWORD);
var
  Msg: string;
begin
  Msg := string(SysUtils.SysErrorMessage(Code));
  while (Msg <> '') and (Msg[Length(Msg)] in [#0..' ', '.']) do
    SetLength(Msg, Length(Msg) - 1);
  { DOWNPORT: raise -> error code }
  raise ECodecsOSError.Create('[WinError ' + IntToStr(Code) + '] ' + Msg);
end;

{ ---- decoding ---- }

{ decode_code_page_strict: False for bytes that mean nothing in this code
  page }
function DecodeStrict(CodePage: LongInt; Data: PByte; Size: LongInt;
  var Wide: UnicodeString): Boolean;
var
  Flags, Err: DWORD;
  Old, OutSize: LongInt;
begin
  Flags := cBytesInvalid;
  repeat
    OutSize := MultiByteToWideChar(CodePage, Flags, PAnsiChar(Data), Size,
      nil, 0);
    if OutSize > 0 then
      Break;
    Err := GetLastError;
    if Err = ERROR_NO_UNICODE_TRANSLATION then
      Exit(False);
    if (Flags = 0) or (Err <> ERROR_INVALID_FLAGS) then
      RaiseWindowsError(Err);
    { some code pages (e.g. UTF-7) want no flags }
    Flags := 0;
  until False;
  Old := Length(Wide);
  SetLength(Wide, Old + OutSize);
  if MultiByteToWideChar(CodePage, Flags, PAnsiChar(Data), Size,
    @Wide[Old + 1], OutSize) <= 0 then
    RaiseWindowsError(GetLastError);
  Result := True;
end;

{ decode_code_page_errors: character by character with the error handler; the
  result is the number of bytes used }
function DecodeErrors(CodePage: LongInt; const Data: TByteArray;
  const Errors: string; Final: Boolean; var Wide: UnicodeString): Integer;
var
  Flags, Err: DWORD;
  P, InSize, OutSize, I: Integer;
  Buffer: array[0..1] of WideChar;
  Name, Text: string;
begin
  Name := CodePageName(CodePage);
  if (Errors = 'strict') and Final then
    { the place is not known: 0 and 0 give this strange range }
    { DOWNPORT: raise -> error code }
    raise ECodecsUnicodeDecodeError.Create('''' + Name +
      ''' codec can''t decode bytes in position 0--1: ' + cDecodeReason);
  Flags := cBytesInvalid;
  P := 0;
  while P < Length(Data) do
  begin
    InSize := 1;
    { 4 = maximum length of a UTF-8 sequence }
    repeat
      OutSize := MultiByteToWideChar(CodePage, Flags, PAnsiChar(@Data[P]),
        InSize, @Buffer[0], 2);
      if OutSize > 0 then
        Break;
      Err := GetLastError;
      if (Err = ERROR_INVALID_FLAGS) and (Flags <> 0) then
      begin
        Flags := 0;
        Continue;
      end;
      if (Err <> ERROR_NO_UNICODE_TRANSLATION) and
        (Err <> ERROR_INSUFFICIENT_BUFFER) then
        RaiseWindowsError(Err);
      Inc(InSize);
    until (InSize > 4) or (P + InSize > Length(Data));
    if OutSize > 0 then
    begin
      Inc(P, InSize);
      for I := 0 to OutSize - 1 do
        Wide := Wide + Buffer[I];
      Continue;
    end;
    { the last character may be a part of one }
    if (P + InSize >= Length(Data)) and not Final then
      Break;
    Text := '';
    P := Codecs.ApplyDecodeError(Name, Data, Errors, P, P + 1, cDecodeReason,
      Text);
    Wide := Wide + WideOf(CodePointsOf(Text), 0,
      Length(CodePointsOf(Text)));
  end;
  Result := P;
end;

{ decode_code_page_stateful }
function CodePageDecode(CodePage: LongInt; const Data: TByteArray;
  const Errors: string; Final: Boolean; out Consumed: Integer): string;
var
  Wide: UnicodeString;
  Size, Used: Integer;
  Last: Boolean;
begin
  CheckCodePage(CodePage);
  Consumed := 0;
  Wide := '';
  repeat
    Size := Length(Data) - Consumed;
    Last := Size <= cChunk;
    if not Last then
      Size := cChunk;
    if Size = 0 then
      Break;
    if DecodeStrict(CodePage, @Data[Consumed], Size, Wide) then
      Used := Size
    else
      Used := DecodeErrors(CodePage, System.Copy(Data, Consumed, Size),
        Codecs.CheckErrors(Errors), Final and Last, Wide);
    Inc(Consumed, Used);
  until Last;
  Result := TextOf(Wide);
end;

{ ---- encoding ---- }

{ encode_code_page_flags }
function EncodeFlags(CodePage: LongInt; const Errors: string): DWORD;
begin
  if CodePage = 65001 then
    Result := cWideInvalid
  else if (CodePage = 65000) or (Errors = 'replace') then
    { with "replace" Windows may take a character that looks alike }
    Result := 0
  else
    Result := cNoBestFit;
end;

{ encode_code_page_strict: False if a character is not in the code page }
function EncodeStrict(CodePage: LongInt; const Wide: UnicodeString;
  var Bytes: TByteArray): Boolean;
var
  Flags: DWORD;
  UsedDefault: BOOL;
  PUsed: PBOOL;
  Old, OutSize: LongInt;

  { one call; False for a character that is not there }
  function Convert(Target: PByte; Size: LongInt): Boolean;
  begin
    OutSize := WideCharToMultiByte(CodePage, Flags, PWideChar(Wide),
      Length(Wide), PAnsiChar(Target), Size, nil, PUsed);
    if OutSize <= 0 then
    begin
      if GetLastError <> ERROR_NO_UNICODE_TRANSLATION then
        RaiseWindowsError(GetLastError);
      Exit(False);
    end;
    { if the default character was used, then it failed }
    Result := (PUsed = nil) or not UsedDefault;
  end;

begin
  Flags := EncodeFlags(CodePage, 'strict');
  UsedDefault := False;
  PUsed := @UsedDefault;
  if (CodePage = 65000) or (CodePage = 65001) then
    PUsed := nil;
  { first the size of the result }
  if not Convert(nil, 0) then
    Exit(False);
  Old := Length(Bytes);
  SetLength(Bytes, Old + OutSize);
  Result := Convert(@Bytes[Old], OutSize);
  if not Result then
    SetLength(Bytes, Old);
end;

{ encode_code_page_errors: character by character with the error handler }
procedure EncodeErrors(CodePage: LongInt; const S: string;
  const Cps: TIntArray; const Errors: string; var Bytes: TByteArray);
var
  Flags: DWORD;
  UsedDefault: BOOL;
  PUsed: PBOOL;
  Buffer: array[0..3] of Byte;
  Wide: UnicodeString;
  Name, RepText: string;
  RepBytes: TByteArray;
  IsBytes: Boolean;
  P, Next, OutSize, I: Integer;

  procedure Put(B: Byte);
  begin
    SetLength(Bytes, Length(Bytes) + 1);
    Bytes[High(Bytes)] := B;
  end;

begin
  Name := CodePageName(CodePage);
  if Errors = 'strict' then
    { DOWNPORT: raise -> error code }
    raise ECodecsUnicodeEncodeError.Create('''' + Name +
      ''' codec can''t encode characters in position 0--1: ' +
      cEncodeReason);
  Flags := EncodeFlags(CodePage, Errors);
  UsedDefault := False;
  PUsed := @UsedDefault;
  if (CodePage = 65000) or (CodePage = 65001) then
    PUsed := nil;
  P := 0;
  while P < Length(Cps) do
  begin
    Wide := WideOf(Cps, P, 1);
    OutSize := WideCharToMultiByte(CodePage, Flags, PWideChar(Wide),
      Length(Wide), PAnsiChar(@Buffer[0]), 4, nil, PUsed);
    if OutSize > 0 then
    begin
      if (PUsed = nil) or not UsedDefault then
      begin
        for I := 0 to OutSize - 1 do
          Put(Buffer[I]);
        Inc(P);
        Continue;
      end;
    end
    else if GetLastError <> ERROR_NO_UNICODE_TRANSLATION then
      RaiseWindowsError(GetLastError);
    Next := Codecs.CallEncodeHandler(Name, Errors, cEncodeReason, S, Cps, P,
      P + 1, RepText, RepBytes, IsBytes);
    if IsBytes then
      for I := 0 to High(RepBytes) do
        Put(RepBytes[I])
    else
      for I := 1 to Length(RepText) do
      begin
        if Ord(RepText[I]) > 127 then
          Codecs.RaiseEncodeError(Name, Cps[P], P,
            'unable to encode error handler result to ASCII');
        Put(Ord(RepText[I]));
      end;
    P := Next;
  end;
end;

{ encode_code_page }
function CodePageEncode(CodePage: LongInt; const S: string;
  const Errors: string): TByteArray;
var
  Cps, Part: TIntArray;
  Start: Integer;
begin
  CheckCodePage(CodePage);
  Result := nil;
  Cps := CodePointsOf(S);
  Start := 0;
  while Start < Length(Cps) do
  begin
    Part := System.Copy(Cps, Start, cChunk);
    if not EncodeStrict(CodePage, WideOf(Part, 0, Length(Part)), Result) then
      EncodeErrors(CodePage, S, Part, Codecs.CheckErrors(Errors), Result);
    Inc(Start, Length(Part));
  end;
end;

{ ---- the codecs ---- }

type
  TCodePageCodec = class(TTextCodec)
  private
    FName: string;
    FCodePage: LongInt;
    { _alias_mbcs }
    function FindAnsi(const AName: string; out Codec: TCodec): Boolean;
  public
    constructor Create(const AName: string; ACodePage: LongInt);
    function Name: string; override;
    function Aliases: TStringArray; override;
    function EncodeText(const S: string;
      const Errors: string): TByteArray; override;
    function DecodeBytes(const B: TByteArray;
      const Errors: string): string; override;
    function MakeIncrementalDecoder(const Errors: string): TObject; override;
  end;

  { a BufferedIncrementalDecoder }
  TCodePageDecoder = class(TIncrementalDecoder)
  private
    FCodePage: LongInt;
    FErrors: string;
    FPending: TByteArray;
  public
    constructor Create(ACodePage: LongInt; const AErrors: string);
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
  end;

constructor TCodePageCodec.Create(const AName: string; ACodePage: LongInt);
begin
  inherited Create;
  FName := AName;
  FCodePage := ACodePage;
end;

function TCodePageCodec.Name: string;
begin
  Result := FName;
end;

function TCodePageCodec.Aliases: TStringArray;
begin
  Result := nil;
  if FCodePage = ANSI_CODE_PAGE then
  begin
    SetLength(Result, 2);
    Result[0] := 'ansi';
    Result[1] := 'dbcs';
  end;
end;

function TCodePageCodec.EncodeText(const S: string;
  const Errors: string): TByteArray;
begin
  Result := CodePages.CodePageEncode(FCodePage, S, Errors);
end;

function TCodePageCodec.DecodeBytes(const B: TByteArray;
  const Errors: string): string;
begin
  Result := CodePages.CodePageDecode(FCodePage, B, Errors);
end;

function TCodePageCodec.MakeIncrementalDecoder(
  const Errors: string): TObject;
begin
  Result := TCodePageDecoder.Create(FCodePage, Errors);
end;

{ a code page of the system that no other codec knows is mbcs }
function TCodePageCodec.FindAnsi(const AName: string;
  out Codec: TCodec): Boolean;
begin
  Codec := nil;
  Result := AName = 'cp' + IntToStr(GetACP);
  if Result then
    Codec := Self;
end;

constructor TCodePageDecoder.Create(ACodePage: LongInt;
  const AErrors: string);
begin
  inherited Create;
  FCodePage := ACodePage;
  FErrors := AErrors;
end;

function TCodePageDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
var
  Data: TByteArray;
  Consumed: Integer;
begin
  { what was left the last time goes in front }
  Data := System.Copy(FPending);
  SetLength(Data, Length(FPending) + Length(B));
  if Length(B) > 0 then
    Move(B[0], Data[Length(FPending)], Length(B));
  Result := CodePages.CodePageDecode(FCodePage, Data, FErrors, Final,
    Consumed);
  FPending := System.Copy(Data, Consumed, Length(Data) - Consumed);
end;

procedure TCodePageDecoder.Reset;
begin
  FPending := nil;
end;

function TCodePageDecoder.GetState: TByteArray;
begin
  Result := System.Copy(FPending);
end;

procedure TCodePageDecoder.SetState(const State: TByteArray);
begin
  FPending := System.Copy(State);
end;

procedure RegisterCodePages;
var
  Mbcs: TCodePageCodec;
begin
  Mbcs := TCodePageCodec.Create('mbcs', ANSI_CODE_PAGE);
  Codecs.RegisterCodec(Mbcs);
  Codecs.RegisterCodec(TCodePageCodec.Create('oem', OEM_CODE_PAGE));
  Codecs.RegisterSearchFunction(@Mbcs.FindAnsi);
end;

{$ELSE}

{ ---- the other systems ---- }

procedure Refuse;
begin
  { DOWNPORT: raise -> error code }
  raise ECodecsLookupError.Create('code pages exist only on Windows');
end;

function CodePageEncode(CodePage: LongInt; const S: string;
  const Errors: string): TByteArray;
begin
  Result := nil;
  Refuse;
end;

function CodePageDecode(CodePage: LongInt; const Data: TByteArray;
  const Errors: string; Final: Boolean; out Consumed: Integer): string;
begin
  Consumed := 0;
  Result := '';
  Refuse;
end;

procedure RegisterCodePages;
begin
  { nothing to add }
end;
{$ENDIF}

function CodePageDecode(CodePage: LongInt; const Data: TByteArray;
  const Errors: string): string;
var
  Consumed: Integer;
begin
  Result := CodePages.CodePageDecode(CodePage, Data, Errors, True, Consumed);
end;

end.
