"""Generate units/fpc/XmlRpcServer/xmlrpcserver_goldens.inc from real
CPython 3.12, and pydoc_css.inc from its Lib/pydoc_data/_pydoc.css.

    LIB=<Lib of the 3.12 branch> python3.12 src/xmlrpcserver_goldens.py

netscript.py explains the steps, xmlrpc_goldens.py the values in them."""

import importlib
import io
import os
import re
import socket
import sys

import netscript
from xmlrpc_goldens import client, raw, text, value

server = importlib.import_module('xmlrpc.server')


# ---- what the servers offer; test_XmlRpcServer.pas has the same

NAMESPACE = {'client': client, '__name__': 'test'}
# without a source file, for pydoc shows the comments there
exec(r'''
def add(x, y):
    """Adds two values, see add(1, 2) and rest()."""
    return x + y

def opt(a, b=2, *, c='x, y'):
    return [a, b, c]

def rest(first, /, *others):
    """
    first	and\tothers
        indented

      less
    """
    return [first, list(others)]

def none():
    """Returns None."""

def boom(kind):
    if kind == 'fault':
        raise client.Fault(7, 'my fault')
    if kind == 'value':
        raise ValueError('bad <value>')
    if kind == 'key':
        raise KeyError('k')
    if kind == 'type':
        return {'a': 1}['b']
    raise Exception(kind)

def three(a, b, c):
    return 3

def kwonly(*, a, b, c=1):
    return 1

def same(value):
    """Returns the value.

    http://example.com/a?b=<c>&d="e" x, RFC 1234, RFC1, PEP 8, PEP-3107.
    self.same(value) and self.other, same, a.b.same() http://x
    """
    return value
''', NAMESPACE)
FUNCS = {k: NAMESPACE[k] for k in (
    'add', 'opt', 'rest', 'none', 'boom', 'three', 'kwonly', 'same')}
FUNCS['a.b.same'] = FUNCS['same']


class TInner:
    def Deep(self, x):
        """Goes <deep>."""
        return x * 2

    def _hidden(self):
        return 0


class TPlain:
    """an instance with methods"""
    def __init__(self):
        self.Sub = TInner()

    def Hello(self, name):
        """Greets."""
        return 'hello ' + name

    def Zero(self):
        """"""
        return 0

    def _private(self):
        return 1


class Dispatching:
    def _dispatch(self, method, params):
        if method == 'bad':
            raise ValueError('bad method')
        return [method, list(params)]


class Listing(Dispatching):
    def _listMethods(self):
        return ['zz', 'add', 'ask', 'bare']

    def _methodHelp(self, name):
        return '' if name == 'bare' else ' help for ' + name + '\n x'


class Arguments(Listing):
    def _get_method_argstring(self, name):
        return '' if name == 'bare' else '(args <of> %s)' % name


class Shown(TPlain):
    def _get_method_argstring(self, name):
        return '(?)'


INSTANCES = {'plain': TPlain, 'dispatching': Dispatching, 'listing': Listing,
             'arguments': Arguments, 'shown': Shown}


# ---- the servers

def handler_class(opts):
    base = server.DocXMLRPCRequestHandler if 'd' in opts else \
        server.SimpleXMLRPCRequestHandler

    class Handler(base):
        if 'p' in opts:
            rpc_paths = ()
        if 'z' in opts:
            encode_threshold = None
        if 's' in opts:
            encode_threshold = 100

        if 'o' in opts:
            def _dispatch(self, method, params):
                return ['handler', method, list(params)]
    return Handler


def server_class(opts):
    base = server.SimpleXMLRPCServer
    if 'd' in opts:
        base = server.DocXMLRPCServer
    if 'm' in opts:
        base = server.MultiPathXMLRPCServer

    class Server(base):
        _send_traceback_header = 't' in opts

        def handle_error(self, request, client_address):
            e = sys.exc_info()[1]
            print('handle_error', type(e).__name__, e)

        if 'x' in opts:
            def _marshaled_dispatch(self, *args):
                raise ValueError('broken')
    return Server


class Runner(netscript.Runner):
    disp = None

    def __init__(self):
        super().__init__('')

    def close(self):
        if self.disp and hasattr(self.disp, 'server_close'):
            self.disp.server_close()
        self.disp = None

    def register(self, disp, opts):
        for k, f in FUNCS.items():
            if 'f' in opts:
                disp.register_function(f, k)
        if 'i' in opts:
            disp.register_introspection_functions()
        if 'c' in opts:
            disp.register_multicall_functions()

    def do_dispatcher(self, opts='', encoding=''):
        """opts: f functions, i introspection, c multicall, n allow_none,
        b use_builtin_types; g CGI, d documentation"""
        cls = server.SimpleXMLRPCDispatcher
        if 'g' in opts:
            cls = server.CGIXMLRPCRequestHandler
        if 'd' in opts:
            self.disp = server.DocCGIXMLRPCRequestHandler()
        else:
            self.disp = cls('n' in opts, encoding or None, 'b' in opts)
        self.register(self.disp, opts)

    def do_start(self, opts=''):
        """as for a dispatcher, and d documentation, m paths, l log,
        t traceback header, x broken; p all paths, z no gzip, s gzip soon,
        o a handler that dispatches"""
        self.end()
        self.disp = server_class(opts)(
            ('127.0.0.1', 0), handler_class(opts), 'l' in opts, 'n' in opts,
            use_builtin_types='b' in opts)
        self.register(self.disp, opts)

    def run(self, line):
        return re.sub(r'\[\d\d/\w+/\d{4} [\d:]+\]', '[now]',
                      super().run(line))

    def do_instance(self, kind, dotted=''):
        self.disp.register_instance(INSTANCES[kind](), dotted == '1')

    def do_path(self, path, opts='', encoding=''):
        d = server.SimpleXMLRPCDispatcher('n' in opts, encoding or None)
        self.register(d, opts)
        self.disp.add_dispatcher(path, d)

    def do_call(self, name, spec='[]'):
        return self.disp._marshaled_dispatch(client.dumps(
            tuple(value(spec)), name, allow_none=True)).decode('latin-1')

    def do_marshaled(self, data=''):
        return self.disp._marshaled_dispatch(
            data.encode('utf-8', 'surrogateescape'))

    def do_methods(self):
        return self.disp.system_listMethods()

    def do_help(self, name):
        return self.disp.system_methodHelp(name)

    def do_docs(self, title='', name='', documentation=''):
        if title:
            self.disp.set_server_title(title)
            self.disp.set_server_name(name)
            self.disp.set_server_documentation(documentation)
        return self.disp.generate_html_documentation()

    def do_resolve(self, attr, dotted='1'):
        m = server.resolve_dotted_attribute(TPlain(), attr, dotted == '1')
        return callable(m)

    def do_public(self, kind):
        return server.list_public_methods(INSTANCES[kind]())

    def do_send(self, *requests):
        """raw requests on a connection of their own; the answer without
        its Date and Server"""
        s = socket.create_connection(self.disp.server_address, 20)
        s.sendall(''.join(requests).encode('utf-8', 'surrogateescape'))
        s.shutdown(socket.SHUT_WR)
        self.disp.handle_request()
        got = b''
        while more := s.recv(65536):
            got += more
        s.close()
        head, _, body = got.partition(b'\r\n\r\n')
        head = re.sub(rb'\r\n(Date|Server): [^\r]*', b'', head)
        head, n, trace = head.partition(b'X-traceback: ')
        if n:
            head += b'X-traceback: ' + trace.split(b'\n')[0].rstrip() + \
                re.search(rb'\nContent-length.*', trace, re.S)[0]
        if b'gzip' in head:
            body = b'gzip ' + client.gzip_decode(body)
            head = re.sub(rb'(Content-length: )\d+', rb'\1<n>', head)
        return repr(head) + '\n' + repr(body)

    def do_post(self, body, path='/RPC2', *headers):
        """a request; the headers come first"""
        b = unescaped(body)
        return self.do_send(
            'POST %s HTTP/1.0\r\n' % path,
            *[h + '\r\n' for h in headers],
            'Content-Length: %d\r\n\r\n' % len(b), body)

    def do_cgi(self, kind, data='', length=None):
        """get, post with CONTENT_LENGTH, or text as an argument"""
        env = {'get': {'REQUEST_METHOD': 'GET'},
               'post': {'REQUEST_METHOD': 'POST'}}.get(kind, {})
        if length:
            env['CONTENT_LENGTH'] = length
        saved = {k: os.environ.pop(k, None)
                 for k in ('REQUEST_METHOD', 'CONTENT_LENGTH')}
        os.environ.update(env)
        old = sys.stdin, sys.stdout
        sys.stdin = io.StringIO(data)
        buf = io.BytesIO()
        sys.stdout = io.TextIOWrapper(buf, 'utf-8', newline='\n')
        try:
            self.disp.handle_request(*([data] if kind == 'text' else []))
            sys.stdout.flush()
            return repr(buf.getvalue())
        finally:
            sys.stdin, sys.stdout = old
            for k in env:
                del os.environ[k]
            os.environ.update({k: v for k, v in saved.items() if v})


def unescaped(s):
    return s.encode('utf-8', 'surrogateescape')


def call(name, spec='[]'):
    return text(client.dumps(tuple(value(spec)), name, allow_none=True))


SCRIPT = r'''
= Functions
dispatcher|f
call|add|[1, 2]
call|add|['a', '<b>']
call|add|[1]
call|add
call|add|[1, 2, 3]
call|opt
call|opt|[1]
call|opt|[1, 'x']
call|opt|[1, 2, 3]
call|rest|[1]
call|rest|[1, 2, 3]
call|rest
call|none
call|none|[1]
call|boom
call|boom|['fault']
call|boom|['value']
call|boom|['key']
call|boom|['x']
call|three
call|three|[1]
call|three|[1, 2]
call|three|[1, 2, 3, 4]
call|kwonly
call|kwonly|[1]
call|same|[b'x']
call|same|[N]
call|same|[D'x']
call|a.b.same|[[]]
call|nope
call|system.listMethods
call|same|['\xc3\xa9\xe2\x82\xac']
marshaled|
marshaled|x
marshaled|<params/>
marshaled|<methodName>none</methodName>
marshaled|<methodName/>
marshaled|<fault><value/></fault>
marshaled|<params><param><value><int>x</int></value></param></params>
methods
help|add
help|opt
help|rest
help|same
help|nope
help|system.listMethods
end
= Options
dispatcher|fnb|iso-8859-1
call|none
call|same|[N, 1]
call|same|[b'x']
call|same|['\xc3\xa9\xe2\x82\xac']
call|boom|['\xc3\xa9\xe2\x82\xac']
end
dispatcher|f|ascii
call|same|['\xc3\xa9\xe2\x82\xac']
end
= Introspection
dispatcher|fi
methods
call|system.listMethods
call|system.listMethods|[1]
call|system.methodSignature
call|system.methodSignature|['add']
call|system.methodHelp
call|system.methodHelp|['add']
call|system.methodHelp|['rest']
call|system.methodHelp|['x']
call|system.methodHelp|[1]
call|system.methodHelp|[N]
call|system.methodHelp|[[]]
call|system.methodHelp|[{}]
call|system.methodHelp|['system.listMethods']
call|system.methodHelp|['system.methodSignature']
call|system.methodHelp|['system.methodHelp']
call|system.multicall|[[]]
end
= Multicall
dispatcher|fic
call|system.methodHelp|['system.multicall']
call|system.multicall
call|system.multicall|[1]
call|system.multicall|[N]
call|system.multicall|[[]]
call|system.multicall|[[{'methodName': 'add', 'params': [1, 2]}, {'methodName': 'add', 'params': [1]}, {'methodName': 'nope', 'params': []}, {'methodName': 'boom', 'params': ['fault']}]]
call|system.multicall|[[{'methodName': 'rest', 'params': 'abc'}, {'methodName': 'rest', 'params': {'k': 1}}]]
marshaled|<methodCall><methodName>system.multicall</methodName><params><param><value><array><data><value><struct><member><name>methodName</name><value>rest</value></member><member><name>params</name><value><struct><int>1</int><int>2</int><name>k</name><nil/><double>1.5</double><value/></struct></value></member></struct></value></data></array></value></param></params></methodCall>
marshaled|<methodCall><methodName>system.multicall</methodName><params><param><value><struct><int>1</int><nil/></struct></value></param></params></methodCall>
marshaled|<methodCall><methodName>same</methodName><params><param><value><struct><int>1</int><nil/></struct></value></param></params></methodCall>
call|system.multicall|[[{'methodName': 'add'}]]
call|system.multicall|[[{'params': []}]]
call|system.multicall|[[{}]]
call|system.multicall|[[1]]
call|system.multicall|[['x']]
call|system.multicall|[[[]]]
call|system.multicall|[{'a': 1}]
call|system.multicall|['ab']
call|system.multicall|[[{'methodName': 'none', 'params': []}]]
call|system.multicall|[[{'methodName': 1, 'params': []}]]
call|system.multicall|[[{'methodName': 'system.multicall', 'params': [[]]}]]
end
= An instance
dispatcher|fi
instance|plain
methods
call|Hello|['you']
call|Hello
call|Hello|[1, 2]
call|hello|['you']
call|Zero
call|Zero|[1]
call|_private
call|Sub
call|Sub.Deep|[1]
call|add|[1, 2]
help|Hello
help|Zero
help|Sub.Deep
help|_private
help|nope
end
dispatcher|
instance|plain|1
methods
call|Sub.Deep|[4]
call|Sub.Deep
call|Sub._hidden
call|Sub.nope
call|Sub.
call|.Hello
call|Hello.x
call|nope.x
help|Sub.Deep
help|Hello
end
= Instances with methods of their own
dispatcher|fi
instance|dispatching
methods
call|anything|[1, 'x']
call|bad
call|add|[1, 2]
help|anything
end
dispatcher|fi
instance|listing
methods
help|ask
help|bare
help|add
call|system.methodHelp|['ask']
end
= Attributes
resolve|Hello
resolve|Sub.Deep
resolve|_private
resolve|nope
resolve|Hello.x
resolve|Sub.
resolve|Sub._hidden
resolve|Sub._hidden.x
public|plain
public|dispatching
= Documentation
dispatcher|gd
docs
docs|<Title> & "x"|Name <&>|See add(1) or RFC 2616\n\n\n\tend
end
dispatcher|gdfic
docs
docs|T|N|same, self.same, add(1), self.add(2)
end
dispatcher|gd
instance|plain
docs
end
dispatcher|gdf
instance|plain|1
docs
end
dispatcher|gd
instance|dispatching
docs
end
dispatcher|gdf
instance|listing
docs
end
dispatcher|gd
instance|arguments
docs
end
dispatcher|gd
instance|shown
docs
end
'''


def script():
    s = [SCRIPT.strip('\n')]
    add = call('add', '[1, 2]')
    s.append('= CGI')
    s += ['dispatcher|gf', 'cgi|get', 'cgi|post|%s|%d' % (
        add, len(netscript.unescape(add))),
        'cgi|post|' + add, 'cgi|post|%s|10' % add, 'cgi|post|%s|x' % add,
        'cgi|post|%strailing|%d' % (add, len(netscript.unescape(add))),
        'cgi|text|' + add, 'cgi|text|' + call('nope'), 'cgi|post||0',
        'cgi|none|' + add, 'end', 'dispatcher|gdf', 'cgi|get',
        'cgi|text|' + add, 'end']
    s.append('= Requests')
    long = call('same', "['%s']" % ('0123456789' * 200))
    s += ['start|f', 'post|' + add, 'post|%s|/' % add,
          'post|%s|/pydoc.css' % add, 'post|%s|/other' % add,
          'post|%s|/RPC2?x' % add, 'post|' + call('nope'), 'post|x',
          'post|' + long]
    for ae in ('gzip', 'gzip;q=0', 'gzip;q=0.5', 'deflate', '', '*',
               'x, gzip ; q = 1', 'GZIP', 'gzip;Q=1', 'gzip;q=1.2.3',
               'gzip;q=.', 'gzip x;q=0', 'gzip;q=0, gzip', 'gzip, gzip;q=0',
               ';gzip', 'gzip;q=\\x20'):
        s.append('post|%s|/RPC2|Accept-Encoding: %s' % (long, ae))
    s += ['post|%s|/RPC2|Accept-Encoding: gzip' % add,
          r'send|GET / HTTP/1.0\r\n\r\n', r'send|PUT / HTTP/1.0\r\n\r\n',
          r'send|POST / HTTP/1.0\r\n\r\n',
          r'send|POST / HTTP/1.0\r\nContent-Length: x\r\n\r\n',
          r'send|POST / HTTP/1.0\r\nContent-Length: 0\r\n\r\n',
          r'send|POST / HTTP/1.0\r\nContent-Length: -1\r\n\r\n' + add,
          r'send|POST / HTTP/1.0\r\nContent-Length: -2\r\n\r\n' + add,
          r'send|POST / HTTP/1.0\r\nContent-Length: 5000\r\n\r\n' + add]
    from xmlrpc_goldens import z
    zipped = raw(z(netscript.unescape(add)))
    s += ['post|%s|/|Content-Encoding: gzip' % zipped,
          'post|%s|/|Content-Encoding: GZip' % zipped,
          'post|%s|/|Content-Encoding: gzip' % add,
          'post|%s|/|Content-Encoding: gzip' % zipped[:-4],
          'post|%s|/|Content-Encoding: identity' % add,
          'post|%s|/|Content-Encoding: Deflate' % add,
          'post||/|Content-Encoding: gzip']
    s += ['end', '= Kinds of servers', 'start|fl', 'post|' + add,
          'post|%s|/other' % add, 'end',
          'start|fx', 'post|' + add, 'end', 'start|fxt', 'post|' + add,
          'end', 'start|ft', r'send|POST / HTTP/1.0\r\n\r\n', 'end',
          'start|fp', 'post|%s|/other' % add, 'end', 'start|fz',
          'post|%s|/|Accept-Encoding: gzip' % long, 'end', 'start|fs',
          'post|%s|/|Accept-Encoding: gzip' % add, 'end', 'start|fo',
          'post|' + add, 'post|' + call('x.y'), 'end', 'start|fn',
          'post|' + call('none'), 'end', 'start|fb',
          'post|' + call('same', "[b'x']"), 'end']
    s += ['= Paths', 'start|mp', 'path|/a|f', 'path|/b|in|iso-8859-1',
          'post|%s|/a' % add, 'post|%s|/b' % add,
          'post|%s|/b' % call('system.listMethods'), 'post|%s|/c' % add,
          'post|%s|/a' % call('system.listMethods'), 'path|/a|i',
          'post|%s|/a' % add, 'end']
    s += ['= A documentation server', 'start|dfic', 'post|' + add,
          r'send|GET / HTTP/1.0\r\n\r\n',
          r'send|GET /RPC2 HTTP/1.0\r\n\r\n',
          r'send|GET /pydoc.css HTTP/1.0\r\n\r\n',
          r'send|GET /other HTTP/1.0\r\n\r\n',
          r'send|GET /other.css HTTP/1.0\r\n\r\n',
          r'send|HEAD / HTTP/1.0\r\n\r\n', 'end']
    return '\n'.join(s)


if __name__ == '__main__':
    netscript.generate('XmlRpcServer', Runner(), script())
    lib = os.environ.get('LIB') or os.path.dirname(os.__file__)
    with open(os.path.join(lib, 'pydoc_data', '_pydoc.css')) as f:
        css = f.read()
    with open(os.path.join(netscript.UNITS, 'XmlRpcServer', 'pydoc_css.inc'),
              'w', newline='\n') as f:
        f.write('{ Lib/pydoc_data/_pydoc.css of CPython 3.12. Generated by\n'
                '  src/xmlrpcserver_goldens.py. Do not edit. }\nconst\n'
                '  PYDOC_CSS =\n    %s;\n' % netscript.quote(css))
