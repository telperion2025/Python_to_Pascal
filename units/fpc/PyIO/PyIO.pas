unit PyIO;

{ PyIO - Free Pascal port of Python's io module (the class hierarchy).

  Translated from CPython 3.12 Modules/_io/ (iobase.c, bytesio.c,
  stringio.c, fileio.c, bufferedio.c, textio.c, _iomodule.c). Where the
  C code and Lib/_pyio.py differ, this follows the C code: the calls
  made on the raw stream, their sizes and order, and the messages are
  those of the C classes.

    TIOBase                 IOBase
      TBinaryIOBase         (what raw and buffered bytes streams share)
        TRawIOBase          RawIOBase
          TFileIO           FileIO
          TWindowsConsoleIO _WindowsConsoleIO (on Windows)
          TStreamRawIO      raw stream over a Free Pascal TStream
        TBufferedIOBase     BufferedIOBase
          TBytesIO          BytesIO
          TBufferedReader, TBufferedWriter, TBufferedRandom
          TBufferedRWPair   BufferedRWPair
      TTextIOBase           TextIOBase
        TTextIOWrapper      TextIOWrapper
        TStringIO           StringIO
    TIncrementalNewlineDecoder
    IoOpen, IoOpenFd, OpenText, OpenBinary, OpenCode, TextEncoding
    TIOStream               a TStream over any TBinaryIOBase

  Conventions
  - bytes are TByteArray and str is a UTF-8 string (a lone surrogate is
    its 3-byte form). Sizes, limits and results of the text classes
    count characters (code points), as in Python.
  - A None result (a non-blocking stream has nothing yet) is False from
    TryRead / TryReadAll and IONone (-1) from ReadInto and Write. Read
    is TryRead with None turned into empty bytes.
  - None arguments: an empty encoding or errors string is None;
    NewlineNone is newline=None (the '' newline is a value of its own);
    truncate() without a size is truncate(None).
  - Iteration is NextLine (False at the end) or for..in. Like next(),
    it disables TTextIOWrapper.Tell until the end is reached.
  - Ownership: a wrapper frees the stream it wraps (OwnsRaw / OwnsBuffer
    turn that off) unless Detach has given it back. If a constructor
    raises, the wrapped stream stays with the caller. Freeing an open
    stream closes it and ignores errors, as Python's finalizer does.
  - Errors are the PyErrors classes with CPython's texts; codecs raise
    the ECodecs... classes of the Codecs unit.
  - tell() of a text stream is an integer of up to 168 bits in Python.
    TellCookie / SeekCookie use a record with the same five fields and
    CookieToStr / StrToCookie convert it to and from that integer; Tell
    and Seek work while the value fits in an Int64 and raise
    OverflowError otherwise.

  Deviations
  - ResourceWarning, RuntimeWarning (line buffering in binary mode) and
    EncodingWarning are not issued; __dict__, pickling and sizeof are
    left out. Exceptions carry no __context__: when both flush() and
    close() fail, close()'s error is the one raised, as in CPython.
  - On Windows a file descriptor is the Win32 handle (0, 1 and 2 stand
    for the standard handles). Ctrl-C while the console is read ends the
    read with nothing, after a tenth of a second for the handler; the
    environment variable PYTHONLEGACYWINDOWSSTDIO is not asked.
  - The default ("locale") encoding is taken from LC_ALL, LC_CTYPE and
    LANG on Unix, without asking the C library; the C and POSIX locales
    give utf-8, as Python's UTF-8 mode does. On Windows it is the ANSI
    code page.
  - Freeing a TBufferedRWPair closes the writer before the reader (the
    order of its Close), so pending output is written even if both share
    one raw stream; CPython's destructor closes the reader first.
  - The decoder state in a cookie of a stateful CJK codec is this port's
    shift state, not CPython's packed 64-bit one. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Codecs;

const
  DEFAULT_BUFFER_SIZE = 8192;
  SEEK_SET = 0;
  SEEK_CUR = 1;
  SEEK_END = 2;
  { the None result of ReadInto and Write }
  IONone = -1;
  { newline=None }
  NewlineNone = #1'None';
  { Reconfigure: leave the newline mode alone }
  NewlineKeep = #1'Keep';

type
  TBytesList = array of TByteArray;
  TIOOption = (ioKeep, ioFalse, ioTrue);

  { The opener argument: returns a file descriptor (a Win32 handle on
    Windows) for Path. Flags are the O_ flags on Unix; on Windows the
    C runtime's values. }
  TIOOpener = function(const Path: string; Flags: Integer): PtrInt
    of object;

  TIOBase = class
  private
    FConstructed: Boolean;
    function GetName: string;
    function GetMode: string;
  protected
    FBaseClosed: Boolean;
    function GetClosed: Boolean; virtual;
    { truncate(None) when HasSize is False }
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; virtual;
    { the name attribute: its str and repr; False if there is none }
    function TryName(out AName, ARepr: string): Boolean; virtual;
    function TryMode(out AMode: string): Boolean; virtual;
    procedure Unsupported(const What: string);
    procedure NoAttribute(const What: string);
  public
    procedure AfterConstruction; override;
    procedure BeforeDestruction; override;
    { the Python class name, such as '_io.BytesIO' }
    function PyClass: string; virtual;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      virtual;
    function Tell: Int64; virtual;
    function Truncate: Int64;
    function Truncate(Size: Int64): Int64;
    procedure Flush; virtual;
    procedure Close; virtual;
    function Seekable: Boolean; virtual;
    function Readable: Boolean; virtual;
    function Writable: Boolean; virtual;
    function Fileno: PtrInt; virtual;
    function IsATTY: Boolean; virtual;
    procedure CheckClosed;
    procedure CheckSeekable;
    procedure CheckReadable;
    procedure CheckWritable;
    { repr() }
    function Repr: string; virtual;
    function HasName: Boolean;
    function HasMode: Boolean;
    property Closed: Boolean read GetClosed;
    property Name: string read GetName;
    property Mode: string read GetMode;
  end;

  TBinaryIOBase = class;

  TBytesLineEnumerator = class
  private
    FOwner: TBinaryIOBase;
    FLine: TByteArray;
  public
    constructor Create(AOwner: TBinaryIOBase);
    function MoveNext: Boolean;
    property Current: TByteArray read FLine;
  end;

  TBinaryIOBase = class(TIOBase)
  protected
    { errno left behind by a Write that returned None }
    FNoneErrno: Integer;
  public
    { read(size): False for None }
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; virtual;
    { read1(size) }
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; virtual;
    { readall() }
    function TryReadAll(out Data: TByteArray): Boolean; virtual;
    function Read(Size: Int64 = -1): TByteArray;
    function Read1(Size: Int64 = -1): TByteArray;
    function ReadAll: TByteArray;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; virtual;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt; virtual;
    function Peek(Size: Int64 = 0): TByteArray; virtual;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; virtual;
    function Write(const Data: TByteArray): SizeInt;
    { the bytes of an AnsiString }
    function WriteStr(const S: RawByteString): SizeInt;
    function ReadLine(Limit: Int64 = -1): TByteArray; virtual;
    function NextLine(out Line: TByteArray): Boolean; virtual;
    function ReadLines(Hint: Int64 = -1): TBytesList; virtual;
    procedure WriteLines(const Lines: array of TByteArray); virtual;
    { hasattr(self, 'peek') and so on }
    function HasPeek: Boolean; virtual;
    function HasRead1: Boolean; virtual;
    function HasReadAll: Boolean; virtual;
    function GetEnumerator: TBytesLineEnumerator;
    property NoneErrno: Integer read FNoneErrno write FNoneErrno;
  end;

  TRawIOBase = class(TBinaryIOBase)
  public
    function PyClass: string; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryReadAll(out Data: TByteArray): Boolean; override;
    function HasReadAll: Boolean; override;
  end;

  TFileIO = class(TRawIOBase)
  private
    FFd: PtrInt;
    FCreated, FReadable, FWritable, FAppending: Boolean;
    FSeekable: Integer;
    FCloseFd: Boolean;
    FBlkSize: Integer;
    FHasName: Boolean;
    FName, FNameRepr: string;
    procedure Init(const AName, ANameRepr: string; ByName: Boolean;
      Fd: PtrInt; const AMode: string; ACloseFd: Boolean;
      Opener: TIOOpener);
    procedure InternalClose;
    procedure ErrClosed;
    function LSeek(Offset: Int64; Whence: Integer;
      SuppressPipe: Boolean): Int64;
  protected
    function GetClosed: Boolean; override;
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
    function TryName(out AName, ARepr: string): Boolean; override;
    function TryMode(out AMode: string): Boolean; override;
  public
    constructor Create(const FileName: string; const AMode: string = 'r';
      ACloseFd: Boolean = True; Opener: TIOOpener = nil);
    constructor CreateFd(Fd: PtrInt; const AMode: string = 'r';
      ACloseFd: Boolean = True);
    function PyClass: string; override;
    procedure Close; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Fileno: PtrInt; override;
    function IsATTY: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryReadAll(out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Repr: string; override;
    { sets the name attribute, to a str or to an int }
    procedure SetName(const AName: string);
    procedure SetName(AName: PtrInt);
    property CloseFd: Boolean read FCloseFd;
    { _blksize }
    property BlkSize: Integer read FBlkSize;
  end;

  {$IFDEF WINDOWS}
  { _WindowsConsoleIO: the console as a stream of UTF-8 bytes. IoOpen makes
    one for the names CONIN$, CONOUT$ and CON and for a descriptor of the
    console. }
  TWindowsConsoleIO = class(TRawIOBase)
  private
    FFd: PtrInt;
    FReadable, FWritable, FCloseFd: Boolean;
    FBlkSize: Integer;
    FHasName: Boolean;
    FName, FNameRepr: string;
    { the bytes of one character, for reads that are too small for it }
    FBuf: array[0..3] of Byte;
    procedure Init(const AName, ANameRepr: string; ByName: Boolean;
      Fd: PtrInt; const AMode: string; ACloseFd: Boolean);
    procedure InternalClose;
    procedure ErrClosed;
    function BufLen: Integer;
    function CopyFromBuf(Buf: PByte; Count: SizeInt): SizeInt;
  protected
    function GetClosed: Boolean; override;
    function TryName(out AName, ARepr: string): Boolean; override;
    function TryMode(out AMode: string): Boolean; override;
  public
    constructor Create(const FileName: string; const AMode: string = 'r';
      ACloseFd: Boolean = True);
    { a descriptor is never closed }
    constructor CreateFd(Fd: PtrInt; const AMode: string = 'r');
    function PyClass: string; override;
    procedure Close; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Fileno: PtrInt; override;
    function IsATTY: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryReadAll(out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Repr: string; override;
    { sets the name attribute }
    procedure SetName(const AName: string);
    property CloseFd: Boolean read FCloseFd;
    { _blksize }
    property BlkSize: Integer read FBlkSize;
  end;
  {$ENDIF}

  { Pascal addition: a TStream seen as a raw stream. }
  TStreamRawIO = class(TRawIOBase)
  private
    FStream: TStream;
    FOwnsStream, FCanRead, FCanWrite, FCanSeek: Boolean;
  protected
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
  public
    constructor Create(AStream: TStream; AOwnsStream: Boolean = False;
      ACanRead: Boolean = True; ACanWrite: Boolean = True;
      ACanSeek: Boolean = True);
    destructor Destroy; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    property Stream: TStream read FStream;
  end;

  TBufferedIOBase = class(TBinaryIOBase)
  private
    function ReadIntoGeneric(Buf: PByte; Count: SizeInt;
      One: Boolean): SizeInt;
  public
    function PyClass: string; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function HasRead1: Boolean; override;
    function Detach: TBinaryIOBase; virtual;
  end;

  TBytesIO = class;

  { getbuffer(): a view of the live contents. While it exists the
    TBytesIO cannot be written, resized or closed; Free releases it. }
  TBytesIOView = class
  private
    FSource: TBytesIO;
    function GetData: PByte;
    function GetSize: SizeInt;
  public
    constructor Create(ASource: TBytesIO);
    destructor Destroy; override;
    property Data: PByte read GetData;
    property Size: SizeInt read GetSize;
  end;

  TBytesIO = class(TBufferedIOBase)
  private
    FBuf: TByteArray;
    FSize, FPos: Int64;
    FExports: Integer;
    FClosed: Boolean;
    procedure NeedOpen;
    procedure CheckExports;
    function ScanEol(Len: Int64): Int64;
    function ReadBytes(Size: Int64): TByteArray;
    procedure ResizeBuffer(Size: Int64);
  protected
    function GetClosed: Boolean; override;
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
  public
    constructor Create;
    constructor Create(const Initial: TByteArray);
    function PyClass: string; override;
    function GetValue: TByteArray;
    function GetBuffer: TBytesIOView;
    procedure Flush; override;
    procedure Close; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function IsATTY: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function NextLine(out Line: TByteArray): Boolean; override;
    function ReadLines(Hint: Int64 = -1): TBytesList; override;
    procedure WriteLines(const Lines: array of TByteArray); override;
  end;

  { What TBufferedReader, TBufferedWriter and TBufferedRandom share: the
    'buffered' struct of bufferedio.c. }
  TBufferedBase = class(TBufferedIOBase)
  private
    FRaw: TBinaryIOBase;
    FOwnsRaw: Boolean;
    FOk, FDetached: Boolean;
    FCanRead, FCanWrite: Boolean;
    FAbsPos: Int64;       { position in the raw stream, -1 if unknown }
    FBuffer: PByte;
    FPos: Int64;          { logical position in the buffer }
    FRawPos: Int64;       { position of the raw stream in the buffer }
    FReadEnd: Int64;      { after the last buffered byte, or -1 }
    FWritePos: Int64;     { after the last byte actually written }
    FWriteEnd: Int64;     { after the last byte to write, or -1 }
    FBufferSize: Int64;
    FBufferMask: Int64;
    FLock: TRTLCriticalSection;
    FHasLock: Boolean;
    FOwner: TThreadID;
    procedure Enter;
    procedure Leave;
    procedure CheckInitialized;
    function IsClosed: Boolean;
    procedure CheckNotClosed(const Msg: string);
    function ValidReadBuffer: Boolean;
    function ValidWriteBuffer: Boolean;
    procedure AdjustPosition(NewPos: Int64);
    function ReadAhead: Int64;
    function RawOffset: Int64;
    function RawTell: Int64;
    function RawSeek(Target: Int64; Whence: Integer): Int64;
    procedure InitBuffer(ARaw: TBinaryIOBase; Size: Int64);
    procedure ReaderResetBuf;
    procedure WriterResetBuf;
    function RawRead(Buf: PByte; Len: Int64): Int64;
    function RawWrite(Buf: PByte; Len: Int64; out Err: Integer): Int64;
    function FillBuffer: Int64;
    function ReadAllUnlocked(out Data: TByteArray): Boolean;
    function ReadFast(N: Int64; out Data: TByteArray): Boolean;
    function ReadGeneric(N: Int64; out Data: TByteArray): Boolean;
    function PeekUnlocked: TByteArray;
    procedure FlushWriter;
    procedure FlushAndRewind;
    function BufferedReadInto(Buf: PByte; Count: SizeInt;
      One: Boolean): SizeInt;
    function BufferedReadLine(Limit: Int64): TByteArray;
    function BufferedWrite(Buf: PByte; Count: SizeInt): SizeInt;
    function BufferedPeek: TByteArray;
    function BufferedTryRead(N: Int64; out Data: TByteArray): Boolean;
    function BufferedTryRead1(N: Int64; out Data: TByteArray): Boolean;
    procedure BufferedFlush;
  protected
    function GetClosed: Boolean; override;
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
    function TryName(out AName, ARepr: string): Boolean; override;
    function TryMode(out AMode: string): Boolean; override;
  public
    destructor Destroy; override;
    procedure Close; override;
    function Detach: TBinaryIOBase; override;
    function Seekable: Boolean; override;
    function Fileno: PtrInt; override;
    function IsATTY: Boolean; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
    function Repr: string; override;
    property Raw: TBinaryIOBase read FRaw;
    property OwnsRaw: Boolean read FOwnsRaw write FOwnsRaw;
    property BufferSize: Int64 read FBufferSize;
  end;

  TBufferedReader = class(TBufferedBase)
  public
    constructor Create(ARaw: TBinaryIOBase;
      ABufferSize: Int64 = DEFAULT_BUFFER_SIZE);
    function PyClass: string; override;
    procedure Flush; override;
    function Readable: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Peek(Size: Int64 = 0): TByteArray; override;
    function HasPeek: Boolean; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
  end;

  TBufferedWriter = class(TBufferedBase)
  public
    constructor Create(ARaw: TBinaryIOBase;
      ABufferSize: Int64 = DEFAULT_BUFFER_SIZE);
    function PyClass: string; override;
    procedure Flush; override;
    function Writable: Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
  end;

  TBufferedRandom = class(TBufferedBase)
  public
    constructor Create(ARaw: TBinaryIOBase;
      ABufferSize: Int64 = DEFAULT_BUFFER_SIZE);
    function PyClass: string; override;
    procedure Flush; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Peek(Size: Int64 = 0): TByteArray; override;
    function HasPeek: Boolean; override;
    function ReadLine(Limit: Int64 = -1): TByteArray; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
  end;

  TBufferedRWPair = class(TBufferedIOBase)
  private
    FReader: TBufferedReader;
    FWriter: TBufferedWriter;
  protected
    function GetClosed: Boolean; override;
  public
    { ReaderRaw and WriterRaw may be the same stream }
    constructor Create(ReaderRaw, WriterRaw: TBinaryIOBase;
      ABufferSize: Int64 = DEFAULT_BUFFER_SIZE);
    destructor Destroy; override;
    function PyClass: string; override;
    procedure Flush; override;
    procedure Close; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function IsATTY: Boolean; override;
    function TryRead(Size: Int64; out Data: TByteArray): Boolean; override;
    function TryRead1(Size: Int64; out Data: TByteArray): Boolean; override;
    function ReadInto(Buf: PByte; Count: SizeInt): SizeInt; override;
    function ReadInto1(Buf: PByte; Count: SizeInt): SizeInt; override;
    function Peek(Size: Int64 = 0): TByteArray; override;
    function HasPeek: Boolean; override;
    function WriteBuf(Buf: PByte; Count: SizeInt): SizeInt; override;
    property Reader: TBufferedReader read FReader;
    property Writer: TBufferedWriter read FWriter;
  end;

  { As a TIncrementalDecoder it can stand wherever a codec's own decoder
    can; the wrapped decoder may be nil (decoder=None) to translate text
    with DecodeText. }
  TIncrementalNewlineDecoder = class(TIncrementalDecoder)
  private
    FDecoder: TIncrementalDecoder;
    FOwnsDecoder: Boolean;
    FPendingCr, FTranslate: Boolean;
    FSeenNl: Integer;
    function Process(const Input: string; Final: Boolean): string;
  public
    constructor Create(ADecoder: TIncrementalDecoder; ATranslate: Boolean;
      AOwnsDecoder: Boolean = True);
    destructor Destroy; override;
    function Decode(const B: TByteArray;
      Final: Boolean = False): string; override;
    { decode() of a str, for decoder=None }
    function DecodeText(const S: string; Final: Boolean = False): string;
    procedure Reset; override;
    function GetState: TByteArray; override;
    procedure SetState(const State: TByteArray); override;
    function GetStateFlags: Int64; override;
    procedure SetStateFlags(Flags: Int64); override;
    { the newlines attribute: nil is None, one element is a str, more are
      a tuple }
    function Newlines: TStringArray;
  end;

  TTextIOBase = class;

  TTextLineEnumerator = class
  private
    FOwner: TTextIOBase;
    FLine: string;
  public
    constructor Create(AOwner: TTextIOBase);
    function MoveNext: Boolean;
    property Current: string read FLine;
  end;

  TTextIOBase = class(TIOBase)
  protected
    function GetEncoding: string; virtual;
    function GetErrors: string; virtual;
  public
    function PyClass: string; override;
    function Read(Size: Int64 = -1): string; virtual;
    function ReadLine(Limit: Int64 = -1): string; virtual;
    { returns the number of characters }
    function Write(const S: string): Int64; virtual;
    function NextLine(out Line: string): Boolean; virtual;
    function ReadLines(Hint: Int64 = -1): TStringArray;
    procedure WriteLines(const Lines: array of string);
    function Detach: TBinaryIOBase; virtual;
    function Newlines: TStringArray; virtual;
    function GetEnumerator: TTextLineEnumerator;
    { '' is None }
    property Encoding: string read GetEncoding;
    property Errors: string read GetErrors;
  end;

  { TextIOWrapper.tell()'s integer, field by field (cookie_type). }
  TTextCookie = record
    StartPos: Int64;
    DecFlags: LongInt;
    BytesToFeed: LongInt;
    CharsToSkip: LongInt;
    NeedEof: Boolean;
  end;

  TTextIOWrapper = class(TTextIOBase)
  private
    FOk, FDetached: Boolean;
    FChunkSize: Int64;
    FBuffer: TBinaryIOBase;
    FOwnsBuffer: Boolean;
    FEncoding, FErrors: string;
    FEncoder: TIncrementalEncoder;
    FDecoder: TIncrementalDecoder;
    FReadNl, FWriteNl: string;
    FHasReadNl: Boolean;
    FLineBuffering, FWriteThrough: Boolean;
    FReadUniversal, FReadTranslate, FWriteTranslate: Boolean;
    FSeekable, FHasRead1, FTelling: Boolean;
    FEncodeKind: Integer;     { which encodefunc, 0 for none }
    FStartOfStream: Boolean;
    FHasDecoded: Boolean;     { decoded_chars is not NULL }
    FDecoded: string;
    FDecodedChars: Int64;     { its length in characters }
    FUsedBytes, FUsedChars: Int64;
    FHasPending: Boolean;
    FPending: TByteArray;
    FPendingCount: Int64;
    FHasSnapshot: Boolean;
    FSnapFlags: LongInt;
    FSnapInput: TByteArray;
    FB2CRatio: Double;
    FHasMode: Boolean;
    FMode: string;
    procedure CheckAttached;
    procedure SetNewline(const Newline: string);
    procedure SetDecoder(Codec: TTextCodec; const AErrors: string);
    procedure SetEncoder(Codec: TTextCodec; const AErrors: string);
    procedure FixEncoderState;
    procedure WriteFlush;
    procedure SetDecoded(const S: string);
    procedure ClearDecoded;
    procedure ClearSnapshot;
    function GetDecodedChars(N: Int64; out Count: Int64): string;
    function ReadChunk(SizeHint: Int64): Boolean;
    function WrapperReadLine(Limit: Int64): string;
    procedure DecoderSetState(const C: TTextCookie);
    procedure EncoderReset(AtStart: Boolean);
    function EncodeText(const S: string): TByteArray;
    procedure SetChunkSize(N: Int64);
    function GetChunkSize: Int64;
  protected
    function GetClosed: Boolean; override;
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
    function TryName(out AName, ARepr: string): Boolean; override;
    function TryMode(out AMode: string): Boolean; override;
    function GetEncoding: string; override;
    function GetErrors: string; override;
  public
    constructor Create(ABuffer: TBinaryIOBase; const AEncoding: string = '';
      const AErrors: string = ''; const Newline: string = NewlineNone;
      ALineBuffering: Boolean = False; AWriteThrough: Boolean = False);
    destructor Destroy; override;
    function PyClass: string; override;
    procedure Reconfigure(const AEncoding: string = '';
      const AErrors: string = ''; const Newline: string = NewlineKeep;
      ALineBuffering: TIOOption = ioKeep;
      AWriteThrough: TIOOption = ioKeep);
    function Detach: TBinaryIOBase; override;
    function Read(Size: Int64 = -1): string; override;
    function ReadLine(Limit: Int64 = -1): string; override;
    function Write(const S: string): Int64; override;
    function NextLine(out Line: string): Boolean; override;
    function SeekCookie(const Cookie: TTextCookie;
      Whence: Integer = SEEK_SET): TTextCookie;
    function TellCookie: TTextCookie;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
    procedure Flush; override;
    procedure Close; override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Fileno: PtrInt; override;
    function IsATTY: Boolean; override;
    function Newlines: TStringArray; override;
    function Repr: string; override;
    { sets the mode attribute, as open() does }
    procedure SetMode(const AMode: string);
    property Buffer: TBinaryIOBase read FBuffer;
    property OwnsBuffer: Boolean read FOwnsBuffer write FOwnsBuffer;
    property LineBuffering: Boolean read FLineBuffering;
    property WriteThrough: Boolean read FWriteThrough;
    { _CHUNK_SIZE }
    property ChunkSize: Int64 read GetChunkSize write SetChunkSize;
  end;

  TStringIO = class(TTextIOBase)
  private
    FBuf: array of LongWord;
    FPos, FSize: Int64;
    FOk, FClosed: Boolean;
    FReadUniversal, FReadTranslate: Boolean;
    FReadNl, FWriteNl: string;
    FDecoder: TIncrementalNewlineDecoder;
    procedure NeedOpen;
    procedure Reserve(Size: Int64);
    procedure WriteText(const S: string);
    function Slice(Start, Count: Int64): string;
    function DoReadLine(Limit: Int64): string;
  protected
    function GetClosed: Boolean; override;
    function TruncateTo(HasSize: Boolean; Size: Int64): Int64; override;
  public
    constructor Create(const Initial: string = '';
      const Newline: string = #10);
    destructor Destroy; override;
    function PyClass: string; override;
    function GetValue: string;
    function Read(Size: Int64 = -1): string; override;
    function ReadLine(Limit: Int64 = -1): string; override;
    function Write(const S: string): Int64; override;
    function NextLine(out Line: string): Boolean; override;
    function Seek(Offset: Int64; Whence: Integer = SEEK_SET): Int64;
      override;
    function Tell: Int64; override;
    procedure Close; override;
    function Seekable: Boolean; override;
    function Readable: Boolean; override;
    function Writable: Boolean; override;
    function Newlines: TStringArray; override;
    function LineBuffering: Boolean;
  end;

  { Pascal addition: a TStream over a bytes stream, for code that takes
    streams. Read returns 0 for None as well as at the end. }
  TIOStream = class(TStream)
  private
    FSource: TBinaryIOBase;
    FOwnsSource: Boolean;
  protected
    procedure SetSize(const NewSize: Int64); override;
  public
    constructor Create(ASource: TBinaryIOBase;
      AOwnsSource: Boolean = False);
    destructor Destroy; override;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
      override;
    property Source: TBinaryIOBase read FSource;
  end;

operator := (Position: Int64) Cookie: TTextCookie;
operator = (const A, B: TTextCookie) Same: Boolean;
{ the integer tell() returns, in decimal, and back }
function CookieToStr(const C: TTextCookie): string;
function StrToCookie(const S: string): TTextCookie;

{ open(): a TFileIO, a buffered stream or a TTextIOWrapper depending on
  Mode and Buffering; on Windows a TWindowsConsoleIO for the console }
function IoOpen(const FileName: string; const Mode: string = 'r';
  Buffering: Integer = -1; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone;
  CloseFd: Boolean = True; Opener: TIOOpener = nil): TIOBase;
function IoOpenFd(Fd: PtrInt; const Mode: string = 'r';
  Buffering: Integer = -1; const Encoding: string = '';
  const Errors: string = ''; const Newline: string = NewlineNone;
  CloseFd: Boolean = True): TIOBase;
{ open() for a text or a binary mode, with the matching result type }
function OpenText(const FileName: string; const Mode: string = 'r';
  const Encoding: string = ''; const Errors: string = '';
  const Newline: string = NewlineNone;
  Buffering: Integer = -1): TTextIOWrapper;
function OpenBinary(const FileName: string; const Mode: string = 'rb';
  Buffering: Integer = -1): TBinaryIOBase;
function OpenCode(const Path: string): TBinaryIOBase;
{ text_encoding(): 'locale' for None }
function TextEncoding(const Encoding: string = ''): string;
{ locale.getencoding(): the encoding of encoding=None }
function DefaultEncoding: string;

var
  { os.linesep as text files opened with newline=None write it. A variable,
    so that a program (or a test) can ask for the other platform's files }
  IoLineSep: string = {$IFDEF WINDOWS} #13#10 {$ELSE} #10 {$ENDIF};

{ bytes to and from an AnsiString, byte by byte }
function BytesOf(const S: RawByteString): TByteArray;
function BytesToRaw(const B: TByteArray): RawByteString;

implementation

uses
  {$IFDEF UNIX}
  BaseUnix, Unix, termio,
  {$ENDIF}
  {$IFDEF WINDOWS}
  Windows,
  {$ENDIF}
  StringX;

const
  SMALLCHUNK = DEFAULT_BUFFER_SIZE;
  SEEN_CR = 1;
  SEEN_LF = 2;
  SEEN_CRLF = 4;
  SEEN_ALL = SEEN_CR or SEEN_LF or SEEN_CRLF;

  ENC_OTHER = 0;
  ENC_ASCII_COMPAT = 1;   { ascii, latin-1, utf-8 }
  ENC_UTF16 = 2;
  ENC_UTF32 = 3;
  ENC_DIRECT = 4;         { utf-16/32 with a fixed byte order }

{ ---- helpers ---- }

function BytesOf(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function BytesToRaw(const B: TByteArray): RawByteString;
begin
  Result := '';
  SetLength(Result, Length(B));
  if B <> nil then
    Move(B[0], Result[1], Length(B));
end;

function CopyBytes(P: PByte; Count: Int64): TByteArray;
begin
  Result := nil;
  SetLength(Result, Count);
  if Count > 0 then
    Move(P^, Result[0], Count);
end;

procedure AppendBytes(var B: TByteArray; const More: TByteArray);
var
  N: SizeInt;
begin
  if More = nil then
    Exit;
  N := Length(B);
  { behind what is there }
  SetLength(B, N + Length(More));
  Move(More[0], B[N], Length(More));
end;

{ characters in N bytes of UTF-8 }
function CpCount(P: PByte; N: Int64): Int64;
var
  E: PByte;
begin
  Result := 0;
  E := P + N;
  while P < E do
  begin
    { not a following byte, so a character starts here }
    if (P^ and $C0) <> $80 then
      Inc(Result);
    Inc(P);
  end;
end;

function StrCpCount(const S: string): Int64;
begin
  Result := CpCount(PByte(PChar(S)), Length(S));
end;

{ the bytes that K characters take, or N if there are fewer }
function CpBytes(P: PByte; N, K: Int64): Int64;
begin
  Result := 0;
  while (Result < N) and (K > 0) do
  begin
    { the first byte, then all that belong to it }
    Inc(Result);
    while (Result < N) and ((P[Result] and $C0) = $80) do
      Inc(Result);
    Dec(K);
  end;
end;

function IsAsciiStr(const S: string): Boolean;
var
  I: SizeInt;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= 128 then
      Exit(False);
  Result := True;
end;

function ReplaceLf(const S, NL: string): string;
var
  I, N, O: SizeInt;
begin
  { count first, so that the room is taken only once }
  N := 0;
  for I := 1 to Length(S) do
    if S[I] = #10 then
      Inc(N);
  if N = 0 then
    Exit(S);
  Result := '';
  { each line end grows by the rest of NL }
  SetLength(Result, Length(S) + N * (Length(NL) - 1));
  O := 1;
  for I := 1 to Length(S) do
    if S[I] = #10 then
    begin
      Move(NL[1], Result[O], Length(NL));
      Inc(O, Length(NL));
    end
    else
    begin
      Result[O] := S[I];
      Inc(O);
    end;
end;

{ _PyIO_trap_eintr }
function TrapEintr(E: Exception): Boolean;
begin
  Result := (E is EPyOSError) and EPyOSError(E).HasErrno and
    (EPyOSError(E).Errno = PY_EINTR);
end;

procedure RaiseBlocking(Err: Integer; const Msg: string; Written: Int64);
begin
  raise PyBlockingIOError(Err, Msg, Written);
end;

{ ---- IOBase ---- }

procedure TIOBase.AfterConstruction;
begin
  inherited AfterConstruction;
  FConstructed := True;
end;

{ iobase_finalize }
procedure TIOBase.BeforeDestruction;
begin
  { not if the constructor failed }
  if FConstructed then
    try
      if not Closed then
        Close;
    except
      on E: Exception do
        ; { a finalizer has nobody to tell }
    end;
  inherited BeforeDestruction;
end;

function TIOBase.PyClass: string;
begin
  Result := '_io._IOBase';
end;

procedure TIOBase.Unsupported(const What: string);
begin
  raise EPyUnsupportedOperation.Create(What);
end;

procedure TIOBase.NoAttribute(const What: string);
begin
  raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ''%s''',
    [PyClass, What]);
end;

function TIOBase.GetClosed: Boolean;
begin
  Result := FBaseClosed;
end;

function TIOBase.TryName(out AName, ARepr: string): Boolean;
begin
  AName := '';
  ARepr := '';
  Result := False;
end;

function TIOBase.TryMode(out AMode: string): Boolean;
begin
  AMode := '';
  Result := False;
end;

function TIOBase.GetName: string;
var
  R: string;
begin
  if not TryName(Result, R) then
    NoAttribute('name');
end;

function TIOBase.HasMode: Boolean;
var
  M: string;
begin
  Result := TryMode(M);
end;

function TIOBase.HasName: Boolean;
var
  N, R: string;
begin
  Result := TryName(N, R);
end;

function TIOBase.GetMode: string;
begin
  if not TryMode(Result) then
    NoAttribute('mode');
end;

function TIOBase.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  Result := 0;
  Unsupported('seek');
end;

function TIOBase.Tell: Int64;
begin
  Result := Seek(0, 1);
end;

function TIOBase.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  Result := 0;
  Unsupported('truncate');
end;

function TIOBase.Truncate: Int64;
begin
  Result := TruncateTo(False, 0);
end;

function TIOBase.Truncate(Size: Int64): Int64;
begin
  Result := TruncateTo(True, Size);
end;

procedure TIOBase.Flush;
begin
  if FBaseClosed then
    raise EPyValueError.Create('I/O operation on closed file.');
end;

procedure TIOBase.Close;
begin
  if FBaseClosed then
    Exit;
  try
    Flush;
  finally
    { also when the flush went wrong }
    FBaseClosed := True;
  end;
end;

procedure TIOBase.CheckClosed;
begin
  if Closed then
    raise EPyValueError.Create('I/O operation on closed file.');
end;

function TIOBase.Seekable: Boolean;
begin
  Result := False;
end;

function TIOBase.Readable: Boolean;
begin
  Result := False;
end;

function TIOBase.Writable: Boolean;
begin
  Result := False;
end;

procedure TIOBase.CheckSeekable;
begin
  if not Seekable then
    Unsupported('File or stream is not seekable.');
end;

procedure TIOBase.CheckReadable;
begin
  if not Readable then
    Unsupported('File or stream is not readable.');
end;

procedure TIOBase.CheckWritable;
begin
  if not Writable then
    Unsupported('File or stream is not writable.');
end;

function TIOBase.Fileno: PtrInt;
begin
  Result := -1;
  { no such thing here }
  Unsupported('fileno');
end;

function TIOBase.IsATTY: Boolean;
begin
  CheckClosed;
  Result := False;
end;

function TIOBase.Repr: string;
begin
  Result := '<' + PyClass + ' object>';
end;

{ ---- the bytes streams ---- }

constructor TBytesLineEnumerator.Create(AOwner: TBinaryIOBase);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TBytesLineEnumerator.MoveNext: Boolean;
begin
  Result := FOwner.NextLine(FLine);
end;

function TBinaryIOBase.GetEnumerator: TBytesLineEnumerator;
begin
  CheckClosed;
  Result := TBytesLineEnumerator.Create(Self);
end;

function TBinaryIOBase.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := nil;
  Result := False;
  NoAttribute('read');
end;

function TBinaryIOBase.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := nil;
  Result := False;
  NoAttribute('read1');
end;

function TBinaryIOBase.TryReadAll(out Data: TByteArray): Boolean;
begin
  Data := nil;
  Result := False;
  NoAttribute('readall');
end;

function TBinaryIOBase.Read(Size: Int64): TByteArray;
begin
  if not TryRead(Size, Result) then
    Result := nil;
end;

function TBinaryIOBase.Read1(Size: Int64): TByteArray;
begin
  if not TryRead1(Size, Result) then
    Result := nil;
end;

function TBinaryIOBase.ReadAll: TByteArray;
begin
  if not TryReadAll(Result) then
    Result := nil;
end;

function TBinaryIOBase.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := IONone;
  NoAttribute('readinto');
end;

function TBinaryIOBase.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := IONone;
  NoAttribute('readinto1');
end;

function TBinaryIOBase.Peek(Size: Int64): TByteArray;
begin
  Result := nil;
  NoAttribute('peek');
end;

function TBinaryIOBase.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := IONone;
  NoAttribute('write');
end;

function TBinaryIOBase.Write(const Data: TByteArray): SizeInt;
begin
  Result := WriteBuf(PByte(Data), Length(Data));
end;

function TBinaryIOBase.WriteStr(const S: RawByteString): SizeInt;
begin
  Result := WriteBuf(PByte(PAnsiChar(S)), Length(S));
end;

function TBinaryIOBase.HasPeek: Boolean;
begin
  Result := False;
end;

function TBinaryIOBase.HasRead1: Boolean;
begin
  Result := False;
end;

function TBinaryIOBase.HasReadAll: Boolean;
begin
  Result := False;
end;

{ _io__IOBase_readline_impl }
function TBinaryIOBase.ReadLine(Limit: Int64): TByteArray;
var
  Ahead, B: TByteArray;
  N, NAhead: Int64;
  UsePeek, Again, Got: Boolean;
begin
  Result := nil;
  { without it only one byte can be read at a time }
  UsePeek := HasPeek;
  while (Limit < 0) or (Length(Result) < Limit) do
  begin
    NAhead := 1;
    Again := False;
    B := nil;
    Got := False;
    if UsePeek then
    begin
      Ahead := nil;
      try
        Ahead := Peek(1);
      except
        { a signal came in between, so try again }
        on E: Exception do
          if TrapEintr(E) then
            Again := True
          else
            raise;
      end;
      if Again then
        Continue;
      { look for the line end in what is there already }
      if Length(Ahead) > 0 then
      begin
        N := 0;
        while (N < Length(Ahead)) and ((Limit < 0) or (N < Limit)) do
        begin
          Inc(N);
          { the line end belongs to the line }
          if Ahead[N - 1] = 10 then
            Break;
        end;
        NAhead := N;
      end;
    end;
    try
      Got := TryRead(NAhead, B);
    except
      on E: Exception do
        if TrapEintr(E) then
          Again := True
        else
          raise;
    end;
    if Again then
      Continue;
    if not Got then
      raise EPyOSError.Create(
        'read() should have returned a bytes object, not ''NoneType''');
    { the end of the file }
    if B = nil then
      Break;
    AppendBytes(Result, B);
    if Result[High(Result)] = 10 then
      Break;
  end;
end;

function TBinaryIOBase.NextLine(out Line: TByteArray): Boolean;
begin
  Line := ReadLine(-1);
  Result := Line <> nil;
end;

function TBinaryIOBase.ReadLines(Hint: Int64): TBytesList;
var
  Line: TByteArray;
  N: SizeInt;
  Total: Int64;
begin
  Result := nil;
  CheckClosed;
  N := 0;
  Total := 0;
  while NextLine(Line) do
  begin
    { grow in large steps, which is faster }
    if N = Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N] := Line;
    Inc(N);
    { enough was read }
    if (Hint > 0) and (Length(Line) > Hint - Total) then
      Break;
    Inc(Total, Length(Line));
  end;
  SetLength(Result, N);
end;

procedure TBinaryIOBase.WriteLines(const Lines: array of TByteArray);
var
  I: Integer;
  Again: Boolean;
begin
  CheckClosed;
  for I := 0 to High(Lines) do
    { once more if a signal came in between }
    repeat
      Again := False;
      try
        Write(Lines[I]);
      except
        on E: Exception do
          if TrapEintr(E) then
            Again := True
          else
            raise;
      end;
    until not Again;
end;

{ ---- RawIOBase ---- }

function TRawIOBase.PyClass: string;
begin
  Result := '_io._RawIOBase';
end;

function TRawIOBase.HasReadAll: Boolean;
begin
  Result := True;
end;

function TRawIOBase.TryRead(Size: Int64; out Data: TByteArray): Boolean;
var
  N: SizeInt;
begin
  Data := nil;
  if Size < 0 then
    Exit(TryReadAll(Data));
  SetLength(Data, Size);
  N := ReadInto(PByte(Data), Size);
  { None means that nothing is there at the moment }
  Result := N <> IONone;
  if not Result then
    N := 0;
  SetLength(Data, N);
end;

function TRawIOBase.TryReadAll(out Data: TByteArray): Boolean;
var
  Chunk: TByteArray;
  Again, Got: Boolean;
begin
  Data := nil;
  while True do
  begin
    Again := False;
    Got := False;
    Chunk := nil;
    try
      Got := TryRead(DEFAULT_BUFFER_SIZE, Chunk);
    except
      on E: Exception do
        if TrapEintr(E) then
          Again := True
        else
          raise;
    end;
    if Again then
      Continue;
    { what was read so far counts }
    if not Got then
      Exit(Data <> nil);
    if Chunk = nil then
      Exit(True);
    AppendBytes(Data, Chunk);
  end;
end;

{ ---- FileIO: the operating system ---- }

const
  {$IFDEF WINDOWS}
  { the C runtime's flag values }
  F_RDONLY = 0;
  F_WRONLY = 1;
  F_RDWR = 2;
  F_APPEND = 8;
  F_NOINHERIT = $80;
  F_CREAT = $100;
  F_TRUNC = $200;
  F_EXCL = $400;
  F_BINARY = $8000;
  F_EXTRA = F_BINARY or F_NOINHERIT;
  {$ELSE}
  F_RDONLY = O_RDONLY;
  F_WRONLY = O_WRONLY;
  F_RDWR = O_RDWR;
  F_APPEND = O_APPEND;
  F_CREAT = O_CREAT;
  F_TRUNC = O_TRUNC;
  F_EXCL = O_EXCL;
  {$IFDEF LINUX}
  F_EXTRA = $80000;       { O_CLOEXEC }
  {$ELSE}
  F_EXTRA = 0;
  {$ENDIF}
  {$ENDIF}

{ Each returns -1 and the errno in Err on failure. }

{$IFDEF UNIX}

function OsOpen(const Path: string; Flags: Integer; out Err: Integer): PtrInt;
begin
  Err := 0;
  repeat
    { a signal can stop the call, so try again }
    Result := fpOpen(Path, Flags, &666);
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    Err := fpgeterrno;
end;

procedure OsNoInherit(Fd: PtrInt);
begin
  { a program that is started must not get it }
  fpFcntl(Fd, F_SETFD, 1 { FD_CLOEXEC });
end;

function OsClose(Fd: PtrInt; out Err: Integer): Integer;
begin
  Err := 0;
  Result := fpClose(Fd);
  if Result < 0 then
    Err := fpgeterrno;
end;

function OsRead(Fd: PtrInt; Buf: PByte; Count: SizeInt;
  out Err: Integer): SizeInt;
begin
  Err := 0;
  { a signal can stop the call, so try again }
  repeat
    Result := fpRead(Fd, PChar(Buf), Count);
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    Err := fpgeterrno;
end;

function OsWrite(Fd: PtrInt; Buf: PByte; Count: SizeInt;
  out Err: Integer): SizeInt;
begin
  Err := 0;
  { a signal can stop the call, so try again }
  repeat
    Result := fpWrite(Fd, PChar(Buf), Count);
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    Err := fpgeterrno;
end;

function OsSeek(Fd: PtrInt; Offset: Int64; Whence: Integer;
  out Err: Integer): Int64;
begin
  Err := 0;
  Result := fpLSeek(Fd, Offset, Whence);
  if Result < 0 then
    Err := fpgeterrno;
end;

function OsTruncate(Fd: PtrInt; Size: Int64; out Err: Integer): Integer;
begin
  Err := 0;
  Result := fpFTruncate(Fd, Size);
  if Result <> 0 then
    Err := fpgeterrno;
end;

function OsIsATTY(Fd: PtrInt): Boolean;
begin
  Result := termio.IsATTY(cint(Fd)) <> 0;
end;

{ fstat; Size -1 when it fails }
function OsStat(Fd: PtrInt; out Size: Int64; out IsDir: Boolean;
  out BlkSize: Int64; out Err: Integer): Boolean;
var
  St: BaseUnix.stat;
begin
  Err := 0;
  Size := -1;
  IsDir := False;
  BlkSize := 0;
  { so that no field is left open }
  FillChar(St, SizeOf(St), 0);
  Result := fpFStat(cint(Fd), St) = 0;
  if Result then
  begin
    Size := St.st_size;
    IsDir := fpS_ISDIR(St.st_mode);
    BlkSize := St.st_blksize;
  end
  else
    Err := fpgeterrno;
end;

{$ELSE}

{ Declared here so the code does not depend on how a given FPC Windows
  unit declares these. }
function PI_SetFilePointerEx(H: THandle; Distance: Int64;
  NewPos: PInt64; Method: DWORD): LongBool; stdcall;
  external 'kernel32.dll' name 'SetFilePointerEx';
function PI_ReadFile(H: THandle; Buf: Pointer; Count: DWORD;
  Done: PDWORD; Overlapped: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'ReadFile';
function PI_WriteFile(H: THandle; Buf: Pointer; Count: DWORD;
  Done: PDWORD; Overlapped: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'WriteFile';

function OsHandle(Fd: PtrInt): THandle;
begin
  case Fd of
    { the first three stand for the usual streams }
    0: Result := Windows.GetStdHandle(STD_INPUT_HANDLE);
    1: Result := Windows.GetStdHandle(STD_OUTPUT_HANDLE);
    2: Result := Windows.GetStdHandle(STD_ERROR_HANDLE);
  else
    Result := THandle(Fd);
  end;
end;

function LastErrno: Integer;
begin
  Result := PyWinErrToErrno(Windows.GetLastError);
end;

function OsOpen(const Path: string; Flags: Integer; out Err: Integer): PtrInt;
var
  W: UnicodeString;
  Access, Disposition: DWORD;
  H: THandle;
begin
  Err := 0;
  W := UTF8Decode(Path);
  { a reader and a writer at once }
  if (Flags and F_RDWR) <> 0 then
    Access := GENERIC_READ or GENERIC_WRITE
  else if (Flags and F_WRONLY) <> 0 then
    Access := GENERIC_WRITE
  else
    Access := GENERIC_READ;
  { the most strict wish comes first }
  if (Flags and F_EXCL) <> 0 then
    Disposition := CREATE_NEW
  else if (Flags and F_TRUNC) <> 0 then
    Disposition := CREATE_ALWAYS
  else if (Flags and F_CREAT) <> 0 then
    Disposition := OPEN_ALWAYS
  else
    Disposition := OPEN_EXISTING;
  H := Windows.CreateFileW(PWideChar(W), Access,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, Disposition,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := LastErrno;
    Exit(-1);
  end;
  Result := PtrInt(H);
end;

procedure OsNoInherit(Fd: PtrInt);
begin
  { a program that is started must not get it }
  Windows.SetHandleInformation(OsHandle(Fd), 1 { HANDLE_FLAG_INHERIT }, 0);
end;

function OsClose(Fd: PtrInt; out Err: Integer): Integer;
begin
  Err := 0;
  if Windows.CloseHandle(OsHandle(Fd)) then
    Exit(0);
  Err := PY_EBADF;
  Result := -1;
end;

function OsRead(Fd: PtrInt; Buf: PByte; Count: SizeInt;
  out Err: Integer): SizeInt;
var
  Done: DWORD;
  E: DWORD;
begin
  Err := 0;
  { the call takes only 32 bits }
  if Count > High(LongInt) then
    Count := High(LongInt);
  Done := 0;
  if PI_ReadFile(OsHandle(Fd), Buf, DWORD(Count), @Done, nil) then
    Exit(Done);
  E := Windows.GetLastError;
  { the other side has closed: this is the end }
  if E = ERROR_BROKEN_PIPE then
    Exit(0);
  { not open for reading }
  if E = ERROR_ACCESS_DENIED then
    Err := PY_EBADF
  else
    Err := PyWinErrToErrno(E);
  Result := -1;
end;

function OsWrite(Fd: PtrInt; Buf: PByte; Count: SizeInt;
  out Err: Integer): SizeInt;
var
  Done, E: DWORD;
begin
  Err := 0;
  { the call takes only 32 bits }
  if Count > High(LongInt) then
    Count := High(LongInt);
  Done := 0;
  if PI_WriteFile(OsHandle(Fd), Buf, DWORD(Count), @Done, nil) then
    Exit(Done);
  E := Windows.GetLastError;
  { not open for writing }
  if E = ERROR_ACCESS_DENIED then
    Err := PY_EBADF
  else
    Err := PyWinErrToErrno(E);
  Result := -1;
end;

function OsSeek(Fd: PtrInt; Offset: Int64; Whence: Integer;
  out Err: Integer): Int64;
var
  H: THandle;
begin
  Err := 0;
  Result := -1;
  if (Whence < 0) or (Whence > 2) then
  begin
    Err := PY_EINVAL;
    Exit;
  end;
  H := OsHandle(Fd);
  { a pipe or the console has no place to go to }
  if Windows.GetFileType(H) <> FILE_TYPE_DISK then
  begin
    Err := PY_ESPIPE;
    Exit;
  end;
  if not PI_SetFilePointerEx(H, Offset, @Result, DWORD(Whence)) then
  begin
    Err := LastErrno;
    Result := -1;
  end;
end;

function OsTruncate(Fd: PtrInt; Size: Int64; out Err: Integer): Integer;
var
  H: THandle;
  Old: Int64;
begin
  Err := 0;
  Result := -1;
  if Size < 0 then
  begin
    Err := PY_EINVAL;
    Exit;
  end;
  H := OsHandle(Fd);
  Old := 0;
  { the call cuts at the current place, so go there first }
  if PI_SetFilePointerEx(H, 0, @Old, FILE_CURRENT) and
    PI_SetFilePointerEx(H, Size, nil, FILE_BEGIN) and
    Windows.SetEndOfFile(H) then
    Result := 0
  else
    Err := LastErrno;
  { back to where it was }
  PI_SetFilePointerEx(H, Old, nil, FILE_BEGIN);
end;

function OsIsATTY(Fd: PtrInt): Boolean;
begin
  Result := Windows.GetFileType(OsHandle(Fd)) = FILE_TYPE_CHAR;
end;

function OsStat(Fd: PtrInt; out Size: Int64; out IsDir: Boolean;
  out BlkSize: Int64; out Err: Integer): Boolean;
var
  Info: BY_HANDLE_FILE_INFORMATION;
  H: THandle;
begin
  Err := 0;
  Size := 0;
  IsDir := False;
  BlkSize := 0;
  H := OsHandle(Fd);
  { so that an old error is not taken for a new one }
  Windows.SetLastError(0);
  if (Windows.GetFileType(H) = FILE_TYPE_UNKNOWN) and
    (Windows.GetLastError <> 0) then
  begin
    Err := Integer(Windows.GetLastError);
    Size := -1;
    Exit(False);
  end;
  Result := True;
  if (Windows.GetFileType(H) = FILE_TYPE_DISK) and
    Windows.GetFileInformationByHandle(H, @Info) then
    { the size comes in two halves }
    Size := Int64(Info.nFileSizeHigh) shl 32 or Info.nFileSizeLow;
end;

{$ENDIF}

{ ---- FileIO ---- }

constructor TFileIO.Create(const FileName: string; const AMode: string;
  ACloseFd: Boolean; Opener: TIOOpener);
begin
  inherited Create;
  FFd := -1;
  Init(FileName, PythonReprStr(FileName), True, -1, AMode, ACloseFd,
    Opener);
end;

constructor TFileIO.CreateFd(Fd: PtrInt; const AMode: string;
  ACloseFd: Boolean);
begin
  inherited Create;
  FFd := -1;
  if Fd < 0 then
    raise EPyValueError.Create('negative file descriptor');
  Init(IntToStr(Fd), IntToStr(Fd), False, Fd, AMode, ACloseFd, nil);
end;

procedure TFileIO.Init(const AName, ANameRepr: string; ByName: Boolean;
  Fd: PtrInt; const AMode: string; ACloseFd: Boolean; Opener: TIOOpener);
var
  I, Flags, Err, Err2: Integer;
  Rwa, Plus, FdIsOwn, IsDir: Boolean;
  Size, Blk: Int64;

  procedure BadMode;
  begin
    raise EPyValueError.Create('Must have exactly one of ' +
      'create/read/write/append mode and at most one plus');
  end;

  procedure OneOf;
  begin
    { only one of the four letters is allowed }
    if Rwa then
      BadMode;
    Rwa := True;
  end;

begin
  { not known yet }
  FSeekable := -1;
  FCloseFd := True;
  Rwa := False;
  Plus := False;
  FdIsOwn := False;
  Flags := 0;
  if ByName and (Pos(#0, AName) > 0) then
    {$IFDEF WINDOWS}
    raise EPyValueError.Create('embedded null character');
    {$ELSE}
    raise EPyValueError.Create('embedded null byte');
    {$ENDIF}
  for I := 1 to Length(AMode) do
    case AMode[I] of
      { make a new file, and fail if it is there }
      'x':
        begin
          OneOf;
          FCreated := True;
          FWritable := True;
          Flags := Flags or F_EXCL or F_CREAT;
        end;
      'r':
        begin
          OneOf;
          FReadable := True;
        end;
      'w':
        begin
          OneOf;
          FWritable := True;
          Flags := Flags or F_CREAT or F_TRUNC;
        end;
      'a':
        begin
          OneOf;
          FWritable := True;
          FAppending := True;
          Flags := Flags or F_APPEND or F_CREAT;
        end;
      { all files are read as bytes here }
      'b':
        ;
      '+':
        begin
          if Plus then
            BadMode;
          FReadable := True;
          FWritable := True;
          Plus := True;
        end;
    else
      raise EPyValueError.Create('invalid mode: ' + AMode);
    end;
  { none of the four letters }
  if not Rwa then
    BadMode;
  if FReadable and FWritable then
    Flags := Flags or F_RDWR
  else if FReadable then
    Flags := Flags or F_RDONLY
  else
    Flags := Flags or F_WRONLY;
  Flags := Flags or F_EXTRA;
  try
    { a file that is open already }
    if not ByName then
    begin
      FFd := Fd;
      FCloseFd := ACloseFd;
    end
    else
    begin
      if not ACloseFd then
        raise EPyValueError.Create(
          'Cannot use closefd=False with file name');
      if not Assigned(Opener) then
      begin
        FFd := OsOpen(AName, Flags, Err);
        if FFd < 0 then
          raise PyOSError(Err, ANameRepr);
      end
      else
      begin
        FFd := Opener(AName, Flags);
        { the program opens it in its own way }
        if FFd < 0 then
          raise EPyValueError.CreateFmt('opener returned %d', [FFd]);
      end;
      { opened here, so it must be closed if something fails }
      FdIsOwn := True;
      {$IFNDEF LINUX}
      OsNoInherit(FFd);
      {$ELSE}
      if Assigned(Opener) then
        OsNoInherit(FFd);
      {$ENDIF}
    end;
    FBlkSize := DEFAULT_BUFFER_SIZE;
    if not OsStat(FFd, Size, IsDir, Blk, Err) then
    begin
      {$IFDEF WINDOWS}
      if Err = ERROR_INVALID_HANDLE then
        raise PyWindowsError(Err);
      {$ELSE}
      if Err = PY_EBADF then
        raise PyOSError(Err);
      {$ENDIF}
    end
    else
    begin
      { a directory can be opened, but not read }
      if IsDir then
        raise PyOSError(PY_EISDIR, ANameRepr);
      if Blk > 1 then
        FBlkSize := Blk;
    end;
    FHasName := True;
    FName := AName;
    FNameRepr := ANameRepr;
    { start at the end }
    if FAppending then
      LSeek(0, 2, True);
  except
    { a file of the caller stays open }
    if FdIsOwn and (FFd >= 0) then
      OsClose(FFd, Err2);
    FFd := -1;
    raise;
  end;
end;

function TFileIO.PyClass: string;
begin
  Result := '_io.FileIO';
end;

procedure TFileIO.InternalClose;
var
  Fd: PtrInt;
  Err: Integer;
begin
  if FFd < 0 then
    Exit;
  { forget it first, so that it is never closed twice }
  Fd := FFd;
  FFd := -1;
  if OsClose(Fd, Err) < 0 then
    raise PyOSError(Err);
end;

procedure TFileIO.Close;
begin
  { the file belongs to someone else, so leave it open }
  if not FCloseFd then
  begin
    try
      inherited Close;
    finally
      FFd := -1;
    end;
    Exit;
  end;
  try
    inherited Close;
  finally
    InternalClose;
  end;
end;

procedure TFileIO.ErrClosed;
begin
  if FFd < 0 then
    raise EPyValueError.Create('I/O operation on closed file');
end;

function TFileIO.GetClosed: Boolean;
begin
  Result := FFd < 0;
end;

function TFileIO.Fileno: PtrInt;
begin
  ErrClosed;
  Result := FFd;
end;

function TFileIO.Readable: Boolean;
begin
  ErrClosed;
  Result := FReadable;
end;

function TFileIO.Writable: Boolean;
begin
  ErrClosed;
  Result := FWritable;
end;

function TFileIO.LSeek(Offset: Int64; Whence: Integer;
  SuppressPipe: Boolean): Int64;
var
  Err: Integer;
begin
  Result := OsSeek(FFd, Offset, Whence, Err);
  { the first try also tells if it can go to a place at all }
  if FSeekable < 0 then
    FSeekable := Ord(Result >= 0);
  if Result < 0 then
  begin
    if SuppressPipe and (Err = PY_ESPIPE) then
      Exit(0);
    raise PyOSError(Err);
  end;
end;

function TFileIO.Seekable: Boolean;
var
  Err: Integer;
begin
  ErrClosed;
  { ask the system only once }
  if FSeekable < 0 then
    FSeekable := Ord(OsSeek(FFd, 0, SEEK_CUR, Err) >= 0);
  Result := FSeekable > 0;
end;

function TFileIO.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  Err: Integer;
begin
  ErrClosed;
  if not FReadable then
    Unsupported('File not open for reading');
  Result := OsRead(FFd, Buf, Count, Err);
  if Result < 0 then
  begin
    { nothing there at the moment }
    if Err = PY_EAGAIN then
      Exit(IONone);
    raise PyOSError(Err);
  end;
end;

function TFileIO.TryReadAll(out Data: TByteArray): Boolean;
var
  Pos, Fin, BufSize, Done, Blk, Addend: Int64;
  N: SizeInt;
  Err: Integer;
  IsDir: Boolean;
begin
  Data := nil;
  ErrClosed;
  { how much is left, so that the room fits }
  Pos := OsSeek(FFd, 0, SEEK_CUR, Err);
  if not OsStat(FFd, Fin, IsDir, Blk, Err) then
    Fin := -1;
  if (Fin > 0) and (Fin >= Pos) and (Pos >= 0) then
    { one more, to see the end of the file without growing }
    BufSize := Fin - Pos + 1
  else
    BufSize := SMALLCHUNK;
  SetLength(Data, BufSize);
  Done := 0;
  while True do
  begin
    { the file is longer than it said }
    if Done >= BufSize then
    begin
      { new_buffersize }
      if Done > 65536 then
        Addend := Done shr 3
      else
        Addend := 256 + Done;
      if Addend < SMALLCHUNK then
        Addend := SMALLCHUNK;
      BufSize := Done + Addend;
      SetLength(Data, BufSize);
    end;
    N := OsRead(FFd, @Data[Done], BufSize - Done, Err);
    { the end of the file }
    if N = 0 then
      Break;
    if N < 0 then
    begin
      if Err = PY_EAGAIN then
      begin
        { what was read so far counts }
        if Done > 0 then
          Break;
        Data := nil;
        Exit(False);
      end;
      raise PyOSError(Err);
    end;
    Inc(Done, N);
  end;
  { cut off what was too much }
  SetLength(Data, Done);
  Result := True;
end;

function TFileIO.TryRead(Size: Int64; out Data: TByteArray): Boolean;
var
  N: SizeInt;
begin
  Data := nil;
  ErrClosed;
  if not FReadable then
    Unsupported('File not open for reading');
  if Size < 0 then
    Exit(TryReadAll(Data));
  SetLength(Data, Size);
  N := ReadInto(PByte(Data), Size);
  Result := N <> IONone;
  if not Result then
    N := 0;
  { less than wanted was there }
  if N <> Size then
    SetLength(Data, N);
end;

function TFileIO.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  Err: Integer;
begin
  ErrClosed;
  if not FWritable then
    Unsupported('File not open for writing');
  {$IFDEF WINDOWS}
  { the C runtime's O_APPEND: every write goes to the end }
  if FAppending then
    OsSeek(FFd, 0, SEEK_END, Err);
  {$ENDIF}
  Result := OsWrite(FFd, Buf, Count, Err);
  if Result < 0 then
  begin
    { no room at the moment }
    if Err = PY_EAGAIN then
    begin
      FNoneErrno := Err;
      Exit(IONone);
    end;
    raise PyOSError(Err);
  end;
end;

function TFileIO.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  ErrClosed;
  Result := LSeek(Offset, Whence, False);
end;

function TFileIO.Tell: Int64;
begin
  ErrClosed;
  Result := LSeek(0, 1, False);
end;

function TFileIO.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
var
  Err: Integer;
begin
  ErrClosed;
  if not FWritable then
    Unsupported('File not open for writing');
  { up to the current place }
  if not HasSize then
    Size := LSeek(0, 1, False);
  if OsTruncate(FFd, Size, Err) <> 0 then
    raise PyOSError(Err);
  Result := Size;
end;

function TFileIO.IsATTY: Boolean;
begin
  ErrClosed;
  Result := OsIsATTY(FFd);
end;

function TFileIO.TryName(out AName, ARepr: string): Boolean;
begin
  AName := FName;
  ARepr := FNameRepr;
  Result := FHasName;
end;

procedure TFileIO.SetName(const AName: string);
begin
  FHasName := True;
  FName := AName;
  FNameRepr := StringX.PythonReprStr(AName);
end;

procedure TFileIO.SetName(AName: PtrInt);
begin
  FHasName := True;
  FName := IntToStr(Int64(AName));
  FNameRepr := FName;
end;

{ mode_string }
function TFileIO.TryMode(out AMode: string): Boolean;
begin
  Result := True;
  { the letter that it was opened with }
  if FCreated then
    AMode := 'xb'
  else if FAppending then
    AMode := 'ab'
  else if FReadable then
  begin
    AMode := 'rb';
    if FWritable then
      AMode := 'rb+';
    Exit;
  end
  else
  begin
    AMode := 'wb';
    Exit;
  end;
  if FReadable then
    AMode := AMode + '+';
end;

function TFileIO.Repr: string;
const
  BoolText: array[Boolean] of string = ('False', 'True');
begin
  if FFd < 0 then
    Exit('<_io.FileIO [closed]>');
  Result := '<_io.FileIO name=' + FNameRepr + ' mode=''' + Mode +
    ''' closefd=' + BoolText[FCloseFd] + '>';
end;

{$IFDEF WINDOWS}
{ ---- WindowsConsoleIO ---- }

const
  { how many bytes can be read in one go }
  BUFMAX = 32 * 1024 * 1024;
  { how many characters can be typed before the console blocks }
  BUFSIZ = 512;
  { half of a character beyond U+FFFF }
  HIGH_FIRST = $D800;
  HIGH_LAST = $DBFF;

function PI_ReadConsoleW(H: THandle; Buf: Pointer; Count: DWORD;
  Done: PDWORD; Control: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'ReadConsoleW';
function PI_WriteConsoleW(H: THandle; Buf: Pointer; Count: DWORD;
  Done: PDWORD; Reserved: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'WriteConsoleW';
function PI_GetConsoleMode(H: THandle; Mode: PDWORD): LongBool; stdcall;
  external 'kernel32.dll' name 'GetConsoleMode';
function PI_GetNumberOfConsoleInputEvents(H: THandle; Count: PDWORD):
  LongBool; stdcall;
  external 'kernel32.dll' name 'GetNumberOfConsoleInputEvents';

{ _get_console_type: r for the keyboard, w for the screen, else a zero }
function ConsoleTypeOf(H: THandle): AnsiChar;
var
  Mode, Count: DWORD;
begin
  if H = INVALID_HANDLE_VALUE then
    Exit(#0);
  Mode := 0;
  Count := 0;
  if not PI_GetConsoleMode(H, @Mode) then
    Exit(#0);
  { only the keyboard has events }
  if PI_GetNumberOfConsoleInputEvents(H, @Count) then
    Result := 'r'
  else
    Result := 'w';
end;

{ _PyIO_get_console_type for a name; x stands for both }
function ConsoleTypeOfName(const Name: string): AnsiChar;

  function Known(const S: string): AnsiChar;
  begin
    case UpperCase(S) of
      'CONIN$': Result := 'r';
      'CONOUT$': Result := 'w';
      'CON': Result := 'x';
    else
      Result := #0;
    end;
  end;

var
  W, Full: UnicodeString;
  Rest: PWideChar;
  Len: DWORD;
  S: string;
begin
  Result := Known(Name);
  if Result <> #0 then
    Exit;
  { Windows knows other spellings, such as C:\CON }
  W := UTF8Decode(Name);
  Full := '';
  SetLength(Full, MAX_PATH);
  Rest := nil;
  Len := Windows.GetFullPathNameW(PWideChar(W), MAX_PATH, PWideChar(Full),
    Rest);
  if Len > MAX_PATH then
  begin
    SetLength(Full, Len);
    Len := Windows.GetFullPathNameW(PWideChar(W), Len, PWideChar(Full),
      Rest);
  end;
  if Len = 0 then
    Exit;
  SetLength(Full, Len);
  S := UTF8Encode(Full);
  { without the start that means a device }
  if (Copy(S, 1, 4) = '\\.\') or (Copy(S, 1, 4) = '\\?\') then
    Delete(S, 1, 4);
  Result := Known(S);
end;

{ _find_last_utf8_boundary: without an incomplete character at the end }
function LastUtf8Boundary(Buf: PByte; Len: Integer): Integer;
var
  Count, Need: Integer;
  C: Byte;
begin
  for Count := 1 to Min(3, Len) do
  begin
    C := Buf[Len - Count];
    { no starting byte }
    if C < $80 then
      Exit(Len);
    if C >= $C0 then
    begin
      if C < $E0 then
        Need := 2
      else if C < $F0 then
        Need := 3
      else if C < $F8 then
        Need := 4
      else
        Need := 0;
      if Count < Need then
        Exit(Len - Count);
      { complete or invalid }
      Exit(Len);
    end;
  end;
  Result := Len;
end;

function WideCount(Buf: PByte; Len: Integer): Integer;
begin
  Result := Windows.MultiByteToWideChar(CP_UTF8, 0, PAnsiChar(Buf), Len,
    nil, 0);
end;

{ _wchar_to_utf8_count: how many bytes stand for the first N characters }
function WideToUtf8Count(S: PByte; Len, N: Integer): Integer;
var
  Mid, I, Wide: Integer;
begin
  Result := 0;
  while True do
  begin
    Mid := 0;
    for I := Len div 2 to Len do
    begin
      Mid := LastUtf8Boundary(S, I);
      { the middle can split the first character }
      if Mid <> 0 then
        Break;
    end;
    if Mid = Len then
      Exit(Result + Len);
    if Mid = 0 then
      Mid := Max(Len - 1, 1);
    Wide := WideCount(S, Mid);
    if Wide <= N then
    begin
      Inc(S, Mid);
      Inc(Result, Mid);
      Dec(Len, Mid);
      Dec(N, Wide);
    end
    else if Mid >= Len then
      { a wrong byte that was not written; CPython would not end here }
      Exit
    else
      Len := Mid;
  end;
end;

{ read_console_w }
function ReadConsoleText(H: THandle; MaxLen: DWORD): UnicodeString;
var
  Off, Done, N, Len, E: DWORD;
  Last: Word;
begin
  Result := '';
  SetLength(Result, MaxLen);
  Off := 0;
  Done := 0;
  E := 0;
  while Off < MaxLen do
  begin
    N := High(DWORD);
    Len := Min(Int64(MaxLen) - Off, BUFSIZ);
    Windows.SetLastError(0);
    if not PI_ReadConsoleW(H, @Result[Off + 1], Len, @N, nil) then
    begin
      E := Windows.GetLastError;
      Break;
    end;
    if N = High(DWORD) then
    begin
      E := Windows.GetLastError;
      if E = ERROR_OPERATION_ABORTED then
        Break;
      N := 0;
    end;
    if N = 0 then
    begin
      E := Windows.GetLastError;
      if E <> ERROR_OPERATION_ABORTED then
        Break;
      E := 0;
      { Ctrl-C: let the handler run }
      Sleep(100);
    end;
    Inc(Done, N);
    { less than there is room for: a second time would block }
    if N < Len then
      Break;
    if Result[Done] = #10 then
      Break;
    { half a character at the end: read the other half as well }
    Last := Word(Result[Done]);
    if (Off + BUFSIZ >= MaxLen) and (Last >= HIGH_FIRST) and
      (Last <= HIGH_LAST) then
    begin
      Inc(MaxLen);
      SetLength(Result, MaxLen);
      Inc(Off, N);
      Continue;
    end;
    Inc(Off, BUFSIZ);
  end;
  if E <> 0 then
    raise PyErrors.PyWindowsError(Integer(E));
  SetLength(Result, Done);
  { Ctrl-Z at the start of a line is the end }
  if (Done > 0) and (Result[1] = #26) then
    Result := '';
end;

{ WideCharToMultiByte with CP_UTF8 }
function WideToBytes(const W: UnicodeString): TByteArray;
var
  N: Integer;
begin
  Result := nil;
  if W = '' then
    Exit;
  N := Windows.WideCharToMultiByte(CP_UTF8, 0, PWideChar(W), Length(W), nil,
    0, nil, nil);
  if N > 0 then
  begin
    SetLength(Result, N);
    N := Windows.WideCharToMultiByte(CP_UTF8, 0, PWideChar(W), Length(W),
      PAnsiChar(@Result[0]), N, nil, nil);
  end;
  if N = 0 then
    raise PyErrors.PyWindowsError(Integer(Windows.GetLastError));
end;

constructor TWindowsConsoleIO.Create(const FileName: string;
  const AMode: string; ACloseFd: Boolean);
begin
  inherited Create;
  FFd := -1;
  Init(FileName, StringX.PythonReprStr(FileName), True, -1, AMode, ACloseFd);
end;

constructor TWindowsConsoleIO.CreateFd(Fd: PtrInt; const AMode: string);
begin
  inherited Create;
  FFd := -1;
  if Fd < 0 then
    raise EPyValueError.Create('negative file descriptor');
  Init(IntToStr(Fd), IntToStr(Fd), False, Fd, AMode, False);
end;

procedure TWindowsConsoleIO.Init(const AName, ANameRepr: string;
  ByName: Boolean; Fd: PtrInt; const AMode: string; ACloseFd: Boolean);
var
  I: Integer;
  Kind: AnsiChar;
  Rwa: Boolean;
  W: UnicodeString;
  H: THandle;
  Access, E: DWORD;

  procedure BadMode;
  begin
    raise EPyValueError.Create(
      'Must have exactly one of read or write mode');
  end;

begin
  Kind := #0;
  Rwa := False;
  if ByName then
  begin
    if Pos(#0, AName) > 0 then
      raise EPyValueError.Create('embedded null character');
    Kind := ConsoleTypeOfName(AName);
  end;
  for I := 1 to Length(AMode) do
    case AMode[I] of
      { these mean nothing here }
      '+', 'a', 'b', 'x':
        ;
      'r', 'w':
        begin
          if Rwa then
            BadMode;
          Rwa := True;
          FReadable := AMode[I] = 'r';
          FWritable := not FReadable;
          { the name CON is both }
          if Kind = 'x' then
            Kind := AMode[I];
        end;
    else
      raise EPyValueError.Create('invalid mode: ' + AMode);
    end;
  if not Rwa then
    BadMode;
  if not ByName then
  begin
    H := OsHandle(Fd);
    FFd := Fd;
  end
  else
  begin
    if not ACloseFd then
      raise EPyValueError.Create('Cannot use closefd=False with file name');
    FCloseFd := True;
    W := UTF8Decode(AName);
    { the state of the console can be read and written, so ask for both }
    H := Windows.CreateFileW(PWideChar(W), GENERIC_READ or GENERIC_WRITE,
      FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
    if H = INVALID_HANDLE_VALUE then
    begin
      Access := GENERIC_READ;
      if FWritable then
        Access := GENERIC_WRITE;
      H := Windows.CreateFileW(PWideChar(W), Access,
        FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
    end;
    if H = INVALID_HANDLE_VALUE then
    begin
      E := Windows.GetLastError;
      raise PyErrors.PyWindowsError(Integer(E), ANameRepr);
    end;
    FFd := PtrInt(H);
  end;
  try
    if Kind = #0 then
      Kind := ConsoleTypeOf(H);
    if FWritable and (Kind <> 'w') then
      raise EPyValueError.Create(
        'Cannot open console input buffer for writing');
    if FReadable and (Kind <> 'r') then
      raise EPyValueError.Create(
        'Cannot open console output buffer for reading');
  except
    InternalClose;
    raise;
  end;
  FBlkSize := DEFAULT_BUFFER_SIZE;
  FHasName := True;
  FName := AName;
  FNameRepr := ANameRepr;
end;

procedure TWindowsConsoleIO.InternalClose;
var
  Err: Integer;
begin
  { errors are ignored }
  if (FFd >= 0) and FCloseFd then
    OsClose(FFd, Err);
  FFd := -1;
end;

procedure TWindowsConsoleIO.Close;
begin
  try
    inherited Close;
  finally
    InternalClose;
  end;
end;

procedure TWindowsConsoleIO.ErrClosed;
begin
  if FFd < 0 then
    raise EPyValueError.Create('I/O operation on closed file');
end;

function TWindowsConsoleIO.GetClosed: Boolean;
begin
  Result := FFd < 0;
end;

function TWindowsConsoleIO.PyClass: string;
begin
  Result := '_io._WindowsConsoleIO';
end;

function TWindowsConsoleIO.TryName(out AName, ARepr: string): Boolean;
begin
  AName := FName;
  ARepr := FNameRepr;
  Result := FHasName;
end;

procedure TWindowsConsoleIO.SetName(const AName: string);
begin
  FHasName := True;
  FName := AName;
  FNameRepr := StringX.PythonReprStr(AName);
end;

function TWindowsConsoleIO.TryMode(out AMode: string): Boolean;
begin
  if FReadable then
    AMode := 'rb'
  else
    AMode := 'wb';
  Result := True;
end;

function TWindowsConsoleIO.Repr: string;
const
  BoolText: array[Boolean] of string = ('False', 'True');
begin
  if FFd < 0 then
    Exit('<_io._WindowsConsoleIO [closed]>');
  Result := '<_io._WindowsConsoleIO mode=''' + Mode + ''' closefd=' +
    BoolText[FCloseFd] + '>';
end;

function TWindowsConsoleIO.Fileno: PtrInt;
begin
  ErrClosed;
  Result := FFd;
end;

function TWindowsConsoleIO.Readable: Boolean;
begin
  ErrClosed;
  Result := FReadable;
end;

function TWindowsConsoleIO.Writable: Boolean;
begin
  ErrClosed;
  Result := FWritable;
end;

function TWindowsConsoleIO.IsATTY: Boolean;
begin
  ErrClosed;
  Result := True;
end;

{ _buflen: a zero byte ends what is kept }
function TWindowsConsoleIO.BufLen: Integer;
begin
  Result := 0;
  while (Result < Length(FBuf)) and (FBuf[Result] <> 0) do
    Inc(Result);
end;

function TWindowsConsoleIO.CopyFromBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  I: Integer;
begin
  Result := 0;
  while (FBuf[0] <> 0) and (Result < Count) do
  begin
    Buf[Result] := FBuf[0];
    Inc(Result);
    for I := 1 to High(FBuf) do
      FBuf[I - 1] := FBuf[I];
    FBuf[High(FBuf)] := 0;
  end;
end;

function TWindowsConsoleIO.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  WLen: SizeInt;
  Data: TByteArray;
begin
  ErrClosed;
  if not FReadable then
    Unsupported('Console buffer does not support reading');
  if Count = 0 then
    Exit(0);
  if Count > BUFMAX then
    raise EPyValueError.CreateFmt('cannot read more than %d bytes',
      [BUFMAX]);
  { a character can need 4 bytes; for smaller reads one is kept }
  WLen := Count div 4;
  if WLen = 0 then
    WLen := 1;
  Result := CopyFromBuf(Buf, Count);
  if Result > 0 then
  begin
    Inc(Buf, Result);
    Dec(Count, Result);
    Dec(WLen);
  end;
  if (Count = Result) or (WLen = 0) then
    Exit;
  Data := WideToBytes(ReadConsoleText(OsHandle(FFd), DWORD(WLen)));
  if Data = nil then
    Exit;
  if Count < 4 then
  begin
    FillChar(FBuf, SizeOf(FBuf), 0);
    Move(Data[0], FBuf, Min(Length(Data), SizeOf(FBuf)));
    Inc(Result, CopyFromBuf(Buf, Count));
  end
  else
  begin
    { cannot happen: there is room for 4 bytes for each character }
    if Length(Data) > Count then
      raise PyErrors.PyWindowsError(ERROR_INSUFFICIENT_BUFFER);
    Move(Data[0], Buf^, Length(Data));
    Inc(Result, Length(Data));
  end;
end;

function TWindowsConsoleIO.TryReadAll(out Data: TByteArray): Boolean;
var
  All, Part: UnicodeString;
  Room, Kept: Integer;
  Bytes: TByteArray;
begin
  Data := nil;
  Result := True;
  ErrClosed;
  All := '';
  Room := BUFSIZ;
  while True do
  begin
    if Length(All) >= Room then
    begin
      { new_buffersize }
      if Length(All) > 65536 then
        Room := Length(All) + Max(Length(All) shr 3, SMALLCHUNK)
      else
        Room := Length(All) + Max(256 + Length(All), SMALLCHUNK);
      if Room > BUFMAX then
        Break;
    end;
    Part := ReadConsoleText(OsHandle(FFd), DWORD(Room - Length(All)));
    { nothing: the end }
    if Part = '' then
      Break;
    All := All + Part;
  end;
  Bytes := WideToBytes(All);
  { what an earlier read left comes first }
  Kept := BufLen;
  SetLength(Data, Kept + Length(Bytes));
  if Kept > 0 then
    CopyFromBuf(@Data[0], Kept);
  if Length(Bytes) > 0 then
    Move(Bytes[0], Data[Kept], Length(Bytes));
end;

function TWindowsConsoleIO.TryRead(Size: Int64; out Data: TByteArray):
  Boolean;
begin
  Data := nil;
  Result := True;
  ErrClosed;
  if not FReadable then
    Unsupported('Console buffer does not support reading');
  if Size < 0 then
    Exit(TryReadAll(Data));
  if Size > BUFMAX then
    raise EPyValueError.CreateFmt('cannot read more than %d bytes',
      [BUFMAX]);
  SetLength(Data, Size);
  SetLength(Data, ReadInto(PByte(Data), Size));
end;

function TWindowsConsoleIO.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
const
  { half of the 32 kilobytes that the console takes at once }
  MAX_WIDE = 32766 div 2;
var
  Len, Wide: Integer;
  Done: DWORD;
  W: UnicodeString;
begin
  ErrClosed;
  if not FWritable then
    Unsupported('Console buffer does not support writing');
  if Count = 0 then
    Exit(0);
  { at most three bytes make one unit of UTF-16 }
  Len := Min(Count, MAX_WIDE * 3);
  while True do
  begin
    Len := LastUtf8Boundary(Buf, Len);
    Wide := 0;
    if Len > 0 then
      Wide := WideCount(Buf, Len);
    if Wide <= MAX_WIDE then
      Break;
    Len := Len div 2;
  end;
  if Wide = 0 then
    Exit(0);
  W := '';
  SetLength(W, Wide);
  Wide := Windows.MultiByteToWideChar(CP_UTF8, 0, PAnsiChar(Buf), Len,
    PWideChar(W), Wide);
  Done := 0;
  if (Wide = 0) or not PI_WriteConsoleW(OsHandle(FFd), PWideChar(W),
    DWORD(Wide), @Done, nil) then
    raise PyErrors.PyWindowsError(Integer(Windows.GetLastError));
  { fewer characters than expected: count their bytes }
  if Done < DWORD(Wide) then
    Len := WideToUtf8Count(Buf, Len, Integer(Done));
  Result := Len;
end;
{$ENDIF}

{ ---- a TStream as a raw stream ---- }

constructor TStreamRawIO.Create(AStream: TStream; AOwnsStream: Boolean;
  ACanRead: Boolean; ACanWrite: Boolean; ACanSeek: Boolean);
begin
  inherited Create;
  FStream := AStream;
  FOwnsStream := AOwnsStream;
  FCanRead := ACanRead;
  FCanWrite := ACanWrite;
  FCanSeek := ACanSeek;
end;

destructor TStreamRawIO.Destroy;
begin
  { only one that belongs to this object }
  if FOwnsStream then
    FStream.Free;
  inherited Destroy;
end;

function TStreamRawIO.Seekable: Boolean;
begin
  CheckClosed;
  Result := FCanSeek;
end;

function TStreamRawIO.Readable: Boolean;
begin
  CheckClosed;
  Result := FCanRead;
end;

function TStreamRawIO.Writable: Boolean;
begin
  CheckClosed;
  Result := FCanWrite;
end;

function TStreamRawIO.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  CheckClosed;
  CheckSeekable;
  Result := 0;
  case Whence of
    0: Result := FStream.Seek(Offset, soBeginning);
    1: Result := FStream.Seek(Offset, soCurrent);
    2: Result := FStream.Seek(Offset, soEnd);
  else
    raise EPyValueError.CreateFmt(
      'invalid whence (%d, should be 0, 1 or 2)', [Whence]);
  { 0, 1 and 2 mean the same in Python }
  end;
end;

function TStreamRawIO.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
var
  Old: Int64;
begin
  CheckClosed;
  CheckWritable;
  Old := FStream.Position;
  if not HasSize then
    Size := Old;
  FStream.Size := Size;
  FStream.Position := Old;
  Result := Size;
end;

function TStreamRawIO.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckClosed;
  CheckReadable;
  { a TStream counts with 32 bits }
  if Count > High(LongInt) then
    Count := High(LongInt);
  if Count = 0 then
    Exit(0);
  Result := FStream.Read(Buf^, LongInt(Count));
  if Result < 0 then
    raise PyOSError(PY_EIO);
end;

function TStreamRawIO.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  CheckClosed;
  CheckWritable;
  if Count > High(LongInt) then
    Count := High(LongInt);
  if Count = 0 then
    Exit(0);
  Result := FStream.Write(Buf^, LongInt(Count));
  if Result <= 0 then
    raise PyOSError(PY_EIO);
end;

{ ---- BufferedIOBase ---- }

function TBufferedIOBase.PyClass: string;
begin
  Result := '_io._BufferedIOBase';
end;

function TBufferedIOBase.HasRead1: Boolean;
begin
  Result := True;
end;

function TBufferedIOBase.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := nil;
  Result := False;
  Unsupported('read');
end;

function TBufferedIOBase.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Data := nil;
  Result := False;
  Unsupported('read1');
end;

function TBufferedIOBase.ReadIntoGeneric(Buf: PByte; Count: SizeInt;
  One: Boolean): SizeInt;
var
  Data: TByteArray;
  Got: Boolean;
begin
  if One then
    Got := TryRead1(Count, Data)
  else
    Got := TryRead(Count, Data);
  if not Got then
    { None is no answer here }
    raise EPyTypeError.Create('read() should return bytes');
  if Length(Data) > Count then
    raise EPyValueError.CreateFmt('read() returned too much data: ' +
      '%d bytes requested, %d returned', [Count, Length(Data)]);
  if Data <> nil then
    Move(Data[0], Buf^, Length(Data));
  Result := Length(Data);
end;

function TBufferedIOBase.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := ReadIntoGeneric(Buf, Count, False);
end;

function TBufferedIOBase.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := ReadIntoGeneric(Buf, Count, True);
end;

function TBufferedIOBase.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := 0;
  Unsupported('write');
end;

function TBufferedIOBase.Detach: TBinaryIOBase;
begin
  Result := nil;
  Unsupported('detach');
end;

{ ---- BytesIO ---- }

constructor TBytesIOView.Create(ASource: TBytesIO);
begin
  inherited Create;
  FSource := ASource;
  { as long as a view lives, the buffer must stay }
  Inc(FSource.FExports);
end;

destructor TBytesIOView.Destroy;
begin
  if Assigned(FSource) then
    Dec(FSource.FExports);
  inherited Destroy;
end;

function TBytesIOView.GetData: PByte;
begin
  Result := PByte(FSource.FBuf);
end;

function TBytesIOView.GetSize: SizeInt;
begin
  Result := FSource.FSize;
end;

constructor TBytesIO.Create;
begin
  inherited Create;
end;

constructor TBytesIO.Create(const Initial: TByteArray);
begin
  inherited Create;
  { a copy, so later changes of Initial do not count }
  FBuf := Copy(Initial);
  FSize := Length(Initial);
end;

function TBytesIO.PyClass: string;
begin
  Result := '_io.BytesIO';
end;

procedure TBytesIO.NeedOpen;
begin
  if FClosed then
    raise EPyValueError.Create('I/O operation on closed file.');
end;

procedure TBytesIO.CheckExports;
begin
  if FExports > 0 then
    raise EPyBufferError.Create(
      'Existing exports of data: object cannot be re-sized');
end;

function TBytesIO.GetClosed: Boolean;
begin
  Result := FClosed;
end;

function TBytesIO.ScanEol(Len: Int64): Int64;
var
  MaxLen: Int64;
  I: SizeInt;
begin
  { behind the end there is nothing }
  if FPos >= FSize then
    Exit(0);
  MaxLen := FSize - FPos;
  if (Len < 0) or (Len > MaxLen) then
    Len := MaxLen;
  if Len > 0 then
  begin
    { the line end belongs to the line }
    I := IndexByte(FBuf[FPos], Len, 10);
    if I >= 0 then
      Len := I + 1;
  end;
  Result := Len;
end;

procedure TBytesIO.ResizeBuffer(Size: Int64);
var
  Alloc: Int64;
begin
  Alloc := Length(FBuf);
  { much too large, so give most of it back }
  if Size < Alloc div 2 then
    Alloc := Size + 1
  { still fits }
  else if Size < Alloc then
    Exit
  { a bit more than needed, as more will come }
  else if Size <= Alloc + Alloc div 8 then
    Alloc := Size + (Size shr 3) + 6
  else
    Alloc := Size + 1;
  SetLength(FBuf, Alloc);
end;

function TBytesIO.ReadBytes(Size: Int64): TByteArray;
begin
  Result := nil;
  if Size > 0 then
    { Copy gives a new array }
    Result := Copy(FBuf, FPos, Size);
  Inc(FPos, Size);
end;

function TBytesIO.GetValue: TByteArray;
begin
  NeedOpen;
  Result := Copy(FBuf, 0, FSize);
end;

function TBytesIO.GetBuffer: TBytesIOView;
begin
  NeedOpen;
  Result := TBytesIOView.Create(Self);
end;

procedure TBytesIO.Flush;
begin
  NeedOpen;
end;

procedure TBytesIO.Close;
begin
  CheckExports;
  FBuf := nil;
  FClosed := True;
end;

function TBytesIO.Seekable: Boolean;
begin
  NeedOpen;
  Result := True;
end;

function TBytesIO.Readable: Boolean;
begin
  NeedOpen;
  Result := True;
end;

function TBytesIO.Writable: Boolean;
begin
  NeedOpen;
  Result := True;
end;

function TBytesIO.IsATTY: Boolean;
begin
  NeedOpen;
  Result := False;
end;

function TBytesIO.Tell: Int64;
begin
  NeedOpen;
  Result := FPos;
end;

function TBytesIO.TryRead(Size: Int64; out Data: TByteArray): Boolean;
var
  N: Int64;
begin
  Data := nil;
  NeedOpen;
  { the place can be behind the end }
  N := FSize - FPos;
  if (Size < 0) or (Size > N) then
  begin
    Size := N;
    if Size < 0 then
      Size := 0;
  end;
  Data := ReadBytes(Size);
  Result := True;
end;

function TBytesIO.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := TryRead(Size, Data);
end;

function TBytesIO.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
var
  N: Int64;
begin
  NeedOpen;
  N := FSize - FPos;
  { give only what is there }
  if Count > N then
  begin
    Count := N;
    if Count < 0 then
      Count := 0;
  end;
  if Count > 0 then
    Move(FBuf[FPos], Buf^, Count);
  Inc(FPos, Count);
  Result := Count;
end;

function TBytesIO.ReadLine(Limit: Int64): TByteArray;
begin
  NeedOpen;
  Result := ReadBytes(ScanEol(Limit));
end;

function TBytesIO.NextLine(out Line: TByteArray): Boolean;
var
  N: Int64;
begin
  Line := nil;
  NeedOpen;
  N := ScanEol(-1);
  Result := N > 0;
  { a line has at least its line end }
  if Result then
    Line := ReadBytes(N);
end;

function TBytesIO.ReadLines(Hint: Int64): TBytesList;
var
  N, Size: Int64;
  Count: SizeInt;
begin
  Result := nil;
  NeedOpen;
  Size := 0;
  Count := 0;
  repeat
    N := ScanEol(-1);
    if N = 0 then
      Break;
    { grow in large steps, which is faster }
    if Count = Length(Result) then
      SetLength(Result, 2 * Count + 8);
    Result[Count] := ReadBytes(N);
    Inc(Count);
    Inc(Size, N);
  { enough was read }
  until (Hint > 0) and (Size >= Hint);
  SetLength(Result, Count);
end;

function TBytesIO.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  NeedOpen;
  CheckExports;
  if not HasSize then
    Size := FPos;
  if Size < 0 then
    raise EPyValueError.CreateFmt('negative size value %d', [Size]);
  if Size < FSize then
  begin
    { the place stays where it is, as in Python }
    FSize := Size;
    ResizeBuffer(Size);
  end;
  Result := Size;
end;

function TBytesIO.Seek(Offset: Int64; Whence: Integer): Int64;
var
  Base: Int64;
begin
  NeedOpen;
  Base := 0;
  if (Offset < 0) and (Whence = 0) then
    raise EPyValueError.CreateFmt('negative seek value %d', [Offset]);
  if Whence = 1 then
    Base := FPos
  else if Whence = 2 then
    Base := FSize
  else if Whence <> 0 then
    raise EPyValueError.CreateFmt(
      'invalid whence (%d, should be 0, 1 or 2)', [Whence]);
  { the sum would be too large }
  if Offset > High(Int64) - Base then
    raise EPyOverflowError.Create('new position too large');
  Offset := Offset + Base;
  if Offset < 0 then
    Offset := 0;
  FPos := Offset;
  Result := FPos;
end;

function TBytesIO.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
var
  EndPos: Int64;
begin
  NeedOpen;
  CheckExports;
  Result := Count;
  if Count = 0 then
    Exit;
  { the sum would be too large }
  if FPos > High(SizeInt) - Count - 16 then
    raise EPyOverflowError.Create('new buffer size too large');
  EndPos := FPos + Count;
  if EndPos > Length(FBuf) then
    ResizeBuffer(EndPos);
  { the gap behind the old end is filled with zeros }
  if FPos > FSize then
    FillChar(FBuf[FSize], FPos - FSize, 0);
  Move(Buf^, FBuf[FPos], Count);
  FPos := EndPos;
  if FSize < EndPos then
    FSize := EndPos;
end;

procedure TBytesIO.WriteLines(const Lines: array of TByteArray);
var
  I: Integer;
begin
  NeedOpen;
  for I := 0 to High(Lines) do
    Write(Lines[I]);
end;

{ ---- the buffered classes ---- }

{ ENTER_BUFFERED }
procedure TBufferedBase.Enter;
begin
  { the same thread again would wait for itself }
  if FOwner = GetCurrentThreadId then
    raise EPyRuntimeError.Create('reentrant call inside ' + Repr);
  EnterCriticalSection(FLock);
  FOwner := GetCurrentThreadId;
end;

procedure TBufferedBase.Leave;
{ first the owner, as others can come in at once }
begin
  FOwner := TThreadID(0);
  LeaveCriticalSection(FLock);
end;

procedure TBufferedBase.CheckInitialized;
begin
  if FOk then
    Exit;
  { why it cannot be used }
  if FDetached then
    raise EPyValueError.Create('raw stream has been detached')
  else
    raise EPyValueError.Create('I/O operation on uninitialized object');
end;

function TBufferedBase.IsClosed: Boolean;
begin
  Result := (FBuffer = nil) or FRaw.Closed;
end;

{ CHECK_CLOSED: what is still in the read buffer can be read }
procedure TBufferedBase.CheckNotClosed(const Msg: string);
begin
  { no data left either }
  if IsClosed and (ReadAhead = 0) then
    raise EPyValueError.Create(Msg);
end;

function TBufferedBase.ValidReadBuffer: Boolean;
begin
  { -1 stands for: nothing in it }
  Result := FCanRead and (FReadEnd <> -1);
end;

function TBufferedBase.ValidWriteBuffer: Boolean;
begin
  Result := FCanWrite and (FWriteEnd <> -1);
end;

procedure TBufferedBase.AdjustPosition(NewPos: Int64);
begin
  FPos := NewPos;
  { what was written is good for reading too }
  if ValidReadBuffer and (FReadEnd < FPos) then
    FReadEnd := FPos;
end;

function TBufferedBase.ReadAhead: Int64;
begin
  if ValidReadBuffer then
    { what was read, but not given out yet }
    Result := FReadEnd - FPos
  else
    Result := 0;
end;

function TBufferedBase.RawOffset: Int64;
begin
  if (ValidReadBuffer or ValidWriteBuffer) and (FRawPos >= 0) then
    { the raw stream is this much further than the reader }
    Result := FRawPos - FPos
  else
    Result := 0;
end;

function TBufferedBase.RawTell: Int64;
begin
  Result := FRaw.Tell;
  if Result < 0 then
    raise EPyOSError.CreateFmt('Raw stream returned invalid position %d',
      [Result]);
  FAbsPos := Result;
end;

function TBufferedBase.RawSeek(Target: Int64; Whence: Integer): Int64;
begin
  Result := FRaw.Seek(Target, Whence);
  if Result < 0 then
    raise EPyOSError.CreateFmt('Raw stream returned invalid position %d',
      [Result]);
  FAbsPos := Result;
end;

procedure TBufferedBase.InitBuffer(ARaw: TBinaryIOBase; Size: Int64);
var
  N: Int64;
begin
  FRaw := ARaw;
  FBufferSize := Size;
  if Size <= 0 then
    raise EPyValueError.Create('buffer size must be strictly positive');
  FBuffer := GetMem(Size);
  InitCriticalSection(FLock);
  FHasLock := True;
  { is the size a power of 2 }
  N := Size - 1;
  while (N and 1) <> 0 do
    N := N shr 1;
  { then a mask can replace the division }
  if N = 0 then
    FBufferMask := Size - 1;
  try
    RawTell;
  except
    on E: Exception do
      { some streams have no place }
      FAbsPos := -1;
  end;
end;

destructor TBufferedBase.Destroy;
begin
  if FBuffer <> nil then
    FreeMem(FBuffer);
  FBuffer := nil;
  if FHasLock then
    DoneCriticalSection(FLock);
  { only one that this object got for good }
  if FOk and FOwnsRaw then
    FRaw.Free;
  FRaw := nil;
  inherited Destroy;
end;

function TBufferedBase.GetClosed: Boolean;
begin
  CheckInitialized;
  Result := FRaw.Closed;
end;

{ Close, Detach and the like call the virtual Flush, as C does }
procedure TBufferedBase.Close;
var
  Saved: TObject;
begin
  CheckInitialized;
  Enter;
  try
    { closed already }
    if FRaw.Closed then
      Exit;
  finally
    Leave;
  end;
  { flush() will most probably take the lock again }
  Saved := nil;
  try
    Flush;
  except
    { keep the error, as the file must be closed all the same }
    Saved := TObject(AcquireExceptionObject);
  end;
  try
    Enter;
    try
      try
        FRaw.Close;
      finally
        if FBuffer <> nil then
          FreeMem(FBuffer);
        FBuffer := nil;
        FReadEnd := 0;
        FPos := 0;
      end;
    finally
      Leave;
    end;
  except
    { the newer error counts }
    Saved.Free;
    raise;
  end;
  { now the first one can go out }
  if Saved <> nil then
    raise Saved;
end;

function TBufferedBase.Detach: TBinaryIOBase;
begin
  CheckInitialized;
  Flush;
  Result := FRaw;
  { the caller has it now, so do not free it }
  FRaw := nil;
  FDetached := True;
  FOk := False;
end;

function TBufferedBase.Seekable: Boolean;
begin
  CheckInitialized;
  Result := FRaw.Seekable;
end;

function TBufferedBase.Fileno: PtrInt;
begin
  CheckInitialized;
  Result := FRaw.Fileno;
end;

function TBufferedBase.IsATTY: Boolean;
begin
  CheckInitialized;
  Result := FRaw.IsATTY;
end;

function TBufferedBase.TryName(out AName, ARepr: string): Boolean;
begin
  AName := '';
  ARepr := '';
  CheckInitialized;
  Result := FRaw.TryName(AName, ARepr);
  if not Result then
    FRaw.NoAttribute('name');
end;

function TBufferedBase.TryMode(out AMode: string): Boolean;
begin
  AMode := '';
  CheckInitialized;
  Result := FRaw.TryMode(AMode);
  if not Result then
    FRaw.NoAttribute('mode');
end;

function TBufferedBase.Repr: string;
var
  N, R: string;
  Found: Boolean;
begin
  Found := False;
  { a broken object still has a text }
  if FOk then
    try
      Found := TryName(N, R);
    except
      on E: EPyAttributeError do
        ;
      on E: EPyValueError do
        ;
    end;
  if Found then
    Result := '<' + PyClass + ' name=' + R + '>'
  else
    Result := '<' + PyClass + '>';
end;

procedure TBufferedBase.ReaderResetBuf;
begin
  FReadEnd := -1;
end;

procedure TBufferedBase.WriterResetBuf;
begin
  FWritePos := 0;
  FWriteEnd := -1;
end;

{ _bufferedreader_raw_read: -2 for None }
function TBufferedBase.RawRead(Buf: PByte; Len: Int64): Int64;
var
  Again: Boolean;
begin
  Result := 0;
  repeat
    Again := False;
    try
      { straight into the memory }
      Result := FRaw.ReadInto(Buf, Len);
    except
      on E: Exception do
        if TrapEintr(E) then
          Again := True
        else
          raise;
    end;
  until not Again;
  { nothing there at the moment }
  if Result = IONone then
    Exit(-2);
  if (Result < 0) or (Result > Len) then
    raise EPyOSError.CreateFmt('raw readinto() returned invalid length ' +
      '%d (should have been between 0 and %d)', [Result, Len]);
  { only if the place is known }
  if (Result > 0) and (FAbsPos <> -1) then
    Inc(FAbsPos, Result);
end;

function TBufferedBase.RawWrite(Buf: PByte; Len: Int64;
  out Err: Integer): Int64;
var
  Again: Boolean;
begin
  Err := 0;
  Result := 0;
  repeat
    Again := False;
    try
      Result := FRaw.WriteBuf(Buf, Len);
    except
      on E: Exception do
        if TrapEintr(E) then
          Again := True
        else
          raise;
    end;
  until not Again;
  if Result = IONone then
  begin
    Err := FRaw.NoneErrno;
    Exit(-2);
  end;
  if (Result < 0) or (Result > Len) then
    raise EPyOSError.CreateFmt('raw write() returned invalid length ' +
      '%d (should have been between 0 and %d)', [Result, Len]);
  if (Result > 0) and (FAbsPos <> -1) then
    Inc(FAbsPos, Result);
end;

function TBufferedBase.FillBuffer: Int64;
var
  Start: Int64;
begin
  { behind what is there, or from the start }
  if ValidReadBuffer then
    Start := FReadEnd
  else
    Start := 0;
  Result := RawRead(FBuffer + Start, FBufferSize - Start);
  { the end, or nothing at the moment }
  if Result <= 0 then
    Exit;
  FReadEnd := Start + Result;
  FRawPos := Start + Result;
end;

procedure TBufferedBase.FlushWriter;
var
  N, Rewind: Int64;
  Err: Integer;
begin
  { only when something was not written yet }
  if ValidWriteBuffer and (FWritePos <> FWriteEnd) then
  begin
    { first, rewind }
    Rewind := RawOffset + (FPos - FWritePos);
    if Rewind <> 0 then
    begin
      RawSeek(-Rewind, 1);
      Dec(FRawPos, Rewind);
    end;
    while FWritePos < FWriteEnd do
    begin
      N := RawWrite(FBuffer + FWritePos, FWriteEnd - FWritePos, Err);
      { it would have to wait }
      if N = -2 then
        RaiseBlocking(Err, 'write could not complete without blocking', 0);
      Inc(FWritePos, N);
      FRawPos := FWritePos;
    end;
  end;
  { so that RawOffset is 0 after a flush without a read buffer }
  WriterResetBuf;
end;

procedure TBufferedBase.FlushAndRewind;
begin
  FlushWriter;
  if FCanRead then
    { put the raw stream where the logical position is }
    try
      RawSeek(-RawOffset, 1);
    finally
      ReaderResetBuf;
    end;
end;

procedure TBufferedBase.BufferedFlush;
begin
  CheckInitialized;
  CheckNotClosed('flush of closed file');
  Enter;
  try
    FlushAndRewind;
  finally
    Leave;
  end;
end;

function TBufferedBase.ReadAllUnlocked(out Data: TByteArray): Boolean;
var
  Size: Int64;
  Rest: TByteArray;
  Got: Boolean;
begin
  Data := nil;
  { first what the buffer holds }
  { what was read before comes first }
  Size := ReadAhead;
  if Size > 0 then
  begin
    Data := CopyBytes(FBuffer + FPos, Size);
    Inc(FPos, Size);
  end;
  { all that was written must go out before reading }
  if FCanWrite then
    FlushAndRewind;
  ReaderResetBuf;
  if FRaw.HasReadAll then
  begin
    Got := FRaw.TryReadAll(Rest);
    if Got then
      { behind what the buffer had }
      AppendBytes(Data, Rest);
    Exit(Got or (Size > 0));
  end;
  while True do
  begin
    Got := FRaw.TryRead(-1, Rest);
    { the end, or nothing at the moment }
    if not Got or (Rest = nil) then
      Exit(Got or (Size > 0));
    AppendBytes(Data, Rest);
    Inc(Size, Length(Rest));
    if FAbsPos <> -1 then
      Inc(FAbsPos, Length(Rest));
  end;
end;

{ False if the buffer does not hold N bytes }
function TBufferedBase.ReadFast(N: Int64; out Data: TByteArray): Boolean;
begin
  Data := nil;
  { all of it is there, so no lock is needed }
  Result := N <= ReadAhead;
  if Result then
  begin
    Data := CopyBytes(FBuffer + FPos, N);
    Inc(FPos, N);
  end;
end;

function TBufferedBase.ReadGeneric(N: Int64; out Data: TByteArray): Boolean;
var
  Size, Remaining, Written, R: Int64;
begin
  Data := nil;
  Size := ReadAhead;
  if N <= Size then
    Exit(ReadFast(N, Data));
  SetLength(Data, N);
  Remaining := N;
  Written := 0;
  { what was read before comes first }
  if Size > 0 then
  begin
    Move((FBuffer + FPos)^, Data[0], Size);
    Dec(Remaining, Size);
    Inc(Written, Size);
    Inc(FPos, Size);
  end;
  if FCanWrite then
    FlushAndRewind;
  ReaderResetBuf;
  while Remaining > 0 do
  begin
    { read whole blocks straight into the result (MINUS_LAST_BLOCK) }
    { only full blocks here }
    if FBufferMask <> 0 then
      R := Remaining and not FBufferMask
    else
      R := FBufferSize * (Remaining div FBufferSize);
    if R = 0 then
      Break;
    R := RawRead(@Data[Written], R);
    if (R = 0) or (R = -2) then
    begin
      SetLength(Data, Written);
      { what was read so far counts }
      Exit((R = 0) or (Written > 0));
    end;
    Dec(Remaining, R);
    Inc(Written, R);
  end;
  FPos := 0;
  FRawPos := 0;
  FReadEnd := 0;
  { no further raw reads once the request is satisfied, they could
    block (CPython issue #9550) }
  while (Remaining > 0) and (FReadEnd < FBufferSize) do
  { the rest goes through the buffer }
  begin
    R := FillBuffer;
    if (R = 0) or (R = -2) then
    begin
      SetLength(Data, Written);
      Exit((R = 0) or (Written > 0));
    end;
    { leave the others in the buffer }
    if Remaining < R then
      R := Remaining;
    Move((FBuffer + FPos)^, Data[Written], R);
    Inc(Written, R);
    Inc(FPos, R);
    Dec(Remaining, R);
  end;
  Result := True;
end;

function TBufferedBase.BufferedTryRead(N: Int64;
  out Data: TByteArray): Boolean;
begin
  Data := nil;
  CheckInitialized;
  if N < -1 then
    raise EPyValueError.Create('read length must be non-negative or -1');
  CheckNotClosed('read of closed file');
  if (N >= 0) and ReadFast(N, Data) then
    Exit(True);
  Enter;
  try
    if N = -1 then
      Result := ReadAllUnlocked(Data)
    else
      Result := ReadGeneric(N, Data);
  finally
    Leave;
  end;
end;

function TBufferedBase.BufferedTryRead1(N: Int64;
  out Data: TByteArray): Boolean;
var
  Have, R: Int64;
begin
  Data := nil;
  CheckInitialized;
  { any size: take a full buffer }
  if N < 0 then
    N := FBufferSize;
  CheckNotClosed('read of closed file');
  Result := True;
  if N = 0 then
    Exit;
  { buffered bytes if there are any, otherwise one raw read }
  Have := ReadAhead;
  if Have > 0 then
  begin
    if N > Have then
      N := Have;
    Exit(ReadFast(N, Data));
  end;
  SetLength(Data, N);
  Enter;
  try
    if FCanWrite then
      FlushAndRewind;
    ReaderResetBuf;
    R := RawRead(PByte(Data), N);
  finally
    Leave;
  end;
  { nothing at the moment looks like the end here }
  if R = -2 then
    R := 0;
  SetLength(Data, R);
end;

function TBufferedBase.BufferedReadInto(Buf: PByte; Count: SizeInt;
  One: Boolean): SizeInt;
var
  N, Written, Remaining: Int64;
begin
  CheckInitialized;
  CheckNotClosed('readinto of closed file');
  Written := 0;
  N := ReadAhead;
  if N > 0 then
  begin
    { all of it is there }
    if N >= Count then
    begin
      if Count > 0 then
        Move((FBuffer + FPos)^, Buf^, Count);
      Inc(FPos, Count);
      Exit(Count);
    end;
    { take what is there, the rest must be read }
    Move((FBuffer + FPos)^, Buf^, N);
    Inc(FPos, N);
    Written := N;
  end;
  Enter;
  try
    if FCanWrite then
      FlushAndRewind;
    ReaderResetBuf;
    FPos := 0;
    Remaining := Count - Written;
    while Remaining > 0 do
    begin
      { more than a buffer goes directly into the caller's memory }
      if Remaining > FBufferSize then
        N := RawRead(Buf + Written, Remaining)
      { one read only, and there was something already }
      else if not (One and (Written > 0)) then
      begin
        N := FillBuffer;
        if N > 0 then
        begin
          if N > Remaining then
            N := Remaining;
          Move((FBuffer + FPos)^, (Buf + Written)^, N);
          Inc(FPos, N);
          Inc(Written, N);
          Dec(Remaining, N);
          Continue;
        end;
      end
      else
        N := 0;
      { the end, or what was read so far counts }
      if (N = 0) or ((N = -2) and (Written > 0)) then
        Break;
      if N = -2 then
        Exit(IONone);
      Inc(Written, N);
      Dec(Remaining, N);
      { one read was enough }
      if One then
        Break;
    end;
    Result := Written;
  finally
    Leave;
  end;
end;

function TBufferedBase.PeekUnlocked: TByteArray;
var
  Have, R: Int64;
begin
  Have := ReadAhead;
  { what is there is enough }
  if Have > 0 then
    Exit(CopyBytes(FBuffer + FPos, Have));
  ReaderResetBuf;
  R := FillBuffer;
  if R = -2 then
    R := 0;
  FPos := 0;
  Result := CopyBytes(FBuffer, R);
end;

function TBufferedBase.BufferedPeek: TByteArray;
begin
  CheckInitialized;
  CheckNotClosed('peek of closed file');
  Enter;
  try
    if FCanWrite then
      FlushAndRewind;
    Result := PeekUnlocked;
  finally
    Leave;
  end;
end;

function TBufferedBase.BufferedReadLine(Limit: Int64): TByteArray;
var
  N: Int64;
  I: SizeInt;

begin
  Result := nil;
  CheckInitialized;
  CheckNotClosed('readline of closed file');
  { first look for a line in the buffer }
  N := ReadAhead;
  if (Limit >= 0) and (N > Limit) then
    N := Limit;
  I := -1;
  if N > 0 then
    I := IndexByte((FBuffer + FPos)^, N, 10);
  if I >= 0 then
  begin
    Result := CopyBytes(FBuffer + FPos, I + 1);
    Inc(FPos, I + 1);
    Exit;
  end;
  { the limit is reached without a line end }
  if N = Limit then
  begin
    Result := CopyBytes(FBuffer + FPos, N);
    Inc(FPos, N);
    Exit;
  end;
  Enter;
  try
    { take what is there, then read on }
    if N > 0 then
    begin
      Result := CopyBytes(FBuffer + FPos, N);
      Inc(FPos, N);
      if Limit >= 0 then
        Dec(Limit, N);
    end;
    if FCanWrite then
      FlushAndRewind;
    while True do
    begin
      ReaderResetBuf;
      N := FillBuffer;
      if N <= 0 then
        Break;
      { no more than the limit }
      if (Limit >= 0) and (N > Limit) then
        N := Limit;
      I := IndexByte(FBuffer^, N, 10);
      if I >= 0 then
      begin
        AppendBytes(Result, CopyBytes(FBuffer, I + 1));
        FPos := I + 1;
        Break;
      end;
      AppendBytes(Result, CopyBytes(FBuffer, N));
      { the limit is reached }
      if N = Limit then
      begin
        FPos := N;
        Break;
      end;
      if Limit >= 0 then
        Dec(Limit, N);
    end;
  finally
    Leave;
  end;
end;

function TBufferedBase.Tell: Int64;
begin
  CheckInitialized;
  { the place that the program sees, not that of the raw stream }
  Result := RawTell - RawOffset;
  if Result < 0 then
    Result := 0;
end;

function TBufferedBase.Seek(Offset: Int64; Whence: Integer): Int64;
var
  Current, Avail, Delta: Int64;
begin
  CheckInitialized;
  if (Whence < 0) or (Whence > 2) {$IFDEF LINUX} and (Whence <> 3)
    and (Whence <> 4) {$ENDIF} then
    raise EPyValueError.CreateFmt('whence value %d unsupported', [Whence]);
  CheckNotClosed('seek of closed file');
  FRaw.CheckSeekable;
  { a target inside the read buffer needs no raw seek }
  if (Whence <= 1) and FCanRead then
  begin
    if FAbsPos <> -1 then
      Current := FAbsPos
    else
      Current := RawTell;
    Avail := ReadAhead;
    if Avail > 0 then
    begin
      { how far from the current place }
      if Whence = 0 then
        Delta := Offset - (Current - RawOffset)
      else
        Delta := Offset;
      { it is still in the buffer }
      if (Delta >= -FPos) and (Delta <= Avail) then
      begin
        Inc(FPos, Delta);
        Result := Current - Avail + Delta;
        if Result < 0 then
          Result := 0;
        Exit;
      end;
    end;
  end;
  Enter;
  try
    if FCanWrite then
      FlushWriter;
    { count from the place that the program sees }
    if Whence = 1 then
      Dec(Offset, RawOffset);
    Result := RawSeek(Offset, Whence);
    FRawPos := -1;
    if FCanRead then
      ReaderResetBuf;
  finally
    Leave;
  end;
end;

function TBufferedBase.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  CheckInitialized;
  CheckNotClosed('truncate of closed file');
  if not FCanWrite then
    Unsupported('truncate');
  Enter;
  try
    FlushAndRewind;
    Result := FRaw.TruncateTo(HasSize, Size);
    { reset the cached position }
    try
      RawTell;
    except
      on E: Exception do
        ;
    end;
  finally
    Leave;
  end;
end;

function TBufferedBase.BufferedWrite(Buf: PByte; Count: SizeInt): SizeInt;
var
  Written, Avail, Remaining, Offset, N: Int64;
  Err: Integer;
  Blocked: Boolean;
begin
  CheckInitialized;
  Enter;
  try
    { checked under the lock: another thread may have closed the file }
    if IsClosed then
      raise EPyValueError.Create('write to closed file');
    { the buffer is empty }
    if not ValidReadBuffer and not ValidWriteBuffer then
    begin
      FPos := 0;
      FRawPos := 0;
    end;
    Avail := FBufferSize - FPos;
    if Count <= Avail then
    begin
      { it fits in the buffer }
      if Count > 0 then
        Move(Buf^, (FBuffer + FPos)^, Count);
      { the part that must be written starts here }
      if not ValidWriteBuffer or (FWritePos > FPos) then
        FWritePos := FPos;
      AdjustPosition(FPos + Count);
      if FPos > FWriteEnd then
        FWriteEnd := FPos;
      Exit(Count);
    end;
    { first write the current buffer }
    Blocked := False;
    Err := 0;
    { it can fail if the stream would have to wait }
    try
      FlushWriter;
    except
      on E: EPyBlockingIOError do
      begin
        Blocked := True;
        if E.HasErrno then
          Err := E.Errno;
      end;
    end;
    { only a part could be written }
    if Blocked then
    begin
      if FCanRead then
        ReaderResetBuf;
      { make some place by shifting the buffer }
      if FWriteEnd > FWritePos then
        Move((FBuffer + FWritePos)^, FBuffer^, FWriteEnd - FWritePos);
      Dec(FWriteEnd, FWritePos);
      Dec(FRawPos, FWritePos);
      Dec(FPos, FWritePos);
      FWritePos := 0;
      Avail := FBufferSize - FWriteEnd;
      if Count <= Avail then
      begin
        Move(Buf^, (FBuffer + FWriteEnd)^, Count);
        Inc(FWriteEnd, Count);
        Inc(FPos, Count);
        Exit(Count);
      end;
      { buffer as much as possible }
      if Avail > 0 then
        Move(Buf^, (FBuffer + FWriteEnd)^, Avail);
      Inc(FWriteEnd, Avail);
      Inc(FPos, Avail);
      { tells the program how much was taken }
      RaiseBlocking(Err, 'write could not complete without blocking', Avail);
    end;
    { move the raw stream to the logical position if a filled but
      unmodified read buffer left it elsewhere (CPython issue #6629) }
    Offset := RawOffset;
    if Offset <> 0 then
    begin
      RawSeek(-Offset, 1);
      Dec(FRawPos, Offset);
    end;
    { then the data itself; the buffer is empty now }
    Remaining := Count;
    Written := 0;
    { large data goes out without the buffer }
    while Remaining > FBufferSize do
    begin
      N := RawWrite(Buf + Written, Count - Written, Err);
      if N = -2 then
      begin
        { still buffer as much as possible }
        Move((Buf + Written)^, FBuffer^, FBufferSize);
        FRawPos := 0;
        AdjustPosition(FBufferSize);
        FWriteEnd := FBufferSize;
        Inc(Written, FBufferSize);
        RaiseBlocking(Err, 'write could not complete without blocking',
          Written);
      end;
      Inc(Written, N);
      Dec(Remaining, N);
    end;
    if FCanRead then
      ReaderResetBuf;
    { the rest waits in the buffer }
    if Remaining > 0 then
    begin
      Move((Buf + Written)^, FBuffer^, Remaining);
      Inc(Written, Remaining);
    end;
    FWritePos := 0;
    FWriteEnd := Remaining;
    AdjustPosition(Remaining);
    FRawPos := 0;
    Result := Written;
  finally
    Leave;
  end;
end;

{ ---- BufferedReader ---- }

constructor TBufferedReader.Create(ARaw: TBinaryIOBase; ABufferSize: Int64);
begin
  inherited Create;
  ARaw.CheckReadable;
  FCanRead := True;
  InitBuffer(ARaw, ABufferSize);
  { nothing in it yet }
  ReaderResetBuf;
  FOwnsRaw := True;
  FOk := True;
end;

function TBufferedReader.PyClass: string;
begin
  Result := '_io.BufferedReader';
end;

{ _io__Buffered_simple_flush }
procedure TBufferedReader.Flush;
begin
  CheckInitialized;
  FRaw.Flush;
end;

function TBufferedReader.Readable: Boolean;
begin
  CheckInitialized;
  Result := FRaw.Readable;
end;

function TBufferedReader.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := BufferedTryRead(Size, Data);
end;

function TBufferedReader.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := BufferedTryRead1(Size, Data);
end;

function TBufferedReader.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := BufferedReadInto(Buf, Count, False);
end;

function TBufferedReader.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := BufferedReadInto(Buf, Count, True);
end;

function TBufferedReader.Peek(Size: Int64): TByteArray;
begin
  Result := BufferedPeek;
end;

function TBufferedReader.HasPeek: Boolean;
begin
  Result := True;
end;

function TBufferedReader.ReadLine(Limit: Int64): TByteArray;
begin
  Result := BufferedReadLine(Limit);
end;

{ ---- BufferedWriter ---- }

constructor TBufferedWriter.Create(ARaw: TBinaryIOBase; ABufferSize: Int64);
begin
  inherited Create;
  ARaw.CheckWritable;
  FCanWrite := True;
  InitBuffer(ARaw, ABufferSize);
  { nothing in it yet }
  WriterResetBuf;
  FOwnsRaw := True;
  FOk := True;
end;

function TBufferedWriter.PyClass: string;
begin
  Result := '_io.BufferedWriter';
end;

procedure TBufferedWriter.Flush;
begin
  BufferedFlush;
end;

function TBufferedWriter.Writable: Boolean;
begin
  CheckInitialized;
  Result := FRaw.Writable;
end;

function TBufferedWriter.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := BufferedWrite(Buf, Count);
end;

{ ---- BufferedRandom ---- }

constructor TBufferedRandom.Create(ARaw: TBinaryIOBase; ABufferSize: Int64);
begin
  inherited Create;
  ARaw.CheckSeekable;
  ARaw.CheckReadable;
  ARaw.CheckWritable;
  FCanRead := True;
  FCanWrite := True;
  InitBuffer(ARaw, ABufferSize);
  ReaderResetBuf;
  WriterResetBuf;
  FOwnsRaw := True;
  FOk := True;
end;

function TBufferedRandom.PyClass: string;
begin
  Result := '_io.BufferedRandom';
end;

procedure TBufferedRandom.Flush;
begin
  BufferedFlush;
end;

function TBufferedRandom.Readable: Boolean;
begin
  CheckInitialized;
  Result := FRaw.Readable;
end;

function TBufferedRandom.Writable: Boolean;
begin
  CheckInitialized;
  Result := FRaw.Writable;
end;

function TBufferedRandom.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := BufferedTryRead(Size, Data);
end;

function TBufferedRandom.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := BufferedTryRead1(Size, Data);
end;

function TBufferedRandom.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := BufferedReadInto(Buf, Count, False);
end;

function TBufferedRandom.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := BufferedReadInto(Buf, Count, True);
end;

function TBufferedRandom.Peek(Size: Int64): TByteArray;
begin
  Result := BufferedPeek;
end;

function TBufferedRandom.HasPeek: Boolean;
begin
  Result := True;
end;

function TBufferedRandom.ReadLine(Limit: Int64): TByteArray;
begin
  Result := BufferedReadLine(Limit);
end;

function TBufferedRandom.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := BufferedWrite(Buf, Count);
end;

{ ---- BufferedRWPair ---- }

constructor TBufferedRWPair.Create(ReaderRaw, WriterRaw: TBinaryIOBase;
  ABufferSize: Int64);
begin
  inherited Create;
  ReaderRaw.CheckReadable;
  WriterRaw.CheckWritable;
  FReader := TBufferedReader.Create(ReaderRaw, ABufferSize);
  { until both exist, a failure leaves the raw streams to the caller }
  FReader.OwnsRaw := False;
  FWriter := TBufferedWriter.Create(WriterRaw, ABufferSize);
  { the same stream must not be freed twice }
  FReader.OwnsRaw := ReaderRaw <> WriterRaw;
end;

destructor TBufferedRWPair.Destroy;
begin
  FReader.Free;
  FWriter.Free;
  inherited Destroy;
end;

function TBufferedRWPair.PyClass: string;
begin
  Result := '_io.BufferedRWPair';
end;

function TBufferedRWPair.GetClosed: Boolean;
begin
  Result := FWriter.Closed;
end;

procedure TBufferedRWPair.Flush;
begin
  FWriter.Flush;
end;

procedure TBufferedRWPair.Close;
begin
  try
    { the reader must be closed too, so catch errors }
    FWriter.Close;
  finally
    FReader.Close;
  end;
end;

function TBufferedRWPair.Readable: Boolean;
begin
  Result := FReader.Readable;
end;

function TBufferedRWPair.Writable: Boolean;
begin
  Result := FWriter.Writable;
end;

function TBufferedRWPair.IsATTY: Boolean;
begin
  Result := FWriter.IsATTY or FReader.IsATTY;
end;

function TBufferedRWPair.TryRead(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := FReader.TryRead(Size, Data);
end;

function TBufferedRWPair.TryRead1(Size: Int64; out Data: TByteArray): Boolean;
begin
  Result := FReader.TryRead1(Size, Data);
end;

function TBufferedRWPair.ReadInto(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := FReader.ReadInto(Buf, Count);
end;

function TBufferedRWPair.ReadInto1(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := FReader.ReadInto1(Buf, Count);
end;

function TBufferedRWPair.Peek(Size: Int64): TByteArray;
begin
  Result := FReader.Peek(Size);
end;

function TBufferedRWPair.HasPeek: Boolean;
begin
  Result := True;
end;

function TBufferedRWPair.WriteBuf(Buf: PByte; Count: SizeInt): SizeInt;
begin
  Result := FWriter.WriteBuf(Buf, Count);
end;

{ ---- IncrementalNewlineDecoder ---- }

constructor TIncrementalNewlineDecoder.Create(ADecoder: TIncrementalDecoder;
  ATranslate: Boolean; AOwnsDecoder: Boolean);
begin
  inherited Create;
  FDecoder := ADecoder;
  FTranslate := ATranslate;
  FOwnsDecoder := AOwnsDecoder;
end;

destructor TIncrementalNewlineDecoder.Destroy;
begin
  if FOwnsDecoder then
    FDecoder.Free;
  inherited Destroy;
end;

{ _PyIncrementalNewlineDecoder_decode, after the wrapped decoder }
function TIncrementalNewlineDecoder.Process(const Input: string;
  Final: Boolean): string;
var
  I, O, N: SizeInt;
begin
  Result := Input;
  { the one that was kept back comes first }
  if FPendingCr and (Final or (Result <> '')) then
  begin
    Result := #13 + Result;
    FPendingCr := False;
  end;
  { keep a last \r even when not translating, so that readline() gets
    \r\n in one pass }
  if not Final and (Result <> '') and (Result[Length(Result)] = #13) then
  begin
    SetLength(Result, Length(Result) - 1);
    FPendingCr := True;
  end;
  N := Length(Result);
  if N = 0 then
    Exit;
  { the usual case: nothing to change }
  if IndexByte(Result[1], N, 13) < 0 then
  begin
    if ((FSeenNl and SEEN_LF) = 0) and (IndexByte(Result[1], N, 10) >= 0) then
      FSeenNl := FSeenNl or SEEN_LF;
    Exit;
  end;
  { nothing to change, and nothing new to learn }
  if not FTranslate and (FSeenNl = SEEN_ALL) then
    Exit;
  { a copy of its own, as it is changed in place }
  UniqueString(Result);
  I := 1;
  O := 1;
  while I <= N do
  begin
    if Result[I] = #13 then
    begin
      if (I < N) and (Result[I + 1] = #10) then
      begin
        FSeenNl := FSeenNl or SEEN_CRLF;
        { the line end that follows is copied instead }
        if FTranslate then
          Inc(I)
        else
        begin
          Inc(I, 2);
          Continue;
        end;
      end
      else
        FSeenNl := FSeenNl or SEEN_CR;
      if FTranslate then
      begin
        Result[O] := #10;
        Inc(O);
      end;
      Inc(I);
      Continue;
    end;
    if Result[I] = #10 then
      FSeenNl := FSeenNl or SEEN_LF;
    if FTranslate then
    begin
      Result[O] := Result[I];
      Inc(O);
    end;
    Inc(I);
  end;
  { the text got shorter }
  if FTranslate then
    SetLength(Result, O - 1);
end;

function TIncrementalNewlineDecoder.Decode(const B: TByteArray;
  Final: Boolean): string;
begin
  { without a decoder it takes text only }
  if FDecoder = nil then
    raise EPyTypeError.Create(
      'decoder should return a string result, not ''bytes''');
  Result := Process(FDecoder.Decode(B, Final), Final);
end;

function TIncrementalNewlineDecoder.DecodeText(const S: string;
  Final: Boolean): string;
begin
  if FDecoder <> nil then
    raise EPyTypeError.Create('a bytes-like object is required, not ''str''');
  Result := Process(S, Final);
end;

procedure TIncrementalNewlineDecoder.Reset;
begin
  FSeenNl := 0;
  FPendingCr := False;
  if FDecoder <> nil then
    FDecoder.Reset;
end;

function TIncrementalNewlineDecoder.GetState: TByteArray;
begin
  Result := nil;
  if FDecoder <> nil then
    Result := FDecoder.GetState;
end;

procedure TIncrementalNewlineDecoder.SetState(const State: TByteArray);
begin
  if FDecoder <> nil then
    FDecoder.SetState(State);
end;

function TIncrementalNewlineDecoder.GetStateFlags: Int64;
begin
  Result := 0;
  if FDecoder <> nil then
    { the lowest bit is needed for the line end }
    Result := FDecoder.GetStateFlags * 2;
  if FPendingCr then
    Result := Result or 1;
end;

procedure TIncrementalNewlineDecoder.SetStateFlags(Flags: Int64);
begin
  FPendingCr := (Flags and 1) <> 0;
  if FDecoder <> nil then
    FDecoder.SetStateFlags(Flags shr 1);
end;

function TIncrementalNewlineDecoder.Newlines: TStringArray;
var
  N: Integer;

begin
  Result := nil;
  SetLength(Result, 3);
  N := 0;
  { always in this order }
  if (FSeenNl and SEEN_CR) <> 0 then
  begin
    Result[N] := #13;
    Inc(N);
  end;
  if (FSeenNl and SEEN_LF) <> 0 then
  begin
    Result[N] := #10;
    Inc(N);
  end;
  if (FSeenNl and SEEN_CRLF) <> 0 then
  begin
    Result[N] := #13#10;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ ---- TextIOBase ---- }

constructor TTextLineEnumerator.Create(AOwner: TTextIOBase);
begin
  inherited Create;
  FOwner := AOwner;
end;

function TTextLineEnumerator.MoveNext: Boolean;
begin
  Result := FOwner.NextLine(FLine);
end;

function TTextIOBase.GetEnumerator: TTextLineEnumerator;
begin
  CheckClosed;
  Result := TTextLineEnumerator.Create(Self);
end;

function TTextIOBase.PyClass: string;
begin
  Result := '_io._TextIOBase';
end;

function TTextIOBase.GetEncoding: string;
begin
  Result := '';
end;

function TTextIOBase.GetErrors: string;
begin
  Result := '';
end;

function TTextIOBase.Read(Size: Int64): string;
begin
  Result := '';
  Unsupported('read');
end;

function TTextIOBase.ReadLine(Limit: Int64): string;
begin
  Result := '';
  Unsupported('readline');
end;

function TTextIOBase.Write(const S: string): Int64;
begin
  Result := 0;
  Unsupported('write');
end;

function TTextIOBase.Detach: TBinaryIOBase;
begin
  Result := nil;
  Unsupported('detach');
end;

function TTextIOBase.Newlines: TStringArray;
begin
  Result := nil;
end;

function TTextIOBase.NextLine(out Line: string): Boolean;
begin
  Line := ReadLine(-1);
  { a line has at least its line end }
  Result := Line <> '';
end;

function TTextIOBase.ReadLines(Hint: Int64): TStringArray;
var
  Line: string;
  N: SizeInt;
  Len, Total: Int64;
begin
  Result := nil;
  CheckClosed;
  N := 0;
  Total := 0;
  while NextLine(Line) do
  begin
    if N = Length(Result) then
      SetLength(Result, 2 * N + 8);
    Result[N] := Line;
    Inc(N);
    { the limit counts characters }
    if Hint > 0 then
    begin
      Len := StrCpCount(Line);
      if Len > Hint - Total then
        Break;
      Inc(Total, Len);
    end;
  end;
  SetLength(Result, N);
end;

procedure TTextIOBase.WriteLines(const Lines: array of string);
var
  I: Integer;
  Again: Boolean;
begin
  CheckClosed;
  for I := 0 to High(Lines) do
    { once more if a signal came in between }
    repeat
      Again := False;
      try
        Write(Lines[I]);
      except
        on E: Exception do
          if TrapEintr(E) then
            Again := True
          else
            raise;
      end;
    until not Again;
end;

{ ---- line ends and the default encoding ---- }

procedure ValidateNewline(const Newline: string; Quoted: Boolean);
begin
  if (Newline = NewlineNone) or (Newline = '') or (Newline = #10) or
    (Newline = #13) or (Newline = #13#10) then
    Exit;
  { two classes write the value in two ways }
  if Quoted then
    raise EPyValueError.Create('illegal newline value: ' +
      PythonReprStr(Newline));
  raise EPyValueError.Create('illegal newline value: ' + Newline);
end;

{ _PyIO_find_line_ending over the Len elements at P, which are bytes
  (Wide False) or UCS4 values and are followed by a zero. The result is
  the end of the line, or -1 and how many elements can be put aside. }
function FindLineEnding(Translated, Universal: Boolean;
  const ReadNl: string; P: Pointer; Wide: Boolean; Len: Int64;
  out Consumed: Int64): Int64;

  function At(I: Int64): LongWord; inline;
  begin
    { the size of one element }
    if Wide then
      Result := PLongWord(P)[I]
    else
      Result := PByte(P)[I];
  end;

  function Find(From: Int64; Ch: Byte): Int64;
  begin
    if From >= Len then
      Exit(-1);
    if Wide then
      Result := IndexDWord(PLongWord(P)[From], Len - From, Ch)
    else
      Result := IndexByte(PByte(P)[From], Len - From, Ch);
    if Result >= 0 then
      Inc(Result, From);
  end;

var
  S, E, Pos: Int64;
begin
  Consumed := Len;
  Result := -1;
  { all line ends are the same now }
  if Translated then
  begin
    { the line end belongs to the line }
    Pos := Find(0, 10);
    if Pos >= 0 then
      Result := Pos + 1;
  end
  else if Universal then
  begin
    { the decoder ensures that \r\n is not split }
    { all three kinds count }
    S := 0;
    while S < Len do
    begin
      case At(S) of
        10:
          Exit(S + 1);
        13:
          { there is a zero behind the last one, so this is safe }
          if At(S + 1) = 10 then
            Exit(S + 2)
          else
            Exit(S + 1);
      end;
      Inc(S);
    end;
  end
  { one certain character }
  else if Length(ReadNl) = 1 then
  begin
    Pos := Find(0, Ord(ReadNl[1]));
    if Pos >= 0 then
      Result := Pos + 1;
  end
  else
  begin
    { the two characters together }
    S := 0;
    E := Len - 1;
    if E < 0 then
      E := 0;
    while S < E do
    begin
      Pos := Find(S, 13);
      if (Pos < 0) or (Pos >= E) then
        Break;
      if At(Pos + 1) = 10 then
        Exit(Pos + 2);
      S := Pos + 1;
    end;
    { a last one may belong to the next part }
    Pos := Find(E, 13);
    if Pos >= 0 then
      Consumed := Pos;
  end;
end;

{$IFDEF UNIX}
{ the LC_CTYPE locale name }
function CtypeLocale: string;
begin
  { the first one that is set wins, as in the C library }
  Result := GetEnvironmentVariable('LC_ALL');
  if Result = '' then
    Result := GetEnvironmentVariable('LC_CTYPE');
  if Result = '' then
    Result := GetEnvironmentVariable('LANG');
end;
{$ENDIF}

{ Python's UTF-8 mode, which the C and POSIX locales switch on }
function Utf8Mode: Boolean;
{$IFDEF UNIX}
var
  S: string;
begin
  S := CtypeLocale;
  Result := (S = '') or (S = 'C') or (S = 'POSIX');
end;
{$ELSE}
begin
  Result := False;
end;
{$ENDIF}

function DefaultEncoding: string;
{$IFDEF UNIX}
var
  I: Integer;
begin
  if Utf8Mode then
    Exit('utf-8');
  Result := CtypeLocale;
  { the part behind this sign is something else }
  I := Pos('@', Result);
  if I > 0 then
    SetLength(Result, I - 1);
  { the encoding stands behind the point }
  I := Pos('.', Result);
  if I > 0 then
    Delete(Result, 1, I)
  else
    Result := 'ISO-8859-1';
  if SameText(Result, 'utf8') or SameText(Result, 'utf-8') then
    Result := 'UTF-8';
end;
{$ELSE}
begin
  Result := 'cp' + IntToStr(Windows.GetACP);
end;
{$ENDIF}

function TextEncoding(const Encoding: string): string;
begin
  if Encoding <> '' then
    Result := Encoding
  else if Utf8Mode then
    Result := 'utf-8'
  else
    Result := 'locale';
end;

{ _PyCodec_LookupTextEncoding }
function LookupTextEncoding(const Encoding: string): TTextCodec;
var
  C: TCodec;
begin
  C := LookupCodec(Encoding);
  { some codecs do not turn text into bytes }
  if not (C is TTextCodec) or (C.Name = 'rot-13') then
    raise ECodecsLookupError.CreateFmt('''%s'' is not a text encoding; ' +
      'use codecs.open() to handle arbitrary codecs', [Encoding]);
  Result := TTextCodec(C);
end;

{ ---- the text cookie ---- }

const
  COOKIE_BYTES = 21;

type
  TCookieBuf = array[0..COOKIE_BYTES - 1] of Byte;

function PosCookie(Position: Int64): TTextCookie;
begin
  Result := Default(TTextCookie);
  Result.StartPos := Position;
end;

operator := (Position: Int64) Cookie: TTextCookie;
begin
  Cookie := PosCookie(Position);
end;

operator = (const A, B: TTextCookie) Same: Boolean;
begin
  Same := (A.StartPos = B.StartPos) and (A.DecFlags = B.DecFlags) and
    (A.BytesToFeed = B.BytesToFeed) and (A.CharsToSkip = B.CharsToSkip) and
    (A.NeedEof = B.NeedEof);
end;

function OnlyPos(const C: TTextCookie): Boolean;
begin
  Result := (C.DecFlags = 0) and (C.BytesToFeed = 0) and
    (C.CharsToSkip = 0) and not C.NeedEof;
end;

function CookieToStr(const C: TTextCookie): string;
var
  B: TCookieBuf;
  I, Rem: Integer;
  Zero: Boolean;

  procedure Put(Offset, Size: Integer; V: QWord);
  var
    K: Integer;
  begin
    for K := 0 to Size - 1 do
      { the low byte comes first }
      B[Offset + K] := (V shr (8 * K)) and $FF;
  end;

begin
  { all other cases are a plain number too }
  if OnlyPos(C) then
    Exit(IntToStr(C.StartPos));
  B := Default(TCookieBuf);
  Put(0, 8, QWord(C.StartPos));
  Put(8, 4, LongWord(C.DecFlags));
  Put(12, 4, LongWord(C.BytesToFeed));
  Put(16, 4, LongWord(C.CharsToSkip));
  B[20] := Ord(C.NeedEof);
  Result := '';
  { the 21 bytes are one large number: divide it by 10 each time }
  repeat
    Rem := 0;
    Zero := True;
    for I := COOKIE_BYTES - 1 downto 0 do
    begin
      Rem := Rem * 256 + B[I];
      B[I] := Rem div 10;
      Rem := Rem mod 10;
      if B[I] <> 0 then
        Zero := False;
    end;
    { the digits come from the last to the first }
    Result := Chr(48 + Rem) + Result;
  until Zero;
end;

function StrToCookie(const S: string): TTextCookie;
var
  B: TCookieBuf;
  I, K, Carry: Integer;

  function Get(Offset, Size: Integer): QWord;
  var
    J: Integer;
  begin
    Result := 0;
    for J := Size - 1 downto 0 do
      Result := (Result shl 8) or B[Offset + J];
  end;

begin
  Result := Default(TTextCookie);
  { only a plain number can be negative }
  if (S <> '') and (S[1] = '-') then
  begin
    Result.StartPos := StrToInt64(S);
    Exit;
  end;
  if S = '' then
    raise EPyValueError.Create('invalid cookie: ''''');
  B := Default(TCookieBuf);
  for I := 1 to Length(S) do
  begin
    if not (S[I] in ['0'..'9']) then
      raise EPyValueError.Create('invalid cookie: ' + PythonReprStr(S));
    Carry := Ord(S[I]) - 48;
    { times 10, plus the digit }
    for K := 0 to COOKIE_BYTES - 1 do
    begin
      Carry := B[K] * 10 + Carry;
      B[K] := Carry and $FF;
      Carry := Carry shr 8;
    end;
    if Carry <> 0 then
      raise EPyOverflowError.Create('int too big to convert');
  end;
  Result.StartPos := Int64(Get(0, 8));
  Result.DecFlags := LongInt(LongWord(Get(8, 4)));
  Result.BytesToFeed := LongInt(LongWord(Get(12, 4)));
  Result.CharsToSkip := LongInt(LongWord(Get(16, 4)));
  Result.NeedEof := B[20] <> 0;
end;

{ ---- TextIOWrapper ---- }

constructor TTextIOWrapper.Create(ABuffer: TBinaryIOBase;
  const AEncoding: string; const AErrors: string; const Newline: string;
  ALineBuffering: Boolean; AWriteThrough: Boolean);
var
  Codec: TTextCodec;
begin
  inherited Create;
  if AErrors = '' then
    FErrors := 'strict'
  else
    FErrors := AErrors;
  ValidateNewline(Newline, False);
  if (AEncoding = '') or (AEncoding = 'locale') then
    FEncoding := DefaultEncoding
  else
    FEncoding := AEncoding;
  { raises an error if it is not known }
  Codec := LookupTextEncoding(FEncoding);
  FChunkSize := 8192;
  FLineBuffering := ALineBuffering;
  FWriteThrough := AWriteThrough;
  SetNewline(Newline);
  FBuffer := ABuffer;
  SetDecoder(Codec, FErrors);
  SetEncoder(Codec, FErrors);
  FSeekable := ABuffer.Seekable;
  FTelling := FSeekable;
  { less waiting, as it gives what is there }
  FHasRead1 := ABuffer.HasRead1;
  FixEncoderState;
  { from here on the buffer belongs to this object }
  FOwnsBuffer := True;
  FOk := True;
end;

destructor TTextIOWrapper.Destroy;
begin
  if FOk and FOwnsBuffer then
    FBuffer.Free;
  FBuffer := nil;
  FEncoder.Free;
  FDecoder.Free;
  inherited Destroy;
end;

function TTextIOWrapper.PyClass: string;
begin
  Result := '_io.TextIOWrapper';
end;

procedure TTextIOWrapper.CheckAttached;
begin
  if not FOk then
    raise EPyValueError.Create('I/O operation on uninitialized object');
  if FDetached then
    raise EPyValueError.Create('underlying buffer has been detached');
end;

{ set_newline }
procedure TTextIOWrapper.SetNewline(const Newline: string);
begin
  { None is not the same as an empty text }
  FHasReadNl := Newline <> NewlineNone;
  if FHasReadNl then
    FReadNl := Newline
  else
    FReadNl := '';
  { no certain line end, so all kinds count }
  FReadUniversal := FReadNl = '';
  FReadTranslate := not FHasReadNl;
  FWriteTranslate := not FHasReadNl or (FReadNl <> '');
  if not FReadUniversal then
  begin
    FWriteNl := FReadNl;
    { nothing to change }
    if FWriteNl = #10 then
      FWriteNl := '';
  end
  { the line end of the system }
  else if IoLineSep = #10 then
    FWriteNl := ''
  else
    FWriteNl := IoLineSep;
end;

procedure TTextIOWrapper.SetDecoder(Codec: TTextCodec;
  const AErrors: string);
var
  D: TIncrementalDecoder;
begin
  if not FBuffer.Readable then
    Exit;
  FreeAndNil(FDecoder);
  D := GetIncrementalDecoder(Codec.Name, AErrors);
  { it also joins the two characters of one line end }
  if FReadUniversal then
    D := TIncrementalNewlineDecoder.Create(D, FReadTranslate);
  FDecoder := D;
end;

procedure TTextIOWrapper.SetEncoder(Codec: TTextCodec;
  const AErrors: string);
var
  N: string;
begin
  { nothing to encode }
  if not FBuffer.Writable then
    Exit;
  FreeAndNil(FEncoder);
  FEncodeKind := ENC_OTHER;
  N := Codec.Name;
  FEncoder := GetIncrementalEncoder(N, AErrors);
  { which way of encoding is the fastest }
  if (N = 'ascii') or (N = 'latin-1') or (N = 'utf-8') then
    FEncodeKind := ENC_ASCII_COMPAT
  else if (N = 'utf-16-be') or (N = 'utf-16-le') or (N = 'utf-32-be') or
    (N = 'utf-32-le') then
    FEncodeKind := ENC_DIRECT
  else if N = 'utf-16' then
    FEncodeKind := ENC_UTF16
  else if N = 'utf-32' then
    FEncodeKind := ENC_UTF32;
end;

{ _textiowrapper_fix_encoder_state }
procedure TTextIOWrapper.FixEncoderState;
begin
  { only for a file with a place }
  if not FSeekable or (FEncoder = nil) then
    Exit;
  FStartOfStream := True;
  { only the start of a file gets a mark }
  if FBuffer.Tell <> 0 then
  begin
    FStartOfStream := False;
    FEncoder.SetStateFlags(0);
  end;
end;

procedure TTextIOWrapper.Reconfigure(const AEncoding: string;
  const AErrors: string; const Newline: string; ALineBuffering: TIOOption;
  AWriteThrough: TIOOption);
var
  Enc, Err: string;
  Codec: TTextCodec;
  NewNl: Boolean;
begin
  { not given means: leave it as it was }
  NewNl := Newline <> NewlineKeep;
  if FHasDecoded and ((AEncoding <> '') or (AErrors <> '') or NewNl) then
    Unsupported('It is not possible to set the encoding or newline ' +
      'of stream after the first read');
  if NewNl then
    ValidateNewline(Newline, False);
  Flush;
  FB2CRatio := 0;
  if NewNl then
    SetNewline(Newline);
  { textiowrapper_change_encoding }
  if (AEncoding <> '') or (AErrors <> '') or NewNl then
  begin
    Err := AErrors;
    { only the errors change }
    if AEncoding = '' then
    begin
      Enc := FEncoding;
      if Err = '' then
        Err := FErrors;
    end
    else
    begin
      Enc := AEncoding;
      if Enc = 'locale' then
        Enc := DefaultEncoding;
      { a new encoding starts with the usual rule }
      if Err = '' then
        Err := 'strict';
    end;
    Codec := LookupTextEncoding(Enc);
    SetDecoder(Codec, Err);
    SetEncoder(Codec, Err);
    FEncoding := Enc;
    FErrors := Err;
    FixEncoderState;
  end;
  { not given means: leave it as it was }
  if ALineBuffering <> ioKeep then
    FLineBuffering := ALineBuffering = ioTrue;
  if AWriteThrough <> ioKeep then
    FWriteThrough := AWriteThrough = ioTrue;
end;

function TTextIOWrapper.Detach: TBinaryIOBase;
begin
  CheckAttached;
  { all that was written must go out first }
  Flush;
  Result := FBuffer;
  FBuffer := nil;
  FDetached := True;
end;

{ _textiowrapper_writeflush: hands the pending bytes to the buffer, which
  is not flushed itself }
procedure TTextIOWrapper.WriteFlush;
var
  B: TByteArray;
  Again: Boolean;
begin
  { nothing to do }
  if not FHasPending then
    Exit;
  B := FPending;
  SetLength(B, FPendingCount);
  { empty the field first, as the write can come back here }
  FPending := nil;
  FPendingCount := 0;
  FHasPending := False;
  repeat
    Again := False;
    try
      FBuffer.Write(B);
    except
      on E: Exception do
        if TrapEintr(E) then
          Again := True
        else
          raise;
    end;
  until not Again;
end;

{ the specialized encoding functions, or the incremental encoder }
function TTextIOWrapper.EncodeText(const S: string): TByteArray;
begin
  if FEncodeKind = ENC_OTHER then
    Exit(FEncoder.Encode(S));
  try
    case FEncodeKind of
      ENC_ASCII_COMPAT:
        { the same bytes, so just copy them }
        if IsAsciiStr(S) then
          Result := BytesOf(S)
        else
          Result := CodecEncodeText(S, FEncoding, FErrors);
      ENC_UTF16:
        { only the start of a file gets a mark }
        if FStartOfStream then
          Result := CodecEncodeText(S, 'utf-16', FErrors)
        else
          Result := CodecEncodeText(S, 'utf-16-le', FErrors);
      ENC_UTF32:
        if FStartOfStream then
          Result := CodecEncodeText(S, 'utf-32', FErrors)
        else
          Result := CodecEncodeText(S, 'utf-32-le', FErrors);
    else
      Result := CodecEncodeText(S, FEncoding, FErrors);
    end;
  finally
    FStartOfStream := False;
  end;
end;

function TTextIOWrapper.Write(const S: string): Int64;
var
  Text: string;
  B: TByteArray;
  HasLf, NeedFlush: Boolean;
  Cap: Int64;
begin
  CheckAttached;
  CheckClosed;
  if FEncoder = nil then
    Unsupported('not writable');
  HasLf := False;
  { only look when it matters }
  if (FWriteTranslate and (FWriteNl <> '')) or FLineBuffering then
    HasLf := Pos(#10, S) > 0;
  if HasLf and FWriteTranslate and (FWriteNl <> '') then
    Text := ReplaceLf(S, FWriteNl)
  else
    Text := S;
  { a full line goes out at once }
  NeedFlush := FLineBuffering and (HasLf or (Pos(#13, Text) > 0));
  B := EncodeText(Text);
  { do not join a big write to what is pending }
  if Length(B) >= FChunkSize then
    while FHasPending do
      WriteFlush;
  if not FHasPending then
  begin
    FHasPending := True;
    FPending := B;
    FPendingCount := Length(B);
  end
  { behind what is there }
  else if B <> nil then
  begin
    if FPendingCount + Length(B) > Length(FPending) then
    begin
      { twice the room, so that this is rare }
      Cap := 2 * (FPendingCount + Length(B));
      SetLength(FPending, Cap);
    end;
    Move(B[0], FPending[FPendingCount], Length(B));
    Inc(FPendingCount, Length(B));
  end;
  if (FPendingCount >= FChunkSize) or NeedFlush or FWriteThrough then
    WriteFlush;
  if NeedFlush then
    FBuffer.Flush;
  { what was read before is no longer right }
  if FHasSnapshot then
  begin
    ClearDecoded;
    ClearSnapshot;
  end;
  if FDecoder <> nil then
    FDecoder.Reset;
  { characters, not bytes, and before line ends grew }
  Result := StrCpCount(S);
end;

procedure TTextIOWrapper.SetDecoded(const S: string);
begin
  FHasDecoded := True;
  FDecoded := S;
  { counted once, as it is needed often }
  FDecodedChars := StrCpCount(S);
  FUsedBytes := 0;
  FUsedChars := 0;
end;

procedure TTextIOWrapper.ClearDecoded;
begin
  FHasDecoded := False;
  FDecoded := '';
  FDecodedChars := 0;
  FUsedBytes := 0;
  FUsedChars := 0;
end;

procedure TTextIOWrapper.ClearSnapshot;
begin
  FHasSnapshot := False;
  FSnapInput := nil;
end;

{ textiowrapper_get_decoded_chars: up to N characters, all if negative }
function TTextIOWrapper.GetDecodedChars(N: Int64; out Count: Int64): string;
var
  Avail, Bytes: Int64;
begin
  Count := 0;
  Result := '';
  if not FHasDecoded then
    Exit;
  Avail := FDecodedChars - FUsedChars;
  if (N < 0) or (N > Avail) then
    N := Avail;
  { all of it, so nothing must be counted }
  if N = Avail then
    Bytes := Length(FDecoded) - FUsedBytes
  else
    Bytes := CpBytes(PByte(PChar(FDecoded)) + FUsedBytes,
      Length(FDecoded) - FUsedBytes, N);
  Result := Copy(FDecoded, FUsedBytes + 1, Bytes);
  Inc(FUsedBytes, Bytes);
  Inc(FUsedChars, N);
  Count := N;
end;

{ textiowrapper_read_chunk: False at the end of the file }
function TTextIOWrapper.ReadChunk(SizeHint: Int64): Boolean;
var
  Pending, Chunk: TByteArray;
  Flags: Int64;
  Got, Eof: Boolean;
  Text: string;
const
  Method: array[Boolean] of string = ('read', 'read1');
begin
  if FDecoder = nil then
    Unsupported('not readable');
  Pending := nil;
  Flags := 0;
  if FTelling then
  begin
    { a snapshot point is where the decoder's input buffer is empty:
      Length(Pending) bytes ago, with these flags }
    Pending := FDecoder.GetState;
    Flags := FDecoder.GetStateFlags;
  end;
  { how many bytes give so many characters }
  if SizeHint > 0 then
    if FB2CRatio > 1.0 then
      SizeHint := Trunc(FB2CRatio * SizeHint);
  { at least one full part }
  if SizeHint < FChunkSize then
    SizeHint := FChunkSize;
  if FHasRead1 then
    Got := FBuffer.TryRead1(SizeHint, Chunk)
  else
    Got := FBuffer.TryRead(SizeHint, Chunk);
  if not Got then
    raise EPyTypeError.CreateFmt('underlying %s() should have returned ' +
      'a bytes-like object, not ''NoneType''', [Method[FHasRead1]]);
  { no bytes mean the end }
  Eof := Chunk = nil;
  Text := FDecoder.Decode(Chunk, Eof);
  SetDecoded(Text);
  if FDecodedChars > 0 then
  begin
    FB2CRatio := Length(Chunk) / FDecodedChars;
    { the decoder had something left, so there is more to give }
    Eof := False;
  end
  else
    FB2CRatio := 0;
  { remember where this part began }
  if FTelling then
  begin
    FHasSnapshot := True;
    FSnapFlags := LongInt(Flags and $7FFFFFFF);
    AppendBytes(Pending, Chunk);
    FSnapInput := Pending;
  end;
  Result := not Eof;
end;

function TTextIOWrapper.Read(Size: Int64): string;
var
  Remaining, Count: Int64;
  Data: TByteArray;
  Text, Part: string;
  More, Again: Boolean;
begin
  CheckAttached;
  CheckClosed;
  if FDecoder = nil then
    Unsupported('not readable');
  { what was written must go out before reading }
  WriteFlush;
  { all up to the end }
  if Size < 0 then
  begin
    if not FBuffer.TryRead(-1, Data) then
      { the UTF decoders are BufferedIncrementalDecoders, which add the
        input to what they hold; the others hand it to C }
      if LowerCase(Copy(FEncoding, 1, 1)) = 'u' then
        raise EPyTypeError.Create('can''t concat NoneType to bytes')
      else
        raise EPyTypeError.Create(
          'a bytes-like object is required, not ''NoneType''');
    Text := FDecoder.Decode(Data, True);
    Result := GetDecodedChars(-1, Count) + Text;
    if FHasSnapshot then
    begin
      ClearDecoded;
      ClearSnapshot;
    end;
    Exit;
  end;
  Remaining := Size;
  Result := GetDecodedChars(Size, Count);
  Dec(Remaining, Count);
  { part by part }
  while Remaining > 0 do
  begin
    Again := False;
    More := True;
    try
      More := ReadChunk(Remaining);
    except
      on E: Exception do
        if TrapEintr(E) then
          Again := True
        else
          raise;
    end;
    if Again then
      Continue;
    { the end of the file }
    if not More then
      Break;
    Part := GetDecodedChars(Remaining, Count);
    Result := Result + Part;
    Dec(Remaining, Count);
  end;
end;

{ _textiowrapper_readline; offsets are bytes, limits characters }
function TTextIOWrapper.WrapperReadLine(Limit: Int64): string;
var
  Line, Remaining, Done: string;
  HasRemaining, HasLine, More, Again: Boolean;
  Start, EndPos, Chunked, OffBytes, OffChars, Consumed, LineLen: Int64;
  P: PByte;

  { cuts EndPos to the limit if the line reaches it }
  function HitLimit: Boolean;
  begin
    Result := (Limit >= 0) and
      (CpCount(P + Start, EndPos - Start) + Chunked >= Limit);
    if Result then
      EndPos := Start + CpBytes(P + Start, LineLen - Start,
        Limit - Chunked);
  end;

begin
  CheckClosed;
  WriteFlush;
  Chunked := 0;
  Done := '';
  Remaining := '';
  HasRemaining := False;
  HasLine := False;
  Line := '';
  Start := 0;
  EndPos := 0;
  OffBytes := 0;
  OffChars := 0;
  P := nil;
  while True do
  begin
    More := True;
    { nothing left, so read the next part }
    while not FHasDecoded or (FDecoded = '') do
    begin
      Again := False;
      try
        More := ReadChunk(0);
      except
        on E: Exception do
          if TrapEintr(E) then
            Again := True
          else
            raise;
      end;
      if Again then
        Continue;
      if not More then
        Break;
    end;
    if not More then
    begin
      { end of file }
      ClearDecoded;
      ClearSnapshot;
      Break;
    end;
    { usually the line starts in this part }
    if not HasRemaining then
    begin
      Line := FDecoded;
      Start := FUsedBytes;
      OffBytes := 0;
      OffChars := 0;
    end
    else
    begin
      { join it with what was put aside }
      OffBytes := Length(Remaining);
      OffChars := StrCpCount(Remaining);
      Line := Remaining + FDecoded;
      Start := 0;
      Remaining := '';
      HasRemaining := False;
    end;
    HasLine := True;
    P := PByte(PChar(Line));
    LineLen := Length(Line);
    EndPos := FindLineEnding(FReadTranslate, FReadUniversal, FReadNl,
      P + Start, False, LineLen - Start, Consumed);
    { found }
    if EndPos >= 0 then
    begin
      Inc(EndPos, Start);
      HitLimit;
      Break;
    end;
    EndPos := Start + Consumed;
    { the limit is reached without a line end }
    if HitLimit then
      Break;
    if EndPos > Start then
    begin
      { no line end yet: put this part aside }
      Done := Done + Copy(Line, Start + 1, EndPos - Start);
      if Limit >= 0 then
        Inc(Chunked, CpCount(P + Start, EndPos - Start));
    end;
    { a last character that may be half of a line end }
    if EndPos < LineLen then
    begin
      Remaining := Copy(Line, EndPos + 1, LineLen - EndPos);
      HasRemaining := True;
    end;
    HasLine := False;
    ClearDecoded;
  end;
  if HasLine then
  begin
    { the line ends in the current buffer }
    if OffBytes = 0 then
      Inc(FUsedChars, CpCount(P + Start, EndPos - Start))
    else
      FUsedChars := CpCount(P, EndPos) - OffChars;
    FUsedBytes := EndPos - OffBytes;
    if (Start > 0) or (EndPos < Length(Line)) then
      Line := Copy(Line, Start + 1, EndPos - Start);
  end
  else
    Line := '';
  if (Done = '') and not HasRemaining then
    Result := Line
  else
    Result := Done + Remaining + Line;
end;

function TTextIOWrapper.ReadLine(Limit: Int64): string;
begin
  CheckAttached;
  Result := WrapperReadLine(Limit);
end;

function TTextIOWrapper.NextLine(out Line: string): Boolean;
begin
  Line := '';
  CheckAttached;
  { with line after line the place is not kept }
  FTelling := False;
  Line := ReadLine(-1);
  Result := Line <> '';
  { the end, so the place can be told again }
  if not Result then
  begin
    ClearSnapshot;
    FTelling := FSeekable;
  end;
end;

{ _textiowrapper_decoder_setstate: the start of the stream is a reset,
  because the state of some decoders there is not (b'', 0) }
procedure TTextIOWrapper.DecoderSetState(const C: TTextCookie);
begin
  if (C.StartPos = 0) and (C.DecFlags = 0) then
    FDecoder.Reset
  else
  begin
    FDecoder.SetState(nil);
    FDecoder.SetStateFlags(C.DecFlags);
  end;
end;

procedure TTextIOWrapper.EncoderReset(AtStart: Boolean);
begin
  if AtStart then
    FEncoder.Reset
  else
    FEncoder.SetStateFlags(0);
  FStartOfStream := AtStart;
end;

function TTextIOWrapper.SeekCookie(const Cookie: TTextCookie;
  Whence: Integer): TTextCookie;
var
  { all bytes that it kept }
  Data: TByteArray;
  Text: string;
begin
  CheckAttached;
  CheckClosed;
  if not FSeekable then
    Unsupported('underlying stream is not seekable');
  Result := Cookie;
  { only few places can be reached }
  case Whence of
    SEEK_SET:
      ;
    SEEK_CUR:
      begin
        if not OnlyPos(Cookie) or (Cookie.StartPos <> 0) then
          Unsupported('can''t do nonzero cur-relative seeks');
        { brings the buffer to the current position }
        Result := TellCookie;
      end;
    SEEK_END:
      begin
        if not OnlyPos(Cookie) or (Cookie.StartPos <> 0) then
          Unsupported('can''t do nonzero end-relative seeks');
        Flush;
        ClearDecoded;
        ClearSnapshot;
        if FDecoder <> nil then
          FDecoder.Reset;
        Result := PosCookie(FBuffer.Seek(0, 2));
        if FEncoder <> nil then
          EncoderReset(Result.StartPos = 0);
        Exit;
      end;
  else
    raise EPyValueError.CreateFmt(
      'invalid whence (%d, should be 0, 1 or 2)', [Whence]);
  end;
  if OnlyPos(Result) and (Result.StartPos < 0) then
    raise EPyValueError.CreateFmt('negative seek position %d',
      [Result.StartPos]);
  Flush;
  { go back to the safe start point and replay read(chars_to_skip) }
  FBuffer.Seek(Result.StartPos);
  ClearDecoded;
  ClearSnapshot;
  if FDecoder <> nil then
    DecoderSetState(Result);
  { the place lies inside of a part }
  if Result.CharsToSkip <> 0 then
  begin
    if FDecoder = nil then
      Unsupported('not readable');
    if not FBuffer.TryRead(Result.BytesToFeed, Data) then
      raise EPyTypeError.Create('underlying read() should have returned ' +
        'a bytes object, not ''NoneType''');
    FHasSnapshot := True;
    FSnapFlags := Result.DecFlags;
    FSnapInput := Data;
    Text := FDecoder.Decode(Data, Result.NeedEof);
    SetDecoded(Text);
    { the file has changed }
    if FDecodedChars < Result.CharsToSkip then
      raise EPyOSError.Create('can''t restore logical file position');
    FUsedChars := Result.CharsToSkip;
    FUsedBytes := CpBytes(PByte(PChar(FDecoded)), Length(FDecoded),
      FUsedChars);
  end
  else
  begin
    FHasSnapshot := True;
    FSnapFlags := Result.DecFlags;
    FSnapInput := nil;
  end;
  if FEncoder <> nil then
    EncoderReset((Result.StartPos = 0) and (Result.DecFlags = 0));
end;

function TTextIOWrapper.TellCookie: TTextCookie;
var
  C: TTextCookie;
  Skip, Decoded, SkipBytes, SkipBack, I, N, BufLen: Int64;
  Input, Saved: TByteArray;
  SavedFlags: Int64;

  function DecodeCount(Start, Count: Int64): Int64;
  begin
    Result := StrCpCount(FDecoder.Decode(Copy(Input, Start, Count)));
  end;

begin
  CheckAttached;
  CheckClosed;
  if not FSeekable then
    Unsupported('underlying stream is not seekable');
  { lines are being read, and the place is not known }
  if not FTelling then
    raise EPyOSError.Create('telling position disabled by next() call');
  WriteFlush;
  Flush;
  C := PosCookie(FBuffer.Tell);
  { the place of the buffer is right }
  if (FDecoder = nil) or not FHasSnapshot then
    Exit(C);
  { back to the snapshot point }
  Input := FSnapInput;
  C.DecFlags := FSnapFlags;
  Dec(C.StartPos, Length(Input));
  { nothing was taken from it yet }
  if FUsedChars = 0 then
    Exit(C);
  Skip := FUsedChars;
  { the decoder is used for tests, so keep its state }
  Saved := FDecoder.GetState;
  SavedFlags := FDecoder.GetStateFlags;
  try
    { a fast search for a start point close to the current position }
    { a guess from the bytes for each character }
    SkipBytes := Trunc(FB2CRatio * Skip);
    SkipBack := 1;
    while SkipBytes > 0 do
    begin
      DecoderSetState(C);
      Decoded := DecodeCount(0, SkipBytes);
      if Decoded <= Skip then
      begin
        BufLen := Length(FDecoder.GetState);
        if BufLen = 0 then
        begin
          { before the position and nothing buffered in the decoder }
          C.DecFlags := LongInt(FDecoder.GetStateFlags and $7FFFFFFF);
          Dec(Skip, Decoded);
          Break;
        end;
        { back by the buffered amount, and reset the heuristic }
        Dec(SkipBytes, BufLen);
        SkipBack := 1;
      end
      else
      begin
        { too far ahead }
        Dec(SkipBytes, SkipBack);
        SkipBack := SkipBack * 2;
      end;
    end;
    { no such place, so start at the snapshot }
    if SkipBytes <= 0 then
    begin
      SkipBytes := 0;
      DecoderSetState(C);
    end;
    Inc(C.StartPos, SkipBytes);
    C.CharsToSkip := Skip;
    if Skip > 0 then
    begin
      { feed one byte at a time, noting the nearest safe start point }
      Decoded := 0;
      I := SkipBytes;
      while I < Length(Input) do
      begin
        N := DecodeCount(I, 1);
        Inc(Decoded, N);
        Inc(C.BytesToFeed);
        { nothing is kept back, so it is safe to start here }
        if (Decoded <= Skip) and (FDecoder.GetState = nil) then
        begin
          Inc(C.StartPos, C.BytesToFeed);
          Dec(Skip, Decoded);
          C.DecFlags := LongInt(FDecoder.GetStateFlags and $7FFFFFFF);
          C.BytesToFeed := 0;
          Decoded := 0;
        end;
        { far enough }
        if Decoded >= Skip then
          Break;
        Inc(I);
      end;
      if I = Length(Input) then
      begin
        { not enough decoded data: signal EOF to get more }
        Inc(Decoded, StrCpCount(FDecoder.Decode(nil, True)));
        C.NeedEof := True;
        if Decoded < Skip then
          raise EPyOSError.Create(
            'can''t reconstruct logical file position');
      end;
    end;
  { as if nothing had happened }
  finally
    FDecoder.SetState(Saved);
    FDecoder.SetStateFlags(SavedFlags);
  end;
  C.CharsToSkip := Skip;
  Result := C;
end;

function NarrowCookie(const C: TTextCookie): Int64;
begin
  { more than a plain number is needed }
  if not OnlyPos(C) then
    raise EPyOverflowError.Create('the position ' + CookieToStr(C) +
      ' does not fit in 64 bits; use TellCookie');
  Result := C.StartPos;
end;

function TTextIOWrapper.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  Result := NarrowCookie(SeekCookie(PosCookie(Offset), Whence));
end;

function TTextIOWrapper.Tell: Int64;
begin
  Result := NarrowCookie(TellCookie);
end;

function TTextIOWrapper.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  CheckAttached;
  Flush;
  Result := FBuffer.TruncateTo(HasSize, Size);
end;

procedure TTextIOWrapper.Flush;
begin
  CheckAttached;
  CheckClosed;
  FTelling := FSeekable;
  WriteFlush;
  FBuffer.Flush;
end;

procedure TTextIOWrapper.Close;
var
  Saved: TObject;
begin
  CheckAttached;
  { closed already }
  if FBuffer.Closed then
    Exit;
  Saved := nil;
  try
    Flush;
  except
    { keep the error, as the file must be closed all the same }
    Saved := TObject(AcquireExceptionObject);
  end;
  try
    FBuffer.Close;
  except
    Saved.Free;
    raise;
  end;
  if Saved <> nil then
    raise Saved;
end;

function TTextIOWrapper.GetClosed: Boolean;
begin
  CheckAttached;
  Result := FBuffer.Closed;
end;

function TTextIOWrapper.Seekable: Boolean;
begin
  CheckAttached;
  Result := FBuffer.Seekable;
end;

function TTextIOWrapper.Readable: Boolean;
begin
  CheckAttached;
  Result := FBuffer.Readable;
end;

function TTextIOWrapper.Writable: Boolean;
begin
  CheckAttached;
  Result := FBuffer.Writable;
end;

function TTextIOWrapper.Fileno: PtrInt;
begin
  CheckAttached;
  Result := FBuffer.Fileno;
end;

function TTextIOWrapper.IsATTY: Boolean;
begin
  CheckAttached;
  Result := FBuffer.IsATTY;
end;

function TTextIOWrapper.Newlines: TStringArray;
begin
  CheckAttached;
  Result := nil;
  { only that one counts them }
  if FDecoder is TIncrementalNewlineDecoder then
    Result := TIncrementalNewlineDecoder(FDecoder).Newlines;
end;

function TTextIOWrapper.GetEncoding: string;
begin
  Result := FEncoding;
end;

function TTextIOWrapper.GetErrors: string;
begin
  Result := FErrors;
end;

function TTextIOWrapper.TryName(out AName, ARepr: string): Boolean;
begin
  AName := '';
  ARepr := '';
  CheckAttached;
  Result := FBuffer.TryName(AName, ARepr);
  if not Result then
    FBuffer.NoAttribute('name');
end;

function TTextIOWrapper.TryMode(out AMode: string): Boolean;
begin
  AMode := FMode;
  Result := FHasMode;
end;

procedure TTextIOWrapper.SetMode(const AMode: string);
begin
  FHasMode := True;
  FMode := AMode;
end;

function TTextIOWrapper.Repr: string;
var
  N, R: string;
begin
  Result := '<_io.TextIOWrapper';
  { the text must work for a closed file too }
  try
    if TryName(N, R) then
      Result := Result + ' name=' + R;
  except
    on E: EPyAttributeError do
      ;
    on E: EPyValueError do
      ;
  end;
  if FHasMode then
    Result := Result + ' mode=' + PythonReprStr(FMode);
  Result := Result + ' encoding=' + PythonReprStr(FEncoding) + '>';
end;

function TTextIOWrapper.GetChunkSize: Int64;
begin
  CheckAttached;
  Result := FChunkSize;
end;

procedure TTextIOWrapper.SetChunkSize(N: Int64);
begin
  CheckAttached;
  if N <= 0 then
    raise EPyValueError.Create('a strictly positive integer is required');
  FChunkSize := N;
end;

{ ---- StringIO ---- }

type
  TUcs4Array = array of LongWord;

function Utf8ToUcs4(const S: string): TUcs4Array;
var
  I, N, K, L: SizeInt;
  B: Byte;
  Cp: LongWord;
begin
  Result := nil;
  L := Length(S);
  SetLength(Result, L);
  N := 0;
  I := 1;
  while I <= L do
  begin
    { the first byte tells how many follow }
    B := Ord(S[I]);
    if B < $80 then
      Result[N] := B
    else
    begin
      if B >= $F0 then
      begin
        K := 3;
        Cp := B and 7;
      end
      else if B >= $E0 then
      begin
        K := 2;
        Cp := B and 15;
      end
      else
      begin
        K := 1;
        Cp := B and 31;
      end;
      { as many as there are, but not more }
      while (K > 0) and (I < L) and ((Ord(S[I + 1]) and $C0) = $80) do
      begin
        Inc(I);
        Cp := (Cp shl 6) or (Ord(S[I]) and 63);
        Dec(K);
      end;
      if (K > 0) or (B < $C0) then
        Cp := $FFFD;   { not UTF-8 }
      Result[N] := Cp;
    end;
    Inc(I);
    Inc(N);
  end;
  SetLength(Result, N);
end;

function Ucs4ToUtf8(P: PLongWord; Count: Int64): string;
var
  { a for loop cannot have an Int64 on 32-bit systems }
  I, O: SizeInt;
  C: LongWord;
begin
  Result := '';
  O := 0;
  { count first, so that the room is taken only once }
  for I := 0 to Count - 1 do
    case P[I] of
      0..$7F: Inc(O);
      $80..$7FF: Inc(O, 2);
      $800..$FFFF: Inc(O, 3);
    else
      Inc(O, 4);
    end;
  SetLength(Result, O);
  O := 1;
  for I := 0 to Count - 1 do
  begin
    C := P[I];
    if C < $80 then
    begin
      Result[O] := Chr(C);
      Inc(O);
    end
    else if C < $800 then
    begin
      Result[O] := Chr($C0 or (C shr 6));
      Result[O + 1] := Chr($80 or (C and 63));
      Inc(O, 2);
    end
    else if C < $10000 then
    begin
      Result[O] := Chr($E0 or (C shr 12));
      Result[O + 1] := Chr($80 or ((C shr 6) and 63));
      Result[O + 2] := Chr($80 or (C and 63));
      Inc(O, 3);
    end
    else
    begin
      Result[O] := Chr($F0 or ((C shr 18) and 7));
      Result[O + 1] := Chr($80 or ((C shr 12) and 63));
      Result[O + 2] := Chr($80 or ((C shr 6) and 63));
      Result[O + 3] := Chr($80 or (C and 63));
      Inc(O, 4);
    end;
  end;
end;

constructor TStringIO.Create(const Initial: string; const Newline: string);
begin
  inherited Create;
  ValidateNewline(Newline, True);
  { None is not the same as an empty text }
  if Newline <> NewlineNone then
    FReadNl := Newline;
  FReadUniversal := FReadNl = '';
  FReadTranslate := Newline = NewlineNone;
  { newline=None would translate to os.linesep, which is pointless here }
  { only then does a line end change }
  if (FReadNl <> '') and (FReadNl[1] = #13) then
    FWriteNl := FReadNl;
  if FReadUniversal then
    FDecoder := TIncrementalNewlineDecoder.Create(nil, FReadTranslate);
  { room for the zero behind the text }
  Reserve(0);
  if Initial <> '' then
    WriteText(Initial);
  { it can be read from the start }
  FPos := 0;
  FOk := True;
end;

destructor TStringIO.Destroy;
begin
  FDecoder.Free;
  inherited Destroy;
end;

function TStringIO.PyClass: string;
begin
  Result := '_io.StringIO';
end;

procedure TStringIO.NeedOpen;
begin
  if FClosed then
    raise EPyValueError.Create('I/O operation on closed file');
end;

function TStringIO.GetClosed: Boolean;
begin
  Result := FClosed;
end;

{ resize_buffer: one element more is kept for the line end search }
procedure TStringIO.Reserve(Size: Int64);
var
  Alloc: Int64;
begin
  Inc(Size);
  Alloc := Length(FBuf);
  { it fits, and not too much is wasted }
  if (Size < Alloc) and (Size >= Alloc div 2) then
    Exit;
  { grow in large steps }
  if (Size >= Alloc) and (Size <= 2 * Alloc) then
    Alloc := 2 * Size
  else
    Alloc := Size + 8;
  SetLength(FBuf, Alloc);
end;

procedure TStringIO.WriteText(const S: string);
var
  Text: string;
  U: TUcs4Array;
  Len: Int64;
begin
  if FDecoder <> nil then
    Text := FDecoder.DecodeText(S, True)
  else
    Text := S;
  if FWriteNl <> '' then
    Text := ReplaceLf(Text, FWriteNl);
  U := Utf8ToUcs4(Text);
  Len := Length(U);
  if FPos > High(Int64) div 8 - Len then
    raise EPyOverflowError.Create('new position too large');
  { make room for all }
  if FPos + Len > FSize then
    Reserve(FPos + Len);
  { the gap behind the old end is filled with zeros }
  if FPos > FSize then
    FillChar(FBuf[FSize], (FPos - FSize) * SizeOf(LongWord), 0);
  if Len > 0 then
    Move(U[0], FBuf[FPos], Len * SizeOf(LongWord));
  Inc(FPos, Len);
  if FSize < FPos then
    FSize := FPos;
end;

function TStringIO.Slice(Start, Count: Int64): string;
begin
  if Count <= 0 then
    Exit('');
  Result := Ucs4ToUtf8(@FBuf[Start], Count);
end;

function TStringIO.GetValue: string;
begin
  NeedOpen;
  Result := Slice(0, FSize);
end;

function TStringIO.Tell: Int64;
begin
  NeedOpen;
  Result := FPos;
end;

function TStringIO.Read(Size: Int64): string;
var
  N: Int64;
begin
  NeedOpen;
  N := FSize - FPos;
  { give only what is there }
  if (Size < 0) or (Size > N) then
  begin
    Size := N;
    if Size < 0 then
      Size := 0;
  end;
  Result := Slice(FPos, Size);
  Inc(FPos, Size);
end;

function TStringIO.DoReadLine(Limit: Int64): string;
var
  Len, Consumed: Int64;
  Old: LongWord;
begin
  if FPos >= FSize then
    Exit('');
  if (Limit < 0) or (Limit > FSize - FPos) then
    Limit := FSize - FPos;
  { the search needs a zero behind the text }
  Old := FBuf[FPos + Limit];
  FBuf[FPos + Limit] := 0;
  Len := FindLineEnding(FReadTranslate, FReadUniversal, FReadNl,
    @FBuf[FPos], True, Limit, Consumed);
  FBuf[FPos + Limit] := Old;
  { no line end, so take all }
  if Len < 0 then
    Len := Limit;
  Result := Slice(FPos, Len);
  Inc(FPos, Len);
end;

function TStringIO.ReadLine(Limit: Int64): string;
begin
  NeedOpen;
  Result := DoReadLine(Limit);
end;

function TStringIO.NextLine(out Line: string): Boolean;
begin
  Line := '';
  NeedOpen;
  Line := ReadLine(-1);
  Result := Line <> '';
end;

function TStringIO.TruncateTo(HasSize: Boolean; Size: Int64): Int64;
begin
  NeedOpen;
  if not HasSize then
    Size := FPos;
  if Size < 0 then
    raise EPyValueError.CreateFmt('Negative size value %d', [Size]);
  if Size < FSize then
  begin
    Reserve(Size);
    FSize := Size;
  end;
  Result := Size;
end;

function TStringIO.Seek(Offset: Int64; Whence: Integer): Int64;
begin
  NeedOpen;
  if (Whence < 0) or (Whence > 2) then
    raise EPyValueError.CreateFmt(
      'Invalid whence (%d, should be 0, 1 or 2)', [Whence]);
  if (Offset < 0) and (Whence = 0) then
    raise EPyValueError.CreateFmt('Negative seek position %d', [Offset]);
  if (Whence <> 0) and (Offset <> 0) then
    { only 0 is allowed there }
    raise EPyOSError.Create('Can''t do nonzero cur-relative seeks');
  case Whence of
    0: FPos := Offset;
    2: FPos := FSize;
  end;
  Result := FPos;
end;

function TStringIO.Write(const S: string): Int64;
begin
  NeedOpen;
  if S <> '' then
    WriteText(S);
  Result := StrCpCount(S);
end;

procedure TStringIO.Close;
begin
  FClosed := True;
  FBuf := nil;
end;

function TStringIO.Seekable: Boolean;
begin
  NeedOpen;
  Result := True;
end;

function TStringIO.Readable: Boolean;
begin
  NeedOpen;
  Result := True;
end;

function TStringIO.Writable: Boolean;
begin
  NeedOpen;
  Result := True;
end;

function TStringIO.Newlines: TStringArray;
begin
  NeedOpen;
  Result := nil;
  if FDecoder <> nil then
    Result := FDecoder.Newlines;
end;

function TStringIO.LineBuffering: Boolean;
begin
  NeedOpen;
  Result := False;
end;

{ ---- a TStream over a bytes stream ---- }

constructor TIOStream.Create(ASource: TBinaryIOBase; AOwnsSource: Boolean);
begin
  inherited Create;
  FSource := ASource;
  FOwnsSource := AOwnsSource;
end;

destructor TIOStream.Destroy;
begin
  if FOwnsSource then
    FSource.Free;
  inherited Destroy;
end;

procedure TIOStream.SetSize(const NewSize: Int64);
begin
  FSource.Truncate(NewSize);
end;

function TIOStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  if Count <= 0 then
    Exit(0);
  Result := LongInt(FSource.ReadInto(@Buffer, Count));
  { a TStream knows no such answer }
  if Result = IONone then
    Result := 0;
end;

function TIOStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  if Count <= 0 then
    Exit(0);
  Result := LongInt(FSource.WriteBuf(@Buffer, Count));
  if Result = IONone then
    Result := 0;
end;

function TIOStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  { TStream.Position asks for the place, which any stream can answer }
  if (Origin = soCurrent) and (Offset = 0) then
    Exit(FSource.Tell);
  Result := FSource.Seek(Offset, Ord(Origin));
end;

{ ---- open() ---- }

function DoOpen(const FileName: string; ByName: Boolean; Fd: PtrInt;
  const Mode: string; Buffering: Integer; const Encoding, Errors,
  Newline: string; CloseFd: Boolean; Opener: TIOOpener): TIOBase;
var
  I: Integer;
  Creating, Reading, Writing, Appending, Updating: Boolean;
  Text, Binary, LineBuffering, IsATTY: Boolean;
  RawMode, TextEncoding: string;
  Raw: TRawIOBase;
  Block: Integer;
  Buffer: TBinaryIOBase;
  Wrapper: TTextIOWrapper;

  procedure Invalid(const Msg: string);
  begin
    raise EPyValueError.Create(Msg);
  end;

begin
  Creating := False;
  Reading := False;
  Writing := False;
  Appending := False;
  Updating := False;
  Text := False;
  Binary := False;
  for I := 1 to Length(Mode) do
  begin
    case Mode[I] of
      'x': Creating := True;
      'r': Reading := True;
      'w': Writing := True;
      'a': Appending := True;
      '+': Updating := True;
      't': Text := True;
      'b': Binary := True;
    else
      Invalid('invalid mode: ''' + Mode + '''');
    end;
    { the same letter a second time }
    if Pos(Mode[I], Copy(Mode, I + 1, Length(Mode))) > 0 then
      Invalid('invalid mode: ''' + Mode + '''');
  end;
  { without the letters that only text files need }
  RawMode := '';
  if Creating then
    RawMode := RawMode + 'x';
  if Reading then
    RawMode := RawMode + 'r';
  if Writing then
    RawMode := RawMode + 'w';
  if Appending then
    RawMode := RawMode + 'a';
  if Updating then
    RawMode := RawMode + '+';
  { look for all that does not fit together }
  if Text and Binary then
    Invalid('can''t have text and binary mode at once');
  if Ord(Creating) + Ord(Reading) + Ord(Writing) + Ord(Appending) > 1 then
    Invalid('must have exactly one of create/read/write/append mode');
  if Binary and (Encoding <> '') then
    Invalid('binary mode doesn''t take an encoding argument');
  if Binary and (Errors <> '') then
    Invalid('binary mode doesn''t take an errors argument');
  if Binary and (Newline <> NewlineNone) then
    Invalid('binary mode doesn''t take a newline argument');
  TextEncoding := Encoding;
  Raw := nil;
  {$IFDEF WINDOWS}
  { the console has a class of its own and is always UTF-8 }
  if ByName and (ConsoleTypeOfName(FileName) <> #0) then
    Raw := TWindowsConsoleIO.Create(FileName, RawMode, CloseFd)
  else if not ByName and (Fd >= 0) and (ConsoleTypeOf(OsHandle(Fd)) <> #0)
  then
    Raw := TWindowsConsoleIO.CreateFd(Fd, RawMode);
  if Raw <> nil then
    TextEncoding := 'utf-8';
  {$ENDIF}
  if Raw = nil then
    if ByName then
      Raw := TFileIO.Create(FileName, RawMode, CloseFd, Opener)
    else
      Raw := TFileIO.CreateFd(Fd, RawMode, CloseFd);
  Block := DEFAULT_BUFFER_SIZE;
  if Raw is TFileIO then
    Block := TFileIO(Raw).BlkSize;
  { what has to be closed and freed on failure }
  Result := Raw;
  try
    { the console shows each line at once }
    IsATTY := (Buffering < 0) and Raw.IsATTY;
    LineBuffering := (Buffering = 1) or IsATTY;
    if LineBuffering then
      Buffering := -1;
    if Buffering < 0 then
      Buffering := Block;
    { 0 means without a buffer }
    if Buffering = 0 then
    begin
      { text always needs one }
      if not Binary then
        Invalid('can''t have unbuffered text I/O');
      Exit;
    end;
    { the class follows from the mode }
    if Updating then
      Buffer := TBufferedRandom.Create(Raw, Buffering)
    else if Creating or Writing or Appending then
      Buffer := TBufferedWriter.Create(Raw, Buffering)
    else
      Buffer := TBufferedReader.Create(Raw, Buffering);
    Result := Buffer;
    if Binary then
      Exit;
    Wrapper := TTextIOWrapper.Create(Buffer, TextEncoding, Errors, Newline,
      LineBuffering);
    Result := Wrapper;
    Wrapper.SetMode(Mode);
  except
    { freeing closes it }
    Result.Free;
    Result := nil;
    raise;
  end;
end;

function IoOpen(const FileName: string; const Mode: string;
  Buffering: Integer; const Encoding: string; const Errors: string;
  const Newline: string; CloseFd: Boolean; Opener: TIOOpener): TIOBase;
begin
  Result := DoOpen(FileName, True, -1, Mode, Buffering, Encoding, Errors,
    Newline, CloseFd, Opener);
end;

function IoOpenFd(Fd: PtrInt; const Mode: string; Buffering: Integer;
  const Encoding: string; const Errors: string; const Newline: string;
  CloseFd: Boolean): TIOBase;
begin
  Result := DoOpen('', False, Fd, Mode, Buffering, Encoding, Errors,
    Newline, CloseFd, nil);
end;

function OpenText(const FileName: string; const Mode: string;
  const Encoding: string; const Errors: string; const Newline: string;
  Buffering: Integer): TTextIOWrapper;
begin
  if Pos('b', Mode) > 0 then
    raise EPyValueError.Create('OpenText needs a text mode, not ''' +
      Mode + '''');
  Result := TTextIOWrapper(IoOpen(FileName, Mode, Buffering, Encoding,
    Errors, Newline));
end;

function OpenBinary(const FileName: string; const Mode: string;
  Buffering: Integer): TBinaryIOBase;
begin
  if Pos('b', Mode) = 0 then
    raise EPyValueError.Create('OpenBinary needs a binary mode, not ''' +
      Mode + '''');
  Result := TBinaryIOBase(IoOpen(FileName, Mode, Buffering));
end;

function OpenCode(const Path: string): TBinaryIOBase;
begin
  Result := OpenBinary(Path, 'rb');
end;

end.
