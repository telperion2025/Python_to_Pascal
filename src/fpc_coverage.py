#!/usr/bin/env python3
"""Generate docs/FPC-COVERAGE.md: CPython 3.12 stdlib vs FPC coverage.

FPC-first inventory. Statuses:
  full          repo port documents complete in-scope API
  subset        partial port; documented gaps remain
  missing       no repo/shipped FPC unit identified
  RTL already   shipped FPC RTL/FCL functionality; API parity not claimed
  needs backend portable core possible; OS/external backend required
  out of scope  not currently targeted; revisit only by explicit decision

Classifications are planning labels, not proof of API compatibility.
Run: python3 src/fpc_coverage.py
"""
from __future__ import annotations

import os
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "FPC-COVERAGE.md"

# Public CPython 3.12 sys.stdlib_module_names snapshot (underscore-private
# modules and __future__ excluded). Platform-specific names may appear;
# classify them out-of-scope unless a backend is explicitly planned.
CPYTHON_312_MODULES = ['abc', 'aifc', 'antigravity', 'argparse', 'array', 'ast', 'asyncio', 'atexit', 'audioop', 'base64', 'bdb', 'binascii', 'bisect', 'builtins', 'bz2', 'cProfile', 'calendar', 'cgi', 'cgitb', 'chunk', 'cmath', 'cmd', 'code', 'codecs', 'codeop', 'collections', 'colorsys', 'compileall', 'concurrent', 'configparser', 'contextlib', 'contextvars', 'copy', 'copyreg', 'crypt', 'csv', 'ctypes', 'curses', 'dataclasses', 'datetime', 'dbm', 'decimal', 'difflib', 'dis', 'doctest', 'email', 'encodings', 'ensurepip', 'enum', 'errno', 'faulthandler', 'fcntl', 'filecmp', 'fileinput', 'fnmatch', 'fractions', 'ftplib', 'functools', 'gc', 'genericpath', 'getopt', 'getpass', 'gettext', 'glob', 'graphlib', 'grp', 'gzip', 'hashlib', 'heapq', 'hmac', 'html', 'http', 'idlelib', 'imaplib', 'imghdr', 'importlib', 'inspect', 'io', 'ipaddress', 'itertools', 'json', 'keyword', 'lib2to3', 'linecache', 'locale', 'logging', 'lzma', 'mailbox', 'mailcap', 'marshal', 'math', 'mimetypes', 'mmap', 'modulefinder', 'msilib', 'msvcrt', 'multiprocessing', 'netrc', 'nis', 'nntplib', 'nt', 'ntpath', 'nturl2path', 'numbers', 'opcode', 'operator', 'optparse', 'os', 'ossaudiodev', 'pathlib', 'pdb', 'pickle', 'pickletools', 'pipes', 'pkgutil', 'platform', 'plistlib', 'poplib', 'posix', 'posixpath', 'pprint', 'profile', 'pstats', 'pty', 'pwd', 'py_compile', 'pyclbr', 'pydoc', 'pydoc_data', 'pyexpat', 'queue', 'quopri', 'random', 're', 'readline', 'reprlib', 'resource', 'rlcompleter', 'runpy', 'sched', 'secrets', 'select', 'selectors', 'shelve', 'shlex', 'shutil', 'signal', 'site', 'smtplib', 'sndhdr', 'socket', 'socketserver', 'spwd', 'sqlite3', 'sre_compile', 'sre_constants', 'sre_parse', 'ssl', 'stat', 'statistics', 'string', 'stringprep', 'struct', 'subprocess', 'sunau', 'symtable', 'sys', 'sysconfig', 'syslog', 'tabnanny', 'tarfile', 'telnetlib', 'tempfile', 'termios', 'textwrap', 'this', 'threading', 'time', 'timeit', 'tkinter', 'token', 'tokenize', 'tomllib', 'trace', 'traceback', 'tracemalloc', 'tty', 'turtle', 'turtledemo', 'types', 'typing', 'unicodedata', 'unittest', 'urllib', 'uu', 'uuid', 'venv', 'warnings', 'wave', 'weakref', 'webbrowser', 'winreg', 'winsound', 'wsgiref', 'xdrlib', 'xml', 'xmlrpc', 'zipapp', 'zipfile', 'zipimport', 'zlib', 'zoneinfo']

# Existing repo ports. Conservative "subset" unless documented complete;
# per-unit NOTICE.md is authoritative. Keys are CPython module names.
REPO_MODULES = {
    "array": ("ArrayX", "full", "all of arraymodule.c but for pickling: every typecode (u too), slices, concatenation, comparisons, repr, files; LP64 l/L=q/Q; 5000 CPython goldens"),
    "argparse": ("ArgParse/ArgParseFiles", "full", "argparse translated whole: groups, sub-parsers, parents, formatters, intermixed parsing, argument files, own actions and types, registries, exit_on_error, FileType (ArgParseFiles); 409 CPython parsers; int is Int64, no gettext catalogues"),
    "fnmatch": ("FnMatch", "full", "fnmatchcase/filter/translate byte-exact; flavour fnmatch via OsPath"),
    "glob": ("Glob", "full", "line-by-line _iglob translation: root_dir, dir_fd, recursive, hidden, escape; 6814 CPython goldens; strings only"),
    "graphlib": ("GraphLib", "full", "TopologicalSorter for any node type (generic, hash/eq/repr functions) + CycleError; materialized static_order; see NOTICE"),
    "shlex": ("Shlex", "full", "whole shlex class (streams, push_source/sourcehook, punctuation_chars, debug) + split/quote/join; see NOTICE"),
    "base64": ("Base64X", "full", "b64/b32/b32hex/b16 + a85/b85, the legacy interface over streams and bytes, and the command line; 500 CPython goldens of it"),
    "binascii": ("Binascii", "full", "all 3.12 functions (uu/base64/qp/hex with sep/crc_hqx/crc32) + Error/Incomplete; bytes as TByteArray, str overloads; see NOTICE"),
    "codecs": ("Codecs/CodecStreams", "full", "every codec of the C core, the registry, error handlers, incremental codecs with state, and the streams: StreamReader, StreamWriter, StreamReaderWriter, StreamRecoder, open, EncodedFile, iterencode, iterdecode (CodecStreams); 7550 CPython goldens; no charmap_build"),
    "encodings": ("Encodings/CjkCodecs/CodePages", "full", "all 68 charmaps, all 24 CJK codecs (CjkCodecs, a translation of Modules/cjkcodecs with its tables), punycode, idna (NFKC 3.2.0) with incremental forms, mbcs and oem on Windows (CodePages), and every alias; 7400 CPython goldens, 2100 CJK sessions and digests over all characters"),
    "ast": ("Ast/AstOpt", "subset", "Lib/ast.py translated over a parser of the full 3.12 grammar: parse (4 modes) with its SyntaxWarnings, dump, literal_eval, unparse, visitors, locations; nodes are TJsonValue objects; constant folding of the compiler (AstOpt); 1477 CPython steps; adaptations per NOTICE"),
    "dataclasses": ("Dataclasses", "subset", "_process_class and helpers translated over the PyObjects model, which runs dataclasses.py's definitions: @dataclass/field/fields/is_dataclass/make_dataclass with CPython's signatures, reprs, hash table, frozen/kw_only/slots and errors; 495 CPython steps; plus the TJsonValue instance API; instances of model classes not made, per NOTICE"),
    "weakref": ("Weakref", "full", "ref/proxy/WeakMethod, WeakKeyDictionary/WeakValueDictionary/WeakSet and finalize for any TObject, whose destruction is noticed through its method table; subclasses of ref, members of a proxy by name or with its class known; 1414 CPython steps"),
    "code": ("Code", "subset", "code.py and codeop.py translated over a compile() with the parser's incomplete-input flags, constant folding and the compiler's SyntaxErrors and SyntaxWarnings; code runs through an exec hook, for there is no interpreter; line editing through Readline, sys.last_exc in Traceback; 3600 CPython steps; see NOTICE"),
    "inspect": ("Inspect", "subset", "inspect.py translated over a model of Python objects built from module source: signature machinery, Parameter/Signature/BoundArguments, getfullargspec, getcallargs, predicates, getsource/getblock, getdoc, getmodule, get_annotations, getmembers, classify_class_attrs, getattr_static, getclosurevars; 1049 CPython steps; no frames, generator or coroutine state (compiled programs have none)"),
    "importlib": ("Importlib", "subset", "the import system of Lib/importlib translated: specs, modules, loaders, finders, path hooks and caches, .pyc headers, LazyLoader, import_module, reload; running code needs the hooks ImportCompile and ImportExec"),
    "importlib.metadata": ("ImportlibMetadata", "full", "Lib/importlib/metadata translated: distribution, distributions, metadata, version, entry_points, files, requires, packages_distributions; PathDistribution over dist-info and egg-info directories, eggs and archives, MetadataPathFinder with FastPath and Lookup, EntryPoint and EntryPoints, the Message adapter with json; names in all scripts; 211 CPython steps; keyword arguments as arrays"),
    "importlib.resources": ("ImportlibResources", "subset", "Lib/importlib/resources translated: files, as_file, the readers of directories, archives and namespace packages, MultiplexedPath, CompatibilityFiles, the functions of _legacy, and the zipfile.Path that a Traversable needs; 265 CPython steps; no files() without an anchor; simple.py (broken in 3.12.13) not ported"),
    "email": ("Email", "full", "Lib/email translated: Message/EmailMessage/MIMEPart, feedparser/parser, generators, header, charset, utils, _header_value_parser, headerregistry, contentmanager, policy, mime/*; 2475 CPython steps; adaptations per NOTICE"),
    "http": ("Http/HttpClient/HttpServer/CookieJar", "full", "HTTPStatus/HTTPMethod + cookies (Http); http.client over real sockets and TLS (HttpClient); http.server HTTPServer/ThreadingHTTPServer/BaseHTTPRequestHandler/SimpleHTTPRequestHandler/CGIHTTPRequestHandler (HttpServer); http.cookiejar (CookieJar), 673 CPython scripts; the command line of http.server"),
    "dbm": ("Dbm/DbmGnu/DbmNdbm", "full", "dbm.dumb, dbm.gnu and dbm.ndbm over the libraries of the system, whichdb and open; 1098 CPython session goldens incl. file bytes"),
    "shelve": ("Dbm", "full", "Shelf over any store of byte strings, writeback, keyencoding, DbfilenameShelf, BsdDbShelf; a changed value has to be set again; 700 CPython sessions"),
    "xmlrpc": ("XmlRpc", "full", "XmlRpc and XmlRpcServer: client.py and server.py translated: dumps, loads, Transport, SafeTransport, ServerProxy, MultiCall, the servers, documentation and CGI; own XML event parser after expat; tuples, objects, struct keys of any type and own types; 2550 CPython steps"),
    "ftplib": ("Ftplib", "full", "FTP and FTP_TLS over real sockets, active and passive transfers, IPv4 and IPv6"),
    "stat": ("Stat", "full", "mode constants, predicates and filemode; os.stat_result with nanoseconds"),
    "signal": ("Signal", "full", "signalmodule.c translated: handler table, trip/check, main-thread rules, raise_signal, strsignal, valid_signals, alarm/pause, setitimer/getitimer, siginterrupt, set_wakeup_fd, pthread_kill/sigmask, sigpending, sigwait/sigwaitinfo/sigtimedwait; 700 CPython goldens; Windows C-runtime backend; handlers run at C-level check points"),
    "os": ("Os/OsPosix/OsPopen/OsNt", "full", "os.py and posixmodule.c translated, POSIX and Windows: environ, makedirs/walk/renames, stat/scandir/links/chmod/utime, fd I/O, fork/exec/spawn/wait, register_at_fork, system, urandom (Os); dir_fd, fwalk, posix_spawn, statvfs, xattrs, terminals, sessions, sched_*, sysconf, copy_file_range (OsPosix); popen, fdopen, device_encoding (OsPopen); startfile, add_dll_directory, drives and volumes (OsNt); a name is one string for str and bytes; CPython sessions per OS"),
    "threading": ("Threading", "full", "translation of threading.py over the _thread primitives (lock, RLock, _local), with its clean-up after a fork; method targets; no settrace/setprofile, for there is no interpreter; CPython sessions"),
    "smtplib": ("Smtplib", "full", "SMTP, SMTP_SSL, STARTTLS and LMTP over real sockets, AUTH, sendmail, and send_message for messages of the Email unit; audit events"),
    "poplib": ("Poplib", "full", "POP3 over sockets, POP3_SSL and STLS over Ssl, every command, APOP, capabilities, timeouts, debug output; CPython goldens against a scripted server"),
    "nntplib": ("Nntplib", "full", "NNTP, NNTP_SSL and STARTTLS over real sockets, every command, overviews, posting, decode_header"),
    "imaplib": ("Imaplib", "full", "IMAP4, IMAP4_SSL and STARTTLS over real sockets, IMAP4_stream over a command, every command, literals, UTF-8 mode, debug log"),
    "wsgiref": ("Wsgiref", "full", "Lib/wsgiref translated: util, headers, handlers (SimpleHandler, CGIHandler, IISCGIHandler), simple_server over HttpServer, validate; no wsgiref.types (typing protocols) per NOTICE"),
    "ssl": ("Ssl", "full", "SSLContext, SSLSocket over SocketX, SSLObject and MemoryBIO, sessions, ALPN, SNI, client certificates, certificate decoding and the SSLError family over OpenSSL 1.1.1/3, whose libraries it needs at run time; unit SslEnums: the enums"),
    "asyncio": ("Asyncio", "full", "event loop, coroutines, asynchronous generators, tasks, groups, timeouts, locks, queues, threads, signals, policies, debug mode, Runner; unit AsyncNet: transports, TLS, streams, datagrams, sock_ methods, pipes, subprocesses, child watchers (Unix) and the proactor loop of Windows; no python -m asyncio"),
    "multiprocessing": ("Multiprocessing", "full", "processes by fork, spawn and forkserver, locks, queues, pipes and listeners, sending connections and sockets, shared memory, ctypes values and structures, Pool/ThreadPool, managers with proxies, resource tracker; unit MpXmlRpc: the xmlrpclib serializer"),
    "curses": ("Curses", "full", "the module, panels, textpad, ascii and has_key, translated over the ncurses library of the system (none on Windows, as in Python); terminfo reader without a library"),
    "tkinter": ("Tkinter", "full", "_tkinter and Lib/tkinter translated over the Tcl/Tk 8.6 libraries of the system: all widgets, ttk, tix, font, the dialogs, scrolledtext, dnd; 976 and 494 checks against CPython 3.12 on Linux; see NOTICE"),
    "bisect": ("Bisect", "full", "Double core + generic veneer (any type, lo/hi, key= as T->K function) for all four functions; see NOTICE"),
    "collections": ("CollectionsX", "full", "deque of any type (TPyDeque<T>); dict, defaultdict, OrderedDict, Counter, ChainMap, UserDict and UserList of any type in the unit PyDicts (6009 CPython steps); namedtuple as a record with values of every kind; UserString with all of Unicode; no keyword arguments, pickling or dictionary views; see NOTICE"),
    "csv": ("Csv", "full", "reader/writer/Sniffer transliterated; value API with QUOTE_NONNUMERIC/STRINGS/NOTNULL; DictReader/Writer; in-memory strings; see NOTICE"),
    "datetime": ("DateTimeX/DateTimeTz/DateTimeLocal/DateTimePickle", "full", "date, time, datetime, timedelta to the microsecond over the whole range; fromisoformat, strptime, strftime with glibc's flags; isocalendar/ctime/combine; tzinfo subclasses, timezone with a name and folds (DateTimeTz); local time (DateTimeLocal); hash() with Python's values; pickle (DateTimePickle); 13700 CPython goldens"),
    "decimal": ("DecimalX", "full", "translation of Lib/_pydecimal.py: every Decimal and Context method, signals/flags/traps, exp/ln/log10/power, formatting; 9054 CPython goldens; typed operands per NOTICE"),
    "pprint": ("PPrint", "full", "pprint, pp, pformat, saferepr, isreadable and isrecursive over the full value model (tuple/set/frozenset/bytes/bytearray/underscore_numbers), collections, SimpleNamespace, mappingproxy, dataclasses, and TJsonValue; values have no cycles; see NOTICE"),
    "cmath": ("CMath", "full", "all functions + constants incl. inf/nan special tables and errno rules; portable fdlibm libm; see NOTICE"),
    "colorsys": ("ColorSys", "full", "all six conversions + constants; out-param tuple returns"),
    "calendar": ("Calendar/CalendarLocale", "full", "whole module incl. HTMLCalendar, year layouts, module state and errors (Calendar); Locale*Calendar, different_locale and main() (CalendarLocale)"),
    "difflib": ("DiffLib", "full", "SequenceMatcher, get_close_matches, Differ/ndiff/restore, unified/context_diff, diff_bytes, HtmlDiff; see NOTICE"),
    "fractions": ("Fractions", "full", "all constructors, operators, rounding, formatting, powers and hash over BigNum; 4000 CPython goldens; see NOTICE"),
    "functools": ("FunctUtils", "full", "reduce, partial, partialmethod, lru_cache/cache (typed, cache_info, cache_parameters), cached_property, cmp_to_key, total_ordering, singledispatch with abstract classes, singledispatchmethod, update_wrapper over TJsonValue; see NOTICE"),
    "heapq": ("Heap", "full", "Double core + generic veneer (any type, comparator for key=) incl. merge/nlargest/nsmallest; see NOTICE"),
    "hashlib": ("HashLib", "full", "every digest that Python has with OpenSSL 3.5 (MD5/SHA family/SHA3/SHAKE/BLAKE2/RIPEMD-160/SM3) under all its names, pbkdf2, scrypt with maxmem, file_digest; see NOTICE"),
    "secrets": ("Secrets", "full", "SystemRandom distributions and tokens over OS entropy, numbers of any size; compare_digest via HashLib"),
    "pathlib": ("PathLib", "full", "pathlib.py translated: pure posix/windows paths, match, glob/rglob selectors, walk, stat/lstat and is_* tests, read/write, resolve, owner/group, chmod/lchmod, symlink_to/hardlink_to (Windows too), expanduser with ~user; 1500 CPython goldens"),
    "shutil": ("Shutil", "full", "shutil translated: copy*/copytree/rmtree(onexc)/move, make_archive/unpack_archive (tar, gz, bz2, xz, zip) + registries, chown, which, get_terminal_size; extended attributes on Linux, links on Windows; 1300 CPython goldens"),
    "tempfile": ("Tempfile", "full", "tempfile translated: mkstemp/mkdtemp/mktemp, gettempdir/prefix, NamedTemporaryFile/TemporaryFile/SpooledTemporaryFile over the buffered files of PyIO, TemporaryDirectory(onexc cleanup); 1800 CPython goldens"),
    "subprocess": ("Subprocess", "full", "Lib/subprocess.py translated with fork_exec (POSIX) and CreateProcess (Windows), users and groups by id or name; always fork, never vfork or posix_spawn, which is a matter of speed; 243 CPython steps; see NOTICE"),
    "sqlite3": ("Sqlite3", "full", "_sqlite3 and Lib/sqlite3 translated over dynamic libsqlite3: Connection, Cursor, Row, Blob, callbacks, adapters/converters, backup, serialize, iterdump, factories, audit events; 794 CPython steps; values are TSqlValue per NOTICE"),
    "configparser": ("ConfigParserX", "full", "configparser.py translated whole: ConfigParser and RawConfigParser, read_dict, converters, section proxies, all interpolations, numbers of any size; 450 CPython scripts"),
    "gzip": ("GzipX", "full", "gzip.py translated over PyIO: GzipFile, open, compress, decompress, the command line; byte-identical; 3300 CPython goldens"),
    "zipfile": ("ZipFileX/ZipPath/PyZipFileX", "full", "ZipFile/ZipInfo/ZipExtFile translated: stored/deflated/bzip2/lzma, zip64 read+write, ZipCrypto reads, extract; CPython goldens; warnings, output that cannot seek; the command line; zipfile.Path (ZipPath); PyZipFile (PyZipFileX)"),
    "tarfile": ("TarFileX", "full", "TarFile/TarInfo/_Stream translated: USTAR/GNU/PAX, sparse, gz/bz2/xz/stream modes, filters, extract, add, the command line, links on Windows; CPython goldens; Int64 numbers"),
    "xml": ("ElemTree/Sax/Minidom/PullDom/XmlBuilder", "full", "xml.etree.ElementTree and ElementPath translated over the Expat unit (xml.parsers.expat): Element, ElementTree, serializers, iterparse, XMLPullParser, TreeBuilder, XMLParser, C14N 2.0; 382 CPython steps; xml.sax translated over Expat (Sax unit: readers, handlers, saxutils, XMLGenerator, XMLFilterBase; 319 CPython steps); xml.dom.minidom translated over Expat (Minidom unit: the node tree, toxml, parse/parseString via expatbuilder; 486 CPython steps); xml.dom.pulldom translated over Sax and Minidom (PullDom unit: DOMEventStream, expandNode, SAX2DOM; 52 CPython steps); xml.dom.xmlbuilder with its filters, parseFragment and domreg (XmlBuilder unit, 343 CPython steps)"),
    "pyexpat": ("Expat", "full", "Modules/pyexpat.c translated over dynamic libexpat: xmlparser with all 22 handlers, character buffering, ordered/specified attributes, namespaces, Parse/ParseFile, memory limits, ExpatError, external entity parsers, errors/model; 231 CPython steps"),
    "concurrent": ("Futures", "full", "translation of futures/_base.py, thread.py and process.py (unit FuturesProcess): Future, wait, as_completed, map, ThreadPoolExecutor, and ProcessPoolExecutor over Multiprocessing with fork and spawn; method callables; see NOTICE"),
    "hmac": ("HashLib", "full", "new with a name or a function, digest, compare_digest, copy, name"),
    "io": ("PyIO", "full", "translation of Modules/_io: FileIO, BytesIO, StringIO, Buffered*, TextIOWrapper, open(), and the console of Windows (_WindowsConsoleIO); 24185 CPython results"),
    "itertools": ("IterUtils", "full", "every function as a lazy iterator over any element type (TIterTools<T>), 3000 CPython traces; plus eager routines over Double arrays, 3000 CPython goldens; see NOTICE"),
    "json": ("Json/JsonTool", "full", "JSONDecoder with all hooks, JSONEncoder, load/loads/dump/dumps, bytes input, integers of any size, json.tool; 2431 CPython goldens"),
    "logging": ("Logging", "full", "translation of logging/__init__.py; logging.handlers in LoggingHandlers and LoggingNet; logging.config (dictConfig, fileConfig) in LoggingConfig and LoggingNetConfig, and listen in LoggingListen"),
    "re": ("Re", "full", "parser+compiler+backtracking VM; str and bytes patterns, with LOCALE; Scanner; function replacements; \\N with every name through UnicodeDataX; re.DEBUG output (ReDebug)"),
    "quopri": ("Quopri", "full", "b2a_qp/a2b_qp transliteration over TByteArray, streams and the command line; istext=False is in Binascii"),
    "py_compile": ("PyCompile", "full", "Lib/py_compile.py translated: compile, the modes of invalidation, PyCompileError, the command line; the compiler is PyCompiler, and the .pyc files have the bytes of CPython's"),
    "opcode": ("Opcode", "full", "every table of Lib/opcode.py, and stack_effect; 1491 CPython goldens"),
    "marshal": ("Marshal", "full", "Python/marshal.c translated for every type it knows and every version of the format; the .pyc bytes of the standard library; 2281 CPython goldens"),
    "symtable": ("SymTable", "full", "Lib/symtable.py translated over the symbol tables of the compiler (SymTables)"),
    "dis": ("Dis", "full", "Lib/dis.py translated for code objects, sources and raw bytecode; 998 CPython goldens"),
    "compileall": ("CompileAll", "full", "Lib/compileall.py translated with its command line; 596 CPython goldens"),
    "string": ("StringX/StringTemplate", "full", "constants, capwords, Template with patterns of its own (StringTemplate) and Formatter (PEP 3101 over TJsonValue); the methods of str are in the unit PyStr; see NOTICE"),
    "html": ("Html", "full", "escape/unescape with the full html5 table; html.entities whole (HtmlEntities)"),
    "html.parser": ("HtmlParser", "full", "HTMLParser transliterated from 3.12.13 (RAWTEXT/RCDATA, scripting, CDATA toggle, getpos); naive tree builder; see NOTICE"),
    "ipaddress": ("IpAddress", "full", "addresses, networks, interfaces with all their properties; lazy iter/hosts/subnets, indexing, arithmetic, format, collapse/summarize, get_mixed_type_key; 8600 CPython goldens; see NOTICE"),
    "urllib": ("UrlParser/UrlRequest/RobotParser", "full", "urllib.parse with every encoding, quote_via and bytes queries, 3400 CPython goldens; urllib.request, error and response with every handler, URLopener and FancyURLopener, against 646 CPython steps; urllib.robotparser (RobotParser), 400 CPython files"),
    "math": ("MathX", "full", "every function, with whole numbers of any size; exact argument reduction, Python's own gamma, fdlibm for the rest; 11400 CPython goldens"),
    "random": ("RandomX", "full", "MT19937 bit-identical streams; int/str/bytes/float/None seeds; SystemRandom; any-size getrandbits; every distribution; generic sequences; see NOTICE"),
    "posixpath": ("OsPath", "full", "every function of both flavours, with the letters of Unicode; host queries with realpath, ismount, islink; texts, no bytes paths"),
    "ntpath": ("OsPath", "full", "every function of both flavours, with the letters of Unicode; host queries with realpath, ismount, islink; texts, no bytes paths"),
    "socket": ("SocketX", "full", "translation of socket.py and socketmodule.c for Linux and Windows: every address family, timeouts, makefile, sendfile, ancillary data, name services; records of 19 kinds of sockets against CPython"),
    "statistics": ("Statistics/StatisticsExact", "full", "every function, exact as in Python: over arrays of Double (Statistics), and over int, Fraction, Decimal and mixtures (StatisticsExact); NormalDist; 7600 CPython goldens; see NOTICE"),
    "struct": ("Struct", "full", "_struct.c translated: Struct, pack, unpack, pack_into, unpack_from, iter_unpack, calcsize, mixed records; native sizes of 64-bit Linux; 6113 CPython goldens"),
    "telnetlib": ("Telnetlib", "full", "the client over a real socket: every read method, option negotiation, expect, interact"),
    "textwrap": ("TextWrap", "full", "TextWrapper wrap/fill + wrap/fill/shorten/dedent/indent on code points with Unicode 15 classes; see NOTICE"),
    "token": ("Tokenize", "full", "token.py: the token numbers, tok_name, EXACT_TOKEN_TYPES, ISTERMINAL, ISNONTERMINAL, ISEOF; checked against CPython 3.12"),
    "unittest": ("UnitTest/Mock/MockSpec", "full", "TestCase with all assertions, suites, results, the text runner and its command line, IsolatedAsyncioTestCase (UnitTest, UnitTestAsync); unittest.mock with MagicMock, AsyncMock, PropertyMock, signatures (Mock), create_autospec for Python source and Pascal interfaces (MockSpec), patch.dict of os.environ (MockPatch); 5450 CPython results; no discovery by file, for a program cannot load source"),
    "queue": ("QueueX", "full", "Queue, LifoQueue, PriorityQueue and SimpleQueue as generic classes, with timeouts, task_done and join"),
    "zlib": ("ZlibX", "full", "compress, decompress, compressobj, decompressobj, _ZlibDecompressor, adler32, crc32, over ZlibCore, which is zlib 1.3 in Pascal, no C library; 4077 CPython goldens"),
    "bz2": ("Bz2X", "full", "compress, decompress, BZ2Compressor, BZ2Decompressor, BZ2File and open(), over libbz2; CPython goldens"),
    "tokenize": ("Tokenize", "full", "generate_tokens translated from Parser/tokenizer.c in its extra-token mode, with tokenize.py's untokenize (both modes), detect_encoding, tokenize over bytes, open, the command line, and token.py; 2164 CPython steps; see NOTICE"),
    "tomllib": ("TomlLib", "full", "load and loads with parse_float, integers of any size, dates and times as text or DateTimeX records; 1958 CPython goldens; toml-test 208/208 valid and 509/509 invalid"),
    "zoneinfo": ("ZoneInfo", "full", "TZif parse + PEP 495 lookup + POSIX footer rules + ZoneInfo(key) cache, TZPATH and the package tzdata; 4800 CPython goldens; as a tzinfo in the unit ZoneInfoTz, pickled by DateTimePickle"),
    "mimetypes": ("Mimetypes", "full", "CPython 3.12 tables, guess/add/read, the Windows registry and the command line; 1400 CPython goldens; see NOTICE"),
    "getopt": ("GetOptX", "full", "getopt, gnu_getopt, GetoptError; 1500 CPython goldens"),
    "pwd": ("PwdX", "full", "getpwuid, getpwnam, getpwall, struct_passwd; Unix, as in Python"),
    "unicodedata": ("UnicodeDataX", "full", "whole module with character names, normalization and ucd_3_2_0; tables from CPython 3.12.13"),
    "grp": ("GrpX", "full", "getgrgid, getgrnam, getgrall, struct_group; Unix, as in Python"),
    "netrc": ("Netrc", "full", "lexer + machine/default/macdef + security check, and the retry in the encoding of the locale"),
    "filecmp": ("FileCmp", "full", "cmp with its cache, cmpfiles, dircmp with lists made at first use, reports, demo; 600 CPython tree-pair goldens"),
    "plistlib": ("PlistLib", "full", "XML through Expat and binary, both directions; fmt; integers of any size; tree values; 1452 CPython files"),
    "wave": ("WaveX", "full", "Wave_read/Wave_write with nested _Chunk reads, extensible PCM, CPython exception kinds; little-endian hosts only; see NOTICE"),
    "lzma": ("Lzma", "full", "all of lzma.py and _lzmamodule.c over dynamic liblzma: XZ, ALONE, RAW, AUTO, filters, LZMAFile, open(); CPython goldens"),
    "sched": ("Sched", "full", "scheduler with injectable clock/delay (procedures or methods), RLock-equivalent lock; Pointer-arg actions; see NOTICE"),
    "mmap": ("Mmap", "full", "mmapmodule.c translated with POSIX and Windows backends: find/rfind, flush, madvise, move, read*, resize, seek, size, write*, slicing, buffer exports; 1300 CPython goldens"),
    "pickle": ("Pickle", "full", "protocols 0-5, both directions, byte-identical to the C pickler; plain values in the unit Pickle, and in PickleObjects shared and circular structures, objects of classes, persistent ids, buffers, Pickler and Unpickler; 21576 checks against CPython; see NOTICE"),
    "getpass": ("Getpass", "full", "getpass.py translated over PyIO: the terminal, stdin and streams, GetPassWarning, getuser; win_getpass; 1500 CPython goldens and 18 runs in a terminal"),
    "mailbox": ("Mailbox", "full", "mailbox.py translated: Maildir, mbox, MMDF, MH, Babyl and all six message classes with their conversions, plus the compat32 parse/flatten mailbox relies on; messages with parts and as_string through Email; 900 CPython goldens; byte-string messages per NOTICE"),
    "copy": ("Copy", "subset", "copy/deepcopy of model objects (reduce, _reconstruct, slots, cycles, memo, hooks written in Pascal) and over TJsonValue; no hooks written in Python; see NOTICE"),
    "nturl2path": ("NtUrl2Path", "full", "url2pathname/pathname2url transliteration over UrlParser; see NOTICE"),
    "contextlib": ("ContextLib/ContextGen/ContextAsync", "full", "ExitStack/closing/suppress (exception groups too)/nullcontext/chdir/redirect_stdout/redirect_stderr/ContextDecorator; contextmanager (ContextGen); asynccontextmanager, AsyncExitStack, aclosing (ContextAsync); 2400 CPython goldens"),
    "fileinput": ("FileInput", "full", "fileinput.py translated over PyIO: encodings, in-place filtering, both hooks, module state, the command line; 1300 CPython goldens"),
    "reprlib": ("ReprLib", "full", "Repr over the full value model (tuple/set/frozenset/bytes/datetime/array/deque/collections) and TJsonValue; recursive_repr over Pascal objects; see NOTICE"),
    "operator": ("PyOperator", "subset", "all operators incl. bitwise/in-place over TJsonValue, with ints of any size, complex numbers and tuples; methodcaller via a method registry (list/tuple/dict/str/number built-ins); call; str % args; dict keys are strings; see NOTICE"),
    "warnings": ("Warnings", "full", "filters, _warnings.c registries, -W options, catch_warnings, formatting; explicit call sites, no stacklevel; 2000 CPython goldens"),
    "abc": ("Abc", "subset", "_py_abc.py translated over the PyObjects model: register (also as a statement or class decorator in modelled source), __instancecheck__/__subclasscheck__ with caches, get_cache_token, update_abstractmethods, abstract decorators, object() refusing abstract classes, isinstance/issubclass; 200 CPython steps; Python __subclasshook__ bodies not run, per NOTICE"),
    "enum": ("Enum", "full", "Enum/IntEnum/StrEnum/Flag/IntFlag and enums mixed with int, str or float; aliases, auto, the four boundaries, all operators, _missing_, verify, unique, global_enum, format; members are defined by calls, as Pascal has no class bodies to read; 3000 CPython goldens; see NOTICE"),
    "copyreg": ("CopyReg", "subset", "reduction dispatch table, extension registry, _reduce_ex/_reconstructor/__newobj__/__newobj_ex__/_slotnames on the object model; see NOTICE"),
    "numbers": ("Numbers", "subset", "Lib/numbers.py itself run by the PyObjects model: the tower, docstrings, abstract methods, registrations; isinstance of values; 222 CPython steps; method bodies not run, no complex or Fraction values, per NOTICE"),
    "genericpath": ("GenericPath", "full", "all functions over the unit Os; strings only"),
    "pickletools": ("PickleTools", "full", "genops (lazy)/dis (indentlevel, memo, annotate)/optimize with generated opcode and stack tables; see NOTICE"),
    "sys": ("Sys", "subset", "argv, exit and SystemExit, the standard streams, exc_info, excepthook, unraisablehook, audit hooks, recursion limit, intern, version_info/implementation/float_info/flags and their kin; a program ends as in Python; nothing about the interpreter (settrace, frames, monitoring); see NOTICE"),
    "types": ("TypesX", "subset", "Lib/types.py over the PyObjects model: every name of the module, new_class/prepare_class/resolve_bases/get_original_bases, coroutine, DynamicClassAttribute, SimpleNamespace, MappingProxyType and the other constructors; metaclass hooks and exec_body in Pascal; no code, frame or generator objects; see NOTICE"),
    "time": ("TimeX", "full", "timemodule.c translated: every clock with get_clock_info, sleep, struct_time, gmtime/localtime/mktime/strftime over the C library, _strptime.py; 5941 CPython goldens; see NOTICE for the changed names"),
    "timeit": ("TimeIt", "full", "Timer, timeit, repeat, autorange, print_exc, the command line, the collector off while timing; statements are procedures, not strings; see NOTICE"),
    "platform": ("Platform/Wmi", "full", "platform.py translated: uname/processor, libc_ver, win32_ver/edition with _wmi (Wmi), mac_ver, architecture, _sys_version/python_*, platform(), os-release; host sources behind hooks; 1500 CPython goldens"),
    "selectors": ("Selectors", "full", "selectors.py translated: SelectSelector, PollSelector, EpollSelector, DefaultSelector, _SelectorMapping; fd-based file objects; 900 CPython goldens; no kqueue/devpoll"),
    "select": ("Select", "full", "select(), poll and epoll objects translated from selectmodule.c over libc (Winsock select on Windows); no kqueue/devpoll; fd ints only"),
    "socketserver": ("SocketServer", "full", "full module: TCP, UDP and Unix servers, threading and forking variants, all hooks and handler classes; see NOTICE"),
    "linecache": ("LineCache", "full", "full module over a search path and source loaders, with detect_encoding of tokenize; see NOTICE"),
    "traceback": ("Traceback", "full", "full module with stacks of the running program, exception groups, carets and suggestions; see NOTICE"),
    "contextvars": ("ContextVars", "full", "ContextVar/Token/Context incl. the Mapping API; a context for each thread and each task of Asyncio; 1500 CPython goldens; see NOTICE"),
    "gc": ("Gc", "subset", "collector for reference cycles of interfaced objects (TGcObject), from gcmodule.c: generations, finalizers, resurrection, weak references, callbacks, debug flags; see NOTICE for what it cannot see"),
    "locale": ("Locale", "full", "full module over the C library, with number and currency formats, collation, langinfo and the alias tables; see NOTICE"),
    "readline": ("Readline", "full", "Modules/readline.c translated over the readline or libedit of the system, loaded when needed; input() is PyInput; tested in terminals against CPython; not on Windows, as in Python"),
    "cmd": ("Cmd", "full", "the whole module: do_*, help_* and complete_* as published methods or registered, parseline, help, columnize, line editing and completion through Readline; 2300 CPython goldens"),
    "typing": ("Typing", "subset", "every name of typing.__all__ on the object model: forms, TypeVar, ParamSpec/Concatenate, TypeVarTuple/Unpack, Generic, type parameters of functions and classes, runtime-checkable Protocol, the Supports protocols, IO, TypedDict, NamedTuple, overload, NewType, TypeAliasType and the type statement, dataclass_transform, get_origin/get_args/get_type_hints, isinstance with the forms, plus a TExpr data model; 3763 CPython steps; the forms are no instances of classes of typing; see NOTICE"),
    "sysconfig": ("Sysconfig", "full", "sysconfig.py translated: install schemes, get_paths/get_path, config vars with _init_posix/_init_non_posix, get_platform (macOS with OsxSupport, AIX with AixSupport), _parse_makefile, parse_config_h, expand_makefile_vars; interpreter state behind host variables and hooks; 879 CPython sessions"),
    "stringprep": ("Stringprep", "full", "RFC3454 tables generated from unicodedata 3.2.0; codepoint API; see NOTICE"),
    "zipapp": ("ZipApp", "full", "create_archive/get_interpreter over ZipFileX; PurePath member order; 600 CPython goldens; the command line"),
    "zipimport": ("ZipImport", "subset", "Lib/zipimport.py translated: zipimporter as path hook, finder and loader, the directory cache, .pyc checks against the source; running code as in importlib"),
}

# Maturity: how far a caller can rely on a repo port today. Independent of
# Status (which says how much of the module's API exists). Criteria:
#   solid        commonly used API present; broad tests against recorded
#                CPython 3.12 output incl. error paths; runs in all CI jobs
#                (Linux x64 + arm64, checked build, Windows).
#   usable       what exists matches CPython and is tested, but there are
#                API gaps or adaptations a caller will meet (value-model
#                stand-ins, explicit registration, missing common functions),
#                thinner tests, or no Windows backend yet.
#   experimental a model, core or binding without the piece most callers
#                need (transport, backend, execution), or very thin tests;
#                API may still change.
# Keys are CPython module names (same keys as REPO_MODULES).
MATURITIES = ["solid", "usable", "experimental"]
MATURITY = {}
for _label, _mods in {
    "solid": """zlib getopt readline pwd py_compile opcode marshal symtable dis compileall grp unicodedata argparse array base64 binascii bisect calendar cmath cmd codecs collections colorsys configparser contextlib contextvars csv datetime dbm difflib encodings enum filecmp fileinput fnmatch fractions
        genericpath getpass glob graphlib gzip hashlib heapq functools hmac html html.parser ipaddress itertools json lzma math mimetypes netrc ntpath
        nturl2path operator pickle pickletools plistlib posixpath pprint quopri random re reprlib sched secrets shelve shlex stat statistics string
        decimal mailbox mmap pathlib platform select selectors shutil signal sys sysconfig stringprep struct tempfile textwrap time timeit tarfile tomllib urllib warnings wave zipapp zipfile zoneinfo
        logging io socket ssl threading poplib smtplib ftplib imaplib nntplib concurrent telnetlib socketserver locale linecache traceback os curses asyncio multiprocessing http subprocess xmlrpc weakref gc wsgiref sqlite3 ast code email inspect xml pyexpat tokenize token abc numbers dataclasses copyreg copy types typing""",
    "usable": """bz2 queue unittest tkinter importlib importlib.metadata importlib.resources zipimport""",
    "experimental": "",
}.items():
    for _m in _mods.split():
        MATURITY[_m] = _label

# Why each experimental module is experimental (shown in the doc).
EXPERIMENTAL_WHY = {}

# Repo units that are not ports of a stdlib module.
SUPPORT_UNITS = [
    ("PyTypes", "internal", "shared value model (TJsonValue), errors, Windows stat/error helpers"),
    ("PyCompiler", "usable", "Python's compiler: from a source to the bytecode of CPython 3.12, the same as CPython's for its whole standard library"),
    ("PyAudit", "internal", "audit events (PEP 578): sys.audit and sys.addaudithook for the units that raise them"),
    ("CompressIO", "usable", "_compression: what the files of gzip, bz2 and lzma share: DecompressReader and the file object; 1593 CPython goldens"),
    ("PyErrors", "internal", "Python's built-in exception classes, OSError errno mapping"),
    ("NetX + NetXSockets", "usable", "portable address and connection model with an in-memory and a TCP transport"),
    ("TelnetX", "usable", "telnet protocol events and a VT100 screen, without a connection"),
    ("StreamX", "usable", "small in-memory byte buffer behind NetX and TelnetX"),
    ("TestKit", "internal", "test assertions used by every runner"),
    ("EmailAddr", "email (part)", "parseaddr, getaddresses and formataddr, with the strict parsing"),
    ("ServerKit", "internal", "scripted server for network client tests"),
    ("BigNum", "usable", "arbitrary-precision integers behind int/Fraction/Pickle"),
    ("FormatX", "usable", "string builder + %-formatting subset"),
    ("HashMap", "usable", "insertion-ordered hash map behind CollectionsX"),
    ("NDArray", "usable", "NumPy-shaped float64 N-d arrays (own design, not NumPy)"),
    ("Tables", "usable", "pandas-shaped tables: missing values, merge, group-by, reshape, statistics, time series, CSV, text and dates (own design without a row index, checked against pandas)"),
    ("StatsModels", "usable", "regression, rolling regression, statistical tests, seasonal decomposition (STL, MSTL), LOWESS, autocorrelation, tests for unit root and stationarity and Box-Cox, checked against statsmodels and SciPy"),
    ("Forecast", "usable", "forecasts: exponential smoothing with AutoETS, ARIMA with AutoARIMA, Theta, TBATS, MSTL, waves, Croston and its relatives for intermittent demand, naive ones, for a series or each series of a table, checked against statsforecast and statsmodels"),
    ("ForecastTools", "usable", "around a forecast: error measures, backtests and folds, forecastability, outliers and gaps, transformations, features for tables, combining, multi-step strategies, conformal limits, hierarchies, features of whole series and partitions; checked against pandas, scipy, statsmodels, scikit-learn and hierarchicalforecast"),
    ("NeuralNets", "usable", "neural networks on the processor: tensors with gradients, linear, convolution and normalization layers, RNN, LSTM, GRU, attention, transformers, losses, optimisers, and training over windows of many series; checked against PyTorch"),
    ("NeuralForecast", "usable", "forecasting networks: N-BEATS, N-BEATSx, N-HiTS, D-Linear, N-Linear, TiDE, TSMixer, Autoformer, PatchTST, iTransformer, Temporal Fusion Transformer; checked against neuralforecast"),
    ("MachineLearning", "usable", "learning from features: linear models, decision trees, random and isolation forests, gradient boosting (LightGBM), NGBoost, scaling and encoding, cross-validation, search for settings, feature importance and SHAP, k-means and t-SNE, checked against scikit-learn, LightGBM, NGBoost, Optuna and shap"),
    ("Indicators", "usable", "technical indicators of prices: moving averages, RSI, MACD, Bollinger bands, stochastic oscillator, ATR, ADX, SuperTrend, volatility and crossings, for a series or each series of a table, checked against TA-Lib, VectorBT and pandas"),
    ("Backtest", "usable", "backtests of one asset from signals, choice of parameters, walk-forward tests, and the performance and risk of returns (Sharpe, Sortino, drawdowns, value at risk), checked against VectorBT, Empyrical and Pyfolio"),
    ("Algorithms", "usable", "sorting, searching, primes, digits, equations and other algorithms of a first programming course"),
    ("Resilience", "usable", "circuit breaker, rate limits, retry, object pool, lazy value and state machine"),
    ("EventSourcing", "usable", "aggregates that are stored as their events, in memory or in SQLite"),
    ("Observables", "usable", "streams of values over time with the operators of ReactiveX"),
    ("FakerX (extras)", "usable", "made-up test data, the same as that of Faker for the same seed"),
    ("RedisX (extras)", "usable", "client for Redis servers"),
    ("Cryptography", "usable", "encryption, signatures, keys and key derivation over OpenSSL in the shape of Python's cryptography package, with Fernet, checked against cryptography and pycryptodome"),
    ("Ssh", "usable", "SSH client and server in the shape of paramiko, with keys, known_hosts, SFTP and an audit of a server's algorithms, tried against OpenSSH and paramiko"),
    ("Asn1", "usable", "ASN.1 values in BER and DER: encoder and reader"),
    ("Dns", "usable", "DNS resolver, messages, records and zone transfers in the shape of dnspython"),
    ("Packets", "usable", "network packets in the shape of scapy: built, taken apart, filtered, from capture files (pcap, pcapng) and from the network, with ping, traceroute and ARP scans"),
    ("Portfolio", "usable", "portfolios of many assets: a simulated account with orders, commissions and slippage, the calendar of the New York exchange, momentum and mean reversion factors, evaluation of factors, principal components and hedging, exposure, turnover, sectors and round trips, checked against Zipline, Alphalens, Pyfolio and scikit-learn"),
    ("LLMClient", "usable", "chat with large language models: streaming and tool calls over the Claude, OpenAI Responses and Chat Completions APIs, for hosted services and local servers such as Ollama; tested against a scripted server"),
    ("Options", "usable", "options after Black, Scholes and Merton: prices, Greeks, implied volatility, contract symbols, straddles, strangles and iron condors with their payoff and quotes; written for the trading book, checked against vollib and QuantLib"),
    ("PaperTrading", "usable", "a simulated account on quotes as they come, with events, performance on the way and risk alerts; the trade of a refiner against the crack spread; quotes, orders and trades kept in SQLite; written for the trading book"),
    ("Charts", "usable", "charts as SVG and HTML: lines, bars, histograms, box plots, points with regression, bands, heatmaps, scatter matrices, joint and bootstrap plots, surfaces, moving lines; written for the trading book after Matplotlib, seaborn and pandas"),
    ("TablesSql", "usable", "pandas to_sql and read_sql for Tables, over Sqlite3 and over the sqldb connections of Free Pascal such as PostgreSQL"),
    ("SoupX (extras)", "usable", "reads, searches and changes HTML in the shape of Beautiful Soup, with CSS selectors"),
    ("JsonSchemaX (extras)", "usable", "checks JSON against a JSON Schema, with the messages of jsonschema"),
    ("SymbolicX (extras)", "usable", "symbolic algebra after sympy 1.14.0: simplify, factor, solve, differentiate and integrate formulas"),
    ("DataModels (extras)", "usable", "typed models that check and convert data, in the shape of pydantic"),
    ("InvokeX (extras)", "usable", "command line programs made of tasks, in the shape of invoke"),
    ("ICalendar (extras)", "usable", "port of icalendar 7.3.3: calendar files (.ics) read and written, with events, to-dos, alarms, time zones and dates that repeat"),
    ("ExcelX", "usable", "Excel workbooks (.xlsx): cells, formats, formulas and tables in and out"),
    ("StatFiles", "usable", "files of Stata, SPSS and SAS into tables, with their labels"),
    ("RFiles", "usable", "files of R (.rds, .RData): tables in and out"),
    ("MsgPack", "usable", "the binary form of JSON"),
    ("SnappyX", "usable", "Snappy compression"),
    ("Lz4X", "usable", "LZ4 blocks and files, xxHash32"),
    ("Arrow", "usable", "Feather and Arrow files: tables in and out"),
    ("Parquet", "usable", "Parquet files: tables in and out"),
    ("DeltaLake", "usable", "tables with versions in a folder"),
    ("DateUtilX", "usable", "port of python-dateutil 4.0.0: texts to dates, relative dates, Easter, rules for dates that repeat, time zones"),
    ("PsUtil", "usable", "port of psutil 7.2.2: processes, processors, memory, disks, network, sensors and users on Linux and Windows"),
    ("PdfWriter", "usable", "port of reportlab 5.2.0: makes PDF files, with drawings, fonts, pictures, paragraphs, tables, lists and a table of contents"),
    ("WordX", "usable", "port of python-docx 1.2.0: reads, makes and changes Word documents (.docx) with styles, tables, pictures, sections, headers and comments"),
    ("WebSockets", "usable", "port of websockets 17.4: WebSocket clients and servers with threads, TLS, compression, proxies and reconnecting"),
    ("Modbus", "usable", "port of pymodbus 3.17.0: Modbus clients and servers over TCP, TLS, UDP and serial lines, with simulated devices"),
    ("Mqtt", "usable", "port of paho-mqtt 2.2.0: a client for MQTT 3.1, 3.1.1 and 5 over TCP, TLS, WebSockets and Unix sockets"),
    ("Zstandard", "usable", "port of python-zstandard 0.26.0: Zstandard compressing by libzstd, and decompressing without a library"),
    ("Brotli", "usable", "port of brotli 1.2.1: Brotli compressing by libbrotlienc, and decompressing without a library"),
    ("SerialPort", "usable", "serial ports in the shape of pySerial 3.5, with the list of ports, socket:// and loop://"),
    ("Firmata", "usable", "the pins of an Arduino with StandardFirmata, after pyFirmata"),
    ("MicroPython", "usable", "Python code run on ESP32, Pico, micro:bit and STM32, and files copied there, after mpremote"),
    ("PyEngine", "usable", "Python code inside a Pascal program: values, functions, classes and exceptions both ways, with MicroPython 1.29 linked in (MicroPyEngine); Re, Sqlite3 and DecimalX as its modules re, sqlite3 and decimal"),
    ("PiRemote", "usable", "the pins of a Raspberry Pi with rgpiod, over the network, after rgpio"),
    ("LinuxGpio", "usable", "pins, I2C, SPI and PWM of the Linux computer itself, by the kernel alone"),
    ("Boards", "usable", "one way to use the pins of all these boards, and finding what is plugged in"),
    ("Snmp", "usable", "SNMP v1 and v2c client and agent in the shape of pysnmp"),
    ("NetFlow", "usable", "NetFlow v1, v5 and v9, IPFIX and sFlow v5: decoders, collectors, totals"),
    ("Nmap", "usable", "runs nmap and reads its XML in the shape of python-nmap; TCP port check without it"),
    ("Graphviz", "usable", "graphs in the DOT language and the dot program run on them, port of graphviz 0.21"),
    ("PExpect", "usable", "port of pexpect 4.9.0: expect over a pty or any other talk"),
    ("NetDevices", "usable", "routers and switches over SSH and Telnet in the shape of netmiko, inventory and parallel tasks in that of nornir"),
    ("Netconf", "usable", "NETCONF 1.0 and 1.1 over SSH in the shape of ncclient"),
    ("Templates", "usable", "the template language, filters and tests of jinja2 3.1.6"),
    ("Jwt", "usable", "JSON Web Tokens and key sets in the shape of PyJWT"),
    ("WebAuth", "usable", "Basic, Bearer, Digest, OAuth 1 and 2, and AWS Signature Version 4"),
    ("ApiClient", "usable", "a client for web APIs with JSON, a proxy and all logins of WebAuth"),
    ("DeviceApi", "usable", "commands for devices over Arista eAPI and Cisco NX-API"),
    ("Nvd", "usable", "known vulnerabilities from the CVE API 2.0 of the NVD"),
    ("Cvss", "usable", "scores of CVSS 2.0, 3.0 and 3.1"),
    ("GeoIp", "usable", "where an IP address is, from a file in the MaxMind DB format"),
    ("Exif", "usable", "port of ExifRead 3.5.1: what a camera wrote into a photo, and removing it"),
    ("PdfReader", "usable", "facts, text and pictures of PDF files"),
    ("Neighbors", "usable", "nearest rows: search, regression, classes, outliers, filling gaps"),
    ("DataPrep", "usable", "steps that make a table ready for a model: columns, categories, bins, scales, gaps, pipelines"),
    ("StatsChecks", "usable", "Shapiro-Wilk test, quantile plots, influence of rows on a regression"),
    ("StatsCharts", "usable", "quantile and influence plots"),
    ("TkForms", "usable", "form fields for Tkinter that check what is typed"),
    ("TkCharts", "usable", "charts on a Tkinter canvas"),
    ("Postgres (extras)", "usable", "client for PostgreSQL servers without libpq, and tables in and out of them"),
    ("OnnxRuntime", "experimental", "binding to ONNX Runtime 1.20 C API; 17 checks"),
    ("MachineX", "experimental", "simulated MicroPython machine HAL"),
    ("HarnessX", "experimental", "telnet harness session layer"),
    ("PascalModules", "usable", "importlib for Pascal: every port importable by name, and Pascal libraries (.so/.dll) loaded as extension modules"),
]

FPC_RTL_MODULES = {
    # These were found by the shipped-unit .ppu scan; curated here so the
    # inventory does not change when regenerated on a machine without FPC.
    "gettext": ("gettext", "FPC shipped unit name match; API parity not claimed"),
    "atexit": ("SysUtils", "AddExitProc; no Python atexit register/unregister API match"),
    "ctypes": ("DynLibs", "FPC native FFI + DynLibs; no Python ctypes API match"),
    "bz2": ("BZip2", "FPC BZip2 streams; no Python bz2 API match"),
    "configparser": ("IniFiles", "INI sections/keys read/write; no Python ConfigParser interpolation/API match"),
    "gzip": ("ZStream", "TGZFileStream; no full Python gzip API match"),
    "datetime": ("SysUtils/DateUtils", "Python datetime API not source-compatible"),
    "hashlib": ("MD5/SHA1/HMAC", "MD5/SHA1 + HMAC-MD5/SHA1 pieces; no unified hashlib; SHA256 not verified in FPC hash"),
    "multiprocessing": ("Threads", "threads are not process parallelism"),
    "optparse": ("CustApp/GetOpts", "short/long option scanning; no Python optparse OptionParser match"),
    "os": ("OsPath subset + SysUtils/BaseUnix", "os.path subset ported; rest of os needs backend; no full os match"),
    "queue": ("Contnrs/SyncObjs", "Contnrs.TQueue + SyncObjs; no verified blocking/priority/lifo queue API"),
    "sqlite3": ("sqlite3", "FPC SQLite; not Python sqlite3 API"),
    "stat": ("SysUtils + BaseUnix", "file attributes + FpStat/FpLstat; backend + API shape required"),
    "string": ("StrUtils/SysUtils", "string helpers shipped; Python string templates + full API not matched"),
    "subprocess": ("Process", "process launching; no Python subprocess match"),
    "tempfile": ("SysUtils", "temp name pieces; not full tempfile"),
    "threading": ("Threads", "FPC threads; Python threading API differs"),
    "unittest": ("FPCUnit", "test framework; not Python unittest API"),
    "uuid": ("UUID/SysUtils", "FPC UUID + GUID helpers; not full Python uuid API"),
    "xml": ("XMLRead/XMLWrite/SAX", "XML shipped; Python package API differs"),
    "zipfile": ("Zipper", "archives; not Python zipfile API"),
}

NEEDS_BACKEND = {
    "asyncio", "curses", "dbm", "ftplib", "http", "imaplib", "multiprocessing",
    "nntplib", "os", "poplib", "shelve", "signal", "smtplib",
    "socket", "ssl", "stat", "threading",
    "urllib", "wsgiref", "xmlrpc",
}

OUT_OF_SCOPE = {
    # CPython-runtime/dev tooling, legacy/deprecated, GUI, platform-only.
    "aifc", "antigravity", "audioop", "bdb", "binhex", "builtins", "cProfile",
    "cgi", "cgitb", "chunk", "codeop", "crypt",
    "doctest", "ensurepip", "errno", "faulthandler", "fcntl",
    "idlelib", "imghdr", "keyword", "lib2to3", "mailcap",
    "modulefinder", "msilib", "msvcrt", "nis", "nt", "ossaudiodev",
    "pdb", "pipes", "pkgutil", "posix", "profile", "pstats", "pty",
    "pyclbr", "pydoc", "pydoc_data",
    "resource", "rlcompleter", "runpy", "site", "sndhdr", "spwd", "sre_compile",
    "sre_constants", "sre_parse", "sunau", "syslog",
    "tabnanny", "termios", "test", "this", "trace",
    "tracemalloc", "tty", "turtle", "turtledemo", "uu", "venv", "webbrowser",
    "winreg", "winsound", "xdrlib",
}

STATUSES = ["full", "subset", "missing", "RTL already", "needs backend", "out of scope"]
MEANINGS = {
    "full": "repo port documents complete in-scope API",
    "subset": "partial repo port; documented gaps remain",
    "missing": "no repo/shipped unit identified",
    "RTL already": "FPC shipped unit exists; verify API/source compatibility",
    "needs backend": "portable core possible; OS/external backend needed",
    "out of scope": "not currently targeted",
}


def _fpc_value(flag: str) -> str:
    try:
        result = subprocess.run(["fpc", flag], check=True, capture_output=True,
                                text=True, timeout=5)
        return result.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def shipped_fpc_units() -> set[str]:
    """FPC repo + current-target shipped PPU names, not API verification."""
    repo = {p.stem.lower() for p in (ROOT / "units" / "fpc").glob("*/*.pas")}
    repo = {n for n in repo if not n.startswith("test_")}

    # Safe baseline only for FPC units verified in this repo's checks; the
    # current-target scan below adds FPC RTL/FCL shipped units when present.
    shipped = {"base64", "classes", "math", "regexpr", "regex", "strutils",
               "sysutils", "threads"}
    roots = []
    if os.environ.get("FPC_UNIT_ROOTS"):
        roots += [Path(p) for p in os.environ["FPC_UNIT_ROOTS"].split(os.pathsep) if p]
    else:
        version = _fpc_value("-iV")
        cpu = _fpc_value("-iTP")
        target_os = _fpc_value("-iTO")
        target = f"{cpu}-{target_os}" if cpu and target_os else ""
        home = Path.home()
        fpc_roots = [
            home / "fpc" / "usr" / "local" / "lib" / "fpc",
            home / "fpc" / "lib" / "fpc",
            Path("/usr/lib/fpc"),
            Path("/usr/local/lib/fpc"),
        ]
        for root in fpc_roots:
            if not root.exists():
                continue
            if version and target:
                target_root = root / version / "units" / target
                if target_root.exists():
                    roots.append(target_root)
            else:
                # Cannot identify target; conservative scan of shipped root.
                roots.append(root)

    for root in roots:
        if root.exists():
            shipped.update(p.stem.lower() for p in root.rglob("*.ppu"))
    return repo | shipped


def classify(module: str, shipped: set[str]) -> tuple[str, str, str, str]:
    if module in REPO_MODULES:
        unit, status, notes = REPO_MODULES[module]
        return status, unit, notes, "units/fpc + per-unit NOTICE/header"
    if module in OUT_OF_SCOPE:
        return "out of scope", "", "not currently targeted", "curated scope"
    if module in NEEDS_BACKEND:
        unit, note = FPC_RTL_MODULES.get(module, ("", ""))
        return "needs backend", unit, note or "backend required", "curated backend"
    if module in FPC_RTL_MODULES:
        unit, note = FPC_RTL_MODULES[module]
        return "RTL already", unit, note, "curated FPC RTL/FCL"
    if module.lower() in shipped:
        return "RTL already", module, "FPC shipped unit name match; API parity not claimed", "PPu scan"
    return "missing", "", "no repo or shipped FPC unit identified", "automatic scan"


def render() -> str:
    shipped = shipped_fpc_units()
    rows = []
    counts = {status: 0 for status in STATUSES}
    for module in CPYTHON_312_MODULES:
        status, unit, notes, evidence = classify(module, shipped)
        counts[status] = counts.get(status, 0) + 1
        rows.append((module, status, unit or "—", notes or "—", evidence))

    lines = [
        "# FPC coverage inventory — CPython 3.12 stdlib",
        "",
        "Generated by `python3 src/fpc_coverage.py`. **FPC-first development;**",
        "dialect downports are separate work and are not required for FPC progress.",
        "Classifications are planning labels, not claims of API/source compatibility.",
        "`subset` + per-unit `NOTICE.md` are authoritative for implemented vs.",
        "deferred details; `RTL already` means shipped FPC functionality exists,",
        "not necessarily API/source compatibility.",
        "",
        "Snapshot: FPC 3.2.2; CPython 3.12 `sys.stdlib_module_names`;",
        "FPC shipped-unit scan when available. Private `_*`, `__future__`,",
        "non-stdlib packages excluded. Review diffs when regenerating.",
        "",
        "## Summary",
        "",
        "| Status | Count | Meaning |",
        "| --- | ---: | --- |",
    ]
    for status in STATUSES:
        lines.append(f"| {status} | {counts.get(status, 0)} | {MEANINGS[status]} |")
    mcounts = {m: sum(1 for k in REPO_MODULES if MATURITY.get(k) == m) for m in MATURITIES}
    lines += [
        "",
        "| Maturity (repo ports) | Count | Meaning |",
        "| --- | ---: | --- |",
        f"| solid | {mcounts['solid']} | commonly used API present; broad CPython-recorded tests incl. error paths; passes in CI on Linux (x64, arm64) and Windows |",
        f"| usable | {mcounts['usable']} | tested against CPython, but API gaps/adaptations a caller will meet, thinner tests, or no Windows backend yet |",
        f"| experimental | {mcounts['experimental']} | model/core/binding without the piece most callers need, or very thin tests; API may change |",
        "",
        "Status says how much of a module exists; Maturity says how far a",
        "caller can rely on what exists. Each port's NOTICE.md entry has the detail.",
        "",
        f"Total inventoried public module names: **{len(rows)}**.",
        "",
        "## Modules",
        "",
        "| Python module | Status | Maturity | FPC / Pascal unit(s) | Notes | Basis |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for module, status, unit, notes, evidence in rows:
        safe_notes = notes.replace("|", "\\|")
        maturity = MATURITY.get(module, "—") if module in REPO_MODULES else "—"
        lines.append(f"| `{module}` | {status} | {maturity} | {unit} | {safe_notes} | {evidence} |")
    if EXPERIMENTAL_WHY:
        lines += [
            "",
            "## Why experimental",
            "",
            "| Python module | Reason |",
            "| --- | --- |",
        ]
    for module in sorted(EXPERIMENTAL_WHY):
        lines.append(f"| `{module}` | {EXPERIMENTAL_WHY[module]} |")
    lines += [
        "",
        "## Support units",
        "",
        "Repo units that are not ports of a stdlib module.",
        "",
        "| Unit | Maturity | Role |",
        "| --- | --- | --- |",
    ]
    for unit, maturity, role in SUPPORT_UNITS:
        lines.append(f"| {unit} | {maturity} | {role} |")
    return "\n".join(lines) + "\n"


def main() -> int:
    missing = sorted(set(REPO_MODULES) - set(MATURITY))
    stray = sorted(set(MATURITY) - set(REPO_MODULES))
    unexplained = sorted(m for m, v in MATURITY.items() if v == "experimental" and m not in EXPERIMENTAL_WHY)
    if missing or stray or unexplained:
        print("maturity table out of step:", "missing", missing, "stray", stray, "unexplained", unexplained)
        return 1
    OUT.write_text(render())
    print("wrote", OUT.relative_to(ROOT))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
