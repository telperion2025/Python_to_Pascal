unit DbmLib;

{ DbmLib - what DbmGnu and DbmNdbm share: the datum of the C libraries, the
  C library's errno and free, and the error of the two modules. The databases
  themselves are in those two units.

  PSF-2.0; see NOTICE.md and LICENSE-PSF.txt. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, dynlibs, Dbm;

type
  { a key or a value. The size is an int in GNU dbm and in Berkeley DB and a
    size_t in macOS; with Pad the record serves for both, because the sizes
    are below 2 GB and these processors keep the low half first }
  TDatum = record
    Data: PAnsiChar;
    Size: LongInt;
    {$IFDEF CPU64}
    Pad: LongInt;
    {$ENDIF}
  end;

  { _gdbm.error and _dbm.error, both of which are an OSError. Errno is 0 when
    the library, not the system, gave the text }
  EDbmLibError = class(EDbmOSError)
  public
    Errno: Integer;
    constructor CreateErrno(AErrno: Integer; const Filename: string = '');
  end;

{ the bytes of S as a datum, which points into S }
function DatumOf(const S: string): TDatum;
{ a copy of the bytes of D }
function DatumText(const D: TDatum): string;
{ free() of a datum that the library allocated }
procedure FreeDatum(const D: TDatum);
function GetErrno: Integer;
procedure ClearErrno;
{ the first library of Names that there is and that has the routine Probe }
function LoadFirst(const Names: array of string;
  const Probe: string): TLibHandle;

implementation

uses
  PyErrors, StringX;

{$IFDEF UNIX}
procedure c_free(P: Pointer); cdecl; external 'c' name 'free';
function c_errno: PLongInt; cdecl;
  {$IF DEFINED(DARWIN) or DEFINED(FREEBSD)}
  external 'c' name '__error';
  {$ELSEIF DEFINED(OPENBSD) or DEFINED(NETBSD)}
  external 'c' name '__errno';
  {$ELSE}
  external 'c' name '__errno_location';
  {$ENDIF}
{$ENDIF}

constructor EDbmLibError.CreateErrno(AErrno: Integer; const Filename: string);
var
  Text: string;
begin
  Text := Format('[Errno %d] %s', [AErrno, PyErrors.PyStrError(AErrno)]);
  if Filename <> '' then
    Text := Text + ': ' + StringX.PythonReprStr(Filename);
  inherited Create(Text);
  Errno := AErrno;
end;

function DatumOf(const S: string): TDatum;
begin
  Result := Default(TDatum);
  { never nil, which a library may take for "no key" }
  Result.Data := PAnsiChar(S);
  Result.Size := System.Length(S);
end;

function DatumText(const D: TDatum): string;
begin
  Result := '';
  SetString(Result, D.Data, D.Size);
end;

procedure FreeDatum(const D: TDatum);
begin
  {$IFDEF UNIX}
  c_free(D.Data);
  {$ENDIF}
end;

function GetErrno: Integer;
begin
  {$IFDEF UNIX}
  Result := c_errno^;
  {$ELSE}
  Result := 0;
  {$ENDIF}
end;

procedure ClearErrno;
begin
  {$IFDEF UNIX}
  c_errno^ := 0;
  {$ENDIF}
end;

function LoadFirst(const Names: array of string;
  const Probe: string): TLibHandle;
var
  Name: string;
begin
  for Name in Names do
  begin
    Result := dynlibs.LoadLibrary(Name);
    if Result = NilHandle then
      Continue;
    if dynlibs.GetProcAddress(Result, Probe) <> nil then
      Exit;
    dynlibs.UnloadLibrary(Result);
  end;
  Result := NilHandle;
end;

end.
