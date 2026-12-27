#!/bin/sh
# the first program of the virtual machine that stands in for a Pi
mount -t proc p /proc; mount -t sysfs s /sys; mount -t devtmpfs d /dev; mount -t configfs c /sys/kernel/config
insmod /mod/gpio-sim.ko; insmod /mod/i2c-stub.ko chip_addr=0x50
C=/sys/kernel/config/gpio-sim/pi; mkdir $C $C/bank $C/bank/line0; echo pinctrl-sim > $C/bank/label; echo 28 > $C/bank/num_lines; mkdir $C/bank/line17; echo GPIO17 > $C/bank/line17/name; echo 1 > $C/live
ifconfig lo 127.0.0.1; ifconfig eth0 10.0.2.15; route add default gw 10.0.2.2
ls /dev/gpiochip* /dev/i2c*
ls -d /sys/devices/platform/gpio-sim.0/*/sim_gpio17
cd /tmp; rgpiod -w /tmp &
echo READY
while true; do nc -ll -p 2222 -e /bin/sh; done
