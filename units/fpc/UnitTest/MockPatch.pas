unit MockPatch;

{ MockPatch - patch.dict of unittest.mock of CPython 3.12
  (Lib/unittest/mock.py) for the environment variables.

  Copyright (C) 2007-2012 Michael Foord & the mock team and the Python
  Software Foundation (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

    Patch := TPatchEnviron.Create(['HOME', '/tmp', 'LANG', 'C']);
    try
      ...
    finally
      Patch.Free;
    end;

  is

    with patch.dict('os.environ', HOME='/tmp', LANG='C'): ...

  Other variables, also those that hold a dict, are replaced as a whole with
  TPatch of the unit Mock. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes, PyErrors, Os;

type
  { The environment of this process, Os.OsEnviron, has other values until
    the patch is freed. Then all variables are as they were, also those
    that the program has changed in the meantime. }
  TPatchEnviron = class
  private
    FKeys, FValues: TStringArray;
    FActive: Boolean;
  public
    { Name, value, name, value ... AClear removes all other variables }
    constructor Create(const NamesAndValues: array of string;
      AClear: Boolean = False);
    destructor Destroy; override;
    { Puts the variables back before the patch is freed }
    procedure Stop;
  end;

implementation

constructor TPatchEnviron.Create(const NamesAndValues: array of string;
  AClear: Boolean);
var
  I: Integer;
begin
  inherited Create;
  if Odd(Length(NamesAndValues)) then
    raise EPyValueError.Create('the variables are names and values in pairs');
  OsEnviron.Copy(FKeys, FValues);
  { from here on Stop has something to do, also after an error below }
  FActive := True;
  if AClear then
    OsEnviron.Clear;
  I := 0;
  while I < Length(NamesAndValues) do
  begin
    OsEnviron.SetItem(NamesAndValues[I], NamesAndValues[I + 1]);
    Inc(I, 2);
  end;
end;

procedure TPatchEnviron.Stop;
var
  I: Integer;
begin
  if not FActive then
    Exit;
  FActive := False;
  { _unpatch_dict }
  OsEnviron.Clear;
  for I := 0 to High(FKeys) do
    OsEnviron.SetItem(FKeys[I], FValues[I]);
end;

destructor TPatchEnviron.Destroy;
begin
  Stop;
  inherited Destroy;
end;

end.
