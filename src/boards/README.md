# Boards without boards

The tests of SerialPort, Firmata, MicroPython, PiRemote, LinuxGpio and Boards
replay recorded talks, so they need no hardware. The talks were recorded with
the real programs of the boards, running on simulated hardware. This directory
has what is needed to record them again. A real board works as well: give its
port to `record`. None of this runs in CI.

| Stand-in | What is real | What is simulated |
| --- | --- | --- |
| Arduino Uno | StandardFirmata as compiled for the Uno | the ATmega328P (simavr), an EEPROM at 0x50, D7 wired to D8, 2.5 V at A0, 1 V at A1 |
| MicroPython board | MicroPython 1.22.1 and its prompt | `machine` and `microbit` (in `modules/`), files in a directory |
| Raspberry Pi | the Linux 6.8 kernel, rgpiod 0.2.0 | the pins (gpio-sim), the I2C bus (i2c-stub) |

SPI and the PWM of the hardware have no stand-in here; test_LinuxGpio checks
them against a kernel written in Pascal, whose records were compared with the
C headers.

## Arduino Uno

`StandardFirmata.cpp.hex` for the Uno is in the npm package avrgirl-arduino
(`junk/hex/uno/`); the Arduino IDE makes one too. With the package
`libsimavr-dev` installed:

    gcc -O2 -I/usr/include/simavr uno.c -o uno -lsimavrparts -lsimavr -lelf -lutil -lpthread
    ./uno StandardFirmata.cpp.hex        # prints the port
    test_Firmata record PORT
    test_Boards record uno PORT

## MicroPython

With the sources of 1.22.1 in SOURCES:

    python3 micropython_prompt.py SOURCES
    make -C SOURCES/ports/unix FROZEN_MANIFEST= MICROPY_PY_BTREE=0 \
        MICROPY_PY_FFI=0 MICROPY_PY_SSL=0
    python3 pty_run.py EMPTY_DIRECTORY SOURCES/ports/unix/build-standard/micropython -i
    test_MicroPython record PORT
    test_Boards record python PORT
    test_Boards record microbit PORT

## Raspberry Pi

A virtual machine (QEMU) with a kernel that has the modules gpio-sim and
i2c-stub, busybox, and rgpiod from the package of the same name. `pi_init.sh`
is its `/init`: it makes 28 pins, starts rgpiod on port 8889 and a shell on
port 2222, which the test uses to press the simulated buttons.

    test_PiRemote record HOST 8889
    test_Boards record pi socket://HOST:8889
    test_LinuxGpio live                  # inside the machine
    test_Boards live                     # inside the machine
