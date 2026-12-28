{ The classes of Lib/typing.py of CPython 3.12.13 that need its forms, written by src/typing_goldens.py }

const
  TYPING_CLASSES_SOURCE =
    'from abc import abstractmethod'#10#10'@runtime_checkable'#10 +
    'class SupportsInt(Protocol):'#10 +
    '    """An ABC with one abstract method __int__."""'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __int__(self) -> int:'#10'        pass'#10#10#10 +
    '@runtime_checkable'#10'class SupportsFloat(Protocol):'#10 +
    '    """An ABC with one abstract method __float__."""'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __float__(self) -> float:'#10'        pass'#10#10#10 +
    '@runtime_checkable'#10'class SupportsComplex(Protocol):'#10 +
    '    """An ABC with one abstract method __complex__."""'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __complex__(self) -> complex:'#10'        pass'#10#10 +
    #10'@runtime_checkable'#10'class SupportsBytes(Protocol):'#10 +
    '    """An ABC with one abstract method __bytes__."""'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __bytes__(self) -> bytes:'#10'        pass'#10#10#10 +
    '@runtime_checkable'#10'class SupportsIndex(Protocol):'#10 +
    '    """An ABC with one abstract method __index__."""'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __index__(self) -> int:'#10'        pass'#10#10#10 +
    '@runtime_checkable'#10'class SupportsAbs[T](Protocol):'#10 +
    '    """An ABC with one abstract method __abs__ that is covari' +
    'ant in its return type."""'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10'    def __abs__(self) -> T:'#10 +
    '        pass'#10#10#10'@runtime_checkable'#10 +
    'class SupportsRound[T](Protocol):'#10 +
    '    """An ABC with one abstract method __round__ that is cova' +
    'riant in its return type."""'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10 +
    '    def __round__(self, ndigits: int = 0) -> T:'#10 +
    '        pass'#10#10#10'class IO(Generic[AnyStr]):'#10 +
    '    """Generic base class for TextIO and BinaryIO.'#10#10 +
    '    This is an abstract, generic version of the return of ope' +
    'n().'#10#10 +
    '    NOTE: This does not distinguish between the different pos' +
    'sible'#10 +
    '    classes (text vs. binary, read vs. write vs. read/write,' +
    #10 +
    '    append-only, unbuffered).  The TextIO and BinaryIO subcla' +
    'sses'#10 +
    '    below capture the distinctions between text vs. binary, w' +
    'hich is'#10 +
    '    pervasive in the interface; however we currently do not o' +
    'ffer a'#10 +
    '    way to track the other distinctions in the type system.'#10 +
    '    """'#10#10'    __slots__ = ()'#10#10'    @property'#10 +
    '    @abstractmethod'#10'    def mode(self) -> str:'#10 +
    '        pass'#10#10'    @property'#10'    @abstractmethod'#10 +
    '    def name(self) -> str:'#10'        pass'#10#10 +
    '    @abstractmethod'#10'    def close(self) -> None:'#10 +
    '        pass'#10#10'    @property'#10'    @abstractmethod'#10 +
    '    def closed(self) -> bool:'#10'        pass'#10#10 +
    '    @abstractmethod'#10'    def fileno(self) -> int:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def flush(self) -> None:'#10'        pass'#10#10 +
    '    @abstractmethod'#10'    def isatty(self) -> bool:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def read(self, n: int = -1) -> AnyStr:'#10'        pass'#10 +
    #10'    @abstractmethod'#10'    def readable(self) -> bool:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def readline(self, limit: int = -1) -> AnyStr:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def readlines(self, hint: int = -1) -> List[AnyStr]:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def seek(self, offset: int, whence: int = 0) -> int:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def seekable(self) -> bool:'#10'        pass'#10#10 +
    '    @abstractmethod'#10'    def tell(self) -> int:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def truncate(self, size: int = None) -> int:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def writable(self) -> bool:'#10'        pass'#10#10 +
    '    @abstractmethod'#10'    def write(self, s: AnyStr) -> int:' +
    #10'        pass'#10#10'    @abstractmethod'#10 +
    '    def writelines(self, lines: List[AnyStr]) -> None:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def __enter__(self) -> ''IO[AnyStr]'':'#10'        pass'#10 +
    #10'    @abstractmethod'#10 +
    '    def __exit__(self, type, value, traceback) -> None:'#10 +
    '        pass'#10#10#10'class BinaryIO(IO[bytes]):'#10 +
    '    """Typed version of the return of open() in binary mode."' +
    '""'#10#10'    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def write(self, s: Union[bytes, bytearray]) -> int:'#10 +
    '        pass'#10#10'    @abstractmethod'#10 +
    '    def __enter__(self) -> ''BinaryIO'':'#10'        pass'#10 +
    #10#10'class TextIO(IO[str]):'#10 +
    '    """Typed version of the return of open() in text mode."""' +
    #10#10'    __slots__ = ()'#10#10'    @property'#10 +
    '    @abstractmethod'#10'    def buffer(self) -> BinaryIO:'#10 +
    '        pass'#10#10'    @property'#10'    @abstractmethod'#10 +
    '    def encoding(self) -> str:'#10'        pass'#10#10 +
    '    @property'#10'    @abstractmethod'#10 +
    '    def errors(self) -> Optional[str]:'#10'        pass'#10#10 +
    '    @property'#10'    @abstractmethod'#10 +
    '    def line_buffering(self) -> bool:'#10'        pass'#10#10 +
    '    @property'#10'    @abstractmethod'#10 +
    '    def newlines(self) -> Any:'#10'        pass'#10#10 +
    '    @abstractmethod'#10'    def __enter__(self) -> ''TextIO'':' +
    #10'        pass'#10;
