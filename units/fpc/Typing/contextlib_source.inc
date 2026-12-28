{ Two classes of Lib/contextlib.py of CPython 3.12.13, written by src/typing_goldens.py }

const
  CONTEXTLIB_SOURCE =
    'import abc'#10#10'class AbstractContextManager(abc.ABC):'#10#10 +
    '    """An abstract base class for context managers."""'#10#10 +
    #10'    def __enter__(self):'#10 +
    '        """Return `self` upon entering the runtime context.""' +
    '"'#10'        return self'#10#10'    @abc.abstractmethod'#10 +
    '    def __exit__(self, exc_type, exc_value, traceback):'#10 +
    '        """Raise any exception triggered within the runtime c' +
    'ontext."""'#10'        return None'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is AbstractContextManager:'#10 +
    '            return _collections_abc._check_methods(C, "__ente' +
    'r__", "__exit__")'#10'        return NotImplemented'#10#10#10 +
    'class AbstractAsyncContextManager(abc.ABC):'#10#10 +
    '    """An abstract base class for asynchronous context manage' +
    'rs."""'#10#10#10'    async def __aenter__(self):'#10 +
    '        """Return `self` upon entering the runtime context.""' +
    '"'#10'        return self'#10#10'    @abc.abstractmethod'#10 +
    '    async def __aexit__(self, exc_type, exc_value, traceback)' +
    ':'#10 +
    '        """Raise any exception triggered within the runtime c' +
    'ontext."""'#10'        return None'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is AbstractAsyncContextManager:'#10 +
    '            return _collections_abc._check_methods(C, "__aent' +
    'er__",'#10 +
    '                                                   "__aexit__' +
    '")'#10'        return NotImplemented'#10;
