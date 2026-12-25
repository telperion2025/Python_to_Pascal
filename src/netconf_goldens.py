#!/usr/bin/env python3
"""The requests that ncclient 0.7.2 sends, for the tests of Netconf.

The device is played by the test program itself:
    python3 src/netconf_goldens.py PATH/OF/test_Netconf \
        > units/fpc/Netconf/netconf_goldens.inc
(for the first build an include file with an empty REQUESTS will do).
"""
import subprocess
import sys
from importlib.metadata import version

from ncclient import manager
from ncclient.xml_ import to_ele

PORT = 2831
TOP = '<top xmlns="http://example.com/x"><a>1</a></top>'
BASE = 'urn:ietf:params:xml:ns:netconf:base:1.0'

server = subprocess.Popen([sys.argv[1], 'serve', str(PORT)],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          text=True)
assert server.stdout.readline() == 'ready\n'
rows = []


def connect(name):
    return manager.connect(host='127.0.0.1', port=PORT, username='new',
                           password='lab', hostkey_verify=False,
                           look_for_keys=False, allow_agent=False,
                           device_params={'name': name})


def ask(call, *args, **kw):
    call(*args, **kw)
    rows.append(server.stdout.readline().rstrip('\n'))


m = connect('default')
ask(m.get_config, source='running')
ask(m.get_config, source='candidate', filter=('subtree', TOP))
ask(m.get, filter=('xpath', '/a/b[c="d"]'))
ask(m.get)
ask(m.get_config, source='running', with_defaults='trim')
ask(m.get, filter=('subtree', TOP), with_defaults='explicit')
ask(m.edit_config, '<nc:config xmlns:nc="%s">%s</nc:config>' % (BASE, TOP))
ask(m.edit_config, '<nc:config xmlns:nc="%s">%s</nc:config>' % (BASE, TOP),
    target='running', default_operation='none', test_option='test-then-set',
    error_option='rollback-on-error')
ask(m.copy_config, source='running', target='startup')
ask(m.copy_config, source='running', target='file:///tmp/x?a=1&b=2')
ask(m.delete_config, target='startup')
ask(m.lock, 'candidate')
ask(m.unlock, 'candidate')
ask(m.validate)
ask(m.commit)
ask(m.commit, confirmed=True, timeout='120', persist='me & you')
ask(m.commit, persist_id='x')
ask(m.cancel_commit)
ask(m.discard_changes)
ask(m.get_schema, 'x', '2020-01-01', 'yang')
ask(m.kill_session, '7')
ask(m.create_subscription, stream_name='NETCONF',
    start_time='2026-01-01T00:00:00Z')
j = connect('junos')
ask(j.command, 'show version | match "a<b"', format='text')
ask(j.get_configuration, format='xml')
ask(j.get_configuration, format='text',
    filter=to_ele('<configuration><system/></configuration>'))
ask(j.load_configuration,
    config=to_ele('<system><host-name>r2</host-name></system>'))
ask(j.load_configuration, config='system { host-name r2; }',
    action='replace', format='text')
ask(j.load_configuration, config='set system host-name r2', action='set')
ask(j.compare_configuration)
ask(j.commit)
ask(j.commit, comment='a note', check=True, synchronize=True)
ask(j.commit, confirmed=True, timeout='300')
ask(j.rollback, 3)
ask(m.close_session)

print('{ made by src/netconf_goldens.py from ncclient %s }' %
      version('ncclient'))
print('const')
print('  REQUESTS: array[0..%d] of string = (' % (len(rows) - 1))
for i, row in enumerate(rows):
    parts = [row[k:k + 66] for k in range(0, len(row), 66)]
    print(' +\n'.join("    '%s'" % p.replace("'", "''") for p in parts) +
          (');' if i == len(rows) - 1 else ','))
server.stdin.write('\n')
server.stdin.close()
