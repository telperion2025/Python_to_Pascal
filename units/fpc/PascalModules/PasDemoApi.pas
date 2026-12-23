unit PasDemoApi;

{ PasDemoApi - the interface that the demonstration library pasdemo_lib
  gives through its module, and that a program importing it uses: the
  program and the library share it (an FPC addition, for the tests of
  PascalModules). }

{$mode objfpc}{$H+}

interface

type
  IPasDemoGreeter = interface
    ['{5A1E6D8F-D7A6-48C2-B19A-ECF64A1F23EE}']
    function Greet(const Who: string): string;
    function Add(A, B: Int64): Int64;
  end;

implementation

end.
