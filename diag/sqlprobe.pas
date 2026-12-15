program sqlprobe;
{$mode objfpc}{$H+}
uses SysUtils, DynLibs;
type
  TStrFn = function: PChar; cdecl;
  TIntFn = function: Integer; cdecl;
  TOptFn = function(N: Integer): PChar; cdecl;
  TOpenFn = function(F: PChar; var Db: Pointer): Integer; cdecl;
var
  H: TLibHandle; Db: Pointer; P: PChar; I, Rc: Integer;
  Path: string;
begin
  Path := ParamStr(1);
  H := LoadLibrary(Path);
  WriteLn('load ', Path, ' -> ', H <> 0); Flush(Output);
  if H = 0 then Halt(1);
  WriteLn('libversion: ', TStrFn(GetProcAddress(H, 'sqlite3_libversion'))()); Flush(Output);
  WriteLn('threadsafe: ', TIntFn(GetProcAddress(H, 'sqlite3_threadsafe'))()); Flush(Output);
  I := 0;
  repeat
    P := TOptFn(GetProcAddress(H, 'sqlite3_compileoption_get'))(I);
    if P <> nil then WriteLn('  opt: ', P);
    Inc(I);
  until (P = nil) or (I > 80);
  Flush(Output);
  Rc := TIntFn(GetProcAddress(H, 'sqlite3_initialize'))();
  WriteLn('initialize rc: ', Rc); Flush(Output);
  Db := nil;
  Rc := TOpenFn(GetProcAddress(H, 'sqlite3_open'))(':memory:', Db);
  WriteLn('open rc: ', Rc, ' db assigned: ', Db <> nil); Flush(Output);
end.
