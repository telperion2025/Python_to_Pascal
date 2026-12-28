unit WsDeflate;

{ WsDeflate - compression of the messages of a WebSocket, RFC 7692.

  A part of WebSockets; see there.

  Translated from extensions/permessage_deflate.py of the package
  websockets 17.4 (BSD-3-Clause; see NOTICE.md and
  LICENSE-websockets.txt).

  Adaptations:
  - The parameter client_max_window_bits=True of a client, which leaves the
    choice to the server, is BITS_ANY; None is BITS_NONE.
  - Data is compressed and decompressed by ZlibCore, a zlib in Pascal, whose
    bytes are those of Python's zlib. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, ZlibCore, PyErrors, WsCommon;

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
  private
    FStream: ZlibCore.TZStream;
    FOpen, FDone, FTail: Boolean;
  public
    { WindowBits: 8 to 15 }
    constructor Create(WindowBits: Integer);
    destructor Destroy; override;
    { At most MaxLength bytes, or all with 0 }
    function Decompress(const Data: RawByteString; MaxLength: Int64 = 0):
      RawByteString;
    { whether input was left when the limit was reached }
    function HasUnconsumedTail: Boolean;
  end;

  { zlib.compressobj(wbits=-N) }
  TWsDeflater = class
  private
    FStream: ZlibCore.TZStream;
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

{ ---- TWsInflater ---- }

constructor TWsInflater.Create(WindowBits: Integer);
begin
  inherited Create;
  if (WindowBits < 8) or (WindowBits > 15) or
    (ZlibCore.InflateInit2(FStream, -WindowBits) <> Z_OK) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid initialization option');
  FOpen := True;
end;

destructor TWsInflater.Destroy;
begin
  if FOpen then
    ZlibCore.InflateEnd(FStream);
  inherited Destroy;
end;

function TWsInflater.HasUnconsumedTail: Boolean;
begin
  Result := FTail;
end;

function TWsInflater.Decompress(const Data: RawByteString;
  MaxLength: Int64): RawByteString;
var
  Size, Room: SizeInt;
  Code: Integer;
  Msg: string;
begin
  Result := '';
  Size := 0;
  FTail := False;
  { what follows the end of the data is not looked at }
  if FDone then
    Exit;
  FStream.next_in := PByte(PChar(Data));
  FStream.avail_in := Length(Data);
  repeat
    if Length(Result) - Size < 64 then
      SetLength(Result, 2 * Size + 2 * Length(Data) + 64);
    Room := Length(Result) - Size;
    if (MaxLength > 0) and (Room > MaxLength - Size) then
      Room := MaxLength - Size;
    FStream.next_out := PByte(@Result[Size + 1]);
    FStream.avail_out := Room;
    Code := ZlibCore.Inflate(FStream, Z_SYNC_FLUSH);
    if (Code <> Z_OK) and (Code <> Z_STREAM_END) and (Code <> Z_BUF_ERROR)
    then
    begin
      Msg := '';
      if FStream.msg <> nil then
        Msg := ': ' + StrPas(FStream.msg);
      { DOWNPORT: raise -> error code }
      raise EWsZlibError.CreateFmt('Error %d while decompressing data%s',
        [Code, Msg]);
    end;
    Inc(Size, Room - SizeInt(FStream.avail_out));
    FDone := Code = Z_STREAM_END;
    { done when there was more room than data, or at the limit }
  until FDone or (FStream.avail_out > 0) or
    ((MaxLength > 0) and (Size = MaxLength));
  SetLength(Result, Size);
  FTail := not FDone and (FStream.avail_in > 0);
end;

{ ---- TWsDeflater ---- }

constructor TWsDeflater.Create(WindowBits: Integer;
  const Settings: TWsCompressSettings);
begin
  inherited Create;
  if ZlibCore.DeflateInit2(FStream, Settings.Level, Z_DEFLATED, -WindowBits,
    Settings.MemLevel, Settings.Strategy) <> Z_OK then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid initialization option');
  FOpen := True;
end;

destructor TWsDeflater.Destroy;
begin
  if FOpen then
    ZlibCore.DeflateEnd(FStream);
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
    Code := ZlibCore.Deflate(FStream, Flush);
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
