unit GeoIp;

{ GeoIp - where an IP address is, from a database file on this computer.

    Db := TGeoDb.Create('GeoLite2-City.mmdb');
    try
      if Db.Find('151.101.1.168', Place) then
        WriteLn(Place.City, ', ', Place.Country, ' ', Place.Latitude:0:4);
    finally
      Db.Free;
    end;

  Reads files in the MaxMind DB format, as the packages maxminddb and geoip2
  of chapter 12 of the book "Python for Security and Networking" do. Written
  in Pascal from the published MaxMind DB File Format Specification 2.0; no
  code was translated. The databases are not part of this library; MaxMind
  and others offer them under their own terms.

  Notes:
  - An entry is a TJsonValue. Whole numbers above the range of Int64 are a
    text such as '0x1F...', and raw bytes are a text with these bytes.
  - The whole file is held in memory. Look-ups change nothing, so that
    several threads can use one database.
  - Not here: going through all networks of a file, and writing one. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, IpAddress;

type
  { the file is no such database, or is damaged }
  EGeoDb = class(Exception);

  { what the databases of cities and of countries know }
  TGeoPlace = record
    Continent, Country, CountryCode: string;
    { the state or county; '' if it is not known }
    Region, RegionCode: string;
    City, Postal, TimeZone: string;
    HasLocation: Boolean;
    Latitude, Longitude: Double;
    { it is somewhere within so many kilometres }
    RadiusKm: Integer;
    { of the databases of networks }
    AsNumber: Int64;
    AsOrganization: string;
  end;

  TGeoDb = class
  private
    FData: TByteArray;
    { of the metadata, which ends the data }
    FEnd: Integer;
    FBase: Integer;
    FNodes, FRecordBits, FIpVersion, FV4Start: Integer;
    FMetadata: TJsonValue;
    procedure Open;
    function Child(Node, Bit: Integer): Int64;
    function Value(var P: Integer; Base, Depth: Integer; var Budget:
      Integer): TJsonValue;
  public
    constructor Create(const FileName: string);
    constructor CreateFromBytes(const Data: TByteArray);
    { the entry for an address; False if there is none. Prefix is the
      length of the network that shares it }
    function Lookup(const Ip: string; out Entry: TJsonValue;
      out Prefix: Integer): Boolean;
    function Lookup(const Ip: string; out Entry: TJsonValue): Boolean;
    { the same as a record, with names in the language, such as de or fr }
    function Find(const Ip: string; out Place: TGeoPlace;
      const Language: string = 'en'): Boolean;
    { such as GeoLite2-City }
    function DatabaseType: string;
    { build_epoch: seconds since 1970 }
    function BuiltAt: Int64;
    { 4, or 6 for both kinds of addresses }
    property IpVersion: Integer read FIpVersion;
    property Metadata: TJsonValue read FMetadata;
  end;

{ an entry of a database of cities, countries or networks }
function ReadPlace(const Entry: TJsonValue; const Language: string = 'en'):
  TGeoPlace;

implementation

{ the mark in front of the metadata: AB CD EF and then MaxMind.com }
const
  MARKER: array[0..13] of Byte = ($AB, $CD, $EF, $4D, $61, $78, $4D, $69,
    $6E, $64, $2E, $63, $6F, $6D);
  { how deep an entry may be nested, and how many values it may have }
  MAX_DEPTH = 100;
  MAX_VALUES = 1000000;

function Member(const V: TJsonValue; const Name: string): TJsonValue;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    for I := 0 to High(V.Keys) do
      if V.Keys[I] = Name then
        Exit(V.Values[I]);
  Result := Json.JsonNull;
end;

{ one message for all the ways in which the data can be wrong }
procedure Damaged;
begin
  raise EGeoDb.Create('the database is damaged');
end;

{ ---- TGeoDb ---- }

constructor TGeoDb.Create(const FileName: string);
var
  F: TFileStream;
begin
  { the whole file is kept in memory, so lookups need no disk }
  inherited Create;
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    if F.Size > High(Integer) then
      raise EGeoDb.Create('the file is too large');
    SetLength(FData, F.Size);
    if FData <> nil then
      F.ReadBuffer(FData[0], Length(FData));
  finally
    F.Free;
  end;
  Open;
end;

constructor TGeoDb.CreateFromBytes(const Data: TByteArray);
begin
  inherited Create;
  FData := Copy(Data);
  Open;
end;

{ finds the metadata at the end of the file and works out where the tree and
  the data are }
procedure TGeoDb.Open;
var
  P, I, Budget: Integer;
  Same: Boolean;
  Tree, Node, Nodes: Int64;
begin
  { the mark is looked for from the end backwards, because the last one
    counts: the data could hold the same bytes by chance }
  P := Length(FData) - Length(MARKER);
  repeat
    Same := P >= 0;
    if not Same then
      raise EGeoDb.Create('this is no MaxMind database');
    for I := 0 to High(MARKER) do
      if FData[P + I] <> MARKER[I] then
      begin
        Same := False;
        Break;
      end;
    if not Same then
      Dec(P);
  until Same;
  { the metadata is one value, written like all others, with its pointers
    counted from its own start }
  I := P + Length(MARKER);
  FEnd := Length(FData);
  Budget := MAX_VALUES;
  FMetadata := Value(I, P + Length(MARKER), 0, Budget);
  { from here on nothing may read beyond the data into the metadata }
  FEnd := P;
  if Member(FMetadata, 'binary_format_major_version').IntValue <> 2 then
    raise EGeoDb.Create('another version of the format');
  Nodes := Member(FMetadata, 'node_count').IntValue;
  { each node has two records, one for a 0 and one for a 1 in the address }
  FRecordBits := Member(FMetadata, 'record_size').IntValue;
  FIpVersion := Member(FMetadata, 'ip_version').IntValue;
  if (Nodes < 0) or (Nodes > High(Integer)) or
    not (FRecordBits in [24, 28, 32]) or not (FIpVersion in [4, 6]) then
    Damaged;
  FNodes := Nodes;
  { two records of FRecordBits bits are FRecordBits / 4 bytes }
  Tree := Nodes * FRecordBits div 4;
  { the tree is followed by 16 zeros and then by the data }
  if Tree + 16 > FEnd then
    Damaged;
  FBase := Tree + 16;
  { in a database for both, IPv4 is below the first 96 zeros }
  Node := 0;
  if FIpVersion = 6 then
    for I := 1 to 96 do
      { a leaf before the 96 bits are over is kept as well: then all IPv4
        addresses have the same entry }
      if Node < FNodes then
        Node := Child(Node, 0);
  if Node > High(Integer) then
    Damaged;
  FV4Start := Node;
end;

{ the record for one bit of an address: another node, "nothing", or a place in
  the data }
function TGeoDb.Child(Node, Bit: Integer): Int64;
var
  P: Integer;
begin
  P := Int64(Node) * FRecordBits div 4;
  case FRecordBits of
    24:
      begin
        Inc(P, 3 * Bit);
        { 24 bits: two records of three bytes each }
        Result := FData[P] shl 16 + FData[P + 1] shl 8 + FData[P + 2];
      end;
    28:
      { the byte in the middle holds the top of both }
      if Bit = 0 then
        { 28 bits: three bytes for each record, and four bits of each in the
          byte between them }
        Result := (FData[P + 3] shr 4) shl 24 + FData[P] shl 16 +
          FData[P + 1] shl 8 + FData[P + 2]
      else
        Result := (FData[P + 3] and 15) shl 24 + FData[P + 4] shl 16 +
          FData[P + 5] shl 8 + FData[P + 6];
  else
    { 32 bits: two records of four bytes each }
    Inc(P, 4 * Bit);
    Result := Int64(FData[P]) shl 24 + FData[P + 1] shl 16 +
      FData[P + 2] shl 8 + FData[P + 3];
  end;
end;

{ reads the value at P and moves P behind it. Budget counts down the values,
  so that a small file cannot unfold into endless ones }
function TGeoDb.Value(var P: Integer; Base, Depth: Integer; var Budget:
  Integer): TJsonValue;

  { one byte, with a check of the end }
  function NextByte: Byte;
  begin
    if P >= FEnd then
      Damaged;
    Result := FData[P];
    Inc(P);
  end;

  { a whole number of Count bytes, high byte first }
  function Number(Count: Integer): UInt64;
  var
    I: Integer;
  begin
    Result := 0;
    for I := 1 to Count do
      Result := Result shl 8 or NextByte;
  end;

  { Count bytes as they are }
  function Raw(Count: Integer): string;
  begin
    if (Count < 0) or (Count > FEnd - P) then
      Damaged;
    Result := '';
    SetLength(Result, Count);
    if Count > 0 then
      Move(FData[P], Result[1], Count);
    Inc(P, Count);
  end;

var
  Control, Kind, Size, I, Target: Integer;
  Whole: UInt64;
  Real: Double;
  Small: Single;
  Bits: UInt32;
  Text: string;
  Name: TJsonValue;
begin
  Result := Json.JsonNull;
  { both limits are only reached by a file made to do harm }
  Dec(Budget);
  if (Depth > MAX_DEPTH) or (Budget < 0) then
    Damaged;
  { the first byte: three bits for the kind, five for the size }
  Control := NextByte;
  Kind := Control shr 5;
  Size := Control and 31;
  if Kind = 1 then
  begin
    { a pointer to a value that stands somewhere else }
    { two of the five bits say how many bytes follow, and the other three are
      the top of the number }
    I := Size shr 3;
    Whole := Number(I + 1);
    { with four bytes behind it, those three bits are not used }
    if I < 3 then
      Whole := Whole or (UInt64(Size and 7) shl (8 * (I + 1)));
    { each length starts where the one before ends, so no place has two
      spellings }
    case I of
      1: Inc(Whole, 2048);
      2: Inc(Whole, 526336);
    else
    end;
    if Whole >= UInt64(FEnd - Base) then
      Damaged;
    { pointers count from the start of the data }
    Target := Base + Integer(Whole);
    { a pointer to a pointer is not allowed }
    if FData[Target] shr 5 = 1 then
      Damaged;
    { P stays behind the pointer; only the copy in Target moves on }
    Exit(Value(Target, Base, Depth + 1, Budget));
  end;
  { 0 means that the real kind is in the next byte, minus 7 }
  if Kind = 0 then
    Kind := NextByte + 7;
  { up to 28 it is the size itself; 29 to 31 say that one, two or three more
    bytes hold the rest }
  case Size of
    29: Size := 29 + Integer(Number(1));
    30: Size := 285 + Integer(Number(2));
    31: Size := 65821 + Integer(Number(3));
  else
  end;
  case Kind of
    { texts and raw bytes }
    2, 4:
      Result := Json.JsonString(Raw(Size));
    { Double, which the file writes high byte first; Number has turned it
      around }
    3:
      begin
        if Size <> 8 then
          Damaged;
        Whole := Number(8);
        Move(Whole, Real, 8);
        Result := Json.JsonNumber(Real);
      end;
    { Single, in the same way }
    15:
      begin
        if Size <> 4 then
          Damaged;
        Bits := UInt32(Number(4));
        Move(Bits, Small, 4);
        Real := Small;
        Result := Json.JsonNumber(Real);
      end;
    { whole numbers of 16, 32 and 64 bits; leading zeros are left out, so the
      size may be anything up to the full one }
    5, 6, 8, 9:
      begin
        if Size > 8 then
          Damaged;
        Whole := Number(Size);
        { kind 8 has a sign, and only with all four bytes can it be negative }
        if (Kind = 8) and (Size = 4) then
          Result := Json.JsonInt(Int32(UInt32(Whole)))
        else if Whole > UInt64(High(Int64)) then
          { more than Int64 holds: given as hexadecimal text, so nothing is
            lost }
          Result := Json.JsonString('0x' + HexStr(Int64(Whole), 16))
        else
          Result := Json.JsonInt(Int64(Whole));
      end;
    { a whole number of 128 bits, as in IPv6 networks; as a number if it fits,
      else as hexadecimal text }
    10:
      begin
        if Size > 16 then
          Damaged;
        Text := Raw(Size);
        if (Size < 8) or ((Size = 8) and (Text[1] < #128)) then
        begin
          Whole := 0;
          for I := 1 to Size do
            Whole := Whole shl 8 or Ord(Text[I]);
          Result := Json.JsonInt(Int64(Whole));
        end
        else
        begin
          Result := Json.JsonString('0x');
          for I := 1 to Size do
            Result.StringValue := Result.StringValue +
              HexStr(Ord(Text[I]), 2);
        end;
      end;
    { an object: pairs of name and value }
    7:
      begin
        { no array is made larger than the values that may still come }
        if Size > Budget then
          Damaged;
        Result.Kind := jkObject;
        SetLength(Result.Keys, Size);
        SetLength(Result.Values, Size);
        for I := 0 to Size - 1 do
        begin
          Name := Value(P, Base, Depth + 1, Budget);
          if Name.Kind <> jkString then
            Damaged;
          Result.Keys[I] := Name.StringValue;
          Result.Values[I] := Value(P, Base, Depth + 1, Budget);
        end;
      end;
    { a list }
    11:
      begin
        if Size > Budget then
          Damaged;
        Result.Kind := jkArray;
        SetLength(Result.Items, Size);
        for I := 0 to Size - 1 do
          Result.Items[I] := Value(P, Base, Depth + 1, Budget);
      end;
    { true and false have no bytes of their own: the size is the value }
    14:
      Result := Json.JsonBool(Size <> 0);
  else
    Damaged;
  end;
end;

function TGeoDb.Lookup(const Ip: string; out Entry: TJsonValue;
  out Prefix: Integer): Boolean;
var
  Address: TIpAddress;
  Bytes: TByteArray;
  Node: Int64;
  P, Budget: Integer;
begin
  Entry := Json.JsonNull;
  Prefix := 0;
  Address := IpAddress.ParseIpAddressStr(Ip);
  if (Address.Version = 6) and (FIpVersion = 4) then
    raise EGeoDb.CreateFmt('%s: this database knows only IPv4', [Ip]);
  Bytes := IpAddress.IpPacked(Address);
  { goes down the tree from the top, one bit of the address after the other }
  Node := 0;
  { IPv4 starts below the 96 zeros, unless the database holds only IPv4 }
  if Address.Version = 4 then
    Node := FV4Start;
  while (Prefix < 8 * Length(Bytes)) and (Node < FNodes) do
  begin
    { the bits count from the highest one of the first byte }
    Node := Child(Node, Bytes[Prefix div 8] shr (7 - Prefix mod 8) and 1);
    { how many bits were needed is the length of the network's prefix }
    Inc(Prefix);
  end;
  { the address is used up and there is still a node }
  if Node < FNodes then
    Damaged;
  { exactly FNodes means that there is no entry; above that it is a place in
    the data }
  Result := Node > FNodes;
  if not Result then
    Exit;
  { counted from the end of the tree, before the 16 zeros }
  Node := Node - FNodes - 16;
  if (Node < 0) or (Node >= FEnd - FBase) then
    Damaged;
  P := FBase + Node;
  Budget := MAX_VALUES;
  Entry := Value(P, FBase, 0, Budget);
end;

function TGeoDb.Lookup(const Ip: string; out Entry: TJsonValue): Boolean;
var
  Prefix: Integer;
begin
  Result := Lookup(Ip, Entry, Prefix);
end;

function TGeoDb.Find(const Ip: string; out Place: TGeoPlace;
  const Language: string): Boolean;
var
  Entry: TJsonValue;
begin
  Result := Lookup(Ip, Entry);
  Place := ReadPlace(Entry, Language);
end;

function TGeoDb.DatabaseType: string;
begin
  Result := Member(FMetadata, 'database_type').StringValue;
end;

function TGeoDb.BuiltAt: Int64;
begin
  Result := Member(FMetadata, 'build_epoch').IntValue;
end;

function ReadPlace(const Entry: TJsonValue; const Language: string):
  TGeoPlace;

  { the names come in several languages }
  { in English if the language is not there }
  function NameOf(const V: TJsonValue): string;
  var
    Names: TJsonValue;
  begin
    Names := Member(V, 'names');
    Result := Member(Names, Language).StringValue;
    if Result = '' then
      Result := Member(Names, 'en').StringValue;
  end;

var
  V, Position: TJsonValue;
begin
  Result := Default(TGeoPlace);
  Result.Continent := NameOf(Member(Entry, 'continent'));
  { the country where the address is; others in the file are where it is
    registered }
  V := Member(Entry, 'country');
  Result.Country := NameOf(V);
  Result.CountryCode := Member(V, 'iso_code').StringValue;
  { the largest part of the country comes first: a state or province }
  V := Member(Entry, 'subdivisions');
  if V.Items <> nil then
  begin
    Result.Region := NameOf(V.Items[0]);
    Result.RegionCode := Member(V.Items[0], 'iso_code').StringValue;
  end;
  Result.City := NameOf(Member(Entry, 'city'));
  Result.Postal := Member(Member(Entry, 'postal'), 'code').StringValue;
  V := Member(Entry, 'location');
  Result.TimeZone := Member(V, 'time_zone').StringValue;
  Result.RadiusKm := Member(V, 'accuracy_radius').IntValue;
  { the coordinates are left out for some networks, and 0, 0 would be a real
    place }
  Position := Member(V, 'latitude');
  if Position.Kind = jkNumber then
  begin
    Result.HasLocation := True;
    Result.Latitude := Position.NumberValue;
    Result.Longitude := Member(V, 'longitude').NumberValue;
  end;
  { these two are in the ASN databases, which have nothing of the above }
  Result.AsNumber := Member(Entry, 'autonomous_system_number').IntValue;
  Result.AsOrganization :=
    Member(Entry, 'autonomous_system_organization').StringValue;
end;

end.
