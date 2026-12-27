#!/bin/sh
DoExitAsm ()
{ echo "An error occurred while assembling $1"; exit 1; }
DoExitLink ()
{ echo "An error occurred while linking $1"; exit 1; }
echo Linking test_SerialPort.exe
OFS=$IFS
IFS="
"
/usr/bin/ld -b pei-x86-64  --gc-sections    --entry=_mainCRTStartup    -o test_SerialPort.exe link6530.res
if [ $? != 0 ]; then DoExitLink test_SerialPort.exe; fi
IFS=$OFS
