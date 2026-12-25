unit Binascii;

{ Binascii - Free Pascal port of Python's binascii module.

  Transliterated from CPython 3.12 Modules/binascii.c and the
  separator logic of Python/pystrhex.c (_Py_strhex_impl, bytes
  result). Every function of the 3.12 module is ported:
  a2b_uu/b2a_uu, a2b_base64/b2a_base64, crc_hqx, crc32,
  b2a_hex/hexlify (with sep/bytes_per_sep), a2b_hex/unhexlify,
  a2b_qp/b2a_qp, and the Error/Incomplete exceptions. The CRC
  tables are copied from binascii.c (crc32 gives the same
  results as the zlib build).

  Documented FPC adaptations:
    - Python bytes are TByteArray (PyTypes, as in Base64X and
      Quopri). The a2b_* functions also accept an ASCII str
      (CPython's ascii_buffer_converter): the string overloads
      take a Pascal string as UTF-8 text and raise
      EBinasciiValueError 'string argument should contain only
      ASCII characters' for any byte >= $80.
    - sep for b2a_hex/hexlify is a TByteArray (bytes sep) or a
      string (str sep, UTF-8, counted in code points; a code
      point above U+00FF raises 'sep must be ASCII.' because
      CPython checks the string kind). The TypeError for other
      sep types and the OverflowError for crc/bytes_per_sep
      values outside C ranges are unreachable through the
      Pascal types; crc arguments are LongWord, matching
      CPython's bitwise (masked) conversion for in-range values.
    - binascii.Error is EBinasciiError, a subclass of
      EBinasciiValueError (CPython: Error subclasses ValueError).
      Incomplete is declared as EBinasciiIncomplete; like
      CPython 3.12, nothing raises it.
    - a2b_uu of empty input reads the terminating NUL CPython's
      buffers carry, giving 32 zero bytes; this is reproduced.
    - The MemoryError paths for lengths near PY_SSIZE_T_MAX are
      not reproduced. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EBinasciiValueError = class(Exception);
  EBinasciiError = class(EBinasciiValueError);
  EBinasciiIncomplete = class(Exception);

function A2bUu(const Data: TByteArray): TByteArray; overload;
function A2bUu(const Data: string): TByteArray; overload;
function B2aUu(const Data: TByteArray; Backtick: Boolean = False): TByteArray;
function A2bBase64(const Data: TByteArray;
  StrictMode: Boolean = False): TByteArray; overload;
function A2bBase64(const Data: string;
  StrictMode: Boolean = False): TByteArray; overload;
function B2aBase64(const Data: TByteArray;
  Newline: Boolean = True): TByteArray;
function CrcHqx(const Data: TByteArray; Crc: LongWord): LongWord;
function Crc32(const Data: TByteArray; Crc: LongWord = 0): LongWord;
function B2aHex(const Data: TByteArray): TByteArray; overload;
function B2aHex(const Data: TByteArray; const Sep: TByteArray;
  BytesPerSep: LongInt = 1): TByteArray; overload;
function B2aHex(const Data: TByteArray; const Sep: string;
  BytesPerSep: LongInt = 1): TByteArray; overload;
function Hexlify(const Data: TByteArray): TByteArray; overload;
function Hexlify(const Data: TByteArray; const Sep: TByteArray;
  BytesPerSep: LongInt = 1): TByteArray; overload;
function Hexlify(const Data: TByteArray; const Sep: string;
  BytesPerSep: LongInt = 1): TByteArray; overload;
function A2bHex(const HexStr: TByteArray): TByteArray; overload;
function A2bHex(const HexStr: string): TByteArray; overload;
function Unhexlify(const HexStr: TByteArray): TByteArray; overload;
function Unhexlify(const HexStr: string): TByteArray; overload;
function A2bQp(const Data: TByteArray;
  Header: Boolean = False): TByteArray; overload;
function A2bQp(const Data: string;
  Header: Boolean = False): TByteArray; overload;
function B2aQp(const Data: TByteArray; Quotetabs: Boolean = False;
  Istext: Boolean = True; Header: Boolean = False): TByteArray;

implementation

const
  Base64Pad = Ord('=');
  MaxLineSize = 76;
  B2aBase64Table: string =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  HexDigitsLower: string = '0123456789abcdef';
  HexDigitsUpper: string = '0123456789ABCDEF';

  { the remainder for each value of a byte, for the checksum of BinHex
    (polynomial 1021) }
  CrcTabHqx: array[0..255] of Word = (
    $0000, $1021, $2042, $3063, $4084, $50A5, $60C6, $70E7,
    $8108, $9129, $A14A, $B16B, $C18C, $D1AD, $E1CE, $F1EF,
    $1231, $0210, $3273, $2252, $52B5, $4294, $72F7, $62D6,
    $9339, $8318, $B37B, $A35A, $D3BD, $C39C, $F3FF, $E3DE,
    $2462, $3443, $0420, $1401, $64E6, $74C7, $44A4, $5485,
    $A56A, $B54B, $8528, $9509, $E5EE, $F5CF, $C5AC, $D58D,
    $3653, $2672, $1611, $0630, $76D7, $66F6, $5695, $46B4,
    $B75B, $A77A, $9719, $8738, $F7DF, $E7FE, $D79D, $C7BC,
    $48C4, $58E5, $6886, $78A7, $0840, $1861, $2802, $3823,
    $C9CC, $D9ED, $E98E, $F9AF, $8948, $9969, $A90A, $B92B,
    $5AF5, $4AD4, $7AB7, $6A96, $1A71, $0A50, $3A33, $2A12,
    $DBFD, $CBDC, $FBBF, $EB9E, $9B79, $8B58, $BB3B, $AB1A,
    $6CA6, $7C87, $4CE4, $5CC5, $2C22, $3C03, $0C60, $1C41,
    $EDAE, $FD8F, $CDEC, $DDCD, $AD2A, $BD0B, $8D68, $9D49,
    $7E97, $6EB6, $5ED5, $4EF4, $3E13, $2E32, $1E51, $0E70,
    $FF9F, $EFBE, $DFDD, $CFFC, $BF1B, $AF3A, $9F59, $8F78,
    $9188, $81A9, $B1CA, $A1EB, $D10C, $C12D, $F14E, $E16F,
    $1080, $00A1, $30C2, $20E3, $5004, $4025, $7046, $6067,
    $83B9, $9398, $A3FB, $B3DA, $C33D, $D31C, $E37F, $F35E,
    $02B1, $1290, $22F3, $32D2, $4235, $5214, $6277, $7256,
    $B5EA, $A5CB, $95A8, $8589, $F56E, $E54F, $D52C, $C50D,
    $34E2, $24C3, $14A0, $0481, $7466, $6447, $5424, $4405,
    $A7DB, $B7FA, $8799, $97B8, $E75F, $F77E, $C71D, $D73C,
    $26D3, $36F2, $0691, $16B0, $6657, $7676, $4615, $5634,
    $D94C, $C96D, $F90E, $E92F, $99C8, $89E9, $B98A, $A9AB,
    $5844, $4865, $7806, $6827, $18C0, $08E1, $3882, $28A3,
    $CB7D, $DB5C, $EB3F, $FB1E, $8BF9, $9BD8, $ABBB, $BB9A,
    $4A75, $5A54, $6A37, $7A16, $0AF1, $1AD0, $2AB3, $3A92,
    $FD2E, $ED0F, $DD6C, $CD4D, $BDAA, $AD8B, $9DE8, $8DC9,
    $7C26, $6C07, $5C64, $4C45, $3CA2, $2C83, $1CE0, $0CC1,
    $EF1F, $FF3E, $CF5D, $DF7C, $AF9B, $BFBA, $8FD9, $9FF8,
    $6E17, $7E36, $4E55, $5E74, $2E93, $3EB2, $0ED1, $1EF0
  );

  { the same for the CRC-32 of zip and PNG (polynomial EDB88320, bits in
    reverse) }
  Crc32Tab: array[0..255] of LongWord = (
    $00000000, $77073096, $EE0E612C, $990951BA, $076DC419, $706AF48F, $E963A535, $9E6495A3,
    $0EDB8832, $79DCB8A4, $E0D5E91E, $97D2D988, $09B64C2B, $7EB17CBD, $E7B82D07, $90BF1D91,
    $1DB71064, $6AB020F2, $F3B97148, $84BE41DE, $1ADAD47D, $6DDDE4EB, $F4D4B551, $83D385C7,
    $136C9856, $646BA8C0, $FD62F97A, $8A65C9EC, $14015C4F, $63066CD9, $FA0F3D63, $8D080DF5,
    $3B6E20C8, $4C69105E, $D56041E4, $A2677172, $3C03E4D1, $4B04D447, $D20D85FD, $A50AB56B,
    $35B5A8FA, $42B2986C, $DBBBC9D6, $ACBCF940, $32D86CE3, $45DF5C75, $DCD60DCF, $ABD13D59,
    $26D930AC, $51DE003A, $C8D75180, $BFD06116, $21B4F4B5, $56B3C423, $CFBA9599, $B8BDA50F,
    $2802B89E, $5F058808, $C60CD9B2, $B10BE924, $2F6F7C87, $58684C11, $C1611DAB, $B6662D3D,
    $76DC4190, $01DB7106, $98D220BC, $EFD5102A, $71B18589, $06B6B51F, $9FBFE4A5, $E8B8D433,
    $7807C9A2, $0F00F934, $9609A88E, $E10E9818, $7F6A0DBB, $086D3D2D, $91646C97, $E6635C01,
    $6B6B51F4, $1C6C6162, $856530D8, $F262004E, $6C0695ED, $1B01A57B, $8208F4C1, $F50FC457,
    $65B0D9C6, $12B7E950, $8BBEB8EA, $FCB9887C, $62DD1DDF, $15DA2D49, $8CD37CF3, $FBD44C65,
    $4DB26158, $3AB551CE, $A3BC0074, $D4BB30E2, $4ADFA541, $3DD895D7, $A4D1C46D, $D3D6F4FB,
    $4369E96A, $346ED9FC, $AD678846, $DA60B8D0, $44042D73, $33031DE5, $AA0A4C5F, $DD0D7CC9,
    $5005713C, $270241AA, $BE0B1010, $C90C2086, $5768B525, $206F85B3, $B966D409, $CE61E49F,
    $5EDEF90E, $29D9C998, $B0D09822, $C7D7A8B4, $59B33D17, $2EB40D81, $B7BD5C3B, $C0BA6CAD,
    $EDB88320, $9ABFB3B6, $03B6E20C, $74B1D29A, $EAD54739, $9DD277AF, $04DB2615, $73DC1683,
    $E3630B12, $94643B84, $0D6D6A3E, $7A6A5AA8, $E40ECF0B, $9309FF9D, $0A00AE27, $7D079EB1,
    $F00F9344, $8708A3D2, $1E01F268, $6906C2FE, $F762575D, $806567CB, $196C3671, $6E6B06E7,
    $FED41B76, $89D32BE0, $10DA7A5A, $67DD4ACC, $F9B9DF6F, $8EBEEFF9, $17B7BE43, $60B08ED5,
    $D6D6A3E8, $A1D1937E, $38D8C2C4, $4FDFF252, $D1BB67F1, $A6BC5767, $3FB506DD, $48B2364B,
    $D80D2BDA, $AF0A1B4C, $36034AF6, $41047A60, $DF60EFC3, $A867DF55, $316E8EEF, $4669BE79,
    $CB61B38C, $BC66831A, $256FD2A0, $5268E236, $CC0C7795, $BB0B4703, $220216B9, $5505262F,
    $C5BA3BBE, $B2BD0B28, $2BB45A92, $5CB36A04, $C2D7FFA7, $B5D0CF31, $2CD99E8B, $5BDEAE1D,
    $9B64C2B0, $EC63F226, $756AA39C, $026D930A, $9C0906A9, $EB0E363F, $72076785, $05005713,
    $95BF4A82, $E2B87A14, $7BB12BAE, $0CB61B38, $92D28E9B, $E5D5BE0D, $7CDCEFB7, $0BDBDF21,
    $86D3D2D4, $F1D4E242, $68DDB3F8, $1FDA836E, $81BE16CD, $F6B9265B, $6FB077E1, $18B74777,
    $88085AE6, $FF0F6A70, $66063BCA, $11010B5C, $8F659EFF, $F862AE69, $616BFFD3, $166CCF45,
    $A00AE278, $D70DD2EE, $4E048354, $3903B3C2, $A7672661, $D06016F7, $4969474D, $3E6E77DB,
    $AED16A4A, $D9D65ADC, $40DF0B66, $37D83BF0, $A9BCAE53, $DEBB9EC5, $47B2CF7F, $30B5FFE9,
    $BDBDF21C, $CABAC28A, $53B39330, $24B4A3A6, $BAD03605, $CDD70693, $54DE5729, $23D967BF,
    $B3667A2E, $C4614AB8, $5D681B02, $2A6F2B94, $B40BBE37, $C30C8EA1, $5A05DF1B, $2D02EF8D
  );

{ table_a2b_base64: 255 marks non-alphabet bytes. }
function A2bBase64Value(B: Byte): Byte;
begin
  case Chr(B) of
    'A'..'Z': Result := B - Ord('A');
    'a'..'z': Result := B - Ord('a') + 26;
    '0'..'9': Result := B - Ord('0') + 52;
    '+': Result := 62;
    '/': Result := 63;
  else
    Result := 255;
  end;
end;

{ _PyLong_DigitValue: 0-9 and letters (either case) map to
  0..35, everything else to 37. }
function DigitValue(B: Byte): Byte;
begin
  case Chr(B) of
    '0'..'9': Result := B - Ord('0');
    'a'..'z': Result := B - Ord('a') + 10;
    'A'..'Z': Result := B - Ord('A') + 10;
  else
    Result := 37;
  end;
end;

{ ascii_buffer_converter for str arguments. }
function AsciiBuffer(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
  begin
    if Ord(S[I]) > 127 then
      raise EBinasciiValueError.Create(
        'string argument should contain only ASCII characters');
    Result[I - 1] := Ord(S[I]);
  end;
end;

{ one line of uuencoded text; its first character tells how many bytes follow
  }
function A2bUu(const Data: TByteArray): TByteArray;
var
  AsciiLen, BinLen, AIdx, Out: Int64;
  LeftBits: Integer;
  LeftChar: LongWord;
  ThisCh: Byte;
begin
  Result := nil;
  { the bits that were read but not written yet }
  LeftBits := 0;
  LeftChar := 0;
  AsciiLen := Length(Data);
  { First byte: binary data length. An empty buffer still has
    CPython's terminating NUL. }
  if AsciiLen > 0 then
    BinLen := (Integer(Data[0]) - Ord(' ')) and $3F
  else
    BinLen := (0 - Ord(' ')) and $3F;
  AIdx := 1;
  Dec(AsciiLen);
  SetLength(Result, BinLen);
  Out := 0;
  while BinLen > 0 do
  begin
    if AsciiLen > 0 then
      ThisCh := Data[AIdx]
    else
      ThisCh := 0;
    { spaces at the end of a line may be lost; missing characters count as 0 }
    if (ThisCh = 10) or (ThisCh = 13) or (AsciiLen <= 0) then
      ThisCh := 0
    else
    begin
      { only the 64 characters from the space on, and the backtick for 0 }
      if (ThisCh < Ord(' ')) or (ThisCh > Ord(' ') + 64) then
        raise EBinasciiError.Create('Illegal char');
      ThisCh := (ThisCh - Ord(' ')) and $3F;
    end;
    LeftChar := (LeftChar shl 6) or ThisCh;
    Inc(LeftBits, 6);
    { a whole byte is there }
    if LeftBits >= 8 then
    begin
      Dec(LeftBits, 8);
      Result[Out] := (LeftChar shr LeftBits) and $FF;
      Inc(Out);
      { keep the bits that are left }
      LeftChar := LeftChar and ((LongWord(1) shl LeftBits) - 1);
      Dec(BinLen);
    end;
    Dec(AsciiLen);
    Inc(AIdx);
  end;
  { after the data only spaces and line ends may follow }
  while AsciiLen > 0 do
  begin
    ThisCh := Data[AIdx];
    Inc(AIdx);
    Dec(AsciiLen);
    if (ThisCh <> Ord(' ')) and (ThisCh <> Ord(' ') + 64) and
       (ThisCh <> 10) and (ThisCh <> 13) then
      raise EBinasciiError.Create('Trailing garbage');
  end;
end;

function A2bUu(const Data: string): TByteArray;
begin
  Result := A2bUu(AsciiBuffer(Data));
end;

{ one line of at most 45 bytes }
function B2aUu(const Data: TByteArray; Backtick: Boolean): TByteArray;
var
  BinLen, BIdx, Out: Int64;
  LeftBits: Integer;
  LeftChar: LongWord;
  ThisCh: Byte;
begin
  Result := nil;
  BinLen := Length(Data);
  if BinLen > 45 then
    raise EBinasciiError.Create('At most 45 bytes at once');
  { the length, the characters and the line end }
  SetLength(Result, 2 + (BinLen + 2) div 3 * 4);
  Out := 0;
  LeftBits := 0;
  LeftChar := 0;
  { a backtick in place of the space for 0, because mail programs cut spaces
    off }
  if Backtick and (BinLen = 0) then
    Result[Out] := Ord('`')
  else
    Result[Out] := Ord(' ') + BinLen;
  Inc(Out);
  BIdx := 0;
  { go on until all bits are written, with zeros at the end }
  while (BinLen > 0) or (LeftBits <> 0) do
  begin
    if BinLen > 0 then
      LeftChar := ((LeftChar shl 8) or Data[BIdx]) and $FFFFFFFF
    else
      LeftChar := (LeftChar shl 8) and $FFFFFFFF;
    Inc(LeftBits, 8);
    { one or two characters for each byte }
    while LeftBits >= 6 do
    begin
      ThisCh := (LeftChar shr (LeftBits - 6)) and $3F;
      Dec(LeftBits, 6);
      if Backtick and (ThisCh = 0) then
        Result[Out] := Ord('`')
      else
        Result[Out] := ThisCh + Ord(' ');
      Inc(Out);
    end;
    Dec(BinLen);
    Inc(BIdx);
  end;
  Result[Out] := 10;
  Inc(Out);
  SetLength(Result, Out);
end;

{ the same algorithm as in the C module, so that errors come at the same
  places }
function A2bBase64(const Data: TByteArray; StrictMode: Boolean): TByteArray;
var
  AsciiLen, I, Out: Int64;
  PaddingStarted: Boolean;
  QuadPos, Pads: Integer;
  LeftChar, ThisCh: Byte;
begin
  Result := nil;
  AsciiLen := Length(Data);
  SetLength(Result, ((AsciiLen + 3) div 4) * 3);
  Out := 0;
  PaddingStarted := False;
  if StrictMode and (AsciiLen > 0) and (Data[0] = Base64Pad) then
    raise EBinasciiError.Create('Leading padding not allowed');
  QuadPos := 0;
  LeftChar := 0;
  Pads := 0;
  I := 0;
  while I < AsciiLen do
  begin
    ThisCh := Data[I];
    if ThisCh = Base64Pad then
    begin
      PaddingStarted := True;
      if StrictMode and (QuadPos = 0) then
        raise EBinasciiError.Create('Excess padding not allowed');
      { with fewer than two characters a padding sign has no meaning }
      if QuadPos >= 2 then
      begin
        Inc(Pads);
        if QuadPos + Pads >= 4 then
        begin
          if StrictMode and (I + 1 < AsciiLen) then
            raise EBinasciiError.Create('Excess data after padding');
          SetLength(Result, Out);
          Exit;
        end;
      end;
      Inc(I);
      Continue;
    end;
    { the value of the character, 255 for one that does not belong here }
    ThisCh := A2bBase64Value(ThisCh);
    if ThisCh >= 64 then
    begin
      if StrictMode then
        raise EBinasciiError.Create('Only base64 data is allowed');
      Inc(I);
      Continue;
    end;
    if StrictMode and PaddingStarted then
      raise EBinasciiError.Create('Discontinuous padding not allowed');
    Pads := 0;
    { four characters of 6 bits give three bytes }
    case QuadPos of
      0:
        begin
          QuadPos := 1;
          LeftChar := ThisCh;
        end;
      1:
        begin
          QuadPos := 2;
          Result[Out] := Byte((LeftChar shl 2) or (ThisCh shr 4));
          Inc(Out);
          LeftChar := ThisCh and $0F;
        end;
      2:
        begin
          QuadPos := 3;
          Result[Out] := Byte((LeftChar shl 4) or (ThisCh shr 2));
          Inc(Out);
          LeftChar := ThisCh and $03;
        end;
      3:
        begin
          QuadPos := 0;
          Result[Out] := Byte((LeftChar shl 6) or ThisCh);
          Inc(Out);
          LeftChar := 0;
        end;
    end;
    Inc(I);
  end;
  if QuadPos <> 0 then
  begin
    { the number of characters follows from the bytes that were written }
    if QuadPos = 1 then
      raise EBinasciiError.CreateFmt('Invalid base64-encoded string: ' +
        'number of data characters (%d) cannot be 1 more ' +
        'than a multiple of 4', [Out div 3 * 4 + 1])
    else
      raise EBinasciiError.Create('Incorrect padding');
  end;
  SetLength(Result, Out);
end;

function A2bBase64(const Data: string; StrictMode: Boolean): TByteArray;
begin
  Result := A2bBase64(AsciiBuffer(Data), StrictMode);
end;

{ a stream of bits: 8 in, 6 out }
function B2aBase64(const Data: TByteArray; Newline: Boolean): TByteArray;
var
  I, Out: Int64;
  LeftBits: Integer;
  LeftChar: LongWord;
  ThisCh: Byte;
begin
  Result := nil;
  SetLength(Result, Length(Data) * 2 + 3);
  Out := 0;
  LeftBits := 0;
  LeftChar := 0;
  for I := 0 to High(Data) do
  begin
    LeftChar := ((LeftChar shl 8) or Data[I]) and $FFFFFFFF;
    Inc(LeftBits, 8);
    while LeftBits >= 6 do
    begin
      ThisCh := (LeftChar shr (LeftBits - 6)) and $3F;
      Dec(LeftBits, 6);
      Result[Out] := Ord(B2aBase64Table[ThisCh + 1]);
      Inc(Out);
    end;
  end;
  { one byte is left over: two characters and two padding signs }
  if LeftBits = 2 then
  begin
    Result[Out] := Ord(B2aBase64Table[((LeftChar and 3) shl 4) + 1]);
    Result[Out + 1] := Base64Pad;
    Result[Out + 2] := Base64Pad;
    Inc(Out, 3);
  end
  { two bytes are left over: three characters and one sign }
  else if LeftBits = 4 then
  begin
    Result[Out] := Ord(B2aBase64Table[((LeftChar and $F) shl 2) + 1]);
    Result[Out + 1] := Base64Pad;
    Inc(Out, 2);
  end;
  if Newline then
  begin
    Result[Out] := 10;
    Inc(Out);
  end;
  SetLength(Result, Out);
end;

{ byte by byte with the table }
function CrcHqx(const Data: TByteArray; Crc: LongWord): LongWord;
var
  I: Int64;
begin
  Crc := Crc and $FFFF;
  for I := 0 to High(Data) do
    Crc := ((Crc shl 8) and $FF00) xor CrcTabHqx[(Crc shr 8) xor Data[I]];
  Result := Crc;
end;

function Crc32(const Data: TByteArray; Crc: LongWord): LongWord;
var
  I: Int64;
begin
  { starts and ends with all bits turned around; doing the same first allows a
    checksum in several parts }
  Crc := not Crc;
  for I := 0 to High(Data) do
    Crc := Crc32Tab[(Crc xor Data[I]) and $FF] xor (Crc shr 8);
  Result := Crc xor $FFFFFFFF;
end;

{ _Py_strhex_impl with return_bytes = 1. HasSep = False is the
  sep=NULL case. }
{ a group is counted from the right when BytesPerSepGroup is positive, from
  the left when it is negative }
function StrHex(const Data: TByteArray; HasSep: Boolean; SepChar: Byte;
  BytesPerSepGroup: LongInt): TByteArray;
var
  ArgLen, ResultLen, I, J, Chunks, Chunk: Int64;
  AbsBytesPerSep, K: Int64;
  C: Byte;
begin
  Result := nil;
  ArgLen := Length(Data);
  if not HasSep then
    BytesPerSepGroup := 0;
  AbsBytesPerSep := Abs(Int64(BytesPerSepGroup));
  ResultLen := 0;
  if (BytesPerSepGroup <> 0) and (ArgLen > 0) then
    { no separator after the last group }
    ResultLen := (ArgLen - 1) div AbsBytesPerSep;
  ResultLen := ResultLen + ArgLen * 2;
  { one group only: no separator is needed }
  if AbsBytesPerSep >= ArgLen then
  begin
    BytesPerSepGroup := 0;
    AbsBytesPerSep := 0;
  end;
  SetLength(Result, ResultLen);
  if BytesPerSepGroup = 0 then
  begin
    J := 0;
    for I := 0 to ArgLen - 1 do
    begin
      C := Data[I];
      Result[J] := Ord(HexDigitsLower[(C shr 4) + 1]);
      Result[J + 1] := Ord(HexDigitsLower[(C and $0F) + 1]);
      Inc(J, 2);
    end;
  end
  else
  begin
    Chunks := (ArgLen - 1) div AbsBytesPerSep;
    { from the left: the last group may be short }
    if BytesPerSepGroup < 0 then
    begin
      I := 0;
      J := 0;
      for Chunk := 0 to Chunks - 1 do
      begin
        { a full group and its separator }
        for K := 0 to AbsBytesPerSep - 1 do
        begin
          C := Data[I];
          Inc(I);
          Result[J] := Ord(HexDigitsLower[(C shr 4) + 1]);
          Result[J + 1] := Ord(HexDigitsLower[(C and $0F) + 1]);
          Inc(J, 2);
        end;
        Result[J] := SepChar;
        Inc(J);
      end;
      { the rest }
      while I < ArgLen do
      begin
        C := Data[I];
        Inc(I);
        Result[J] := Ord(HexDigitsLower[(C shr 4) + 1]);
        Result[J + 1] := Ord(HexDigitsLower[(C and $0F) + 1]);
        Inc(J, 2);
      end;
    end
    else
    begin
      { from the right: the first group may be short, so write backwards }
      I := ArgLen - 1;
      J := ResultLen - 1;
      for Chunk := 0 to Chunks - 1 do
      begin
        for K := 0 to AbsBytesPerSep - 1 do
        begin
          C := Data[I];
          Dec(I);
          Result[J] := Ord(HexDigitsLower[(C and $0F) + 1]);
          Result[J - 1] := Ord(HexDigitsLower[(C shr 4) + 1]);
          Dec(J, 2);
        end;
        Result[J] := SepChar;
        Dec(J);
      end;
      while I >= 0 do
      begin
        C := Data[I];
        Dec(I);
        Result[J] := Ord(HexDigitsLower[(C and $0F) + 1]);
        Result[J - 1] := Ord(HexDigitsLower[(C shr 4) + 1]);
        Dec(J, 2);
      end;
    end;
  end;
end;

{ Decode a UTF-8 str sep: count code points, and return the
  first one. Invalid UTF-8 counts each stray byte as one code
  point (Pascal strings carry no other text model). }
procedure Utf8SepInfo(const S: string; out Count: Integer;
  out First: LongWord);
var
  I, N, K: Integer;
  B: Byte;
  Cp: LongWord;
begin
  Count := 0;
  First := 0;
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    { the first byte tells how many follow }
    if B < $80 then
    begin
      N := 0;
      Cp := B;
    end
    else if (B and $E0) = $C0 then
    begin
      N := 1;
      Cp := B and $1F;
    end
    else if (B and $F0) = $E0 then
    begin
      N := 2;
      Cp := B and $0F;
    end
    else if (B and $F8) = $F0 then
    begin
      N := 3;
      Cp := B and $07;
    end
    else
    begin
      N := 0;
      Cp := B;
    end;
    { cut off at the end }
    if I + N > Length(S) then
      N := 0;
    for K := 1 to N do
      Cp := (Cp shl 6) or (Ord(S[I + K]) and $3F);
    if Count = 0 then
      First := Cp;
    Inc(Count);
    Inc(I, N + 1);
  end;
end;

function B2aHex(const Data: TByteArray): TByteArray;
begin
  Result := StrHex(Data, False, 0, 0);
end;

function B2aHex(const Data: TByteArray; const Sep: TByteArray;
  BytesPerSep: LongInt): TByteArray;
begin
  if Length(Sep) <> 1 then
    raise EBinasciiValueError.Create('sep must be length 1.');
  Result := StrHex(Data, True, Sep[0], BytesPerSep);
end;

function B2aHex(const Data: TByteArray; const Sep: string;
  BytesPerSep: LongInt): TByteArray;
var
  Count: Integer;
  First: LongWord;
begin
  Utf8SepInfo(Sep, Count, First);
  if Count <> 1 then
    raise EBinasciiValueError.Create('sep must be length 1.');
  if First > $FF then
    raise EBinasciiValueError.Create('sep must be ASCII.');
  Result := StrHex(Data, True, Byte(First), BytesPerSep);
end;

function Hexlify(const Data: TByteArray): TByteArray;
begin
  Result := B2aHex(Data);
end;

function Hexlify(const Data: TByteArray; const Sep: TByteArray;
  BytesPerSep: LongInt): TByteArray;
begin
  Result := B2aHex(Data, Sep, BytesPerSep);
end;

function Hexlify(const Data: TByteArray; const Sep: string;
  BytesPerSep: LongInt): TByteArray;
begin
  Result := B2aHex(Data, Sep, BytesPerSep);
end;

{ two digits for each byte }
function A2bHex(const HexStr: TByteArray): TByteArray;
var
  ArgLen, I, J: Int64;
  Top, Bot: Byte;
begin
  Result := nil;
  ArgLen := Length(HexStr);
  if ArgLen mod 2 <> 0 then
    raise EBinasciiError.Create('Odd-length string');
  SetLength(Result, ArgLen div 2);
  I := 0;
  J := 0;
  while I < ArgLen do
  begin
    Top := DigitValue(HexStr[I]);
    Bot := DigitValue(HexStr[I + 1]);
    if (Top >= 16) or (Bot >= 16) then
      raise EBinasciiError.Create('Non-hexadecimal digit found');
    Result[J] := (Top shl 4) + Bot;
    Inc(J);
    Inc(I, 2);
  end;
end;

function A2bHex(const HexStr: string): TByteArray;
begin
  Result := A2bHex(AsciiBuffer(HexStr));
end;

function Unhexlify(const HexStr: TByteArray): TByteArray;
begin
  Result := A2bHex(HexStr);
end;

function Unhexlify(const HexStr: string): TByteArray;
begin
  Result := A2bHex(HexStr);
end;

function IsHex(B: Byte): Boolean;
begin
  Result := ((B >= Ord('A')) and (B <= Ord('F'))) or
    ((B >= Ord('a')) and (B <= Ord('f'))) or
    ((B >= Ord('0')) and (B <= Ord('9')));
end;

{ quoted-printable: =XX stands for a byte; in headers the underscore is a
  space }
function A2bQp(const Data: TByteArray; Header: Boolean): TByteArray;
var
  DataLen, InP, Out: Int64;
begin
  Result := nil;
  DataLen := Length(Data);
  SetLength(Result, DataLen);
  InP := 0;
  Out := 0;
  while InP < DataLen do
  begin
    if Data[InP] = Ord('=') then
    begin
      Inc(InP);
      if InP >= DataLen then
        Break;
      { an equal sign at the end of a line joins it with the next one }
      if (Data[InP] = 10) or (Data[InP] = 13) then
      begin
        { go to the line feed, over the carriage return and what is between }
        if Data[InP] <> 10 then
          while (InP < DataLen) and (Data[InP] <> 10) do
            Inc(InP);
        if InP < DataLen then
          Inc(InP);
      end
      { broken text that is seen in practice }
      else if Data[InP] = Ord('=') then
      begin
        Result[Out] := Ord('=');
        Inc(Out);
        Inc(InP);
      end
      else if (InP + 1 < DataLen) and IsHex(Data[InP]) and
        IsHex(Data[InP + 1]) then
      begin
        Result[Out] := Byte((DigitValue(Data[InP]) shl 4) or
          DigitValue(Data[InP + 1]));
        Inc(InP, 2);
        Inc(Out);
      end
      else
      { no hexadecimal digits: the sign stays as it is }
      begin
        Result[Out] := Ord('=');
        Inc(Out);
      end;
    end
    else if Header and (Data[InP] = Ord('_')) then
    begin
      Result[Out] := Ord(' ');
      Inc(Out);
      Inc(InP);
    end
    else
    begin
      Result[Out] := Data[InP];
      Inc(InP);
      Inc(Out);
    end;
  end;
  SetLength(Result, Out);
end;

function A2bQp(const Data: string; Header: Boolean): TByteArray;
begin
  Result := A2bQp(AsciiBuffer(Data), Header);
end;

{ the other way round; lines are at most 76 characters long }
function B2aQp(const Data: TByteArray; Quotetabs, Istext,
  Header: Boolean): TByteArray;
var
  DataLen, InP, Out, P: Int64;
  LineLen: LongWord;
  Ch, B: Byte;
  Crlf, NeedsQuote: Boolean;

  { the output can be longer than expected }
  procedure Put(V: Byte);
  begin
    if Out >= Length(Result) then
      SetLength(Result, Length(Result) * 2 + 16);
    Result[Out] := V;
    Inc(Out);
  end;

  { capital letters, as the standard says }
  procedure PutHex(V: Byte);
  begin
    Put(Ord(HexDigitsUpper[(V div 16) mod 16 + 1]));
    Put(Ord(HexDigitsUpper[V mod 16 + 1]));
  end;

  { a line end that disappears when the text is decoded }
  procedure SoftBreak;
  begin
    Put(Ord('='));
    if Crlf then
      Put(13);
    Put(10);
  end;

begin
  Result := nil;
  DataLen := Length(Data);
  SetLength(Result, DataLen + 16);
  Out := 0;
  { CRLF detection from the first newline (memchr). }
  Crlf := False;
  P := 0;
  while (P < DataLen) and (Data[P] <> 10) do
    Inc(P);
  if (P < DataLen) and (P > 0) and (Data[P - 1] = 13) then
    Crlf := True;
  InP := 0;
  LineLen := 0;
  while InP < DataLen do
  begin
    B := Data[InP];
    { what cannot stand for itself: bytes outside ASCII, the equal sign, the
      underscore in headers, a dot alone on its line, which ends a mail in
      SMTP, line ends in binary data, white space at the end, and control
      characters }
    NeedsQuote := (B > 126) or (B = Ord('=')) or
      (Header and (B = Ord('_'))) or
      ((B = Ord('.')) and (LineLen = 0) and
       ((InP + 1 = DataLen) or (Data[InP + 1] = 10) or
        (Data[InP + 1] = 13) or (Data[InP + 1] = 0))) or
      ((not Istext) and ((B = 13) or (B = 10))) or
      (((B = 9) or (B = Ord(' '))) and (InP + 1 = DataLen)) or
      ((B < 33) and (B <> 13) and (B <> 10) and
       (Quotetabs or ((B <> 9) and (B <> Ord(' ')))));
    if NeedsQuote then
    begin
      { no room for three more characters and the sign at the end of the line
        }
      if LineLen + 3 >= MaxLineSize then
      begin
        SoftBreak;
        LineLen := 0;
      end;
      Put(Ord('='));
      PutHex(B);
      Inc(InP);
      Inc(LineLen, 3);
    end
    { a line end of the text stays one }
    else if Istext and ((B = 10) or
      ((InP + 1 < DataLen) and (B = 13) and (Data[InP + 1] = 10))) then
    begin
      LineLen := 0;
      { Protect against whitespace on end of line. }
      if (Out > 0) and ((Result[Out - 1] = Ord(' ')) or
        (Result[Out - 1] = 9)) then
      begin
        Ch := Result[Out - 1];
        Result[Out - 1] := Ord('=');
        PutHex(Ch);
      end;
      if Crlf then
        Put(13);
      Put(10);
      if B = 13 then
        Inc(InP, 2)
      else
        Inc(InP);
    end
    else
    begin
      { one character more would make the line too long }
      if (InP + 1 <> DataLen) and (Data[InP + 1] <> 10) and
        (LineLen + 1 >= MaxLineSize) then
      begin
        SoftBreak;
        LineLen := 0;
      end;
      Inc(LineLen);
      if Header and (B = Ord(' ')) then
        Put(Ord('_'))
      else
        Put(B);
      Inc(InP);
    end;
  end;
  SetLength(Result, Out);
end;

end.
