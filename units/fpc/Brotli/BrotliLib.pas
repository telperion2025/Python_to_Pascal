unit BrotliLib;

{ BrotliLib - the functions of libbrotlienc that the unit Brotli needs for
  compressing. The library is loaded when it is first used.

  Part of the port of the Python package brotli. The names are those of
  brotli/encode.h without the prefix BrotliEncoder. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

const
  { BrotliEncoderParameter }
  BROTLI_PARAM_MODE = 0;
  BROTLI_PARAM_QUALITY = 1;
  BROTLI_PARAM_LGWIN = 2;
  BROTLI_PARAM_LGBLOCK = 3;

  { BrotliEncoderOperation }
  BROTLI_OPERATION_PROCESS = 0;
  BROTLI_OPERATION_FLUSH = 1;
  BROTLI_OPERATION_FINISH = 2;

var
  Version: function: LongWord; cdecl;
  CreateInstance: function(AllocFunc, FreeFunc, Opaque: Pointer): Pointer;
    cdecl;
  DestroyInstance: procedure(State: Pointer); cdecl;
  SetParameter: function(State: Pointer; Param: LongInt; Value: LongWord):
    LongInt; cdecl;
  CompressStream: function(State: Pointer; Op: LongInt;
    var AvailableIn: SizeUInt; var NextIn: PByte; var AvailableOut: SizeUInt;
    var NextOut: PByte; TotalOut: PSizeUInt): LongInt; cdecl;
  HasMoreOutput: function(State: Pointer): LongInt; cdecl;

{ Loads the library if that was not done. False if there is none, or not
  one with all these functions. }
function Load: Boolean;

implementation

uses
  DynLibs;

const
  { the names on Linux, macOS and Windows }
  LIBRARY_NAMES: array[0..5] of string = ('libbrotlienc.so.1',
    'libbrotlienc.so', 'libbrotlienc.1.dylib', 'libbrotlienc.dylib',
    'brotlienc.dll', 'libbrotlienc.dll');

var
  LibLock: TRTLCriticalSection;
  LibHandle: TLibHandle = NilHandle;
  LibTried: Boolean = False;
  LibComplete: Boolean = False;

function Load: Boolean;

  { the address of a function; without it the library is of no use }
  procedure Find(const Name: string; out Address);
  begin
    Pointer(Address) := GetProcAddress(LibHandle, 'BrotliEncoder' + Name);
    if Pointer(Address) = nil then
      LibComplete := False;
  end;

var
  Name: string;
begin
  { only one thread may load it }
  EnterCriticalSection(LibLock);
  try
    if not LibTried then
    begin
      { try only once, also when it fails }
      LibTried := True;
      for Name in LIBRARY_NAMES do
        if LibHandle = NilHandle then
          LibHandle := LoadLibrary(Name);
      if LibHandle <> NilHandle then
      begin
        LibComplete := True;
        Find('Version', Version);
        Find('CreateInstance', CreateInstance);
        Find('DestroyInstance', DestroyInstance);
        Find('SetParameter', SetParameter);
        Find('CompressStream', CompressStream);
        Find('HasMoreOutput', HasMoreOutput);
      end;
    end;
    Result := LibComplete;
  finally
    LeaveCriticalSection(LibLock);
  end;
end;

initialization
  InitCriticalSection(LibLock);

finalization
  if LibHandle <> NilHandle then
    UnloadLibrary(LibHandle);
  DoneCriticalSection(LibLock);
end.
