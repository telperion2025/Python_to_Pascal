{ Recorded by src/serial_goldens.py from pySerial 3.5; do not edit. }

{$IFDEF LINUX}
procedure RunAttributes;
begin
  CheckAttributes(50, 8, 'N', 1, False, False, -1, '0 0 8b0 0 1 0 0');
  CheckAttributes(1200, 8, 'N', 1, False, False, -1, '0 0 8b0 0 9 0 0');
  CheckAttributes(9600, 8, 'N', 1, False, False, -1, '0 0 8b0 0 d 0 0');
  CheckAttributes(57600, 8, 'N', 1, False, False, -1, '0 0 8b0 0 1001 0 0');
  CheckAttributes(115200, 8, 'N', 1, False, False, -1, '0 0 8b0 0 1002 0 0');
  CheckAttributes(921600, 8, 'N', 1, False, False, -1, '0 0 8b0 0 1007 0 0');
  CheckAttributes(4000000, 8, 'N', 1, False, False, -1, '0 0 8b0 0 100f 0 0');
  CheckAttributes(31250, 8, 'N', 1, False, False, -1, '0 0 8b0 0 1000 0 0');
  CheckAttributes(250000, 8, 'N', 1, False, False, -1, '0 0 8b0 0 1000 0 0');
  CheckAttributes(9600, 5, 'N', 1, False, False, -1, '0 0 8b0 0 d 0 0');
  CheckAttributes(9600, 6, 'N', 1, False, False, -1, '0 0 8b0 0 d 0 0');
  CheckAttributes(9600, 7, 'N', 1, False, False, -1, '0 0 8b0 0 d 0 0');
  CheckAttributes(9600, 8, 'E', 1, False, False, -1, '0 0 8b0 0 d 0 0');
  CheckAttributes(9600, 8, 'O', 1, False, False, -1, '0 0 ab0 0 d 0 0');
  CheckAttributes(9600, 8, 'M', 1, False, False, -1, '0 0 40000ab0 0 d 0 0');
  CheckAttributes(9600, 8, 'S', 1, False, False, -1, '0 0 400008b0 0 d 0 0');
  CheckAttributes(9600, 8, 'N', 1.5, False, False, -1, '0 0 8f0 0 d 0 0');
  CheckAttributes(9600, 8, 'N', 2, False, False, -1, '0 0 8f0 0 d 0 0');
  CheckAttributes(9600, 8, 'N', 1, True, False, -1, '1400 0 8b0 0 d 0 0');
  CheckAttributes(9600, 8, 'N', 1, False, True, -1, '0 0 800008b0 0 d 0 0');
  CheckAttributes(19200, 7, 'E', 2, True, True, 0.5, '1400 0 800008f0 0 e 1 5');
end;

procedure RunPorts;
begin
  CheckPort('/dev/ttyACM0', 'ttyACM0', 'ttyACM0', 'USB VID:PID=2341:0043 SER=75830303934351E0D0A1 LOCATION=1-1:1.0', 'Arduino (www.arduino.cc)', '', '');
  CheckPort('/dev/ttyACM1', 'ttyACM1', 'BBC micro:bit CMSIS-DAP - mbed Serial Port', 'USB VID:PID=0D28:0204 SER=9904360259864e45 LOCATION=1-2:1.1', 'Arm', 'BBC micro:bit CMSIS-DAP', 'mbed Serial Port');
  CheckPort('/dev/ttyACM10', 'ttyACM10', 'Board in FS mode', 'USB VID:PID=2E8A:0005 SER=e6614c775b8b4a35 LOCATION=1-3:1.0', 'MicroPython', 'Board in FS mode', '');
  CheckPort('/dev/ttyAMA0', 'ttyAMA0', 'ttyAMA0', 'fe201000.serial', '', '', '');
  CheckPort('/dev/ttyS0', 'ttyS0', 'ttyS0', 'PNP0501', '', '', '');
  CheckPort('/dev/ttyUSB0', 'ttyUSB0', 'CP2102 USB to UART Bridge Controller', 'USB VID:PID=10C4:EA60 SER=0001 LOCATION=1-4.2', 'Silicon Labs', 'CP2102 USB to UART Bridge Controller', '');
  CheckPort('/dev/ttyUSB1', 'ttyUSB1', 'USB Serial', 'USB VID:PID=1A86:7523 LOCATION=1-5', '', 'USB Serial', '');
end;
{$ENDIF}

const
  PORT_NAMES = 'ttyS10 ttyS2 ttyUSB0 ttyACM11 ttyACM2 COM3 COM12 a1b2 a1b10 a01b3';
  PORT_ORDER = 'COM3 COM12 a1b2 a01b3 a1b10 ttyACM2 ttyACM11 ttyS2 ttyS10 ttyUSB0';
