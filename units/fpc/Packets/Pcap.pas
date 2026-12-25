unit Pcap;

{ Pcap - files of captured packets, as tcpdump, Wireshark and scapy's
  rdpcap and wrpcap have them (original code, from the IETF drafts
  draft-ietf-opsawg-pcap and draft-ietf-opsawg-pcapng).

  ReadPcap reads a whole file into a TPacketList. TPcapReader gives one
  record after the other, for files that are larger than the memory.
  TPcapWriter and WritePcap write the older format, pcap, with microseconds.

  Reading takes pcap in both byte orders with micro- or nanoseconds, and
  pcapng with its blocks for sections, interfaces and packets; other blocks
  are left out. Not here: compressed files, and writing pcapng. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Packets;

type
  { not a file of packets, or a damaged one }
  EPcapError = class(EPacketError);

  { one record of a file }
  TPcapRecord = record
    { seconds since 1970 }
    Time: Double;
    LinkType: Integer;
    { the bytes that were kept, and the length on the wire }
    Data: string;
    WireLength: Integer;
  end;

  TPcapReader = class
  private
    FStream: TStream;
    FOwned, FNew, FBig: Boolean;
    { ticks of the time in a second, and the link type; of each interface }
    FTicks: array of Double;
    FLinks: array of Integer;
    function Bytes(Count: Int64; Optional: Boolean): string;
    function Number(const S: string; At, Size: Integer): LongWord;
    procedure ReadInterface(const Body: string);
    procedure ReadSection(const Head: string);
    function NextOld(out Rec: TPcapRecord): Boolean;
    function NextNew(out Rec: TPcapRecord): Boolean;
  public
    constructor Create(const FileName: string);
    { AStream stays with the caller }
    constructor Create(AStream: TStream);
    destructor Destroy; override;
    { False at the end; EPcapError if the file is cut or damaged }
    function Next(out Rec: TPcapRecord): Boolean;
    { the next packet, taken apart, or nil at the end }
    function NextPacket: TPacket;
  end;

  TPcapWriter = class
  private
    FStream: TStream;
    FOwned: Boolean;
  public
    { with Append, more packets go to the end of a file that is there }
    constructor Create(const FileName: string; LinkType: Integer =
      LINK_ETHERNET; Append: Boolean = False);
    constructor Create(AStream: TStream; LinkType: Integer = LINK_ETHERNET);
    destructor Destroy; override;
    procedure Write(const Data: string; const Time: Double; WireLength:
      Integer = 0);
    procedure WritePacket(Packet: TPacket);
  end;

{ rdpcap: the first Count packets, or all }
function ReadPcap(const FileName: string; Count: Integer = -1): TPacketList;
{ wrpcap; all packets have to begin with the same kind of layer }
procedure WritePcap(const FileName: string; List: TPacketList; Append:
  Boolean = False);
procedure WritePcap(const FileName: string; const List: TPacketArray;
  Append: Boolean = False);

implementation

const
  { nothing on the wire is longer; a damaged file must not ask for more }
  LONGEST = 1 shl 26;

function Little32(Value: LongWord): string;
begin
  Result := Chr(Value and 255) + Chr(Value shr 8 and 255) +
    Chr(Value shr 16 and 255) + Chr(Value shr 24);
end;

{ ---- TPcapReader ---- }

constructor TPcapReader.Create(const FileName: string);
begin
  FOwned := True;
  if not FileExists(FileName) then
    raise EPyFileNotFoundError.CreateFmt(
      '[Errno 2] No such file or directory: ''%s''', [FileName]);
  Create(TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone));
end;

constructor TPcapReader.Create(AStream: TStream);
var
  Magic: string;
begin
  inherited Create;
  FStream := AStream;
  Magic := Bytes(4, True);
  SetLength(FTicks, 1);
  SetLength(FLinks, 1);
  if Magic = #$0A#$0D#$0D#$0A then
  begin
    FNew := True;
    FTicks := nil;
    FLinks := nil;
    ReadSection(Bytes(8, False));
    Exit;
  end;
  if (Magic = #$A1#$B2#$C3#$D4) or (Magic = #$D4#$C3#$B2#$A1) then
    FTicks[0] := 1e6
  else if (Magic = #$A1#$B2#$3C#$4D) or (Magic = #$4D#$3C#$B2#$A1) then
    FTicks[0] := 1e9
  else
    raise EPcapError.Create('not a supported capture file');
  FBig := Magic[1] = #$A1;
  Magic := Bytes(20, False);
  { the upper bits may say something about checksums }
  FLinks[0] := Number(Magic, 17, 4) and $0FFFFFFF;
end;

destructor TPcapReader.Destroy;
begin
  if FOwned then
    FStream.Free;
  inherited Destroy;
end;

{ Count bytes; '' at the end of the file if they are optional }
function TPcapReader.Bytes(Count: Int64; Optional: Boolean): string;
var
  Got, Part: LongInt;
begin
  if (Count < 0) or (Count > LONGEST) then
    raise EPcapError.Create('the capture file is damaged');
  Result := '';
  SetLength(Result, Count);
  Got := 0;
  while Got < Count do
  begin
    Part := FStream.Read(Result[Got + 1], Count - Got);
    if Part <= 0 then
      Break;
    Inc(Got, Part);
  end;
  if (Got = 0) and Optional then
    Exit('');
  if Got < Count then
    raise EPcapError.Create('the capture file is cut off');
end;

function TPcapReader.Number(const S: string; At, Size: Integer): LongWord;
var
  I: Integer;
begin
  if At + Size - 1 > Length(S) then
    raise EPcapError.Create('the capture file is damaged');
  Result := 0;
  for I := 0 to Size - 1 do
    if FBig then
      Result := Result shl 8 or Ord(S[At + I])
    else
      Result := Result shl 8 or Ord(S[At + Size - 1 - I]);
end;

function TPcapReader.NextOld(out Rec: TPcapRecord): Boolean;
var
  Head: string;
begin
  Rec := Default(TPcapRecord);
  Head := Bytes(16, True);
  Result := Head <> '';
  if not Result then
    Exit;
  Rec.Time := Number(Head, 1, 4) + Number(Head, 5, 4) / FTicks[0];
  Rec.Data := Bytes(Number(Head, 9, 4), False);
  Rec.WireLength := Number(Head, 13, 4);
  Rec.LinkType := FLinks[0];
end;

{ the rest of a section header block, whose type has been read. Each section
  has its own byte order and interfaces }
procedure TPcapReader.ReadSection(const Head: string);
var
  Order: string;
begin
  Order := Copy(Head, 5, 4);
  if Order = #$1A#$2B#$3C#$4D then
    FBig := True
  else if Order = #$4D#$3C#$2B#$1A then
    FBig := False
  else
    raise EPcapError.Create('the capture file is damaged');
  Bytes(Int64(Number(Head, 1, 4)) - 12, False);
  FTicks := nil;
  FLinks := nil;
end;

procedure TPcapReader.ReadInterface(const Body: string);
var
  At, Code, Size, N, I, Exponent: Integer;
begin
  N := Length(FLinks);
  SetLength(FLinks, N + 1);
  SetLength(FTicks, N + 1);
  FLinks[N] := Number(Body, 1, 2);
  FTicks[N] := 1e6;
  At := 9;
  while At + 3 <= Length(Body) do
  begin
    Code := Number(Body, At, 2);
    Size := Number(Body, At + 2, 2);
    if Code = 0 then
      Break;
    { if_tsresol: a power of ten, or of two }
    if (Code = 9) and (Size = 1) and (At + 4 <= Length(Body)) then
    begin
      Exponent := Ord(Body[At + 4]) and 127;
      FTicks[N] := 1;
      for I := 1 to Exponent do
        if Ord(Body[At + 4]) and 128 <> 0 then
          FTicks[N] := FTicks[N] * 2
        else
          FTicks[N] := FTicks[N] * 10;
    end;
    Inc(At, 4 + (Size + 3) div 4 * 4);
  end;
end;

function TPcapReader.NextNew(out Rec: TPcapRecord): Boolean;
var
  Head, Body: string;
  Kind, Kept: LongWord;
  Device: Integer;
begin
  Rec := Default(TPcapRecord);
  Result := False;
  repeat
    Head := Bytes(4, True);
    if Head = '' then
      Exit;
    if Head = #$0A#$0D#$0D#$0A then
    begin
      ReadSection(Bytes(8, False));
      Continue;
    end;
    Head := Head + Bytes(4, False);
    Kind := Number(Head, 1, 4);
    Body := Bytes(Int64(Number(Head, 5, 4)) - 8, False);
    if Length(Body) < 4 then
      raise EPcapError.Create('the capture file is damaged');
    SetLength(Body, Length(Body) - 4);
    case Kind of
      1: ReadInterface(Body);
      3:
        begin
          { the simple packet block has no time and no kept length }
          if FLinks = nil then
            raise EPcapError.Create('the capture file is damaged');
          Rec.WireLength := Number(Body, 1, 4);
          Kept := Length(Body) - 4;
          if Kept > LongWord(Rec.WireLength) then
            Kept := Rec.WireLength;
          Rec.Data := Copy(Body, 5, Kept);
          Rec.LinkType := FLinks[0];
          Exit(True);
        end;
      6:
        begin
          Device := Integer(Number(Body, 1, 4));
          if (Device < 0) or (Device > High(FLinks)) then
            raise EPcapError.Create('the capture file is damaged');
          Rec.Time := (Number(Body, 5, 4) * 4294967296.0 + Number(Body, 9,
            4)) / FTicks[Device];
          Kept := Number(Body, 13, 4);
          if Kept > LongWord(Length(Body)) then
            raise EPcapError.Create('the capture file is damaged');
          Rec.WireLength := Number(Body, 17, 4);
          Rec.Data := Copy(Body, 21, Kept);
          Rec.LinkType := FLinks[Device];
          Exit(True);
        end;
    end;
  until False;
end;

function TPcapReader.Next(out Rec: TPcapRecord): Boolean;
begin
  if FNew then
    Result := NextNew(Rec)
  else
    Result := NextOld(Rec);
end;

function TPcapReader.NextPacket: TPacket;
var
  Rec: TPcapRecord;
begin
  Result := nil;
  if not Next(Rec) then
    Exit;
  Result := TPacket.FromBytes(Rec.Data, Rec.LinkType);
  Result.Time := Rec.Time;
  Result.WireLength := Rec.WireLength;
end;

{ ---- TPcapWriter ---- }

constructor TPcapWriter.Create(const FileName: string; LinkType: Integer;
  Append: Boolean);
var
  Old: TPcapReader;
  F: TFileStream;
begin
  FOwned := True;
  if Append and FileExists(FileName) then
  begin
    { the same format and kind of packets }
    Old := TPcapReader.Create(FileName);
    try
      if Old.FNew or Old.FBig or (Old.FTicks[0] <> 1e6) or (Old.FLinks[0] <>
        LinkType) then
        raise EPcapError.Create('these packets cannot be added to that' +
          ' capture file');
    finally
      Old.Free;
    end;
    inherited Create;
    FStream := TFileStream.Create(FileName, fmOpenReadWrite or
      fmShareDenyWrite);
    FStream.Seek(0, soEnd);
    Exit;
  end;
  F := TFileStream.Create(FileName, fmCreate);
  Create(F, LinkType);
end;

constructor TPcapWriter.Create(AStream: TStream; LinkType: Integer);
var
  Head: string;
begin
  inherited Create;
  FStream := AStream;
  Head := #$D4#$C3#$B2#$A1#2#0#4#0 + Little32(0) + Little32(0) +
    Little32(65535) + Little32(LinkType);
  FStream.WriteBuffer(Head[1], Length(Head));
end;

destructor TPcapWriter.Destroy;
begin
  if FOwned then
    FStream.Free;
  inherited Destroy;
end;

procedure TPcapWriter.Write(const Data: string; const Time: Double;
  WireLength: Integer);
var
  Head: string;
  Ticks: Int64;
begin
  if WireLength < Length(Data) then
    WireLength := Length(Data);
  Ticks := Round(Time * 1e6);
  Head := Little32(LongWord(Ticks div 1000000 and $FFFFFFFF)) +
    Little32(Ticks mod 1000000) + Little32(Length(Data)) +
    Little32(WireLength);
  FStream.WriteBuffer(Head[1], 16);
  if Data <> '' then
    FStream.WriteBuffer(Data[1], Length(Data));
end;

procedure TPcapWriter.WritePacket(Packet: TPacket);
begin
  Write(Packet.Build, Packet.Time, Packet.WireLength);
end;

{ ---- whole files ---- }

function ReadPcap(const FileName: string; Count: Integer): TPacketList;
var
  Reader: TPcapReader;
  Packet: TPacket;
begin
  Reader := TPcapReader.Create(FileName);
  try
    Result := TPacketList.Create;
    try
      while (Count < 0) or (Result.Count < Count) do
      begin
        Packet := Reader.NextPacket;
        if Packet = nil then
          Break;
        Result.Add(Packet);
      end;
    except
      Result.Free;
      raise;
    end;
  finally
    Reader.Free;
  end;
end;

procedure WritePcap(const FileName: string; const List: TPacketArray;
  Append: Boolean);
var
  Writer: TPcapWriter;
  I, LinkType: Integer;
begin
  LinkType := LINK_ETHERNET;
  if List <> nil then
    LinkType := List[0].LinkType;
  for I := 0 to High(List) do
    if List[I].LinkType <> LinkType then
      raise EPcapError.Create('the packets begin with different layers');
  Writer := TPcapWriter.Create(FileName, LinkType, Append);
  try
    for I := 0 to High(List) do
      Writer.WritePacket(List[I]);
  finally
    Writer.Free;
  end;
end;

procedure WritePcap(const FileName: string; List: TPacketList; Append:
  Boolean);
var
  All: TPacketArray;
  I: Integer;
begin
  All := nil;
  SetLength(All, List.Count);
  for I := 0 to List.Count - 1 do
    All[I] := List[I];
  WritePcap(FileName, All, Append);
end;

end.
