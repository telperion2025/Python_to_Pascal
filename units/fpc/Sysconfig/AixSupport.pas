unit AixSupport;

{ AixSupport - Pascal port of Python's _aix_support module.

  Translated from CPython 3.12.13 Lib/_aix_support.py. See NOTICE.md for
  attribution (PSF-2.0; full license text in LICENSE-PSF.txt).

  The unit Sysconfig calls AixPlatform for the name of the platform. On
  AIX the binary compatibility depends on the version, the release, the
  technology level and the build date of the fileset bos.rte.

  AixLslppHook gives what the command /usr/bin/lslpp -Lqc bos.rte writes,
  so that the answer for an AIX machine can be had on any host. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Sysconfig;

type
  { False if the command cannot be run }
  TAixLslppFunc = function(out Output: string): Boolean;

var
  AixLslppHook: TAixLslppFunc;

{ aix_platform: the running system, such as 'aix-7105-1806-64' }
function AixPlatform: string;
{ aix_buildtag: the system that Python was built on }
function AixBuildtag: string;

implementation

uses
  Re, OsxSupport;

{ int(S) }
function ToInt(const S: string): Int64;
var
  Digits: string;
begin
  if not Sysconfig.PyIntParse(S, Digits) then
    { DOWNPORT: raise -> error code }
    raise ESysconfigValueError.Create(
      'invalid literal for int() with base 10: ' +
      Sysconfig.PyStrRepr(S));
  Result := StrToInt64(Digits);
end;

{ _aix_tag; a build date of 0 is not known }
function AixTag(Version, Release, Level, BuildDate: Int64): string;
const
  Bits: array[Boolean] of Integer = (32, 64);
begin
  if BuildDate = 0 then
    BuildDate := 9988;
  Result := 'aix-' + LowerCase(IntToHex(Version, 1)) +
    Format('%d%.2d-%.4d-%d', [Release, Level, BuildDate,
      Bits[Sysconfig.SysMaxSize64]]);
end;

{ _aix_vrtl and _aix_tag: the first three parts of a version }
function TagOf(const Vrmf: string; BuildDate: Int64): string;
var
  Parts: TStringArray;
  Version, Release: Int64;
begin
  Parts := Vrmf.Split(['.']);
  { an empty text has one empty part }
  if Parts = nil then
    Parts := TStringArray.Create('');
  if Length(Parts) < 3 then
    { DOWNPORT: raise -> error code }
    raise ESysconfigValueError.CreateFmt(
      'not enough values to unpack (expected 3, got %d)',
      [Length(Parts)]);
  if Parts[0] = '' then
    { DOWNPORT: raise -> error code }
    raise ESysconfigIndexError.Create('string index out of range');
  { only the last digit, as in 'powerpc-ibm-aix7' }
  Version := ToInt(Parts[0][Length(Parts[0])]);
  Release := ToInt(Parts[1]);
  Result := AixTag(Version, Release, ToInt(Parts[2]), BuildDate);
end;

function AixPlatform: string;
var
  Output: string;
  Parts: TStringArray;
  BuildDate: Int64;
begin
  if not AixLslppHook(Output) then
    { DOWNPORT: raise -> error code }
    raise ESysconfigOSError.CreateNotFound('/usr/bin/lslpp');
  { strip() }
  Parts := Re.ReSub('\A\s+|\s+\Z', '', Output).Split([':']);
  BuildDate := 9988;
  if (Parts <> nil) and (Parts[High(Parts)] <> '') then
    BuildDate := ToInt(Parts[High(Parts)]);
  if Length(Parts) < 3 then
    { DOWNPORT: raise -> error code }
    raise ESysconfigIndexError.Create('list index out of range');
  Result := TagOf(Parts[2], BuildDate);
end;

function AixBuildtag: string;
var
  V: TScValue;
  Digits: string;
  BuildDate: Int64;
begin
  { configure writes it into the Makefile }
  V := Sysconfig.GetConfigVar('AIX_BUILDDATE');
  if (V.Kind = skNone) or not Sysconfig.PyIntParse(V.S, Digits) then
    { DOWNPORT: raise -> error code }
    raise ESysconfigValueError.Create(
      'AIX_BUILDDATE is not defined or invalid: ' + Sysconfig.ScRepr(V));
  BuildDate := StrToInt64(Digits);
  V := Sysconfig.GetConfigVar('BUILD_GNU_TYPE');
  if (V.Kind = skNone) or (V.S = '') or
    ((V.Kind = skInt) and (V.S = '0')) then
    { DOWNPORT: raise -> error code }
    raise ESysconfigValueError.Create('BUILD_GNU_TYPE is not defined');
  Result := TagOf(V.S, BuildDate);
end;

function HostLslpp(out Output: string): Boolean;
begin
  Result := FileExists('/usr/bin/lslpp') and OsxSupport.OsxReadOutputHook(
    '/usr/bin/lslpp -Lqc bos.rte', False, Output);
end;

initialization
  AixLslppHook := @HostLslpp;

end.
