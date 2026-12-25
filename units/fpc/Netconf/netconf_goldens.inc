{ made by src/netconf_goldens.py from ncclient 0.7.2 }
const
  REQUESTS: array[0..33] of string = (
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get-config[{urn:ietf:params:xml:ns:netconf:bas' +
    'e:1.0}source[{urn:ietf:params:xml:ns:netconf:base:1.0}running[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get-config[{urn:ietf:params:xml:ns:netconf:bas' +
    'e:1.0}source[{urn:ietf:params:xml:ns:netconf:base:1.0}candidate[]]' +
    '{urn:ietf:params:xml:ns:netconf:base:1.0}filter type=subtree[{http' +
    '://example.com/x}top[{http://example.com/x}a[1]]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get[{urn:ietf:params:xml:ns:netconf:base:1.0}f' +
    'ilter type=xpath select=/a/b[c="d"][]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get-config[{urn:ietf:params:xml:ns:netconf:bas' +
    'e:1.0}source[{urn:ietf:params:xml:ns:netconf:base:1.0}running[]]{u' +
    'rn:ietf:params:xml:ns:yang:ietf-netconf-with-defaults}with-default' +
    's[trim]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get[{urn:ietf:params:xml:ns:netconf:base:1.0}f' +
    'ilter type=subtree[{http://example.com/x}top[{http://example.com/x' +
    '}a[1]]]{urn:ietf:params:xml:ns:yang:ietf-netconf-with-defaults}wit' +
    'h-defaults[explicit]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}edit-config[{urn:ietf:params:xml:ns:netconf:ba' +
    'se:1.0}target[{urn:ietf:params:xml:ns:netconf:base:1.0}candidate[]' +
    ']{urn:ietf:params:xml:ns:netconf:base:1.0}config[{http://example.c' +
    'om/x}top[{http://example.com/x}a[1]]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}edit-config[{urn:ietf:params:xml:ns:netconf:ba' +
    'se:1.0}target[{urn:ietf:params:xml:ns:netconf:base:1.0}running[]]{' +
    'urn:ietf:params:xml:ns:netconf:base:1.0}default-operation[none]{ur' +
    'n:ietf:params:xml:ns:netconf:base:1.0}test-option[test-then-set]{u' +
    'rn:ietf:params:xml:ns:netconf:base:1.0}error-option[rollback-on-er' +
    'ror]{urn:ietf:params:xml:ns:netconf:base:1.0}config[{http://exampl' +
    'e.com/x}top[{http://example.com/x}a[1]]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}copy-config[{urn:ietf:params:xml:ns:netconf:ba' +
    'se:1.0}target[{urn:ietf:params:xml:ns:netconf:base:1.0}startup[]]{' +
    'urn:ietf:params:xml:ns:netconf:base:1.0}source[{urn:ietf:params:xm' +
    'l:ns:netconf:base:1.0}running[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}copy-config[{urn:ietf:params:xml:ns:netconf:ba' +
    'se:1.0}target[{urn:ietf:params:xml:ns:netconf:base:1.0}url[file://' +
    '/tmp/x?a=1&b=2]]{urn:ietf:params:xml:ns:netconf:base:1.0}source[{u' +
    'rn:ietf:params:xml:ns:netconf:base:1.0}running[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}delete-config[{urn:ietf:params:xml:ns:netconf:' +
    'base:1.0}target[{urn:ietf:params:xml:ns:netconf:base:1.0}startup[]' +
    ']]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}lock[{urn:ietf:params:xml:ns:netconf:base:1.0}' +
    'target[{urn:ietf:params:xml:ns:netconf:base:1.0}candidate[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}unlock[{urn:ietf:params:xml:ns:netconf:base:1.' +
    '0}target[{urn:ietf:params:xml:ns:netconf:base:1.0}candidate[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}validate[{urn:ietf:params:xml:ns:netconf:base:' +
    '1.0}source[{urn:ietf:params:xml:ns:netconf:base:1.0}candidate[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}commit[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}commit[{urn:ietf:params:xml:ns:netconf:base:1.' +
    '0}confirmed[]{urn:ietf:params:xml:ns:netconf:base:1.0}confirm-time' +
    'out[120]{urn:ietf:params:xml:ns:netconf:base:1.0}persist[me & you]' +
    ']]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}commit[{urn:ietf:params:xml:ns:netconf:base:1.' +
    '0}persist-id[x]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}cancel-commit[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}discard-changes[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:yang:ietf-netconf-monitoring}get-schema[{urn:ietf:params:xml:ns' +
    ':yang:ietf-netconf-monitoring}identifier[x]{urn:ietf:params:xml:ns' +
    ':yang:ietf-netconf-monitoring}version[2020-01-01]{urn:ietf:params:' +
    'xml:ns:yang:ietf-netconf-monitoring}format[yang]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}kill-session[{urn:ietf:params:xml:ns:netconf:b' +
    'ase:1.0}session-id[7]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:notification:1.0}create-subscription[{urn:ietf:params:x' +
    'ml:ns:netconf:notification:1.0}stream[NETCONF]{urn:ietf:params:xml' +
    ':ns:netconf:notification:1.0}startTime[2026-01-01T00:00:00Z]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}command format=text[show version | match "a<b"' +
    ']]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get-configuration format=xml[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get-configuration format=text[configuration[sy' +
    'stem[]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}load-configuration action=merge format=xml[{ur' +
    'n:ietf:params:xml:ns:netconf:base:1.0}configuration[system[host-na' +
    'me[r2]]]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}load-configuration action=replace format=text[' +
    '{urn:ietf:params:xml:ns:netconf:base:1.0}configuration-text[system' +
    ' { host-name r2; }]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}load-configuration action=set format=text[{urn' +
    ':ietf:params:xml:ns:netconf:base:1.0}configuration-set[set system ' +
    'host-name r2]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}get-configuration compare=rollback format=text' +
    ' rollback=0[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[commit-configuration[' +
    ']]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[commit-configuration[' +
    'log[a note]synchronize[]check[]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[commit-configuration[' +
    'confirmed[]confirm-timeout[5]]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}load-configuration rollback=3[]]',
    '{urn:ietf:params:xml:ns:netconf:base:1.0}rpc[{urn:ietf:params:xml:' +
    'ns:netconf:base:1.0}close-session[]]');
