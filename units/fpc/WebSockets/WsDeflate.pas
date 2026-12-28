unit WsDeflate;

{ WsDeflate - compression of the messages of a WebSocket, RFC 7692.

  A part of WebSockets; see there.

  Translated from extensions/permessage_deflate.py of the package
  websockets 17.4 (BSD-3-Clause; see NOTICE.md and
  LICENSE-websockets.txt).

  Adaptations:
  - The parameter client_max_window_bits=True of a client, which leaves the
    choice to the server, is BITS_ANY; None is BITS_NONE.
  - Data is compressed by the unit zdeflate of Free Pascal. It is an older
    zlib than Python's, so the bytes can differ a little (an empty message
    takes two bytes, not one); what they stand for is the same.
  - Data is decompressed by TWsInflater, which follows inflate() of zlib
    1.3 and its limits. The unit zinflate of Free Pascal does not notice a
    distance that points before the start of the data. Another computer
    could use that to read memory of this program. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, zbase, zdeflate, PyErrors, WsCommon;

const
  BITS_NONE = 0;
  BITS_ANY = -1;
  DEFLATE_NAME = 'permessage-deflate';

type
  { zlib.error }
  EWsZlibError = class(EPyError)
    function PyName: string; override;
  end;

  { compress_settings: the arguments of zlib.compressobj }
  TWsCompressSettings = record
    Level: Integer;
    MemLevel: Integer;
    Strategy: Integer;
  end;

  { zlib.decompressobj(wbits=-N): raw deflate data, as it comes }
  TWsInflater = class
  private type
    { the codes of a block: Count[L] codes of L bits, and their symbols in
      the order of the codes }
    TCodes = record
      Count: array[0..15] of Word;
      Symbols: array[0..287] of Word;
      { for codes up to FAST_BITS: symbol shl 4 or length; 0 for others }
      Fast: array[0..511] of Word;
      { the bits of the longest code; 1 without any }
      Longest: Integer;
    end;
    TMode = (imType, imStored, imCopy, imTable, imCodeLengths, imLengths,
      imSymbol, imLiteral, imLengthExtra, imDistance, imDistanceExtra,
      imMatch, imDone);
  private
    FWindowSize: Integer;
    { the input, and the next byte of it, from 1 }
    FInput: RawByteString;
    FNext: SizeInt;
    FHold: QWord;
    FBits: Integer;
    FMode: TMode;
    FLast: Boolean;
    FLiteralCodes, FDistanceCodes, FLengthCodes: TCodes;
    FLengths: array[0..319] of Byte;
    FHave, FLiteralCount, FDistanceCount, FLengthCount: Integer;
    FLeft: Integer;
    FSymbol, FDistance: Integer;
    { the end of what came before, and the output of this call behind it }
    FOutput: RawByteString;
    FStop, FBefore, FLimit: SizeInt;
    function Need(N: Integer): Boolean;
    function Bits(N: Integer): Integer;
    procedure Drop(N: Integer);
    function Room: SizeInt;
    procedure Reserve(N: SizeInt);
    procedure Build(var Codes: TCodes; First, Number: Integer;
      const What: string; Whole: Boolean);
    function Decode(const Codes: TCodes; out Symbol: Integer;
      out Known: Boolean): Boolean;
    function StepType: Boolean;
    procedure UseFixedCodes;
    function StepLengths: Boolean;
    function Run: Boolean;
  public
    { WindowBits: 8 to 15 }
    constructor Create(WindowBits: Integer);
    { At most MaxLength bytes, or all with 0 }
    function Decompress(const Data: RawByteString; MaxLength: Int64 = 0):
      RawByteString;
    { whether input was left when the limit was reached }
    function HasUnconsumedTail: Boolean;
  end;

  { zlib.compressobj(wbits=-N) }
  TWsDeflater = class
  private
    FStream: z_stream;
    FOpen: Boolean;
  public
    constructor Create(WindowBits: Integer;
      const Settings: TWsCompressSettings);
    destructor Destroy; override;
    { compress(Data) + flush(Z_SYNC_FLUSH) }
    function Compress(const Data: RawByteString): RawByteString;
  end;

  TWsPerMessageDeflate = class(TWsExtension)
  private
    FRemoteNoContextTakeover, FLocalNoContextTakeover: Boolean;
    FRemoteMaxWindowBits, FLocalMaxWindowBits: Integer;
    FSettings: TWsCompressSettings;
    FDecoder: TWsInflater;
    FEncoder: TWsDeflater;
    FDecodeContData: Boolean;
  public
    constructor Create(ARemoteNoContextTakeover,
      ALocalNoContextTakeover: Boolean; ARemoteMaxWindowBits,
      ALocalMaxWindowBits: Integer; const ASettings: TWsCompressSettings);
    destructor Destroy; override;
    function Name: string; override;
    function Repr: string;
    procedure Decode(var Frame: TWsFrame; MaxSize: Int64); override;
    procedure Encode(var Frame: TWsFrame); override;
    property RemoteNoContextTakeover: Boolean read FRemoteNoContextTakeover;
    property LocalNoContextTakeover: Boolean read FLocalNoContextTakeover;
    property RemoteMaxWindowBits: Integer read FRemoteMaxWindowBits;
    property LocalMaxWindowBits: Integer read FLocalMaxWindowBits;
  end;

  TWsClientPerMessageDeflateFactory = class(TWsClientExtensionFactory)
  private
    FServerNoContextTakeover, FClientNoContextTakeover: Boolean;
    FServerMaxWindowBits, FClientMaxWindowBits: Integer;
    FSettings: TWsCompressSettings;
  public
    constructor Create(AServerNoContextTakeover: Boolean = False;
      AClientNoContextTakeover: Boolean = False;
      AServerMaxWindowBits: Integer = BITS_NONE;
      AClientMaxWindowBits: Integer = BITS_ANY); overload;
    constructor Create(AServerNoContextTakeover,
      AClientNoContextTakeover: Boolean; AServerMaxWindowBits,
      AClientMaxWindowBits: Integer;
      const ASettings: TWsCompressSettings); overload;
    function Name: string; override;
    function GetRequestParams: TWsExtensionParameters; override;
    function ProcessResponseParams(const Params: TWsExtensionParameters;
      const Accepted: TWsExtensionArray): TWsExtension; override;
  end;

  TWsServerPerMessageDeflateFactory = class(TWsServerExtensionFactory)
  private
    FServerNoContextTakeover, FClientNoContextTakeover: Boolean;
    FServerMaxWindowBits, FClientMaxWindowBits: Integer;
    FSettings: TWsCompressSettings;
    FRequireClientMaxWindowBits: Boolean;
  public
    constructor Create(AServerNoContextTakeover: Boolean = False;
      AClientNoContextTakeover: Boolean = False;
      AServerMaxWindowBits: Integer = BITS_NONE;
      AClientMaxWindowBits: Integer = BITS_NONE;
      ARequireClientMaxWindowBits: Boolean = False); overload;
    constructor Create(AServerNoContextTakeover,
      AClientNoContextTakeover: Boolean; AServerMaxWindowBits,
      AClientMaxWindowBits: Integer; const ASettings: TWsCompressSettings;
      ARequireClientMaxWindowBits: Boolean = False); overload;
    function Name: string; override;
    function ProcessRequestParams(const Params: TWsExtensionParameters;
      const Accepted: TWsExtensionArray;
      out ResponseParams: TWsExtensionParameters): TWsExtension; override;
  end;

{ the settings of zlib itself }
function CompressSettings(Level: Integer = -1; MemLevel: Integer = 8;
  Strategy: Integer = 0): TWsCompressSettings;
{ What enable_client_permessage_deflate and enable_server_... add. The
  caller frees it. }
function DefaultClientDeflate: TWsClientExtensionFactory;
function DefaultServerDeflate: TWsServerExtensionFactory;

implementation

const
  EmptyBlock = #0#0#$FF#$FF;

function EWsZlibError.PyName: string;
begin
  Result := 'error';
end;

procedure DataError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EWsZlibError.Create('Error -3 while decompressing data: ' + Msg);
end;

{ ---- TWsInflater ---- }

const
  FAST_BITS = 9;
  { lengths 3 to 258 for the symbols from 257 }
  LengthBase: array[0..28] of Word = (3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15,
    17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227,
    258);
  LengthExtra: array[0..28] of Byte = (0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1,
    2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0);
  DistanceBase: array[0..29] of Word = (1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33,
    49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097,
    6145, 8193, 12289, 16385, 24577);
  DistanceExtra: array[0..29] of Byte = (0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4,
    5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13);
  LengthOrder: array[0..18] of Byte = (16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11,
    4, 12, 3, 13, 2, 14, 1, 15);

constructor TWsInflater.Create(WindowBits: Integer);
begin
  inherited Create;
  if (WindowBits < 8) or (WindowBits > 15) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid initialization option');
  FWindowSize := 1 shl WindowBits;
  FNext := 1;
end;

function TWsInflater.HasUnconsumedTail: Boolean;
begin
  Result := (FMode <> imDone) and (FNext <= Length(FInput));
end;

{ Takes whole bytes until there are N bits; no byte more than that }
function TWsInflater.Need(N: Integer): Boolean;
begin
  while FBits < N do
  begin
    if FNext > Length(FInput) then
      Exit(False);
    FHold := FHold or QWord(Ord(FInput[FNext])) shl FBits;
    Inc(FNext);
    Inc(FBits, 8);
  end;
  Result := True;
end;

function TWsInflater.Bits(N: Integer): Integer;
begin
  Result := FHold and ((1 shl N) - 1);
end;

procedure TWsInflater.Drop(N: Integer);
begin
  FHold := FHold shr N;
  Dec(FBits, N);
end;

{ how much this call may still write }
function TWsInflater.Room: SizeInt;
begin
  if FLimit < 0 then
    Exit(High(SizeInt));
  Result := FLimit - (FStop - FBefore);
end;

procedure TWsInflater.Reserve(N: SizeInt);
begin
  if FStop + N > Length(FOutput) then
    SetLength(FOutput, (FStop + N) * 2);
end;

{ Makes the codes of Number symbols with the lengths from First on. Whole:
  a set with codes that no symbol has is always an error }
procedure TWsInflater.Build(var Codes: TCodes; First, Number: Integer;
  const What: string; Whole: Boolean);
var
  Offset: array[1..16] of Integer;
  Left, L, S, Code, Used, Turned, I: Integer;
begin
  FillChar(Codes, SizeOf(Codes), 0);
  for S := 0 to Number - 1 do
    Inc(Codes.Count[FLengths[First + S]]);
  Used := Number - Codes.Count[0];
  Codes.Count[0] := 0;
  Codes.Longest := 1;
  { no code at all is fine as long as none is used }
  if Used = 0 then
  begin
    if Whole then
      DataError('invalid ' + What);
    Exit;
  end;
  Left := 1;
  for L := 1 to 15 do
  begin
    Left := Left * 2 - Codes.Count[L];
    if Left < 0 then
      DataError('invalid ' + What);
    if Codes.Count[L] > 0 then
      Codes.Longest := L;
  end;
  if (Left > 0) and (Whole or (Codes.Longest <> 1)) then
    DataError('invalid ' + What);
  Offset[1] := 0;
  for L := 1 to 15 do
    Offset[L + 1] := Offset[L] + Codes.Count[L];
  for S := 0 to Number - 1 do
  begin
    L := FLengths[First + S];
    if L > 0 then
    begin
      Codes.Symbols[Offset[L]] := S;
      Inc(Offset[L]);
    end;
  end;
  { the short codes, with their first bit lowest }
  Code := 0;
  Used := 0;
  for L := 1 to FAST_BITS do
  begin
    for I := 1 to Codes.Count[L] do
    begin
      Turned := 0;
      for S := 0 to L - 1 do
        if Code and (1 shl S) <> 0 then
          Turned := Turned or (1 shl (L - 1 - S));
      while Turned < 1 shl FAST_BITS do
      begin
        Codes.Fast[Turned] := Codes.Symbols[Used] shl 4 or L;
        Inc(Turned, 1 shl L);
      end;
      Inc(Used);
      Inc(Code);
    end;
    Code := Code shl 1;
  end;
end;

{ The next symbol; False without enough input. Known is False for a code
  that no symbol has. }
function TWsInflater.Decode(const Codes: TCodes; out Symbol: Integer;
  out Known: Boolean): Boolean;
var
  L, Code, First, Index, Entry: Integer;
begin
  Symbol := 0;
  Known := True;
  Entry := Codes.Fast[FHold and ((1 shl FAST_BITS) - 1)];
  if (Entry <> 0) and (Entry and 15 <= FBits) then
  begin
    Symbol := Entry shr 4;
    Drop(Entry and 15);
    Exit(True);
  end;
  { bit by bit }
  Code := 0;
  First := 0;
  Index := 0;
  for L := 1 to Codes.Longest do
  begin
    if not Need(L) then
      Exit(False);
    Code := Code or (FHold shr (L - 1)) and 1;
    if Code - First < Codes.Count[L] then
    begin
      Symbol := Codes.Symbols[Index + Code - First];
      Drop(L);
      Exit(True);
    end;
    Inc(Index, Codes.Count[L]);
    Inc(First, Codes.Count[L]);
    First := First shl 1;
    Code := Code shl 1;
  end;
  Known := False;
  Result := True;
end;

procedure TWsInflater.UseFixedCodes;
var
  I: Integer;
begin
  for I := 0 to 287 do
    if I < 144 then
      FLengths[I] := 8
    else if I < 256 then
      FLengths[I] := 9
    else if I < 280 then
      FLengths[I] := 7
    else
      FLengths[I] := 8;
  Build(FLiteralCodes, 0, 288, 'literal/lengths set', True);
  for I := 0 to 31 do
    FLengths[I] := 5;
  Build(FDistanceCodes, 0, 32, 'distances set', True);
end;

{ the head of a block; False without enough input }
function TWsInflater.StepType: Boolean;
begin
  if FLast then
  begin
    FMode := imDone;
    Exit(True);
  end;
  if not Need(3) then
    Exit(False);
  FLast := Bits(1) = 1;
  Drop(1);
  case Bits(2) of
    0: FMode := imStored;
    1:
      begin
        UseFixedCodes;
        FMode := imSymbol;
      end;
    2: FMode := imTable;
  else
    DataError('invalid block type');
  end;
  Drop(2);
  Result := True;
end;

{ the lengths of the codes of a block, which are codes themselves }
function TWsInflater.StepLengths: Boolean;
var
  Entry: Integer;
  L, Extra, Base, Times, Value: Integer;
begin
  while FHave < FLiteralCount + FDistanceCount do
  begin
    { these codes have 7 bits at most, so the table has them all; one that
      is not there cannot be, for the set is whole }
    while True do
    begin
      Entry := FLengthCodes.Fast[FHold and ((1 shl FAST_BITS) - 1)];
      if Entry and 15 <= FBits then
        Break;
      if not Need(FBits + 1) then
        Exit(False);
    end;
    L := Entry and 15;
    Entry := Entry shr 4;
    if Entry < 16 then
    begin
      Drop(L);
      FLengths[FHave] := Entry;
      Inc(FHave);
      Continue;
    end;
    case Entry of
      16:
        begin
          Extra := 2;
          Base := 3;
        end;
      17:
        begin
          Extra := 3;
          Base := 3;
        end;
    else
      Extra := 7;
      Base := 11;
    end;
    if not Need(L + Extra) then
      Exit(False);
    Drop(L);
    Value := 0;
    if Entry = 16 then
    begin
      if FHave = 0 then
        DataError('invalid bit length repeat');
      Value := FLengths[FHave - 1];
    end;
    Times := Base + Bits(Extra);
    Drop(Extra);
    if FHave + Times > FLiteralCount + FDistanceCount then
      DataError('invalid bit length repeat');
    FillChar(FLengths[FHave], Times, Value);
    Inc(FHave, Times);
  end;
  if FLengths[256] = 0 then
    DataError('invalid code -- missing end-of-block');
  Build(FLiteralCodes, 0, FLiteralCount, 'literal/lengths set', False);
  Build(FDistanceCodes, FLiteralCount, FDistanceCount, 'distances set',
    False);
  Result := True;
end;

{ Works until the input or the room is used up. True at the end of the
  data. }
function TWsInflater.Run: Boolean;
var
  N: SizeInt;
  I: Integer;
  Known: Boolean;
begin
  Result := False;
  while True do
    case FMode of
      imType:
        if not StepType then
          Exit;
      imStored:
        begin
          { from the next whole byte on }
          Drop(FBits and 7);
          if not Need(32) then
            Exit;
          FLeft := FHold and $FFFF;
          if FLeft <> Integer((FHold shr 16) and $FFFF) xor $FFFF then
            DataError('invalid stored block lengths');
          FHold := 0;
          FBits := 0;
          FMode := imCopy;
        end;
      imCopy:
        begin
          if FLeft > 0 then
          begin
            N := FLeft;
            if N > Length(FInput) - FNext + 1 then
              N := Length(FInput) - FNext + 1;
            if N > Room then
              N := Room;
            if N = 0 then
              Exit;
            Reserve(N);
            Move(FInput[FNext], FOutput[FStop + 1], N);
            Inc(FNext, N);
            Inc(FStop, N);
            Dec(FLeft, N);
          end
          else
            FMode := imType;
        end;
      imTable:
        begin
          if not Need(14) then
            Exit;
          FLiteralCount := Bits(5) + 257;
          Drop(5);
          FDistanceCount := Bits(5) + 1;
          Drop(5);
          FLengthCount := Bits(4) + 4;
          Drop(4);
          if (FLiteralCount > 286) or (FDistanceCount > 30) then
            DataError('too many length or distance symbols');
          FillChar(FLengths, SizeOf(FLengths), 0);
          FHave := 0;
          FMode := imCodeLengths;
        end;
      imCodeLengths:
        begin
          while FHave < FLengthCount do
          begin
            if not Need(3) then
              Exit;
            FLengths[LengthOrder[FHave]] := Bits(3);
            Drop(3);
            Inc(FHave);
          end;
          Build(FLengthCodes, 0, 19, 'code lengths set', True);
          FillChar(FLengths, SizeOf(FLengths), 0);
          FHave := 0;
          FMode := imLengths;
        end;
      imLengths:
        begin
          if not StepLengths then
            Exit;
          FMode := imSymbol;
        end;
      imSymbol:
        begin
          if not Decode(FLiteralCodes, FSymbol, Known) then
            Exit;
          if not Known then
            DataError('invalid literal/length code');
          if FSymbol < 256 then
            FMode := imLiteral
          else if FSymbol = 256 then
            FMode := imType
          else if FSymbol > 285 then
            DataError('invalid literal/length code')
          else
            FMode := imLengthExtra;
        end;
      imLiteral:
        begin
          if Room = 0 then
            Exit;
          if FStop = Length(FOutput) then
            Reserve(1);
          Inc(FStop);
          FOutput[FStop] := Chr(FSymbol);
          FMode := imSymbol;
        end;
      imLengthExtra:
        begin
          I := LengthExtra[FSymbol - 257];
          if not Need(I) then
            Exit;
          FLeft := LengthBase[FSymbol - 257] + Bits(I);
          Drop(I);
          FMode := imDistance;
        end;
      imDistance:
        begin
          if not Decode(FDistanceCodes, FSymbol, Known) then
            Exit;
          if not Known or (FSymbol > 29) then
            DataError('invalid distance code');
          FMode := imDistanceExtra;
        end;
      imDistanceExtra:
        begin
          I := DistanceExtra[FSymbol];
          if not Need(I) then
            Exit;
          FDistance := DistanceBase[FSymbol] + Bits(I);
          Drop(I);
          FMode := imMatch;
        end;
      imMatch:
        begin
          if Room = 0 then
            Exit;
          if FDistance > FStop then
            DataError('invalid distance too far back');
          N := FLeft;
          if N > Room then
            N := Room;
          Reserve(N);
          { one by one: the part to copy may overlap its copy }
          for I := 1 to N do
            FOutput[FStop + I] := FOutput[FStop + I - FDistance];
          Inc(FStop, N);
          Dec(FLeft, N);
          if FLeft = 0 then
            FMode := imSymbol;
        end;
      imDone:
        Exit(True);
    end;
end;

function TWsInflater.Decompress(const Data: RawByteString;
  MaxLength: Int64): RawByteString;
var
  Keep: SizeInt;
begin
  FInput := Data;
  FNext := 1;
  FBefore := FStop;
  FLimit := MaxLength;
  if MaxLength = 0 then
    FLimit := -1;
  UniqueString(FOutput);
  Run;
  Result := System.Copy(FOutput, FBefore + 1, FStop - FBefore);
  { the window for the next call }
  Keep := FStop;
  if Keep > FWindowSize then
    Keep := FWindowSize;
  if (FStop > Keep) and (Keep > 0) then
    Move(FOutput[FStop - Keep + 1], FOutput[1], Keep);
  FStop := Keep;
  if Length(FOutput) > 4 * FWindowSize then
    SetLength(FOutput, 4 * FWindowSize);
end;

{ ---- TWsDeflater ---- }

constructor TWsDeflater.Create(WindowBits: Integer;
  const Settings: TWsCompressSettings);
begin
  inherited Create;
  FillChar(FStream, SizeOf(FStream), 0);
  if deflateInit2_(FStream, Settings.Level, Z_DEFLATED, -WindowBits,
    Settings.MemLevel, Settings.Strategy, ZLIB_VERSION,
    SizeOf(FStream)) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid initialization option');
  FOpen := True;
end;

destructor TWsDeflater.Destroy;
begin
  if FOpen then
    deflateEnd(FStream);
  inherited Destroy;
end;

function TWsDeflater.Compress(const Data: RawByteString): RawByteString;
var
  Size: SizeInt;
  Flush, Code: Integer;
begin
  Result := '';
  Size := 0;
  FStream.next_in := PByte(PChar(Data));
  FStream.avail_in := Length(Data);
  Flush := Z_NO_FLUSH;
  while True do
  begin
    { at least 64 bytes at a time }
    if Length(Result) - Size < 64 then
      SetLength(Result, Size + 64 + Length(Data) div 2 + Size);
    FStream.next_out := PByte(@Result[Size + 1]);
    FStream.avail_out := Length(Result) - Size;
    Code := deflate(FStream, Flush);
    if (Code <> Z_OK) and (Code <> Z_BUF_ERROR) then
      { DOWNPORT: raise -> error code }
      raise EWsZlibError.CreateFmt('Error %d while compressing data',
        [Code]);
    Size := Length(Result) - FStream.avail_out;
    { done when there was more room than data }
    if FStream.avail_out > 0 then
    begin
      if Flush = Z_SYNC_FLUSH then
        Break;
      Flush := Z_SYNC_FLUSH;
    end;
  end;
  SetLength(Result, Size);
end;

{ ---- TWsPerMessageDeflate ---- }

function CompressSettings(Level: Integer; MemLevel: Integer;
  Strategy: Integer): TWsCompressSettings;
begin
  Result.Level := Level;
  Result.MemLevel := MemLevel;
  Result.Strategy := Strategy;
end;

constructor TWsPerMessageDeflate.Create(ARemoteNoContextTakeover,
  ALocalNoContextTakeover: Boolean; ARemoteMaxWindowBits,
  ALocalMaxWindowBits: Integer; const ASettings: TWsCompressSettings);
begin
  inherited Create;
  if (ARemoteMaxWindowBits < 8) or (ARemoteMaxWindowBits > 15) or
    (ALocalMaxWindowBits < 9) or (ALocalMaxWindowBits > 15) then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  FRemoteNoContextTakeover := ARemoteNoContextTakeover;
  FLocalNoContextTakeover := ALocalNoContextTakeover;
  FRemoteMaxWindowBits := ARemoteMaxWindowBits;
  FLocalMaxWindowBits := ALocalMaxWindowBits;
  FSettings := ASettings;
  if not FRemoteNoContextTakeover then
    FDecoder := TWsInflater.Create(FRemoteMaxWindowBits);
  if not FLocalNoContextTakeover then
    FEncoder := TWsDeflater.Create(FLocalMaxWindowBits, FSettings);
end;

destructor TWsPerMessageDeflate.Destroy;
begin
  FDecoder.Free;
  FEncoder.Free;
  inherited Destroy;
end;

function TWsPerMessageDeflate.Name: string;
begin
  Result := DEFLATE_NAME;
end;

function TWsPerMessageDeflate.Repr: string;
const
  Names: array[Boolean] of string = ('False', 'True');
begin
  Result := 'PerMessageDeflate(remote_no_context_takeover=' +
    Names[FRemoteNoContextTakeover] + ', local_no_context_takeover=' +
    Names[FLocalNoContextTakeover] + ', remote_max_window_bits=' +
    IntToStr(FRemoteMaxWindowBits) + ', local_max_window_bits=' +
    IntToStr(FLocalMaxWindowBits) + ')';
end;

procedure TWsPerMessageDeflate.Decode(var Frame: TWsFrame; MaxSize: Int64);
var
  Data, Rest: RawByteString;
  Big: Boolean;
  Limit: Int64;
begin
  if Frame.Opcode >= OP_CLOSE then
    Exit;
  if Frame.Opcode = OP_CONT then
  begin
    if not FDecodeContData then
      Exit;
    if Frame.Rsv1 then
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('RSV1 bit set in continuation frame');
    if Frame.Fin then
      FDecodeContData := False;
  end
  else
  begin
    if not Frame.Rsv1 then
      Exit;
    if not Frame.Fin then
      FDecodeContData := True;
    { a decoder for each message }
    if FRemoteNoContextTakeover then
    begin
      FreeAndNil(FDecoder);
      FDecoder := TWsInflater.Create(FRemoteMaxWindowBits);
    end;
  end;
  { the four bytes that the other side left out; a copy only if short }
  Big := Length(Frame.Data) >= 2044;
  Data := Frame.Data;
  if Frame.Fin and not Big then
    Data := Data + EmptyBlock;
  Limit := MaxSize;
  if Limit < 0 then
    Limit := 0;
  try
    Data := FDecoder.Decompress(Data, Limit);
    if FDecoder.HasUnconsumedTail then
      { DOWNPORT: raise -> error code }
      raise EWsPayloadTooBig.CreateUnknown(MaxSize);
    if Frame.Fin and Big then
    begin
      Rest := FDecoder.Decompress(EmptyBlock, 1);
      if Rest <> '' then
        { DOWNPORT: raise -> error code }
        raise EWsPayloadTooBig.CreateUnknown(MaxSize);
    end;
  except
    on EWsZlibError do
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('decompression failed');
  end;
  if Frame.Fin and FRemoteNoContextTakeover then
    FreeAndNil(FDecoder);
  Frame.Data := Data;
  Frame.Rsv1 := False;
end;

procedure TWsPerMessageDeflate.Encode(var Frame: TWsFrame);
begin
  if Frame.Opcode >= OP_CLOSE then
    Exit;
  if (Frame.Opcode <> OP_CONT) and FLocalNoContextTakeover then
  begin
    FreeAndNil(FEncoder);
    FEncoder := TWsDeflater.Create(FLocalMaxWindowBits, FSettings);
  end;
  Frame.Data := FEncoder.Compress(Frame.Data);
  if Frame.Fin then
  begin
    { the last four bytes are always the empty block }
    SetLength(Frame.Data, Length(Frame.Data) - Length(EmptyBlock));
    if FLocalNoContextTakeover then
      FreeAndNil(FEncoder);
  end;
  Frame.Rsv1 := Frame.Opcode <> OP_CONT;
end;

{ ---- parameters ---- }

type
  TDeflateOptions = record
    ServerNoContextTakeover, ClientNoContextTakeover: Boolean;
    ServerMaxWindowBits, ClientMaxWindowBits: Integer;
  end;

{ _build_parameters }
function BuildParameters(const Options: TDeflateOptions):
  TWsExtensionParameters;

  procedure Put(const Parameter: TWsExtensionParameter);
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Parameter;
  end;

begin
  Result := nil;
  if Options.ServerNoContextTakeover then
    Put(WsCommon.ExtensionParameter('server_no_context_takeover'));
  if Options.ClientNoContextTakeover then
    Put(WsCommon.ExtensionParameter('client_no_context_takeover'));
  if Options.ServerMaxWindowBits <> BITS_NONE then
    Put(WsCommon.ExtensionParameter('server_max_window_bits',
      IntToStr(Options.ServerMaxWindowBits)));
  if Options.ClientMaxWindowBits = BITS_ANY then
    Put(WsCommon.ExtensionParameter('client_max_window_bits'))
  else if Options.ClientMaxWindowBits <> BITS_NONE then
    Put(WsCommon.ExtensionParameter('client_max_window_bits',
      IntToStr(Options.ClientMaxWindowBits)));
end;

{ _extract_parameters }
function ExtractParameters(const Params: TWsExtensionParameters;
  IsServer: Boolean): TDeflateOptions;

  procedure TakeFlag(const P: TWsExtensionParameter; var Flag: Boolean);
  begin
    if Flag then
      { DOWNPORT: raise -> error code }
      raise EWsDuplicateParameter.CreateParameter(P.Name);
    if P.HasValue then
      { DOWNPORT: raise -> error code }
      raise EWsInvalidParameterValue.CreateParameter(P.Name, True, P.Value);
    Flag := True;
  end;

  procedure TakeBits(const P: TWsExtensionParameter; var Bits: Integer;
    MayBeAny: Boolean);
  begin
    if Bits <> BITS_NONE then
      { DOWNPORT: raise -> error code }
      raise EWsDuplicateParameter.CreateParameter(P.Name);
    if MayBeAny and not P.HasValue then
      Bits := BITS_ANY
    else
      case P.Value of
        '8', '9', '10', '11', '12', '13', '14', '15':
          Bits := StrToInt(P.Value);
      else
        { DOWNPORT: raise -> error code }
        raise EWsInvalidParameterValue.CreateParameter(P.Name, P.HasValue,
          P.Value);
      end;
  end;

var
  I: Integer;
begin
  Result := Default(TDeflateOptions);
  for I := 0 to High(Params) do
    case Params[I].Name of
      'server_no_context_takeover':
        TakeFlag(Params[I], Result.ServerNoContextTakeover);
      'client_no_context_takeover':
        TakeFlag(Params[I], Result.ClientNoContextTakeover);
      'server_max_window_bits':
        TakeBits(Params[I], Result.ServerMaxWindowBits, False);
      'client_max_window_bits':
        TakeBits(Params[I], Result.ClientMaxWindowBits, IsServer);
    else
      { DOWNPORT: raise -> error code }
      raise EWsInvalidParameterName.CreateParameter(Params[I].Name);
    end;
end;

function HasDeflate(const Accepted: TWsExtensionArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Accepted) do
    if Accepted[I].Name = DEFLATE_NAME then
      Exit(True);
  Result := False;
end;

function BitsOr15(Bits: Integer): Integer;
begin
  if Bits = BITS_NONE then
    Result := 15
  else
    Result := Bits;
end;

{ ---- the client's side ---- }

constructor TWsClientPerMessageDeflateFactory.Create(
  AServerNoContextTakeover: Boolean; AClientNoContextTakeover: Boolean;
  AServerMaxWindowBits: Integer; AClientMaxWindowBits: Integer);
begin
  Create(AServerNoContextTakeover, AClientNoContextTakeover,
    AServerMaxWindowBits, AClientMaxWindowBits, CompressSettings);
end;

constructor TWsClientPerMessageDeflateFactory.Create(
  AServerNoContextTakeover, AClientNoContextTakeover: Boolean;
  AServerMaxWindowBits, AClientMaxWindowBits: Integer;
  const ASettings: TWsCompressSettings);
begin
  inherited Create;
  if (AServerMaxWindowBits <> BITS_NONE) and
    ((AServerMaxWindowBits < 8) or (AServerMaxWindowBits > 15)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'server_max_window_bits must be between 8 and 15');
  if (AClientMaxWindowBits <> BITS_NONE) and
    (AClientMaxWindowBits <> BITS_ANY) and
    ((AClientMaxWindowBits < 9) or (AClientMaxWindowBits > 15)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'client_max_window_bits must be between 9 and 15');
  FServerNoContextTakeover := AServerNoContextTakeover;
  FClientNoContextTakeover := AClientNoContextTakeover;
  FServerMaxWindowBits := AServerMaxWindowBits;
  FClientMaxWindowBits := AClientMaxWindowBits;
  FSettings := ASettings;
end;

function TWsClientPerMessageDeflateFactory.Name: string;
begin
  Result := DEFLATE_NAME;
end;

function TWsClientPerMessageDeflateFactory.GetRequestParams:
  TWsExtensionParameters;
var
  Options: TDeflateOptions;
begin
  Options.ServerNoContextTakeover := FServerNoContextTakeover;
  Options.ClientNoContextTakeover := FClientNoContextTakeover;
  Options.ServerMaxWindowBits := FServerMaxWindowBits;
  Options.ClientMaxWindowBits := FClientMaxWindowBits;
  Result := BuildParameters(Options);
end;

function TWsClientPerMessageDeflateFactory.ProcessResponseParams(
  const Params: TWsExtensionParameters; const Accepted: TWsExtensionArray):
  TWsExtension;
var
  O: TDeflateOptions;
begin
  if HasDeflate(Accepted) then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('received duplicate ' + DEFLATE_NAME);
  { what follows is table 7.1.2 of RFC 7692 }
  O := ExtractParameters(Params, False);
  if FServerNoContextTakeover and not O.ServerNoContextTakeover then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('expected server_no_context_takeover');
  if FClientNoContextTakeover then
    O.ClientNoContextTakeover := True;
  if FServerMaxWindowBits <> BITS_NONE then
  begin
    if O.ServerMaxWindowBits = BITS_NONE then
      { DOWNPORT: raise -> error code }
      raise EWsNegotiationError.Create('expected server_max_window_bits');
    if O.ServerMaxWindowBits > FServerMaxWindowBits then
      { DOWNPORT: raise -> error code }
      raise EWsNegotiationError.Create(
        'unsupported server_max_window_bits');
  end;
  if FClientMaxWindowBits = BITS_NONE then
  begin
    if O.ClientMaxWindowBits <> BITS_NONE then
      { DOWNPORT: raise -> error code }
      raise EWsNegotiationError.Create('unexpected client_max_window_bits');
  end
  else if FClientMaxWindowBits <> BITS_ANY then
  begin
    if O.ClientMaxWindowBits = BITS_NONE then
      O.ClientMaxWindowBits := FClientMaxWindowBits
    else if O.ClientMaxWindowBits > FClientMaxWindowBits then
      { DOWNPORT: raise -> error code }
      raise EWsNegotiationError.Create(
        'unsupported client_max_window_bits');
  end;
  { zlib cannot compress with a window of 8 bits }
  if O.ClientMaxWindowBits = 8 then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create(
      'unsupported client_max_window_bits = 8, use 9');
  Result := TWsPerMessageDeflate.Create(O.ServerNoContextTakeover,
    O.ClientNoContextTakeover, BitsOr15(O.ServerMaxWindowBits),
    BitsOr15(O.ClientMaxWindowBits), FSettings);
end;

function DefaultClientDeflate: TWsClientExtensionFactory;
begin
  Result := TWsClientPerMessageDeflateFactory.Create(False, False,
    BITS_NONE, BITS_ANY, CompressSettings(-1, 5));
end;

{ ---- the server's side ---- }

constructor TWsServerPerMessageDeflateFactory.Create(
  AServerNoContextTakeover: Boolean; AClientNoContextTakeover: Boolean;
  AServerMaxWindowBits: Integer; AClientMaxWindowBits: Integer;
  ARequireClientMaxWindowBits: Boolean);
begin
  Create(AServerNoContextTakeover, AClientNoContextTakeover,
    AServerMaxWindowBits, AClientMaxWindowBits, CompressSettings,
    ARequireClientMaxWindowBits);
end;

constructor TWsServerPerMessageDeflateFactory.Create(
  AServerNoContextTakeover, AClientNoContextTakeover: Boolean;
  AServerMaxWindowBits, AClientMaxWindowBits: Integer;
  const ASettings: TWsCompressSettings;
  ARequireClientMaxWindowBits: Boolean);
begin
  inherited Create;
  if (AServerMaxWindowBits <> BITS_NONE) and
    ((AServerMaxWindowBits < 9) or (AServerMaxWindowBits > 15)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'server_max_window_bits must be between 9 and 15');
  if (AClientMaxWindowBits <> BITS_NONE) and
    ((AClientMaxWindowBits < 8) or (AClientMaxWindowBits > 15)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'client_max_window_bits must be between 8 and 15');
  if (AClientMaxWindowBits = BITS_NONE) and ARequireClientMaxWindowBits then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('require_client_max_window_bits is ' +
      'enabled, but client_max_window_bits isn''t configured');
  FServerNoContextTakeover := AServerNoContextTakeover;
  FClientNoContextTakeover := AClientNoContextTakeover;
  FServerMaxWindowBits := AServerMaxWindowBits;
  FClientMaxWindowBits := AClientMaxWindowBits;
  FSettings := ASettings;
  FRequireClientMaxWindowBits := ARequireClientMaxWindowBits;
end;

function TWsServerPerMessageDeflateFactory.Name: string;
begin
  Result := DEFLATE_NAME;
end;

function TWsServerPerMessageDeflateFactory.ProcessRequestParams(
  const Params: TWsExtensionParameters; const Accepted: TWsExtensionArray;
  out ResponseParams: TWsExtensionParameters): TWsExtension;
var
  O: TDeflateOptions;
begin
  ResponseParams := nil;
  if HasDeflate(Accepted) then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('skipped duplicate ' + DEFLATE_NAME);
  { what follows is table 7.1 of RFC 7692 }
  O := ExtractParameters(Params, True);
  if FServerNoContextTakeover then
    O.ServerNoContextTakeover := True;
  if FClientNoContextTakeover then
    O.ClientNoContextTakeover := True;
  if FServerMaxWindowBits <> BITS_NONE then
    if (O.ServerMaxWindowBits = BITS_NONE) or
      (O.ServerMaxWindowBits > FServerMaxWindowBits) then
      O.ServerMaxWindowBits := FServerMaxWindowBits;
  { zlib cannot compress with a window of 8 bits }
  if O.ServerMaxWindowBits = 8 then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create(
      'unsupported server_max_window_bits = 8, use 9');
  if FClientMaxWindowBits = BITS_NONE then
  begin
    if O.ClientMaxWindowBits = BITS_ANY then
      O.ClientMaxWindowBits := BITS_NONE;
  end
  else if O.ClientMaxWindowBits = BITS_NONE then
  begin
    if FRequireClientMaxWindowBits then
      { DOWNPORT: raise -> error code }
      raise EWsNegotiationError.Create('required client_max_window_bits');
  end
  else if (O.ClientMaxWindowBits = BITS_ANY) or
    (FClientMaxWindowBits < O.ClientMaxWindowBits) then
    O.ClientMaxWindowBits := FClientMaxWindowBits;
  ResponseParams := BuildParameters(O);
  Result := TWsPerMessageDeflate.Create(O.ClientNoContextTakeover,
    O.ServerNoContextTakeover, BitsOr15(O.ClientMaxWindowBits),
    BitsOr15(O.ServerMaxWindowBits), FSettings);
end;

function DefaultServerDeflate: TWsServerExtensionFactory;
begin
  Result := TWsServerPerMessageDeflateFactory.Create(False, False, 12, 12,
    CompressSettings(-1, 5));
end;

end.
