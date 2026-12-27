program boards_demo;

{ A lamp and a button on a board, moved by this computer.

    boards_demo                  with a board that is only made up
    boards_demo auto             with the board that is plugged in
    boards_demo /dev/ttyACM0     with the board at this port (COM3 on Windows)
    boards_demo pi://raspberrypi with a Raspberry Pi over the network

  After the port may follow the names of the pins: lamp, button and dimmer.
  Connect the button between its pin and GND. The board needs StandardFirmata
  or MicroPython, a Raspberry Pi needs rgpiod: see the unit Boards. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Boards;

type
  { A board that is only made up, so the demo runs without one. A new kind of
    board is added to the library in the same way: the program that uses it
    does not change. The button is pressed at every second look, and the
    dimmer is turned up a little each time. }
  TMadeUpBoard = class(TBoard)
  private
    FLooks: Integer;
  protected
    procedure DoSetMode(const Pin: string; Mode: TPinMode); override;
    procedure DoWrite(const Pin: string; Value: Boolean); override;
    function DoRead(const Pin: string): Boolean; override;
    function DoAnalog(const Pin: string): Double; override;
    procedure DoPwm(const Pin: string; const Value: Double); override;
    procedure DoServo(const Pin: string; Micros: Integer); override;
    procedure DoI2cWrite(Address: Integer; const Data: RawByteString);
      override;
    function DoI2cRead(Address, Count: Integer): RawByteString; override;
  public
    function Name: string; override;
  end;

procedure TMadeUpBoard.DoSetMode(const Pin: string; Mode: TPinMode);
begin
  WriteLn('  (pin ', Pin, ' becomes ', Mode, ')');
end;

procedure TMadeUpBoard.DoWrite(const Pin: string; Value: Boolean);
begin
  WriteLn('  (pin ', Pin, ' is now ', Value, ')');
end;

function TMadeUpBoard.DoRead(const Pin: string): Boolean;
begin
  Inc(FLooks);
  Result := Odd(FLooks);
end;

function TMadeUpBoard.DoAnalog(const Pin: string): Double;
begin
  Result := FLooks * 0.2;
end;

procedure TMadeUpBoard.DoPwm(const Pin: string; const Value: Double);
begin
  WriteLn('  (pin ', Pin, ' gives pulses of ', Value * 100:0:0, '%)');
end;

procedure TMadeUpBoard.DoServo(const Pin: string; Micros: Integer);
begin
  WriteLn('  (pin ', Pin, ' gives pulses of ', Micros, ' us)');
end;

procedure TMadeUpBoard.DoI2cWrite(Address: Integer;
  const Data: RawByteString);
begin
  raise EBoardError.Create('there is no I2C on this board');
end;

function TMadeUpBoard.DoI2cRead(Address, Count: Integer): RawByteString;
begin
  Result := '';
end;

function TMadeUpBoard.Name: string;
begin
  Result := 'a made-up board';
end;

{ the name of a pin from the command line }
function PinName(Index: Integer; const Usual: string): string;
begin
  Result := ParamStr(Index);
  if Result = '' then
    Result := Usual;
end;

var
  Board: TBoard;
  Lamp, Button, Dimmer: string;
  Turn: Integer;
  Level: Double;
begin
  try
    if ParamCount = 0 then
      Board := TMadeUpBoard.Create
    else if ParamStr(1) = 'auto' then
      Board := Boards.OpenBoard
    else
      Board := Boards.OpenBoard(ParamStr(1));
    try
      WriteLn('This is ', Board.Name, '.');
      Lamp := PinName(2, '13');
      Button := PinName(3, '2');
      Dimmer := PinName(4, 'A0');
      Board.SetMode(Lamp, pmOutput);
      Board.SetMode(Button, pmInputPullUp);
      for Turn := 1 to 4 do
      begin
        { the button connects the pin to ground, so False is pressed }
        if Board.DigitalRead(Button) then
          WriteLn('The button is up.')
        else
        begin
          WriteLn('The button is pressed, so the lamp goes on.');
          Board.DigitalWrite(Lamp, True);
          Sleep(100);
          Board.DigitalWrite(Lamp, False);
        end;
        try
          Level := Board.AnalogRead(Dimmer);
          WriteLn('The dimmer stands at ', Level * 100:0:0, '%.');
        except
          { a Raspberry Pi has no analog inputs }
          on E: EBoardError do
            WriteLn('No dimmer: ', E.Message, '.');
        end;
      end;
    finally
      Board.Free;
    end;
  except
    { no board, a pin that it does not have, or the cable was pulled out }
    on E: Exception do
    begin
      WriteLn('Error: ', E.Message);
      Halt(1);
    end;
  end;
end.
