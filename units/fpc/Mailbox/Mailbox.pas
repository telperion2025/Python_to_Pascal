unit Mailbox;

{ Mailbox - Pascal port of Python's mailbox module.

  Transliterated from CPython 3.12 Lib/mailbox.py (PSF licence): the
  Mailbox base class and its dict-like methods; Maildir (tmp/new/cur
  delivery, unique names, the _refresh/_lookup table of contents,
  folders, clean); _singlefileMailbox (table of contents, deferred
  rewrite on flush, external-clash detection, temp file + rename,
  lockf + dot locking); mbox and MMDF; MH (numbered files,
  .mh_sequences reading/writing, pack, folders, locking); Babyl (label
  lines, original/visible header blocks); and the message classes
  Message, MaildirMessage, mboxMessage, MMDFMessage, MHMessage and
  BabylMessage with every _explain_to conversion. The helpers
  _lock_file, _unlock_file, _create_carefully, _create_temporary,
  _sync_flush and _sync_close are translated too.

  mailbox builds on the email package (compat32 policy). This unit
  carries its own translation of the parts mailbox uses for a message
  with one text: FeedParser's header/body split (headerRE, unix-from
  and misplaced-envelope handling, missing-separator and
  continuation defects, Compat32.header_source_parse) and
  BytesGenerator flattening, by default with maxheaderlen=0 as mailbox
  has it, or folding headers as smtplib does (Compat32._fold over
  email.header.Header.encode with its _ValueFormatter/_Accumulator
  line handling, the embedded-header check, from-mangling and the
  universal-newline _write_lines). The unit Email does all the rest:
  the parts of multipart/* and message/* messages, which are split when
  they are read and written part by part, and as_string.

  Documented adaptations and gaps:
  - Messages are byte strings: a header value or payload byte >= 0x80
    stands for CPython's surrogate-escaped byte. Header values are
    returned raw (CPython's Message.get wraps such values in an
    unknown-8bit Header object). Values set through the API are treated
    the same way. ToEmail gives the same message as an Email.TMessage,
    which has the rest of the API of email.message.Message: decoded
    payloads, Header objects, parameters, walk and so on. CreateFromEmail
    takes one, with the text of each header value.
  - The payload of a message with parts is a list in CPython. Here
    IsMultipart, PartCount, GetPayloadItem and Attach work on the list,
    whose parts are of the class Email.TMessage and belong to the
    message; GetPayload is the text of the parts as they are written.
  - Keys are Int64 for mbox/MMDF/Babyl/MH and strings for Maildir, so
    the dict-like methods live on TIntKeyMailbox and TMaildir rather
    than one base class.
  - Message sources are TMbSource records (message object, bytes,
    ASCII-only text, or a TStream standing for a binary file); the
    factory hook takes a TStream.
  - get_file returns a TMemoryStream holding what CPython's
    _ProxyFile/_PartialFile would read, not a lazy proxy.
  - Babyl.get_labels and the Labels: line of the options header list
    labels in first-seen order (CPython uses set order, which is not
    fixed). Labels read from a Babyl file are bytes in CPython; they
    are kept with IsBytes=True so the CPython consequences follow
    (they never compare equal to str labels, and writing them raises
    AttributeError "'bytes' object has no attribute 'encode'").
  - Two CPython 3.12 behaviours are reproduced as they are: Babyl
    writes an empty visible-header block for BabylMessage objects
    (vis_buffer is not rewound), and get_message/get_bytes then fail
    with AssertionError when the body has no blank line.
  - next() is Next, which gives nil at the end. MaildirColon is the class
    attribute Maildir.colon, and LineSep is the module global linesep (os.linesep,
    so CRLF on Windows); both are variables so a caller can change them
    as a Python program can.
  - Python exceptions raised by the translated code map to
    EMailboxPyError subclasses whose PyName is the CPython class
    (KeyError, ValueError, FileNotFoundError, ...) and whose Message
    is CPython's str() of the exception.
  - On Windows there is no fcntl, as in CPython: only dot locking.
    os.link/os.rename/os.utime map to CreateHardLinkW / MoveFileW /
    SetFileTime. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  Email, SysUtils, Classes, PyTypes;

type
  { Root of the exceptions raised by this unit. PyName is the CPython
    exception class; Message is CPython's str() of it. }
  EMailboxPyError = class(Exception)
  public
    PyName: string;
    Errno: Integer;
    constructor CreatePy(const APyName, AMsg: string);
  end;
  { mailbox.Error and its subclasses }
  EMailboxError = class(EMailboxPyError);
  ENoSuchMailboxError = class(EMailboxError);
  ENotEmptyError = class(EMailboxError);
  EExternalClashError = class(EMailboxError);
  EFormatError = class(EMailboxError);
  { Python built-in exceptions }
  EMailboxKeyError = class(EMailboxPyError);
  EMailboxValueError = class(EMailboxPyError);
  EMailboxTypeError = class(EMailboxPyError);
  EMailboxOSError = class(EMailboxPyError);
  EMailboxAssertionError = class(EMailboxPyError);
  EMailboxAttributeError = class(EMailboxPyError);
  EMailboxUnicodeError = class(EMailboxPyError);
  EMailboxHeaderParseError = class(EMailboxPyError);

  TMailboxHeader = record
    Name: string;
    Value: string;
  end;
  TMailboxHeaderArray = array of TMailboxHeader;

  { A Babyl label: Text, and IsBytes for labels read from a file
    (bytes objects in CPython). }
  TMbLabel = record
    Text: string;
    IsBytes: Boolean;
  end;
  TMbLabelArray = array of TMbLabel;

  TMailboxMessage = class;
  TMailboxMessageClass = class of TMailboxMessage;

  { mailbox.Message (an email.message.Message, compat32) }
  TMailboxMessage = class
  private
    FHeaders: TMailboxHeaderArray;
    FPayload: string;
    FHasPayload: Boolean;
    { the payload when it is a list, or nil: a message of Email with those
      parts. Its headers and its first line are only up to date after
      SyncToEmail. }
    FEmail: Email.TMessage;
    FUnixFrom: string;
    FHasUnixFrom: Boolean;
    procedure SyncToEmail(Target: Email.TMessage);
    procedure SyncFromEmail(Source: Email.TMessage);
    { is the main type multipart or message? All others have one text. }
    function MayHaveParts: Boolean;
    { flattens M, which has the headers of this message, with the unit
      Email }
    function EmailFlatten(M: Email.TMessage; MangleFrom, UnixFrom: Boolean;
      MaxHeaderLen: Integer; const Eol: string): string;
    function FlattenParts(MangleFrom, UnixFrom: Boolean;
      MaxHeaderLen: Integer; const Eol: string): string;
  protected
    procedure InitDefaults; virtual;
    procedure PrepareFrom(Src: TMailboxMessage); virtual;
    procedure BecomeMessage(Src: TMailboxMessage);
  public
    constructor Create;
    { Message(bytes) }
    constructor CreateFromBytes(const Data: TByteArray);
    { Message(bytes) from raw bytes held in a string }
    constructor CreateFromString(const Data: string);
    { Message(binary file) }
    constructor CreateFromStream(Stream: TStream);
    { Message(message): copy, then message._explain_to(self) }
    constructor CreateFromMessage(Src: TMailboxMessage);
    { Message(email.message.Message): a copy of Src }
    constructor CreateFromEmail(Src: Email.TMessage);
    destructor Destroy; override;
    { the message as one of the unit Email; the caller owns it }
    function ToEmail: Email.TMessage;
    function Clone: TMailboxMessage;
    procedure ExplainTo(Target: TMailboxMessage); virtual;
    { email.message.Message header access (compat32) }
    function Get(const Name: string; out Value: string): Boolean;
    function GetHeader(const Name: string;
      const DefaultValue: string = ''): string;
    function GetAll(const Name: string): TStringArray;
    function HasHeader(const Name: string): Boolean;
    { msg[name] = value (appends) }
    procedure AddHeader(const Name, Value: string);
    procedure SetItem(const Name, Value: string);
    { replace_header: KeyError(name.lower()) when missing }
    procedure ReplaceHeader(const Name, Value: string);
    { del msg[name]: removes every match, no error }
    procedure DelHeader(const Name: string);
    function Keys: TStringArray;
    function Values: TStringArray;
    function HeaderCount: Integer;
    function HeaderName(I: Integer): string;
    function HeaderValue(I: Integer): string;
    function Headers: TMailboxHeaderArray;
    function HasPayload: Boolean;
    function GetPayload: string;
    procedure SetPayload(const S: string);
    procedure ClearPayload;
    { is the payload a list? }
    function IsMultipart: Boolean;
    function PartCount: Integer;
    { get_payload(I): the message keeps the part, which may be changed }
    function GetPayloadItem(I: Integer): Email.TMessage;
    { attach takes ownership of Part, also when it raises }
    procedure Attach(Part: Email.TMessage);
    function HasUnixFrom: Boolean;
    function GetUnixFrom: string;
    procedure SetUnixFrom(const S: string);
    procedure ClearUnixFrom;
    { BytesGenerator(fp, MangleFrom, 0).flatten(msg, UnixFrom) }
    function Flatten(MangleFrom: Boolean = False;
      UnixFrom: Boolean = False): string;
    { BytesGenerator(fp, MangleFrom, MaxHeaderLen).flatten(msg, UnixFrom,
      linesep=Eol): headers are folded to MaxHeaderLen, 0 for no limit.
      BytesGenerator(fp) of a compat32 message mangles and folds at 78. }
    function FlattenFolded(MangleFrom, UnixFrom: Boolean;
      MaxHeaderLen: Integer; const Eol: string = #10): string;
    function AsBytes: TByteArray;
    { as_string(unixfrom) }
    function AsString(UnixFrom: Boolean = False): string;
    function GetPayloadText: string;
    procedure SetPayloadText(const S: string);
  end;

  TMaildirMessage = class(TMailboxMessage)
  private
    FSubdir: string;
    FInfo: string;
    FDate: Double;
  protected
    procedure InitDefaults; override;
  public
    function GetSubdir: string;
    procedure SetSubdir(const Subdir: string);
    function GetFlags: string;
    procedure SetFlags(const Flags: string);
    procedure AddFlag(const Flag: string);
    procedure RemoveFlag(const Flag: string);
    function GetDate: Double;
    procedure SetDate(Date: Double);
    function GetInfo: string;
    procedure SetInfo(const Info: string);
    procedure ExplainTo(Target: TMailboxMessage); override;
  end;

  { _mboxMMDFMessage }
  TMboxMMDFMessage = class(TMailboxMessage)
  private
    FFrom: string;
  protected
    procedure InitDefaults; override;
    procedure PrepareFrom(Src: TMailboxMessage); override;
  public
    function GetFrom: string;
    { set_from(from_) }
    procedure SetFrom(const AFrom: string);
    { set_from(from_, time.gmtime(UnixSecs)) }
    procedure SetFromTime(const AFrom: string; UnixSecs: Int64);
    { set_from(from_, True) }
    procedure SetFromNow(const AFrom: string);
    function GetFlags: string;
    procedure SetFlags(const Flags: string);
    procedure AddFlag(const Flag: string);
    procedure RemoveFlag(const Flag: string);
    procedure ExplainTo(Target: TMailboxMessage); override;
  end;

  TMboxMessage = class(TMboxMMDFMessage);
  TMMDFMessage = class(TMboxMMDFMessage);

  TMHMessage = class(TMailboxMessage)
  private
    FSequences: TStringArray;
  protected
    procedure InitDefaults; override;
  public
    function GetSequences: TStringArray;
    procedure SetSequences(const Sequences: TStringArray);
    procedure AddSequence(const Sequence: string);
    procedure RemoveSequence(const Sequence: string);
    procedure ExplainTo(Target: TMailboxMessage); override;
  end;

  TBabylMessage = class(TMailboxMessage)
  private
    FLabels: TMbLabelArray;
    FVisible: TMailboxMessage;
  protected
    procedure InitDefaults; override;
  public
    destructor Destroy; override;
    function GetLabels: TMbLabelArray;
    { the str labels only }
    function GetLabelNames: TStringArray;
    procedure SetLabels(const ALabels: TStringArray);
    procedure SetLabelList(const ALabels: TMbLabelArray);
    procedure AddLabel(const ALabel: string);
    procedure RemoveLabel(const ALabel: string);
    { a new Message copy; caller frees }
    function GetVisible: TMailboxMessage;
    procedure SetVisible(Visible: TMailboxMessage);
    procedure SetVisibleBytes(const Data: string);
    procedure UpdateVisible;
    procedure ExplainTo(Target: TMailboxMessage); override;
  end;

  TMailboxFactory = function(Stream: TStream): TMailboxMessage;

  TMbSourceKind = (mskMessage, mskBytes, mskText, mskStream);
  { what add()/__setitem__ accept: a Message, bytes, str or a binary
    file }
  TMbSource = record
    Kind: TMbSourceKind;
    Msg: TMailboxMessage;
    Data: string;
    Stream: TStream;
  end;

  TMailboxMessageArray = array of TMailboxMessage;

  { mailbox.Mailbox }
  TMailbox = class
  protected
    FPath: string;
    FFactory: TMailboxFactory;
    procedure DumpMessage(const Src: TMbSource; Target: TStream;
      MangleFrom: Boolean = False);
    function AppendNewline: Boolean; virtual;
  public
    constructor Create(const APath: string; Factory: TMailboxFactory;
      CreateIfMissing: Boolean); virtual;
    procedure Flush; virtual; abstract;
    procedure Lock; virtual; abstract;
    procedure Unlock; virtual; abstract;
    procedure Close; virtual; abstract;
    function Path: string;
  end;

  TIntKeyPair = record
    Key: Int64;
    Src: TMbSource;
  end;
  TIntKeyPairArray = array of TIntKeyPair;

  { the Mailbox dict-like methods for integer keys }
  TIntKeyMailbox = class(TMailbox)
  private
    { the keys that Next has not reached yet }
    FOneTimeKeys: TInt64Array;
    FOneTimeStarted: Boolean;
  public
    function Add(const Src: TMbSource): Int64; virtual; abstract;
    procedure Remove(Key: Int64); virtual; abstract;
    procedure SetItemSrc(Key: Int64; const Src: TMbSource);
      virtual; abstract;
    function GetMessage(Key: Int64): TMailboxMessage; virtual; abstract;
    function GetBytesStr(Key: Int64): string; virtual; abstract;
    function GetFileStream(Key: Int64): TMemoryStream; virtual; abstract;
    function GetStringKey(Key: Int64): string; virtual;
    function Keys: TInt64Array; virtual; abstract;
    function Contains(Key: Int64): Boolean; virtual; abstract;
    function Count: Integer; virtual; abstract;
    { conveniences over Add }
    function AddMessage(Msg: TMailboxMessage): Int64;
    function AddBytes(const Data: TByteArray): Int64;
    function AddText(const S: string): Int64;
    function AddStream(Stream: TStream): Int64;
    procedure SetItem(Key: Int64; Msg: TMailboxMessage);
    procedure Discard(Key: Int64); virtual;
    { __getitem__ (uses the factory when one was given) }
    function Item(Key: Int64): TMailboxMessage;
    { get(key): nil when missing }
    function GetDefault(Key: Int64): TMailboxMessage;
    function TryGetMessage(Key: Int64; out Msg: TMailboxMessage): Boolean;
    function Pop(Key: Int64): TMailboxMessage;
    function PopItem(out Key: Int64): TMailboxMessage;
    procedure Clear;
    procedure Update(const Pairs: TIntKeyPairArray);
    function Values: TMailboxMessageArray;
    { the next message in a one-time iteration, or nil }
    function Next: TMailboxMessage;
  end;

  TTocEntry = record
    Key: Int64;
    Start: Int64;
    Stop: Int64;
  end;
  TTocArray = array of TTocEntry;

  { _singlefileMailbox }
  TSingleFileMailbox = class(TIntKeyMailbox)
  protected
    FFile: TStream;
    FHasToc: Boolean;
    FToc: TTocArray;
    FNextKey: Int64;
    FPending: Boolean;
    FPendingSync: Boolean;
    FLocked: Boolean;
    FFileLength: Int64;
    procedure GenerateToc; virtual; abstract;
    procedure PreMailboxHook(F: TStream); virtual;
    procedure PreMessageHook(F: TStream); virtual;
    procedure PostMessageHook(F: TStream); virtual;
    procedure InstallMessage(const Src: TMbSource;
      out Start, Stop: Int64); virtual; abstract;
    function TocIndex(Key: Int64): Integer;
    procedure LookupAll;
    procedure Lookup(Key: Int64; out Start, Stop: Int64);
    procedure AppendMessage(const Src: TMbSource; out Start, Stop: Int64);
  public
    constructor Create(const APath: string; Factory: TMailboxFactory;
      CreateIfMissing: Boolean); override;
    destructor Destroy; override;
    function Add(const Src: TMbSource): Int64; override;
    procedure Remove(Key: Int64); override;
    procedure SetItemSrc(Key: Int64; const Src: TMbSource); override;
    function Keys: TInt64Array; override;
    function Contains(Key: Int64): Boolean; override;
    function Count: Integer; override;
    procedure Lock; override;
    procedure Unlock; override;
    procedure Flush; override;
    procedure Close; override;
  end;

  { _mboxMMDF }
  TMboxMMDFMailbox = class(TSingleFileMailbox)
  protected
    function MessageClass: TMailboxMessageClass; virtual; abstract;
    procedure InstallMessage(const Src: TMbSource;
      out Start, Stop: Int64); override;
  public
    function GetMessage(Key: Int64): TMailboxMessage; override;
    function GetBytesStr(Key: Int64): string; override;
    function GetBytesFrom(Key: Int64; FromLine: Boolean): string;
    function GetBytes(Key: Int64; FromLine: Boolean = False): TByteArray;
    function GetString(Key: Int64; FromLine: Boolean = False): string;
    function GetFileStream(Key: Int64): TMemoryStream; override;
    function GetFile(Key: Int64; FromLine: Boolean = False): TMemoryStream;
  end;

  TMboxMailbox = class(TMboxMMDFMailbox)
  protected
    function MessageClass: TMailboxMessageClass; override;
    function AppendNewline: Boolean; override;
    procedure PostMessageHook(F: TStream); override;
    procedure GenerateToc; override;
  end;

  TMMDFMailbox = class(TMboxMMDFMailbox)
  protected
    function MessageClass: TMailboxMessageClass; override;
    procedure PreMessageHook(F: TStream); override;
    procedure PostMessageHook(F: TStream); override;
    procedure GenerateToc; override;
  end;

  TBabylLabelsEntry = record
    Key: Int64;
    Labels: TMbLabelArray;
  end;

  TBabylMailbox = class(TSingleFileMailbox)
  private
    FLabels: array of TBabylLabelsEntry;
    function LabelsIndex(Key: Int64): Integer;
    procedure SetKeyLabels(Key: Int64; const L: TMbLabelArray);
  protected
    procedure GenerateToc; override;
    procedure PreMailboxHook(F: TStream); override;
    procedure PreMessageHook(F: TStream); override;
    procedure PostMessageHook(F: TStream); override;
    procedure InstallMessage(const Src: TMbSource;
      out Start, Stop: Int64); override;
  public
    function Add(const Src: TMbSource): Int64; override;
    procedure Remove(Key: Int64); override;
    procedure SetItemSrc(Key: Int64; const Src: TMbSource); override;
    function GetMessage(Key: Int64): TMailboxMessage; override;
    function GetBytesStr(Key: Int64): string; override;
    function GetBytes(Key: Int64): TByteArray;
    function GetString(Key: Int64): string;
    function GetFileStream(Key: Int64): TMemoryStream; override;
    function GetFile(Key: Int64): TMemoryStream;
    function GetLabels: TMbLabelArray;
  end;

  TMHSequence = record
    Name: string;
    Keys: TInt64Array;
  end;
  TMHSequenceArray = array of TMHSequence;

  TMHMailbox = class(TIntKeyMailbox)
  private
    FLocked: Boolean;
    FSeqFile: TStream;
    procedure DumpSequences(Msg: TMHMessage; Key: Int64);
  public
    constructor Create(const APath: string; Factory: TMailboxFactory;
      CreateIfMissing: Boolean); override;
    destructor Destroy; override;
    function Add(const Src: TMbSource): Int64; override;
    procedure Remove(Key: Int64); override;
    procedure SetItemSrc(Key: Int64; const Src: TMbSource); override;
    function GetMessage(Key: Int64): TMailboxMessage; override;
    function GetBytesStr(Key: Int64): string; override;
    function GetBytes(Key: Int64): TByteArray;
    function GetString(Key: Int64): string;
    function GetFileStream(Key: Int64): TMemoryStream; override;
    function GetFile(Key: Int64): TMemoryStream;
    function Keys: TInt64Array; override;
    function Contains(Key: Int64): Boolean; override;
    function Count: Integer; override;
    procedure Lock; override;
    procedure Unlock; override;
    procedure Flush; override;
    procedure Close; override;
    function ListFolders: TStringArray;
    function GetFolder(const Folder: string): TMHMailbox;
    function AddFolder(const Folder: string): TMHMailbox;
    procedure RemoveFolder(const Folder: string);
    function GetSequences: TMHSequenceArray;
    procedure SetSequences(const Sequences: TMHSequenceArray);
    procedure Pack;
  end;

  TStrKeyPair = record
    Key: string;
    Src: TMbSource;
  end;
  TStrKeyPairArray = array of TStrKeyPair;

  TMaildirTocEntry = record
    Key: string;
    SubPath: string;
  end;

  TMaildir = class(TMailbox)
  private
    FPathTmp, FPathNew, FPathCur: string;
    FToc: array of TMaildirTocEntry;
    FTocMtimeCur, FTocMtimeNew: Double;
    FLastRead: Double;
    FSkewFactor: Double;
    { the keys that Next has not reached yet }
    FOneTimeKeys: TStringArray;
    FOneTimeStarted: Boolean;
    function TocFind(const Key: string): Integer;
    function CreateTmp(out TmpName: string): TStream;
    procedure Refresh;
    function Lookup(const Key: string): string;
  public
    constructor Create(const APath: string; Factory: TMailboxFactory;
      CreateIfMissing: Boolean); override;
    function Add(const Src: TMbSource): string;
    function AddMessage(Msg: TMailboxMessage): string;
    function AddBytes(const Data: TByteArray): string;
    function AddText(const S: string): string;
    procedure Remove(const Key: string);
    procedure Discard(const Key: string);
    procedure SetItemSrc(const Key: string; const Src: TMbSource);
    procedure SetItem(const Key: string; Msg: TMailboxMessage);
    function GetMessage(const Key: string): TMailboxMessage;
    function GetBytesStr(const Key: string): string;
    function GetBytes(const Key: string): TByteArray;
    function GetString(const Key: string): string;
    function GetFile(const Key: string): TMemoryStream;
    function Item(const Key: string): TMailboxMessage;
    function GetDefault(const Key: string): TMailboxMessage;
    function Pop(const Key: string): TMailboxMessage;
    function PopItem(out Key: string): TMailboxMessage;
    procedure Clear;
    procedure Update(const Pairs: TStrKeyPairArray);
    function Values: TMailboxMessageArray;
    { the next message in a one-time iteration, or nil }
    function Next: TMailboxMessage;
    function Keys: TStringArray;
    function Contains(const Key: string): Boolean;
    function Count: Integer;
    procedure Flush; override;
    procedure Lock; override;
    procedure Unlock; override;
    procedure Close; override;
    function ListFolders: TStringArray;
    function GetFolder(const Folder: string): TMaildir;
    function AddFolder(const Folder: string): TMaildir;
    procedure RemoveFolder(const Folder: string);
    procedure Clean;
  end;

var
  { Maildir.colon }
  MaildirColon: string = ':';
  { the module global linesep = os.linesep.encode('ascii') }
  LineSep: string = {$IFDEF WINDOWS}#13#10{$ELSE}#10{$ENDIF};

function SrcMessage(Msg: TMailboxMessage): TMbSource;
function SrcBytes(const Data: TByteArray): TMbSource;
{ bytes held in a string, one char per byte }
function SrcBytesStr(const Data: string): TMbSource;
{ str: must be ASCII-only (ValueError otherwise) }
function SrcText(const S: string): TMbSource;
function SrcStream(Stream: TStream): TMbSource;

{ email.message_from_bytes }
function MailboxParseMessage(const Data: string): TMailboxMessage;
{ time.asctime(time.gmtime(Secs)) }
function MailboxAsctime(Secs: Int64): string;

implementation

uses
  PyErrors, Codecs{$IFDEF UNIX}, BaseUnix, UnixType{$ELSE},
  Windows{$ENDIF};

{$IFDEF UNIX}

type
  TMbTimeval = record
    Sec: PtrInt;
    USec: PtrInt;
  end;
  TMbTimespec = record
    Sec: PtrInt;
    NSec: PtrInt;
  end;
  TMbFlock = record
    LType: cshort;
    LWhence: cshort;
    LStart: Int64;
    LLen: Int64;
    LPid: cint;
  end;

function libc_link(OldPath, NewPath: PChar): cint; cdecl;
  external 'c' name 'link';
function libc_fsync(Fd: cint): cint; cdecl;
  external 'c' name 'fsync';
function libc_gethostname(Name: PChar; Len: NativeUInt): cint;
  cdecl; external 'c' name 'gethostname';
function libc_gettimeofday(var Tv: TMbTimeval; Tz: Pointer): cint;
  cdecl; external 'c' name 'gettimeofday';
function libc_utimensat(DirFd: cint; Path: PChar; Times: Pointer;
  Flags: cint): cint; cdecl; external 'c' name 'utimensat';
function libc_fcntl_lock(Fd, Cmd: cint; var Lk: TMbFlock): cint;
  cdecl; external 'c' name 'fcntl';
function libc_errno_location: PInteger; cdecl;
  external 'c' name '__errno_location';

const
  { the current directory }
  MB_AT_FDCWD = -100;
  { leave this time as it is }
  MB_UTIME_OMIT = (1 shl 30) - 2;
  { set or clear a lock without waiting }
  MB_F_SETLK = 6;
  MB_F_WRLCK = 1;
  MB_F_UNLCK = 2;

function LastErrno: Integer;
begin
  Result := libc_errno_location^;
end;
{$ELSE}
const
  O_RDONLY = 0;
  O_WRONLY = 1;
  O_RDWR = 2;
  O_CREAT = $100;
  O_TRUNC = $200;
  O_EXCL = $400;
  { the name of the machine as known on the network }
  MB_ComputerNameDnsHostname = 1;
  { the right to change the times only }
  MB_FILE_WRITE_ATTRIBUTES = $100;

function MB_CreateHardLinkW(NewName, Existing: PWideChar;
  Sa: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'CreateHardLinkW';
function MB_GetComputerNameExA(NameType: Integer; Buf: PChar;
  var Size: Cardinal): LongBool;
  stdcall; external 'kernel32.dll' name 'GetComputerNameExA';
function MB_MoveFileW(Src, Dst: PWideChar): LongBool;
  stdcall; external 'kernel32.dll' name 'MoveFileW';
function MB_SetFileTime(H: THandle; C, A, W: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'SetFileTime';
procedure MB_GetSystemTimeAsFileTime(var FT: TFileTime);
  stdcall; external 'kernel32.dll' name 'GetSystemTimeAsFileTime';

{$ENDIF}

const
  { this line parts the full headers from the short ones in a Babyl file }
  MbEOOH = '*** EOOH ***';

{ ------------------------------------------------------------------ }
{ exceptions and repr                                                 }
{ ------------------------------------------------------------------ }

constructor EMailboxPyError.CreatePy(const APyName, AMsg: string);
begin
  inherited Create(AMsg);
  PyName := APyName;
end;

{ repr() of a str/bytes value held one char per byte }
function PyRepr(const S: string): string;
var
  Q: Char;
  I: Integer;
  C: Char;
begin
  { Python prefers the single quote, unless only that one is inside }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := Q;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '\': Result := Result + '\\';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      { the other control signs as a number }
      #0..#8, #11, #12, #14..#31, #127:
        Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2));
      #128..#255:
        { surrogate-escaped byte in a str }
        Result := Result + '\udc' + LowerCase(IntToHex(Ord(C), 2));
    else
      if C = Q then
        Result := Result + '\' + Q
      else
        Result := Result + C;
    end;
  end;
  Result := Result + Q;
end;

function KeyErr(const Arg: string): EMailboxKeyError;
begin
  Result := EMailboxKeyError.CreatePy('KeyError', PyRepr(Arg));
{ the text of a KeyError shows its key with quotes }
end;

function NoKeyErr(Key: Int64): EMailboxKeyError;
begin
  Result := KeyErr('No message with key: ' + IntToStr(Key));
end;

function ErrnoText(Code: Integer): string;
begin
{$IFDEF WINDOWS}
  Result := PyErrnoText(Code);
{$ELSE}
  case Code of
    { the words of the C library, which Python shows }
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    5: Result := 'Input/output error';
    9: Result := 'Bad file descriptor';
    11: Result := 'Resource temporarily unavailable';
    13: Result := 'Permission denied';
    16: Result := 'Device or resource busy';
    17: Result := 'File exists';
    18: Result := 'Invalid cross-device link';
    20: Result := 'Not a directory';
    21: Result := 'Is a directory';
    22: Result := 'Invalid argument';
    28: Result := 'No space left on device';
    30: Result := 'Read-only file system';
    36: Result := 'File name too long';
    39: Result := 'Directory not empty';
  else
    Result := SysErrorMessage(Code);
  end;
{$ENDIF}
end;

function OSErrName(Code: Integer): string;
begin
  { Python has a class of its own for some codes }
  case Code of
    2: Result := 'FileNotFoundError';
    17: Result := 'FileExistsError';
    20: Result := 'NotADirectoryError';
    21: Result := 'IsADirectoryError';
    1, 13: Result := 'PermissionError';
  else
    Result := 'OSError';
  end;
end;

function OsErr(Code: Integer; const F: string): EMailboxOSError;
begin
  Result := EMailboxOSError.CreatePy(OSErrName(Code),
    Format('[Errno %d] %s: %s', [Code, ErrnoText(Code), PyRepr(F)]));
  Result.Errno := Code;
end;

function OsErr2(Code: Integer; const F, F2: string): EMailboxOSError;
begin
  Result := EMailboxOSError.CreatePy(OSErrName(Code),
    Format('[Errno %d] %s: %s -> %s', [Code, ErrnoText(Code),
    PyRepr(F), PyRepr(F2)]));
  Result.Errno := Code;
end;

{ ValueError for an operation on a closed file; What is the io
  module's wording ('read of', 'write to', 'I/O operation on', ...) }
function ClosedFileErr(const What: string = 'I/O operation on')
  : EMailboxValueError;
begin
  Result := EMailboxValueError.CreatePy('ValueError',
    What + ' closed file');
end;

function IsOSErr(E: Exception; Code: Integer): Boolean;
begin
  Result := (E is EMailboxOSError) and (EMailboxOSError(E).Errno = Code);
end;

{ str.encode('ascii') }
procedure CheckAsciiEncode(const S: string);
var
  I, J: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= 128 then
    begin
      { the error names the whole run of bad letters }
      J := I;
      while (J < Length(S)) and (Ord(S[J + 1]) >= 128) do
        Inc(J);
      if J = I then
        raise EMailboxUnicodeError.CreatePy('UnicodeEncodeError',
          Format('''ascii'' codec can''t encode character ''\udc%s'' in ' +
          'position %d: ordinal not in range(128)',
          [LowerCase(IntToHex(Ord(S[I]), 2)), I - 1]))
      else
        raise EMailboxUnicodeError.CreatePy('UnicodeEncodeError',
          Format('''ascii'' codec can''t encode characters in position ' +
          '%d-%d: ordinal not in range(128)', [I - 1, J - 1]));
    end;
end;

{ bytes.decode('ascii') }
procedure CheckAsciiDecode(const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= 128 then
      raise EMailboxUnicodeError.CreatePy('UnicodeDecodeError',
        Format('''ascii'' codec can''t decode byte 0x%s in position %d: ' +
        'ordinal not in range(128)', [LowerCase(IntToHex(Ord(S[I]), 2)),
        I - 1]));
end;

{ ------------------------------------------------------------------ }
{ small string helpers                                                }
{ ------------------------------------------------------------------ }

function BytesToStr(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function StrToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(S[1], Result[0], Length(S));
end;

function LowerAscii(const S: string): string;
var
  I: Integer;
begin
  { only A to Z, whatever the language of the system }
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] in ['A'..'Z'] then
      Result[I] := Char(Ord(Result[I]) + 32);
end;

function StartsWithStr(const S, Prefix: string): Boolean;
begin
  Result := (Length(S) >= Length(Prefix)) and
    (Copy(S, 1, Length(Prefix)) = Prefix);
end;

function EndsWithStr(const S, Suffix: string): Boolean;
begin
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, Length(Suffix)) = Suffix);
end;

function ReplaceAll(const S, OldPat, NewPat: string): string;
begin
  if OldPat = NewPat then
    Result := S
  else
    Result := StringReplace(S, OldPat, NewPat, [rfReplaceAll]);
end;

{ str.isspace() whitespace for one char (ASCII) }
function IsPySpace(C: Char): Boolean;
begin
  Result := C in [#9, #10, #11, #12, #13, #28, #29, #30, #31, ' '];
{ the last four before the space are the separators that Python counts too }
end;

function PyLStrip(const S: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(S)) and IsPySpace(S[I]) do
    Inc(I);
  Result := Copy(S, I, MaxInt);
end;

function PyRStrip(const S: string): string;
var
  J: Integer;
begin
  J := Length(S);
  while (J >= 1) and IsPySpace(S[J]) do
    Dec(J);
  Result := Copy(S, 1, J);
end;

{ bytes.strip() }
function BytesStrip(const S: string): string;
var
  I, J: Integer;
begin
  I := 1;
  J := Length(S);
  while (I <= J) and (S[I] in [' ', #9, #10, #11, #12, #13]) do
    Inc(I);
  while (J >= I) and (S[J] in [' ', #9, #10, #11, #12, #13]) do
    Dec(J);
  Result := Copy(S, I, J - I + 1);
end;

function StripChars(const S: string; const Chars: TSysCharSet;
  Left, Right: Boolean): string;
var
  I, J: Integer;
begin
  I := 1;
  J := Length(S);
  if Left then
    while (I <= J) and (S[I] in Chars) do
      Inc(I);
  if Right then
    while (J >= I) and (S[J] in Chars) do
      Dec(J);
  Result := Copy(S, I, J - I + 1);
end;

function IsPyIsSpaceStr(const S: string): Boolean;
var
  I: Integer;
begin
  Result := Length(S) > 0;
  for I := 1 to Length(S) do
    if not IsPySpace(S[I]) then
      { one other letter is enough }
      Exit(False);
end;

procedure AppendStr(var Arr: TStringArray; const S: string);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := S;
end;

function StrArrayHas(const Arr: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Arr) do
    if Arr[I] = S then
      Exit(True);
  Result := False;
end;

{ ''.join(sorted(chars)) }
function SortChars(const S: string): string;
var
  I, J: Integer;
  T: Char;
begin
  Result := S;
  { sort by insertion, as the texts are very short }
  for I := 2 to Length(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 1) and (Result[J] > T) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

{ ''.join(set(s)) in sorted form (set_flags sorts afterwards) }
function UniqueChars(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    { keep the first of each }
    if Pos(S[I], Result) = 0 then
      Result := Result + S[I];
end;

function CharSetUnion(const A, B: string): string;
begin
  Result := UniqueChars(A + B);
end;

function CharSetMinus(const A, B: string): string;
var
  I: Integer;
  U: string;
begin
  U := UniqueChars(A);
  Result := '';
  for I := 1 to Length(U) do
    if Pos(U[I], B) = 0 then
      Result := Result + U[I];
end;

{ lines of S split after each #10 (bytes readline semantics) }
function SplitKeepNL(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) do
    if S[I] = #10 then
    begin
      AppendStr(Result, Copy(S, Start, I - Start + 1));
      Start := I + 1;
    end;
  { the last line may have no line end }
  if Start <= Length(S) then
    AppendStr(Result, Copy(S, Start, MaxInt));
end;

function JoinPath(const A, B: string): string;
begin
  if (A <> '') and (A[Length(A)] in AllowDirectorySeparators) then
    Result := A + B
  else
    Result := A + DirectorySeparator + B;
end;

function BaseName(const P: string): string;
begin
  Result := ExtractFileName(P);
end;

function IntToPyStr(V: Int64): string;
begin
  Result := IntToStr(V);
end;

{ int(s) for the ASCII forms CPython's int() accepts }
function PyIntParse(const S: string; out V: Int64): Boolean;
var
  I, N: Integer;
  Neg, LastDigit: Boolean;
  T: string;
begin
  V := 0;
  { white space around the number is allowed }
  T := StripChars(S, [' ', #9, #10, #11, #12, #13], True, True);
  Result := False;
  N := Length(T);
  if N = 0 then
    Exit;
  I := 1;
  Neg := False;
  if T[1] in ['+', '-'] then
  begin
    Neg := T[1] = '-';
    Inc(I);
  end;
  if I > N then
    Exit;
  LastDigit := False;
  while I <= N do
  begin
    if T[I] in ['0'..'9'] then
    begin
      V := V * 10 + (Ord(T[I]) - 48);
      LastDigit := True;
    end
    { one underscore between two digits is allowed }
    else if (T[I] = '_') and LastDigit and (I < N) and
      (T[I + 1] in ['0'..'9']) then
      LastDigit := False
    else
      Exit;
    Inc(I);
  end;
  if Neg then
    V := -V;
  Result := True;
end;

function IsAllDigits(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
      Exit(False);
end;

{ ------------------------------------------------------------------ }
{ time                                                                }
{ ------------------------------------------------------------------ }

procedure CivilFromDays(Z: Int64; out Y, M, D: Int64);
var
  Era, Doe, Yoe, Doy, Mp: Int64;
begin
  { count from the 1st of March of the year 0 }
  Z := Z + 719468;
  { blocks of 400 years, all with the same number of days }
  if Z >= 0 then
    Era := Z div 146097
  else
    Era := (Z - 146096) div 146097;
  { the day in this block }
  Doe := Z - Era * 146097;
  { the year in this block, with the leap days taken out }
  Yoe := (Doe - Doe div 1460 + Doe div 36524 - Doe div 146096) div 365;
  Y := Yoe + Era * 400;
  { the day in the year that begins in March }
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  { the months from March on follow a pattern of 153 days in five }
  Mp := (5 * Doy + 2) div 153;
  D := Doy - (153 * Mp + 2) div 5 + 1;
  if Mp < 10 then
    M := Mp + 3
  else
    M := Mp - 9;
  { January and February belong to the next year }
  if M <= 2 then
    Inc(Y);
end;

function DaysFromCivil(Y, M, D: Int64): Int64;
var
  Era, Yoe, Doy, Doe, MM: Int64;
begin
  { the year begins in March, so the leap day is the last one }
  if M <= 2 then
    Dec(Y);
  if Y >= 0 then
    Era := Y div 400
  else
    Era := (Y - 399) div 400;
  { the year in the block of 400 }
  Yoe := Y - Era * 400;
  if M > 2 then
    MM := M - 3
  else
    MM := M + 9;
  Doy := (153 * MM + 2) div 5 + D - 1;
  { the day in this block }
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Result := Era * 146097 + Doe - 719468;
end;

const
  WeekdayAbbr: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  MonthAbbr: array[1..12] of string =
    ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug',
     'Sep', 'Oct', 'Nov', 'Dec');

function FloorDiv64(A, B: Int64): Int64;
begin
  Result := A div B;
  { div cuts towards 0, so go one down below 0 }
  if ((A mod B) <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

function MailboxAsctime(Secs: Int64): string;
var
  Days, Rem, Y, Mo, D: Int64;
  DayStr: string;
begin
  Days := FloorDiv64(Secs, 86400);
  Rem := Secs - Days * 86400;
  CivilFromDays(Days, Y, Mo, D);
  { one digit gets a space in front, not a 0 }
  DayStr := IntToStr(D);
  if D < 10 then
    DayStr := ' ' + DayStr;
  { 1970-01-01 was a Thursday (index 3 from Monday) }
  Result := WeekdayAbbr[((Days mod 7) + 7 + 3) mod 7] + ' ' +
    MonthAbbr[Mo] + ' ' + DayStr + ' ' +
    Format('%.2d:%.2d:%.2d', [Rem div 3600, (Rem div 60) mod 60,
    Rem mod 60]) + ' ' + IntToStr(Y);
end;

{ time.time() }
function TimeNow: Double;
{$IFDEF UNIX}
var
  Tv: TMbTimeval;
begin
  Tv.Sec := 0;
  Tv.USec := 0;
  libc_gettimeofday(Tv, nil);
  Result := Tv.Sec + Tv.USec / 1e6;
end;
{$ELSE}
var
  FT: TFileTime;
begin
  MB_GetSystemTimeAsFileTime(FT);
  { Windows counts steps of 100 ns from 1601 on }
  Result := ((Int64(FT.dwHighDateTime) shl 32 or FT.dwLowDateTime) -
    116444736000000000) / 1e7;
end;
{$ENDIF}

function FloorF(X: Double): Double;
begin
  Result := Int(X);
  { Int cuts towards 0 }
  if Result > X then
    Result := Result - 1;
end;

function TimeNowSecs: Int64;
begin
  Result := Trunc(FloorF(TimeNow));
end;

{ time.ctime(time.time()) (local time) }
function CtimeNow: string;
var
  T: TDateTime;
  Y, Mo, D, H, Mi, S, Ms: Word;
  DayStr: string;
begin
  T := Now;
  DecodeDate(T, Y, Mo, D);
  DecodeTime(T, H, Mi, S, Ms);
  DayStr := IntToStr(D);
  if D < 10 then
    DayStr := ' ' + DayStr;
  { DayOfWeek counts from Sunday, the table from Monday }
  Result := WeekdayAbbr[(DayOfWeek(T) + 5) mod 7] + ' ' + MonthAbbr[Mo] +
    ' ' + DayStr + ' ' + Format('%.2d:%.2d:%.2d', [H, Mi, S]) + ' ' +
    IntToStr(Y);
end;

{ calendar.timegm(time.strptime(s, '%a %b %d %H:%M:%S %Y')); False on
  the ValueError/OverflowError the caller ignores }
function StrptimeFromLine(const S: string; out Secs: Int64): Boolean;
var
  P: Integer;
  Wd, Mon, Day, Hr, Mi, Se, Yr: Int64;

  procedure SkipWs;
  begin
    while (P <= Length(S)) and IsPySpace(S[P]) do
      Inc(P);
  end;

  function NeedWs: Boolean;
  begin
    Result := (P <= Length(S)) and IsPySpace(S[P]);
    SkipWs;
  end;

  function MatchName(const Names: array of string; out Idx: Int64): Boolean;
  var
    K: Integer;
  begin
    for K := 0 to High(Names) do
      { big and small letters are the same here }
      if LowerAscii(Copy(S, P, 3)) = LowerAscii(Names[K]) then
      begin
        Idx := K;
        Inc(P, 3);
        Exit(True);
      end;
    Idx := -1;
    Result := False;
  end;

  function Digit(K: Integer): Boolean;
  begin
    Result := (K <= Length(S)) and (S[K] in ['0'..'9']);
  end;

  function DV(K: Integer): Integer;
  begin
    Result := Ord(S[K]) - 48;
  end;

  { two-digit-or-one-digit fields as the _strptime regexes take them }
  function TakeNum(Max2, Max1: Integer; out V: Int64): Boolean;
  begin
    { greedy: a two-digit value <= Max2 first, else one digit <= Max1 }
    if Digit(P) and Digit(P + 1) and (DV(P) * 10 + DV(P + 1) <= Max2) then
    begin
      V := DV(P) * 10 + DV(P + 1);
      Inc(P, 2);
      Exit(True);
    end;
    if Digit(P) and (DV(P) <= Max1) then
    begin
      V := DV(P);
      Inc(P);
      Exit(True);
    end;
    V := 0;
    Result := False;
  end;

  function TakeDay(out V: Int64): Boolean;
  begin
    { 3[0-1]|[1-2]\d|0[1-9]|[1-9]| [1-9] }
    if Digit(P) and Digit(P + 1) and
      (((DV(P) = 3) and (DV(P + 1) <= 1)) or (DV(P) in [1, 2]) or
       ((DV(P) = 0) and (DV(P + 1) >= 1))) then
    begin
      V := DV(P) * 10 + DV(P + 1);
      Inc(P, 2);
      Exit(True);
    end;
    if Digit(P) and (DV(P) >= 1) then
    begin
      V := DV(P);
      Inc(P);
      Exit(True);
    end;
    if (P <= Length(S)) and (S[P] = ' ') and Digit(P + 1) and
      (DV(P + 1) >= 1) then
    begin
      V := DV(P + 1);
      Inc(P, 2);
      Exit(True);
    end;
    V := 0;
    Result := False;
  end;

var
  MonthDays: Integer;
begin
  Secs := 0;
  Result := False;
  P := 1;
  { the parts in the order in which they are written }
  if not MatchName(WeekdayAbbr, Wd) then
    Exit;
  if not NeedWs then
    Exit;
  if not MatchName(MonthAbbr, Mon) then
    { the table counts from 0 here }
    Exit;
  Mon := Mon + 1;
  if not NeedWs then
    Exit;
  if not TakeDay(Day) then
    Exit;
  if not NeedWs then
    Exit;
  { %H: 2[0-3]|[0-1]\d|\d }
  if Digit(P) and Digit(P + 1) and
    (((DV(P) = 2) and (DV(P + 1) <= 3)) or (DV(P) <= 1)) then
  begin
    Hr := DV(P) * 10 + DV(P + 1);
    Inc(P, 2);
  end
  else if Digit(P) then
  begin
    Hr := DV(P);
    Inc(P);
  end
  else
    Exit;
  if (P > Length(S)) or (S[P] <> ':') then
    Exit;
  Inc(P);
  { %M: [0-5]\d|\d }
  if not TakeNum(59, 9, Mi) then
    Exit;
  if (P > Length(S)) or (S[P] <> ':') then
    Exit;
  Inc(P);
  { %S: 6[0-1]|[0-5]\d|\d }
  if not TakeNum(61, 9, Se) then
    Exit;
  if not NeedWs then
    Exit;
  { %Y: \d\d\d\d }
  if not (Digit(P) and Digit(P + 1) and Digit(P + 2) and Digit(P + 3)) then
    Exit;
  Yr := DV(P) * 1000 + DV(P + 1) * 100 + DV(P + 2) * 10 + DV(P + 3);
  Inc(P, 4);
  if P <= Length(S) then
    Exit;  { unconverted data remains }
  { datetime_date(year, month, day) must exist }
  case Mon of
    2:
      if ((Yr mod 4 = 0) and (Yr mod 100 <> 0)) or (Yr mod 400 = 0) then
        MonthDays := 29
      else
        MonthDays := 28;
    4, 6, 9, 11: MonthDays := 30;
  else
    MonthDays := 31;
  end;
  if (Day > MonthDays) or (Yr < 1) then
    Exit;
  Secs := DaysFromCivil(Yr, Mon, Day) * 86400 + Hr * 3600 + Mi * 60 + Se;
  Result := True;
end;

{ ------------------------------------------------------------------ }
{ OS layer                                                            }
{ ------------------------------------------------------------------ }

type
  { a binary file object over a descriptor (handle on Windows) }
  TFdStream = class(TStream)
  private
    FFd: THandle;
    FFileName: string;
    FClosed: Boolean;
  public
    constructor CreateFd(AFd: THandle; const AFileName: string);
    destructor Destroy; override;
    procedure CloseFile;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function GetSize: Int64; override;
    procedure Truncate(NewSize: Int64);
    procedure SyncFlush;
    procedure SyncClose;
    function ReadAllFrom(APos: Int64): string;
    function ReadCount(N: Int64): string;
    function ReadLine: string;
    procedure WriteStr(const S: string);
    property Fd: THandle read FFd;
    property FileName: string read FFileName;
    property Closed: Boolean read FClosed;
  end;

constructor TFdStream.CreateFd(AFd: THandle; const AFileName: string);
begin
  inherited Create;
  FFd := AFd;
  FFileName := AFileName;
  FClosed := False;
end;

destructor TFdStream.Destroy;
begin
  CloseFile;
  inherited Destroy;
end;

procedure TFdStream.CloseFile;
begin
  if not FClosed then
  begin
    {$IFDEF UNIX}
    { no buffer in between, so nothing has to be written first }
    FpClose(FFd);
    {$ELSE}
    FileClose(FFd);
    {$ENDIF}
    FClosed := True;
  end;
end;

function TFdStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  if FClosed then
    raise ClosedFileErr('read of');
  {$IFDEF UNIX}
  Result := FpRead(FFd, Buffer, Count);
  {$ELSE}
  Result := FileRead(FFd, Buffer, Count);
  {$ENDIF}
  { an error reads as the end of the file }
  if Result < 0 then
    Result := 0;
end;

function TFdStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  if FClosed then
    raise ClosedFileErr('write to');
  {$IFDEF UNIX}
  Result := FpWrite(FFd, Buffer, Count);
  {$ELSE}
  Result := FileWrite(FFd, Buffer, Count);
  {$ENDIF}
end;

function TFdStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
var
  Whence: Integer;
begin
  if FClosed then
    raise ClosedFileErr('seek of');
  case Origin of
    soBeginning: Whence := 0;
    soCurrent: Whence := 1;
  else
    Whence := 2;
  end;
  {$IFDEF UNIX}
  Result := FpLseek(FFd, Offset, Whence);
  {$ELSE}
  Result := FileSeek(FFd, Offset, Whence);
  {$ENDIF}
end;

function TFdStream.GetSize: Int64;
var
  Cur: Int64;
begin
  { go to the end and back }
  Cur := Seek(0, soCurrent);
  Result := Seek(0, soEnd);
  Seek(Cur, soBeginning);
end;

procedure TFdStream.Truncate(NewSize: Int64);
begin
  {$IFDEF UNIX}
  FpFtruncate(FFd, NewSize);
  {$ELSE}
  FileTruncate(FFd, NewSize);
  {$ENDIF}
end;

procedure TFdStream.SyncFlush;
begin
  if FClosed then
    raise ClosedFileErr('flush of');
  {$IFDEF UNIX}
  libc_fsync(FFd);
  {$ELSE}
  FlushFileBuffers(FFd);
  {$ENDIF}
end;

procedure TFdStream.SyncClose;
begin
  { first be sure that all is on the disk }
  SyncFlush;
  CloseFile;
end;

function TFdStream.ReadAllFrom(APos: Int64): string;
var
  Buf: array[0..65535] of Char;
  N: Integer;
begin
  Result := '';
  { read in blocks until nothing comes }
  Seek(APos, soBeginning);
  repeat
    N := Read(Buf, SizeOf(Buf));
    if N > 0 then
      Result := Result + Copy(Buf, 0, N);
  until N <= 0;
end;

{ file.read(n); n = -1 reads to the end, other negatives are a
  ValueError }
function TFdStream.ReadCount(N: Int64): string;
var
  Got: Integer;
begin
  if N = -1 then
    Exit(ReadAllFrom(Seek(0, soCurrent)));
  if N < -1 then
    raise EMailboxValueError.CreatePy('ValueError',
      'read length must be non-negative or -1');
  Result := '';
  { room for the whole answer }
  SetLength(Result, N);
  if N = 0 then
    Exit;
  Got := Read(Result[1], N);
  { fewer bytes can come near the end of the file }
  SetLength(Result, Got);
end;

function TFdStream.ReadLine: string;
var
  Start: Int64;
  Chunk: string;
  P: Integer;
begin
  Result := '';
  { to find the way back after reading too much }
  Start := Seek(0, soCurrent);
  repeat
    { a block is much faster than byte by byte }
    Chunk := ReadCount(4096);
    if Chunk = '' then
      Break;
    P := Pos(#10, Chunk);
    if P > 0 then
    begin
      Result := Result + Copy(Chunk, 1, P);
      { go to the start of the next line }
      Seek(Start + Length(Result), soBeginning);
      Exit;
    end;
    Result := Result + Chunk;
  until False;
end;

procedure TFdStream.WriteStr(const S: string);
begin
  if Length(S) > 0 then
    WriteBuffer(S[1], Length(S));
end;

procedure StreamWrite(F: TStream; const S: string);
begin
  if F is TFdStream then
    TFdStream(F).WriteStr(S)
  else if Length(S) > 0 then
    F.WriteBuffer(S[1], Length(S));
end;

function OsOpenRaw(const Path: string; Flags, Mode: Integer;
  out Err: Integer): THandle;
{$IFDEF UNIX}
var
  R: cint;
begin
  R := FpOpen(Path, Flags, Mode);
  if R < 0 then
  begin
    Err := fpgeterrno;
    Result := THandle(-1);
  end
  else
  begin
    Err := 0;
    Result := R;
  end;
end;
{$ELSE}
var
  Access, Disp: Cardinal;
  H: THandle;
begin
  if (Flags and 3) = O_RDWR then
    Access := GENERIC_READ or GENERIC_WRITE
  else if (Flags and 3) = O_WRONLY then
    Access := GENERIC_WRITE
  else
    Access := GENERIC_READ;
  { the flags for creating a file, in the words of Windows }
  if (Flags and O_CREAT) <> 0 then
  begin
    if (Flags and O_EXCL) <> 0 then
      Disp := CREATE_NEW
    else if (Flags and O_TRUNC) <> 0 then
      Disp := CREATE_ALWAYS
    else
      Disp := OPEN_ALWAYS;
  end
  else if (Flags and O_TRUNC) <> 0 then
    Disp := TRUNCATE_EXISTING
  else
    Disp := OPEN_EXISTING;
  { Windows has no such rights, but the parameter is there }
  if Mode = 0 then;
  H := CreateFileW(PWideChar(UnicodeString(Path)), Access,
    { others may read, write and delete it at the same time, as on Unix }
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, Disp,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := PyWinErrToErrno(GetLastError);
    Result := H;
  end
  else
  begin
    Err := 0;
    Result := H;
  end;
end;
{$ENDIF}

{ open(path, mode) as a TFdStream; OSError on failure }
function OsOpen(const Path: string; Flags, Mode: Integer): TFdStream;
var
  Err: Integer;
  H: THandle;
begin
  H := OsOpenRaw(Path, Flags, Mode, Err);
  { the code is 0 when all went well }
  if Err <> 0 then
    raise OsErr(Err, Path);
  Result := TFdStream.CreateFd(H, Path);
end;

procedure OsCloseOpen(const Path: string; Flags, Mode: Integer);
begin
  { only to create or to empty it }
  OsOpen(Path, Flags, Mode).Free;
end;

procedure OsRemove(const Path: string);
begin
  {$IFDEF UNIX}
  if FpUnlink(Path) <> 0 then
    raise OsErr(fpgeterrno, Path);
  {$ELSE}
  if not DeleteFileW(PWideChar(UnicodeString(Path))) then
    raise OsErr(PyWinErrToErrno(GetLastError), Path);
  {$ENDIF}
end;

procedure OsRmdir(const Path: string);
begin
  {$IFDEF UNIX}
  if FpRmdir(Path) <> 0 then
    raise OsErr(fpgeterrno, Path);
  {$ELSE}
  if not RemoveDirectoryW(PWideChar(UnicodeString(Path))) then
    raise OsErr(PyWinErrToErrno(GetLastError), Path);
  {$ENDIF}
end;

procedure OsMkdir(const Path: string; Mode: Integer);
begin
  {$IFDEF UNIX}
  if FpMkdir(Path, Mode) <> 0 then
    raise OsErr(fpgeterrno, Path);
  {$ELSE}
  if Mode = 0 then;
  if not CreateDirectoryW(PWideChar(UnicodeString(Path)), nil) then
    raise OsErr(PyWinErrToErrno(GetLastError), Path);
  {$ENDIF}
end;

procedure OsRename(const Src, Dst: string);
begin
  {$IFDEF UNIX}
  if FpRename(Src, Dst) <> 0 then
    raise OsErr2(fpgeterrno, Src, Dst);
  {$ELSE}
  if not MB_MoveFileW(PWideChar(UnicodeString(Src)),
    PWideChar(UnicodeString(Dst))) then
    raise OsErr2(PyWinErrToErrno(GetLastError), Src, Dst);
  {$ENDIF}
end;

procedure OsLink(const Src, Dst: string);
begin
  {$IFDEF UNIX}
  if libc_link(PChar(Src), PChar(Dst)) <> 0 then
    raise OsErr2(LastErrno, Src, Dst);
  {$ELSE}
  if not MB_CreateHardLinkW(PWideChar(UnicodeString(Dst)),
    PWideChar(UnicodeString(Src)), nil) then
    raise OsErr2(PyWinErrToErrno(GetLastError), Src, Dst);
  {$ENDIF}
end;

{ os.stat for the times and mode; False when it fails }
function OsStat(const Path: string; out MTime, ATime: Double;
  out Mode: Cardinal; out IsDir: Boolean; out Err: Integer): Boolean;
{$IFDEF UNIX}
var
  St: Stat;
begin
  MTime := 0;
  ATime := 0;
  Mode := 0;
  IsDir := False;
  if FpStat(Path, St) <> 0 then
  begin
    Err := fpgeterrno;
    Exit(False);
  end;
  Err := 0;
  MTime := Int64(St.st_mtime) + Int64(St.st_mtime_nsec) * 1e-9;
  ATime := Int64(St.st_atime) + Int64(St.st_atime_nsec) * 1e-9;
  Mode := St.st_mode;
  { the bits for the kind of file, here a directory }
  IsDir := (St.st_mode and $F000) = $4000;
  Result := True;
end;
{$ELSE}
var
  St: TPyWinStat;
  W: Cardinal;
begin
  MTime := 0;
  ATime := 0;
  Mode := 0;
  IsDir := False;
  if not PyWinStat(Path, True, St, W) then
  begin
    Err := PyWinErrToErrno(W);
    Exit(False);
  end;
  Err := 0;
  MTime := St.MtimeNs / 1e9;
  ATime := St.AtimeNs / 1e9;
  Mode := St.Mode;
  IsDir := (St.Mode and $F000) = $4000;
  Result := True;
end;
{$ENDIF}

function OsExists(const Path: string): Boolean;
var
  M, A: Double;
  Mode: Cardinal;
  D: Boolean;
  E: Integer;
begin
  Result := OsStat(Path, M, A, Mode, D, E);
end;

function OsIsDir(const Path: string): Boolean;
var
  M, A: Double;
  Mode: Cardinal;
  E: Integer;
begin
  if not OsStat(Path, M, A, Mode, Result, E) then
    Result := False;
end;

function OsGetMTime(const Path: string): Double;
var
  A: Double;
  Mode: Cardinal;
  D: Boolean;
  E: Integer;
begin
  if not OsStat(Path, Result, A, Mode, D, E) then
    raise OsErr(E, Path);
end;

function OsGetATime(const Path: string): Double;
var
  M: Double;
  Mode: Cardinal;
  D: Boolean;
  E: Integer;
begin
  if not OsStat(Path, M, Result, Mode, D, E) then
    raise OsErr(E, Path);
end;

{ os.utime(path, (getatime(path), mtime)) }
procedure OsSetMTime(const Path: string; MTime: Double);
{$IFDEF UNIX}
var
  Ts: array[0..1] of TMbTimespec;
  Fl: Double;
begin
  { whole seconds and the rest, also right below 0 }
  Fl := FloorF(MTime);
  Ts[0].Sec := 0;
  { the time of the last read stays }
  Ts[0].NSec := MB_UTIME_OMIT;
  Ts[1].Sec := Trunc(Fl);
  { the rest as nanoseconds }
  Ts[1].NSec := Trunc(FloorF((MTime - Fl) * 1e9));
  if libc_utimensat(MB_AT_FDCWD, PChar(Path), @Ts[0], 0) <> 0 then
    raise OsErr(LastErrno, Path);
end;
{$ELSE}
var
  H: THandle;
  FT: TFileTime;
  V: Int64;
begin
  H := CreateFileW(PWideChar(UnicodeString(Path)), MB_FILE_WRITE_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    { this flag is needed for directories }
    OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then
    raise OsErr(PyWinErrToErrno(GetLastError), Path);
  try
    { Windows counts steps of 100 ns from 1601 on }
    V := Trunc(FloorF(MTime * 1e7)) + 116444736000000000;
    FT.dwLowDateTime := DWORD(V and $FFFFFFFF);
    FT.dwHighDateTime := DWORD(V shr 32);
    if not MB_SetFileTime(H, nil, nil, @FT) then
      raise OsErr(PyWinErrToErrno(GetLastError), Path);
  finally
    CloseHandle(H);
  end;
end;
{$ENDIF}

procedure OsCopyMode(const Src, Dst: string);
var
  M, A: Double;
  Mode: Cardinal;
  D: Boolean;
  E: Integer;
begin
  if not OsStat(Src, M, A, Mode, D, E) then
    raise OsErr(E, Src);
  {$IFDEF UNIX}
  { only the rights, not the kind of file }
  if FpChmod(Dst, Mode and $FFF) <> 0 then
    raise OsErr(fpgeterrno, Dst);
  {$ENDIF}
end;

{ os.listdir }
function OsListDir(const Path: string): TStringArray;
{$IFDEF UNIX}
var
  D: PDir;
  E: PDirent;
  N: string;
begin
  Result := nil;
  D := FpOpendir(Path);
  if D = nil then
    raise OsErr(fpgeterrno, Path);
  try
    repeat
      E := FpReaddir(D^);
      if E <> nil then
      begin
        N := StrPas(PChar(@E^.d_name[0]));
        { these two are no real entries }
        if (N <> '.') and (N <> '..') then
          AppendStr(Result, N);
      end;
    until E = nil;
  finally
    FpClosedir(D^);
  end;
end;
{$ELSE}
var
  SR: TSearchRec;
  R: Integer;
begin
  Result := nil;
  if not OsIsDir(Path) then
    raise OsErr(2, Path);
  R := FindFirst(JoinPath(Path, '*'), faAnyFile, SR);
  try
    while R = 0 do
    begin
      if (SR.Name <> '.') and (SR.Name <> '..') then
        AppendStr(Result, SR.Name);
      R := FindNext(SR);
    end;
  finally
    { Windows has a routine with the same name }
    SysUtils.FindClose(SR);
  end;
end;
{$ENDIF}

function OsGetPid: Integer;
begin
  {$IFDEF UNIX}
  Result := FpGetpid;
  {$ELSE}
  Result := Integer(GetProcessID);
  {$ENDIF}
end;

function HostName: string;
var
  Buf: array[0..255] of Char;
  {$IFDEF WINDOWS}
  N: Cardinal;
  {$ENDIF}
begin
  FillChar(Buf, SizeOf(Buf), 0);
  {$IFDEF UNIX}
  if libc_gethostname(@Buf[0], SizeOf(Buf) - 1) = 0 then
    Result := StrPas(Buf)
  else
    Result := 'localhost';
  {$ELSE}
  N := SizeOf(Buf) - 1;
  if MB_GetComputerNameExA(MB_ComputerNameDnsHostname, @Buf[0], N) then
    Result := StrPas(Buf)
  else
    Result := 'localhost';
  {$ENDIF}
end;

function ExpandUserPath(const P: string): string;
var
  Home: string;
begin
  Result := P;
  if (Length(P) >= 1) and (P[1] = '~') then
  begin
    Home := SysUtils.GetEnvironmentVariable('HOME');
    {$IFDEF WINDOWS}
    if Home = '' then
      Home := SysUtils.GetEnvironmentVariable('USERPROFILE');
    {$ENDIF}
    if Home = '' then
      Exit;
    if Length(P) = 1 then
      Result := Home
    else if P[2] in AllowDirectorySeparators then
      { ~name for another user is not looked up }
      Result := Home + Copy(P, 2, MaxInt);
  end;
end;

{ _create_carefully }
function CreateCarefully(const Path: string): TFdStream;
begin
  { the file must not exist yet; everyone may read and write }
  Result := OsOpen(Path, O_CREAT or O_EXCL or O_RDWR, $1B6);
end;

{ _create_temporary }
function CreateTemporary(const Path: string): TFdStream;
begin
  { the name is different for each time, machine and process }
  Result := CreateCarefully(Format('%s.%d.%s.%d',
    [Path, TimeNowSecs, HostName, OsGetPid]));
end;

{ fcntl.lockf on the whole file; True on success, Err on failure }
function LockfFile(F: TFdStream; DoLock: Boolean; out Err: Integer): Boolean;
{$IFDEF UNIX}
var
  Lk: TMbFlock;
begin
  if F.Closed then
    raise ClosedFileErr;
  FillChar(Lk, SizeOf(Lk), 0);
  if DoLock then
    Lk.LType := MB_F_WRLCK
  else
    Lk.LType := MB_F_UNLCK;
  Lk.LWhence := 0;
  { 0 as length means up to the end, however long it gets }
  Lk.LStart := 0;
  Lk.LLen := 0;
  { comes back at once when someone else has the lock }
  Result := libc_fcntl_lock(F.Fd, MB_F_SETLK, Lk) = 0;
  if Result then
    Err := 0
  else
    Err := LastErrno;
end;
{$ELSE}
begin
  if F.Closed then
    raise ClosedFileErr;
  { Windows has no such lock }
  if DoLock then;
  Err := 0;
  Result := True;
end;
{$ENDIF}

{ _lock_file(f, dotlock) }
procedure LockFile(F: TFdStream; DotLock: Boolean = True);
var
  DotlockDone: Boolean;
  Err: Integer;
  PreLock: TFdStream;
  PreName: string;
begin
  DotlockDone := False;
  Err := 0;
  PreName := '';
  try
    {$IFDEF UNIX}
    { first the lock of the system }
    if not LockfFile(F, True, Err) then
    begin
      { someone else has it, or the disk is read only }
      if (Err = 11) or (Err = 13) or (Err = 30) then
        raise EExternalClashError.CreatePy('ExternalClashError',
          'lockf: lock unavailable: ' + F.FileName)
      else
        raise OsErr(Err, F.FileName);
    end;
    {$ENDIF}
    { then a file next to it, which other mail programs respect }
    if DotLock then
    begin
      try
        PreLock := CreateTemporary(F.FileName + '.lock');
        PreName := PreLock.FileName;
        PreLock.Free;
      except
        on E: EMailboxOSError do
          { no right to write here, so go on without that file }
          if (E.Errno = 13) or (E.Errno = 30) then
            Exit
          else
            raise;
      end;
      try
        try
          { a link fails when the name exists, so only one can win }
          OsLink(PreName, F.FileName + '.lock');
          DotlockDone := True;
          OsRemove(PreName);
        except
          { no links here, so rename instead }
          on E: EMailboxOSError do
            if (E.Errno = 1) or (E.Errno = 13) then
            begin
              OsRename(PreName, F.FileName + '.lock');
              DotlockDone := True;
            end
            else
              raise;
        end;
      except
        on E: EMailboxOSError do
          { the name exists, so someone else has the lock }
          if (E.Errno = 17) and not DotlockDone then
          begin
            OsRemove(PreName);
            raise EExternalClashError.CreatePy('ExternalClashError',
              'dot lock unavailable: ' + F.FileName);
          end
          else
            raise;
      end;
    end;
  except
    {$IFDEF UNIX}
    { give back what we have got so far }
    LockfFile(F, False, Err);
    {$ENDIF}
    if DotlockDone then
      OsRemove(F.FileName + '.lock');
    raise;
  end;
  { keeps the compiler quiet }
  if Err = 0 then;
end;

{ _unlock_file(f) }
procedure UnlockFile(F: TFdStream);
var
  Err: Integer;
begin
  LockfFile(F, False, Err);
  { only there when we could make it }
  if OsExists(F.FileName + '.lock') then
    OsRemove(F.FileName + '.lock');
end;

{ ------------------------------------------------------------------ }
{ email parsing (FeedParser, compat32, non-multipart)                 }
{ ------------------------------------------------------------------ }

{ BufferedSubFile lines: split after \r\n, \r or \n, ends kept }
function SplitUniversalKeep(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := Length(S);
  Start := 1;
  I := 1;
  while I <= N do
  begin
    if S[I] = #13 then
    begin
      { both signs together are one line end }
      if (I < N) and (S[I + 1] = #10) then
        Inc(I);
      AppendStr(Result, Copy(S, Start, I - Start + 1));
      Start := I + 1;
    end
    else if S[I] = #10 then
    begin
      AppendStr(Result, Copy(S, Start, I - Start + 1));
      Start := I + 1;
    end;
    Inc(I);
  end;
  if Start <= N then
    AppendStr(Result, Copy(S, Start, MaxInt));
end;

{ headerRE = ^(From |[\041-\071\073-\176]*:|[\t ]) }
function HeaderREMatch(const Line: string): Boolean;
var
  I: Integer;
begin
  if StartsWithStr(Line, 'From ') then
    { the line that parts the mails in an mbox file }
    Exit(True);
  { the line before goes on here }
  if (Line <> '') and (Line[1] in [#9, ' ']) then
    Exit(True);
  I := 1;
  { the letters that a name can have }
  while (I <= Length(Line)) and (Line[I] in [#33..#57, #59..#126]) do
    Inc(I);
  { the name must end with a colon }
  Result := (I <= Length(Line)) and (Line[I] = ':');
end;

{ NLCRE_eol stripping }
function StripEol(const Line: string): string;
begin
  if EndsWithStr(Line, #13#10) then
    Result := Copy(Line, 1, Length(Line) - 2)
  else if EndsWithStr(Line, #13) or EndsWithStr(Line, #10) then
    Result := Copy(Line, 1, Length(Line) - 1)
  else
    Result := Line;
end;

{ bytes as the str with a surrogate for each byte >= 0x80 }
function EscapeBytes(const S: string): string;
begin
  Result := Codecs.CodecDecodeBytes(StrToBytes(S), 'ascii',
    'surrogateescape');
end;

{ and back; other letters, which a program has set, become UTF-8 }
function UnescapeBytes(const S: string): string;
begin
  Result := BytesToStr(Codecs.CodecEncodeText(S, 'utf-8',
    'surrogateescape'));
end;

procedure ParseInto(Msg: TMailboxMessage; const Data: string);
var
  Lines, Headers, LastValue: TStringArray;
  I, NLines, LineNo, K: Integer;
  Line, LastHeader, Body, Name, Value: string;

  procedure SetRaw;
  var
    J: Integer;
    V: string;
  begin
    { Compat32.header_source_parse }
    K := Pos(':', LastValue[0]);
    { the name is all before the first colon }
    Name := Copy(LastValue[0], 1, K - 1);
    V := Copy(LastValue[0], K + 1, MaxInt);
    { the other lines keep their line ends }
    for J := 1 to High(LastValue) do
      V := V + LastValue[J];
    { white space only goes away at the front }
    V := StripChars(V, [' ', #9, #13, #10], True, False);
    Value := StripChars(V, [#13, #10], False, True);
    SetLength(Msg.FHeaders, Length(Msg.FHeaders) + 1);
    Msg.FHeaders[High(Msg.FHeaders)].Name := Name;
    Msg.FHeaders[High(Msg.FHeaders)].Value := Value;
  end;

begin
  Msg.FHeaders := nil;
  Msg.FHasUnixFrom := False;
  { no headers and no text yet }
  Msg.FUnixFrom := '';
  Lines := SplitUniversalKeep(Data);
  NLines := Length(Lines);
  Headers := nil;
  I := 0;
  while I < NLines do
  begin
    Line := Lines[I];
    { the headers end here }
    if not HeaderREMatch(Line) then
    begin
      { a blank line ends the headers and is consumed; anything else
        is a MissingHeaderBodySeparatorDefect and starts the body }
      if (Line <> '') and (Line[1] in [#13, #10]) then
        Inc(I);
      Break;
    end;
    AppendStr(Headers, Line);
    Inc(I);
  end;
  Body := '';
  { _parse_headers }
  LastHeader := '';
  LastValue := nil;
  for LineNo := 0 to High(Headers) do
  begin
    Line := Headers[LineNo];
    { the header before goes on }
    if Line[1] in [' ', #9] then
    begin
      if LastHeader = '' then
        Continue;  { FirstHeaderLineIsContinuationDefect }
      AppendStr(LastValue, Line);
      Continue;
    end;
    { the header before is complete now }
    if LastHeader <> '' then
    begin
      SetRaw;
      LastHeader := '';
      LastValue := nil;
    end;
    if StartsWithStr(Line, 'From ') then
    begin
      if LineNo = 0 then
      begin
        Msg.FUnixFrom := StripEol(Line);
        Msg.FHasUnixFrom := True;
        Continue;
      end
      else if LineNo = High(Headers) then
      begin
        Body := Line;  { unreadline: it starts the body }
        Break;
      end
      else
        Continue;  { MisplacedEnvelopeHeaderDefect }
    end;
    { HeaderREMatch has found a colon, or this is no header }
    K := Pos(':', Line);
    if K = 1 then
      Continue;  { InvalidHeaderDefect }
    LastHeader := Copy(Line, 1, K - 1);
    LastValue := nil;
    AppendStr(LastValue, Line);
  end;
  { the last one has no line behind it }
  if LastHeader <> '' then
    SetRaw;
  while I < NLines do
  begin
    { all the rest is the text, as it is }
    Body := Body + Lines[I];
    Inc(I);
  end;
  Msg.FPayload := Body;
  Msg.FHasPayload := True;
  FreeAndNil(Msg.FEmail);
  if Msg.MayHaveParts then
  begin
    Msg.FEmail := Email.MessageFromBytes(Data);
    { without a boundary, for one, it is a text after all }
    if Msg.FEmail.IsMultipart then
      Msg.FPayload := ''
    else
    begin
      Msg.FPayload := UnescapeBytes(Msg.FEmail.RawPayload.S);
      FreeAndNil(Msg.FEmail);
    end;
  end;
end;

function MailboxParseMessage(const Data: string): TMailboxMessage;
begin
  Result := TMailboxMessage.CreateFromString(Data);
end;

{ ------------------------------------------------------------------ }
{ flattening (BytesGenerator)                                         }
{ ------------------------------------------------------------------ }

function HasHighBytes(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Ord(S[I]) >= 128 then
      Exit(True);
  Result := False;
end;

{ str.splitlines() for ASCII text }
function PySplitLines(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := Length(S);
  Start := 1;
  I := 1;
  while I <= N do
  begin
    { more signs end a line here than in a file }
    if S[I] in [#10, #11, #12, #13, #28, #29, #30] then
    begin
      AppendStr(Result, Copy(S, Start, I - Start));
      if (S[I] = #13) and (I < N) and (S[I + 1] = #10) then
        Inc(I);
      Start := I + 1;
    end;
    Inc(I);
  end;
  if Start <= N then
    AppendStr(Result, Copy(S, Start, MaxInt));
end;

type
  TFwsPart = record
    Fws: string;
    Part: string;
  end;

  { email.header._ValueFormatter with its _Accumulator, for us-ascii
    chunks }
  TValueFormatter = record
    MaxLen: Integer;
    Lines: TStringArray;
    Parts: array of TFwsPart;
    InitialSize: Integer;
  end;

procedure VFPush(var F: TValueFormatter; const Fws, Part: string);
begin
  SetLength(F.Parts, Length(F.Parts) + 1);
  F.Parts[High(F.Parts)].Fws := Fws;
  F.Parts[High(F.Parts)].Part := Part;
end;

function VFLen(const F: TValueFormatter): Integer;
var
  I: Integer;
begin
  { the name of the header already takes some room }
  Result := F.InitialSize;
  for I := 0 to High(F.Parts) do
    Inc(Result, Length(F.Parts[I].Fws) + Length(F.Parts[I].Part));
end;

function VFStr(const F: TValueFormatter): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(F.Parts) do
    Result := Result + F.Parts[I].Fws + F.Parts[I].Part;
end;

procedure VFNewline(var F: TValueFormatter);
var
  EF, EP, S: string;
begin
  if Length(F.Parts) = 0 then
  begin
    EF := '';
    EP := '';
  end
  else
  begin
    EF := F.Parts[High(F.Parts)].Fws;
    EP := F.Parts[High(F.Parts)].Part;
    { take the last part off for a moment }
    SetLength(F.Parts, Length(F.Parts) - 1);
  end;
  { a lone space at the end is dropped }
  if not ((EF = ' ') and (EP = '')) then
    VFPush(F, EF, EP);
  if VFLen(F) > 0 then
  begin
    S := VFStr(F);
    { is_onlyws: _initial_size == 0 and (not self or str.isspace()) }
    { a line of white space only is glued to the one before }
    if (F.InitialSize = 0) and IsPyIsSpaceStr(S) and (Length(F.Lines) > 0)
      then
      F.Lines[High(F.Lines)] := F.Lines[High(F.Lines)] + S
    else
      AppendStr(F.Lines, S);
  end;
  { the next line starts empty }
  F.Parts := nil;
  F.InitialSize := 0;
end;

{ _append_chunk: the best split point is after the last ';', else after
  the last ',', else before the last space, else before the last tab }
procedure VFAppendChunk(var F: TValueFormatter; const Fws, Part: string);
const
  SPLIT_CHARS: array[0..3] of Char = (';', ',', ' ', #9);
var
  C, I, J, Split: Integer;
  Last: TFwsPart;
  S: string;
begin
  VFPush(F, Fws, Part);
  { it still fits }
  if VFLen(F) <= F.MaxLen then
    Exit;
  Split := 0;
  { the signs in the order in which they are liked }
  for C := 0 to High(SPLIT_CHARS) do
  begin
    for I := High(F.Parts) downto 1 do
    begin
      S := F.Parts[I].Fws;
      { white space stands in front of a part }
      if (C >= 2) and (S <> '') and (S[1] = SPLIT_CHARS[C]) then
        Split := I;
      S := F.Parts[I - 1].Part;
      { the others stand at the end of a part }
      if (S <> '') and (S[Length(S)] = SPLIT_CHARS[C]) then
        Split := I;
      if Split > 0 then
        Break;
    end;
    if Split > 0 then
      Break;
  end;
  if Split = 0 then
  begin
    { there is none, on a long first line; leave the name of the header on
      a line by itself }
    Last := F.Parts[High(F.Parts)];
    SetLength(F.Parts, Length(F.Parts) - 1);
    if F.InitialSize > 0 then
    begin
      VFNewline(F);
      if Last.Fws = '' then
        Last.Fws := ' ';
    end;
    VFPush(F, Last.Fws, Last.Part);
    Exit;
  end;
  { all before the split makes one line }
  S := '';
  for J := 0 to Split - 1 do
    S := S + F.Parts[J].Fws + F.Parts[J].Part;
  AppendStr(F.Lines, S);
  { the rest begins the next line }
  Delete(F.Parts, 0, Split);
  F.InitialSize := 0;
end;

{ _ascii_split: re.split("([ \t]+)", fws+string) in (fws, part) pairs }
procedure VFAsciiSplit(var F: TValueFormatter; const Fws, S: string);
var
  T: string;
  Pieces: TStringArray;
  I, Start, N: Integer;
  InWs: Boolean;
begin
  T := Fws + S;
  Pieces := nil;
  N := Length(T);
  Start := 1;
  InWs := False;
  I := 1;
  while I <= N do
  begin
    { a piece ends where white space begins or ends }
    if (T[I] in [' ', #9]) <> InWs then
    begin
      AppendStr(Pieces, Copy(T, Start, I - Start));
      Start := I;
      InWs := not InWs;
    end;
    Inc(I);
  end;
  AppendStr(Pieces, Copy(T, Start, MaxInt));
  { it must end with text, so add an empty one }
  if InWs then
    AppendStr(Pieces, '');
  { Pieces alternate text, ws, text, ... starting and ending with text }
  if Pieces[0] <> '' then
    Insert('', Pieces, 0)
  else
    Delete(Pieces, 0, 1);
  I := 0;
  while I + 1 <= High(Pieces) do
  begin
    VFAppendChunk(F, Pieces[I], Pieces[I + 1]);
    Inc(I, 2);
  end;
end;

{ Header(value, header_name=name).encode(linesep=Eol, maxlinelen=MaxLen) }
function HeaderEncode(const Name, Value: string; MaxLen: Integer;
  const Eol: string): string;
var
  F: TValueFormatter;
  Lines: TStringArray;
  I, J, K: Integer;
  SLine, Fws: string;
  Found: Boolean;
begin
  F.Lines := nil;
  F.Parts := nil;
  { the name, the colon and the space }
  F.InitialSize := Length(Name) + 2;
  F.MaxLen := MaxLen;
  if MaxLen = 0 then
    { 0 means no limit }
    F.MaxLen := 1000000;
  Lines := PySplitLines(Value);
  if Length(Lines) > 0 then
    VFAsciiSplit(F, '', Lines[0])
  else
    VFAsciiSplit(F, '', '');
  for I := 1 to High(Lines) do
  { a new line in the value is a new line in the header }
  begin
    VFNewline(F);
    SLine := PyLStrip(Lines[I]);
    { the white space at the front of this line }
    Fws := Copy(Lines[I], 1, Length(Lines[I]) - Length(SLine));
    VFAsciiSplit(F, Fws, SLine);
  end;
  if Length(Lines) > 1 then
    VFNewline(F);
  VFPush(F, ' ', '');  { add_transition }
  VFNewline(F);
  Result := '';
  for I := 0 to High(F.Lines) do
  begin
    { the lines get their line end here }
    if I > 0 then
      Result := Result + Eol;
    Result := Result + F.Lines[I];
  end;
  { _embedded_header = re.compile(r'\n[^ \t]+:') }
  for I := 1 to Length(Result) do
    if Result[I] = #10 then
    begin
      { a line break with a name and a colon behind would make a new header }
      Found := False;
      J := I + 1;
      K := 0;
      while (J <= Length(Result)) and not (Result[J] in [' ', #9]) do
      begin
        if (Result[J] = ':') and (K > 0) then
        begin
          Found := True;
          Break;
        end;
        Inc(K);
        Inc(J);
      end;
      if Found then
        raise EMailboxHeaderParseError.CreatePy('HeaderParseError',
          'header value appears to contain an embedded header: ' +
          PyRepr(Result));
    end;
end;

{ repr() of a bytes value }
function PyBytesRepr(const S: string): string;
var
  Q: Char;
  I: Integer;
  C: Char;
begin
  { the same choice of quotes as for texts }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := 'b' + Q;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '\': Result := Result + '\\';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #0..#8, #11, #12, #14..#31, #127..#255:
        Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2));
    else
      if C = Q then
        Result := Result + '\' + Q
      else
        Result := Result + C;
    end;
  end;
  Result := Result + Q;
end;

{ Compat32.fold_binary(name, value) with linesep Eol, then
  BytesGenerator._write_headers' verify_generated_headers check }
function FoldHeader(const Name, Value: string; MaxLen: Integer;
  const Eol: string): string;
var
  Body: string;
  I: Integer;
  Bad: Boolean;
begin
  { other letters go out as they are }
  if HasHighBytes(Value) then
    Result := Name + ': ' + Value + Eol
  else
    Result := Name + ': ' + HeaderEncode(Name, Value, MaxLen, Eol) + Eol;
  { NEWLINE_WITHOUT_FWSP_BYTES = \r\n[^ \t]|\r[^ \n\t]|\n[^ \t] }
  Body := Copy(Result, 1, Length(Result) - Length(Eol));
  Bad := False;
  for I := 1 to Length(Body) - 1 do
    if ((Body[I] = #13) and (Body[I + 1] = #10) and (I + 2 <= Length(Body))
      and not (Body[I + 2] in [' ', #9])) or
      ((Body[I] = #13) and not (Body[I + 1] in [' ', #10, #9])) or
      ((Body[I] = #10) and not (Body[I + 1] in [' ', #9])) then
    { a new line without white space would begin another header }
    begin
      Bad := True;
      Break;
    end;
  if Bad then
    raise EMailboxHeaderParseError.CreatePy('HeaderWriteError',
      'folded header contains newline: ' + PyBytesRepr(Result));
end;

{ fcre.sub('>From ', payload) with re.MULTILINE '^From ' }
function MangleFromLines(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    { only at the start of a line }
    if ((I = 1) or (S[I - 1] = #10)) and
      (Copy(S, I, 5) = 'From ') then
      Result := Result + '>';
    Result := Result + S[I];
    Inc(I);
  end;
end;

{ Generator._write_lines with _NL = Eol }
function WriteLines(const S, Eol: string): string;
var
  Parts: TStringArray;
  I, Start, N: Integer;
begin
  Result := '';
  if S = '' then
    Exit;
  Parts := nil;
  N := Length(S);
  Start := 1;
  I := 1;
  while I <= N do
  begin
    { all kinds of line ends become the same one }
    if S[I] = #13 then
    begin
      AppendStr(Parts, Copy(S, Start, I - Start));
      if (I < N) and (S[I + 1] = #10) then
        Inc(I);
      Start := I + 1;
    end
    else if S[I] = #10 then
    begin
      AppendStr(Parts, Copy(S, Start, I - Start));
      Start := I + 1;
    end;
    Inc(I);
  end;
  AppendStr(Parts, Copy(S, Start, MaxInt));
  { the last part has no line end }
  for I := 0 to High(Parts) - 1 do
    Result := Result + Parts[I] + Eol;
  Result := Result + Parts[High(Parts)];
end;

function FlattenMsg(Msg: TMailboxMessage; MangleFrom, UnixFrom: Boolean;
  MaxLen: Integer = 0; const Eol: string = #10): string;
var
  Body, Payload, Head, UFrom: string;
  I: Integer;
begin
  if (Msg.FEmail <> nil) or Msg.MayHaveParts then
    Exit(Msg.FlattenParts(MangleFrom, UnixFrom, MaxLen, Eol));
  Result := '';
  if UnixFrom then
  begin
    UFrom := '';
    if Msg.FHasUnixFrom then
      UFrom := Msg.FUnixFrom;
    if UFrom = '' then
      { there must be one, so make it up }
      UFrom := 'From nobody ' + CtimeNow;
    Result := UFrom + Eol;
  end;
  { _dispatch -> _handle_text into the body buffer first }
  Body := '';
  if Msg.FHasPayload then
  begin
    Payload := Msg.FPayload;
    if MangleFrom then
    begin
      Payload := MangleFromLines(Payload);
      { BytesGenerator stores the mangled payload back when it holds
        surrogate-escaped bytes }
      if HasHighBytes(Msg.FPayload) then
        Msg.FPayload := Payload;
    end;
    { the text gets the wanted line ends }
    Body := WriteLines(Payload, Eol);
  end;
  Head := '';
  { the headers, then an empty line, then the text }
  for I := 0 to High(Msg.FHeaders) do
    Head := Head + FoldHeader(Msg.FHeaders[I].Name, Msg.FHeaders[I].Value,
      MaxLen, Eol);
  Result := Result + Head + Eol + Body;
end;

{ ------------------------------------------------------------------ }
{ sources                                                             }
{ ------------------------------------------------------------------ }

function SrcMessage(Msg: TMailboxMessage): TMbSource;
begin
  Result.Kind := mskMessage;
  Result.Msg := Msg;
  Result.Data := '';
  Result.Stream := nil;
end;

function SrcBytes(const Data: TByteArray): TMbSource;
begin
  Result := SrcBytesStr(BytesToStr(Data));
end;

function SrcBytesStr(const Data: string): TMbSource;
begin
  Result.Kind := mskBytes;
  Result.Msg := nil;
  Result.Data := Data;
  Result.Stream := nil;
end;

function SrcText(const S: string): TMbSource;
begin
  Result.Kind := mskText;
  Result.Msg := nil;
  Result.Data := S;
  Result.Stream := nil;
end;

function SrcStream(Stream: TStream): TMbSource;
begin
  Result.Kind := mskStream;
  Result.Msg := nil;
  Result.Data := '';
  Result.Stream := Stream;
end;

{ Mailbox._string_to_bytes }
function StringToBytes(const S: string): string;
begin
  { a text with other letters would need an encoding }
  if HasHighBytes(S) then
    raise EMailboxValueError.CreatePy('ValueError',
      'String input must be ASCII-only; use bytes or a Message instead');
  Result := S;
end;

{ TextIOWrapper(newline=None) translation: \r\n and \r become \n }
function UniversalNewlines(const S: string): string;
begin
  { first the pairs, or they would become two }
  Result := ReplaceAll(ReplaceAll(S, #13#10, #10), #13, #10);
end;

{ readline() on a binary file object }
function StreamReadLine(S: TStream): string;
var
  C: Char;
begin
  Result := '';
  while S.Read(C, 1) = 1 do
  begin
    Result := Result + C;
    { the line end belongs to the line }
    if C = #10 then
      Break;
  end;
end;

function StreamReadAll(S: TStream): string;
var
  Buf: array[0..4095] of Char;
  N: Integer;
begin
  Result := '';
  repeat
    N := S.Read(Buf, SizeOf(Buf));
    if N > 0 then
      Result := Result + Copy(Buf, 0, N);
  until N <= 0;
end;

{ ------------------------------------------------------------------ }
{ TMailboxMessage                                                     }
{ ------------------------------------------------------------------ }

{ an error of the unit Email as one of this unit }
function EmailErr(E: EPyError): EMailboxPyError;
begin
  if (E is Email.EMessageParseError) or (E is Email.EHeaderWriteError) then
    Result := EMailboxHeaderParseError.CreatePy(E.PyName, E.Message)
  else if E is EPyTypeError then
    Result := EMailboxTypeError.CreatePy(E.PyName, E.Message)
  else if E is EPyValueError then
    Result := EMailboxValueError.CreatePy(E.PyName, E.Message)
  else if E is EPyAttributeError then
    Result := EMailboxAttributeError.CreatePy(E.PyName, E.Message)
  else
    Result := EMailboxPyError.CreatePy(E.PyName, E.Message);
end;

constructor TMailboxMessage.Create;
begin
  inherited Create;
  FEmail := nil;
  FHeaders := nil;
  FPayload := '';
  FHasPayload := False;
  FUnixFrom := '';
  FHasUnixFrom := False;
  InitDefaults;
end;

constructor TMailboxMessage.CreateFromBytes(const Data: TByteArray);
begin
  { this one also sets the defaults }
  CreateFromString(BytesToStr(Data));
end;

constructor TMailboxMessage.CreateFromString(const Data: string);
begin
  Create;
  ParseInto(Self, Data);
end;

constructor TMailboxMessage.CreateFromStream(Stream: TStream);
begin
  { message_from_binary_file reads through a TextIOWrapper with
    universal newlines }
  CreateFromString(UniversalNewlines(StreamReadAll(Stream)));
end;

constructor TMailboxMessage.CreateFromMessage(Src: TMailboxMessage);
begin
  Create;
  { the order matters: it can take the first line first }
  PrepareFrom(Src);
  BecomeMessage(Src);
  { the old message knows how its marks are called elsewhere }
  Src.ExplainTo(Self);
end;

constructor TMailboxMessage.CreateFromEmail(Src: Email.TMessage);
var
  Payload: Email.TOptStr;
begin
  Create;
  FEmail := Src.DeepCopy;
  SyncFromEmail(FEmail);
  if not Src.IsMultipart then
  begin
    Payload := Src.RawPayload;
    FHasPayload := Payload.Has;
    FPayload := UnescapeBytes(Payload.S);
    FreeAndNil(FEmail);
  end;
end;

destructor TMailboxMessage.Destroy;
begin
  FEmail.Free;
  inherited Destroy;
end;

{ gives Target the headers and the first line of this message }
procedure TMailboxMessage.SyncToEmail(Target: Email.TMessage);
var
  Name: string;
  I: Integer;
begin
  for Name in Target.Keys do
    Target.DelItem(Name);
  for I := 0 to High(FHeaders) do
    Target.SetRaw(EscapeBytes(FHeaders[I].Name),
      Email.FVStr(EscapeBytes(FHeaders[I].Value)));
  if FHasUnixFrom then
    Target.SetUnixFrom(Email.OS(EscapeBytes(FUnixFrom)))
  else
    Target.SetUnixFrom(Email.ONone);
end;

{ takes the headers and the first line of Source }
procedure TMailboxMessage.SyncFromEmail(Source: Email.TMessage);
var
  Items: Email.TFields;
  First: Email.TOptStr;
  I: Integer;
begin
  Items := Source.RawItems;
  SetLength(FHeaders, Length(Items));
  for I := 0 to High(Items) do
  begin
    FHeaders[I].Name := UnescapeBytes(Items[I].Name);
    FHeaders[I].Value := UnescapeBytes(Items[I].Value.S);
  end;
  First := Source.GetUnixFrom;
  FHasUnixFrom := First.Has;
  FUnixFrom := UnescapeBytes(First.S);
end;

function TMailboxMessage.MayHaveParts: Boolean;
var
  Value: string;
begin
  Result := False;
  if Get('Content-Type', Value) then
  begin
    { quick, as most messages have only a text }
    Value := LowerAscii(Value);
    if (Pos('multipart', Value) > 0) or (Pos('message', Value) > 0) then
      Result := StartsWithStr(PyLStrip(Value), 'multipart/') or
        StartsWithStr(PyLStrip(Value), 'message/');
  end;
end;

function TMailboxMessage.EmailFlatten(M: Email.TMessage;
  MangleFrom, UnixFrom: Boolean; MaxHeaderLen: Integer;
  const Eol: string): string;
const
  MANGLE: array[Boolean] of Email.TMangle = (mfFalse, mfTrue);
var
  Fp: TMemoryStream;
  G: Email.TBytesGenerator;
begin
  Fp := TMemoryStream.Create;
  try
    G := Email.TBytesGenerator.Create(Fp, MANGLE[MangleFrom], MaxHeaderLen);
    try
      try
        G.Flatten(M, UnixFrom, Eol);
      except
        on E: EPyError do
          raise EmailErr(E);
      end;
    finally
      G.Free;
    end;
    Result := '';
    SetLength(Result, Fp.Size);
    if Result <> '' then
      Move(Fp.Memory^, Result[1], Length(Result));
  finally
    Fp.Free;
  end;
end;

function TMailboxMessage.FlattenParts(MangleFrom, UnixFrom: Boolean;
  MaxHeaderLen: Integer; const Eol: string): string;
var
  M: Email.TMessage;
begin
  M := FEmail;
  if M = nil then
    M := ToEmail
  else
    SyncToEmail(M);
  try
    Result := EmailFlatten(M, MangleFrom, UnixFrom, MaxHeaderLen, Eol);
    { the generator has set a boundary if there was none }
    SyncFromEmail(M);
  finally
    if M <> FEmail then
      M.Free;
  end;
end;

function TMailboxMessage.ToEmail: Email.TMessage;
begin
  if FEmail <> nil then
    Result := FEmail.DeepCopy
  else
  begin
    Result := Email.TMessage.Create;
    if FHasPayload then
      Result.SetRawPayload(Email.OS(EscapeBytes(FPayload)));
  end;
  SyncToEmail(Result);
end;

procedure TMailboxMessage.InitDefaults;
begin
end;

procedure TMailboxMessage.PrepareFrom(Src: TMailboxMessage);
begin
  if Src = nil then;
end;

procedure TMailboxMessage.BecomeMessage(Src: TMailboxMessage);
begin
  { a copy, so that both can change }
  FHeaders := Copy(Src.FHeaders);
  FreeAndNil(FEmail);
  if Src.FEmail <> nil then
    FEmail := Src.FEmail.DeepCopy;
  FPayload := Src.FPayload;
  FHasPayload := Src.FHasPayload;
  FUnixFrom := Src.FUnixFrom;
  FHasUnixFrom := Src.FHasUnixFrom;
end;

function TMailboxMessage.Clone: TMailboxMessage;
begin
  { the same class as this one }
  Result := TMailboxMessageClass(ClassType).CreateFromMessage(Self);
end;

procedure TMailboxMessage.ExplainTo(Target: TMailboxMessage);
begin
  { nothing format-specific to explain }
  if Target = nil then;
end;

function TMailboxMessage.Get(const Name: string; out Value: string): Boolean;
var
  I: Integer;
  L: string;
begin
  { names of headers do not care for big and small letters }
  L := LowerAscii(Name);
  for I := 0 to High(FHeaders) do
    if LowerAscii(FHeaders[I].Name) = L then
    begin
      Value := FHeaders[I].Value;
      Exit(True);
    end;
  Value := '';
  Result := False;
end;

function TMailboxMessage.GetHeader(const Name: string;
  const DefaultValue: string): string;
begin
  if not Get(Name, Result) then
    Result := DefaultValue;
end;

function TMailboxMessage.GetAll(const Name: string): TStringArray;
var
  I: Integer;
  L: string;
begin
  Result := nil;
  L := LowerAscii(Name);
  for I := 0 to High(FHeaders) do
    if LowerAscii(FHeaders[I].Name) = L then
      AppendStr(Result, FHeaders[I].Value);
end;

function TMailboxMessage.HasHeader(const Name: string): Boolean;
var
  V: string;
begin
  Result := Get(Name, V);
end;

procedure TMailboxMessage.AddHeader(const Name, Value: string);
begin
  SetLength(FHeaders, Length(FHeaders) + 1);
  { never replaces one, as in Python }
  FHeaders[High(FHeaders)].Name := Name;
  FHeaders[High(FHeaders)].Value := Value;
end;

procedure TMailboxMessage.SetItem(const Name, Value: string);
begin
  AddHeader(Name, Value);
end;

procedure TMailboxMessage.ReplaceHeader(const Name, Value: string);
var
  I: Integer;
  L: string;
begin
  L := LowerAscii(Name);
  for I := 0 to High(FHeaders) do
    if LowerAscii(FHeaders[I].Name) = L then
    begin
      { the place stays, and only the first one changes }
      FHeaders[I].Value := Value;
      Exit;
    end;
  raise KeyErr(L);
end;

procedure TMailboxMessage.DelHeader(const Name: string);
var
  I, J: Integer;
  L: string;
begin
  L := LowerAscii(Name);
  J := 0;
  for I := 0 to High(FHeaders) do
    { move the ones that stay to the front }
    if LowerAscii(FHeaders[I].Name) <> L then
    begin
      FHeaders[J] := FHeaders[I];
      Inc(J);
    end;
  SetLength(FHeaders, J);
end;

function TMailboxMessage.Keys: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FHeaders) do
    AppendStr(Result, FHeaders[I].Name);
end;

function TMailboxMessage.Values: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FHeaders) do
    AppendStr(Result, FHeaders[I].Value);
end;

function TMailboxMessage.HeaderCount: Integer;
begin
  Result := Length(FHeaders);
end;

function TMailboxMessage.HeaderName(I: Integer): string;
begin
  Result := FHeaders[I].Name;
end;

function TMailboxMessage.HeaderValue(I: Integer): string;
begin
  Result := FHeaders[I].Value;
end;

function TMailboxMessage.Headers: TMailboxHeaderArray;
begin
  { a copy, so the caller cannot change ours }
  Result := Copy(FHeaders);
end;

function TMailboxMessage.HasPayload: Boolean;
begin
  Result := FHasPayload;
end;

function TMailboxMessage.GetPayload: string;
var
  Bare: Email.TMessage;
  I: Integer;
begin
  if FEmail <> nil then
  begin
    { written with the headers, which end at the first empty line }
    Bare := ToEmail;
    try
      Result := EmailFlatten(Bare, False, False, 0, #10);
    finally
      Bare.Free;
    end;
    I := 0;
    if FHeaders <> nil then
      I := Pos(#10#10, Result);
    Exit(Copy(Result, I + 2, MaxInt));
  end;
  Result := FPayload;
end;

procedure TMailboxMessage.SetPayload(const S: string);
begin
  FreeAndNil(FEmail);
  FPayload := S;
  FHasPayload := True;
end;

procedure TMailboxMessage.ClearPayload;
begin
  FreeAndNil(FEmail);
  FPayload := '';
  FHasPayload := False;
end;

function TMailboxMessage.IsMultipart: Boolean;
begin
  Result := FEmail <> nil;
end;

function TMailboxMessage.PartCount: Integer;
begin
  Result := 0;
  if FEmail <> nil then
    Result := FEmail.PartCount;
end;

function TMailboxMessage.GetPayloadItem(I: Integer): Email.TMessage;
begin
  { get_payload(i) of a text }
  { DOWNPORT: raise -> error code }
  if FEmail = nil then
    raise EMailboxTypeError.CreatePy('TypeError', 'Expected list, got ' +
      BoolToStr(FHasPayload, '<class ''str''>', '<class ''NoneType''>'));
  try
    Result := FEmail.GetPayloadItem(I);
  except
    on E: EPyError do
      raise EmailErr(E);
  end;
end;

procedure TMailboxMessage.Attach(Part: Email.TMessage);
begin
  if FHasPayload and (FEmail = nil) then
  begin
    Part.Free;
    { DOWNPORT: raise -> error code }
    raise EMailboxTypeError.CreatePy('TypeError',
      'Attach is not valid on a message with a non-multipart payload');
  end;
  { the first part makes it a list }
  if FEmail = nil then
    FEmail := Email.TMessage.Create;
  FEmail.DoAttach(Part);
  FHasPayload := True;
end;

function TMailboxMessage.HasUnixFrom: Boolean;
begin
  Result := FHasUnixFrom;
end;

function TMailboxMessage.GetUnixFrom: string;
begin
  Result := FUnixFrom;
end;

procedure TMailboxMessage.SetUnixFrom(const S: string);
begin
  FUnixFrom := S;
  FHasUnixFrom := True;
end;

procedure TMailboxMessage.ClearUnixFrom;
begin
  FUnixFrom := '';
  FHasUnixFrom := False;
end;

function TMailboxMessage.Flatten(MangleFrom, UnixFrom: Boolean): string;
begin
  Result := FlattenMsg(Self, MangleFrom, UnixFrom);
end;

function TMailboxMessage.FlattenFolded(MangleFrom, UnixFrom: Boolean;
  MaxHeaderLen: Integer; const Eol: string): string;
begin
  Result := FlattenMsg(Self, MangleFrom, UnixFrom, MaxHeaderLen, Eol);
end;

function TMailboxMessage.AsBytes: TByteArray;
begin
  Result := StrToBytes(Flatten(False, False));
end;

function TMailboxMessage.AsString(UnixFrom: Boolean): string;
var
  M: Email.TMessage;
begin
  M := ToEmail;
  try
    try
      Result := M.AsString(UnixFrom);
    except
      on E: EPyError do
        raise EmailErr(E);
    end;
  finally
    M.Free;
  end;
end;

function TMailboxMessage.GetPayloadText: string;
begin
  Result := GetPayload;
end;

procedure TMailboxMessage.SetPayloadText(const S: string);
begin
  SetPayload(S);
end;

{ ------------------------------------------------------------------ }
{ MaildirMessage                                                      }
{ ------------------------------------------------------------------ }

procedure TMaildirMessage.InitDefaults;
begin
  { new means that no mail program has seen it }
  FSubdir := 'new';
  FInfo := '';
  FDate := TimeNow;
end;

function TMaildirMessage.GetSubdir: string;
begin
  Result := FSubdir;
end;

procedure TMaildirMessage.SetSubdir(const Subdir: string);
begin
  { a message can only be in these two }
  if (Subdir = 'new') or (Subdir = 'cur') then
    FSubdir := Subdir
  else
    raise EMailboxValueError.CreatePy('ValueError',
      'subdir must be ''new'' or ''cur'': ' + Subdir);
end;

function TMaildirMessage.GetFlags: string;
begin
  { this sign tells that letters for marks follow }
  if StartsWithStr(FInfo, '2,') then
    Result := Copy(FInfo, 3, MaxInt)
  else
    Result := '';
end;

procedure TMaildirMessage.SetFlags(const Flags: string);
begin
  { the letters must be in order }
  FInfo := '2,' + SortChars(Flags);
end;

procedure TMaildirMessage.AddFlag(const Flag: string);
begin
  SetFlags(CharSetUnion(GetFlags, Flag));
end;

procedure TMaildirMessage.RemoveFlag(const Flag: string);
begin
  { nothing to take away }
  if GetFlags <> '' then
    SetFlags(CharSetMinus(GetFlags, Flag));
end;

function TMaildirMessage.GetDate: Double;
begin
  Result := FDate;
end;

procedure TMaildirMessage.SetDate(Date: Double);
begin
  FDate := Date;
end;

function TMaildirMessage.GetInfo: string;
begin
  Result := FInfo;
end;

procedure TMaildirMessage.SetInfo(const Info: string);
begin
  FInfo := Info;
end;

procedure TMaildirMessage.ExplainTo(Target: TMailboxMessage);
var
  Flags: string;
begin
  Flags := GetFlags;
  { the same kind takes over all }
  if Target is TMaildirMessage then
  begin
    TMaildirMessage(Target).SetFlags(GetFlags);
    TMaildirMessage(Target).SetSubdir(GetSubdir);
    TMaildirMessage(Target).SetDate(GetDate);
  end
  else if Target is TMboxMMDFMessage then
  begin
    { S is seen, here R for read }
    if Pos('S', Flags) > 0 then
      TMboxMMDFMessage(Target).AddFlag('R');
    { cur means that it is no longer new }
    if GetSubdir = 'cur' then
      TMboxMMDFMessage(Target).AddFlag('O');
    { T is for the trash }
    if Pos('T', Flags) > 0 then
      TMboxMMDFMessage(Target).AddFlag('D');
    { F is flagged in both }
    if Pos('F', Flags) > 0 then
      TMboxMMDFMessage(Target).AddFlag('F');
    { R is replied, here A for answered }
    if Pos('R', Flags) > 0 then
      TMboxMMDFMessage(Target).AddFlag('A');
    { the date goes into the first line }
    TMboxMMDFMessage(Target).SetFromTime('MAILER-DAEMON',
      Trunc(FloorF(GetDate)));
  end
  else if Target is TMHMessage then
  begin
    { the other way round: only the ones not seen are marked }
    if Pos('S', Flags) = 0 then
      TMHMessage(Target).AddSequence('unseen');
    if Pos('R', Flags) > 0 then
      TMHMessage(Target).AddSequence('replied');
    if Pos('F', Flags) > 0 then
      TMHMessage(Target).AddSequence('flagged');
  end
  else if Target is TBabylMessage then
  begin
    if Pos('S', Flags) = 0 then
      TBabylMessage(Target).AddLabel('unseen');
    if Pos('T', Flags) > 0 then
      TBabylMessage(Target).AddLabel('deleted');
    if Pos('R', Flags) > 0 then
      TBabylMessage(Target).AddLabel('answered');
    if Pos('P', Flags) > 0 then
      TBabylMessage(Target).AddLabel('forwarded');
  end;
end;

{ ------------------------------------------------------------------ }
{ _mboxMMDFMessage                                                    }
{ ------------------------------------------------------------------ }

procedure TMboxMMDFMessage.InitDefaults;
begin
  { a line like this must be there, so begin with this name }
  SetFromNow('MAILER-DAEMON');
end;

procedure TMboxMMDFMessage.PrepareFrom(Src: TMailboxMessage);
begin
  { without the word From in front }
  if Src.FHasUnixFrom and StartsWithStr(Src.FUnixFrom, 'From ') then
    SetFrom(Copy(Src.FUnixFrom, 6, MaxInt));
end;

function TMboxMMDFMessage.GetFrom: string;
begin
  Result := FFrom;
end;

procedure TMboxMMDFMessage.SetFrom(const AFrom: string);
begin
  FFrom := AFrom;
end;

procedure TMboxMMDFMessage.SetFromTime(const AFrom: string; UnixSecs: Int64);
begin
  FFrom := AFrom + ' ' + MailboxAsctime(UnixSecs);
end;

procedure TMboxMMDFMessage.SetFromNow(const AFrom: string);
begin
  SetFromTime(AFrom, TimeNowSecs);
end;

function TMboxMMDFMessage.GetFlags: string;
begin
  { the marks stand in two headers }
  Result := GetHeader('Status', '') + GetHeader('X-Status', '');
end;

procedure TMboxMMDFMessage.SetFlags(const Flags: string);
var
  Rest, StatusFlags, XStatusFlags: string;
  C: Char;
begin
  { each letter once }
  Rest := UniqueChars(Flags);
  StatusFlags := '';
  XStatusFlags := '';
  { these two belong into the first header, in this order }
  for C in 'RO' do
    if Pos(C, Rest) > 0 then
    begin
      StatusFlags := StatusFlags + C;
      Delete(Rest, Pos(C, Rest), 1);
    end;
  { and these three into the second }
  for C in 'DFA' do
    if Pos(C, Rest) > 0 then
    begin
      XStatusFlags := XStatusFlags + C;
      Delete(Rest, Pos(C, Rest), 1);
    end;
  { all others go to the end, in order }
  XStatusFlags := XStatusFlags + SortChars(Rest);
  { keep the place of the header when it is there }
  if HasHeader('Status') then
    ReplaceHeader('Status', StatusFlags)
  else
    AddHeader('Status', StatusFlags);
  if HasHeader('X-Status') then
    ReplaceHeader('X-Status', XStatusFlags)
  else
    AddHeader('X-Status', XStatusFlags);
end;

procedure TMboxMMDFMessage.AddFlag(const Flag: string);
begin
  SetFlags(CharSetUnion(GetFlags, Flag));
end;

procedure TMboxMMDFMessage.RemoveFlag(const Flag: string);
begin
  { without these headers there are no marks }
  if HasHeader('Status') or HasHeader('X-Status') then
    SetFlags(CharSetMinus(GetFlags, Flag));
end;

procedure TMboxMMDFMessage.ExplainTo(Target: TMailboxMessage);
var
  Flags, MaybeDate, F: string;
  Words: TStringArray;
  I, N: Integer;
  Secs: Int64;
begin
  { the letters stand for other things in the other kinds }
  Flags := GetFlags;
  if Target is TMaildirMessage then
  begin
    if Pos('O', Flags) > 0 then
      TMaildirMessage(Target).SetSubdir('cur');
    if Pos('F', Flags) > 0 then
      TMaildirMessage(Target).AddFlag('F');
    if Pos('A', Flags) > 0 then
      TMaildirMessage(Target).AddFlag('R');
    if Pos('R', Flags) > 0 then
      TMaildirMessage(Target).AddFlag('S');
    if Pos('D', Flags) > 0 then
      TMaildirMessage(Target).AddFlag('T');
    { the marks are no headers there }
    Target.DelHeader('status');
    Target.DelHeader('x-status');
    { ' '.join(self.get_from().split()[-5:]) }
    { the last five words are the date }
    Words := nil;
    F := GetFrom;
    I := 1;
    while I <= Length(F) do
    begin
      while (I <= Length(F)) and IsPySpace(F[I]) do
        Inc(I);
      if I > Length(F) then
        Break;
      N := I;
      while (I <= Length(F)) and not IsPySpace(F[I]) do
        Inc(I);
      AppendStr(Words, Copy(F, N, I - N));
    end;
    MaybeDate := '';
    N := Length(Words) - 5;
    if N < 0 then
      N := 0;
    for I := N to High(Words) do
    begin
      if I > N then
        MaybeDate := MaybeDate + ' ';
      MaybeDate := MaybeDate + Words[I];
    end;
    { when they are none, the time of now stays }
    if StrptimeFromLine(MaybeDate, Secs) then
      TMaildirMessage(Target).SetDate(Secs);
  end
  else if Target is TMboxMMDFMessage then
  begin
    TMboxMMDFMessage(Target).SetFlags(GetFlags);
    TMboxMMDFMessage(Target).SetFrom(GetFrom);
  end
  else if Target is TMHMessage then
  begin
    if Pos('R', Flags) = 0 then
      TMHMessage(Target).AddSequence('unseen');
    if Pos('A', Flags) > 0 then
      TMHMessage(Target).AddSequence('replied');
    if Pos('F', Flags) > 0 then
      TMHMessage(Target).AddSequence('flagged');
    Target.DelHeader('status');
    Target.DelHeader('x-status');
  end
  else if Target is TBabylMessage then
  begin
    if Pos('R', Flags) = 0 then
      TBabylMessage(Target).AddLabel('unseen');
    if Pos('D', Flags) > 0 then
      TBabylMessage(Target).AddLabel('deleted');
    if Pos('A', Flags) > 0 then
      TBabylMessage(Target).AddLabel('answered');
    Target.DelHeader('status');
    Target.DelHeader('x-status');
  end;
end;

{ ------------------------------------------------------------------ }
{ MHMessage                                                           }
{ ------------------------------------------------------------------ }

procedure TMHMessage.InitDefaults;
begin
  FSequences := nil;
end;

function TMHMessage.GetSequences: TStringArray;
begin
  { a copy, so the caller cannot change ours }
  Result := Copy(FSequences);
end;

procedure TMHMessage.SetSequences(const Sequences: TStringArray);
begin
  FSequences := Copy(Sequences);
end;

procedure TMHMessage.AddSequence(const Sequence: string);
begin
  { each name only once }
  if not StrArrayHas(FSequences, Sequence) then
    AppendStr(FSequences, Sequence);
end;

procedure TMHMessage.RemoveSequence(const Sequence: string);
var
  I: Integer;
begin
  for I := 0 to High(FSequences) do
    if FSequences[I] = Sequence then
    begin
      Delete(FSequences, I, 1);
      Exit;
    end;
end;

procedure TMHMessage.ExplainTo(Target: TMailboxMessage);
var
  I: Integer;
begin
  if Target is TMaildirMessage then
  begin
    { a message in cur without S has been seen in the list, but not read }
    if StrArrayHas(FSequences, 'unseen') then
      TMaildirMessage(Target).SetSubdir('cur')
    else
    begin
      TMaildirMessage(Target).SetSubdir('cur');
      TMaildirMessage(Target).AddFlag('S');
    end;
    if StrArrayHas(FSequences, 'flagged') then
      TMaildirMessage(Target).AddFlag('F');
    if StrArrayHas(FSequences, 'replied') then
      TMaildirMessage(Target).AddFlag('R');
  end
  else if Target is TMboxMMDFMessage then
  begin
    { both marks: read and old }
    if not StrArrayHas(FSequences, 'unseen') then
      TMboxMMDFMessage(Target).AddFlag('RO')
    else
      TMboxMMDFMessage(Target).AddFlag('O');
    if StrArrayHas(FSequences, 'flagged') then
      TMboxMMDFMessage(Target).AddFlag('F');
    if StrArrayHas(FSequences, 'replied') then
      TMboxMMDFMessage(Target).AddFlag('A');
  end
  else if Target is TMHMessage then
  begin
    for I := 0 to High(FSequences) do
      TMHMessage(Target).AddSequence(FSequences[I]);
  end
  else if Target is TBabylMessage then
  begin
    if StrArrayHas(FSequences, 'unseen') then
      TBabylMessage(Target).AddLabel('unseen');
    if StrArrayHas(FSequences, 'replied') then
      TBabylMessage(Target).AddLabel('answered');
  end;
end;

{ ------------------------------------------------------------------ }
{ BabylMessage                                                        }
{ ------------------------------------------------------------------ }

procedure TBabylMessage.InitDefaults;
begin
  FLabels := nil;
  { the short headers that a reader shows }
  FVisible := TMailboxMessage.Create;
end;

destructor TBabylMessage.Destroy;
begin
  FVisible.Free;
  inherited Destroy;
end;

function TBabylMessage.GetLabels: TMbLabelArray;
begin
  Result := Copy(FLabels);
end;

function TBabylMessage.GetLabelNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FLabels) do
    { labels from a file are bytes, the others are texts }
    if not FLabels[I].IsBytes then
      AppendStr(Result, FLabels[I].Text);
end;

procedure TBabylMessage.SetLabels(const ALabels: TStringArray);
var
  I: Integer;
begin
  SetLength(FLabels, Length(ALabels));
  for I := 0 to High(ALabels) do
  begin
    FLabels[I].Text := ALabels[I];
    FLabels[I].IsBytes := False;
  end;
end;

procedure TBabylMessage.SetLabelList(const ALabels: TMbLabelArray);
begin
  FLabels := Copy(ALabels);
end;

function LabelIndex(const L: TMbLabelArray; const Text: string;
  IsBytes: Boolean): Integer;
var
  I: Integer;
begin
  for I := 0 to High(L) do
    { as in Python, a text never equals bytes }
    if (L[I].Text = Text) and (L[I].IsBytes = IsBytes) then
      Exit(I);
  Result := -1;
end;

procedure TBabylMessage.AddLabel(const ALabel: string);
begin
  if LabelIndex(FLabels, ALabel, False) < 0 then
  begin
    SetLength(FLabels, Length(FLabels) + 1);
    FLabels[High(FLabels)].Text := ALabel;
    FLabels[High(FLabels)].IsBytes := False;
  end;
end;

procedure TBabylMessage.RemoveLabel(const ALabel: string);
var
  I: Integer;
begin
  I := LabelIndex(FLabels, ALabel, False);
  if I >= 0 then
    Delete(FLabels, I, 1);
end;

function TBabylMessage.GetVisible: TMailboxMessage;
begin
  { a copy, which the caller has to free }
  Result := TMailboxMessage.CreateFromMessage(FVisible);
end;

procedure TBabylMessage.SetVisible(Visible: TMailboxMessage);
var
  N: TMailboxMessage;
begin
  { copy first, as it may be our own }
  N := TMailboxMessage.CreateFromMessage(Visible);
  FVisible.Free;
  FVisible := N;
end;

procedure TBabylMessage.SetVisibleBytes(const Data: string);
var
  N: TMailboxMessage;
begin
  N := TMailboxMessage.CreateFromString(Data);
  FVisible.Free;
  FVisible := N;
end;

procedure TBabylMessage.UpdateVisible;
var
  Names: TStringArray;
  I: Integer;
  V: string;
  M: Email.TMessage;
const
  Std: array[0..5] of string =
    ('Date', 'From', 'Reply-To', 'To', 'CC', 'Subject');

  { self[header]: with letters beyond ASCII it is a Header object, which is
    written as an encoded word }
  function Fetch(const Name: string): Boolean;
  begin
    Result := Get(Name, V);
    if Result and HasHighBytes(V) then
    begin
      M := ToEmail;
      try
        V := (M.Get(Name).V.Obj as Email.THeader).Encode;
      finally
        M.Free;
      end;
    end;
  end;

begin
  Names := FVisible.Keys;
  { the ones that are there follow the full headers }
  for I := 0 to High(Names) do
    if Fetch(Names[I]) then
      FVisible.ReplaceHeader(Names[I], V)
    else
      FVisible.DelHeader(Names[I]);
  { then the usual ones, when they are missing }
  for I := 0 to High(Std) do
    if not FVisible.HasHeader(Std[I]) and Fetch(Std[I]) then
      FVisible.AddHeader(Std[I], V);
end;

procedure TBabylMessage.ExplainTo(Target: TMailboxMessage);
  function Has(const S: string): Boolean;
  begin
    Result := LabelIndex(FLabels, S, False) >= 0;
  end;
var
  I: Integer;
  V: TMailboxMessage;
begin
  if Target is TMaildirMessage then
  begin
    { a message in cur without S has been seen in the list, but not read }
    if Has('unseen') then
      TMaildirMessage(Target).SetSubdir('cur')
    else
    begin
      TMaildirMessage(Target).SetSubdir('cur');
      TMaildirMessage(Target).AddFlag('S');
    end;
    if Has('forwarded') or Has('resent') then
      TMaildirMessage(Target).AddFlag('P');
    if Has('answered') then
      TMaildirMessage(Target).AddFlag('R');
    if Has('deleted') then
      TMaildirMessage(Target).AddFlag('T');
  end
  else if Target is TMboxMMDFMessage then
  begin
    { both marks: read and old }
    if not Has('unseen') then
      TMboxMMDFMessage(Target).AddFlag('RO')
    else
      TMboxMMDFMessage(Target).AddFlag('O');
    if Has('deleted') then
      TMboxMMDFMessage(Target).AddFlag('D');
    if Has('answered') then
      TMboxMMDFMessage(Target).AddFlag('A');
  end
  else if Target is TMHMessage then
  begin
    if Has('unseen') then
      TMHMessage(Target).AddSequence('unseen');
    if Has('answered') then
      TMHMessage(Target).AddSequence('replied');
  end
  else if Target is TBabylMessage then
  begin
    { the short headers go along too }
    V := GetVisible;
    try
      TBabylMessage(Target).SetVisible(V);
    finally
      V.Free;
    end;
    for I := 0 to High(FLabels) do
      { only the ones it does not have yet }
      if LabelIndex(TBabylMessage(Target).FLabels, FLabels[I].Text,
        FLabels[I].IsBytes) < 0 then
      begin
        SetLength(TBabylMessage(Target).FLabels,
          Length(TBabylMessage(Target).FLabels) + 1);
        TBabylMessage(Target).FLabels[High(TBabylMessage(Target).FLabels)]
          := FLabels[I];
      end;
  end;
end;

{ ------------------------------------------------------------------ }
{ Mailbox                                                             }
{ ------------------------------------------------------------------ }

constructor TMailbox.Create(const APath: string; Factory: TMailboxFactory;
  CreateIfMissing: Boolean);
begin
  inherited Create;
  { the classes below use it }
  if CreateIfMissing then;
  FPath := ExcludeTrailingPathDelimiter(ExpandFileName(
    ExpandUserPath(APath)));
  FFactory := Factory;
end;

function TMailbox.Path: string;
begin
  Result := FPath;
end;

function TMailbox.AppendNewline: Boolean;
begin
  Result := False;
end;

{ Mailbox._dump_message }
procedure TMailbox.DumpMessage(const Src: TMbSource; Target: TStream;
  MangleFrom: Boolean);
var
  Data, Line, LastLine: string;
  HaveLast: Boolean;
begin
  case Src.Kind of
    mskMessage:
      begin
        Data := Src.Msg.Flatten(MangleFrom, False);
        { the line ends of the system }
        Data := ReplaceAll(Data, #10, LineSep);
        StreamWrite(Target, Data);
        { the next message needs a line of its own }
        if AppendNewline and not EndsWithStr(Data, LineSep) then
          StreamWrite(Target, LineSep);
      end;
    mskBytes, mskText:
      begin
        if Src.Kind = mskText then
          Data := StringToBytes(Src.Data)
        else
          Data := Src.Data;
        if MangleFrom then
          { a line like this would begin a new message }
          Data := ReplaceAll(Data, #10'From ', #10'>From ');
        Data := ReplaceAll(Data, #10, LineSep);
        StreamWrite(Target, Data);
        if AppendNewline and not EndsWithStr(Data, LineSep) then
          StreamWrite(Target, LineSep);
      end;
    mskStream:
      begin
        LastLine := '';
        HaveLast := False;
        while True do
        begin
          Line := StreamReadLine(Src.Stream);
          { all kinds of line ends become the same one }
          if EndsWithStr(Line, #13#10) then
            Line := Copy(Line, 1, Length(Line) - 2) + #10
          else if EndsWithStr(Line, #13) then
            Line := Copy(Line, 1, Length(Line) - 1) + #10;
          if Line = '' then
            Break;
          if MangleFrom and StartsWithStr(Line, 'From ') then
            Line := '>From ' + Copy(Line, 6, MaxInt);
          Line := ReplaceAll(Line, #10, LineSep);
          StreamWrite(Target, Line);
          LastLine := Line;
          HaveLast := True;
        end;
        if AppendNewline and HaveLast and (LastLine <> '') and
          not EndsWithStr(LastLine, LineSep) then
          StreamWrite(Target, LineSep);
      end;
  end;
end;

{ ------------------------------------------------------------------ }
{ integer-keyed dict-like methods                                     }
{ ------------------------------------------------------------------ }

function TIntKeyMailbox.GetStringKey(Key: Int64): string;
var
  M: TMailboxMessage;
begin
  { read and write it once, as Python does }
  M := TMailboxMessage.CreateFromString(GetBytesStr(Key));
  try
    Result := M.AsString(False);
  finally
    M.Free;
  end;
end;

function TIntKeyMailbox.AddMessage(Msg: TMailboxMessage): Int64;
begin
  Result := Add(SrcMessage(Msg));
end;

function TIntKeyMailbox.AddBytes(const Data: TByteArray): Int64;
begin
  Result := Add(SrcBytes(Data));
end;

function TIntKeyMailbox.AddText(const S: string): Int64;
begin
  Result := Add(SrcText(S));
end;

function TIntKeyMailbox.AddStream(Stream: TStream): Int64;
begin
  Result := Add(SrcStream(Stream));
end;

procedure TIntKeyMailbox.SetItem(Key: Int64; Msg: TMailboxMessage);
begin
  SetItemSrc(Key, SrcMessage(Msg));
end;

procedure TIntKeyMailbox.Discard(Key: Int64);
begin
  try
    Remove(Key);
  except
    { a missing one is fine here }
    on EMailboxKeyError do
      ;
  end;
end;

function TIntKeyMailbox.Item(Key: Int64): TMailboxMessage;
var
  F: TMemoryStream;
begin
  { the program can bring its own way to make a message }
  if not Assigned(FFactory) then
    Result := GetMessage(Key)
  else
  begin
    F := GetFileStream(Key);
    try
      Result := FFactory(F);
    finally
      { it only had to be read }
      F.Free;
    end;
  end;
end;

function TIntKeyMailbox.GetDefault(Key: Int64): TMailboxMessage;
begin
  try
    Result := Item(Key);
  except
    on EMailboxKeyError do
      Result := nil;
  end;
end;

function TIntKeyMailbox.TryGetMessage(Key: Int64;
  out Msg: TMailboxMessage): Boolean;
begin
  Msg := GetDefault(Key);
  Result := Msg <> nil;
end;

function TIntKeyMailbox.Pop(Key: Int64): TMailboxMessage;
begin
  try
    Result := Item(Key);
  except
    on EMailboxKeyError do
      Exit(nil);
  end;
  Discard(Key);
end;

function TIntKeyMailbox.PopItem(out Key: Int64): TMailboxMessage;
var
  K: TInt64Array;
begin
  K := Keys;
  if Length(K) = 0 then
    raise KeyErr('No messages in mailbox');
  { the first one, whichever it is }
  Key := K[0];
  Result := Pop(Key);
end;

procedure TIntKeyMailbox.Clear;
var
  K: TInt64Array;
  I: Integer;
begin
  K := Keys;
  { a copy of the keys, as the list changes }
  for I := 0 to High(K) do
    Discard(K[I]);
end;

procedure TIntKeyMailbox.Update(const Pairs: TIntKeyPairArray);
var
  I: Integer;
  Bad: Boolean;
begin
  Bad := False;
  for I := 0 to High(Pairs) do
    { the others are still done, the error comes at the end }
    try
      SetItemSrc(Pairs[I].Key, Pairs[I].Src);
    except
      on EMailboxKeyError do
        Bad := True;
    end;
  if Bad then
    raise KeyErr('No message with key(s)');
end;

{ for backward compatibility only }
function TIntKeyMailbox.Next: TMailboxMessage;
var
  Key: Int64;
begin
  { the keys are those of the first call }
  if not FOneTimeStarted then
    FOneTimeKeys := Keys;
  FOneTimeStarted := True;
  while Length(FOneTimeKeys) > 0 do
  begin
    Key := FOneTimeKeys[0];
    System.Delete(FOneTimeKeys, 0, 1);
    try
      Exit(Item(Key));
    except
      { removed in the meantime }
      on EMailboxKeyError do
        Continue;
    end;
  end;
  Result := nil;
end;

function TIntKeyMailbox.Values: TMailboxMessageArray;
var
  K: TInt64Array;
  I: Integer;
  M: TMailboxMessage;
begin
  Result := nil;
  K := Keys;
  for I := 0 to High(K) do
  begin
    try
      M := Item(K[I]);
    except
      on EMailboxKeyError do
        { it went away in the meantime }
        Continue;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := M;
  end;
end;

{ ------------------------------------------------------------------ }
{ _singlefileMailbox                                                  }
{ ------------------------------------------------------------------ }

constructor TSingleFileMailbox.Create(const APath: string;
  Factory: TMailboxFactory; CreateIfMissing: Boolean);
var
  Err: Integer;
  H: THandle;
begin
  inherited Create(APath, Factory, CreateIfMissing);
  { try to open it for reading and writing }
  H := OsOpenRaw(FPath, O_RDWR, $1B6, Err);
  if Err = 0 then
    FFile := TFdStream.CreateFd(H, FPath)
  else if Err = 2 then
  begin
    if CreateIfMissing then
      FFile := OsOpen(FPath, O_RDWR or O_CREAT or O_TRUNC, $1B6)
    else
      raise ENoSuchMailboxError.CreatePy('NoSuchMailboxError', FPath);
  end
  { no right to write, so only read it }
  else if (Err = 13) or (Err = 30) then
    FFile := OsOpen(FPath, O_RDONLY, $1B6)
  else
    raise OsErr(Err, FPath);
  FHasToc := False;
  FToc := nil;
  FNextKey := 0;
  FPending := False;
  FPendingSync := False;
  FLocked := False;
  FFileLength := -1;
end;

destructor TSingleFileMailbox.Destroy;
begin
  FFile.Free;
  inherited Destroy;
end;

function TSingleFileMailbox.TocIndex(Key: Int64): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FToc) do
    if FToc[I].Key = Key then
      Exit(I);
  Result := -1;
end;

procedure TSingleFileMailbox.LookupAll;
begin
  { the table is made at the first use }
  if not FHasToc then
  begin
    GenerateToc;
    FHasToc := True;
  end;
end;

procedure TSingleFileMailbox.Lookup(Key: Int64; out Start, Stop: Int64);
var
  I: Integer;
begin
  LookupAll;
  I := TocIndex(Key);
  if I < 0 then
    raise NoKeyErr(Key);
  Start := FToc[I].Start;
  Stop := FToc[I].Stop;
end;

procedure TSingleFileMailbox.PreMailboxHook(F: TStream);
begin
  { the classes below write something here }
  if F = nil then;
end;

procedure TSingleFileMailbox.PreMessageHook(F: TStream);
begin
  if F = nil then;
end;

procedure TSingleFileMailbox.PostMessageHook(F: TStream);
begin
  if F = nil then;
end;

procedure TSingleFileMailbox.AppendMessage(const Src: TMbSource;
  out Start, Stop: Int64);
var
  Before: Int64;
begin
  { to cut the file back after an error }
  Before := FFile.Seek(0, soEnd);
  { the very first message needs the head of the file }
  if (Length(FToc) = 0) and not FPending then
    PreMailboxHook(FFile);
  try
    PreMessageHook(FFile);
    InstallMessage(Src, Start, Stop);
    PostMessageHook(FFile);
  except
    TFdStream(FFile).Truncate(Before);
    raise;
  end;
  { to find out later if someone else has changed the file }
  FFileLength := FFile.Seek(0, soCurrent);
end;

function TSingleFileMailbox.Add(const Src: TMbSource): Int64;
var
  S, E: Int64;
begin
  LookupAll;
  AppendMessage(Src, S, E);
  SetLength(FToc, Length(FToc) + 1);
  FToc[High(FToc)].Key := FNextKey;
  FToc[High(FToc)].Start := S;
  FToc[High(FToc)].Stop := E;
  Inc(FNextKey);
  FPendingSync := True;
  Result := FNextKey - 1;
{ the key that was used, not the next one }
end;

procedure TSingleFileMailbox.Remove(Key: Int64);
var
  S, E: Int64;
begin
  Lookup(Key, S, E);
  { only the table changes; Flush writes the file anew }
  Delete(FToc, TocIndex(Key), 1);
  FPending := True;
end;

procedure TSingleFileMailbox.SetItemSrc(Key: Int64; const Src: TMbSource);
var
  S, E: Int64;
  I: Integer;
begin
  { fails when there is no such message }
  Lookup(Key, S, E);
  { the new text goes to the end of the file }
  AppendMessage(Src, S, E);
  I := TocIndex(Key);
  FToc[I].Start := S;
  FToc[I].Stop := E;
  FPending := True;
end;

function TSingleFileMailbox.Keys: TInt64Array;
var
  I: Integer;
begin
  LookupAll;
  Result := nil;
  SetLength(Result, Length(FToc));
  for I := 0 to High(FToc) do
    Result[I] := FToc[I].Key;
end;

function TSingleFileMailbox.Contains(Key: Int64): Boolean;
begin
  LookupAll;
  Result := TocIndex(Key) >= 0;
end;

function TSingleFileMailbox.Count: Integer;
begin
  LookupAll;
  Result := Length(FToc);
end;

procedure TSingleFileMailbox.Lock;
begin
  if not FLocked then
  begin
    LockFile(TFdStream(FFile));
    FLocked := True;
  end;
end;

procedure TSingleFileMailbox.Unlock;
begin
  if FLocked then
  begin
    UnlockFile(TFdStream(FFile));
    FLocked := False;
  end;
end;

procedure TSingleFileMailbox.Flush;
var
  CurLen, NewStart, Remaining: Int64;
  NewFile: TFdStream;
  NewToc: TTocArray;
  Sorted: TTocArray;
  I, J: Integer;
  T: TTocEntry;
  Chunk, NewName: string;
begin
  if not FPending then
  begin
    { only messages were added, so they are in the file already }
    if FPendingSync then
    begin
      TFdStream(FFile).SyncFlush;
      FPendingSync := False;
    end;
    Exit;
  end;
  CurLen := FFile.Seek(0, soEnd);
  { someone else has written to it, so nothing can be trusted }
  if CurLen <> FFileLength then
    raise EExternalClashError.CreatePy('ExternalClashError',
      Format('Size of mailbox file changed (expected %d, found %d)',
      [FFileLength, CurLen]));
  { write a new file next to the old one }
  NewFile := CreateTemporary(FPath);
  NewName := NewFile.FileName;
  NewToc := nil;
  try
    Sorted := Copy(FToc);
    { in the order of the keys }
    for I := 1 to High(Sorted) do
    begin
      T := Sorted[I];
      J := I - 1;
      while (J >= 0) and (Sorted[J].Key > T.Key) do
      begin
        Sorted[J + 1] := Sorted[J];
        Dec(J);
      end;
      Sorted[J + 1] := T;
    end;
    PreMailboxHook(NewFile);
    for I := 0 to High(Sorted) do
    begin
      FFile.Seek(Sorted[I].Start, soBeginning);
      PreMessageHook(NewFile);
      NewStart := NewFile.Seek(0, soCurrent);
      { copy the message in blocks }
      while True do
      begin
        { how much of it is left }
        Remaining := Sorted[I].Stop - FFile.Seek(0, soCurrent);
        if Remaining > 4096 then
          Remaining := 4096;
        Chunk := TFdStream(FFile).ReadCount(Remaining);
        if Chunk = '' then
          Break;
        NewFile.WriteStr(Chunk);
      end;
      SetLength(NewToc, Length(NewToc) + 1);
      { where it stands now }
      NewToc[High(NewToc)].Key := Sorted[I].Key;
      NewToc[High(NewToc)].Start := NewStart;
      NewToc[High(NewToc)].Stop := NewFile.Seek(0, soCurrent);
      PostMessageHook(NewFile);
    end;
    FFileLength := NewFile.Seek(0, soCurrent);
  except
    NewFile.Free;
    { the old file is still whole }
    OsRemove(NewName);
    raise;
  end;
  { all must be on the disk before the old one goes away }
  NewFile.SyncClose;
  NewFile.Free;
  TFdStream(FFile).CloseFile;
  { the same rights as before }
  OsCopyMode(FPath, NewName);
  try
    OsRename(NewName, FPath);
  except
    on E: EMailboxOSError do
      { the name exists, which some systems do not allow }
      if E.Errno = 17 then
      begin
        OsRemove(FPath);
        OsRename(NewName, FPath);
      end
      else
        raise;
  end;
  FFile.Free;
  { go on with the new file }
  FFile := OsOpen(FPath, O_RDWR, $1B6);
  FToc := NewToc;
  FPending := False;
  FPendingSync := False;
  { the lock was on the old file, so lock the new one too }
  if FLocked then
    LockFile(TFdStream(FFile), False);
end;

procedure TSingleFileMailbox.Close;
begin
  { close it in any case }
  try
    Flush;
  finally
    try
      if FLocked then
        Unlock;
    finally
      TFdStream(FFile).CloseFile;
    end;
  end;
end;

{ ------------------------------------------------------------------ }
{ _mboxMMDF                                                           }
{ ------------------------------------------------------------------ }

function TMboxMMDFMailbox.GetMessage(Key: Int64): TMailboxMessage;
var
  Start, Stop: Int64;
  FromLine, S: string;
  F: TFdStream;
begin
  Lookup(Key, Start, Stop);
  F := TFdStream(FFile);
  F.Seek(Start, soBeginning);
  { the first line is no part of the message }
  FromLine := ReplaceAll(F.ReadLine, LineSep, '');
  CheckAsciiDecode(FromLine);
  S := F.ReadCount(Stop - F.Seek(0, soCurrent));
  Result := MessageClass.CreateFromString(ReplaceAll(S, LineSep, #10));
  Result.SetUnixFrom(FromLine);
  { without the word From in front }
  TMboxMMDFMessage(Result).SetFrom(Copy(FromLine, 6, MaxInt));
end;

function TMboxMMDFMailbox.GetBytesFrom(Key: Int64;
  FromLine: Boolean): string;
var
  Start, Stop: Int64;
  F: TFdStream;
begin
  Lookup(Key, Start, Stop);
  F := TFdStream(FFile);
  F.Seek(Start, soBeginning);
  { read over the first line }
  if not FromLine then
    F.ReadLine;
  Result := ReplaceAll(F.ReadCount(Stop - F.Seek(0, soCurrent)),
    LineSep, #10);
end;

function TMboxMMDFMailbox.GetBytesStr(Key: Int64): string;
begin
  Result := GetBytesFrom(Key, False);
end;

function TMboxMMDFMailbox.GetBytes(Key: Int64;
  FromLine: Boolean): TByteArray;
begin
  Result := StrToBytes(GetBytesFrom(Key, FromLine));
end;

function TMboxMMDFMailbox.GetString(Key: Int64; FromLine: Boolean): string;
var
  M: TMailboxMessage;
begin
  M := TMailboxMessage.CreateFromString(GetBytesFrom(Key, FromLine));
  try
    Result := M.AsString(FromLine);
  finally
    M.Free;
  end;
end;

function TMboxMMDFMailbox.GetFile(Key: Int64;
  FromLine: Boolean): TMemoryStream;
var
  Start, Stop, P: Int64;
  F: TFdStream;
  S: string;
begin
  Lookup(Key, Start, Stop);
  F := TFdStream(FFile);
  F.Seek(Start, soBeginning);
  if not FromLine then
    F.ReadLine;
  P := F.Seek(0, soCurrent);
  { nothing is left when the message is empty }
  if Stop - P > 0 then
    S := F.ReadCount(Stop - P)
  else
    S := '';
  Result := TMemoryStream.Create;
  StreamWrite(Result, S);
  { so that the caller can read from the start }
  Result.Position := 0;
end;

function TMboxMMDFMailbox.GetFileStream(Key: Int64): TMemoryStream;
begin
  Result := GetFile(Key, False);
end;

procedure TMboxMMDFMailbox.InstallMessage(const Src: TMbSource;
  out Start, Stop: Int64);
var
  FromLine: string;
  HasFrom: Boolean;
  Data: string;
  NL: Integer;
  S: TMbSource;
begin
  HasFrom := False;
  FromLine := '';
  { a copy, as it can be changed here }
  S := Src;
  if S.Kind = mskText then
  begin
    S.Kind := mskBytes;
    S.Data := StringToBytes(S.Data);
  end;
  { the text brings its own first line }
  if (S.Kind = mskBytes) and StartsWithStr(S.Data, 'From ') then
  begin
    Data := S.Data;
    NL := Pos(#10, Data);
    if NL > 0 then
    begin
      { cut it off, as it is written on its own }
      FromLine := Copy(Data, 1, NL - 1);
      S.Data := Copy(Data, NL + 1, MaxInt);
    end
    else
    begin
      FromLine := Data;
      S.Data := '';
    end;
    HasFrom := True;
  end
  else if (S.Kind = mskMessage) and (S.Msg is TMboxMMDFMessage) then
  begin
    CheckAsciiEncode(TMboxMMDFMessage(S.Msg).GetFrom);
    FromLine := 'From ' + TMboxMMDFMessage(S.Msg).GetFrom;
    HasFrom := True;
  end
  else if S.Kind = mskMessage then
  begin
    if S.Msg.HasUnixFrom then
    begin
      CheckAsciiEncode(S.Msg.GetUnixFrom);
      FromLine := S.Msg.GetUnixFrom;
      HasFrom := True;
    end;
  end;
  { there must be one, so make it up }
  if not HasFrom then
    FromLine := 'From MAILER-DAEMON ' + MailboxAsctime(TimeNowSecs);
  Start := FFile.Seek(0, soCurrent);
  StreamWrite(FFile, FromLine + LineSep);
  { lines in the text that look like it get a sign in front }
  DumpMessage(S, FFile, True);
  Stop := FFile.Seek(0, soCurrent);
end;

{ ------------------------------------------------------------------ }
{ mbox, MMDF                                                          }
{ ------------------------------------------------------------------ }

function TMboxMailbox.MessageClass: TMailboxMessageClass;
begin
  Result := TMboxMessage;
end;

function TMboxMailbox.AppendNewline: Boolean;
begin
  Result := True;
end;

procedure TMboxMailbox.PostMessageHook(F: TStream);
begin
  { an empty line parts the messages }
  StreamWrite(F, LineSep);
end;

procedure TMboxMailbox.GenerateToc;
var
  Data, Line: string;
  Starts, Stops: array of Int64;
  LastWasEmpty: Boolean;
  P, LinePos: Int64;
  NL, I: Integer;
begin
  Starts := nil;
  Stops := nil;
  LastWasEmpty := False;
  { the whole file at once }
  Data := TFdStream(FFile).ReadAllFrom(0);
  P := 0;
  while True do
  begin
    { where this line begins }
    LinePos := P;
    if P >= Length(Data) then
      Line := ''
    else
    begin
      NL := Pos(#10, Copy(Data, P + 1, MaxInt));
      if NL = 0 then
        Line := Copy(Data, P + 1, MaxInt)
      else
        Line := Copy(Data, P + 1, NL);
    end;
    P := P + Length(Line);
    { a new message begins }
    if StartsWithStr(Line, 'From ') then
    begin
      { the one before ends here }
      if Length(Stops) < Length(Starts) then
      begin
        SetLength(Stops, Length(Stops) + 1);
        { the empty line in between belongs to no message }
        if LastWasEmpty then
          Stops[High(Stops)] := LinePos - Length(LineSep)
        else
          Stops[High(Stops)] := LinePos;
      end;
      SetLength(Starts, Length(Starts) + 1);
      Starts[High(Starts)] := LinePos;
      LastWasEmpty := False;
    end
    { the end of the file ends the last message }
    else if Line = '' then
    begin
      SetLength(Stops, Length(Stops) + 1);
      if LastWasEmpty then
        Stops[High(Stops)] := LinePos - Length(LineSep)
      else
        Stops[High(Stops)] := LinePos;
      Break;
    end
    else if Line = LineSep then
      LastWasEmpty := True
    else
      LastWasEmpty := False;
  end;
  FToc := nil;
  { make the table from both lists }
  for I := 0 to High(Starts) do
    if I <= High(Stops) then
    begin
      SetLength(FToc, Length(FToc) + 1);
      FToc[High(FToc)].Key := I;
      FToc[High(FToc)].Start := Starts[I];
      FToc[High(FToc)].Stop := Stops[I];
    end;
  FNextKey := Length(FToc);
  { to find out later if someone else has changed the file }
  FFileLength := P;
end;

function TMMDFMailbox.MessageClass: TMailboxMessageClass;
begin
  Result := TMMDFMessage;
end;

procedure TMMDFMailbox.PreMessageHook(F: TStream);
begin
  { a line with four signs of code 1 stands before each message }
  StreamWrite(F, #1#1#1#1 + LineSep);
end;

procedure TMMDFMailbox.PostMessageHook(F: TStream);
begin
  { and one more after it }
  StreamWrite(F, LineSep + #1#1#1#1 + LineSep);
end;

{ a readline() cursor over an in-memory copy of the file }
type
  TLineCursor = record
    Data: string;
    Pos: Int64;
  end;

function CursorReadLine(var C: TLineCursor): string;
var
  NL: Integer;
begin
  { an empty line is the answer at the end }
  if C.Pos >= Length(C.Data) then
    Exit('');
  NL := Pos(#10, Copy(C.Data, C.Pos + 1, MaxInt));
  if NL = 0 then
    Result := Copy(C.Data, C.Pos + 1, MaxInt)
  else
    Result := Copy(C.Data, C.Pos + 1, NL);
  C.Pos := C.Pos + Length(Result);
end;

procedure TMMDFMailbox.GenerateToc;
var
  C: TLineCursor;
  Line: string;
  Starts, Stops: array of Int64;
  NextPos, LinePos: Int64;
  I: Integer;
begin
  Starts := nil;
  Stops := nil;
  C.Data := TFdStream(FFile).ReadAllFrom(0);
  C.Pos := 0;
  NextPos := 0;
  while True do
  begin
    Line := CursorReadLine(C);
    NextPos := C.Pos;
    if StartsWithStr(Line, #1#1#1#1 + LineSep) then
    begin
      SetLength(Starts, Length(Starts) + 1);
      { the message begins after this line }
      Starts[High(Starts)] := NextPos;
      while True do
      begin
        LinePos := NextPos;
        Line := CursorReadLine(C);
        NextPos := C.Pos;
        { the end of the message }
        if Line = #1#1#1#1 + LineSep then
        begin
          SetLength(Stops, Length(Stops) + 1);
          { without the line end in front of the mark }
          Stops[High(Stops)] := LinePos - Length(LineSep);
          Break;
        end
        { the file ends too early }
        else if Line = '' then
        begin
          SetLength(Stops, Length(Stops) + 1);
          Stops[High(Stops)] := LinePos;
          Break;
        end;
      end;
    end
    { text outside of the marks is of no interest }
    else if Line = '' then
      Break;
  end;
  FToc := nil;
  for I := 0 to High(Starts) do
    if I <= High(Stops) then
    begin
      SetLength(FToc, Length(FToc) + 1);
      FToc[High(FToc)].Key := I;
      FToc[High(FToc)].Start := Starts[I];
      FToc[High(FToc)].Stop := Stops[I];
    end;
  FNextKey := Length(FToc);
  FFileLength := Length(C.Data);
end;

{ ------------------------------------------------------------------ }
{ Babyl                                                               }
{ ------------------------------------------------------------------ }

const
  { the labels that have a meaning for the program }
  BabylSpecial: array[0..6] of string = ('unseen', 'deleted', 'filed',
    'answered', 'forwarded', 'edited', 'resent');

function IsBabylSpecial(const L: TMbLabel): Boolean;
var
  I: Integer;
begin
  { bytes never equal a text, as in Python }
  if L.IsBytes then
    Exit(False);
  for I := 0 to High(BabylSpecial) do
    if BabylSpecial[I] = L.Text then
      Exit(True);
  Result := False;
end;

function BytesLabelEncodeErr: EMailboxAttributeError;
begin
  Result := EMailboxAttributeError.CreatePy('AttributeError',
    '''bytes'' object has no attribute ''encode''');
end;

function TBabylMailbox.LabelsIndex(Key: Int64): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FLabels) do
    if FLabels[I].Key = Key then
      Exit(I);
  Result := -1;
end;

procedure TBabylMailbox.SetKeyLabels(Key: Int64; const L: TMbLabelArray);
var
  I: Integer;
begin
  I := LabelsIndex(Key);
  { a new key goes to the end }
  if I < 0 then
  begin
    SetLength(FLabels, Length(FLabels) + 1);
    I := High(FLabels);
    FLabels[I].Key := Key;
  end;
  FLabels[I].Labels := Copy(L);
end;

function TBabylMailbox.Add(const Src: TMbSource): Int64;
begin
  { the base class writes the text, and the labels are kept here }
  Result := inherited Add(Src);
  if (Src.Kind = mskMessage) and (Src.Msg is TBabylMessage) then
    SetKeyLabels(Result, TBabylMessage(Src.Msg).GetLabels);
end;

procedure TBabylMailbox.Remove(Key: Int64);
var
  I: Integer;
begin
  inherited Remove(Key);
  I := LabelsIndex(Key);
  { its labels are of no use now }
  if I >= 0 then
    Delete(FLabels, I, 1);
end;

procedure TBabylMailbox.SetItemSrc(Key: Int64; const Src: TMbSource);
begin
  inherited SetItemSrc(Key, Src);
  if (Src.Kind = mskMessage) and (Src.Msg is TBabylMessage) then
    SetKeyLabels(Key, TBabylMessage(Src.Msg).GetLabels);
end;

function TBabylMailbox.GetMessage(Key: Int64): TMailboxMessage;
var
  Start, Stop, N: Int64;
  F: TFdStream;
  Orig, Vis, Line, Body: string;
  I: Integer;
begin
  Lookup(Key, Start, Stop);
  F := TFdStream(FFile);
  F.Seek(Start, soBeginning);
  { read over the line with the labels }
  F.ReadLine;
  Orig := '';
  while True do
  begin
    Line := F.ReadLine;
    { the full headers end here }
    if (Line = MbEOOH + LineSep) or (Line = '') then
      Break;
    Orig := Orig + ReplaceAll(Line, LineSep, #10);
  end;
  Vis := '';
  while True do
  begin
    Line := F.ReadLine;
    { an empty line ends the short headers }
    if (Line = LineSep) or (Line = '') then
      Break;
    Vis := Vis + ReplaceAll(Line, LineSep, #10);
  end;
  { the rest is the text }
  N := Stop - F.Seek(0, soCurrent);
  if N < 0 then
    raise EMailboxAssertionError.CreatePy('AssertionError', '');
  Body := ReplaceAll(F.ReadCount(N), LineSep, #10);
  { the full headers and the text make the message }
  Result := TBabylMessage.CreateFromString(Orig + Body);
  TBabylMessage(Result).SetVisibleBytes(Vis);
  I := LabelsIndex(Key);
  { the labels are not read again }
  if I >= 0 then
    TBabylMessage(Result).SetLabelList(FLabels[I].Labels);
end;

function TBabylMailbox.GetBytesStr(Key: Int64): string;
var
  Start, Stop, N: Int64;
  F: TFdStream;
  Orig, Line: string;
begin
  Lookup(Key, Start, Stop);
  F := TFdStream(FFile);
  F.Seek(Start, soBeginning);
  F.ReadLine;
  Orig := '';
  while True do
  begin
    Line := F.ReadLine;
    if (Line = MbEOOH + LineSep) or (Line = '') then
      Break;
    Orig := Orig + ReplaceAll(Line, LineSep, #10);
  end;
  { read over the short headers }
  while True do
  begin
    Line := F.ReadLine;
    if (Line = LineSep) or (Line = '') then
      Break;
  end;
  N := Stop - F.Seek(0, soCurrent);
  if N < 0 then
    raise EMailboxAssertionError.CreatePy('AssertionError', '');
  Result := Orig + ReplaceAll(F.ReadCount(N), LineSep, #10);
end;

function TBabylMailbox.GetBytes(Key: Int64): TByteArray;
begin
  Result := StrToBytes(GetBytesStr(Key));
end;

function TBabylMailbox.GetString(Key: Int64): string;
begin
  Result := GetStringKey(Key);
end;

function TBabylMailbox.GetFile(Key: Int64): TMemoryStream;
begin
  Result := TMemoryStream.Create;
  try
    StreamWrite(Result, ReplaceAll(GetBytesStr(Key), #10, LineSep));
  except
    Result.Free;
    raise;
  end;
  Result.Position := 0;
end;

function TBabylMailbox.GetFileStream(Key: Int64): TMemoryStream;
begin
  Result := GetFile(Key);
end;

function TBabylMailbox.GetLabels: TMbLabelArray;
var
  I, J: Integer;
  L: TMbLabel;
begin
  LookupAll;
  Result := nil;
  for I := 0 to High(FLabels) do
    for J := 0 to High(FLabels[I].Labels) do
    begin
      L := FLabels[I].Labels[J];
      { the ones with a meaning are not listed }
      if IsBabylSpecial(L) then
        Continue;
      { each only once }
      if LabelIndex(Result, L.Text, L.IsBytes) < 0 then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := L;
      end;
    end;
end;

procedure TBabylMailbox.GenerateToc;
var
  C: TLineCursor;
  Line, LabelLine, Part: string;
  Starts, Stops: array of Int64;
  LabelLists: array of TMbLabelArray;
  Labels: TMbLabelArray;
  Parts: TStringArray;
  NextPos, LinePos: Int64;
  I: Integer;
begin
  Starts := nil;
  Stops := nil;
  LabelLists := nil;
  C.Data := TFdStream(FFile).ReadAllFrom(0);
  C.Pos := 0;
  NextPos := 0;
  while True do
  begin
    LinePos := NextPos;
    Line := CursorReadLine(C);
    NextPos := C.Pos;
    { a new message begins }
    if Line = #31#12 + LineSep then
    begin
      if Length(Stops) < Length(Starts) then
      { the one before had no end mark }
      begin
        SetLength(Stops, Length(Stops) + 1);
        Stops[High(Stops)] := LinePos - Length(LineSep);
      end;
      SetLength(Starts, Length(Starts) + 1);
      Starts[High(Starts)] := NextPos;
      { the line with the labels, without the first sign }
      LabelLine := Copy(CursorReadLine(C), 2, MaxInt);
      { the labels have commas between them }
      Parts := LabelLine.Split([',']);
      if LabelLine = '' then
      begin
        Parts := nil;
        AppendStr(Parts, '');
      end;
      Labels := nil;
      for I := 0 to High(Parts) do
      begin
        Part := BytesStrip(Parts[I]);
        if Part <> '' then
        begin
          SetLength(Labels, Length(Labels) + 1);
          Labels[High(Labels)].Text := Part;
          Labels[High(Labels)].IsBytes := True;
        end;
      end;
      SetLength(LabelLists, Length(LabelLists) + 1);
      LabelLists[High(LabelLists)] := Labels;
    end
    { the end mark of a message }
    else if (Line = #31) or (Line = #31 + LineSep) then
    begin
      if Length(Stops) < Length(Starts) then
      begin
        SetLength(Stops, Length(Stops) + 1);
        Stops[High(Stops)] := LinePos - Length(LineSep);
      end;
    end
    else if Line = '' then
    begin
      { there can be one more end than starts }
      SetLength(Stops, Length(Stops) + 1);
      Stops[High(Stops)] := LinePos - Length(LineSep);
      Break;
    end;
  end;
  FToc := nil;
  for I := 0 to High(Starts) do
    if I <= High(Stops) then
    begin
      SetLength(FToc, Length(FToc) + 1);
      FToc[High(FToc)].Key := I;
      FToc[High(FToc)].Start := Starts[I];
      FToc[High(FToc)].Stop := Stops[I];
    end;
  FLabels := nil;
  { each message has its labels, maybe none }
  for I := 0 to High(LabelLists) do
    SetKeyLabels(I, LabelLists[I]);
  FNextKey := Length(FToc);
  FFileLength := Length(C.Data);
end;

procedure TBabylMailbox.PreMailboxHook(F: TStream);
var
  S: string;
  L: TMbLabelArray;
  I: Integer;
begin
  { the head of the file }
  S := 'BABYL OPTIONS:' + LineSep + 'Version: 5' + LineSep;
  L := GetLabels;
  for I := 0 to High(L) do
    { labels that were read from a file cannot be written, as in Python }
    if L[I].IsBytes then
      raise BytesLabelEncodeErr;
  S := S + 'Labels:';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      S := S + ',';
    S := S + L[I].Text;
  end;
  { the first message follows after this sign }
  S := S + LineSep + #31;
  StreamWrite(F, S);
end;

procedure TBabylMailbox.PreMessageHook(F: TStream);
begin
  { this sign begins a message }
  StreamWrite(F, #12 + LineSep);
end;

procedure TBabylMailbox.PostMessageHook(F: TStream);
begin
  { this sign ends it }
  StreamWrite(F, LineSep + #31);
end;

procedure TBabylMailbox.InstallMessage(const Src: TMbSource;
  out Start, Stop: Int64);
var
  L: TMbLabelArray;
  I, BodyStart: Integer;
  Orig, Line, Msg, HeadPart: string;
  Lines: TStringArray;
  K: Integer;
  V: TMailboxMessage;
  OrigPos: Int64;
  FirstPass: Boolean;
begin
  Start := FFile.Seek(0, soCurrent);
  if (Src.Kind = mskMessage) and (Src.Msg is TBabylMessage) then
  begin
    L := TBabylMessage(Src.Msg).GetLabels;
    { 1 means that the short headers were made }
    StreamWrite(FFile, '1');
    for I := 0 to High(L) do
      { first the labels with a meaning, then the others }
      if IsBabylSpecial(L[I]) then
        StreamWrite(FFile, ', ' + L[I].Text);
    StreamWrite(FFile, ',,');
    for I := 0 to High(L) do
      if not IsBabylSpecial(L[I]) then
      begin
        if L[I].IsBytes then
          raise BytesLabelEncodeErr;
        StreamWrite(FFile, ' ' + L[I].Text + ',');
      end;
    StreamWrite(FFile, LineSep);
  end
  else
    StreamWrite(FFile, '1,,' + LineSep);
  case Src.Kind of
    mskMessage:
      begin
        { in one piece, then line by line }
        Orig := Src.Msg.Flatten(False, False);
        Lines := SplitKeepNL(Orig);
        K := 0;
        while True do
        begin
          if K <= High(Lines) then
            Line := Lines[K]
          { an empty line stands for the end }
          else
            Line := '';
          Inc(K);
          StreamWrite(FFile, ReplaceAll(Line, #10, LineSep));
          { the headers end with the empty line }
          if (Line = #10) or (Line = '') then
            Break;
        end;
        StreamWrite(FFile, MbEOOH + LineSep);
        if Src.Msg is TBabylMessage then
        begin
          { vis_buffer is flattened but read from its end: nothing is
            written (CPython 3.12) }
          V := TBabylMessage(Src.Msg).GetVisible;
          try
            V.Flatten(False, False);
          finally
            V.Free;
          end;
        end
        else
        begin
          { here the short headers are the same as the full ones }
          I := 0;
          while True do
          begin
            if I <= High(Lines) then
              Line := Lines[I]
            else
              Line := '';
            Inc(I);
            StreamWrite(FFile, ReplaceAll(Line, #10, LineSep));
            if (Line = #10) or (Line = '') then
              Break;
          end;
        end;
        { the rest is the text }
        while K <= High(Lines) do
        begin
          StreamWrite(FFile, ReplaceAll(Lines[K], #10, LineSep));
          Inc(K);
        end;
      end;
    mskBytes, mskText:
      begin
        if Src.Kind = mskText then
          Msg := StringToBytes(Src.Data)
        else
          Msg := Src.Data;
        { the empty line after the headers }
        BodyStart := Pos(#10#10, Msg);
        if BodyStart > 0 then
        begin
          { the headers with the empty line }
          HeadPart := Copy(Msg, 1, BodyStart + 1);
          StreamWrite(FFile, ReplaceAll(HeadPart, #10, LineSep));
          StreamWrite(FFile, MbEOOH + LineSep);
          StreamWrite(FFile, ReplaceAll(HeadPart, #10, LineSep));
          StreamWrite(FFile, ReplaceAll(Copy(Msg, BodyStart + 2, MaxInt),
            #10, LineSep));
        end
        else
        { no headers at all }
        begin
          StreamWrite(FFile, MbEOOH + LineSep + LineSep);
          StreamWrite(FFile, ReplaceAll(Msg, #10, LineSep));
        end;
      end;
    mskStream:
      begin
        { the headers are read twice }
        OrigPos := Src.Stream.Position;
        FirstPass := True;
        while True do
        begin
          Line := StreamReadLine(Src.Stream);
          if EndsWithStr(Line, #13#10) then
            Line := Copy(Line, 1, Length(Line) - 2) + #10
          else if EndsWithStr(Line, #13) then
            Line := Copy(Line, 1, Length(Line) - 1) + #10;
          StreamWrite(FFile, ReplaceAll(Line, #10, LineSep));
          { the end of the headers }
          if (Line = #10) or (Line = '') then
          begin
            if FirstPass then
            begin
              FirstPass := False;
              { now once more, as the short headers }
              StreamWrite(FFile, MbEOOH + LineSep);
              Src.Stream.Position := OrigPos;
            end
            else
              Break;
          end;
        end;
        while True do
        begin
          Line := StreamReadLine(Src.Stream);
          if Line = '' then
            Break;
          { all kinds of line ends become the one of the system }
          if EndsWithStr(Line, #13#10) then
            Line := Copy(Line, 1, Length(Line) - 2) + LineSep
          else if EndsWithStr(Line, #13) then
            Line := Copy(Line, 1, Length(Line) - 1) + LineSep
          else if EndsWithStr(Line, #10) then
            Line := Copy(Line, 1, Length(Line) - 1) + LineSep;
          StreamWrite(FFile, Line);
        end;
      end;
  end;
  Stop := FFile.Seek(0, soCurrent);
end;

{ ------------------------------------------------------------------ }
{ MH                                                                  }
{ ------------------------------------------------------------------ }

constructor TMHMailbox.Create(const APath: string; Factory: TMailboxFactory;
  CreateIfMissing: Boolean);
begin
  inherited Create(APath, Factory, CreateIfMissing);
  if not OsExists(FPath) then
  begin
    if CreateIfMissing then
    begin
      { only the owner may enter }
      OsMkdir(FPath, $1C0);
      { this file holds the names of the groups }
      OsCloseOpen(JoinPath(FPath, '.mh_sequences'),
        O_CREAT or O_EXCL or O_WRONLY, $180);
    end
    else
      raise ENoSuchMailboxError.CreatePy('NoSuchMailboxError', FPath);
  end;
  FLocked := False;
end;

destructor TMHMailbox.Destroy;
begin
  FSeqFile.Free;
  inherited Destroy;
end;

function TMHMailbox.Add(const Src: TMbSource): Int64;
var
  K: TInt64Array;
  NewKey: Int64;
  NewPath: string;
  F: TFdStream;
  Closed: Boolean;
  I: Integer;
begin
  K := Keys;
  { the file names are numbers, starting with 1 }
  if Length(K) = 0 then
    NewKey := 1
  else
  begin
    NewKey := K[0];
    { one more than the biggest }
    for I := 1 to High(K) do
      if K[I] > NewKey then
        NewKey := K[I];
    Inc(NewKey);
  end;
  NewPath := JoinPath(FPath, IntToPyStr(NewKey));
  F := CreateCarefully(NewPath);
  Closed := False;
  try
    if FLocked then
      LockFile(F);
    try
      try
        DumpMessage(Src, F);
      except
        if FLocked then
          UnlockFile(F);
        F.SyncClose;
        { so that it is not closed twice }
        Closed := True;
        OsRemove(NewPath);
        raise;
      end;
      { the message knows the groups it belongs to }
      if (Src.Kind = mskMessage) and (Src.Msg is TMHMessage) then
        DumpSequences(TMHMessage(Src.Msg), NewKey);
    finally
      if FLocked then
        UnlockFile(F);
    end;
  finally
    if not Closed then
      F.SyncClose;
    F.Free;
  end;
  Result := NewKey;
end;

procedure TMHMailbox.Remove(Key: Int64);
var
  P: string;
  F: TFdStream;
begin
  P := JoinPath(FPath, IntToPyStr(Key));
  try
    { opened first, as Python does, to find a missing one }
    F := OsOpen(P, O_RDWR, $1B6);
  except
    on E: EMailboxOSError do
      if E.Errno = 2 then
        raise NoKeyErr(Key)
      else
        raise;
  end;
  F.Free;
  OsRemove(P);
end;

procedure TMHMailbox.SetItemSrc(Key: Int64; const Src: TMbSource);
var
  P: string;
  F: TFdStream;
begin
  P := JoinPath(FPath, IntToPyStr(Key));
  try
    F := OsOpen(P, O_RDWR, $1B6);
  except
    on E: EMailboxOSError do
      if E.Errno = 2 then
        raise NoKeyErr(Key)
      else
        raise;
  end;
  try
    if FLocked then
      LockFile(F);
    try
      { empty it, as the new text can be shorter }
      OsCloseOpen(P, O_WRONLY or O_TRUNC, $1B6);
      DumpMessage(Src, F);
      if (Src.Kind = mskMessage) and (Src.Msg is TMHMessage) then
        DumpSequences(TMHMessage(Src.Msg), Key);
    finally
      if FLocked then
        UnlockFile(F);
    end;
  finally
    F.SyncClose;
    F.Free;
  end;
end;

function TMHMailbox.GetMessage(Key: Int64): TMailboxMessage;
var
  P: string;
  F: TFdStream;
  Seqs: TMHSequenceArray;
  I, J: Integer;
begin
  P := JoinPath(FPath, IntToPyStr(Key));
  try
    { to lock it, it must be open for writing }
    if FLocked then
      F := OsOpen(P, O_RDWR, $1B6)
    else
      F := OsOpen(P, O_RDONLY, $1B6);
  except
    { no such file means no such message }
    on E: EMailboxOSError do
      if E.Errno = 2 then
        raise NoKeyErr(Key)
      else
        raise;
  end;
  try
    if FLocked then
      LockFile(F);
    try
      Result := TMHMessage.CreateFromString(UniversalNewlines(F.ReadAllFrom(0)));
    finally
      if FLocked then
        UnlockFile(F);
    end;
  finally
    F.Free;
  end;
  try
    { the groups are kept in a file of their own }
    Seqs := GetSequences;
  except
    Result.Free;
    raise;
  end;
  for I := 0 to High(Seqs) do
    for J := 0 to High(Seqs[I].Keys) do
      if Seqs[I].Keys[J] = Key then
      begin
        TMHMessage(Result).AddSequence(Seqs[I].Name);
        Break;
      end;
end;

function TMHMailbox.GetBytesStr(Key: Int64): string;
var
  P: string;
  F: TFdStream;
begin
  P := JoinPath(FPath, IntToPyStr(Key));
  try
    if FLocked then
      F := OsOpen(P, O_RDWR, $1B6)
    else
      F := OsOpen(P, O_RDONLY, $1B6);
  except
    on E: EMailboxOSError do
      if E.Errno = 2 then
        raise NoKeyErr(Key)
      else
        raise;
  end;
  try
    if FLocked then
      LockFile(F);
    try
      Result := ReplaceAll(F.ReadAllFrom(0), LineSep, #10);
    finally
      if FLocked then
        UnlockFile(F);
    end;
  finally
    F.Free;
  end;
end;

function TMHMailbox.GetBytes(Key: Int64): TByteArray;
begin
  Result := StrToBytes(GetBytesStr(Key));
end;

function TMHMailbox.GetString(Key: Int64): string;
begin
  Result := GetStringKey(Key);
end;

function TMHMailbox.GetFile(Key: Int64): TMemoryStream;
var
  P: string;
  F: TFdStream;
begin
  P := JoinPath(FPath, IntToPyStr(Key));
  try
    F := OsOpen(P, O_RDONLY, $1B6);
  except
    on E: EMailboxOSError do
      if E.Errno = 2 then
        raise NoKeyErr(Key)
      else
        raise;
  end;
  try
    Result := TMemoryStream.Create;
    StreamWrite(Result, F.ReadAllFrom(0));
    Result.Position := 0;
  finally
    F.Free;
  end;
end;

function TMHMailbox.GetFileStream(Key: Int64): TMemoryStream;
begin
  Result := GetFile(Key);
end;

function TMHMailbox.Keys: TInt64Array;
var
  Names: TStringArray;
  I, J: Integer;
  V, T: Int64;
begin
  Result := nil;
  Names := OsListDir(FPath);
  for I := 0 to High(Names) do
    { other files are no messages }
    if IsAllDigits(Names[I]) and PyIntParse(Names[I], V) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := V;
    end;
  { sort by insertion }
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (Result[J] > T) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

function TMHMailbox.Contains(Key: Int64): Boolean;
begin
  Result := OsExists(JoinPath(FPath, IntToPyStr(Key)));
end;

function TMHMailbox.Count: Integer;
begin
  Result := Length(Keys);
end;

procedure TMHMailbox.Lock;
begin
  if not FLocked then
  begin
    { the lock is on the file with the groups }
    FSeqFile := OsOpen(JoinPath(FPath, '.mh_sequences'), O_RDWR, $1B6);
    LockFile(TFdStream(FSeqFile));
    FLocked := True;
  end;
end;

procedure TMHMailbox.Unlock;
begin
  if FLocked then
  begin
    UnlockFile(TFdStream(FSeqFile));
    TFdStream(FSeqFile).SyncClose;
    FreeAndNil(FSeqFile);
    FLocked := False;
  end;
end;

procedure TMHMailbox.Flush;
{ all is written at once, so there is nothing to do }
begin
end;

procedure TMHMailbox.Close;
begin
  if FLocked then
    Unlock;
end;

function TMHMailbox.ListFolders: TStringArray;
var
  Names: TStringArray;
  I: Integer;
begin
  Result := nil;
  Names := OsListDir(FPath);
  for I := 0 to High(Names) do
    if OsIsDir(JoinPath(FPath, Names[I])) then
      AppendStr(Result, Names[I]);
end;

function TMHMailbox.GetFolder(const Folder: string): TMHMailbox;
begin
  Result := TMHMailbox.Create(JoinPath(FPath, Folder), FFactory, False);
end;

function TMHMailbox.AddFolder(const Folder: string): TMHMailbox;
begin
  Result := TMHMailbox.Create(JoinPath(FPath, Folder), FFactory, True);
end;

procedure TMHMailbox.RemoveFolder(const Folder: string);
var
  P: string;
  Entries: TStringArray;
begin
  P := JoinPath(FPath, Folder);
  Entries := OsListDir(P);
  { the file with the groups does not count }
  if (Length(Entries) = 1) and (Entries[0] = '.mh_sequences') then
    OsRemove(JoinPath(P, '.mh_sequences'))
  else if Length(Entries) = 0 then
  else
    raise ENotEmptyError.CreatePy('NotEmptyError',
      'Folder not empty: ' + FPath);
  OsRmdir(P);
end;

{ the .mh_sequences text, read as CPython's text-mode file does }
function ReadTextFile(const P: string): string;
var
  F: TFdStream;
begin
  F := OsOpen(P, O_RDONLY, $1B6);
  try
    Result := F.ReadAllFrom(0);
  finally
    F.Free;
  end;
  { as in Python, only plain letters are allowed }
  CheckAsciiDecode(Result);
end;

function TMHMailbox.GetSequences: TMHSequenceArray;
var
  Text, Line, Name, Contents, Spec, A, B: string;
  Lines, Specs, Colon: TStringArray;
  AllKeys, KeySet: TInt64Array;
  I, J, Idx: Integer;
  V, StartV, StopV, X, T: Int64;
  Ok: Boolean;

  function SetHas(const Arr: TInt64Array; Val: Int64): Boolean;
  var
    Q: Integer;
  begin
    for Q := 0 to High(Arr) do
      if Arr[Q] = Val then
        Exit(True);
    Result := False;
  end;

  procedure SetAdd(var Arr: TInt64Array; Val: Int64);
  begin
    if not SetHas(Arr, Val) then
    begin
      SetLength(Arr, Length(Arr) + 1);
      Arr[High(Arr)] := Val;
    end;
  end;

  function FindName(const Arr: TMHSequenceArray; const N: string): Integer;
  var
    Q: Integer;
  begin
    for Q := 0 to High(Arr) do
      if Arr[Q].Name = N then
        Exit(Q);
    FindName := -1;
  end;

  procedure SplitWs(const S: string; var Outp: TStringArray);
  var
    P, St: Integer;
  begin
    Outp := nil;
    P := 1;
    while P <= Length(S) do
    begin
      while (P <= Length(S)) and IsPySpace(S[P]) do
        Inc(P);
      if P > Length(S) then
        Break;
      St := P;
      while (P <= Length(S)) and not IsPySpace(S[P]) do
        Inc(P);
      AppendStr(Outp, Copy(S, St, P - St));
    end;
  end;

begin
  Result := nil;
  Text := ReadTextFile(JoinPath(FPath, '.mh_sequences'));
  { universal newlines }
  Text := ReplaceAll(ReplaceAll(Text, #13#10, #10), #13, #10);
  AllKeys := Keys;
  { one group on each line }
  Lines := SplitKeepNL(Text);
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    Colon := Line.Split([':']);
    { a name, a colon and the numbers }
    Ok := Length(Colon) = 2;
    KeySet := nil;
    if Ok then
    begin
      Name := Colon[0];
      Contents := Colon[1];
      SplitWs(Contents, Specs);
      for J := 0 to High(Specs) do
      begin
        Spec := Specs[J];
        { a single number }
        if IsAllDigits(Spec) then
        begin
          if not PyIntParse(Spec, V) then
          begin
            Ok := False;
            Break;
          end;
          SetAdd(KeySet, V);
        end
        else
        begin
          { else two numbers with a dash, for all in between }
          Idx := Pos('-', Spec);
          A := Copy(Spec, 1, Idx - 1);
          B := Copy(Spec, Idx + 1, MaxInt);
          if (Idx = 0) or (Pos('-', B) > 0) or not PyIntParse(A, StartV) or
            not PyIntParse(B, StopV) then
          begin
            Ok := False;
            Break;
          end;
          X := StartV;
          while X <= StopV do
          begin
            SetAdd(KeySet, X);
            Inc(X);
          end;
        end;
      end;
    end;
    { one bad line makes the whole file bad }
    if not Ok then
      raise EFormatError.CreatePy('FormatError',
        'Invalid sequence specification: ' + PyRStrip(Line));
    { sorted, filtered by the existing keys }
    for J := 1 to High(KeySet) do
    begin
      T := KeySet[J];
      Idx := J - 1;
      while (Idx >= 0) and (KeySet[Idx] > T) do
      begin
        KeySet[Idx + 1] := KeySet[Idx];
        Dec(Idx);
      end;
      KeySet[Idx + 1] := T;
    end;
    Specs := nil;
    Idx := FindName(Result, Name);
    { a second line with this name replaces the first one }
    if Idx < 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Idx := High(Result);
      Result[Idx].Name := Name;
    end;
    Result[Idx].Keys := nil;
    { leave out the messages that are gone }
    for J := 0 to High(KeySet) do
      if SetHas(AllKeys, KeySet[J]) then
      begin
        SetLength(Result[Idx].Keys, Length(Result[Idx].Keys) + 1);
        Result[Idx].Keys[High(Result[Idx].Keys)] := KeySet[J];
      end;
    { an empty group is not shown }
    if Length(Result[Idx].Keys) = 0 then
      Delete(Result, Idx, 1);
  end;
end;

procedure TMHMailbox.SetSequences(const Sequences: TMHSequenceArray);
var
  F: TFdStream;
  P, S: string;
  I, J, Q: Integer;
  Keys2: TInt64Array;
  Prev, T: Int64;
  HavePrev, Completing, Dup: Boolean;
begin
  P := JoinPath(FPath, '.mh_sequences');
  F := OsOpen(P, O_RDWR, $1B6);
  try
    { empty it, as the new text can be shorter }
    OsCloseOpen(P, O_WRONLY or O_TRUNC, $1B6);
    S := '';
    for I := 0 to High(Sequences) do
    begin
      if Length(Sequences[I].Keys) = 0 then
        Continue;
      S := S + Sequences[I].Name + ':';
      { sorted(set(keys)) }
      Keys2 := nil;
      for J := 0 to High(Sequences[I].Keys) do
      begin
        Dup := False;
        for Q := 0 to High(Keys2) do
          if Keys2[Q] = Sequences[I].Keys[J] then
            Dup := True;
        if not Dup then
        begin
          SetLength(Keys2, Length(Keys2) + 1);
          Keys2[High(Keys2)] := Sequences[I].Keys[J];
        end;
      end;
      { sort by insertion }
      for J := 1 to High(Keys2) do
      begin
        T := Keys2[J];
        Q := J - 1;
        while (Q >= 0) and (Keys2[Q] > T) do
        begin
          Keys2[Q + 1] := Keys2[Q];
          Dec(Q);
        end;
        Keys2[Q + 1] := T;
      end;
      Prev := 0;
      HavePrev := False;
      Completing := False;
      for J := 0 to High(Keys2) do
      begin
        { follows directly, so it becomes part of a row }
        if HavePrev and (Keys2[J] - 1 = Prev) then
        begin
          if not Completing then
          begin
            Completing := True;
            { the end of the row is written when it is known }
            S := S + '-';
          end;
        end
        { the row ends with the number before }
        else if Completing then
        begin
          Completing := False;
          S := S + IntToPyStr(Prev) + ' ' + IntToPyStr(Keys2[J]);
        end
        else
          S := S + ' ' + IntToPyStr(Keys2[J]);
        Prev := Keys2[J];
        HavePrev := True;
      end;
      { a row was still open }
      if Completing then
        S := S + IntToPyStr(Prev) + LineSep
      else
        S := S + LineSep;
    end;
    F.WriteStr(S);
  finally
    F.SyncClose;
    F.Free;
  end;
end;

procedure TMHMailbox.Pack;
var
  Seqs: TMHSequenceArray;
  K: TInt64Array;
  Prev, Key: Int64;
  Changes: array of record Old, New: Int64; end;
  I, J, C: Integer;
  Src, Dst: string;
begin
  Seqs := GetSequences;
  Prev := 0;
  Changes := nil;
  K := Keys;
  for I := 0 to High(K) do
  begin
    Key := K[I];
    { there is a gap in front of this one }
    if Key - 1 <> Prev then
    begin
      SetLength(Changes, Length(Changes) + 1);
      Changes[High(Changes)].Old := Key;
      Changes[High(Changes)].New := Prev + 1;
      Src := JoinPath(FPath, IntToPyStr(Key));
      Dst := JoinPath(FPath, IntToPyStr(Prev + 1));
      try
        { a link fails when the name exists, so nothing is lost }
        OsLink(Src, Dst);
        OsRemove(Src);
      except
        on E: EMailboxOSError do
          { no links here, so rename instead }
          if (E.Errno = 1) or (E.Errno = 13) then
            OsRename(Src, Dst)
          else
            raise;
      end;
    end;
    Inc(Prev);
  end;
  { the groups are still right }
  if Length(Changes) = 0 then
    Exit;
  for I := 0 to High(Seqs) do
    for C := 0 to High(Changes) do
      for J := 0 to High(Seqs[I].Keys) do
        { the new number in all groups }
        if Seqs[I].Keys[J] = Changes[C].Old then
        begin
          Seqs[I].Keys[J] := Changes[C].New;
          Break;
        end;
  SetSequences(Seqs);
end;

procedure TMHMailbox.DumpSequences(Msg: TMHMessage; Key: Int64);
var
  Pending: TStringArray;
  All: TMHSequenceArray;
  I, J: Integer;
  Found: Boolean;
begin
  Pending := Msg.GetSequences;
  All := GetSequences;
  for I := 0 to High(All) do
  begin
    { the message belongs to this group }
    if StrArrayHas(Pending, All[I].Name) then
    begin
      SetLength(All[I].Keys, Length(All[I].Keys) + 1);
      All[I].Keys[High(All[I].Keys)] := Key;
    end
    else
      { it does not, so take it out }
      for J := 0 to High(All[I].Keys) do
        if All[I].Keys[J] = Key then
        begin
          Delete(All[I].Keys, J, 1);
          Break;
        end;
  end;
  for I := 0 to High(Pending) do
  begin
    Found := False;
    for J := 0 to High(All) do
      if All[J].Name = Pending[I] then
      begin
        Found := True;
        Break;
      end;
    { a group that is new }
    if not Found then
    begin
      SetLength(All, Length(All) + 1);
      All[High(All)].Name := Pending[I];
      SetLength(All[High(All)].Keys, 1);
      All[High(All)].Keys[0] := Key;
    end;
  end;
  SetSequences(All);
end;

{ ------------------------------------------------------------------ }
{ Maildir                                                             }
{ ------------------------------------------------------------------ }

var
  { makes the names different within one second }
  MaildirCount: Int64 = 1;

constructor TMaildir.Create(const APath: string; Factory: TMailboxFactory;
  CreateIfMissing: Boolean);
begin
  inherited Create(APath, Factory, CreateIfMissing);
  FPathTmp := JoinPath(FPath, 'tmp');
  FPathNew := JoinPath(FPath, 'new');
  FPathCur := JoinPath(FPath, 'cur');
  if not OsExists(FPath) then
  begin
    if CreateIfMissing then
    begin
      { only the owner may enter }
      OsMkdir(FPath, $1C0);
      OsMkdir(FPathTmp, $1C0);
      OsMkdir(FPathNew, $1C0);
      OsMkdir(FPathCur, $1C0);
    end
    else
      raise ENoSuchMailboxError.CreatePy('NoSuchMailboxError', FPath);
  end;
  FToc := nil;
  FTocMtimeCur := 0;
  FTocMtimeNew := 0;
  FLastRead := 0;
  { the clocks of two machines can differ a bit }
  FSkewFactor := 0.1;
end;

function TMaildir.TocFind(const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FToc) do
    if FToc[I].Key = Key then
      Exit(I);
  Result := -1;
end;

function SplitFirst(const S, Sep: string): string;
var
  P: Integer;
begin
  P := Pos(Sep, S);
  if (Sep = '') or (P = 0) then
    Result := S
  else
    Result := Copy(S, 1, P - 1);
end;

function SplitLast(const S, Sep: string): string;
var
  I: Integer;
begin
  Result := S;
  if Sep = '' then
    Exit;
  { from the end, to find the last one }
  for I := Length(S) - Length(Sep) + 1 downto 1 do
    if Copy(S, I, Length(Sep)) = Sep then
      Exit(Copy(S, I + Length(Sep), MaxInt));
end;

function TMaildir.CreateTmp(out TmpName: string): TStream;
var
  Now_: Double;
  Host, Uniq, P: string;
  M, A: Double;
  Mode: Cardinal;
  D: Boolean;
  Err: Integer;
begin
  Now_ := TimeNow;
  Host := HostName;
  { these two signs cannot be in the file name }
  Host := ReplaceAll(Host, '/', '\057');
  Host := ReplaceAll(Host, ':', '\072');
  { seconds, millionths, process, count and machine }
  Uniq := Format('%d.M%dP%dQ%d.%s', [Trunc(Now_),
    Trunc((Now_ - FloorF(Now_)) * 1e6), OsGetPid, MaildirCount, Host]);
  P := JoinPath(FPathTmp, Uniq);
  if not OsStat(P, M, A, Mode, D, Err) then
  begin
    { it should not exist, all other errors are real }
    if Err <> 2 then
      raise OsErr(Err, P);
    Inc(MaildirCount);
    try
      Result := CreateCarefully(P);
      TmpName := P;
      Exit;
    except
      on E: EMailboxOSError do
        { someone made it in this moment }
        if E.Errno <> 17 then
          raise;
    end;
  end;
  raise EExternalClashError.CreatePy('ExternalClashError',
    'Name clash prevented file creation: ' + P);
end;

procedure TMaildir.Refresh;
var
  Refr: Boolean;
  MT: Double;
  Sub, Entries: TStringArray;
  I, J: Integer;
  PSub, Uniq: string;
begin
  { the time of a directory can be too coarse to trust it right away }
  if TimeNow - FLastRead > 2 + FSkewFactor then
  begin
    Refr := False;
    MT := OsGetMTime(FPathCur);
    if MT > FTocMtimeCur then
      Refr := True;
    FTocMtimeCur := MT;
    MT := OsGetMTime(FPathNew);
    if MT > FTocMtimeNew then
      Refr := True;
    FTocMtimeNew := MT;
    { nothing has changed in both }
    if not Refr then
      Exit;
  end;
  FToc := nil;
  Sub := nil;
  AppendStr(Sub, 'cur');
  AppendStr(Sub, 'new');
  for I := 0 to 1 do
  begin
    if Sub[I] = 'cur' then
      PSub := FPathCur
    else
      PSub := FPathNew;
    Entries := OsListDir(PSub);
    for J := 0 to High(Entries) do
    begin
      { not a message }
      if OsIsDir(JoinPath(PSub, Entries[J])) then
        Continue;
      { the key is the name without the marks }
      Uniq := SplitFirst(Entries[J], MaildirColon);
      if TocFind(Uniq) < 0 then
      begin
        SetLength(FToc, Length(FToc) + 1);
        FToc[High(FToc)].Key := Uniq;
      end;
      { the one in new wins when it is in both }
      FToc[TocFind(Uniq)].SubPath := JoinPath(Sub[I], Entries[J]);
    end;
  end;
  FLastRead := TimeNow;
end;

function TMaildir.Lookup(const Key: string): string;
var
  I: Integer;
begin
  I := TocFind(Key);
  { the file may have been renamed by another program }
  if (I >= 0) and OsExists(JoinPath(FPath, FToc[I].SubPath)) then
    Exit(FToc[I].SubPath);
  Refresh;
  I := TocFind(Key);
  { still missing, so it is gone }
  if I < 0 then
    raise KeyErr('No message with key: ' + Key);
  Result := FToc[I].SubPath;
end;

function TMaildir.Add(const Src: TMbSource): string;
var
  Tmp: TStream;
  TmpName, Subdir, Suffix, Uniq, Dest: string;
begin
  Tmp := CreateTmp(TmpName);
  try
    try
      { first write it whole into tmp }
      DumpMessage(Src, Tmp);
    except
      Tmp.Free;
      Tmp := nil;
      { no half a message may stay }
      OsRemove(TmpName);
      raise;
    end;
    TFdStream(Tmp).SyncClose;
  finally
    Tmp.Free;
  end;
  if (Src.Kind = mskMessage) and (Src.Msg is TMaildirMessage) then
  begin
    Subdir := TMaildirMessage(Src.Msg).GetSubdir;
    { the marks are part of the file name }
    Suffix := MaildirColon + TMaildirMessage(Src.Msg).GetInfo;
    { without marks there is no colon either }
    if Suffix = MaildirColon then
      Suffix := '';
  end
  else
  begin
    Subdir := 'new';
    Suffix := '';
  end;
  Uniq := SplitFirst(BaseName(TmpName), MaildirColon);
  Dest := JoinPath(JoinPath(FPath, Subdir), Uniq + Suffix);
  { the time of the file is the date of the message }
  if (Src.Kind = mskMessage) and (Src.Msg is TMaildirMessage) then
    OsSetMTime(TmpName, TMaildirMessage(Src.Msg).GetDate);
  try
    try
      { a link fails when the name exists, so nothing is lost }
      OsLink(TmpName, Dest);
    except
      on E: EMailboxOSError do
        { no links here, so rename instead }
        if (E.Errno = 1) or (E.Errno = 13) then
        begin
          OsRename(TmpName, Dest);
          Exit(Uniq);
        end
        else
          raise;
    end;
    OsRemove(TmpName);
  except
    { no half a message may stay }
    on E: EMailboxOSError do
    begin
      OsRemove(TmpName);
      if E.Errno = 17 then
        raise EExternalClashError.CreatePy('ExternalClashError',
          'Name clash with existing message: ' + Dest)
      else
        raise;
    end;
  end;
  Result := Uniq;
end;

function TMaildir.AddMessage(Msg: TMailboxMessage): string;
begin
  Result := Add(SrcMessage(Msg));
end;

function TMaildir.AddBytes(const Data: TByteArray): string;
begin
  Result := Add(SrcBytes(Data));
end;

function TMaildir.AddText(const S: string): string;
begin
  Result := Add(SrcText(S));
end;

procedure TMaildir.Remove(const Key: string);
begin
  OsRemove(JoinPath(FPath, Lookup(Key)));
end;

procedure TMaildir.Discard(const Key: string);
begin
  try
    Remove(Key);
  except
    on EMailboxKeyError do
      ;
    on E: EMailboxOSError do
      { it is fine when it was gone already }
      if E.Errno <> 2 then
        raise;
  end;
end;

procedure TMaildir.SetItemSrc(const Key: string; const Src: TMbSource);
var
  OldSub, TempKey, TempSub, Dominant, Subdir, Suffix, TmpPath,
    NewPath: string;
begin
  OldSub := Lookup(Key);
  { add it as a new one, then give it the old name }
  TempKey := Add(Src);
  TempSub := Lookup(TempKey);
  { a message of this kind brings its place and marks along }
  if (Src.Kind = mskMessage) and (Src.Msg is TMaildirMessage) then
    Dominant := TempSub
  else
    Dominant := OldSub;
  { new or cur }
  Subdir := ExtractFileDir(Dominant);
  if Pos(MaildirColon, Dominant) > 0 then
    Suffix := MaildirColon + SplitLast(Dominant, MaildirColon)
  else
    Suffix := '';
  Discard(Key);
  TmpPath := JoinPath(FPath, TempSub);
  NewPath := JoinPath(JoinPath(FPath, Subdir), Key + Suffix);
  if (Src.Kind = mskMessage) and (Src.Msg is TMaildirMessage) then
    OsSetMTime(TmpPath, TMaildirMessage(Src.Msg).GetDate);
  OsRename(TmpPath, NewPath);
end;

procedure TMaildir.SetItem(const Key: string; Msg: TMailboxMessage);
begin
  SetItemSrc(Key, SrcMessage(Msg));
end;

function TMaildir.GetMessage(const Key: string): TMailboxMessage;
var
  SubPath, Full, Name: string;
  F: TFdStream;
begin
  SubPath := Lookup(Key);
  Full := JoinPath(FPath, SubPath);
  F := OsOpen(Full, O_RDONLY, $1B6);
  try
    { the program can bring its own way to make a message }
    if Assigned(FFactory) then
      Result := FFactory(F)
    else
      Result := TMaildirMessage.CreateFromString(
        UniversalNewlines(F.ReadAllFrom(0)));
  finally
    F.Free;
  end;
  try
    { only such a message can take the marks, as in Python }
    if not (Result is TMaildirMessage) then
      raise EMailboxAttributeError.CreatePy('AttributeError',
        '''' + Result.ClassName + ''' object has no attribute ' +
        '''set_subdir''');
    { the place and the marks come from the file name }
    TMaildirMessage(Result).SetSubdir(ExtractFileDir(SubPath));
    Name := ExtractFileName(SubPath);
    if Pos(MaildirColon, Name) > 0 then
      TMaildirMessage(Result).SetInfo(SplitLast(Name, MaildirColon));
    TMaildirMessage(Result).SetDate(OsGetMTime(Full));
  except
    Result.Free;
    raise;
  end;
end;

function TMaildir.GetBytesStr(const Key: string): string;
var
  F: TFdStream;
begin
  F := OsOpen(JoinPath(FPath, Lookup(Key)), O_RDONLY, $1B6);
  try
    Result := ReplaceAll(F.ReadAllFrom(0), LineSep, #10);
  finally
    F.Free;
  end;
end;

function TMaildir.GetBytes(const Key: string): TByteArray;
begin
  Result := StrToBytes(GetBytesStr(Key));
end;

function TMaildir.GetString(const Key: string): string;
var
  M: TMailboxMessage;
begin
  M := TMailboxMessage.CreateFromString(GetBytesStr(Key));
  try
    Result := M.AsString(False);
  finally
    M.Free;
  end;
end;

function TMaildir.GetFile(const Key: string): TMemoryStream;
var
  F: TFdStream;
begin
  F := OsOpen(JoinPath(FPath, Lookup(Key)), O_RDONLY, $1B6);
  try
    Result := TMemoryStream.Create;
    StreamWrite(Result, F.ReadAllFrom(0));
    Result.Position := 0;
  finally
    F.Free;
  end;
end;

function TMaildir.Item(const Key: string): TMailboxMessage;
var
  F: TMemoryStream;
begin
  if not Assigned(FFactory) then
    Result := GetMessage(Key)
  else
  begin
    F := GetFile(Key);
    try
      Result := FFactory(F);
    finally
      F.Free;
    end;
  end;
end;

function TMaildir.GetDefault(const Key: string): TMailboxMessage;
begin
  try
    Result := Item(Key);
  except
    on EMailboxKeyError do
      Result := nil;
  end;
end;

function TMaildir.Pop(const Key: string): TMailboxMessage;
begin
  try
    Result := Item(Key);
  except
    on EMailboxKeyError do
      Exit(nil);
  end;
  Discard(Key);
end;

function TMaildir.PopItem(out Key: string): TMailboxMessage;
var
  K: TStringArray;
begin
  K := Keys;
  if Length(K) = 0 then
    raise KeyErr('No messages in mailbox');
  Key := K[0];
  Result := Pop(Key);
end;

procedure TMaildir.Clear;
var
  K: TStringArray;
  I: Integer;
begin
  K := Keys;
  for I := 0 to High(K) do
    Discard(K[I]);
end;

procedure TMaildir.Update(const Pairs: TStrKeyPairArray);
var
  I: Integer;
  Bad: Boolean;
begin
  Bad := False;
  { the others are still done, the error comes at the end }
  for I := 0 to High(Pairs) do
    try
      SetItemSrc(Pairs[I].Key, Pairs[I].Src);
    except
      on EMailboxKeyError do
        Bad := True;
    end;
  if Bad then
    raise KeyErr('No message with key(s)');
end;

{ for backward compatibility only }
function TMaildir.Next: TMailboxMessage;
var
  Key: string;
begin
  { the keys are those of the first call }
  if not FOneTimeStarted then
    FOneTimeKeys := Keys;
  FOneTimeStarted := True;
  while Length(FOneTimeKeys) > 0 do
  begin
    Key := FOneTimeKeys[0];
    System.Delete(FOneTimeKeys, 0, 1);
    try
      Exit(Item(Key));
    except
      { removed in the meantime }
      on EMailboxKeyError do
        Continue;
    end;
  end;
  Result := nil;
end;

function TMaildir.Values: TMailboxMessageArray;
var
  K: TStringArray;
  I: Integer;
  M: TMailboxMessage;
begin
  Result := nil;
  K := Keys;
  for I := 0 to High(K) do
  begin
    try
      M := Item(K[I]);
    except
      { it went away in the meantime }
      on EMailboxKeyError do
        Continue;
    end;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := M;
  end;
end;

function TMaildir.Keys: TStringArray;
var
  Snapshot: array of TMaildirTocEntry;
  I: Integer;
begin
  Refresh;
  Result := nil;
  { a copy, as Lookup can make the list anew }
  Snapshot := Copy(FToc);
  for I := 0 to High(Snapshot) do
  begin
    try
      Lookup(Snapshot[I].Key);
    except
      on EMailboxKeyError do
        Continue;
    end;
    AppendStr(Result, Snapshot[I].Key);
  end;
end;

function TMaildir.Contains(const Key: string): Boolean;
begin
  Refresh;
  Result := TocFind(Key) >= 0;
end;

function TMaildir.Count: Integer;
begin
  Refresh;
  Result := Length(FToc);
end;

procedure TMaildir.Flush;
{ all is written at once, so there is nothing to do }
begin
end;

procedure TMaildir.Lock;
{ this kind needs no lock, as each message is a file }
begin
end;

procedure TMaildir.Unlock;
begin
end;

procedure TMaildir.Close;
begin
end;

function TMaildir.ListFolders: TStringArray;
var
  Names: TStringArray;
  I: Integer;
begin
  Result := nil;
  Names := OsListDir(FPath);
  for I := 0 to High(Names) do
    { a folder is a directory with a dot in front }
    if (Length(Names[I]) > 1) and (Names[I][1] = '.') and
      OsIsDir(JoinPath(FPath, Names[I])) then
      AppendStr(Result, Copy(Names[I], 2, MaxInt));
end;

function TMaildir.GetFolder(const Folder: string): TMaildir;
begin
  Result := TMaildir.Create(JoinPath(FPath, '.' + Folder), FFactory, False);
end;

function TMaildir.AddFolder(const Folder: string): TMaildir;
var
  P, MF: string;
begin
  P := JoinPath(FPath, '.' + Folder);
  Result := TMaildir.Create(P, FFactory, True);
  try
    MF := JoinPath(P, 'maildirfolder');
    { this empty file marks it as a folder }
    if not OsExists(MF) then
      OsCloseOpen(MF, O_CREAT or O_WRONLY, $1B6);
  except
    Result.Free;
    raise;
  end;
end;

procedure RemoveTree(const P: string);
var
  Names: TStringArray;
  I: Integer;
  Q: string;
begin
  { os.walk(path, topdown=False): files removed, then directories }
  Names := OsListDir(P);
  for I := 0 to High(Names) do
  begin
    Q := JoinPath(P, Names[I]);
    if OsIsDir(Q) then
    begin
      RemoveTree(Q);
      OsRmdir(Q);
    end
    else
      OsRemove(Q);
  end;
end;

procedure TMaildir.RemoveFolder(const Folder: string);
var
  P: string;
  Entries, More: TStringArray;
  I: Integer;
begin
  P := JoinPath(FPath, '.' + Folder);
  { it must have no messages }
  Entries := OsListDir(JoinPath(P, 'new'));
  More := OsListDir(JoinPath(P, 'cur'));
  for I := 0 to High(More) do
    AppendStr(Entries, More[I]);
  for I := 0 to High(Entries) do
    { names with a dot are no messages }
    if (Length(Entries[I]) < 1) or (Entries[I][1] <> '.') then
      raise ENotEmptyError.CreatePy('NotEmptyError',
        'Folder contains message(s): ' + Folder);
  Entries := OsListDir(P);
  for I := 0 to High(Entries) do
    { and no folders inside }
    if (Entries[I] <> 'new') and (Entries[I] <> 'cur') and
      (Entries[I] <> 'tmp') and OsIsDir(JoinPath(P, Entries[I])) then
      raise ENotEmptyError.CreatePy('NotEmptyError',
        Format('Folder contains subdirectory ''%s'': %s',
        [Folder, Entries[I]]));
  RemoveTree(P);
  OsRmdir(P);
end;

procedure TMaildir.Clean;
var
  Now_: Double;
  Names: TStringArray;
  I: Integer;
  P: string;
begin
  Now_ := TimeNow;
  Names := OsListDir(FPathTmp);
  for I := 0 to High(Names) do
  begin
    P := JoinPath(FPathTmp, Names[I]);
    { 36 hours, as this kind of mailbox asks for }
    if Now_ - OsGetATime(P) > 129600 then
      OsRemove(P);
  end;
end;

end.
