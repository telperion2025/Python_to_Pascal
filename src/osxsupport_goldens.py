#!/usr/bin/env python3.12
"""Record what CPython 3.12's _osx_support and _aix_support do.

Writes units/fpc/Sysconfig/osxsupport_goldens.inc: one JSON object for
each case, with the function, its arguments, the scripted host (the
environment, the plist with the version of the system, files, directories
and commands with their output) and what came out: the result, the changed
variables, what went to stderr, or the exception.

Run: python3.12 src/osxsupport_goldens.py
"""

import _aix_support
import _osx_support as osx
import io
import json
import os
import random
import subprocess
import sys
import sysconfig

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Sysconfig', 'osxsupport_goldens.inc')
PLIST = '''<plist><dict>
\t<key>ProductUserVisibleVersion</key>
\t<string>%s</string>
</dict></plist>
'''
SDK = '/Library/SDKs/MacOSX10.9.sdk'
FLAGS = ['', '-arch x86_64 -g', '-arch i386 -arch x86_64 -O2 ',
         '-arch arm64 -arch x86_64 ', '-arch ppc -arch i386 -g',
         '-arch ppc -arch ppc64 -arch i386  -arch x86_64 -Wall',
         '-arch  ppc64\t-arch x86_64 -isysroot %s -g' % SDK,
         '-isysroot/no/such.sdk -arch i386 -arch ppc -arch x86_64 -O3',
         '-g -isysroot /no/such.sdk', '-O3 -Wall', '-arch',
         '-arch m68k -arch vax -g', "-arch \u00e9x -arch it's -g",
         '-arch x86_64 -arch x86_64 -g']
COMPILERS = ['gcc', 'gcc -arch i386', '/usr/bin/gcc-4.2 -pthread',
             'clang', "/opt/it's/gcc", 'cc -g', '/no/gcc', ' ']


class Done(Exception):
    pass


class Text(io.StringIO):
    def __exit__(self, *args):
        pass


def play(case):
    """runs one case on the scripted host"""
    env, vars_ = case['env'], dict(case['vars'])
    errors = io.StringIO()
    real = (os.environ, os.path.isfile, os.path.exists, os.path.isdir,
            os.system, sys.stderr, sys.maxsize, osx._read_output,
            sysconfig.get_config_var, subprocess.check_output)

    def opened(name, encoding):
        if case['plist'] is None:
            raise FileNotFoundError(2, 'No such file or directory')
        return io.StringIO(case['plist'])

    def read_output(command, capture_stderr=False):
        text = case['output'].get(('E ' if capture_stderr else 'O ') +
                                  command)
        return text if text is None else text.strip()

    def lslpp(command):
        text = case['output'].get(' '.join(command))
        if text is None:
            raise FileNotFoundError(2, 'No such file or directory',
                                    command[0])
        return text.encode()

    os.environ = env
    os.path.isfile = lambda p: p in case['files']
    os.path.exists = lambda p: p in case['dirs']
    os.path.isdir = lambda p: p in case['dirs']
    os.system = lambda c: case['system'].get(c, 1)
    sys.stderr = errors
    sys.maxsize = 2 ** 63 - 1 if case['64'] else 2 ** 31 - 1
    osx._read_output = read_output
    osx.open = opened
    sysconfig.get_config_var = vars_.get
    subprocess.check_output = lslpp
    osx._SYSTEM_VERSION = osx._SYSTEM_VERSION_TUPLE = None
    osx._cache_default_sysroot = None
    args = case['args']
    try:
        fn = case['fn']
        if fn in ('customize_config_vars', 'customize_compiler',
                  '_remove_original_values'):
            getattr(osx, fn)(vars_)
            result = None
        elif fn == 'get_platform_osx':
            result = osx.get_platform_osx(vars_, *args)
        elif fn == 'compiler_fixup':
            result = osx.compiler_fixup(*args)
        elif fn in ('aix_platform', 'aix_buildtag'):
            result = getattr(_aix_support, fn)()
        else:
            result = getattr(osx, fn)(*args)
        if result is not None:
            result = list(result) if fn != 'aix_platform' and not isinstance(
                result, str) else [result]
    except Exception as e:
        result = [type(e).__name__, str(e)]
    finally:
        (os.environ, os.path.isfile, os.path.exists, os.path.isdir,
         os.system, sys.stderr, sys.maxsize, osx._read_output,
         sysconfig.get_config_var, subprocess.check_output) = real
        del osx.open
    return [result, [[k, v] for k, v in vars_.items()], errors.getvalue()]


def host(rng, fn, args=(), **more):
    version = rng.choice(['10.3.9', '10.4', '10.4.11', '10.9', '10.15.7',
                          '11.0', '14.2.1', '26.1', '9', '10', 'x.y', ''])
    env = {'PATH': rng.choice(['/usr/bin', '/bin:/usr/bin', '', ':/opt'])}
    if rng.random() < .15:
        env['ARCHFLAGS'] = rng.choice(['-arch arm64', '', '-arch i386 -m32'])
    if rng.random() < .1:
        env[rng.choice(['CC', 'CFLAGS', 'LDSHARED', 'CXX'])] = 'mine'
    case = {'fn': fn, 'args': args, 'env': env,
            'plist': rng.choice([None, PLIST % version, PLIST % version,
                                 PLIST % version, '<plist/>']),
            'files': rng.choice([[], ['/usr/bin/gcc', '/usr/bin/clang'],
                                 ['/usr/bin/gcc-4.2', '/usr/bin/cc'],
                                 ['/bin/clang'], ["/opt/it's/gcc"]]),
            'dirs': rng.choice([[], [SDK]]), 'output': {}, 'system': {},
            'vars': {}, '64': rng.random() < .8}
    case.update(more)
    case['vars'] = [[k, v] for k, v in case['vars'].items()]
    return case


def variables(rng):
    out = {}
    for name in ('CFLAGS', 'LDFLAGS', 'PY_CFLAGS', 'BASECFLAGS'):
        if rng.random() < .8 or name == 'CFLAGS' and rng.random() < .8:
            out[name] = rng.choice(FLAGS)
    if rng.random() < .97:
        out['CC'] = rng.choice(COMPILERS)
    for name in ('CXX', 'LDSHARED', 'BLDSHARED'):
        if rng.random() < .7:
            out[name] = (rng.choice(COMPILERS) + ' ' +
                         rng.choice(FLAGS)).lstrip(' ')
    if rng.random() < .1:
        out['_OSX_SUPPORT_INITIAL_CFLAGS'] = rng.choice(FLAGS)
    if rng.random() < .7:
        out['MACOSX_DEPLOYMENT_TARGET'] = rng.choice(
            ['10.9', '10.3', '11', '14', '10.15', 'a.b', '', '12.0.1'])
    out['prefix'] = '/usr'
    return out


def cases():
    rng = random.Random(2002)
    for _ in range(300):
        yield host(rng, 'customize_config_vars', vars=variables(rng))
        yield host(rng, 'get_platform_osx',
                   ['darwin', rng.choice(['23.2.0', '8.11.1']),
                    rng.choice(['i386', 'x86_64', 'arm64', 'PowerPC',
                                'Power_Macintosh'])], vars=variables(rng))
    for _ in range(400):
        v = variables(rng)
        cc = (v.get('CC', '').split() or [''])[0]
        output = {'O /usr/bin/xcrun -find clang':
                  rng.choice([None, '/Xcode/clang\n', ''])}
        q = cc.replace("'", "'\"'\"'")
        output["O '%s' --version" % q] = rng.choice(
            [None, 'gcc 4.2 (Apple)', 'i686-apple llvm-gcc-4.2'])
        q = v.get('CC', '').replace("'", "'\"'\"'")
        system = {"echo 'int main{};' | '%s' -c -arch ppc -x c -o /dev/null "
                  "/dev/null 2>/dev/null" % q: rng.randrange(2)}
        yield host(rng, 'customize_compiler', vars=v, output=output,
                   system=system)
    for _ in range(300):
        def words():
            out = ['cc']
            for _ in range(rng.randrange(5)):
                out += rng.choice([['-arch', 'x86_64'], ['-arch', 'arm64'],
                                   ['-isysroot', SDK], ['-g'], ['-arch'],
                                   ['-isysroot/no/such.sdk'], ['-O2'],
                                   ['-isysroot', '/no.sdk'], ['-isysroot']])
            return out
        yield host(rng, 'compiler_fixup', [words(), words()])
    yield host(rng, '_remove_original_values', vars={
        'a': 'b', '_OSX_SUPPORT_INITIAL_CC': 'x', 'CC': 'y',
        '_OSX_SUPPORT_INITIAL_': ''})
    for text in (None, '', 'x\n#include <...> search starts here:\n'
                 ' /usr/include\nEnd of search list.\n /a.sdk/usr/include',
                 '#include <...> search starts here:\n /x/include\r\n'
                 ' /S/M.sdk/usr/include\u2028 /T/N.sdk/usr/include \n'
                 'End of search list.\n'):
        yield host(rng, '_default_sysroot', ['cc'], output={
            'E cc -c -E -v - </dev/null': text})
    for tool in ('clang', 'gcc', 'cc', 'ld'):
        for _ in range(6):
            yield host(rng, '_find_build_tool', [tool], output={
                'O /usr/bin/xcrun -find ' + tool:
                rng.choice([None, ' /Xcode/x \n'])})
    yield host(rng, '_find_executable', ['cc'], env={})
    lslpp = '/usr/bin/lslpp -Lqc bos.rte'
    for text in (None, '', 'bos:bos.rte:7.1.4.34: : :C: :Base OS::::::0:'
                 ':1806\n', 'bos:bos.rte:7.2.5.0:::C:::::::0::', 'a:b:c:1',
                 'bos:bos.rte:6.1.7:1415', 'bos:bos.rte:7.1:1415', 'a:5',
                 'a:b:.1.2:7', 'a:b:7.1.x:7', 'a:b:7.1.2:x',
                 'a:b:17.12.123.4:12345'):
        for _ in range(2):
            yield host(rng, 'aix_platform', output={lslpp: text})
    for gnu, date in (('powerpc-ibm-aix7.1.4.0', 1806), (None, 1806),
                      ('powerpc-ibm-aix7.1.4.0', None), ('', 5),
                      ('powerpc-ibm-aix7.2.5.0', 0), ('aix7', '12'),
                      ('aix7.1.2', 'soon'), ('aix7.1.2', '')):
        yield host(rng, 'aix_buildtag', vars={
            'BUILD_GNU_TYPE': gnu, 'AIX_BUILDDATE': date})


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    lines = []
    for case in cases():
        case['result'] = play(case)
        lines.append(json.dumps(case, separators=(',', ':')))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/osxsupport_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  cOsxCases: array[0..%d] of string = (\n'
                % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(len(lines), 'cases')


if __name__ == '__main__':
    main()
