#!/usr/bin/env python3
"""What netmiko 4.8.0 makes of the devices of units/fpc/NetDevices.

The devices are played by the test program itself:
    test_NetDevices serve 2299 &
    python3 src/netdevices_goldens.py 2299 \
        > units/fpc/NetDevices/netdevices_goldens.inc
"""
import re
import sys

import netmiko

PORT = int(sys.argv[1])
rows = []


def h(s):
    return s.encode().hex()


def add(kind, step, want=''):
    rows.append('%s %s %s' % (kind, h(step), h(want)))


def session(kind, user, steps):
    d = netmiko.ConnectHandler(device_type=kind, host='127.0.0.1', port=PORT,
                               username=user, password='lab',
                               secret='secret')
    add('open', kind + ' ' + user)
    for step, text in steps:
        if step == 'prompt':
            got = d.find_prompt()
        elif step == 'base':
            got = d.base_prompt
        elif step == 'enable':
            d.enable()
            got = d.find_prompt()
        elif step == 'send':
            got = d.send_command(text)
        elif step == 'raw':
            got = d.send_command(text, strip_prompt=False,
                                 strip_command=False)
        elif step == 'config':
            got = d.send_config_set(text.split('\n'))
        elif step == 'commit':
            got = 'yes' if 'commit complete' in d.commit() else 'no'
        elif step == 'save':
            # the command and the prompt are left out here
            got = d.save_config()
            got = '\n'.join(got.split('\n')[1:-1])
        # netmiko keeps blanks after a prompt in some places only, and the
        # title that a shell sets
        got = re.sub('\x1b?\\]0;[^\x07]*\x07', '', got).replace('# ', '#')
        add(step, text, re.sub(r'[ \n]+$', '', got))
    try:
        d.disconnect()
    except OSError:
        pass  # the device was faster


session('cisco_ios', 'r1', [
    ('prompt', ''), ('base', ''), ('send', 'show version'),
    ('raw', 'show version'), ('send', 'show log'), ('send', 'slow'),
    ('send', 'show nothing'), ('enable', ''),
    ('config', 'logging buffered 19999'),
    ('config', 'interface Gi0/1\ndescription x y'),
    ('prompt', ''), ('save', ''), ('send', 'show version')])
session('arista_eos', 'a1', [('prompt', ''), ('send', 'show version')])
session('juniper_junos', 'j1', [
    ('prompt', ''), ('base', ''), ('send', 'show version'),
    ('config', 'set system host-name j1'), ('prompt', '')])
session('linux', 'x1', [
    ('prompt', ''), ('send', 'ls'), ('send', 'pwd'), ('enable', ''),
    ('send', 'pwd')])

print('{ made by src/netdevices_goldens.py from netmiko %s }' %
      netmiko.__version__)
print('const')
print('  GOLDENS: array[0..%d] of string = (' % (len(rows) - 1))
for i, row in enumerate(rows):
    parts = [row[j:j + 66] for j in range(0, len(row), 66)]
    print(' +\n'.join("    '%s'" % p for p in parts) +
          (');' if i == len(rows) - 1 else ','))
