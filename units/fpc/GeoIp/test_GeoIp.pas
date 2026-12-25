program test_GeoIp;

{ Console test runner for GeoIp. The databases were made for this test, and
  what is in them was read by the package maxminddb (src/geoip_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Json, GeoIp;

{$I geoip_goldens.inc}

function Bytes(const Hex: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Hex) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(Hex, 2 * I + 1, 2));
end;

function BaseOf(const Name: string): TByteArray;
begin
  if Name = 'CITY' then
    Result := Bytes(CITY)
  else if Name = 'TYPES' then
    Result := Bytes(TYPES)
  else
    Result := Bytes(NETS);
end;

procedure TestLookups;
var
  Db: TGeoDb;
  Entry: TJsonValue;
  I, Prefix: Integer;
  Known: Boolean;
  Said: string;
begin
  for I := 0 to High(LOOKUPS) do
  begin
    Said := LOOKUPS[I].Base + ' ' + LOOKUPS[I].Ip;
    Db := TGeoDb.CreateFromBytes(BaseOf(LOOKUPS[I].Base));
    try
      Known := Db.Lookup(LOOKUPS[I].Ip, Entry, Prefix);
      TestKit.CheckStr(LOOKUPS[I].Entry, Json.JsonDump(Entry), Said);
      TestKit.CheckInt(LOOKUPS[I].Prefix, Prefix, Said + ' prefix');
      TestKit.Check(Known = (LOOKUPS[I].Entry <> 'null'), Said + ' known');
    finally
      Db.Free;
    end;
  end;
end;

procedure TestPlaces;
var
  Db: TGeoDb;
  P: TGeoPlace;
  F: TFileStream;
  Data: TByteArray;
  Name: string;
begin
  Name := GetTempFileName('', 'geo');
  Data := Bytes(CITY);
  F := TFileStream.Create(Name, fmCreate);
  try
    F.WriteBuffer(Data[0], Length(Data));
  finally
    F.Free;
  end;
  try
    Db := TGeoDb.Create(Name);
    try
      TestKit.CheckStr('Test-City', Db.DatabaseType, 'type');
      TestKit.CheckInt(1700000000, Db.BuiltAt, 'built');
      TestKit.CheckInt(6, Db.IpVersion, 'both kinds');
      TestKit.Check(Db.Find('198.51.100.1', P), 'found');
      TestKit.CheckStr('Europe|Germany|DE|Baden-W'#$C3#$BC'rttemberg|BW|' +
        'Ulm|89073|Europe/Berlin|20', P.Continent + '|' + P.Country + '|' +
        P.CountryCode + '|' + P.Region + '|' + P.RegionCode + '|' + P.City +
        '|' + P.Postal + '|' + P.TimeZone + '|' + IntToStr(P.RadiusKm),
        'place');
    TestKit.Check(P.HasLocation and (Abs(P.Latitude - 48.4) < 1E-9) and
        (Abs(P.Longitude - 9.9833) < 1E-9), 'position');
      Db.Find('2001:db8:1::', P, 'de');
      TestKit.CheckStr('Deutschland, Ulm', P.Country + ', ' + P.City,
        'in German, as far as there is any');
      Db.Find('203.0.113.255', P);
      TestKit.CheckStr('Peru//', P.Country + '/' + P.Region + '/' + P.Postal,
        'not everything is known');
      TestKit.Check(not Db.Find('127.0.0.1', P), 'nowhere');
      TestKit.Check(not P.HasLocation and (P.Country = ''), 'empty');
    finally
      Db.Free;
    end;
  finally
    DeleteFile(Name);
  end;
  P := GeoIp.ReadPlace(Json.JsonParse('{"autonomous_system_number": 64500,' +
    ' "autonomous_system_organization": "Example"}'));
  TestKit.CheckStr('64500 Example', IntToStr(P.AsNumber) + ' ' +
    P.AsOrganization, 'network');
end;

procedure TestDamage;
var
  Db: TGeoDb;
  Data, Whole: TByteArray;
  Entry: TJsonValue;
  I: Integer;
  Said: string;
  Clean: Boolean;
begin
  Said := '';
  try
    TGeoDb.CreateFromBytes(Bytes('00112233445566778899aabbccddeeff')).Free;
  except
    on E: EGeoDb do
      Said := E.Message;
  end;
  TestKit.CheckStr('this is no MaxMind database', Said, 'something else');
  Said := '';
  Db := TGeoDb.CreateFromBytes(Bytes(NETS));
  try
    Db.Lookup('::1', Entry);
  except
    on E: EGeoDb do
      Said := E.Message;
  end;
  Db.Free;
  TestKit.CheckStr('::1: this database knows only IPv4', Said, 'IPv6');
  { with one byte changed it may answer wrongly, but only EGeoDb is raised }
  Whole := Bytes(CITY);
  Clean := True;
  for I := 0 to High(Whole) do
  begin
    Data := Copy(Whole);
    Data[I] := Data[I] xor $FF;
    try
      Db := TGeoDb.CreateFromBytes(Data);
      try
        Db.Lookup('198.51.100.7', Entry);
      finally
        Db.Free;
      end;
    except
      on E: EGeoDb do
        ;
      on E: Exception do
      begin
        if Clean then
          WriteLn(I, ' ', E.ClassName, ' ', E.Message);
        Clean := False;
      end;
    end;
  end;
  TestKit.Check(Clean, 'damaged in one place');
end;

begin
  TestLookups;
  TestPlaces;
  TestDamage;
  Halt(TestKit.TestFinish);
end.
