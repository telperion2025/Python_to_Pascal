unit SslEnums;

{ SslEnums - the enums of Python's ssl module, for their names.

  In the unit Ssl the constants and attributes are plain integers. This unit
  has the enums that Python gives instead, over the unit Enum:

    WriteLn(SslEnums.SslEnumRepr(seOptions, Ctx.Options));
      (* <Options.OP_NO_COMPRESSION|...|OP_ALL: 2186412112> *)
    WriteLn(SslEnums.SslEnum(seTLSVersion).ByValue(
      Json.JsonInt(Ctx.MinimumVersion)).Name);

  The names and values are in sslenums.inc, which
  src/ssl_extras_goldens.py makes from CPython 3.12.13 (PSF-2.0; see
  NOTICE.md). An enum is made when it is first asked for, and belongs to this
  unit. They are not made for more than one thread before that. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  Json, Enum, Ssl;

type
  { the private ones of Python, such as _SSLMethod, have no underscore
    here }
  TSslEnumKind = (seTLSVersion, seTLSContentType, seTLSAlertType,
    seTLSMessageType, seSSLMethod, seOptions, seAlertDescription,
    seSSLErrorNumber, seVerifyFlags, seVerifyMode);

{ the enum itself }
function SslEnum(Kind: TSslEnumKind): TEnumType;
{ ssl.Options(Value) and so on; EEnumValueError for a number without a
  name, unless it is made of flags }
function SslEnumMember(Kind: TSslEnumKind; Value: Int64): TEnumMember;
{ repr() of that }
function SslEnumRepr(Kind: TSslEnumKind; Value: Int64): string;

{ repr() of ssl.Purpose.SERVER_AUTH, or of any other _ASN1Object }
function PurposeRepr(const P: TPurpose): string;
{ str() }
function PurposeStr(const P: TPurpose): string;

implementation

uses
  SysUtils, StringX;

type
  TEnumRow = record
    Kind: TSslEnumKind;
    Name: string;
    Value: Int64;
  end;

{$I sslenums.inc}

const
  NAMES: array[TSslEnumKind] of string = ('TLSVersion', '_TLSContentType',
    '_TLSAlertType', '_TLSMessageType', '_SSLMethod', 'Options',
    'AlertDescription', 'SSLErrorNumber', 'VerifyFlags', 'VerifyMode');

var
  Made: array[TSslEnumKind] of TEnumType;

function SslEnum(Kind: TSslEnumKind): TEnumType;
var
  I: Integer;
begin
  if Made[Kind] = nil then
  begin
    { _IntFlag._convert_ and _IntEnum._convert_ }
    if Kind in [seOptions, seVerifyFlags] then
      Made[Kind] := TEnumType.Create(NAMES[Kind], enkIntFlag)
    else
      Made[Kind] := TEnumType.Create(NAMES[Kind], enkInt);
    for I := 0 to High(ENUM_MEMBERS) do
      if ENUM_MEMBERS[I].Kind = Kind then
        Made[Kind].Define(ENUM_MEMBERS[I].Name,
          Json.JsonInt(ENUM_MEMBERS[I].Value));
  end;
  Result := Made[Kind];
end;

function SslEnumMember(Kind: TSslEnumKind; Value: Int64): TEnumMember;
begin
  Result := SslEnum(Kind).ByValue(Json.JsonInt(Value));
end;

function SslEnumRepr(Kind: TSslEnumKind; Value: Int64): string;
begin
  Result := SslEnumMember(Kind, Value).ToRepr;
end;

{ the name of a member of Purpose, or '' }
function PurposeName(const P: TPurpose): string;
begin
  if Ssl.PurposeIsServerAuth(P) then
    Result := 'Purpose.SERVER_AUTH'
  else if Ssl.PurposeIsClientAuth(P) then
    Result := 'Purpose.CLIENT_AUTH'
  else
    Result := '';
end;

function PurposeRepr(const P: TPurpose): string;
var
  Name: string;
begin
  Result := Format('_ASN1Object(nid=%d, shortname=%s, longname=%s, oid=%s)',
    [P.Nid, StringX.PythonReprStr(P.ShortName),
    StringX.PythonReprStr(P.LongName), StringX.PythonReprStr(P.Oid)]);
  Name := PurposeName(P);
  if Name <> '' then
    Result := '<' + Name + ': ' + Result + '>';
end;

function PurposeStr(const P: TPurpose): string;
begin
  Result := PurposeName(P);
  if Result = '' then
    Result := PurposeRepr(P);
end;

var
  K: TSslEnumKind;

finalization
  for K := Low(TSslEnumKind) to High(TSslEnumKind) do
    Made[K].Free;

end.
