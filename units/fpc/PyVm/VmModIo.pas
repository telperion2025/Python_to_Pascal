unit VmModIo;

{ VmModIo - the modules that CPython writes in C: _io, posix, _codecs,
  _string, _stat and _locale, for the machine of units/fpc/PyVm.

  A translation of Modules/_io/_iomodule.c, iobase.c, fileio.c, bytesio.c,
  stringio.c, bufferedio.c and textio.c, of Modules/posixmodule.c, of
  Modules/_codecsmodule.c and Python/codecs.c, of the _string part of
  Objects/unicodeobject.c, of Modules/_stat.c and of
  Modules/_localemodule.c of CPython v3.12.15, as far as a program can
  see them. The work of the operating system and of the encodings is done
  by the units Os, Stat, Codecs, Encodings and Locale where they give the
  same results.

  Adaptations:
  - There is one thread, so the locks of bufferedio.c and textio.c are
    not taken; the reentrancy check of _enter_buffered_busy is kept as
    the Busy flag of the buffered object.
  - The finalizer (tp_finalize) of _IOBase is iobase_finalize, kept in
    the slot that VmCore calls when an object goes away, in its
    Dealloc and in the collection of cycles; _dealloc_warn and the
    ResourceWarning of an unclosed file are as in C.
  - StringIO keeps its buffer always realized; the accumulating state
    with the _PyUnicodeWriter of stringio.c is not modeled. The results
    are the same; only the speed differs.
  - The size hints of __sizeof__ are those of the Pascal objects, not of
    the C structs.
  - winconsoleio.c (WindowsConsoleIO) is Windows only and is not ported.
  - The calls of the C library that only Unix has are under the UNIX
    ifdef, with the replacement of the system underneath: nl_langinfo
    is missing on Windows, so the codeset is the ANSI code page, named
    'cp<number>' as _Py_GetLocaleEncodingObject names it, and _locale
    has no nl_langinfo and no langinfo constants there, as in CPython;
    the path of a descriptor is F_GETPATH on darwin, /proc/self/fd on
    Linux and GetFinalPathNameByHandle on Windows; get_terminal_size is
    the TIOCGWINSZ ioctl on Unix and GetConsoleScreenBufferInfo on
    Windows; localeconv reads the wide _W_ fields of the msvcrt lconv
    on Windows, as CPython does, and the wide character is a UTF-16
    unit there. The C runtime of Windows is bound as msvcrt.dll, as
    OsNt binds it.
  - See the header of each part below for its own adaptations. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore, VmTypes;

{ each Make function makes the module object, with its functions and its
  types as attributes; the types are made once, by InitModIo, which every
  Make function calls }
function MakeIo: TRef;
function MakePosix: TRef;
function MakeCodecs: TRef;
function MakeString: TRef;
function MakeStat: TRef;
function MakeLocale: TRef;
{ registers the modules with VmEval.RegisterModule }
procedure Register;
{ makes the types of the modules, once }
procedure InitModIo;

implementation

uses
  BigNum, PyStr, StringX, PyErrors, Os, Stat, Codecs, Encodings,
  UnicodeDataX, {$IFDEF UNIX} BaseUnix, {$ENDIF} VmNum, VmText, VmSeq,
  VmExc, VmEval, VmModSys;

{$IFDEF WINDOWS}
{ the Windows replacements of the C library calls of this unit. The C
  runtime is msvcrt.dll, as OsNt binds it, and the kernel32 functions
  are stdcall; PtrInt stands for HANDLE, so that the Windows unit is
  not needed }
type
  { CONSOLE_SCREEN_BUFFER_INFO of the Windows API }
  TWinCoord = record
    X, Y: SmallInt;
  end;
  TWinSmallRect = record
    Left, Top, Right, Bottom: SmallInt;
  end;
  TWinConsoleInfo = record
    Size, CursorPosition: TWinCoord;
    Attributes: Word;
    Window: TWinSmallRect;
    MaximumWindowSize: TWinCoord;
  end;

function CrtErrno: PInteger; cdecl; external 'msvcrt.dll' name '_errno';
function CrtGetOsFHandle(Fd: Integer): PtrInt; cdecl;
  external 'msvcrt.dll' name '_get_osfhandle';
function WinGetACP: LongWord; stdcall;
  external 'kernel32.dll' name 'GetACP';
function WinGetFinalPathNameByHandle(H: PtrInt; Buf: PChar; Size,
  Flags: LongWord): LongWord; stdcall;
  external 'kernel32.dll' name 'GetFinalPathNameByHandleA';
function WinGetConsoleScreenBufferInfo(H: PtrInt;
  var Info: TWinConsoleInfo): LongBool; stdcall;
  external 'kernel32.dll' name 'GetConsoleScreenBufferInfo';
{$ENDIF}

var
  { the types are made once }
  Initialized: Boolean = False;

{ ---- _stat ---- }

{ _PyLong_AsMode_t of _stat.c: PyLong_AsUnsignedLong, which wants a real
  int, then the cast to mode_t, 16 bit on Darwin and 32 bit elsewhere }
function ModeOf(O: TVmObj): LongWord;
var
  I: TVmInt;
begin
  if not VmCore.IsInt(O) then
    raise VmCore.TypeErr('an integer is required');
  I := TVmInt(O);
  if I.IsBig then
  begin
    if BigNum.BigSign(I.Big) < 0 then
      raise VmCore.OverflowErr('can''t convert negative value to ' +
        'unsigned int');
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'unsigned long');
  end;
  if I.V < 0 then
    raise VmCore.OverflowErr('can''t convert negative value to ' +
      'unsigned int');
  {$IFDEF DARWIN}
  if I.V > 65535 then
  {$ELSE}
  if I.V > Int64(High(LongWord)) then
  {$ENDIF}
    raise VmCore.OverflowErr('mode out of range');
  Result := LongWord(I.V);
end;

const
  { the values of sys/stat.h of the reference machine; S_IFWHT is
    defined there, as _stat.c expects }
  {$IFDEF DARWIN}
  cS_IFWHT = $E000;
  {$ELSE}
  cS_IFWHT = 0;
  {$ENDIF}
  cS_IFMT = $F000;

function StatIsFunc(O: TVmObj; Kind: Integer): Boolean;
var
  M: LongWord;
begin
  M := ModeOf(O) and cS_IFMT;
  case Kind of
    0: Result := M = Stat.S_IFDIR;
    1: Result := M = Stat.S_IFCHR;
    2: Result := M = Stat.S_IFBLK;
    3: Result := M = Stat.S_IFREG;
    4: Result := M = Stat.S_IFIFO;
    5: Result := M = Stat.S_IFLNK;
    6: Result := M = Stat.S_IFSOCK;
    7: Result := (cS_IFWHT <> 0) and (M = cS_IFWHT);
    else
      Result := False;       { S_ISDOOR and S_ISPORT are 0 }
  end;
end;

function StatSIsDir(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 0));
end;

function StatSIsChr(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 1));
end;

function StatSIsBlk(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 2));
end;

function StatSIsReg(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 3));
end;

function StatSIsFifo(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 4));
end;

function StatSIsLnk(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 5));
end;

function StatSIsSock(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 6));
end;

function StatSIsDoor(S: TVmObj; const A: TArgs): TRef;
begin
  ModeOf(A.Arg(0));
  Result := VmCore.FalseO;
end;

function StatSIsPort(S: TVmObj; const A: TArgs): TRef;
begin
  ModeOf(A.Arg(0));
  Result := VmCore.FalseO;
end;

function StatSIsWht(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(StatIsFunc(A.Arg(0), 7));
end;

function StatSImode(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(ModeOf(A.Arg(0)) and $FFF); { 0o7777 }
end;

function StatSIfmt(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(ModeOf(A.Arg(0)) and cS_IFMT);
end;

{ filetype and fileperm of _stat.c }
function StatFileMode(S: TVmObj; const A: TArgs): TRef;
var
  M: LongWord;
  B: string;
begin
  M := ModeOf(A.Arg(0));
  SetLength(B, 10);
  case M and cS_IFMT of
    Stat.S_IFREG: B[1] := '-';
    Stat.S_IFDIR: B[1] := 'd';
    Stat.S_IFLNK: B[1] := 'l';
    Stat.S_IFBLK: B[1] := 'b';
    Stat.S_IFCHR: B[1] := 'c';
    Stat.S_IFIFO: B[1] := 'p';
    Stat.S_IFSOCK: B[1] := 's';
    else
      if (cS_IFWHT <> 0) and ((M and cS_IFMT) = cS_IFWHT) then
        B[1] := 'w'
      else
        B[1] := '?';
  end;
  B[2] := '-';
  if M and Stat.S_IRUSR <> 0 then
    B[2] := 'r';
  B[3] := '-';
  if M and Stat.S_IWUSR <> 0 then
    B[3] := 'w';
  if M and Stat.S_ISUID <> 0 then
  begin
    B[4] := 'S';
    if M and Stat.S_IXUSR <> 0 then
      B[4] := 's';
  end
  else
  begin
    B[4] := '-';
    if M and Stat.S_IXUSR <> 0 then
      B[4] := 'x';
  end;
  B[5] := '-';
  if M and Stat.S_IRGRP <> 0 then
    B[5] := 'r';
  B[6] := '-';
  if M and Stat.S_IWGRP <> 0 then
    B[6] := 'w';
  if M and Stat.S_ISGID <> 0 then
  begin
    B[7] := 'S';
    if M and Stat.S_IXGRP <> 0 then
      B[7] := 's';
  end
  else
  begin
    B[7] := '-';
    if M and Stat.S_IXGRP <> 0 then
      B[7] := 'x';
  end;
  B[8] := '-';
  if M and Stat.S_IROTH <> 0 then
    B[8] := 'r';
  B[9] := '-';
  if M and Stat.S_IWOTH <> 0 then
    B[9] := 'w';
  if M and Stat.S_ISVTX <> 0 then
  begin
    B[10] := 'T';
    if M and Stat.S_IXOTH <> 0 then
      B[10] := 't';
  end
  else
  begin
    B[10] := '-';
    if M and Stat.S_IXOTH <> 0 then
      B[10] := 'x';
  end;
  Result := VmCore.NewStr(B);
end;

const
  StatDoc = 'S_IFMT_: file type bits'#10 +
    'S_IFDIR: directory'#10 +
    'S_IFCHR: character device'#10 +
    'S_IFBLK: block device'#10 +
    'S_IFREG: regular file'#10 +
    'S_IFIFO: fifo (named pipe)'#10 +
    'S_IFLNK: symbolic link'#10 +
    'S_IFSOCK: socket file'#10 +
    'S_IFDOOR: door'#10 +
    'S_IFPORT: event port'#10 +
    'S_IFWHT: whiteout'#10#10 +
    'S_ISUID: set UID bit'#10 +
    'S_ISGID: set GID bit'#10 +
    'S_ENFMT: file locking enforcement'#10 +
    'S_ISVTX: sticky bit'#10 +
    'S_IREAD: Unix V7 synonym for S_IRUSR'#10 +
    'S_IWRITE: Unix V7 synonym for S_IWUSR'#10 +
    'S_IEXEC: Unix V7 synonym for S_IXUSR'#10 +
    'S_IRWXU: mask for owner permissions'#10 +
    'S_IRUSR: read by owner'#10 +
    'S_IWUSR: write by owner'#10 +
    'S_IXUSR: execute by owner'#10 +
    'S_IRWXG: mask for group permissions'#10 +
    'S_IRGRP: read by group'#10 +
    'S_IWGRP: write by group'#10 +
    'S_IXGRP: execute by group'#10 +
    'S_IRWXO: mask for others (not in group) permissions'#10 +
    'S_IROTH: read by others'#10 +
    'S_IWOTH: write by others'#10 +
    'S_IXOTH: execute by others'#10#10 +
    'UF_NODUMP: do not dump file'#10 +
    'UF_IMMUTABLE: file may not be changed'#10 +
    'UF_APPEND: file may only be appended to'#10 +
    'UF_OPAQUE: directory is opaque when viewed through a union stack'#10 +
    'UF_NOUNLINK: file may not be renamed or deleted'#10 +
    'UF_COMPRESSED: OS X: file is hfs-compressed'#10 +
    'UF_HIDDEN: OS X: file should not be displayed'#10 +
    'SF_ARCHIVED: file may be archived'#10 +
    'SF_IMMUTABLE: file may not be changed'#10 +
    'SF_APPEND: file may only be appended to'#10 +
    'SF_NOUNLINK: file may not be renamed or deleted'#10 +
    'SF_SNAPSHOT: file is a snapshot file'#10#10 +
    'ST_MODE'#10 +
    'ST_INO'#10 +
    'ST_DEV'#10 +
    'ST_NLINK'#10 +
    'ST_UID'#10 +
    'ST_GID'#10 +
    'ST_SIZE'#10 +
    'ST_ATIME'#10 +
    'ST_MTIME'#10 +
    'ST_CTIME'#10#10 +
    'FILE_ATTRIBUTE_*: Windows file attribute constants'#10 +
    '                   (only present on Windows)'#10;

{ PyModule_AddIntMacro }
procedure AddIntConst(D: TVmDict; const Name: string; V: Int64);
begin
  D.PutS(Name, Ob(VmCore.NewInt(V)));
end;

function MakeStat: TRef;
var
  M: TRef;
  D: TVmDict;
begin
  InitModIo;
  M := VmTypes.NewModule('_stat');
  D := VmCore.InstDict(Ob(M));
  D.PutS('__doc__', Ob(VmCore.NewStr(StatDoc)));
  VmTypes.AddFunc(Ob(M), 'S_ISDIR', @StatSIsDir, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISCHR', @StatSIsChr, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISBLK', @StatSIsBlk, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISREG', @StatSIsReg, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISFIFO', @StatSIsFifo, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISLNK', @StatSIsLnk, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISSOCK', @StatSIsSock, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISDOOR', @StatSIsDoor, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISPORT', @StatSIsPort, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_ISWHT', @StatSIsWht, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_IMODE', @StatSImode, mkOne);
  VmTypes.AddFunc(Ob(M), 'S_IFMT', @StatSIfmt, mkOne);
  VmTypes.AddFunc(Ob(M), 'filemode', @StatFileMode, mkOne);
  AddIntConst(D, 'S_IFDIR', Stat.S_IFDIR);
  AddIntConst(D, 'S_IFCHR', Stat.S_IFCHR);
  AddIntConst(D, 'S_IFBLK', Stat.S_IFBLK);
  AddIntConst(D, 'S_IFREG', Stat.S_IFREG);
  AddIntConst(D, 'S_IFIFO', Stat.S_IFIFO);
  AddIntConst(D, 'S_IFLNK', Stat.S_IFLNK);
  AddIntConst(D, 'S_IFSOCK', Stat.S_IFSOCK);
  AddIntConst(D, 'S_IFDOOR', Stat.S_IFDOOR);
  AddIntConst(D, 'S_IFPORT', Stat.S_IFPORT);
  AddIntConst(D, 'S_IFWHT', cS_IFWHT);
  AddIntConst(D, 'S_ISUID', Stat.S_ISUID);
  AddIntConst(D, 'S_ISGID', Stat.S_ISGID);
  AddIntConst(D, 'S_ISVTX', Stat.S_ISVTX);
  AddIntConst(D, 'S_ENFMT', Stat.S_ENFMT);
  AddIntConst(D, 'S_IREAD', Stat.S_IREAD);
  AddIntConst(D, 'S_IWRITE', Stat.S_IWRITE);
  AddIntConst(D, 'S_IEXEC', Stat.S_IEXEC);
  AddIntConst(D, 'S_IRWXU', Stat.S_IRWXU);
  AddIntConst(D, 'S_IRUSR', Stat.S_IRUSR);
  AddIntConst(D, 'S_IWUSR', Stat.S_IWUSR);
  AddIntConst(D, 'S_IXUSR', Stat.S_IXUSR);
  AddIntConst(D, 'S_IRWXG', Stat.S_IRWXG);
  AddIntConst(D, 'S_IRGRP', Stat.S_IRGRP);
  AddIntConst(D, 'S_IWGRP', Stat.S_IWGRP);
  AddIntConst(D, 'S_IXGRP', Stat.S_IXGRP);
  AddIntConst(D, 'S_IRWXO', Stat.S_IRWXO);
  AddIntConst(D, 'S_IROTH', Stat.S_IROTH);
  AddIntConst(D, 'S_IWOTH', Stat.S_IWOTH);
  AddIntConst(D, 'S_IXOTH', Stat.S_IXOTH);
  AddIntConst(D, 'UF_NODUMP', Stat.UF_NODUMP);
  AddIntConst(D, 'UF_IMMUTABLE', Stat.UF_IMMUTABLE);
  AddIntConst(D, 'UF_APPEND', Stat.UF_APPEND);
  AddIntConst(D, 'UF_OPAQUE', Stat.UF_OPAQUE);
  AddIntConst(D, 'UF_NOUNLINK', Stat.UF_NOUNLINK);
  AddIntConst(D, 'UF_COMPRESSED', Stat.UF_COMPRESSED);
  AddIntConst(D, 'UF_HIDDEN', Stat.UF_HIDDEN);
  AddIntConst(D, 'SF_ARCHIVED', Stat.SF_ARCHIVED);
  AddIntConst(D, 'SF_IMMUTABLE', Stat.SF_IMMUTABLE);
  AddIntConst(D, 'SF_APPEND', Stat.SF_APPEND);
  AddIntConst(D, 'SF_NOUNLINK', Stat.SF_NOUNLINK);
  AddIntConst(D, 'SF_SNAPSHOT', Stat.SF_SNAPSHOT);
  AddIntConst(D, 'ST_MODE', Stat.ST_MODE);
  AddIntConst(D, 'ST_INO', Stat.ST_INO);
  AddIntConst(D, 'ST_DEV', Stat.ST_DEV);
  AddIntConst(D, 'ST_NLINK', Stat.ST_NLINK);
  AddIntConst(D, 'ST_UID', Stat.ST_UID);
  AddIntConst(D, 'ST_GID', Stat.ST_GID);
  AddIntConst(D, 'ST_SIZE', Stat.ST_SIZE);
  AddIntConst(D, 'ST_ATIME', Stat.ST_ATIME);
  AddIntConst(D, 'ST_MTIME', Stat.ST_MTIME);
  AddIntConst(D, 'ST_CTIME', Stat.ST_CTIME);
  Result := M;
end;

{ ---- _string ---- }

function StringFormatterParser(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmText.FormatterParser(A.Arg(0));
end;

function StringFieldNameSplit(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmText.FormatterFieldNameSplit(A.Arg(0));
end;

function MakeString: TRef;
var
  M: TRef;
  D: TVmDict;
begin
  InitModIo;
  M := VmTypes.NewModule('_string');
  D := VmCore.InstDict(Ob(M));
  D.PutS('__doc__', Ob(VmCore.NewStr('string helper module')));
  VmTypes.AddFunc(Ob(M), 'formatter_parser', @StringFormatterParser,
    mkOne);
  VmTypes.AddFunc(Ob(M), 'formatter_field_name_split',
    @StringFieldNameSplit, mkOne);
  Result := M;
end;

{ ---- _codecs ---- }

{ The registry of Python/codecs.c: the search functions, the cache and
  the error handlers are Python objects, kept here as references. }

var
  CodecSearchPath, CodecSearchCache, CodecErrorRegistry: TRef;
  CodecsReady: Boolean = False;
  tyCodecInfo: TVmType = nil;
  tyEncodingMap: TVmType = nil;
  { MakeClass gives a heap type; the reference that keeps it alive is
    held here, as the raw pointer of tyCodecInfo does not count }
  CodecInfoRef: TRef;

procedure EnsureCodecs; forward;
function IncDecoderClass(const Name: string): TVmType; forward;
function IncEncoderClass(const Name: string): TVmType; forward;
function CodecEncodeFlat(S: TVmObj; const A: TArgs): TRef; forward;
function CodecDecodeFlat(S: TVmObj; const A: TArgs): TRef; forward;
function PythonErrorHandler(const Name: string;
  const Info: Codecs.TUnicodeErrorInfo;
  out Res: Codecs.TErrorHandlerResult): Boolean; forward;
function DecodeErrorOf(E: Codecs.ECodecsUnicodeDecodeError;
  const B: RawByteString): EVmError; forward;
function EncodeErrorOf(E: Codecs.ECodecsUnicodeEncodeError;
  S: TVmObj): EVmError; forward;

type
  { what charmap_build makes when a dict will not do; Map is the dict
    that the trie of the C code stands for }
  TVmEncodingMap = class(TVmObj)
  public
    Map: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { an incremental encoder or decoder of a codec; Dec or Enc is nil.
    Errors is the errors argument, as an object }
  TVmIncCodec = class(TVmObj)
  public
    Name: string;
    Errors: TRef;
    Dec: Codecs.TIncrementalDecoder;
    Enc: Codecs.TIncrementalEncoder;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  { the incremental classes, one pair for each codec name }
  IncNames: array of string;
  IncEncoders, IncDecoders: array of TVmType;

procedure TVmEncodingMap.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  V(Ob(Map));
end;

procedure TVmEncodingMap.ClearRefs;
begin
  inherited ClearRefs;
  Map := nil;
end;

procedure TVmIncCodec.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  V(Ob(Errors));
end;

procedure TVmIncCodec.ClearRefs;
begin
  inherited ClearRefs;
  Errors := nil;
end;

{ the bytes of a text and the text of bytes, for the Codecs unit }
function ToBytes(const S: RawByteString): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Ord(S[I]);
end;

function ToText(const B: TByteArray): RawByteString;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

{ _PyArg_BadArgument of getargs.c }
procedure BadArgument(const Fn, Display, Expected: string; Arg: TVmObj);
var
  T: string;
begin
  if Arg = VmCore.NoneO then
    T := 'None'
  else
    T := Arg.Typ.Name;
  raise VmCore.TypeErr(Copy(Fn, 1, 200) + '() ' + Copy(Display, 1, 200) +
    ' must be ' + Copy(Expected, 1, 50) + ', not ' + Copy(T, 1, 50));
end;

{ argument I of A, or nil when it was not given; TArgs.Arg reads
  past the end when the argument is missing }
function ArgOpt(const A: TArgs; I: Integer): TVmObj;
begin
  if I < A.N then
    Result := A.Arg(I)
  else
    Result := nil;
end;

{ the errors argument of the clinic wrappers that take str or None:
  not given or None is NULL, which the C code takes as 'strict' }
function ErrorsArg(const Fn: string; O: TVmObj; Index: Integer): string;
begin
  if (O = nil) or (O = VmCore.NoneO) then
    Exit('');
  if not VmCore.IsStr(O) then
    BadArgument(Fn, 'argument ' + IntToStr(Index), 'str or None', O);
  Result := VmCore.SOf(O);
  if Pos(#0, Result) > 0 then
    raise VmCore.ValueErr('embedded null character');
end;

{ the data argument of the decode functions: a contiguous buffer }
function DataArg(const Fn: string; O: TVmObj): RawByteString;
var
  B: TBufInfo;
begin
  if not VmCore.GetBuffer(O, B) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      Copy(O.Typ.Name, 1, 200) + '''');
  if B.Len > 0 then
  begin
    SetLength(Result, B.Len);
    Move(B.P^, Result[1], B.Len);
  end
  else
    Result := '';
end;

{ _Py_normalize_encoding of unicodeobject.c: lower case, and a run of
  characters that are not alnum or '.' becomes one '_' }
function NormalizeEncoding(const S: string): string;
var
  I: Integer;
  C: Char;
  Punct: Boolean;
begin
  Result := '';
  Punct := False;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C in ['a'..'z', 'A'..'Z', '0'..'9', '.'] then
    begin
      if Punct and (Result <> '') then
        Result := Result + '_';
      Punct := False;
      if C in ['A'..'Z'] then
        C := Chr(Ord(C) + 32);
      Result := Result + C;
    end
    else
      Punct := True;
  end;
end;

{ _PyCodec_Lookup of Python/codecs.c }
function CodecLookup(const Encoding: string): TRef;
var
  V, Keep: TRef;
  R: TVmObj;
  L: TVmList;
  I: Integer;
begin
  EnsureCodecs;
  V := VmCore.NewStr(NormalizeEncoding(Encoding));
  R := VmCore.DictOf(CodecSearchCache).Get(Ob(V));
  if R <> nil then
    Exit(R);
  L := VmCore.ListOfRef(CodecSearchPath);
  if L.Count = 0 then
    raise VmCore.ErrOf(VmCore.exLookupError,
      'no codec search functions registered: can''t find encoding');
  for I := 0 to L.Count - 1 do
  begin
    Keep := VmCore.Call1(L.Item(I), Ob(V));
    if Ob(Keep) = VmCore.NoneO then
      Continue;
    if not VmCore.IsTuple(Ob(Keep)) or
      (VmCore.TupleOf(Keep).Count <> 4) then
      raise VmCore.TypeErr('codec search functions must return 4-tuples');
    VmCore.DictOf(CodecSearchCache).Put(Ob(V), Ob(Keep));
    Exit(Keep);
  end;
  raise VmCore.ErrOf(VmCore.exLookupError, 'unknown encoding: ' + Encoding);
end;

{ _PyCodec_LookupTextEncoding of Python/codecs.c }
function CodecLookupText(const Encoding, AltCmd: string): TRef;
var
  R, Keep: TRef;
  A: TVmObj;
begin
  R := CodecLookup(Encoding);
  { a raw tuple is taken to describe a text encoding; anything else
    must say so with _is_text_encoding }
  if Ob(R).Typ <> VmCore.tyTuple then
  begin
    Keep := VmCore.TryAttrS(Ob(R), '_is_text_encoding');
    A := Ob(Keep);
    if (A <> nil) and not VmCore.Truth(A) then
      raise VmCore.ErrOf(VmCore.exLookupError,
        '''' + Copy(Encoding, 1, 400) + ''' is not a text encoding; use ' +
        AltCmd + ' to handle arbitrary codecs');
  end;
  Result := R;
end;

{ ---- the error handlers of Python/codecs.c ---- }

{ the fields of a UnicodeError, through its getsets }
function ExcStart(E: TVmObj): Int64;
begin
  Result := VmCore.IntVal(Ob(VmCore.GetAttrS(E, 'start')));
end;

function ExcEnd(E: TVmObj): Int64;
begin
  Result := VmCore.IntVal(Ob(VmCore.GetAttrS(E, 'end')));
end;

function ExcObject(E: TVmObj): TVmObj;
begin
  Result := Ob(VmCore.GetAttrS(E, 'object'));
end;

function ExcEncoding(E: TVmObj): string;
begin
  Result := VmCore.SRef(VmCore.GetAttrS(E, 'encoding'));
end;

procedure WrongExcType(E: TVmObj);
begin
  raise VmCore.TypeErr('don''t know how to handle ' +
    Copy(E.Typ.Name, 1, 200) + ' in error callback');
end;

function ErrStrict(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmObj;
begin
  E := A.Arg(0);
  if not (E is TVmExc) then
    raise VmCore.TypeErr('codec must pass exception instance');
  Result := VmCore.None;
  raise VmCore.ErrExc(E);
end;

function ErrIgnore(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmObj;
  N: Int64;
  Empty: TRef;
begin
  E := A.Arg(0);
  if VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) or
    VmCore.IsInstance(E, VmCore.exUnicodeDecodeError) or
    VmCore.IsInstance(E, VmCore.exUnicodeTranslateError) then
    N := ExcEnd(E)
  else
    WrongExcType(E);
  Empty := VmCore.NewStr('');
  Result := VmCore.Tuple2(Ob(Empty), Ob(VmCore.NewInt(N)));
end;

function ErrReplace(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmObj;
  St, N: Int64;
  T: string;
  R: TRef;
begin
  E := A.Arg(0);
  if VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) then
  begin
    St := ExcStart(E);
    N := ExcEnd(E);
    T := StringOfChar('?', N - St);
    R := VmCore.NewStr(T);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else if VmCore.IsInstance(E, VmCore.exUnicodeDecodeError) then
  begin
    N := ExcEnd(E);
    R := VmCore.NewStr(#239#191#189);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else if VmCore.IsInstance(E, VmCore.exUnicodeTranslateError) then
  begin
    St := ExcStart(E);
    N := ExcEnd(E);
    T := '';
    while Length(T) < N - St do
      T := T + #239#191#189;
    R := VmCore.NewStr(T);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else
    WrongExcType(E);
end;

function ErrXmlCharRefReplace(S: TVmObj; const A: TArgs): TRef;
var
  E, O: TVmObj;
  St, N, I: Int64;
  Cps: TIntArray;
  T: string;
  R: TRef;
begin
  E := A.Arg(0);
  if not VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) then
    WrongExcType(E);
  St := ExcStart(E);
  N := ExcEnd(E);
  O := ExcObject(E);
  Cps := TVmStr(O).Cps;
  T := '';
  for I := St to N - 1 do
    T := T + '&#' + IntToStr(Cps[I]) + ';';
  R := VmCore.NewStr(T);
  Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
end;

const
  HexDigits = '0123456789abcdef';

{ the backslash escapes of one code point, as backslashreplace and
  namereplace write them }
function BackslashEscape(Cp: Int64): string;
begin
  if Cp >= $10000 then
    Result := '\U' + HexDigits[(Cp shr 28) and 15 + 1] +
      HexDigits[(Cp shr 24) and 15 + 1] + HexDigits[(Cp shr 20) and 15 + 1] +
      HexDigits[(Cp shr 16) and 15 + 1] + HexDigits[(Cp shr 12) and 15 + 1] +
      HexDigits[(Cp shr 8) and 15 + 1] + HexDigits[(Cp shr 4) and 15 + 1] +
      HexDigits[Cp and 15 + 1]
  else if Cp >= $100 then
    Result := '\u' + HexDigits[(Cp shr 12) and 15 + 1] +
      HexDigits[(Cp shr 8) and 15 + 1] + HexDigits[(Cp shr 4) and 15 + 1] +
      HexDigits[Cp and 15 + 1]
  else
    Result := '\x' + HexDigits[(Cp shr 4) and 15 + 1] +
      HexDigits[Cp and 15 + 1];
end;

function ErrBackslashReplace(S: TVmObj; const A: TArgs): TRef;
var
  E, O: TVmObj;
  St, N, I: Int64;
  B: RawByteString;
  Cps: TIntArray;
  T: string;
  R: TRef;
begin
  E := A.Arg(0);
  St := ExcStart(E);
  N := ExcEnd(E);
  O := ExcObject(E);
  if VmCore.IsInstance(E, VmCore.exUnicodeDecodeError) then
  begin
    B := TVmBytes(O).S;
    T := '';
    for I := St to N - 1 do
      T := T + '\x' + HexDigits[(Ord(B[I + 1]) shr 4) + 1] +
        HexDigits[(Ord(B[I + 1]) and 15) + 1];
    R := VmCore.NewStr(T);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else if VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) or
    VmCore.IsInstance(E, VmCore.exUnicodeTranslateError) then
  begin
    Cps := TVmStr(O).Cps;
    T := '';
    for I := St to N - 1 do
      T := T + BackslashEscape(Cps[I]);
    R := VmCore.NewStr(T);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else
    WrongExcType(E);
end;

function ErrNameReplace(S: TVmObj; const A: TArgs): TRef;
var
  E, O: TVmObj;
  St, N, I: Int64;
  Cps: TIntArray;
  T, Nm: string;
  One: TIntArray;
  R: TRef;
begin
  E := A.Arg(0);
  if not VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) then
    WrongExcType(E);
  St := ExcStart(E);
  N := ExcEnd(E);
  O := ExcObject(E);
  Cps := TVmStr(O).Cps;
  T := '';
  for I := St to N - 1 do
  begin
    SetLength(One, 1);
    One[0] := Cps[I];
    Nm := UnicodeDataX.Name(PyStr.FromCodePoints(One), '');
    if Nm <> '' then
      T := T + '\N{' + Nm + '}'
    else
      T := T + BackslashEscape(Cps[I]);
  end;
  R := VmCore.NewStr(T);
  Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
end;

{ get_standard_encoding of Python/codecs.c; ByteLen is 0 when the
  encoding is not one of the standard ones. The result is 0 utf-8,
  1 utf-16-be, 2 utf-16-le, 3 utf-32-be, 4 utf-32-le, -1 unknown }
function StdEncoding(const Encoding: string; out ByteLen: Integer): Integer;
var
  E: string;
begin
  ByteLen := 0;
  Result := -1;
  E := LowerCase(Encoding);
  if Copy(E, 1, 3) = 'utf' then
  begin
    Delete(E, 1, 3);
    if (E <> '') and (E[1] in ['-', '_']) then
      Delete(E, 1, 1);
    if E = '8' then
    begin
      ByteLen := 3;
      Exit(0);
    end;
    if Copy(E, 1, 2) = '16' then
    begin
      ByteLen := 2;
      Delete(E, 1, 2);
      if E = '' then
        Exit(2)
      else
      begin
        if E[1] in ['-', '_'] then
          Delete(E, 1, 1);
        if E = 'be' then
          Exit(1);
        if E = 'le' then
          Exit(2);
      end;
    end
    else if Copy(E, 1, 2) = '32' then
    begin
      ByteLen := 4;
      Delete(E, 1, 2);
      if E = '' then
        Exit(4)
      else
      begin
        if E[1] in ['-', '_'] then
          Delete(E, 1, 1);
        if E = 'be' then
          Exit(3);
        if E = 'le' then
          Exit(4);
      end;
    end;
  end
  else if Encoding = 'CP_UTF8' then
  begin
    ByteLen := 3;
    Exit(0);
  end;
end;

function ErrSurrogatePass(S: TVmObj; const A: TArgs): TRef;
var
  E, O: TVmObj;
  St, N, I, Cp: Int64;
  Code, ByteLen: Integer;
  Cps: TIntArray;
  B: RawByteString;
  R, T: TRef;
begin
  E := A.Arg(0);
  St := ExcStart(E);
  N := ExcEnd(E);
  O := ExcObject(E);
  Code := StdEncoding(ExcEncoding(E), ByteLen);
  if VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) then
  begin
    if Code < 0 then
      raise VmCore.ErrExc(E);
    Cps := TVmStr(O).Cps;
    SetLength(B, ByteLen * (N - St));
    for I := St to N - 1 do
    begin
      Cp := Cps[I];
      if (Cp < $D800) or (Cp > $DFFF) then
        raise VmCore.ErrExc(E);
      case Code of
        0:
          begin
            B[(I - St) * 3 + 1] := Chr($E0 or (Cp shr 12));
            B[(I - St) * 3 + 2] := Chr($80 or ((Cp shr 6) and $3F));
            B[(I - St) * 3 + 3] := Chr($80 or (Cp and $3F));
          end;
        1:
          begin
            B[(I - St) * 2 + 1] := Chr(Cp shr 8);
            B[(I - St) * 2 + 2] := Chr(Cp and $FF);
          end;
        2:
          begin
            B[(I - St) * 2 + 1] := Chr(Cp and $FF);
            B[(I - St) * 2 + 2] := Chr(Cp shr 8);
          end;
        3:
          begin
            B[(I - St) * 4 + 1] := Chr(Cp shr 24);
            B[(I - St) * 4 + 2] := Chr((Cp shr 16) and $FF);
            B[(I - St) * 4 + 3] := Chr((Cp shr 8) and $FF);
            B[(I - St) * 4 + 4] := Chr(Cp and $FF);
          end;
        else
          begin
            B[(I - St) * 4 + 1] := Chr(Cp and $FF);
            B[(I - St) * 4 + 2] := Chr((Cp shr 8) and $FF);
            B[(I - St) * 4 + 3] := Chr((Cp shr 16) and $FF);
            B[(I - St) * 4 + 4] := Chr(Cp shr 24);
          end;
      end;
    end;
    R := VmCore.NewBytes(B);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else if VmCore.IsInstance(E, VmCore.exUnicodeDecodeError) then
  begin
    if Code < 0 then
      raise VmCore.ErrExc(E);
    B := TVmBytes(O).S;
    Cp := 0;
    if Length(B) - St >= ByteLen then
      case Code of
        0:
          if (Ord(B[St + 1]) and $F0) = $E0 then
            Cp := ((Ord(B[St + 1]) and $0F) shl 12) +
              ((Ord(B[St + 2]) and $3F) shl 6) + (Ord(B[St + 3]) and $3F);
        1: Cp := (Ord(B[St + 1]) shl 8) or Ord(B[St + 2]);
        2: Cp := (Ord(B[St + 2]) shl 8) or Ord(B[St + 1]);
        3: Cp := (Ord(B[St + 1]) shl 24) or (Ord(B[St + 2]) shl 16) or
            (Ord(B[St + 3]) shl 8) or Ord(B[St + 4]);
        else
          Cp := (Ord(B[St + 4]) shl 24) or (Ord(B[St + 3]) shl 16) or
            (Ord(B[St + 2]) shl 8) or Ord(B[St + 1]);
      end;
    if (Cp < $D800) or (Cp > $DFFF) then
      raise VmCore.ErrExc(E);
    T := VmCore.NewStr(PyStr.FromCodePoints([Cp]));
    Result := VmCore.Tuple2(Ob(T), Ob(VmCore.NewInt(St + ByteLen)));
  end
  else
    WrongExcType(E);
end;

function ErrSurrogateEscape(S: TVmObj; const A: TArgs): TRef;
var
  E, O: TVmObj;
  St, N, I, Cp, Consumed: Int64;
  Cps: TIntArray;
  B: RawByteString;
  Out: TIntArray;
  R, T: TRef;
begin
  E := A.Arg(0);
  St := ExcStart(E);
  N := ExcEnd(E);
  O := ExcObject(E);
  if VmCore.IsInstance(E, VmCore.exUnicodeEncodeError) then
  begin
    Cps := TVmStr(O).Cps;
    SetLength(B, N - St);
    for I := St to N - 1 do
    begin
      Cp := Cps[I];
      if (Cp < $DC80) or (Cp > $DCFF) then
        raise VmCore.ErrExc(E);
      B[I - St + 1] := Chr(Cp - $DC00);
    end;
    R := VmCore.NewBytes(B);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(N)));
  end
  else if VmCore.IsInstance(E, VmCore.exUnicodeDecodeError) then
  begin
    B := TVmBytes(O).S;
    Consumed := 0;
    SetLength(Out, 4);
    while (Consumed < 4) and (Consumed < N - St) do
    begin
      if Ord(B[St + Consumed + 1]) < 128 then
        Break;
      Out[Consumed] := $DC00 + Ord(B[St + Consumed + 1]);
      Inc(Consumed);
    end;
    if Consumed = 0 then
      raise VmCore.ErrExc(E);
    T := VmCore.NewStr(PyStr.FromCodePoints(Copy(Out, 0, Consumed)));
    Result := VmCore.Tuple2(Ob(T), Ob(VmCore.NewInt(St + Consumed)));
  end
  else
    WrongExcType(E);
end;

procedure RegisterStdError(const RegName, FnName: string; Fn: TCallFn;
  const Doc: string);
var
  F: TRef;
begin
  F := VmCore.NewNative(FnName, Fn, mkOne, 1, 1, nil, nil);
  TVmNative(Ob(F)).Doc := Doc;
  VmCore.DictOf(CodecErrorRegistry).PutS(RegName, Ob(F));
end;

{ ---- the builtin search function and the CodecInfo it makes ---- }

function CodecInfoClass: TVmType;
var
  D: TRef;
begin
  if tyCodecInfo <> nil then
    Exit(tyCodecInfo);
  D := VmCore.NewDict;
  VmCore.DictOf(D).PutS('__module__', Ob(VmCore.NewStr('codecs')));
  CodecInfoRef := VmCore.MakeClass('CodecInfo',
    [VmCore.tyTuple], VmCore.DictOf(D));
  tyCodecInfo := TVmType(Ob(CodecInfoRef));
  Result := tyCodecInfo;
end;

{ encode(object, errors) of the registry; S is the codec name }
function CodecEncodeFlat(S: TVmObj; const A: TArgs): TRef;
var
  Name, Errors: string;
  C: Codecs.TCodec;
  B: TByteArray;
  InB: RawByteString;
  R: TRef;
begin
  VmCore.CheckPos('encode', A, 1, 2);
  Name := VmCore.SOf(S);
  if A.N < 2 then
    Errors := 'strict'
  else
  begin
    Errors := ErrorsArg('encode', A.Arg(1), 2);
    if Errors = '' then
      Errors := 'strict';
  end;
  C := Codecs.LookupCodec(Name);
  if C is Codecs.TTextTransformCodec then
  begin
    { encodings/rot_13.py: str.translate, which wants a str; a
      transform is a TTextCodec too, so it comes first here }
    if not VmCore.IsStr(A.Arg(0)) then
      raise VmCore.TypeErr('descriptor ''translate'' for ''str'' objects ' +
        'doesn''t apply to a ''' + Copy(A.Arg(0).Typ.Name, 1, 50) +
        ''' object');
    R := VmCore.NewStr(Codecs.TTextTransformCodec(C).Transform(
      VmCore.SOf(A.Arg(0))));
    Result := VmCore.Tuple2(Ob(R),
      Ob(VmCore.NewInt(TVmStr(A.Arg(0)).Len)));
  end
  else if C is Codecs.TTextCodec then
  begin
    if not VmCore.IsStr(A.Arg(0)) then
      BadArgument('encode', 'argument 1', 'str', A.Arg(0));
    try
      B := Codecs.TTextCodec(C).EncodeText(VmCore.SOf(A.Arg(0)), Errors);
    except
      on E: Codecs.ECodecsUnicodeEncodeError do
        raise EncodeErrorOf(E, A.Arg(0));
      on E: Codecs.ECodecsUnicodeError do
        raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
    end;
    R := VmCore.NewBytes(ToText(B));
    Result := VmCore.Tuple2(Ob(R),
      Ob(VmCore.NewInt(TVmStr(A.Arg(0)).Len)));
  end
  else if C is Codecs.TBytesCodec then
  begin
    InB := DataArg('encode', A.Arg(0));
    try
      B := Codecs.CodecEncodeBytes(ToBytes(InB), Name, Errors);
    except
      on E: Codecs.ECodecsError do
        raise VmCore.ValueErr(E.Message);
    end;
    R := VmCore.NewBytes(ToText(B));
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(Length(InB))));
  end
  else
    raise VmCore.TypeErr('codec must be a text or bytes codec');
end;

{ decode(object, errors) of the registry; S is the codec name }
function CodecDecodeFlat(S: TVmObj; const A: TArgs): TRef;
var
  Name, Errors: string;
  C: Codecs.TCodec;
  InB: RawByteString;
  T: string;
  B: TByteArray;
  R: TRef;
begin
  VmCore.CheckPos('decode', A, 1, 2);
  Name := VmCore.SOf(S);
  if A.N < 2 then
    Errors := 'strict'
  else
  begin
    Errors := ErrorsArg('decode', A.Arg(1), 2);
    if Errors = '' then
      Errors := 'strict';
  end;
  C := Codecs.LookupCodec(Name);
  if C is Codecs.TTextTransformCodec then
  begin
    { encodings/rot_13.py: str.translate, which wants a str; a
      transform is a TTextCodec too, so it comes first here }
    if not VmCore.IsStr(A.Arg(0)) then
      raise VmCore.TypeErr('descriptor ''translate'' for ''str'' objects ' +
        'doesn''t apply to a ''' + Copy(A.Arg(0).Typ.Name, 1, 50) +
        ''' object');
    R := VmCore.NewStr(Codecs.TTextTransformCodec(C).Transform(
      VmCore.SOf(A.Arg(0))));
    Result := VmCore.Tuple2(Ob(R),
      Ob(VmCore.NewInt(TVmStr(A.Arg(0)).Len)));
  end
  else if C is Codecs.TTextCodec then
  begin
    InB := DataArg('decode', A.Arg(0));
    try
      T := Codecs.TTextCodec(C).DecodeBytes(ToBytes(InB),
        Errors);
    except
      on E: Codecs.ECodecsUnicodeDecodeError do
        raise DecodeErrorOf(E, InB);
      on E: Codecs.ECodecsUnicodeError do
        raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
    end;
    R := VmCore.NewStr(T);
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(Length(InB))));
  end
  else if C is Codecs.TBytesCodec then
  begin
    InB := DataArg('decode', A.Arg(0));
    try
      B := Codecs.CodecDecodeToBytes(ToBytes(InB), Name,
        Errors);
    except
      on E: Codecs.ECodecsError do
        raise VmCore.ValueErr(E.Message);
    end;
    R := VmCore.NewBytes(ToText(B));
    Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(Length(InB))));
  end
  else
    raise VmCore.TypeErr('codec must be a text or bytes codec');
end;

function MakeCodecInfo(const Name: string; C: Codecs.TCodec): TRef;
var
  Enc, Dec, Info, N: TRef;
  Items: TRefs;
  IsText: Boolean;
  Canon: string;
begin
  { a transform is a TTextCodec of the Codecs unit, but CPython's
    rot-13 carries _is_text_encoding=False }
  IsText := (C is Codecs.TTextCodec) and
    not (C is Codecs.TTextTransformCodec);
  { the canonical name of the codec, as its CodecInfo carries it }
  Canon := C.Name;
  Enc := VmCore.NewNative('encode', @CodecEncodeFlat, mkPos, 1, 2,
    Ob(VmCore.NewStr(Canon)), VmCore.Intern('encodings.' +
      Codecs.NormalizeEncodingName(Canon)));
  Dec := VmCore.NewNative('decode', @CodecDecodeFlat, mkPos, 1, 2,
    Ob(VmCore.NewStr(Canon)), VmCore.Intern('encodings.' +
      Codecs.NormalizeEncodingName(Canon)));
  { the tuple is (encode, decode, streamreader, streamwriter); the
    stream classes of the encodings package are not made here }
  SetLength(Items, 4);
  Items[0] := Enc;
  Items[1] := Dec;
  Items[2] := VmCore.None;
  Items[3] := VmCore.None;
  Info := VmCore.Call1(CodecInfoClass, Ob(VmCore.NewTuple(Items)));
  N := VmCore.NewStr(Canon);
  VmCore.SetAttrS(Ob(Info), 'name', Ob(N));
  VmCore.SetAttrS(Ob(Info), 'encode', Ob(Enc));
  VmCore.SetAttrS(Ob(Info), 'decode', Ob(Dec));
  if IsText then
  begin
    VmCore.SetAttrS(Ob(Info), 'incrementalencoder',
      Ob(IncEncoderClass(Canon)));
    VmCore.SetAttrS(Ob(Info), 'incrementaldecoder',
      Ob(IncDecoderClass(Canon)));
  end
  else
  begin
    VmCore.SetAttrS(Ob(Info), 'incrementalencoder', VmCore.NoneO);
    VmCore.SetAttrS(Ob(Info), 'incrementaldecoder', VmCore.NoneO);
  end;
  VmCore.SetAttrS(Ob(Info), 'streamreader', VmCore.NoneO);
  VmCore.SetAttrS(Ob(Info), 'streamwriter', VmCore.NoneO);
  VmCore.SetAttrS(Ob(Info), '_is_text_encoding',
    Ob(VmCore.NewBool(IsText)));
  Result := Info;
end;

{ encodings.search_function, over the codecs of the Codecs unit }
function BuiltinCodecSearch(S: TVmObj; const A: TArgs): TRef;
var
  Name: string;
  C: Codecs.TCodec;
begin
  Name := VmCore.SOf(A.Arg(0));
  try
    C := Codecs.LookupCodec(Name);
  except
    on Codecs.ECodecsLookupError do
      Exit(VmCore.None);
  end;
  Result := MakeCodecInfo(Name, C);
end;

procedure EnsureCodecs;
var
  F: TRef;
begin
  if CodecsReady then
    Exit;
  CodecSearchPath := VmCore.NewList;
  CodecSearchCache := VmCore.NewDict;
  CodecErrorRegistry := VmCore.NewDict;
  CodecsReady := True;
  { the codecs of the Codecs unit call the Python handlers through this }
  Codecs.ErrorHandlerHook := @PythonErrorHandler;
  RegisterStdError('strict', 'strict_errors', @ErrStrict,
    'Implements the ''strict'' error handling, which raises a ' +
    'UnicodeError on coding errors.');
  RegisterStdError('ignore', 'ignore_errors', @ErrIgnore,
    'Implements the ''ignore'' error handling, which ignores ' +
    'malformed data and continues.');
  RegisterStdError('replace', 'replace_errors', @ErrReplace,
    'Implements the ''replace'' error handling, which replaces ' +
    'malformed data with a replacement marker.');
  RegisterStdError('xmlcharrefreplace', 'xmlcharrefreplace_errors',
    @ErrXmlCharRefReplace,
    'Implements the ''xmlcharrefreplace'' error handling, which ' +
    'replaces an unencodable character with the appropriate XML ' +
    'character reference.');
  RegisterStdError('backslashreplace', 'backslashreplace_errors',
    @ErrBackslashReplace,
    'Implements the ''backslashreplace'' error handling, which ' +
    'replaces malformed data with a backslashed escape sequence.');
  RegisterStdError('namereplace', 'namereplace_errors', @ErrNameReplace,
    'Implements the ''namereplace'' error handling, which replaces ' +
    'an unencodable character with a \N{...} escape sequence.');
  RegisterStdError('surrogatepass', 'surrogatepass', @ErrSurrogatePass,
    '');
  RegisterStdError('surrogateescape', 'surrogateescape',
    @ErrSurrogateEscape, '');
  { the search function that the encodings package registers in
    CPython }
  F := VmCore.NewNative('search_function', @BuiltinCodecSearch, mkOne,
    1, 1, nil, VmCore.Intern('encodings'));
  VmCore.ListOfRef(CodecSearchPath).Append(Ob(F));
end;

{ ---- the errors that the Codecs unit raises, as Python exceptions ---- }

{ split "'<enc>' codec can't ... in position X: <reason>" }
procedure SplitCodecMsg(const Msg: string; out Enc, Reason: string);
var
  P, Q: Integer;
begin
  P := Pos('''', Msg);
  Q := Pos('''', Copy(Msg, P + 1, MaxInt)) + P;
  Enc := Copy(Msg, P + 1, Q - P - 1);
  P := Pos('in position ', Msg);
  if P = 0 then
    P := 1;
  Inc(P, Length('in position '));
  Q := P;
  while (Q <= Length(Msg)) and (Msg[Q] <> ':') do
    Inc(Q);
  Reason := Copy(Msg, Q + 2, MaxInt);
end;

{ the UnicodeDecodeError that a Codecs decode error stands for }
function DecodeErrorOf(E: Codecs.ECodecsUnicodeDecodeError;
  const B: RawByteString): EVmError;
var
  Enc, Reason: string;
  Refs: TRefs;
  R: TRef;
begin
  SplitCodecMsg(E.Message, Enc, Reason);
  SetLength(Refs, 5);
  Refs[0] := VmCore.NewStr(Enc);
  Refs[1] := VmCore.NewBytes(B);
  Refs[2] := VmCore.NewInt(E.StartPos);
  Refs[3] := VmCore.NewInt(E.EndPos);
  Refs[4] := VmCore.NewStr(Reason);
  R := VmCore.CallRefs(VmCore.exUnicodeDecodeError, Refs);
  Result := VmCore.ErrExc(Ob(R));
end;

{ the UnicodeEncodeError that a Codecs encode error stands for }
function EncodeErrorOf(E: Codecs.ECodecsUnicodeEncodeError;
  S: TVmObj): EVmError;
var
  Enc, Reason: string;
  P, Q: Integer;
  St, Fi: Int64;
  Refs: TRefs;
  R: TRef;
begin
  SplitCodecMsg(E.Message, Enc, Reason);
  P := Pos('in position ', E.Message);
  if P = 0 then
    P := 1;
  Inc(P, Length('in position '));
  Q := P;
  while (Q <= Length(E.Message)) and (E.Message[Q] in ['0'..'9']) do
    Inc(Q);
  St := StrToInt64(Copy(E.Message, P, Q - P));
  if (Q <= Length(E.Message)) and (E.Message[Q] = '-') then
  begin
    P := Q + 1;
    Q := P;
    while (Q <= Length(E.Message)) and (E.Message[Q] in ['0'..'9']) do
      Inc(Q);
    Fi := StrToInt64(Copy(E.Message, P, Q - P)) + 1;
  end
  else
    Fi := St + 1;
  SetLength(Refs, 5);
  Refs[0] := VmCore.NewStr(Enc);
  Refs[1] := S;
  Refs[2] := VmCore.NewInt(St);
  Refs[3] := VmCore.NewInt(Fi);
  Refs[4] := VmCore.NewStr(Reason);
  R := VmCore.CallRefs(VmCore.exUnicodeEncodeError, Refs);
  Result := VmCore.ErrExc(Ob(R));
end;

{ ---- the incremental encoder and decoder classes ---- }

function IncNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := VmCore.Alloc(T);
  Ob(Result).Track;
end;

{ the errors of an incremental codec, as a Pascal string }
function IncErrors(C: TVmIncCodec): string;
begin
  if (C.Errors = nil) or (Ob(C.Errors) = VmCore.NoneO) then
    Exit('strict');
  if not VmCore.IsStr(Ob(C.Errors)) then
    raise VmCore.TypeErr('errors must be str, not ' +
      Ob(C.Errors).Typ.Name);
  Result := VmCore.SOf(Ob(C.Errors));
end;

{ the codec name of an incremental class, out of its type name }
function IncNameOf(T: TVmType): string;
var
  P, Q: Integer;
begin
  P := Pos('encodings.', T.Name) + Length('encodings.');
  Q := LastDelimiter('.', T.Name);
  Result := Copy(T.Name, P, Q - P);
end;

procedure IncInitCommon(S: TVmObj; const A: TArgs; IsDecoder: Boolean);
var
  P: TObjs;
  C: TVmIncCodec;
  E: TRef;
begin
  P := VmCore.ParseKw('IncrementalDecoder', A, ['errors'], 0);
  C := TVmIncCodec(S);
  C.Name := IncNameOf(S.Typ);
  if P[0] = nil then
  begin
    E := VmCore.NewStr('strict');
    C.Errors := E;
  end
  else
    C.Errors := P[0];
  if IsDecoder then
  begin
    C.Dec := Codecs.GetIncrementalDecoder(C.Name, IncErrors(C));
    if C.Dec = nil then
      raise VmCore.TypeErr('no incremental decoder for ' + C.Name);
  end
  else
  begin
    C.Enc := Codecs.GetIncrementalEncoder(C.Name, IncErrors(C));
    if C.Enc = nil then
      raise VmCore.TypeErr('no incremental encoder for ' + C.Name);
  end;
end;

procedure IncDecodeInit(S: TVmObj; const A: TArgs);
begin
  IncInitCommon(S, A, True);
end;

procedure IncEncodeInit(S: TVmObj; const A: TArgs);
begin
  IncInitCommon(S, A, False);
end;

function IncDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  C: TVmIncCodec;
  B: RawByteString;
  Final: Boolean;
  T: string;
begin
  P := VmCore.ParseKw('decode', A, ['input', 'final'], 1);
  C := TVmIncCodec(S);
  B := DataArg('decode', P[0]);
  Final := False;
  if P[1] <> nil then
    Final := VmCore.Truth(P[1]);
  try
    T := C.Dec.Decode(ToBytes(B), Final);
  except
    on E: Codecs.ECodecsUnicodeDecodeError do
      raise DecodeErrorOf(E, B);
    on E: Codecs.ECodecsUnicodeError do
      raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
  end;
  Result := VmCore.NewStr(T);
end;

function IncEncodeM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  C: TVmIncCodec;
  Final: Boolean;
  B: TByteArray;
begin
  P := VmCore.ParseKw('encode', A, ['input', 'final'], 1);
  C := TVmIncCodec(S);
  if not VmCore.IsStr(P[0]) then
    BadArgument('encode', 'argument 1', 'str', P[0]);
  Final := False;
  if P[1] <> nil then
    Final := VmCore.Truth(P[1]);
  try
    B := C.Enc.Encode(VmCore.SOf(P[0]), Final);
  except
    on E: Codecs.ECodecsUnicodeEncodeError do
      raise EncodeErrorOf(E, P[0]);
    on E: Codecs.ECodecsUnicodeError do
      raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
  end;
  Result := VmCore.NewBytes(ToText(B));
end;

function IncResetM(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmIncCodec;
begin
  C := TVmIncCodec(S);
  if C.Dec <> nil then
    C.Dec.Reset
  else
    C.Enc.Reset;
  Result := VmCore.None;
end;

function IncGetStateM(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmIncCodec;
  B: TByteArray;
  Flags: Int64;
  R: TRef;
begin
  C := TVmIncCodec(S);
  if C.Dec <> nil then
  begin
    B := C.Dec.GetState;
    Flags := C.Dec.GetStateFlags;
  end
  else
  begin
    B := C.Enc.GetState;
    Flags := C.Enc.GetStateFlags;
  end;
  R := VmCore.NewBytes(ToText(B));
  Result := VmCore.Tuple2(Ob(R), Ob(VmCore.NewInt(Flags)));
end;

function IncSetStateM(S: TVmObj; const A: TArgs): TRef;
var
  C: TVmIncCodec;
  T: TVmTuple;
  B: RawByteString;
  Flags: Int64;
begin
  VmCore.CheckPos('setstate', A, 1, 1);
  C := TVmIncCodec(S);
  { textio.c calls encoder.setstate(0) with an integer, as
    codecs.IncrementalEncoder.setstate does }
  if not VmCore.IsTuple(A.Arg(0)) then
  begin
    if C.Enc = nil then
      raise VmCore.TypeErr('state argument must be a tuple');
    C.Enc.SetStateFlags(VmCore.IndexInt(A.Arg(0)));
    Exit(VmCore.None);
  end;
  T := VmCore.TupleOf(A.Arg(0));
  if T.Count <> 2 then
    raise VmCore.TypeErr('state argument must be a tuple');
  B := DataArg('setstate', T.Item(0));
  Flags := VmCore.IntVal(T.Item(1));
  if C.Dec <> nil then
  begin
    C.Dec.SetState(ToBytes(B));
    C.Dec.SetStateFlags(Flags);
  end
  else
  begin
    C.Enc.SetState(ToBytes(B));
    C.Enc.SetStateFlags(Flags);
  end;
  Result := VmCore.None;
end;

{ the class of the incremental decoder or encoder of the codec Name,
  made once }
function IncClass(const Name: string; IsDecoder: Boolean): TVmType;
var
  I: Integer;
  T: TVmType;
  ClsName: string;
begin
  for I := 0 to High(IncNames) do
    if IncNames[I] = Name then
      if IsDecoder then
      begin
        if IncDecoders[I] <> nil then
          Exit(IncDecoders[I]);
      end
      else if IncEncoders[I] <> nil then
        Exit(IncEncoders[I]);
  if IsDecoder then
    ClsName := 'encodings.' + Name + '.IncrementalDecoder'
  else
    ClsName := 'encodings.' + Name + '.IncrementalEncoder';
  T := VmCore.NewStatic(ClsName, nil, TVmIncCodec, [tfBase]);
  T.S[sNew] := @IncNew;
  if IsDecoder then
    T.S[sInit] := @IncDecodeInit
  else
    T.S[sInit] := @IncEncodeInit;
  if IsDecoder then
    VmCore.AddMethod(T, 'decode', @IncDecodeM, mkAny)
  else
    VmCore.AddMethod(T, 'encode', @IncEncodeM, mkAny);
  VmCore.AddMethod(T, 'getstate', @IncGetStateM, mkNoArgs);
  VmCore.AddMethod(T, 'setstate', @IncSetStateM, mkOne);
  VmCore.AddMethod(T, 'reset', @IncResetM, mkNoArgs);
  VmCore.ReadyType(T);
  SetLength(IncNames, Length(IncNames) + 1);
  SetLength(IncEncoders, Length(IncNames));
  SetLength(IncDecoders, Length(IncNames));
  IncNames[High(IncNames)] := Name;
  if IsDecoder then
    IncDecoders[High(IncNames)] := T
  else
    IncEncoders[High(IncNames)] := T;
  Result := T;
end;

function IncDecoderClass(const Name: string): TVmType;
begin
  Result := IncClass(Name, True);
end;

function IncEncoderClass(const Name: string): TVmType;
begin
  Result := IncClass(Name, False);
end;

{ ---- the module functions of _codecsmodule.c ---- }

function CodecsRegister(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('register', A, 1, 1);
  EnsureCodecs;
  if not VmCore.Callable(A.Arg(0)) then
    raise VmCore.TypeErr('argument must be callable');
  VmCore.ListOfRef(CodecSearchPath).Append(A.Arg(0));
  Result := VmCore.None;
end;

function CodecsUnregister(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  I: Integer;
begin
  VmCore.CheckPos('unregister', A, 1, 1);
  EnsureCodecs;
  L := VmCore.ListOfRef(CodecSearchPath);
  for I := 0 to L.Count - 1 do
    if L.Item(I) = A.Arg(0) then
    begin
      VmCore.DictOf(CodecSearchCache).Clear;
      L.Delete(I, 1);
      Break;
    end;
  Result := VmCore.None;
end;

function CodecsLookupM(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('lookup', A, 1, 1);
  if not VmCore.IsStr(A.Arg(0)) then
    BadArgument('lookup', 'argument', 'str', A.Arg(0));
  Result := CodecLookup(VmCore.SOf(A.Arg(0)));
end;

{ PyCodec_Encode and PyCodec_Decode of Python/codecs.c; HasErrors says
  whether the errors argument was given, and so whether the encoder
  is called with one or with two arguments }
function CodecEncodeCall(Obj: TVmObj; const Encoding, Errors: string;
  Index: Integer; HasErrors: Boolean): TRef;
var
  Info, Fn, Args, R: TRef;
  Refs: TRefs;
begin
  Info := CodecLookup(Encoding);
  Fn := VmCore.TupleOf(Info).A[Index];
  if HasErrors then
  begin
    SetLength(Refs, 2);
    Refs[0] := Obj;
    Refs[1] := VmCore.NewStr(Errors);
  end
  else
  begin
    SetLength(Refs, 1);
    Refs[0] := Obj;
  end;
  Args := VmCore.NewTuple(Refs);
  R := VmCore.CallEx(Ob(Fn), Ob(Args), nil);
  if not VmCore.IsTuple(Ob(R)) or (VmCore.TupleOf(R).Count <> 2) then
    if Index = 0 then
      raise VmCore.TypeErr('encoder must return a tuple (object, integer)')
    else
      raise VmCore.TypeErr('decoder must return a tuple (object,integer)');
  Result := VmCore.TupleOf(R).A[0];
end;

function CodecsEncodeM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Enc, Err: string;
  HasErr: Boolean;
begin
  P := VmCore.ParseKw('encode', A, ['obj', 'encoding', 'errors'], 1);
  if P[1] = nil then
    Enc := 'utf-8'
  else
  begin
    if not VmCore.IsStr(P[1]) then
      BadArgument('encode', 'argument ''encoding''', 'str', P[1]);
    Enc := VmCore.SOf(P[1]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  HasErr := P[2] <> nil;
  Err := 'strict';
  if HasErr then
  begin
    if not VmCore.IsStr(P[2]) then
      BadArgument('encode', 'argument ''errors''', 'str', P[2]);
    Err := VmCore.SOf(P[2]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  Result := CodecEncodeCall(P[0], Enc, Err, 0, HasErr);
end;

function CodecsDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Enc, Err: string;
  HasErr: Boolean;
begin
  P := VmCore.ParseKw('decode', A, ['obj', 'encoding', 'errors'], 1);
  if P[1] = nil then
    Enc := 'utf-8'
  else
  begin
    if not VmCore.IsStr(P[1]) then
      BadArgument('decode', 'argument ''encoding''', 'str', P[1]);
    Enc := VmCore.SOf(P[1]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  HasErr := P[2] <> nil;
  Err := 'strict';
  if HasErr then
  begin
    if not VmCore.IsStr(P[2]) then
      BadArgument('decode', 'argument ''errors''', 'str', P[2]);
    Err := VmCore.SOf(P[2]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  Result := CodecEncodeCall(P[0], Enc, Err, 1, HasErr);
end;

function CodecsRegisterErrorM(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('register_error', A, 2, 2);
  EnsureCodecs;
  if not VmCore.IsStr(A.Arg(0)) then
    BadArgument('register_error', 'argument', 'str', A.Arg(0));
  if not VmCore.Callable(A.Arg(1)) then
    raise VmCore.TypeErr('handler must be callable');
  VmCore.DictOf(CodecErrorRegistry).Put(A.Arg(0), A.Arg(1));
  Result := VmCore.None;
end;

function CodecsLookupErrorM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmObj;
  Name: string;
begin
  VmCore.CheckPos('lookup_error', A, 1, 1);
  EnsureCodecs;
  if not VmCore.IsStr(A.Arg(0)) then
    BadArgument('lookup_error', 'argument', 'str', A.Arg(0));
  Name := VmCore.SOf(A.Arg(0));
  R := VmCore.DictOf(CodecErrorRegistry).GetS(Name);
  if R = nil then
    raise VmCore.ErrOf(VmCore.exLookupError,
      'unknown error handler name ''' + Copy(Name, 1, 400) + '''');
  Result := R;
end;

{ ---- the builtin codecs of _codecsmodule.c ---- }

{ codec_tuple: (decoded, len) }
function CodecTuple(Decoded: TRef; Len: Int64): TRef;
var
  N: TRef;
begin
  N := VmCore.NewInt(Len);
  Result := VmCore.Tuple2(Ob(Decoded), Ob(N));
end;

function CodecsEscapeEncodeM(S: TVmObj; const A: TArgs): TRef;
var
  B, Out: RawByteString;
  I: Integer;
  C: Char;
  R: TRef;
begin
  VmCore.CheckPos('escape_encode', A, 1, 2);
  ErrorsArg('escape_encode', ArgOpt(A, 1), 2);
  if not VmCore.IsBytes(A.Arg(0)) then
    BadArgument('escape_encode', 'argument 1', 'bytes', A.Arg(0));
  B := TVmBytes(A.Arg(0)).S;
  if Length(B) > High(Integer) div 4 then
    raise VmCore.OverflowErr('string is too large to encode');
  Out := '';
  for I := 1 to Length(B) do
  begin
    C := B[I];
    case C of
      '''', '\': Out := Out + '\' + C;
      #9: Out := Out + '\t';
      #10: Out := Out + '\n';
      #13: Out := Out + '\r';
      else
        if (C < ' ') or (C >= #127) then
          Out := Out + '\x' + HexDigits[(Ord(C) shr 4) + 1] +
            HexDigits[(Ord(C) and 15) + 1]
        else
          Out := Out + C;
    end;
  end;
  R := VmCore.NewBytes(Out);
  Result := CodecTuple(R, Length(B));
end;

{ _PyBytes_DecodeEscape2 of bytesobject.c; Invalid is the first
  invalid escape, -1 when there is none }
function DecodeEscape(const B: RawByteString; const Errors: string;
  out Invalid: Integer): RawByteString;
var
  I, N: Integer;
  C, D1, D2: Integer;
begin
  Result := '';
  Invalid := -1;
  I := 1;
  N := Length(B);
  while I <= N do
  begin
    if B[I] <> '\' then
    begin
      Result := Result + B[I];
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > N then
      raise VmCore.ValueErr('Trailing \ in string');
    C := Ord(B[I]);
    Inc(I);
    case C of
      10: ;
      Ord('\'): Result := Result + '\';
      Ord(''''): Result := Result + '''';
      Ord('"'): Result := Result + '"';
      Ord('b'): Result := Result + #8;
      Ord('f'): Result := Result + #12;
      Ord('t'): Result := Result + #9;
      Ord('n'): Result := Result + #10;
      Ord('r'): Result := Result + #13;
      Ord('v'): Result := Result + #11;
      Ord('a'): Result := Result + #7;
      Ord('0')..Ord('7'):
        begin
          D1 := C - Ord('0');
          if (I <= N) and (B[I] in ['0'..'7']) then
          begin
            D1 := (D1 shl 3) + Ord(B[I]) - Ord('0');
            Inc(I);
            if (I <= N) and (B[I] in ['0'..'7']) then
            begin
              D1 := (D1 shl 3) + Ord(B[I]) - Ord('0');
              Inc(I);
            end;
          end;
          if (D1 > 255) and (Invalid = -1) then
            Invalid := D1;
          Result := Result + Chr(D1 and 255);
        end;
      Ord('x'):
        begin
          if I + 1 <= N then
          begin
            D1 := Pos(B[I], HexDigits) - 1;
            D2 := Pos(B[I + 1], HexDigits) - 1;
            if (D1 >= 0) and (D1 < 16) and (D2 >= 0) and (D2 < 16) then
            begin
              Result := Result + Chr((D1 shl 4) + D2);
              Inc(I, 2);
              Continue;
            end;
          end;
          if (Errors = '') or (Errors = 'strict') then
            raise VmCore.ValueErr(Format('invalid \x escape at position %d',
              [I - 3]));
          if Errors = 'replace' then
            Result := Result + '?'
          else if Errors <> 'ignore' then
            raise VmCore.ValueErr('decoding error; unknown error ' +
              'handling code: ' + Copy(Errors, 1, 400));
          if (I <= N) and (Pos(B[I], HexDigits) > 0) then
            Inc(I);
        end;
      else
        if Invalid = -1 then
          Invalid := C;
        Result := Result + '\' + B[I - 1];
    end;
  end;
end;

function CodecsEscapeDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  B, Out: RawByteString;
  Errors: string;
  Invalid: Integer;
  R: TRef;
begin
  VmCore.CheckPos('escape_decode', A, 1, 2);
  B := DataArg('escape_decode', A.Arg(0));
  Errors := ErrorsArg('escape_decode', ArgOpt(A, 1), 2);
  Out := DecodeEscape(B, Errors, Invalid);
  if (Invalid > 255) and (VmTypes.WarnHook <> nil) then
    VmTypes.WarnHook(VmCore.exDeprecationWarning,
      Format('invalid octal escape sequence ''\%o''', [Invalid]))
  else if (Invalid >= 0) and (VmTypes.WarnHook <> nil) then
    VmTypes.WarnHook(VmCore.exDeprecationWarning,
      'invalid escape sequence ''\' + Chr(Invalid) + '''');
  R := VmCore.NewBytes(Out);
  Result := CodecTuple(R, Length(B));
end;

{ the stateful decode functions: utf_7, utf_8, utf_16*, utf_32*,
  unicode_escape, raw_unicode_escape; the consumed count is what the
  incremental decoder leaves over }
function StatefulDecode(const Fn, Enc: string; const A: TArgs;
  Min, Max: Integer): TRef;
var
  B: RawByteString;
  Errors: string;
  Final: Boolean;
  Dec: Codecs.TIncrementalDecoder;
  T: string;
  Left: TByteArray;
  R: TRef;
begin
  VmCore.CheckPos(Fn, A, Min, Max);
  B := DataArg(Fn, A.Arg(0));
  Errors := ErrorsArg(Fn, ArgOpt(A, 1), 2);
  if Errors = '' then
    Errors := 'strict';
  Final := False;
  if A.N >= 3 then
    Final := VmCore.Truth(A.Arg(2));
  Dec := Codecs.GetIncrementalDecoder(Enc, Errors);
  if Dec = nil then
    raise VmCore.ErrOf(VmCore.exLookupError, 'unknown encoding: ' + Enc);
  try
    T := Dec.Decode(ToBytes(B), Final);
  except
    on E: Codecs.ECodecsUnicodeDecodeError do
      raise DecodeErrorOf(E, B);
    on E: Codecs.ECodecsUnicodeError do
      raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
  end;
  Left := Dec.GetState;
  R := VmCore.NewStr(T);
  Result := CodecTuple(R, Length(B) - Length(Left));
end;

function CodecsUtf7DecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_7_decode', 'utf-7', A, 1, 3);
end;

function CodecsUtf8DecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_8_decode', 'utf-8', A, 1, 3);
end;

function CodecsUtf16DecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_16_decode', 'utf-16', A, 1, 3);
end;

function CodecsUtf16LeDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_16_le_decode', 'utf-16-le', A, 1, 3);
end;

function CodecsUtf16BeDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_16_be_decode', 'utf-16-be', A, 1, 3);
end;

function CodecsUtf32DecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_32_decode', 'utf-32', A, 1, 3);
end;

function CodecsUtf32LeDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_32_le_decode', 'utf-32-le', A, 1, 3);
end;

function CodecsUtf32BeDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('utf_32_be_decode', 'utf-32-be', A, 1, 3);
end;

function CodecsUniEscDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('unicode_escape_decode', 'unicode_escape',
    A, 1, 3);
end;

function CodecsRawUniEscDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := StatefulDecode('raw_unicode_escape_decode',
    'raw_unicode_escape', A, 1, 3);
end;

{ the ex decode functions also give the byteorder; it is the one that
  was asked for, where the C code gives the one in effect at the end }
function ExDecode(const Fn, Enc: string; const A: TArgs;
  ByteOrder: Integer): TRef;
var
  R: TRef;
  T: TVmTuple;
  Refs: TRefs;
begin
  R := StatefulDecode(Fn, Enc, A, 1, 4);
  T := VmCore.TupleOf(R);
  SetLength(Refs, 3);
  Refs[0] := T.A[0];
  Refs[1] := T.A[1];
  Refs[2] := VmCore.NewInt(ByteOrder);
  Result := VmCore.NewTuple(Refs);
end;

function CodecsUtf16ExDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  Bo: Integer;
begin
  VmCore.CheckPos('utf_16_ex_decode', A, 1, 4);
  Bo := 0;
  if A.N >= 3 then
    Bo := VmCore.IndexInt(A.Arg(2));
  if Bo = -1 then
    Result := ExDecode('utf_16_ex_decode', 'utf-16-le', A, -1)
  else if Bo = 1 then
    Result := ExDecode('utf_16_ex_decode', 'utf-16-be', A, 1)
  else
    Result := ExDecode('utf_16_ex_decode', 'utf-16', A, 0);
end;

function CodecsUtf32ExDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  Bo: Integer;
begin
  VmCore.CheckPos('utf_32_ex_decode', A, 1, 4);
  Bo := 0;
  if A.N >= 3 then
    Bo := VmCore.IndexInt(A.Arg(2));
  if Bo = -1 then
    Result := ExDecode('utf_32_ex_decode', 'utf-32-le', A, -1)
  else if Bo = 1 then
    Result := ExDecode('utf_32_ex_decode', 'utf-32-be', A, 1)
  else
    Result := ExDecode('utf_32_ex_decode', 'utf-32', A, 0);
end;

{ the simple decode functions: latin_1 and ascii }
function SimpleDecode(const Fn, Enc: string; const A: TArgs;
  Min, Max: Integer): TRef;
var
  B: RawByteString;
  Errors: string;
  R: TRef;
begin
  VmCore.CheckPos(Fn, A, Min, Max);
  B := DataArg(Fn, A.Arg(0));
  Errors := ErrorsArg(Fn, ArgOpt(A, 1), 2);
  if Errors = '' then
    Errors := 'strict';
  R := VmText.DecodeBytes(B, Enc, Errors);
  Result := CodecTuple(R, Length(B));
end;

function CodecsLatin1DecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleDecode('latin_1_decode', 'latin-1', A, 1, 2);
end;

function CodecsAsciiDecodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleDecode('ascii_decode', 'ascii', A, 1, 2);
end;

{ the encode functions }
function SimpleEncode(const Fn, Enc: string; const A: TArgs;
  Min, Max: Integer): TRef;
var
  Errors: string;
  R: TRef;
begin
  VmCore.CheckPos(Fn, A, Min, Max);
  if not VmCore.IsStr(A.Arg(0)) then
    BadArgument(Fn, 'argument 1', 'str', A.Arg(0));
  Errors := ErrorsArg(Fn, ArgOpt(A, 1), 2);
  if Errors = '' then
    Errors := 'strict';
  R := VmText.EncodeStr(A.Arg(0), Enc, Errors);
  Result := CodecTuple(R, TVmStr(A.Arg(0)).Len);
end;

function CodecsUtf7EncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('utf_7_encode', 'utf-7', A, 1, 2);
end;

function CodecsUtf8EncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('utf_8_encode', 'utf-8', A, 1, 2);
end;

function CodecsUtf16EncodeM(S: TVmObj; const A: TArgs): TRef;
var
  Bo: Integer;
begin
  VmCore.CheckPos('utf_16_encode', A, 1, 3);
  Bo := 0;
  if A.N >= 3 then
    Bo := VmCore.IndexInt(A.Arg(2));
  if Bo = -1 then
    Result := SimpleEncode('utf_16_encode', 'utf-16-le', A, 1, 2)
  else if Bo = 1 then
    Result := SimpleEncode('utf_16_encode', 'utf-16-be', A, 1, 2)
  else
    Result := SimpleEncode('utf_16_encode', 'utf-16', A, 1, 2);
end;

function CodecsUtf16LeEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('utf_16_le_encode', 'utf-16-le', A, 1, 2);
end;

function CodecsUtf16BeEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('utf_16_be_encode', 'utf-16-be', A, 1, 2);
end;

function CodecsUtf32EncodeM(S: TVmObj; const A: TArgs): TRef;
var
  Bo: Integer;
begin
  VmCore.CheckPos('utf_32_encode', A, 1, 3);
  Bo := 0;
  if A.N >= 3 then
    Bo := VmCore.IndexInt(A.Arg(2));
  if Bo = -1 then
    Result := SimpleEncode('utf_32_encode', 'utf-32-le', A, 1, 2)
  else if Bo = 1 then
    Result := SimpleEncode('utf_32_encode', 'utf-32-be', A, 1, 2)
  else
    Result := SimpleEncode('utf_32_encode', 'utf-32', A, 1, 2);
end;

function CodecsUtf32LeEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('utf_32_le_encode', 'utf-32-le', A, 1, 2);
end;

function CodecsUtf32BeEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('utf_32_be_encode', 'utf-32-be', A, 1, 2);
end;

function CodecsUniEscEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('unicode_escape_encode', 'unicode_escape',
    A, 1, 2);
end;

function CodecsRawUniEscEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('raw_unicode_escape_encode',
    'raw_unicode_escape', A, 1, 2);
end;

function CodecsLatin1EncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('latin_1_encode', 'latin-1', A, 1, 2);
end;

function CodecsAsciiEncodeM(S: TVmObj; const A: TArgs): TRef;
begin
  Result := SimpleEncode('ascii_encode', 'ascii', A, 1, 2);
end;

function CodecsReadbufferEncodeM(S: TVmObj; const A: TArgs): TRef;
var
  B: RawByteString;
  R: TRef;
begin
  VmCore.CheckPos('readbuffer_encode', A, 1, 2);
  ErrorsArg('readbuffer_encode', ArgOpt(A, 1), 2);
  B := DataArg('readbuffer_encode', A.Arg(0));
  R := VmCore.NewBytes(B);
  Result := CodecTuple(R, Length(B));
end;

{ ---- charmap, with its mapping argument ---- }

{ the mapping of a charmap call: nil for None, else the dict }
function MappingDict(O: TVmObj): TVmDict;
begin
  if (O = nil) or (O = VmCore.NoneO) then
    Exit(nil);
  if O is TVmEncodingMap then
    Exit(VmCore.DictOf(TVmEncodingMap(O).Map));
  if VmCore.IsDict(O) then
    Exit(VmCore.DictOf(O));
  raise VmCore.TypeErr('charmap mapping must be a dict, not ' +
    O.Typ.Name);
end;

{ call the error handler that Errors names with the exception Exc }
function CallErrHandler(const Errors: string; Exc: TRef): TRef;
var
  H: TVmObj;
begin
  EnsureCodecs;
  H := VmCore.DictOf(CodecErrorRegistry).GetS(Errors);
  if H = nil then
    raise VmCore.ErrOf(VmCore.exLookupError,
      'unknown error handler name ''' + Copy(Errors, 1, 400) + '''');
  Result := VmCore.Call1(H, Ob(Exc));
end;

{ ErrorHandlerHook of the Codecs unit: call the error handler that
  Name names, a Python callable of the registry, with the UnicodeError
  that the data of Info describes; False when the name is not there }
function PythonErrorHandler(const Name: string;
  const Info: Codecs.TUnicodeErrorInfo;
  out Res: Codecs.TErrorHandlerResult): Boolean;
var
  H: TVmObj;
  Exc, R: TRef;
  Refs: TRefs;
  T: TVmTuple;
  O, P: TVmObj;
begin
  EnsureCodecs;
  H := VmCore.DictOf(CodecErrorRegistry).GetS(Name);
  if H = nil then
    Exit(False);
  SetLength(Refs, 5);
  Refs[0] := VmCore.NewStr(Info.Encoding);
  if Info.IsDecode then
    Refs[1] := VmCore.NewBytes(ToText(Info.InputBytes))
  else
    Refs[1] := VmCore.NewStr(Info.InputText);
  Refs[2] := VmCore.NewInt(Info.StartPos);
  Refs[3] := VmCore.NewInt(Info.EndPos);
  Refs[4] := VmCore.NewStr(Info.Reason);
  if Info.IsDecode then
    Exc := VmCore.CallRefs(VmCore.exUnicodeDecodeError, Refs)
  else
    Exc := VmCore.CallRefs(VmCore.exUnicodeEncodeError, Refs);
  R := VmCore.Call1(H, Ob(Exc));
  { unicodeobject.c parses the result with "Un;" or "On;" }
  O := Ob(R);
  if not VmCore.IsTuple(O) then
    if Info.IsDecode then
      raise VmCore.TypeErr('decoding error handler must return ' +
        '(str, int) tuple')
    else
      raise VmCore.TypeErr('encoding error handler must return ' +
        '(str/bytes, int) tuple');
  T := VmCore.TupleOf(O);
  if T.Count <> 2 then
    if Info.IsDecode then
      raise VmCore.TypeErr('decoding error handler must return ' +
        '(str, int) tuple')
    else
      raise VmCore.TypeErr('encoding error handler must return ' +
        '(str/bytes, int) tuple');
  P := T.Item(0);
  Res.ReplacementText := '';
  Res.ReplacementBytes := nil;
  if Info.IsDecode then
  begin
    if not VmCore.IsStr(P) then
      raise VmCore.TypeErr('decoding error handler must return ' +
        '(str, int) tuple');
    Res.ReplacementText := VmCore.SOf(P);
  end
  else if VmCore.IsStr(P) then
    Res.ReplacementText := VmCore.SOf(P)
  else if VmCore.IsBytes(P) then
    Res.ReplacementBytes := ToBytes(TVmBytes(P).S)
  else
    raise VmCore.TypeErr('encoding error handler must return ' +
      '(str/bytes, int) tuple');
  P := T.Item(1);
  if not VmCore.IsInt(P) then
    raise VmCore.TypeErr('''' + Copy(P.Typ.Name, 1, 50) +
      ''' object cannot be interpreted as an integer');
  Res.NewPosition := VmCore.IntVal(P);
  Result := True;
end;

function MakeDecodeExc(const B: RawByteString; St, En: Int64;
  const Reason: string): TRef;
var
  Refs: TRefs;
begin
  SetLength(Refs, 5);
  Refs[0] := VmCore.NewStr('charmap');
  Refs[1] := VmCore.NewBytes(B);
  Refs[2] := VmCore.NewInt(St);
  Refs[3] := VmCore.NewInt(En);
  Refs[4] := VmCore.NewStr(Reason);
  Result := VmCore.CallRefs(VmCore.exUnicodeDecodeError, Refs);
end;

function MakeEncodeExc(S: TVmObj; St, En: Int64;
  const Reason: string): TRef;
var
  Refs: TRefs;
begin
  SetLength(Refs, 5);
  Refs[0] := VmCore.NewStr('charmap');
  Refs[1] := S;
  Refs[2] := VmCore.NewInt(St);
  Refs[3] := VmCore.NewInt(En);
  Refs[4] := VmCore.NewStr(Reason);
  Result := VmCore.CallRefs(VmCore.exUnicodeEncodeError, Refs);
end;

{ PyUnicode_DecodeCharmap of unicodeobject.c }
function CodecsCharmapDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  B: RawByteString;
  Errors: string;
  Map: TVmDict;
  I: Integer;
  V: TVmObj;
  Key, Exc, H: TRef;
  T: TVmTuple;
  Out: string;
  Pos: Int64;
  R: TRef;
begin
  VmCore.CheckPos('charmap_decode', A, 1, 3);
  B := DataArg('charmap_decode', A.Arg(0));
  Errors := ErrorsArg('charmap_decode', ArgOpt(A, 1), 2);
  if Errors = '' then
    Errors := 'strict';
  if A.N >= 3 then
    Map := MappingDict(A.Arg(2))
  else
    Map := nil;
  if Map = nil then
  begin
    R := VmText.DecodeBytes(B, 'latin-1', Errors);
    Exit(CodecTuple(R, Length(B)));
  end;
  Out := '';
  I := 1;
  while I <= Length(B) do
  begin
    Key := VmCore.NewInt(Ord(B[I]));
    V := Map.Get(Ob(Key));
    if V <> nil then
    begin
      if VmCore.IsInt(V) then
        Out := Out + PyStr.FromCodePoints([VmCore.IntVal(V)])
      else if VmCore.IsStr(V) then
        Out := Out + VmCore.SOf(V)
      else
        raise VmCore.TypeErr('charmap decode mapping must be int or str');
      Inc(I);
    end
    else
    begin
      Exc := MakeDecodeExc(B, I - 1, I, 'character maps to <undefined>');
      H := CallErrHandler(Errors, Exc);
      T := VmCore.TupleOf(H);
      if VmCore.IsStr(T.Item(0)) then
        Out := Out + VmCore.SOf(T.Item(0))
      else
        raise VmCore.TypeErr('charmap decoder must return str');
      Pos := VmCore.IntVal(T.Item(1));
      if Pos <= I - 1 then
        raise VmCore.ErrOf(VmCore.exSystemError,
          'error handler did not advance');
      I := Pos + 1;
    end;
  end;
  R := VmCore.NewStr(Out);
  Result := CodecTuple(R, Length(B));
end;

{ PyUnicode_EncodeCharmap of unicodeobject.c }
function CodecsCharmapEncodeM(S: TVmObj; const A: TArgs): TRef;
var
  Errors: string;
  Map: TVmDict;
  Cps: TIntArray;
  I: Integer;
  V: TVmObj;
  Key, Exc, H: TRef;
  T: TVmTuple;
  Out: RawByteString;
  Pos: Int64;
  R: TRef;
begin
  VmCore.CheckPos('charmap_encode', A, 1, 3);
  if not VmCore.IsStr(A.Arg(0)) then
    BadArgument('charmap_encode', 'argument 1', 'str', A.Arg(0));
  Errors := ErrorsArg('charmap_encode', ArgOpt(A, 1), 2);
  if Errors = '' then
    Errors := 'strict';
  if A.N >= 3 then
    Map := MappingDict(A.Arg(2))
  else
    Map := nil;
  if Map = nil then
  begin
    R := VmText.EncodeStr(A.Arg(0), 'latin-1', Errors);
    Exit(CodecTuple(R, TVmStr(A.Arg(0)).Len));
  end;
  Cps := TVmStr(A.Arg(0)).Cps;
  Out := '';
  I := 0;
  while I < Length(Cps) do
  begin
    Key := VmCore.NewInt(Cps[I]);
    V := Map.Get(Ob(Key));
    if V <> nil then
    begin
      if VmCore.IsInt(V) then
        Out := Out + Chr(VmCore.IntVal(V) and 255)
      else
        raise VmCore.TypeErr('charmap encode mapping must be int');
      Inc(I);
    end
    else
    begin
      Exc := MakeEncodeExc(A.Arg(0), I, I + 1,
        'character maps to <undefined>');
      H := CallErrHandler(Errors, Exc);
      T := VmCore.TupleOf(H);
      if VmCore.IsBytes(T.Item(0)) then
        Out := Out + TVmBytes(T.Item(0)).S
      else if VmCore.IsStr(T.Item(0)) then
        Out := Out + VmCore.SOf(T.Item(0))
      else
        raise VmCore.TypeErr('charmap encoder must return bytes');
      Pos := VmCore.IntVal(T.Item(1));
      if Pos <= I then
        raise VmCore.ErrOf(VmCore.exSystemError,
          'error handler did not advance');
      I := Pos;
    end;
  end;
  R := VmCore.NewBytes(Out);
  Result := CodecTuple(R, TVmStr(A.Arg(0)).Len);
end;

{ PyUnicode_BuildEncodingMap of unicodeobject.c; the trie of the C
  code is a TVmEncodingMap that holds the same dict }
function CodecsCharmapBuildM(S: TVmObj; const A: TArgs): TRef;
var
  Cps: TIntArray;
  N, I, Count2, Count3: Integer;
  L1: array[0..31] of Integer;
  L2: array[0..511] of Integer;
  NeedDict: Boolean;
  D: TRef;
  M: TVmEncodingMap;
  K, V: TRef;
begin
  VmCore.CheckPos('charmap_build', A, 1, 1);
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.SystemErr('bad argument to internal function');
  Cps := TVmStr(A.Arg(0)).Cps;
  N := Length(Cps);
  if N = 0 then
    raise VmCore.SystemErr('bad argument to internal function');
  if N > 256 then
    N := 256;
  for I := 0 to 31 do
    L1[I] := -1;
  for I := 0 to 511 do
    L2[I] := -1;
  NeedDict := Cps[0] <> 0;
  Count2 := 0;
  Count3 := 0;
  for I := 1 to N - 1 do
  begin
    if (Cps[I] = 0) or (Cps[I] > $FFFF) then
    begin
      NeedDict := True;
      Break;
    end;
    if Cps[I] = $FFFE then
      Continue;
    if L1[Cps[I] shr 11] = -1 then
    begin
      L1[Cps[I] shr 11] := Count2;
      Inc(Count2);
    end;
    if L2[Cps[I] shr 7] = -1 then
    begin
      L2[Cps[I] shr 7] := Count3;
      Inc(Count3);
    end;
  end;
  if (Count2 >= $FF) or (Count3 >= $FF) then
    NeedDict := True;
  D := VmCore.NewDict;
  for I := 0 to N - 1 do
  begin
    K := VmCore.NewInt(Cps[I]);
    V := VmCore.NewInt(I);
    VmCore.DictOf(D).Put(Ob(K), Ob(V));
  end;
  if NeedDict then
    Exit(D);
  if tyEncodingMap = nil then
  begin
    tyEncodingMap := VmCore.NewStatic('EncodingMap', nil,
      TVmEncodingMap, []);
    VmCore.ReadyType(tyEncodingMap);
  end;
  M := TVmEncodingMap(Ob(VmCore.Alloc(tyEncodingMap)));
  M.Map := D;
  Result := M;
end;

{ ---- the module ---- }

function MakeCodecs: TRef;
var
  M: TRef;
begin
  InitModIo;
  EnsureCodecs;
  M := VmTypes.NewModule('_codecs');
  VmTypes.AddFunc(Ob(M), 'register', @CodecsRegister, mkOne);
  VmTypes.AddFunc(Ob(M), 'unregister', @CodecsUnregister, mkOne);
  VmTypes.AddFunc(Ob(M), 'lookup', @CodecsLookupM, mkOne);
  VmTypes.AddFunc(Ob(M), 'encode', @CodecsEncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'decode', @CodecsDecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'escape_encode', @CodecsEscapeEncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'escape_decode', @CodecsEscapeDecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_7_encode', @CodecsUtf7EncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_7_decode', @CodecsUtf7DecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_8_encode', @CodecsUtf8EncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_8_decode', @CodecsUtf8DecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_encode', @CodecsUtf16EncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_le_encode', @CodecsUtf16LeEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_be_encode', @CodecsUtf16BeEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_decode', @CodecsUtf16DecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_le_decode', @CodecsUtf16LeDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_be_decode', @CodecsUtf16BeDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_16_ex_decode', @CodecsUtf16ExDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_encode', @CodecsUtf32EncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_le_encode', @CodecsUtf32LeEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_be_encode', @CodecsUtf32BeEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_decode', @CodecsUtf32DecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_le_decode', @CodecsUtf32LeDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_be_decode', @CodecsUtf32BeDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'utf_32_ex_decode', @CodecsUtf32ExDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'unicode_escape_encode', @CodecsUniEscEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'unicode_escape_decode', @CodecsUniEscDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'raw_unicode_escape_encode',
    @CodecsRawUniEscEncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'raw_unicode_escape_decode',
    @CodecsRawUniEscDecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'latin_1_encode', @CodecsLatin1EncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'latin_1_decode', @CodecsLatin1DecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'ascii_encode', @CodecsAsciiEncodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'ascii_decode', @CodecsAsciiDecodeM, mkAny);
  VmTypes.AddFunc(Ob(M), 'charmap_encode', @CodecsCharmapEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'charmap_decode', @CodecsCharmapDecodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'charmap_build', @CodecsCharmapBuildM, mkAny);
  VmTypes.AddFunc(Ob(M), 'readbuffer_encode', @CodecsReadbufferEncodeM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'register_error', @CodecsRegisterErrorM,
    mkAny);
  VmTypes.AddFunc(Ob(M), 'lookup_error', @CodecsLookupErrorM, mkAny);
  Result := M;
end;

{ ---- the modules written in later parts ---- }

{ ---- _io ---- }

{ The classes of Modules/_io/*.c.  The closed flag of iobase.c lives
  in the instance dict as __IOBase_closed, as it does there; each
  class keeps its own state in the fields of its Pascal class.
  There are no locks: the machine runs one thread. }

const
  { DEFAULT_BUFFER_SIZE of _iomodule.h }
  IO_DEFAULT_BUFFER_SIZE = 8192;

type
  { PyIOBase and its three direct subclasses: no fields of their own }
  TVmIOBase = class(TVmObj)
  end;

  TVmRawIOBase = class(TVmIOBase)
  end;

  TVmBufferedIOBase = class(TVmIOBase)
  end;

  TVmTextIOBase = class(TVmIOBase)
  end;

var
  { the types of the module, made once }
  tyIOBase, tyRawIOBase: TVmType;
  tyBufferedIOBase, tyTextIOBase: TVmType;
  { the class object of UnsupportedOperation; UnsupportedOpRef keeps it
    alive, since the raw pointer of tyUnsupportedOp does not count }
  tyUnsupportedOp: TVmType = nil;
  UnsupportedOpRef: TRef;
  IoTypesMade: Boolean = False;

{ the name of a type as _PyType_Name gives it: the part of tp_name
  after the last dot }
function IOTypeName(T: TVmType): string;
var
  P: Integer;
begin
  Result := T.Name;
  P := LastDelimiter('.', Result);
  if P > 0 then
    Result := Copy(Result, P + 1, MaxInt);
end;

{ the qualname of a type, without its module, as CPython prints it
  in the errors of the methods of the type }
function IOQual(T: TVmType): string;
begin
  Result := VmCore.TypeQualName(T);
end;

{ iobase_unsupported: UnsupportedOperation with the message }
function IOUnsupported(const Msg: string): EVmError;
begin
  Result := VmCore.ErrOf(tyUnsupportedOp, Msg);
end;

{ iobase_is_closed: whether __IOBase_closed is there, whatever its
  value }
function IOIsClosed(S: TVmObj): Boolean;
begin
  Result := VmCore.TryAttrS(S, '__IOBase_closed') <> nil;
end;

{ iobase_check_closed: the derived attribute closed must be false }
procedure IOCheckClosed(S: TVmObj);
var
  R: TRef;
begin
  R := VmCore.TryAttrS(S, 'closed');
  if (R <> nil) and VmCore.Truth(Ob(R)) then
    raise VmCore.ValueErr('I/O operation on closed file.');
end;

{ _PyIOBase_cannot_pickle }
function IOCannotPickle(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  raise VmCore.TypeErr('cannot pickle ''' +
    Copy(IOTypeName(S.Typ), 1, 100) + ''' instances');
end;

{ the __dict__ getset of the classes: PyObject_GenericGetDict }
function IOGetDict(S: TVmObj): TRef;
begin
  Result := VmCore.InstDict(S);
end;

{ the closed getset of _IOBase }
function IOBaseClosedGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(IOIsClosed(S));
end;

{ the argument check of a METH_NOARGS method, with the qualname of
  the method as _PyObject_FunctionStr prints it }
procedure IONoArgs(T: TVmType; const Name: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(IOQual(T) + '.' + Name +
      '() takes no keyword arguments');
  if A.N <> 0 then
    raise VmCore.TypeErr(Format('%s.%s() takes no arguments (%d given)',
      [IOQual(T), Name, A.N]));
end;

{ the argument check of the clinic wrappers that take no arguments
  at all, such as fileno and detach }
procedure IOClinicNoArgs(const Name: string; const A: TArgs);
begin
  if (A.N > 0) or (A.NKw > 0) then
    raise VmCore.TypeErr(Name + '() takes no arguments');
end;

{ the keyword check of a METH_FASTCALL method that takes no keywords }
procedure IONoKw(T: TVmType; const Name: string; const A: TArgs);
begin
  if A.NKw > 0 then
    raise VmCore.TypeErr(IOQual(T) + '.' + Name +
      '() takes no keyword arguments');
end;

{ _Py_convert_optional_to_ssize_t: None keeps the default }
function IOOptSsize(O: TVmObj; Default: Int64): Int64;
begin
  if (O = nil) or (O = VmCore.NoneO) then
    Exit(Default);
  if not VmCore.HasIndex(O) then
    raise VmCore.TypeErr('argument should be integer or None, not ''' +
      Copy(O.Typ.Name, 1, 200) + '''');
  Result := VmCore.IndexInt(O);
end;

{ a writable buffer argument, or the BadArgument error of the clinic
  rwbuffer converter }
procedure IOWriteBuffer(const Fn, Display: string; O: TVmObj;
  out B: TBufInfo);
begin
  if not VmCore.GetBuffer(O, B) or B.ReadOnly then
    BadArgument(Fn, Display, 'read-write bytes-like object', O);
end;

{ ---- _IOBase ---- }

function IOBaseSeek(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  V: Int64;
begin
  { the clinic wrapper converts the arguments before the call }
  Result := nil;
  P := VmCore.ParseKw('seek', A, ['offset', 'whence'], 1, 2, 2);
  V := VmCore.IndexInt(P[0]);
  if P[1] <> nil then
    V := VmCore.IndexInt(P[1]);
  raise IOUnsupported('seek');
end;

function IOBaseTell(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, 'tell', A);
  Result := VmCore.CallMethod(S, 'seek', [Ob(VmCore.NewInt(0)),
    Ob(VmCore.NewInt(1))]);
end;

function IOBaseTruncate(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  { size is an object, unused: any value is accepted }
  VmCore.ParseKw('truncate', A, ['size'], 0, 1, 1);
  raise IOUnsupported('truncate');
end;

function IOBaseFlush(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, 'flush', A);
  if IOIsClosed(S) then
    raise VmCore.ValueErr('I/O operation on closed file.');
  Result := VmCore.None;
end;

function IOBaseClose(S: TVmObj; const A: TArgs): TRef;
var
  Failed: Boolean;
  Err: Exception;
  R: TRef;
begin
  IONoArgs(tyIOBase, 'close', A);
  if IOIsClosed(S) then
    Exit(VmCore.None);
  Failed := False;
  Err := nil;
  try
    R := VmCore.CallMethod(S, 'flush', []);
  except
    on E: Exception do
    begin
      Failed := True;
      Err := E;
    end;
  end;
  VmCore.SetAttrS(S, '__IOBase_closed', VmCore.TrueO);
  if Failed then
    raise Err;
  Result := VmCore.None;
end;

function IOBaseSeekable(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, 'seekable', A);
  Result := VmCore.NewBool(False);
end;

function IOBaseReadable(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, 'readable', A);
  Result := VmCore.NewBool(False);
end;

function IOBaseWritable(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, 'writable', A);
  Result := VmCore.NewBool(False);
end;

function IOBaseCheckClosed(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, '_checkClosed', A);
  IOCheckClosed(S);
  Result := VmCore.None;
end;

{ _PyIOBase_check_seekable and its two siblings: the method must
  return True itself, and the check returns that True }
function IOBaseCheckSeekable(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  IONoArgs(tyIOBase, '_checkSeekable', A);
  R := VmCore.CallMethod(S, 'seekable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not seekable.');
  Result := R;
end;

function IOBaseCheckReadable(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  IONoArgs(tyIOBase, '_checkReadable', A);
  R := VmCore.CallMethod(S, 'readable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not readable.');
  Result := R;
end;

function IOBaseCheckWritable(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  IONoArgs(tyIOBase, '_checkWritable', A);
  R := VmCore.CallMethod(S, 'writable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not writable.');
  Result := R;
end;

function IOBaseFileno(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  IOClinicNoArgs('fileno', A);
  raise IOUnsupported('fileno');
end;

function IOBaseIsatty(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, 'isatty', A);
  IOCheckClosed(S);
  Result := VmCore.NewBool(False);
end;

function IOBaseEnter(S: TVmObj; const A: TArgs): TRef;
begin
  IONoArgs(tyIOBase, '__enter__', A);
  IOCheckClosed(S);
  Result := S;
end;

function IOBaseExit(S: TVmObj; const A: TArgs): TRef;
begin
  { METH_VARARGS: any arguments are accepted and ignored }
  Result := VmCore.CallMethod(S, 'close', []);
end;

{ the readline of iobase.c: peek() and read() in a loop }
function IOBaseReadline(S: TVmObj; const A: TArgs): TRef;
var
  Limit, NRead, N: Int64;
  Peek, R, B: TRef;
  Buf, Chunk: RawByteString;
  C: Char;
begin
  IONoKw(tyIOBase, 'readline', A);
  VmCore.CheckPos('readline', A, 0, 1);
  Limit := -1;
  if A.N > 0 then
    Limit := IOOptSsize(A.Arg(0), -1);
  Peek := VmCore.TryAttrS(S, 'peek');
  Buf := '';
  while (Limit < 0) or (Length(Buf) < Limit) do
  begin
    NRead := 1;
    if Peek <> nil then
    begin
      R := VmCore.Call1(Ob(Peek), Ob(VmCore.NewInt(1)));
      if not VmCore.IsBytes(Ob(R)) then
        raise VmCore.ErrOf(VmCore.exOSError,
          'peek() should have returned a bytes object, not ''' +
          Copy(Ob(R).Typ.Name, 1, 200) + '''');
      Chunk := TVmBytes(Ob(R)).S;
      if Length(Chunk) > 0 then
      begin
        N := 0;
        while (N < Length(Chunk)) and ((Limit < 0) or (N < Limit)) do
        begin
          C := Chunk[N + 1];
          Inc(N);
          if C = #10 then
            Break;
        end;
        NRead := N;
      end;
    end;
    B := VmCore.CallMethod(S, 'read', [Ob(VmCore.NewInt(NRead))]);
    if not VmCore.IsBytes(Ob(B)) then
      raise VmCore.ErrOf(VmCore.exOSError,
        'read() should have returned a bytes object, not ''' +
        Copy(Ob(B).Typ.Name, 1, 200) + '''');
    Chunk := TVmBytes(Ob(B)).S;
    if Length(Chunk) = 0 then
      Break;
    Buf := Buf + Chunk;
    if Buf[Length(Buf)] = #10 then
      Break;
  end;
  Result := VmCore.NewBytes(Buf);
end;

{ iobase_iter and iobase_iternext }
function IOBaseIter(S: TVmObj): TRef;
begin
  IOCheckClosed(S);
  Result := S;
end;

function IOBaseIterNext(S: TVmObj): TRef;
var
  Line: TRef;
begin
  Line := VmCore.CallMethod(S, 'readline', []);
  if VmCore.LenOf(Ob(Line)) <= 0 then
    Exit(nil);
  Result := Line;
end;

function IOBaseReadlines(S: TVmObj; const A: TArgs): TRef;
var
  Hint, LineLen, Total: Int64;
  Res, It, Line, Ret: TRef;
  L: TVmList;
begin
  IONoKw(tyIOBase, 'readlines', A);
  VmCore.CheckPos('readlines', A, 0, 1);
  Hint := -1;
  if A.N > 0 then
    Hint := IOOptSsize(A.Arg(0), -1);
  Res := VmCore.NewList;
  L := VmCore.ListOfRef(Res);
  if Hint <= 0 then
  begin
    Ret := VmCore.CallMethod(Ob(Res), 'extend', [S]);
    Exit(Res);
  end;
  Total := 0;
  It := VmCore.Iter(S);
  while True do
  begin
    Line := VmCore.IterNext(Ob(It));
    if Line = nil then
      Break;
    L.Append(Ob(Line));
    LineLen := VmCore.LenOf(Ob(Line));
    if LineLen > Hint - Total then
      Break;
    Total := Total + LineLen;
  end;
  Result := Res;
end;

function IOBaseWritelines(S: TVmObj; const A: TArgs): TRef;
var
  It, Line, Res: TRef;
begin
  VmCore.CheckPos('writelines', A, 1, 1);
  IOCheckClosed(S);
  It := VmCore.Iter(A.Arg(0));
  while True do
  begin
    Line := VmCore.IterNext(Ob(It));
    if Line = nil then
      Break;
    Res := VmCore.CallMethod(S, 'write', [Ob(Line)]);
  end;
  Result := VmCore.None;
end;

{ ---- _RawIOBase ---- }

function RawRead(S: TVmObj; const A: TArgs): TRef;
var
  N, Got: Int64;
  B, Res: TRef;
  Buf: TBufInfo;
  BA: RawByteString;
begin
  IONoKw(tyRawIOBase, 'read', A);
  VmCore.CheckPos('read', A, 0, 1);
  N := -1;
  if A.N > 0 then
    N := VmCore.IndexInt(A.Arg(0));
  if N < 0 then
    Exit(VmCore.CallMethod(S, 'readall', []));
  SetLength(BA, N);
  B := VmText.NewByteArray(BA);
  Res := VmCore.CallMethod(S, 'readinto', [Ob(B)]);
  if (Res = nil) or (Ob(Res) = VmCore.NoneO) then
    Exit(Res);
  Got := VmCore.IntVal(Ob(Res));
  VmCore.GetBuffer(Ob(B), Buf);
  SetLength(BA, Got);
  if Got > 0 then
    Move(Buf.P^, BA[1], Got);
  Result := VmCore.NewBytes(BA);
end;

function RawReadAll(S: TVmObj; const A: TArgs): TRef;
var
  Chunks, Data: TRef;
  L: TVmList;
  Out: RawByteString;
  I: Integer;
begin
  IONoArgs(tyRawIOBase, 'readall', A);
  Chunks := VmCore.NewList;
  L := VmCore.ListOfRef(Chunks);
  while True do
  begin
    Data := VmCore.CallMethod(S, 'read',
      [Ob(VmCore.NewInt(IO_DEFAULT_BUFFER_SIZE))]);
    if Ob(Data) = VmCore.NoneO then
    begin
      if L.Count = 0 then
        Exit(Data);
      Break;
    end;
    if not VmCore.IsBytes(Ob(Data)) then
      raise VmCore.TypeErr('read() should return bytes');
    if Length(TVmBytes(Ob(Data)).S) = 0 then
      Break;
    L.Append(Ob(Data));
  end;
  Out := '';
  for I := 0 to L.Count - 1 do
    Out := Out + TVmBytes(Ob(L.Item(I))).S;
  Result := VmCore.NewBytes(Out);
end;

{ readinto and write of _RawIOBase: NotImplementedError, with no
  argument conversion at all }
function RawNotImpl(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  raise VmCore.ErrOf(VmCore.exNotImplementedError, '');
end;

{ ---- _BufferedIOBase ---- }

function BUBDetach(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  IOClinicNoArgs('detach', A);
  raise IOUnsupported('detach');
end;

function BUBRead(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  VmCore.ParseKw('read', A, ['size'], 0, 1, 1);
  raise IOUnsupported('read');
end;

function BUBRead1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  VmCore.ParseKw('read1', A, ['size'], 0, 1, 1);
  raise IOUnsupported('read1');
end;

function BUBWrite(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  VmCore.ParseKw('write', A, ['b'], 1, 1, 1);
  raise IOUnsupported('write');
end;

{ _bufferediobase_readinto_generic }
function BUBReadIntoGeneric(S: TVmObj; const A: TArgs;
  Read1: Boolean): TRef;
var
  Buf: TBufInfo;
  Data: TRef;
  D: RawByteString;
  N: Int64;
begin
  IONoKw(tyBufferedIOBase, 'readinto', A);
  VmCore.CheckPos('readinto', A, 1, 1);
  IOWriteBuffer('readinto', 'argument', A.Arg(0), Buf);
  if Read1 then
    Data := VmCore.CallMethod(S, 'read1', [Ob(VmCore.NewInt(Buf.Len))])
  else
    Data := VmCore.CallMethod(S, 'read', [Ob(VmCore.NewInt(Buf.Len))]);
  if not VmCore.IsBytes(Ob(Data)) then
    raise VmCore.TypeErr('read() should return bytes');
  D := TVmBytes(Ob(Data)).S;
  N := Length(D);
  if N > Buf.Len then
    raise VmCore.ValueErr(Format('read() returned too much data: ' +
      '%d bytes requested, %d returned', [Buf.Len, N]));
  if N > 0 then
    Move(D[1], Buf.P^, N);
  Result := VmCore.NewInt(N);
end;

function BUBReadInto(S: TVmObj; const A: TArgs): TRef;
begin
  Result := BUBReadIntoGeneric(S, A, False);
end;

function BUBReadInto1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := BUBReadIntoGeneric(S, A, True);
end;

{ ---- _TextIOBase ---- }

function TUBDetach(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  IOClinicNoArgs('detach', A);
  raise IOUnsupported('detach');
end;

function TUBRead(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  VmCore.ParseKw('read', A, ['size'], 0, 1, 1);
  raise IOUnsupported('read');
end;

function TUBReadline(S: TVmObj; const A: TArgs): TRef;
begin
  Result := nil;
  VmCore.ParseKw('readline', A, ['size'], 0, 1, 1);
  raise IOUnsupported('readline');
end;

function TUBWrite(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  Result := nil;
  P := VmCore.ParseKw('write', A, ['s'], 1, 1, 1);
  if not VmCore.IsStr(P[0]) then
    BadArgument('write', 'argument 1', 'str', P[0]);
  raise IOUnsupported('write');
end;

{ the getsets of _TextIOBase: None, to be overridden }
function TUBNoneGet(S: TVmObj): TRef;
begin
  Result := VmCore.None;
end;

{ ---- FileIO ---- }

type
  { PyFileIO of fileio.c }
  TVmFileIO = class(TVmRawIOBase)
  public
    Fd: Integer;           { -1 when closed }
    Created: Boolean;
    Readable, Writable, Appending: Boolean;
    CloseFd: Boolean;
    Seekable: Integer;     { -1 unknown, 0 no, 1 yes }
    BlkSize: Int64;
    Finalizing: Boolean;
  end;

var
  tyFileIO: TVmType;

const
  { the errnos this unit looks at, of the system: EBADF, EISDIR and
    ESPIPE are 9, 21 and 29 on darwin, Linux and Windows alike, but
    EAGAIN is 35 on darwin and 11 elsewhere }
  IO_EBADF = 9;
  IO_EISDIR = 21;
  IO_ESPIPE = 29;
{$IFDEF DARWIN}
  IO_EAGAIN = 35;
{$ELSE}
  IO_EAGAIN = 11;
{$ENDIF}

{ err_closed of fileio.c: no period, unlike the one of iobase.c }
function FileErrClosed: EVmError;
begin
  Result := VmCore.ValueErr('I/O operation on closed file');
end;

{ err_mode of fileio.c }
function FileErrMode(const Action: string): EVmError;
begin
  Result := IOUnsupported('File not open for ' + Action);
end;

{ an OS error of the Os unit as a Python OSError, with the filename
  object, as PyErr_SetFromErrnoWithFilenameObject does }
function IOOSError(E: Exception; Filename: TVmObj): EVmError;
begin
  if (E is EPyOSError) and EPyOSError(E).HasErrno then
    Result := VmExc.OSErr(EPyOSError(E).Errno, Filename)
  else
    Result := VmExc.FromPascal(E);
end;

{ mode_string of fileio.c }
function FileModeString(F: TVmFileIO): string;
begin
  if F.Created then
  begin
    if F.Readable then
      Exit('xb+');
    Exit('xb');
  end;
  if F.Appending then
  begin
    if F.Readable then
      Exit('ab+');
    Exit('ab');
  end;
  if F.Readable then
  begin
    if F.Writable then
      Exit('rb+');
    Exit('rb');
  end;
  Result := 'wb';
end;

{ PyOS_FSPath: a str, bytes or os.PathLike object as a path }
function IOFSPath(O: TVmObj): string;
var
  R: TRef;
begin
  if VmCore.IsStr(O) then
    Exit(VmCore.SOf(O));
  if VmCore.IsBytes(O) then
    Exit(string(TVmBytes(O).S));
  R := VmCore.CallMaybe(O, '__fspath__', []);
  if R = nil then
    raise VmCore.TypeErr('expected str, bytes or os.PathLike object, ' +
      'not ' + Copy(IOTypeName(O.Typ), 1, 200));
  if VmCore.IsStr(Ob(R)) then
    Exit(VmCore.SOf(Ob(R)));
  if VmCore.IsBytes(Ob(R)) then
    Exit(string(TVmBytes(Ob(R)).S));
  raise VmCore.TypeErr('expected ' + Copy(IOTypeName(O.Typ), 1, 200) +
    '.__fspath__() to return str or bytes, not ' +
    Copy(IOTypeName(Ob(R).Typ), 1, 200));
end;

{ fileio_new }
function FileIONew(T: TVmType; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  Result := VmCore.Alloc(T);
  F := TVmFileIO(Ob(Result));
  F.Fd := -1;
  F.Seekable := -1;
  F.CloseFd := True;
  Ob(Result).Track;
end;

{ portable_lseek of fileio.c }
function FileLseek(F: TVmFileIO; Pos: Int64; Whence: Integer;
  SuppressPipe: Boolean): Int64;
begin
  try
    Result := Os.OsLseek(F.Fd, Pos, Whence);
  except
    on E: Exception do
    begin
      if F.Seekable < 0 then
        F.Seekable := 0;
      if SuppressPipe and (E is EPyOSError) and
        (EPyOSError(E).Errno = IO_ESPIPE) then
        Exit(0);
      raise IOOSError(E, nil);
    end;
  end;
  if F.Seekable < 0 then
    F.Seekable := 1;
end;

{ _io_FileIO___init___impl }
procedure FileIOInit(S: TVmObj; const A: TArgs);
var
  F: TVmFileIO;
  P: TObjs;
  NameObj, Opener: TVmObj;
  Mode, Name: string;
  Rwa, Plus, Flags, Fd, I: Integer;
  V: Int64;
  HasV, IsFd, FdOwn, CloseFdGiven: Boolean;
  St: Os.TOsStatResult;
  R: TRef;
begin
  F := TVmFileIO(S);
  P := VmCore.ParseKw('FileIO', A, ['file', 'mode', 'closefd', 'opener'],
    1, 0, 4);
  NameObj := P[0];
  if P[1] = nil then
    Mode := 'r'
  else
  begin
    if not VmCore.IsStr(P[1]) then
      BadArgument('FileIO', 'argument ''mode''', 'str', P[1]);
    Mode := VmCore.SOf(P[1]);
  end;
  if Pos(#0, Mode) > 0 then
    raise VmCore.ValueErr('embedded null character');
  Opener := P[3];
  if P[2] = nil then
    CloseFdGiven := True
  else
    CloseFdGiven := VmCore.Truth(P[2]);

  { an open file is closed first }
  if F.Fd >= 0 then
  begin
    if F.CloseFd then
    begin
      try
        Os.OsClose(F.Fd);
      except
        on E: Exception do
          raise IOOSError(E, nil);
      end;
      F.Fd := -1;
    end
    else
      F.Fd := -1;
  end;

  { an int is a file descriptor, anything else a path; an error of
    the conversion is cleared, as _PyLong_AsInt does }
  IsFd := False;
  Fd := -1;
  HasV := False;
  V := 0;
  if VmCore.HasIndex(NameObj) then
  begin
    try
      V := VmCore.IndexInt(NameObj);
      HasV := True;
    except
      on E: EVmError do
        HasV := False;
    end;
  end;
  if HasV then
  begin
    if V < 0 then
      raise VmCore.ValueErr('negative file descriptor');
    if V > High(Integer) then
      HasV := False
    else
    begin
      Fd := V;
      IsFd := True;
    end;
  end;
  if not IsFd then
    Name := IOFSPath(NameObj);

  { the mode string }
  Rwa := 0;
  Plus := 0;
  Flags := 0;
  F.Created := False;
  F.Readable := False;
  F.Writable := False;
  F.Appending := False;
  for I := 1 to Length(Mode) do
    case Mode[I] of
      'x':
        begin
          if Rwa <> 0 then
            raise VmCore.ValueErr('Must have exactly one of ' +
              'create/read/write/append mode and at most one plus');
          Rwa := 1;
          F.Created := True;
          F.Writable := True;
          Flags := Flags or Os.O_EXCL or Os.O_CREAT;
        end;
      'r':
        begin
          if Rwa <> 0 then
            raise VmCore.ValueErr('Must have exactly one of ' +
              'create/read/write/append mode and at most one plus');
          Rwa := 1;
          F.Readable := True;
        end;
      'w':
        begin
          if Rwa <> 0 then
            raise VmCore.ValueErr('Must have exactly one of ' +
              'create/read/write/append mode and at most one plus');
          Rwa := 1;
          F.Writable := True;
          Flags := Flags or Os.O_CREAT or Os.O_TRUNC;
        end;
      'a':
        begin
          if Rwa <> 0 then
            raise VmCore.ValueErr('Must have exactly one of ' +
              'create/read/write/append mode and at most one plus');
          Rwa := 1;
          F.Writable := True;
          F.Appending := True;
          Flags := Flags or Os.O_APPEND or Os.O_CREAT;
        end;
      'b':
        begin
        end;
      '+':
        begin
          if Plus <> 0 then
            raise VmCore.ValueErr('Must have exactly one of ' +
              'create/read/write/append mode and at most one plus');
          F.Readable := True;
          F.Writable := True;
          Plus := 1;
        end;
      else
        raise VmCore.ValueErr('invalid mode: ' + Copy(Mode, 1, 200));
    end;
  if Rwa = 0 then
    raise VmCore.ValueErr('Must have exactly one of ' +
      'create/read/write/append mode and at most one plus');
  if F.Readable and F.Writable then
    Flags := Flags or Os.O_RDWR
  else if F.Readable then
    Flags := Flags or Os.O_RDONLY
  else
    Flags := Flags or Os.O_WRONLY;
  Flags := Flags or Os.O_CLOEXEC;

  FdOwn := False;
  if IsFd then
  begin
    F.Fd := Fd;
    F.CloseFd := CloseFdGiven;
  end
  else
  begin
    F.CloseFd := True;
    if not CloseFdGiven then
      raise VmCore.ValueErr('Cannot use closefd=False with file name');
    if (Opener = nil) or (Opener = VmCore.NoneO) then
    begin
      try
        F.Fd := Os.OsOpen(Name, Flags, 438);
      except
        on E: Exception do
          raise IOOSError(E, NameObj);
      end;
    end
    else
    begin
      R := VmCore.Call2(Opener, NameObj, Ob(VmCore.NewInt(Flags)));
      if not VmCore.IsInt(Ob(R)) then
        raise VmCore.TypeErr('expected integer from opener');
      V := VmCore.IntVal(Ob(R));
      if V < 0 then
        raise VmCore.ValueErr('opener returned ' + IntToStr(V));
      if V > High(Integer) then
        raise VmCore.OverflowErr('Python int too large to convert to ' +
          'C int');
      F.Fd := V;
    end;
    FdOwn := True;
    try
      Os.OsSetInheritable(F.Fd, False);
    except
      on E: Exception do
      begin
        if FdOwn then
        begin
          try
            Os.OsClose(F.Fd);
          except
          end;
          F.Fd := -1;
        end;
        raise IOOSError(E, nil);
      end;
    end;
  end;

  { the block size, and the directory check }
  F.BlkSize := IO_DEFAULT_BUFFER_SIZE;
  try
    St := Os.OsFstat(F.Fd);
    if (St.st_mode and $F000) = $4000 then
    begin
      if FdOwn then
      begin
        try
          Os.OsClose(F.Fd);
        except
        end;
        F.Fd := -1;
      end;
      raise VmExc.OSErr(IO_EISDIR, NameObj);
    end;
    if St.st_blksize > 1 then
      F.BlkSize := St.st_blksize;
  except
    on E: EPyOSError do
    begin
      { fstat errors other than EBADF are tolerated }
      if E.Errno = IO_EBADF then
      begin
        if FdOwn then
        begin
          try
            Os.OsClose(F.Fd);
          except
          end;
          F.Fd := -1;
        end;
        raise IOOSError(E, nil);
      end;
    end;
  end;

  VmCore.SetAttrS(S, 'name', NameObj);

  if F.Appending then
    { seek to the end, for consistent behaviour }
    V := FileLseek(F, 0, Os.SEEK_END, True);
end;

{ internal_close of fileio.c }
procedure FileInternalClose(F: TVmFileIO);
var
  Fd: Integer;
begin
  if F.Fd >= 0 then
  begin
    Fd := F.Fd;
    F.Fd := -1;
    try
      Os.OsClose(Fd);
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
  end;
end;

{ _io_FileIO_close_impl }
function FileIOClose(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  Failed: Boolean;
  Err: Exception;
  R: TRef;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('close', A, [], 0, 0, 0);
  { the close of _RawIOBase, which flushes and sets __IOBase_closed }
  Failed := False;
  Err := nil;
  try
    R := IOBaseClose(S, A);
  except
    on E: Exception do
    begin
      Failed := True;
      Err := E;
    end;
  end;
  if not F.CloseFd then
  begin
    F.Fd := -1;
    if Failed then
      raise Err;
    Exit(R);
  end;
  { _io_FileIO_close_impl: when the close runs as part of the
    finalization, warn about the unclosed file, and silence the error }
  if F.Finalizing and (F.Fd >= 0) and (VmTypes.WarnHook <> nil) then
    VmTypes.WarnHook(VmCore.exResourceWarning,
      'unclosed file ' + VmCore.ReprS(S));
  try
    FileInternalClose(F);
  except
    on E: Exception do
    begin
      if not Failed then
        raise;
    end;
  end;
  if Failed then
    raise Err;
  Result := R;
end;

function FileIOClosedGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmFileIO(S).Fd < 0);
end;

function FileIOClosefdGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmFileIO(S).CloseFd);
end;

function FileIOModeGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr(FileModeString(TVmFileIO(S)));
end;

function FileIOBlksizeGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewInt(TVmFileIO(S).BlkSize);
end;

procedure FileIOBlksizeSet(S, V: TVmObj);
begin
  TVmFileIO(S).BlkSize := VmCore.IndexInt(V);
end;

function FileIOFinalizingGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmFileIO(S).Finalizing);
end;

procedure FileIOFinalizingSet(S, V: TVmObj);
begin
  TVmFileIO(S).Finalizing := VmCore.Truth(V);
end;

function FileIOFileno(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('fileno', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  Result := VmCore.NewInt(F.Fd);
end;

function FileIOReadable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('readable', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  Result := VmCore.NewBool(F.Readable);
end;

function FileIOWritable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('writable', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  Result := VmCore.NewBool(F.Writable);
end;

function FileIOSeekable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  V: Int64;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('seekable', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  if F.Seekable < 0 then
  begin
    { portable_lseek sets the seekable attribute }
    try
      V := FileLseek(F, 0, Os.SEEK_CUR, False);
    except
      on E: EVmError do
        { the error is cleared, as in C }
    end;
  end;
  Result := VmCore.NewBool(F.Seekable <> 0);
end;

function FileIOReadInto(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  Buf: TBufInfo;
  B: TByteArray;
  N: Integer;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('readinto', A, ['buffer'], 1, 1, 1);
  IOWriteBuffer('readinto', 'argument 1', A.Arg(0), Buf);
  if F.Fd < 0 then
    raise FileErrClosed;
  if not F.Readable then
    raise FileErrMode('reading');
  SetLength(B, Buf.Len);
  try
    B := Os.OsRead(F.Fd, Buf.Len);
  except
    on E: EPyOSError do
    begin
      if E.Errno = IO_EAGAIN then
        Exit(VmCore.None);
      raise IOOSError(E, nil);
    end;
  end;
  N := Length(B);
  if N > 0 then
    Move(B[0], Buf.P^, N);
  Result := VmCore.NewInt(N);
end;

function FileIOReadAll(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  B: TByteArray;
  Out: RawByteString;
  Pos, EndPos, BufSize: Int64;
  St: Os.TOsStatResult;
  HaveStat: Boolean;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('readall', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  Pos := 0;
  try
    Pos := Os.OsLseek(F.Fd, 0, Os.SEEK_CUR);
  except
  end;
  HaveStat := False;
  try
    St := Os.OsFstat(F.Fd);
    HaveStat := True;
  except
  end;
  if HaveStat then
    EndPos := St.st_size
  else
    EndPos := -1;
  if (EndPos > 0) and (EndPos >= Pos) and (Pos >= 0) then
    BufSize := EndPos - Pos + 1
  else
    BufSize := 8192;
  if BufSize > 64 * 1024 * 1024 then
    BufSize := 64 * 1024 * 1024;
  SetLength(Out, BufSize);
  SetLength(Out, 0);
  while True do
  begin
    try
      B := Os.OsRead(F.Fd, BufSize);
    except
      on E: EPyOSError do
      begin
        if E.Errno = IO_EAGAIN then
        begin
          if Length(Out) > 0 then
            Break;
          Exit(VmCore.None);
        end;
        raise IOOSError(E, nil);
      end;
    end;
    if Length(B) = 0 then
      Break;
    Out := Out + ToText(B);
    if Length(B) < BufSize then
      Break;
  end;
  Result := VmCore.NewBytes(Out);
end;

function FileIORead(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  P: TObjs;
  Size: Int64;
  B: TByteArray;
begin
  F := TVmFileIO(S);
  P := VmCore.ParseKw('read', A, ['size'], 0, 1, 1);
  Size := -1;
  if P[0] <> nil then
    Size := IOOptSsize(P[0], -1);
  if F.Fd < 0 then
    raise FileErrClosed;
  if not F.Readable then
    raise FileErrMode('reading');
  if Size < 0 then
    Exit(FileIOReadAll(S, A));
  if Size > 2147483647 then
    Size := 2147483647;
  try
    B := Os.OsRead(F.Fd, Size);
  except
    on E: EPyOSError do
    begin
      if E.Errno = IO_EAGAIN then
        Exit(VmCore.None);
      raise IOOSError(E, nil);
    end;
  end;
  Result := VmCore.NewBytes(ToText(B));
end;

function FileIOWrite(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  P: TObjs;
  Buf: TBufInfo;
  B: TByteArray;
  N: Integer;
begin
  F := TVmFileIO(S);
  P := VmCore.ParseKw('write', A, ['b'], 1, 1, 1);
  if not VmCore.GetBuffer(P[0], Buf) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      Copy(P[0].Typ.Name, 1, 50) + '''');
  if F.Fd < 0 then
    raise FileErrClosed;
  if not F.Writable then
    raise FileErrMode('writing');
  SetLength(B, Buf.Len);
  if Buf.Len > 0 then
    Move(Buf.P^, B[0], Buf.Len);
  try
    N := Os.OsWrite(F.Fd, B);
  except
    on E: EPyOSError do
    begin
      if E.Errno = IO_EAGAIN then
        Exit(VmCore.None);
      raise IOOSError(E, nil);
    end;
  end;
  Result := VmCore.NewInt(N);
end;

function FileIOSeek(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  P: TObjs;
  Pos: Int64;
  Wh: Integer;
begin
  F := TVmFileIO(S);
  P := VmCore.ParseKw('seek', A, ['pos', 'whence'], 1, 2, 2);
  Pos := VmCore.IndexInt(P[0]);
  Wh := 0;
  if P[1] <> nil then
    Wh := VmCore.IndexInt(P[1]);
  if F.Fd < 0 then
    raise FileErrClosed;
  Result := VmCore.NewInt(FileLseek(F, Pos, Wh, False));
end;

function FileIOTell(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('tell', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  Result := VmCore.NewInt(FileLseek(F, 0, Os.SEEK_CUR, False));
end;

function FileIOTruncate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
  P: TObjs;
  Pos: Int64;
  R: TRef;
begin
  F := TVmFileIO(S);
  P := VmCore.ParseKw('truncate', A, ['size'], 0, 1, 1);
  if F.Fd < 0 then
    raise FileErrClosed;
  if not F.Writable then
    raise FileErrMode('writing');
  if (P[0] = nil) or (P[0] = VmCore.NoneO) then
  begin
    R := VmCore.NewInt(FileLseek(F, 0, Os.SEEK_CUR, False));
    Pos := VmCore.IntVal(Ob(R));
  end
  else
  begin
    Pos := VmCore.IndexInt(P[0]);
    R := P[0];
  end;
  try
    Os.OsFtruncate(F.Fd, Pos);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := R;
end;

function FileIOIsatty(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  F := TVmFileIO(S);
  VmCore.ParseKw('isatty', A, [], 0, 0, 0);
  if F.Fd < 0 then
    raise FileErrClosed;
  Result := VmCore.NewBool(Os.OsIsatty(F.Fd));
end;

{ fileio_repr }
function FileIORepr(S: TVmObj): TRef;
var
  F: TVmFileIO;
  NameObj: TRef;
  N: string;
begin
  F := TVmFileIO(S);
  if F.Fd < 0 then
    Exit(VmCore.NewStr('<_io.FileIO [closed]>'));
  NameObj := VmCore.TryAttrS(S, 'name');
  if NameObj = nil then
    Exit(VmCore.NewStr(Format('<_io.FileIO fd=%d mode=''%s'' ' +
      'closefd=%s>', [F.Fd, FileModeString(F),
      BoolToStr(F.CloseFd, 'True', 'False')])));
  N := VmCore.ReprS(Ob(NameObj));
  Result := VmCore.NewStr(Format('<_io.FileIO name=%s mode=''%s'' ' +
    'closefd=%s>', [N, FileModeString(F),
    BoolToStr(F.CloseFd, 'True', 'False')]));
end;

{ fileio_dealloc_warn: the ResourceWarning of an unclosed file; the
  warning names Source, the object that is going away, not the FileIO }
function FileIODeallocWarn(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFileIO;
begin
  F := TVmFileIO(S);
  VmCore.CheckPos('_dealloc_warn', A, 1, 1);
  if (F.Fd >= 0) and F.CloseFd and (VmTypes.WarnHook <> nil) then
    VmTypes.WarnHook(VmCore.exResourceWarning,
      'unclosed file ' + VmCore.ReprS(A.Arg(0)));
  Result := VmCore.None;
end;

procedure MakeFileIOType;
var
  T: TVmType;
begin
  tyFileIO := VmCore.NewStatic('_io.FileIO', tyRawIOBase, TVmFileIO,
    [tfBase, tfDict, tfWeak]);
  T := tyFileIO;
  T.S[sNew] := @FileIONew;
  T.S[sInit] := @FileIOInit;
  T.S[sRepr] := @FileIORepr;
  VmCore.AddMethod(T, 'read', @FileIORead, mkAny);
  VmCore.AddMethod(T, 'readall', @FileIOReadAll, mkAny);
  VmCore.AddMethod(T, 'readinto', @FileIOReadInto, mkAny);
  VmCore.AddMethod(T, 'write', @FileIOWrite, mkAny);
  VmCore.AddMethod(T, 'seek', @FileIOSeek, mkAny);
  VmCore.AddMethod(T, 'tell', @FileIOTell, mkAny);
  VmCore.AddMethod(T, 'truncate', @FileIOTruncate, mkAny);
  VmCore.AddMethod(T, 'close', @FileIOClose, mkAny);
  VmCore.AddMethod(T, 'seekable', @FileIOSeekable, mkAny);
  VmCore.AddMethod(T, 'readable', @FileIOReadable, mkAny);
  VmCore.AddMethod(T, 'writable', @FileIOWritable, mkAny);
  VmCore.AddMethod(T, 'fileno', @FileIOFileno, mkAny);
  VmCore.AddMethod(T, 'isatty', @FileIOIsatty, mkAny);
  VmCore.AddMethod(T, '_dealloc_warn', @FileIODeallocWarn, mkAny);
  VmCore.AddMethod(T, '__reduce__', @IOCannotPickle, mkAny);
  VmCore.AddMethod(T, '__reduce_ex__', @IOCannotPickle, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @FileIOClosedGet);
  VmCore.AddGet(T, 'closefd', @FileIOClosefdGet);
  VmCore.AddGet(T, 'mode', @FileIOModeGet);
  VmCore.AddGet(T, '_blksize', @FileIOBlksizeGet, @FileIOBlksizeSet);
  VmCore.AddGet(T, '_finalizing', @FileIOFinalizingGet,
    @FileIOFinalizingSet);
  T.Doc := 'Open a file.'#10#10 +
    'The mode can be ''r'' (default), ''w'', ''x'' or ''a'' for reading, ' +
    'writing, exclusive creation or appending.  The file will be created ' +
    'if it doesn''t exist when opened for writing or appending; it will ' +
    'be truncated when opened for writing.  A FileExistsError will be ' +
    'raised if it already exists when opened for creating. Opening a ' +
    'file for creating implies writing so this mode behaves in a ' +
    'similar way to ''w''. Add a ''+'' to the mode to allow simultaneous ' +
    'reading and writing. A custom opener can be used by passing a ' +
    'callable as *opener*. The underlying file descriptor for the file ' +
    'object is then obtained by calling opener with (*name*, *flags*). ' +
    '*opener* must return an open file descriptor (passing os.open as ' +
    '*opener* results in functionality similar to passing None).';
  VmCore.ReadyType(T);
end;

{ ---- BytesIO ---- }

type
  { PyBytesIO of bytesio.c.  Buf holds the whole buffer, StringSize
    bytes of it are the stream; the C code keeps a bytes object that
    can be shared, here the string is always private. }
  TVmBytesIO = class(TVmBufferedIOBase)
  public
    Buf: RawByteString;
    Pos: Int64;
    StringSize: Int64;
    Closed: Boolean;
    { the objects that getbuffer returned, to count the exports }
    Buffers: TRefs;
  end;

  { the intermediate object that getbuffer returns; a memoryview is
    made over it, and its buffer is the buffer of the BytesIO }
  TVmBytesIOBuffer = class(TVmBytes)
  public
    Source: TRef;
  end;

var
  tyBytesIO, tyBytesIOBuffer: TVmType;

{ check_closed of bytesio.c }
procedure BytesCheckClosed(F: TVmBytesIO);
begin
  if F.Closed then
    raise VmCore.ValueErr('I/O operation on closed file.');
end;

{ check_exports of bytesio.c: a live memoryview over a getbuffer
  result forbids any change of the size }
procedure BytesCheckExports(F: TVmBytesIO);
var
  I, N: Integer;
  BB: TVmBytesIOBuffer;
begin
  N := 0;
  for I := 0 to High(F.Buffers) do
  begin
    BB := TVmBytesIOBuffer(Ob(F.Buffers[I]));
    if BB.Views > 0 then
      raise VmCore.ErrOf(VmCore.exBufferError,
        'Existing exports of data: object cannot be re-sized');
    { drop the entries that nothing but this list holds }
    if Ob(F.Buffers[I]).RefCount > 1 then
    begin
      F.Buffers[N] := F.Buffers[I];
      Inc(N);
    end;
  end;
  SetLength(F.Buffers, N);
end;

{ the buffer of the getbuffer object: the buffer of the BytesIO }
function BytesIOBufGetBuffer(S: TVmObj; out B: TBufInfo): Boolean;
var
  BB: TVmBytesIOBuffer;
  Src: TVmBytesIO;
begin
  BB := TVmBytesIOBuffer(S);
  Src := TVmBytesIO(Ob(BB.Source));
  B.Len := Src.StringSize;
  B.ReadOnly := False;
  if B.Len > 0 then
    B.P := @Src.Buf[1]
  else
    B.P := nil;
  Result := True;
end;

{ bytesio_new }
function BytesIONew(T: TVmType; const A: TArgs): TRef;
var
  F: TVmBytesIO;
begin
  Result := VmCore.Alloc(T);
  F := TVmBytesIO(Ob(Result));
  F.Buf := '';
  F.Pos := 0;
  F.StringSize := 0;
  F.Closed := False;
  F.Buffers := nil;
  Ob(Result).Track;
end;

{ write_bytes of bytesio.c }
function BytesWriteBytes(F: TVmBytesIO; O: TVmObj): Int64;
var
  Buf: TBufInfo;
  Len, EndPos: Int64;
begin
  BytesCheckClosed(F);
  BytesCheckExports(F);
  if not VmCore.GetBuffer(O, Buf) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      Copy(O.Typ.Name, 1, 50) + '''');
  Len := Buf.Len;
  if Len = 0 then
    Exit(0);
  EndPos := F.Pos + Len;
  if EndPos > Length(F.Buf) then
  begin
    if EndPos > High(Int64) - 1 then
      raise VmCore.OverflowErr('new buffer size too large');
    SetLength(F.Buf, EndPos);
  end;
  { a private copy, or a write through a memoryview could hit a
    shared or read-only string }
  UniqueString(F.Buf);
  if F.Pos > F.StringSize then
    { pad with null bytes between the end and the position }
    FillChar(F.Buf[F.StringSize + 1], F.Pos - F.StringSize, 0);
  Move(Buf.P^, F.Buf[F.Pos + 1], Len);
  F.Pos := EndPos;
  if F.StringSize < EndPos then
    F.StringSize := EndPos;
  Result := Len;
end;

{ _io_BytesIO___init___impl }
procedure BytesIOInit(S: TVmObj; const A: TArgs);
var
  F: TVmBytesIO;
  P: TObjs;
  V: Int64;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('BytesIO', A, ['initial_bytes'], 0, 1, 1);
  { in case __init__ is called multiple times }
  F.StringSize := 0;
  F.Pos := 0;
  BytesCheckExports(F);
  if (P[0] <> nil) and (P[0] <> VmCore.NoneO) then
  begin
    if (VmCore.IsBytes(P[0])) and (P[0].Typ.Name = 'bytes') then
    begin
      F.Buf := string(TVmBytes(P[0]).S);
      { a private copy: a memoryview writes into this buffer }
      UniqueString(F.Buf);
      F.StringSize := Length(F.Buf);
    end
    else
    begin
      V := BytesWriteBytes(F, P[0]);
      F.Pos := 0;
    end;
  end;
end;

function BytesIOClosedGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmBytesIO(S).Closed);
end;

function BytesIOReadable(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.ParseKw('readable', A, [], 0, 0, 0);
  BytesCheckClosed(TVmBytesIO(S));
  Result := VmCore.NewBool(True);
end;

function BytesIOWritable(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.ParseKw('writable', A, [], 0, 0, 0);
  BytesCheckClosed(TVmBytesIO(S));
  Result := VmCore.NewBool(True);
end;

function BytesIOSeekable(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.ParseKw('seekable', A, [], 0, 0, 0);
  BytesCheckClosed(TVmBytesIO(S));
  Result := VmCore.NewBool(True);
end;

function BytesIOFlush(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.ParseKw('flush', A, [], 0, 0, 0);
  BytesCheckClosed(TVmBytesIO(S));
  Result := VmCore.None;
end;

function BytesIOIsatty(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.ParseKw('isatty', A, [], 0, 0, 0);
  BytesCheckClosed(TVmBytesIO(S));
  Result := VmCore.NewBool(False);
end;

function BytesIOTell(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.ParseKw('tell', A, [], 0, 0, 0);
  BytesCheckClosed(TVmBytesIO(S));
  Result := VmCore.NewInt(TVmBytesIO(S).Pos);
end;

{ read_bytes of bytesio.c }
function BytesReadBytes(F: TVmBytesIO; Size: Int64): TRef;
begin
  Result := VmCore.NewBytes(Copy(F.Buf, F.Pos + 1, Size));
  F.Pos := F.Pos + Size;
end;

function BytesIORead(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  P: TObjs;
  Size, N: Int64;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('read', A, ['size'], 0, 1, 1);
  Size := -1;
  if P[0] <> nil then
    Size := IOOptSsize(P[0], -1);
  BytesCheckClosed(F);
  N := F.StringSize - F.Pos;
  if (Size < 0) or (Size > N) then
  begin
    Size := N;
    if Size < 0 then
      Size := 0;
  end;
  Result := BytesReadBytes(F, Size);
end;

function BytesIORead1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := BytesIORead(S, A);
end;

{ scan_eol of bytesio.c: the length of the line at the position }
function BytesScanEol(F: TVmBytesIO; Len: Int64): Int64;
var
  MaxLen, I: Int64;
begin
  if F.Pos >= F.StringSize then
    Exit(0);
  MaxLen := F.StringSize - F.Pos;
  if (Len < 0) or (Len > MaxLen) then
    Len := MaxLen;
  Result := Len;
  if Len > 0 then
    for I := 1 to Len do
      if F.Buf[F.Pos + I] = #10 then
        Exit(I);
end;

function BytesIOReadline(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  P: TObjs;
  Size: Int64;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('readline', A, ['size'], 0, 1, 1);
  Size := -1;
  if P[0] <> nil then
    Size := IOOptSsize(P[0], -1);
  BytesCheckClosed(F);
  Result := BytesReadBytes(F, BytesScanEol(F, Size));
end;

function BytesIOReadlines(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  P: TObjs;
  MaxSize, Size, N: Int64;
  Res, Line: TRef;
  L: TVmList;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('readlines', A, ['hint'], 0, 1, 1);
  BytesCheckClosed(F);
  if P[0] = nil then
    MaxSize := -1
  else if VmCore.IsInt(P[0]) then
    MaxSize := VmCore.IntVal(P[0])
  else if P[0] = VmCore.NoneO then
    MaxSize := -1
  else
    raise VmCore.TypeErr('integer argument expected, got ''' +
      Copy(P[0].Typ.Name, 1, 50) + '''');
  Size := 0;
  Res := VmCore.NewList;
  L := VmCore.ListOfRef(Res);
  while True do
  begin
    N := BytesScanEol(F, -1);
    if N = 0 then
      Break;
    Line := BytesReadBytes(F, N);
    L.Append(Ob(Line));
    Size := Size + N;
    if (MaxSize > 0) and (Size >= MaxSize) then
      Break;
  end;
  Result := Res;
end;

function BytesIOReadInto(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  Buf: TBufInfo;
  Len, N: Int64;
begin
  F := TVmBytesIO(S);
  VmCore.ParseKw('readinto', A, ['buffer'], 1, 1, 1);
  IOWriteBuffer('readinto', 'argument', A.Arg(0), Buf);
  BytesCheckClosed(F);
  Len := Buf.Len;
  N := F.StringSize - F.Pos;
  if Len > N then
  begin
    Len := N;
    if Len < 0 then
      Len := 0;
  end;
  if Len > 0 then
    Move(F.Buf[F.Pos + 1], Buf.P^, Len);
  F.Pos := F.Pos + Len;
  Result := VmCore.NewInt(Len);
end;

function BytesIOTruncate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  P: TObjs;
  Size: Int64;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('truncate', A, ['size'], 0, 1, 1);
  BytesCheckClosed(F);
  BytesCheckExports(F);
  if (P[0] = nil) or (P[0] = VmCore.NoneO) then
    Size := F.Pos
  else
    Size := IOOptSsize(P[0], F.Pos);
  if Size < 0 then
    raise VmCore.ValueErr('negative size value ' + IntToStr(Size));
  if Size < F.StringSize then
  begin
    F.StringSize := Size;
    SetLength(F.Buf, Size);
  end;
  Result := VmCore.NewInt(Size);
end;

function BytesIOSeek(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  Pos: Int64;
  Wh: Integer;
begin
  F := TVmBytesIO(S);
  IONoKw(tyBytesIO, 'seek', A);
  VmCore.CheckPos('seek', A, 1, 2);
  Pos := VmCore.IndexInt(A.Arg(0));
  Wh := 0;
  if A.N > 1 then
    Wh := VmCore.IndexInt(A.Arg(1));
  BytesCheckClosed(F);
  if (Pos < 0) and (Wh = 0) then
    raise VmCore.ValueErr('negative seek value ' + IntToStr(Pos));
  if Wh = 1 then
  begin
    if Pos > High(Int64) - F.Pos then
      raise VmCore.OverflowErr('new position too large');
    Pos := Pos + F.Pos;
  end
  else if Wh = 2 then
  begin
    if Pos > High(Int64) - F.StringSize then
      raise VmCore.OverflowErr('new position too large');
    Pos := Pos + F.StringSize;
  end
  else if Wh <> 0 then
    raise VmCore.ValueErr(Format('invalid whence (%d, should be 0, 1 ' +
      'or 2)', [Wh]));
  if Pos < 0 then
    Pos := 0;
  F.Pos := Pos;
  Result := VmCore.NewInt(F.Pos);
end;

function BytesIOWrite(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  P: TObjs;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('write', A, ['b'], 1, 1, 1);
  Result := VmCore.NewInt(BytesWriteBytes(F, P[0]));
end;

function BytesIOWritelines(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  P: TObjs;
  It, Item: TRef;
begin
  F := TVmBytesIO(S);
  P := VmCore.ParseKw('writelines', A, ['lines'], 1, 1, 1);
  BytesCheckClosed(F);
  It := VmCore.Iter(P[0]);
  while True do
  begin
    Item := VmCore.IterNext(Ob(It));
    if Item = nil then
      Break;
    BytesWriteBytes(F, Ob(Item));
  end;
  Result := VmCore.None;
end;

function BytesIOClose(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
begin
  F := TVmBytesIO(S);
  VmCore.ParseKw('close', A, [], 0, 0, 0);
  BytesCheckExports(F);
  F.Closed := True;
  F.Buf := '';
  Result := VmCore.None;
end;

function BytesIOGetvalue(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
begin
  F := TVmBytesIO(S);
  VmCore.ParseKw('getvalue', A, [], 0, 0, 0);
  BytesCheckClosed(F);
  Result := VmCore.NewBytes(Copy(F.Buf, 1, F.StringSize));
end;

function BytesIOGetbuffer(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  BB: TVmBytesIOBuffer;
  R: TRef;
  N: Integer;
begin
  F := TVmBytesIO(S);
  IOClinicNoArgs('getbuffer', A);
  BytesCheckClosed(F);
  R := VmCore.Alloc(tyBytesIOBuffer);
  BB := TVmBytesIOBuffer(Ob(R));
  BB.Source := S;
  Ob(R).Track;
  N := Length(F.Buffers);
  SetLength(F.Buffers, N + 1);
  F.Buffers[N] := R;
  { a memoryview over the intermediate object, as in C }
  Result := VmCore.Call1(Ob(VmText.tyMemoryView), Ob(R));
end;

{ bytesio_iternext }
function BytesIOIterNext(S: TVmObj): TRef;
var
  F: TVmBytesIO;
  N: Int64;
begin
  F := TVmBytesIO(S);
  BytesCheckClosed(F);
  N := BytesScanEol(F, -1);
  if N = 0 then
    Exit(nil);
  Result := BytesReadBytes(F, N);
end;

{ bytesio_getstate }
function BytesIOGetstate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  Refs: TRefs;
  D: TRef;
begin
  F := TVmBytesIO(S);
  VmCore.CheckPos('__getstate__', A, 0, 0);
  SetLength(Refs, 3);
  Refs[0] := BytesIOGetvalue(S, A);
  Refs[1] := VmCore.NewInt(F.Pos);
  if F.FDict = nil then
    Refs[2] := VmCore.None
  else
  begin
    D := VmCore.DictOf(F.FDict).CopyDict;
    Refs[2] := D;
  end;
  Result := VmCore.NewTuple(Refs);
end;

{ bytesio_setstate }
function BytesIOSetstate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBytesIO;
  T: TVmTuple;
  Pos: Int64;
  D: TVmObj;
begin
  F := TVmBytesIO(S);
  VmCore.CheckPos('__setstate__', A, 1, 1);
  if not (A.Arg(0) is TVmTuple) then
    raise VmCore.TypeErr('_io.BytesIO.__setstate__ argument should be ' +
      '3-tuple, got ' + Copy(A.Arg(0).Typ.Name, 1, 200));
  T := TVmTuple(A.Arg(0));
  if T.Count < 3 then
    raise VmCore.TypeErr('_io.BytesIO.__setstate__ argument should be ' +
      '3-tuple, got ' + Copy(A.Arg(0).Typ.Name, 1, 200));
  BytesCheckExports(F);
  F.StringSize := 0;
  F.Pos := 0;
  BytesWriteBytes(F, Ob(T.A[0]));
  if not VmCore.IsInt(Ob(T.A[1])) then
    raise VmCore.TypeErr('second item of state must be an integer, ' +
      'not ' + Copy(Ob(T.A[1]).Typ.Name, 1, 200));
  Pos := VmCore.IntVal(Ob(T.A[1]));
  if Pos < 0 then
    raise VmCore.ValueErr('position value cannot be negative');
  F.Pos := Pos;
  D := Ob(T.A[2]);
  if D <> VmCore.NoneO then
  begin
    if not (D is TVmDict) then
      raise VmCore.TypeErr('third item of state should be a dict, ' +
        'got a ' + Copy(D.Typ.Name, 1, 200));
    VmCore.DictOf(VmCore.InstDict(S)).Assign(TVmDict(D));
  end;
  Result := VmCore.None;
end;

{ bytesio_sizeof: an approximation, see the header of the unit }
function BytesIOSizeof(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('__sizeof__', A, 0, 0);
  Result := VmCore.NewInt(80 + Length(TVmBytesIO(S).Buf));
end;

procedure MakeBytesIOTypes;
var
  T: TVmType;
begin
  { the intermediate object of getbuffer; it cannot be instantiated }
  tyBytesIOBuffer := VmCore.NewStatic('_io._BytesIOBuffer', nil,
    TVmBytesIOBuffer, [tfNoNew]);
  T := tyBytesIOBuffer;
  T.S[sBuffer] := @BytesIOBufGetBuffer;
  VmCore.ReadyType(T);

  tyBytesIO := VmCore.NewStatic('_io.BytesIO', tyBufferedIOBase,
    TVmBytesIO, [tfBase, tfDict, tfWeak]);
  T := tyBytesIO;
  T.S[sNew] := @BytesIONew;
  T.S[sInit] := @BytesIOInit;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @BytesIOIterNext;
  VmCore.AddMethod(T, 'readable', @BytesIOReadable, mkAny);
  VmCore.AddMethod(T, 'seekable', @BytesIOSeekable, mkAny);
  VmCore.AddMethod(T, 'writable', @BytesIOWritable, mkAny);
  VmCore.AddMethod(T, 'close', @BytesIOClose, mkAny);
  VmCore.AddMethod(T, 'flush', @BytesIOFlush, mkAny);
  VmCore.AddMethod(T, 'isatty', @BytesIOIsatty, mkAny);
  VmCore.AddMethod(T, 'tell', @BytesIOTell, mkAny);
  VmCore.AddMethod(T, 'write', @BytesIOWrite, mkAny);
  VmCore.AddMethod(T, 'writelines', @BytesIOWritelines, mkAny);
  VmCore.AddMethod(T, 'read', @BytesIORead, mkAny);
  VmCore.AddMethod(T, 'read1', @BytesIORead1, mkAny);
  VmCore.AddMethod(T, 'readinto', @BytesIOReadInto, mkAny);
  VmCore.AddMethod(T, 'readline', @BytesIOReadline, mkAny);
  VmCore.AddMethod(T, 'readlines', @BytesIOReadlines, mkAny);
  VmCore.AddMethod(T, 'getbuffer', @BytesIOGetbuffer, mkAny);
  VmCore.AddMethod(T, 'getvalue', @BytesIOGetvalue, mkAny);
  VmCore.AddMethod(T, 'seek', @BytesIOSeek, mkAny);
  VmCore.AddMethod(T, 'truncate', @BytesIOTruncate, mkAny);
  VmCore.AddMethod(T, '__getstate__', @BytesIOGetstate, mkAny);
  VmCore.AddMethod(T, '__setstate__', @BytesIOSetstate, mkAny);
  VmCore.AddMethod(T, '__sizeof__', @BytesIOSizeof, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @BytesIOClosedGet);
  T.Doc := 'Buffered I/O implementation using an in-memory bytes ' +
    'buffer.';
  VmCore.ReadyType(T);
end;

{ ---- IncrementalNewlineDecoder ---- }

const
  { the seennl flags of textio.c }
  NL_SEEN_CR = 1;
  NL_SEEN_LF = 2;
  NL_SEEN_CRLF = 4;
  NL_SEEN_ALL = 7;

type
  { the nldecoder_object of textio.c }
  TVmNlDecoder = class(TVmObj)
  public
    Decoder: TRef;      { None, or an incremental decoder }
    Errors: TRef;
    PendingCr: Boolean;
    Translate: Boolean;
    SeenNl: Integer;
    Initialized: Boolean;
  end;

var
  tyNlDecoder: TVmType;

procedure NlCheckInit(D: TVmNlDecoder);
begin
  if not D.Initialized then
    raise VmCore.ValueErr('IncrementalNewlineDecoder.__init__() ' +
      'not called');
end;

function NlDecoderNew(T: TVmType; const A: TArgs): TRef;
var
  D: TVmNlDecoder;
begin
  Result := VmCore.Alloc(T);
  D := TVmNlDecoder(Ob(Result));
  D.Initialized := False;
  D.PendingCr := False;
  D.SeenNl := 0;
  Ob(Result).Track;
end;

procedure NlDecoderInit(S: TVmObj; const A: TArgs);
var
  D: TVmNlDecoder;
  P: TObjs;
begin
  D := TVmNlDecoder(S);
  P := VmCore.ParseKw('IncrementalNewlineDecoder', A,
    ['decoder', 'translate', 'errors'], 2, 0, 3);
  D.Decoder := P[0];
  D.Translate := VmCore.Truth(P[1]);
  if P[2] = nil then
    D.Errors := VmCore.NewStr('strict')
  else
    D.Errors := P[2];
  D.SeenNl := 0;
  D.PendingCr := False;
  D.Initialized := True;
end;

{ _PyIncrementalNewlineDecoder_decode }
function NlDecoderDecode(D: TVmNlDecoder; Input: TVmObj;
  Final: Boolean): TRef;
var
  Out: TRef;
  T, U: string;
  I, Seen: Integer;
  C: Integer;
begin
  NlCheckInit(D);
  if Ob(D.Decoder) <> VmCore.NoneO then
    Out := VmCore.CallMethod(Ob(D.Decoder), 'decode', [Input,
      Ob(VmCore.NewBool(Final))])
  else
    Out := Input;
  if not VmCore.IsStr(Ob(Out)) then
    raise VmCore.TypeErr('decoder should return a string result, ' +
      'not ''' + Copy(Ob(Out).Typ.Name, 1, 200) + '''');
  T := VmCore.SOf(Ob(Out));
  if D.PendingCr and (Final or (Length(T) > 0)) then
  begin
    T := #13 + T;
    D.PendingCr := False;
  end;
  if not Final and (Length(T) > 0) and (T[Length(T)] = #13) then
  begin
    SetLength(T, Length(T) - 1);
    D.PendingCr := True;
  end;
  { record the newlines seen, and translate if desired, in one pass }
  Seen := D.SeenNl;
  if D.Translate then
  begin
    U := '';
    I := 1;
    while I <= Length(T) do
    begin
      C := Ord(T[I]);
      if C = 10 then
      begin
        U := U + #10;
        Seen := Seen or NL_SEEN_LF;
      end
      else if C = 13 then
      begin
        if (I < Length(T)) and (T[I + 1] = #10) then
        begin
          Inc(I);
          Seen := Seen or NL_SEEN_CRLF;
        end
        else
          Seen := Seen or NL_SEEN_CR;
        U := U + #10;
      end
      else
        U := U + T[I];
      Inc(I);
    end;
    T := U;
  end
  else
  begin
    I := 1;
    while I <= Length(T) do
    begin
      C := Ord(T[I]);
      if C = 10 then
        Seen := Seen or NL_SEEN_LF
      else if C = 13 then
      begin
        if (I < Length(T)) and (T[I + 1] = #10) then
        begin
          Inc(I);
          Seen := Seen or NL_SEEN_CRLF;
        end
        else
          Seen := Seen or NL_SEEN_CR;
      end;
      Inc(I);
    end;
  end;
  D.SeenNl := Seen;
  Result := VmCore.NewStr(T);
end;

function NlDecoderDecodeM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Final: Boolean;
begin
  P := VmCore.ParseKw('decode', A, ['input', 'final'], 1, 0, 2);
  Final := False;
  if P[1] <> nil then
    Final := VmCore.Truth(P[1]);
  Result := NlDecoderDecode(TVmNlDecoder(S), P[0], Final);
end;

function NlDecoderGetstate(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmNlDecoder;
  Buf: TRef;
  Flag: Int64;
  St: TRef;
  T: TVmTuple;
  Refs: TRefs;
begin
  D := TVmNlDecoder(S);
  VmCore.ParseKw('getstate', A, [], 0, 0, 0);
  NlCheckInit(D);
  Flag := 0;
  if Ob(D.Decoder) <> VmCore.NoneO then
  begin
    St := VmCore.CallMethod(Ob(D.Decoder), 'getstate', []);
    if not (Ob(St) is TVmTuple) then
      raise VmCore.TypeErr('illegal decoder state');
    T := TVmTuple(Ob(St));
    if T.Count <> 2 then
      raise VmCore.TypeErr('illegal decoder state');
    Buf := T.A[0];
    Flag := VmCore.IntVal(Ob(T.A[1]));
  end
  else
    Buf := VmCore.NewBytes('');
  Flag := Flag * 2;
  if D.PendingCr then
    Flag := Flag + 1;
  SetLength(Refs, 2);
  Refs[0] := Buf;
  Refs[1] := VmCore.NewInt(Flag);
  Result := VmCore.NewTuple(Refs);
end;

function NlDecoderSetstate(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmNlDecoder;
  P: TObjs;
  T: TVmTuple;
  Flag: Int64;
  Refs: TRefs;
  Inner: TRef;
begin
  D := TVmNlDecoder(S);
  P := VmCore.ParseKw('setstate', A, ['state'], 1, 1, 1);
  NlCheckInit(D);
  if not (P[0] is TVmTuple) then
    raise VmCore.TypeErr('state argument must be a tuple');
  T := TVmTuple(P[0]);
  if T.Count <> 2 then
    raise VmCore.TypeErr('setstate(): illegal state argument');
  Flag := VmCore.IntVal(Ob(T.A[1]));
  D.PendingCr := (Flag and 1) <> 0;
  Flag := Flag div 2;
  if Ob(D.Decoder) <> VmCore.NoneO then
  begin
    SetLength(Refs, 2);
    Refs[0] := T.A[0];
    Refs[1] := VmCore.NewInt(Flag);
    Inner := VmCore.NewTuple(Refs);
    SetLength(Refs, 1);
    Refs[0] := Inner;
    Result := VmCore.CallRefs(Ob(VmCore.GetAttrS(Ob(D.Decoder),
      'setstate')), Refs);
  end
  else
    Result := VmCore.None;
end;

function NlDecoderReset(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmNlDecoder;
begin
  D := TVmNlDecoder(S);
  VmCore.ParseKw('reset', A, [], 0, 0, 0);
  NlCheckInit(D);
  D.SeenNl := 0;
  D.PendingCr := False;
  if Ob(D.Decoder) <> VmCore.NoneO then
    Result := VmCore.CallMethod(Ob(D.Decoder), 'reset', [])
  else
    Result := VmCore.None;
end;

function NlDecoderNewlinesGet(S: TVmObj): TRef;
var
  D: TVmNlDecoder;
  Refs: TRefs;
begin
  D := TVmNlDecoder(S);
  NlCheckInit(D);
  case D.SeenNl of
    NL_SEEN_CR:
      Result := VmCore.NewStr(#13);
    NL_SEEN_LF:
      Result := VmCore.NewStr(#10);
    NL_SEEN_CRLF:
      Result := VmCore.NewStr(#13#10);
    NL_SEEN_CR + NL_SEEN_LF:
      begin
        SetLength(Refs, 2);
        Refs[0] := VmCore.NewStr(#13);
        Refs[1] := VmCore.NewStr(#10);
        Result := VmCore.NewTuple(Refs);
      end;
    NL_SEEN_CR + NL_SEEN_CRLF:
      begin
        SetLength(Refs, 2);
        Refs[0] := VmCore.NewStr(#13);
        Refs[1] := VmCore.NewStr(#13#10);
        Result := VmCore.NewTuple(Refs);
      end;
    NL_SEEN_LF + NL_SEEN_CRLF:
      begin
        SetLength(Refs, 2);
        Refs[0] := VmCore.NewStr(#10);
        Refs[1] := VmCore.NewStr(#13#10);
        Result := VmCore.NewTuple(Refs);
      end;
    NL_SEEN_ALL:
      begin
        SetLength(Refs, 3);
        Refs[0] := VmCore.NewStr(#13);
        Refs[1] := VmCore.NewStr(#10);
        Refs[2] := VmCore.NewStr(#13#10);
        Result := VmCore.NewTuple(Refs);
      end;
    else
      Result := VmCore.None;
  end;
end;

procedure MakeNlDecoderType;
var
  T: TVmType;
begin
  tyNlDecoder := VmCore.NewStatic('_io.IncrementalNewlineDecoder', nil,
    TVmNlDecoder, [tfBase, tfDict, tfWeak]);
  T := tyNlDecoder;
  T.S[sNew] := @NlDecoderNew;
  T.S[sInit] := @NlDecoderInit;
  VmCore.AddMethod(T, 'decode', @NlDecoderDecodeM, mkAny);
  VmCore.AddMethod(T, 'getstate', @NlDecoderGetstate, mkAny);
  VmCore.AddMethod(T, 'setstate', @NlDecoderSetstate, mkAny);
  VmCore.AddMethod(T, 'reset', @NlDecoderReset, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'newlines', @NlDecoderNewlinesGet);
  T.Doc := 'Codec used when reading a file in universal newlines mode.'#10#10 +
    'It wraps another incremental decoder, translating \r\n and \r into ' +
    '\n. It also records the types of newlines encountered.  When used ' +
    'with translate=False, it ensures that the newline sequence is ' +
    'returned in one piece. When used with decoder=None, it expects ' +
    'unicode strings as decode input and translates newlines without ' +
    'first invoking an external decoder.';
  VmCore.ReadyType(T);
end;

{ ---- StringIO ---- }

type
  { the stringio of stringio.c, with the buffer as code points.
    The accumulating writer state of the C code is not kept: the
    buffer is always realized, which is observably the same. }
  TVmStringIO = class(TVmTextIOBase)
  public
    Buf: TIntArray;
    Pos: Int64;
    StringSize: Int64;
    Ok: Boolean;
    Closed: Boolean;
    ReadUniversal: Boolean;
    ReadTranslate: Boolean;
    Decoder: TRef;       { a TVmNlDecoder, or nil }
    ReadNl: TRef;        { a str, or nil }
    WriteNl: TRef;       { a str, or nil }
  end;

var
  tyStringIO: TVmType;

procedure StrCheckInit(F: TVmStringIO);
begin
  if not F.Ok then
    raise VmCore.ValueErr('I/O operation on uninitialized object');
end;

procedure StrCheckClosed(F: TVmStringIO);
begin
  if F.Closed then
    raise VmCore.ValueErr('I/O operation on closed file');
end;

{ write_str of stringio.c }
procedure StrWriteStr(F: TVmStringIO; Obj: TVmObj);
var
  Decoded: TRef;
  T: string;
  Cps: TIntArray;
  Len, I: Int64;
begin
  if F.Decoder <> nil then
    Decoded := NlDecoderDecode(TVmNlDecoder(Ob(F.Decoder)), Obj, True)
  else
    Decoded := Obj;
  T := VmCore.SOf(Ob(Decoded));
  if F.WriteNl <> nil then
    T := StringReplace(T, #10, VmCore.SOf(Ob(F.WriteNl)),
      [rfReplaceAll]);
  Cps := PyStr.CodePoints(T);
  Len := Length(Cps);
  if F.Pos > High(Int64) - Len then
    raise VmCore.OverflowErr('new position too large');
  if F.Pos + Len > Length(F.Buf) then
    SetLength(F.Buf, F.Pos + Len);
  if F.Pos > F.StringSize then
    { pad with null characters between the end and the position }
    for I := F.StringSize to F.Pos - 1 do
      F.Buf[I] := 0;
  for I := 0 to Len - 1 do
    F.Buf[F.Pos + I] := Cps[I];
  F.Pos := F.Pos + Len;
  if F.StringSize < F.Pos then
    F.StringSize := F.Pos;
end;

{ _io_StringIO___init___impl }
procedure StringIOInit(S: TVmObj; const A: TArgs);
var
  F: TVmStringIO;
  P: TObjs;
  Newline: string;
  HasNl: Boolean;
  R: TRef;
  Refs: TRefs;
begin
  F := TVmStringIO(S);
  P := VmCore.ParseKw('StringIO', A, ['initial_value', 'newline'],
    0, 0, 2);
  { the newline argument: None, or '', '\n', '\r', '\r\n' }
  HasNl := True;
  Newline := #10;
  if P[1] = VmCore.NoneO then
    HasNl := False
  else if P[1] <> nil then
  begin
    if not VmCore.IsStr(P[1]) then
      raise VmCore.TypeErr('newline must be str or None, not ' +
        Copy(P[1].Typ.Name, 1, 200));
    Newline := VmCore.SOf(P[1]);
  end;
  if HasNl and (Newline <> '') and (Newline <> #10) and
    (Newline <> #13) and (Newline <> #13#10) then
    raise VmCore.ValueErr('illegal newline value: ' +
      VmCore.ReprS(P[1]));
  if (P[0] <> nil) and (P[0] <> VmCore.NoneO) and
    not VmCore.IsStr(P[0]) then
    raise VmCore.TypeErr('initial_value must be str or None, not ' +
      Copy(P[0].Typ.Name, 1, 200));

  F.Ok := False;
  F.ReadNl := nil;
  F.WriteNl := nil;
  F.Decoder := nil;
  if HasNl then
    F.ReadNl := VmCore.NewStr(Newline);
  F.ReadUniversal := (not HasNl) or (Newline = '');
  F.ReadTranslate := not HasNl;
  if HasNl and (Newline <> '') and (Newline[1] = #13) then
    F.WriteNl := F.ReadNl;
  if F.ReadUniversal then
  begin
    { IncrementalNewlineDecoder(None, readtranslate) }
    SetLength(Refs, 2);
    Refs[0] := VmCore.None;
    Refs[1] := VmCore.NewBool(F.ReadTranslate);
    R := VmCore.CallRefs(Ob(tyNlDecoder), Refs);
    F.Decoder := R;
  end;
  F.StringSize := 0;
  F.Buf := nil;
  if (P[0] <> nil) and (P[0] <> VmCore.NoneO) and
    (VmCore.SOf(P[0]) <> '') then
    StrWriteStr(F, P[0]);
  F.Pos := 0;
  F.Closed := False;
  F.Ok := True;
end;

function StringIONew(T: TVmType; const A: TArgs): TRef;
var
  F: TVmStringIO;
begin
  Result := VmCore.Alloc(T);
  F := TVmStringIO(Ob(Result));
  F.Ok := False;
  F.Closed := False;
  F.Pos := 0;
  F.StringSize := 0;
  Ob(Result).Track;
end;

function StringIOClosedGet(S: TVmObj): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  StrCheckInit(F);
  Result := VmCore.NewBool(F.Closed);
end;

function StringIONewlinesGet(S: TVmObj): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  StrCheckInit(F);
  StrCheckClosed(F);
  if F.Decoder = nil then
    Result := VmCore.None
  else
    Result := VmCore.GetAttrS(Ob(F.Decoder), 'newlines');
end;

function StringIOLineBufferingGet(S: TVmObj): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  StrCheckInit(F);
  StrCheckClosed(F);
  Result := VmCore.NewBool(False);
end;

function StringIOGetvalue(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  Cps: TIntArray;
begin
  F := TVmStringIO(S);
  VmCore.ParseKw('getvalue', A, [], 0, 0, 0);
  StrCheckInit(F);
  StrCheckClosed(F);
  Cps := Copy(F.Buf, 0, F.StringSize);
  Result := VmCore.NewStr(PyStr.FromCodePoints(Cps));
end;

function StringIOTell(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  VmCore.ParseKw('tell', A, [], 0, 0, 0);
  StrCheckInit(F);
  StrCheckClosed(F);
  Result := VmCore.NewInt(F.Pos);
end;

function StringIORead(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  P: TObjs;
  Size, N: Int64;
  Cps: TIntArray;
begin
  F := TVmStringIO(S);
  P := VmCore.ParseKw('read', A, ['size'], 0, 1, 1);
  Size := -1;
  if P[0] <> nil then
    Size := IOOptSsize(P[0], -1);
  StrCheckInit(F);
  StrCheckClosed(F);
  N := F.StringSize - F.Pos;
  if (Size < 0) or (Size > N) then
  begin
    Size := N;
    if Size < 0 then
      Size := 0;
  end;
  Cps := Copy(F.Buf, F.Pos, Size);
  F.Pos := F.Pos + Size;
  Result := VmCore.NewStr(PyStr.FromCodePoints(Cps));
end;

{ _PyIO_find_line_ending of textio.c, over code points; returns the
  length of the line, or -1 when there is no line ending }
function StrFindLineEnding(F: TVmStringIO; Start, Len: Int64): Int64;
var
  I, N: Int64;
  C: Integer;
  Nl: TIntArray;
  J: Integer;
  Found: Boolean;
begin
  if F.ReadTranslate then
  begin
    { only search for \n }
    for I := Start to Start + Len - 1 do
      if F.Buf[I] = 10 then
        Exit(I - Start + 1);
    Exit(-1);
  end;
  if F.ReadUniversal then
  begin
    I := Start;
    while I < Start + Len do
    begin
      C := F.Buf[I];
      if C = 10 then
        Exit(I - Start + 1);
      if C = 13 then
      begin
        if (I + 1 < Start + Len) and (F.Buf[I + 1] = 10) then
          Exit(I - Start + 2);
        Exit(I - Start + 1);
      end;
      Inc(I);
    end;
    Exit(-1);
  end;
  { non-universal: match readnl }
  Nl := TVmStr(Ob(F.ReadNl)).Cps;
  N := Length(Nl);
  if N = 1 then
  begin
    for I := Start to Start + Len - 1 do
      if F.Buf[I] = Nl[0] then
        Exit(I - Start + 1);
    Exit(-1);
  end;
  I := Start;
  while I + N <= Start + Len do
  begin
    Found := True;
    for J := 0 to N - 1 do
      if F.Buf[I + J] <> Nl[J] then
      begin
        Found := False;
        Break;
      end;
    if Found then
      Exit(I - Start + N);
    Inc(I);
  end;
  Result := -1;
end;

{ _stringio_readline }
function StrReadline(F: TVmStringIO; Limit: Int64): TRef;
var
  Len, N: Int64;
  Cps: TIntArray;
begin
  if F.Pos >= F.StringSize then
    Exit(VmCore.NewStr(''));
  if (Limit < 0) or (Limit > F.StringSize - F.Pos) then
    Limit := F.StringSize - F.Pos;
  Len := StrFindLineEnding(F, F.Pos, Limit);
  if Len < 0 then
    Len := Limit;
  Cps := Copy(F.Buf, F.Pos, Len);
  F.Pos := F.Pos + Len;
  Result := VmCore.NewStr(PyStr.FromCodePoints(Cps));
end;

function StringIOReadline(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  P: TObjs;
  Size: Int64;
begin
  F := TVmStringIO(S);
  P := VmCore.ParseKw('readline', A, ['size'], 0, 1, 1);
  Size := -1;
  if P[0] <> nil then
    Size := IOOptSsize(P[0], -1);
  StrCheckInit(F);
  StrCheckClosed(F);
  Result := StrReadline(F, Size);
end;

function StringIOIterNext(S: TVmObj): TRef;
var
  F: TVmStringIO;
  Line: TRef;
begin
  F := TVmStringIO(S);
  StrCheckInit(F);
  StrCheckClosed(F);
  Line := StrReadline(F, -1);
  if VmCore.LenOf(Ob(Line)) = 0 then
    Exit(nil);
  Result := Line;
end;

function StringIOTruncate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  P: TObjs;
  Size: Int64;
begin
  F := TVmStringIO(S);
  P := VmCore.ParseKw('truncate', A, ['pos'], 0, 1, 1);
  StrCheckInit(F);
  StrCheckClosed(F);
  if (P[0] = nil) or (P[0] = VmCore.NoneO) then
    Size := F.Pos
  else
    Size := IOOptSsize(P[0], F.Pos);
  if Size < 0 then
    raise VmCore.ValueErr('Negative size value ' + IntToStr(Size));
  if Size < F.StringSize then
  begin
    SetLength(F.Buf, Size);
    F.StringSize := Size;
  end;
  Result := VmCore.NewInt(Size);
end;

function StringIOSeek(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  Pos: Int64;
  Wh: Integer;
begin
  F := TVmStringIO(S);
  IONoKw(tyStringIO, 'seek', A);
  VmCore.CheckPos('seek', A, 1, 2);
  Pos := VmCore.IndexInt(A.Arg(0));
  Wh := 0;
  if A.N > 1 then
    Wh := VmCore.IndexInt(A.Arg(1));
  StrCheckInit(F);
  StrCheckClosed(F);
  if (Wh <> 0) and (Wh <> 1) and (Wh <> 2) then
    raise VmCore.ValueErr(Format('Invalid whence (%d, should be 0, 1 ' +
      'or 2)', [Wh]))
  else if (Pos < 0) and (Wh = 0) then
    raise VmCore.ValueErr('Negative seek position ' + IntToStr(Pos))
  else if (Wh <> 0) and (Pos <> 0) then
    raise VmCore.ErrOf(VmCore.exOSError,
      'Can''t do nonzero cur-relative seeks');
  if Wh = 1 then
    Pos := F.Pos
  else if Wh = 2 then
    Pos := F.StringSize;
  F.Pos := Pos;
  Result := VmCore.NewInt(F.Pos);
end;

function StringIOWrite(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  P: TObjs;
  Size: Int64;
begin
  F := TVmStringIO(S);
  P := VmCore.ParseKw('write', A, ['s'], 1, 1, 1);
  StrCheckInit(F);
  if not VmCore.IsStr(P[0]) then
    raise VmCore.TypeErr('string argument expected, got ''' +
      Copy(P[0].Typ.Name, 1, 50) + '''');
  StrCheckClosed(F);
  Size := TVmStr(P[0]).Len;
  if Size > 0 then
    StrWriteStr(F, P[0]);
  Result := VmCore.NewInt(Size);
end;

function StringIOClose(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  VmCore.ParseKw('close', A, [], 0, 0, 0);
  F.Closed := True;
  F.Buf := nil;
  F.StringSize := 0;
  F.ReadNl := nil;
  F.WriteNl := nil;
  F.Decoder := nil;
  Result := VmCore.None;
end;

function StringIOReadable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  VmCore.ParseKw('readable', A, [], 0, 0, 0);
  StrCheckInit(F);
  StrCheckClosed(F);
  Result := VmCore.NewBool(True);
end;

function StringIOWritable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  VmCore.ParseKw('writable', A, [], 0, 0, 0);
  StrCheckInit(F);
  StrCheckClosed(F);
  Result := VmCore.NewBool(True);
end;

function StringIOSeekable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
begin
  F := TVmStringIO(S);
  VmCore.ParseKw('seekable', A, [], 0, 0, 0);
  StrCheckInit(F);
  StrCheckClosed(F);
  Result := VmCore.NewBool(True);
end;

{ stringio_getstate }
function StringIOGetstate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  Refs: TRefs;
  D: TRef;
begin
  F := TVmStringIO(S);
  VmCore.CheckPos('__getstate__', A, 0, 0);
  SetLength(Refs, 4);
  Refs[0] := StringIOGetvalue(S, A);
  if F.ReadNl = nil then
    Refs[1] := VmCore.None
  else
    Refs[1] := F.ReadNl;
  Refs[2] := VmCore.NewInt(F.Pos);
  if F.FDict = nil then
    Refs[3] := VmCore.None
  else
  begin
    D := VmCore.DictOf(F.FDict).CopyDict;
    Refs[3] := D;
  end;
  Result := VmCore.NewTuple(Refs);
end;

{ stringio_setstate }
function StringIOSetstate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmStringIO;
  T: TVmTuple;
  Pos: Int64;
  D: TVmObj;
  Cps: TIntArray;
  Refs: TRefs;
begin
  F := TVmStringIO(S);
  VmCore.CheckPos('__setstate__', A, 1, 1);
  StrCheckClosed(F);
  if not (A.Arg(0) is TVmTuple) then
    raise VmCore.TypeErr('_io.StringIO.__setstate__ argument should ' +
      'be 4-tuple, got ' + Copy(A.Arg(0).Typ.Name, 1, 200));
  T := TVmTuple(A.Arg(0));
  if T.Count < 4 then
    raise VmCore.TypeErr('_io.StringIO.__setstate__ argument should ' +
      'be 4-tuple, got ' + Copy(A.Arg(0).Typ.Name, 1, 200));
  { __init__ with the first two items }
  SetLength(Refs, 2);
  Refs[0] := T.A[0];
  Refs[1] := T.A[1];
  StringIOInit(S, VmCore.MakeArgs(Refs, 2, nil));
  { replace the buffer with the value, without translation }
  if VmCore.IsStr(Ob(T.A[0])) then
  begin
    Cps := TVmStr(Ob(T.A[0])).Cps;
    F.Buf := Copy(Cps, 0, Length(Cps));
    F.StringSize := Length(Cps);
  end
  else
    F.StringSize := 0;
  if not VmCore.IsInt(Ob(T.A[2])) then
    raise VmCore.TypeErr('third item of state must be an integer, ' +
      'got ' + Copy(Ob(T.A[2]).Typ.Name, 1, 200));
  Pos := VmCore.IntVal(Ob(T.A[2]));
  if Pos < 0 then
    raise VmCore.ValueErr('position value cannot be negative');
  F.Pos := Pos;
  D := Ob(T.A[3]);
  if D <> VmCore.NoneO then
  begin
    if not (D is TVmDict) then
      raise VmCore.TypeErr('fourth item of state should be a dict, ' +
        'got a ' + Copy(D.Typ.Name, 1, 200));
    VmCore.DictOf(VmCore.InstDict(S)).Assign(TVmDict(D));
  end;
  Result := VmCore.None;
end;

procedure MakeStringIOType;
var
  T: TVmType;
begin
  tyStringIO := VmCore.NewStatic('_io.StringIO', tyTextIOBase,
    TVmStringIO, [tfBase, tfDict, tfWeak]);
  T := tyStringIO;
  T.S[sNew] := @StringIONew;
  T.S[sInit] := @StringIOInit;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @StringIOIterNext;
  VmCore.AddMethod(T, 'close', @StringIOClose, mkAny);
  VmCore.AddMethod(T, 'getvalue', @StringIOGetvalue, mkAny);
  VmCore.AddMethod(T, 'read', @StringIORead, mkAny);
  VmCore.AddMethod(T, 'readline', @StringIOReadline, mkAny);
  VmCore.AddMethod(T, 'tell', @StringIOTell, mkAny);
  VmCore.AddMethod(T, 'truncate', @StringIOTruncate, mkAny);
  VmCore.AddMethod(T, 'seek', @StringIOSeek, mkAny);
  VmCore.AddMethod(T, 'write', @StringIOWrite, mkAny);
  VmCore.AddMethod(T, 'seekable', @StringIOSeekable, mkAny);
  VmCore.AddMethod(T, 'readable', @StringIOReadable, mkAny);
  VmCore.AddMethod(T, 'writable', @StringIOWritable, mkAny);
  VmCore.AddMethod(T, '__getstate__', @StringIOGetstate, mkAny);
  VmCore.AddMethod(T, '__setstate__', @StringIOSetstate, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @StringIOClosedGet);
  VmCore.AddGet(T, 'newlines', @StringIONewlinesGet);
  VmCore.AddGet(T, 'line_buffering', @StringIOLineBufferingGet);
  T.Doc := 'Text I/O implementation using an in-memory buffer.'#10#10 +
    'The initial_value argument sets the value of object.  The newline ' +
    'argument is like the one of TextIOWrapper''s constructor.';
  VmCore.ReadyType(T);
end;

{ ---- BufferedReader, BufferedWriter, BufferedRandom ---- }

type
  { the buffered of bufferedio.c, shared by BufferedReader,
    BufferedWriter and BufferedRandom.  The lock of the C code is a
    busy flag here: the machine runs one thread, and the flag keeps
    the reentrancy check. }
  TVmBuffered = class(TVmBufferedIOBase)
  public
    Raw: TRef;
    Ok: Boolean;
    Detached: Boolean;
    Readable, Writable: Boolean;
    Finalizing: Boolean;
    Busy: Boolean;
    AbsPos: Int64;         { -1 when unknown }
    Buffer: RawByteString;
    Pos, RawPos, ReadEnd, WritePos, WriteEnd: Int64;
    BufferSize: Integer;
    BufferMask: Int64;     { BufferSize - 1 when a power of 2, else 0 }
  end;

  { the rwpair of bufferedio.c }
  TVmRWPair = class(TVmBufferedIOBase)
  public
    Reader: TRef;
    Writer: TRef;
  end;

var
  tyBufferedReader, tyBufferedWriter, tyBufferedRandom,
    tyBufferedRWPair: TVmType;

{ the macros of bufferedio.c }
function BufReadahead(F: TVmBuffered): Int64;
begin
  if F.Readable and (F.ReadEnd <> -1) then
    Result := F.ReadEnd - F.Pos
  else
    Result := 0;
end;

function BufValidRead(F: TVmBuffered): Boolean;
begin
  Result := F.Readable and (F.ReadEnd <> -1);
end;

function BufValidWrite(F: TVmBuffered): Boolean;
begin
  Result := F.Writable and (F.WriteEnd <> -1);
end;

function BufRawOffset(F: TVmBuffered): Int64;
begin
  if (BufValidRead(F) or BufValidWrite(F)) and (F.RawPos >= 0) then
    Result := F.RawPos - F.Pos
  else
    Result := 0;
end;

procedure BufCheckInit(F: TVmBuffered);
begin
  if not F.Ok then
  begin
    if F.Detached then
      raise VmCore.ValueErr('raw stream has been detached')
    else
      raise VmCore.ValueErr('I/O operation on uninitialized object');
  end;
end;

function BufIsClosed(F: TVmBuffered): Boolean;
var
  R: TRef;
begin
  if F.Buffer = '' then
    Exit(True);
  R := VmCore.TryAttrS(Ob(F.Raw), 'closed');
  Result := (R <> nil) and VmCore.Truth(Ob(R));
end;

procedure BufCheckClosed(F: TVmBuffered; const Msg: string);
begin
  if BufIsClosed(F) and (BufReadahead(F) = 0) then
    raise VmCore.ValueErr(Msg);
end;

procedure BufEnter(F: TVmBuffered);
begin
  if F.Busy then
    raise VmCore.ErrOf(VmCore.exRuntimeError, 'reentrant call inside ' +
      VmCore.ReprS(F));
  F.Busy := True;
end;

procedure BufLeave(F: TVmBuffered);
begin
  F.Busy := False;
end;

procedure BufAdjustPosition(F: TVmBuffered; NewPos: Int64);
begin
  F.Pos := NewPos;
  if BufValidRead(F) and (F.ReadEnd < F.Pos) then
    F.ReadEnd := F.Pos;
end;

function BufMinusLastBlock(F: TVmBuffered; Size: Int64): Int64;
begin
  if F.BufferMask <> 0 then
    Result := Size and not F.BufferMask
  else
    Result := F.BufferSize * (Size div F.BufferSize);
end;

{ _buffered_raw_tell }
function BufRawTell(F: TVmBuffered): Int64;
var
  R: TRef;
  N: Int64;
begin
  if F.AbsPos <> -1 then
    Exit(F.AbsPos);
  R := VmCore.CallMethod(Ob(F.Raw), 'tell', []);
  N := VmCore.IntVal(Ob(R));
  if N < 0 then
    raise VmCore.ErrOf(VmCore.exOSError,
      'Raw stream returned invalid position ' + IntToStr(N));
  F.AbsPos := N;
  Result := N;
end;

{ _buffered_raw_seek }
function BufRawSeek(F: TVmBuffered; Target: Int64;
  Whence: Integer): Int64;
var
  R: TRef;
  N: Int64;
begin
  R := VmCore.CallMethod(Ob(F.Raw), 'seek',
    [Ob(VmCore.NewInt(Target)), Ob(VmCore.NewInt(Whence))]);
  N := VmCore.IntVal(Ob(R));
  if N < 0 then
    raise VmCore.ErrOf(VmCore.exOSError,
      'Raw stream returned invalid position ' + IntToStr(N));
  F.AbsPos := N;
  Result := N;
end;

{ _buffered_init }
procedure BufInit(F: TVmBuffered);
var
  N: Int64;
begin
  if F.BufferSize <= 0 then
    raise VmCore.ValueErr('buffer size must be strictly positive');
  SetLength(F.Buffer, F.BufferSize);
  { find out whether buffer_size is a power of 2 }
  N := F.BufferSize - 1;
  while (N and 1) <> 0 do
    N := N shr 1;
  if N = 0 then
    F.BufferMask := F.BufferSize - 1
  else
    F.BufferMask := 0;
  F.AbsPos := -1;
  try
    BufRawTell(F);
  except
    on E: EVmError do
      F.AbsPos := -1;
  end;
end;

{ _bufferedreader_raw_read: read up to Len bytes from the raw stream
  into Dest at DestPos (0-based); -2 when the read would block }
function BufRawRead(F: TVmBuffered; var Dest: RawByteString;
  DestPos: Int64; Len: Int64): Int64;
var
  Tmp: RawByteString;
  BA, R: TRef;
  N: Int64;
  B: TBufInfo;
begin
  if Len <= 0 then
    Exit(0);
  SetLength(Tmp, Len);
  BA := VmText.NewByteArray(Tmp);
  R := VmCore.CallMethod(Ob(F.Raw), 'readinto', [Ob(BA)]);
  if Ob(R) = VmCore.NoneO then
    Exit(-2);
  try
    N := VmCore.IntVal(Ob(R));
  except
    on E: EVmError do
      raise VmCore.ErrOf(VmCore.exOSError, 'raw readinto() failed');
  end;
  if (N < 0) or (N > Len) then
    raise VmCore.ErrOf(VmCore.exOSError, Format('raw readinto() returned ' +
      'invalid length %d (should have been between 0 and %d)', [N, Len]));
  if N > 0 then
  begin
    VmCore.GetBuffer(Ob(BA), B);
    Move(B.P^, Dest[DestPos + 1], N);
    if F.AbsPos <> -1 then
      F.AbsPos := F.AbsPos + N;
  end;
  Result := N;
end;

{ read from the raw stream directly into the caller's buffer at
  offset Written; -2 when the read would block }
function BufRawReadIntoBuf(F: TVmBuffered; var Buf: TBufInfo;
  Written: Int64; Len: Int64): Int64;
var
  Tmp: RawByteString;
  BA, R: TRef;
  N: Int64;
  B2: TBufInfo;
begin
  SetLength(Tmp, Len);
  BA := VmText.NewByteArray(Tmp);
  R := VmCore.CallMethod(Ob(F.Raw), 'readinto', [Ob(BA)]);
  if Ob(R) = VmCore.NoneO then
    Exit(-2);
  try
    N := VmCore.IntVal(Ob(R));
  except
    on E: EVmError do
      raise VmCore.ErrOf(VmCore.exOSError, 'raw readinto() failed');
  end;
  if (N < 0) or (N > Len) then
    raise VmCore.ErrOf(VmCore.exOSError, Format('raw readinto() returned ' +
      'invalid length %d (should have been between 0 and %d)', [N, Len]));
  if N > 0 then
  begin
    VmCore.GetBuffer(Ob(BA), B2);
    Move(B2.P^, Buf.P[Written], N);
    if F.AbsPos <> -1 then
      F.AbsPos := F.AbsPos + N;
  end;
  Result := N;
end;

{ _bufferedwriter_raw_write: write Len bytes from Src at SrcPos
  (0-based) to the raw stream; -2 when the write would block }
function BufRawWrite(F: TVmBuffered; const Src: RawByteString;
  SrcPos: Int64; Len: Int64): Int64;
var
  R: TRef;
  N: Int64;
begin
  if Len <= 0 then
    Exit(0);
  R := VmCore.CallMethod(Ob(F.Raw), 'write',
    [Ob(VmCore.NewBytes(Copy(Src, SrcPos + 1, Len)))]);
  if Ob(R) = VmCore.NoneO then
    Exit(-2);
  try
    N := VmCore.IntVal(Ob(R));
  except
    on E: EVmError do
      raise VmCore.ErrOf(VmCore.exOSError, 'raw write() failed');
  end;
  if (N < 0) or (N > Len) then
    raise VmCore.ErrOf(VmCore.exOSError, Format('raw write() returned ' +
      'invalid length %d (should have been between 0 and %d)', [N, Len]));
  if N > 0 then
    if F.AbsPos <> -1 then
      F.AbsPos := F.AbsPos + N;
  Result := N;
end;

procedure BufReaderResetBuf(F: TVmBuffered);
begin
  F.ReadEnd := -1;
end;

procedure BufWriterResetBuf(F: TVmBuffered);
begin
  F.WritePos := 0;
  F.WriteEnd := -1;
end;

{ _bufferedreader_fill_buffer }
function BufFillBuffer(F: TVmBuffered): Int64;
var
  Start, N: Int64;
begin
  if BufValidRead(F) then
    Start := F.ReadEnd
  else
    Start := 0;
  N := BufRawRead(F, F.Buffer, Start, F.BufferSize - Start);
  if N <= 0 then
    Exit(N);
  F.ReadEnd := Start + N;
  F.RawPos := Start + N;
  Result := N;
end;

{ _bufferedwriter_flush_unlocked }
procedure BufWriterFlush(F: TVmBuffered);
var
  N, Rewind: Int64;
begin
  if BufValidWrite(F) and (F.WritePos <> F.WriteEnd) then
  begin
    { first, rewind }
    Rewind := BufRawOffset(F) + (F.Pos - F.WritePos);
    if Rewind <> 0 then
    begin
      N := BufRawSeek(F, -Rewind, 1);
      F.RawPos := F.RawPos - Rewind;
    end;
    while F.WritePos < F.WriteEnd do
    begin
      N := BufRawWrite(F, F.Buffer, F.WritePos, F.WriteEnd - F.WritePos);
      if N = -2 then
        raise VmCore.ErrOf(VmExc.exBlockingIOError,
          'write could not complete without blocking');
      F.WritePos := F.WritePos + N;
      F.RawPos := F.WritePos;
    end;
  end;
  { after this, VALID_WRITE_BUFFER is false }
  BufWriterResetBuf(F);
end;

{ buffered_flush_and_rewind_unlocked }
procedure BufFlushAndRewind(F: TVmBuffered);
var
  N: Int64;
begin
  BufWriterFlush(F);
  if F.Readable then
  begin
    { rewind the raw stream to the logical position }
    N := BufRawSeek(F, -BufRawOffset(F), 1);
    BufReaderResetBuf(F);
  end;
end;

{ _bufferedreader_read_fast: nil when the data is not all buffered }
function BufReadFast(F: TVmBuffered; N: Int64): TRef;
begin
  if N <= BufReadahead(F) then
  begin
    Result := VmCore.NewBytes(Copy(F.Buffer, F.Pos + 1, N));
    F.Pos := F.Pos + N;
    Exit;
  end;
  Result := nil;
end;

{ _bufferedreader_read_generic }
function BufReadGeneric(F: TVmBuffered; N: Int64): TRef;
var
  Out: RawByteString;
  CurrentSize, Remaining, Written, R: Int64;
begin
  CurrentSize := BufReadahead(F);
  if N <= CurrentSize then
    Exit(BufReadFast(F, N));
  SetLength(Out, N);
  Remaining := N;
  Written := 0;
  if CurrentSize > 0 then
  begin
    Move(F.Buffer[F.Pos + 1], Out[1], CurrentSize);
    Remaining := Remaining - CurrentSize;
    Written := Written + CurrentSize;
    F.Pos := F.Pos + CurrentSize;
  end;
  if F.Writable then
    BufFlushAndRewind(F);
  BufReaderResetBuf(F);
  while Remaining > 0 do
  begin
    R := BufMinusLastBlock(F, Remaining);
    if R = 0 then
      Break;
    R := BufRawRead(F, Out, Written, R);
    if R = 0 then
    begin
      SetLength(Out, Written);
      Exit(VmCore.NewBytes(Out));
    end;
    if R = -2 then
    begin
      if Written > 0 then
      begin
        SetLength(Out, Written);
        Exit(VmCore.NewBytes(Out));
      end;
      Exit(VmCore.None);
    end;
    Remaining := Remaining - R;
    Written := Written + R;
  end;
  F.Pos := 0;
  F.RawPos := 0;
  F.ReadEnd := 0;
  while (Remaining > 0) and (F.ReadEnd < F.BufferSize) do
  begin
    R := BufFillBuffer(F);
    if R = 0 then
    begin
      SetLength(Out, Written);
      Exit(VmCore.NewBytes(Out));
    end;
    if R = -2 then
    begin
      if Written > 0 then
      begin
        SetLength(Out, Written);
        Exit(VmCore.NewBytes(Out));
      end;
      Exit(VmCore.None);
    end;
    if Remaining > R then
    begin
      Move(F.Buffer[F.Pos + 1], Out[Written + 1], R);
      Written := Written + R;
      F.Pos := F.Pos + R;
      Remaining := Remaining - R;
    end
    else if Remaining > 0 then
    begin
      Move(F.Buffer[F.Pos + 1], Out[Written + 1], Remaining);
      Written := Written + Remaining;
      F.Pos := F.Pos + Remaining;
      Remaining := 0;
    end;
    if Remaining = 0 then
      Break;
  end;
  SetLength(Out, Written);
  Result := VmCore.NewBytes(Out);
end;

{ _bufferedreader_read_all }
function BufReadAll(F: TVmBuffered): TRef;
var
  CurrentSize: Int64;
  Data, Tmp, ReadAll, R: TRef;
  Chunks: TRef;
  L: TVmList;
  Out: RawByteString;
  I: Integer;
begin
  CurrentSize := BufReadahead(F);
  Data := nil;
  if CurrentSize > 0 then
  begin
    Data := VmCore.NewBytes(Copy(F.Buffer, F.Pos + 1, CurrentSize));
    F.Pos := F.Pos + CurrentSize;
  end;
  if F.Writable then
    BufFlushAndRewind(F);
  BufReaderResetBuf(F);
  ReadAll := VmCore.TryAttrS(Ob(F.Raw), 'readall');
  if ReadAll <> nil then
  begin
    Tmp := VmCore.CallRefs(Ob(ReadAll), nil);
    if (Ob(Tmp) <> VmCore.NoneO) and not VmCore.IsBytes(Ob(Tmp)) then
      raise VmCore.TypeErr('readall() should return bytes');
    if Data = nil then
      Exit(Tmp);
    if Ob(Tmp) <> VmCore.NoneO then
      Exit(VmCore.NewBytes(TVmBytes(Ob(Data)).S + TVmBytes(Ob(Tmp)).S));
    Exit(Data);
  end;
  Chunks := VmCore.NewList;
  L := VmCore.ListOfRef(Chunks);
  Out := '';
  if Data <> nil then
    Out := TVmBytes(Ob(Data)).S;
  while True do
  begin
    R := VmCore.CallMethod(Ob(F.Raw), 'read', []);
    if (Ob(R) <> VmCore.NoneO) and not VmCore.IsBytes(Ob(R)) then
      raise VmCore.TypeErr('read() should return bytes');
    if (Ob(R) = VmCore.NoneO) or (Length(TVmBytes(Ob(R)).S) = 0) then
    begin
      if CurrentSize = 0 then
        Exit(R);
      Break;
    end;
    Out := Out + TVmBytes(Ob(R)).S;
    CurrentSize := CurrentSize + Length(TVmBytes(Ob(R)).S);
    if F.AbsPos <> -1 then
      F.AbsPos := F.AbsPos + Length(TVmBytes(Ob(R)).S);
  end;
  Result := VmCore.NewBytes(Out);
end;

{ _bufferedreader_peek_unlocked }
function BufPeek(F: TVmBuffered): TRef;
var
  Have, R: Int64;
begin
  Have := BufReadahead(F);
  if Have > 0 then
    Exit(VmCore.NewBytes(Copy(F.Buffer, F.Pos + 1, Have)));
  BufReaderResetBuf(F);
  R := BufFillBuffer(F);
  if R = -2 then
    R := 0;
  F.Pos := 0;
  Result := VmCore.NewBytes(Copy(F.Buffer, 1, R));
end;

{ _buffered_readline }
function BufReadline(F: TVmBuffered; Limit: Int64): TRef;
var
  N, I, Start: Int64;
  Out: RawByteString;
  Chunks: TRef;
  L: TVmList;
  Found: Boolean;
begin
  BufCheckClosed(F, 'readline of closed file');
  N := BufReadahead(F);
  if (Limit >= 0) and (N > Limit) then
    N := Limit;
  { first, try to find a line in the buffer }
  Start := F.Pos;
  Found := False;
  for I := Start to Start + N - 1 do
    if F.Buffer[I + 1] = #10 then
    begin
      N := I - Start + 1;
      Found := True;
      Break;
    end;
  if Found or (N = Limit) then
  begin
    Result := VmCore.NewBytes(Copy(F.Buffer, Start + 1, N));
    F.Pos := F.Pos + N;
    Exit;
  end;
  BufEnter(F);
  try
    Out := '';
    if N > 0 then
    begin
      Out := Copy(F.Buffer, Start + 1, N);
      F.Pos := F.Pos + N;
      if Limit >= 0 then
        Limit := Limit - N;
    end;
    if F.Writable then
      BufFlushAndRewind(F);
    while True do
    begin
      BufReaderResetBuf(F);
      N := BufFillBuffer(F);
      if N <= 0 then
        Break;
      if (Limit >= 0) and (N > Limit) then
        N := Limit;
      Start := 0;
      Found := False;
      for I := Start to Start + N - 1 do
        if F.Buffer[I + 1] = #10 then
        begin
          N := I - Start + 1;
          Found := True;
          Break;
        end;
      Out := Out + Copy(F.Buffer, Start + 1, N);
      F.Pos := N;
      if Found then
        Break;
      if N = Limit then
        Break;
      if Limit >= 0 then
        Limit := Limit - N;
    end;
    Result := VmCore.NewBytes(Out);
  finally
    BufLeave(F);
  end;
end;

{ the _BufferedIOMixin methods }

function BufferedSimpleFlush(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('flush', A, [], 0, 0, 0);
  BufCheckInit(F);
  Result := VmCore.CallMethod(Ob(F.Raw), 'flush', []);
end;

function BufferedFlush(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('flush', A, [], 0, 0, 0);
  BufCheckInit(F);
  BufCheckClosed(F, 'flush of closed file');
  BufEnter(F);
  try
    BufFlushAndRewind(F);
  finally
    BufLeave(F);
  end;
  Result := VmCore.None;
end;

function BufferedClose(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  Failed: Boolean;
  Err: Exception;
  R: TRef;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('close', A, [], 0, 0, 0);
  BufCheckInit(F);
  BufEnter(F);
  try
    if BufIsClosed(F) then
      Exit(VmCore.None);
  finally
    BufLeave(F);
  end;
  { _io__Buffered_close_impl: when the close runs as part of the
    finalization, warn about the unclosed file, and silence the error }
  if F.Finalizing then
    try
      R := VmCore.CallMethod(S, '_dealloc_warn', [S]);
    except
      on EVmError do
        R := nil;
    end;
  Failed := False;
  Err := nil;
  try
    R := VmCore.CallMethod(S, 'flush', []);
  except
    on E: Exception do
    begin
      Failed := True;
      Err := E;
    end;
  end;
  try
    R := VmCore.CallMethod(Ob(F.Raw), 'close', []);
  except
    on E: Exception do
      if not Failed then
      begin
        Failed := True;
        Err := E;
      end;
  end;
  F.Buffer := '';
  F.ReadEnd := 0;
  F.Pos := 0;
  if Failed then
    raise Err;
  Result := R;
end;

function BufferedDetach(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  R: TRef;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('detach', A, [], 0, 0, 0);
  BufCheckInit(F);
  R := VmCore.CallMethod(S, 'flush', []);
  Result := F.Raw;
  F.Raw := nil;
  F.Detached := True;
  F.Ok := False;
end;

function BufferedSeekable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('seekable', A, [], 0, 0, 0);
  BufCheckInit(F);
  Result := VmCore.CallMethod(Ob(F.Raw), 'seekable', []);
end;

function BufferedReadable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('readable', A, [], 0, 0, 0);
  BufCheckInit(F);
  Result := VmCore.CallMethod(Ob(F.Raw), 'readable', []);
end;

function BufferedWritable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('writable', A, [], 0, 0, 0);
  BufCheckInit(F);
  Result := VmCore.CallMethod(Ob(F.Raw), 'writable', []);
end;

function BufferedFileno(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('fileno', A, [], 0, 0, 0);
  BufCheckInit(F);
  Result := VmCore.CallMethod(Ob(F.Raw), 'fileno', []);
end;

function BufferedIsatty(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('isatty', A, [], 0, 0, 0);
  BufCheckInit(F);
  Result := VmCore.CallMethod(Ob(F.Raw), 'isatty', []);
end;

function BufferedClosedGet(S: TVmObj): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  BufCheckInit(F);
  Result := VmCore.GetAttrS(Ob(F.Raw), 'closed');
end;

function BufferedNameGet(S: TVmObj): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  BufCheckInit(F);
  Result := VmCore.GetAttrS(Ob(F.Raw), 'name');
end;

function BufferedModeGet(S: TVmObj): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  BufCheckInit(F);
  Result := VmCore.GetAttrS(Ob(F.Raw), 'mode');
end;

function BufferedRawGet(S: TVmObj): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  BufCheckInit(F);
  Result := F.Raw;
end;

function BufferedFinalizingGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmBuffered(S).Finalizing);
end;

procedure BufferedFinalizingSet(S, V: TVmObj);
begin
  TVmBuffered(S).Finalizing := VmCore.Truth(V);
end;

function BufferedDeallocWarn(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.CheckPos('_dealloc_warn', A, 1, 1);
  if F.Ok and (F.Raw <> nil) then
    try
      VmCore.CallMethod(Ob(F.Raw), '_dealloc_warn', [A.Arg(0)]);
    except
      on E: EVmError do
    end;
  Result := VmCore.None;
end;

{ buffered_repr }
function BufferedRepr(S: TVmObj): TRef;
var
  F: TVmBuffered;
  NameObj: TRef;
begin
  F := TVmBuffered(S);
  NameObj := nil;
  try
    NameObj := VmCore.TryAttrS(S, 'name');
  except
    on E: EVmError do
      NameObj := nil;
  end;
  if NameObj = nil then
    Result := VmCore.NewStr('<' + S.Typ.Name + '>')
  else
    Result := VmCore.NewStr('<' + S.Typ.Name + ' name=' +
      VmCore.ReprS(Ob(NameObj)) + '>');
end;

{ the reader methods }

function BufferedRead(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
  N: Int64;
  R: TRef;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('read', A, ['size'], 0, 1, 1);
  N := -1;
  if P[0] <> nil then
    N := IOOptSsize(P[0], -1);
  BufCheckInit(F);
  if N < -1 then
    raise VmCore.ValueErr('read length must be non-negative or -1');
  BufCheckClosed(F, 'read of closed file');
  if N = -1 then
  begin
    BufEnter(F);
    try
      Result := BufReadAll(F);
    finally
      BufLeave(F);
    end;
    Exit;
  end;
  R := BufReadFast(F, N);
  if R <> nil then
    Exit(R);
  BufEnter(F);
  try
    Result := BufReadGeneric(F, N);
  finally
    BufLeave(F);
  end;
end;

function BufferedPeek(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('peek', A, ['size'], 0, 1, 1);
  BufCheckInit(F);
  BufCheckClosed(F, 'peek of closed file');
  BufEnter(F);
  try
    if F.Writable then
      BufFlushAndRewind(F);
    Result := BufPeek(F);
  finally
    BufLeave(F);
  end;
end;

function BufferedRead1(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
  N, Have, R: Int64;
  Out: RawByteString;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('read1', A, ['size'], 0, 1, 1);
  N := -1;
  if P[0] <> nil then
    N := VmCore.IndexInt(P[0]);
  BufCheckInit(F);
  if N < 0 then
    N := F.BufferSize;
  BufCheckClosed(F, 'read of closed file');
  if N = 0 then
    Exit(VmCore.NewBytes(''));
  Have := BufReadahead(F);
  if Have > 0 then
  begin
    if Have < N then
      N := Have;
    Exit(BufReadFast(F, N));
  end;
  BufEnter(F);
  try
    if F.Writable then
      BufFlushAndRewind(F);
    BufReaderResetBuf(F);
    SetLength(Out, N);
    R := BufRawRead(F, Out, 0, N);
    if R = -2 then
      R := 0;
    SetLength(Out, R);
    Result := VmCore.NewBytes(Out);
  finally
    BufLeave(F);
  end;
end;

{ _buffered_readinto_generic }
function BufferedReadIntoGeneric(S: TVmObj; const A: TArgs;
  Read1: Boolean): TRef;
var
  F: TVmBuffered;
  Buf: TBufInfo;
  N, Written, Remaining, R: Int64;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('readinto', A, ['buffer'], 1, 1, 1);
  IOWriteBuffer('readinto', 'argument', A.Arg(0), Buf);
  BufCheckInit(F);
  BufCheckClosed(F, 'readinto of closed file');
  Written := 0;
  N := BufReadahead(F);
  if N > 0 then
  begin
    if N >= Buf.Len then
    begin
      Move(F.Buffer[F.Pos + 1], Buf.P^, Buf.Len);
      F.Pos := F.Pos + Buf.Len;
      Exit(VmCore.NewInt(Buf.Len));
    end;
    Move(F.Buffer[F.Pos + 1], Buf.P^, N);
    F.Pos := F.Pos + N;
    Written := N;
  end;
  BufEnter(F);
  try
    if F.Writable then
      BufFlushAndRewind(F);
    BufReaderResetBuf(F);
    F.Pos := 0;
    Remaining := Buf.Len - Written;
    while Remaining > 0 do
    begin
      if Remaining > F.BufferSize then
        R := BufRawReadIntoBuf(F, Buf, Written, Remaining)
      else if not (Read1 and (Written > 0)) then
      begin
        R := BufFillBuffer(F);
        if R > 0 then
        begin
          if R > Remaining then
            R := Remaining;
          Move(F.Buffer[F.Pos + 1], Buf.P[Written], R);
          F.Pos := F.Pos + R;
          Written := Written + R;
          Remaining := Remaining - R;
          continue;
        end;
      end
      else
        R := 0;
      if (R = 0) or ((R = -2) and (Written > 0)) then
        Break;
      if R < 0 then
      begin
        if R = -2 then
          Exit(VmCore.None);
        raise VmCore.ErrOf(VmCore.exOSError, 'raw readinto() failed');
      end;
      Written := Written + R;
      Remaining := Remaining - R;
      if Read1 then
        Break;
    end;
    Result := VmCore.NewInt(Written);
  finally
    BufLeave(F);
  end;
end;

function BufferedReadInto(S: TVmObj; const A: TArgs): TRef;
begin
  Result := BufferedReadIntoGeneric(S, A, False);
end;

function BufferedReadInto1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := BufferedReadIntoGeneric(S, A, True);
end;

function BufferedReadline(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
  Size: Int64;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('readline', A, ['size'], 0, 1, 1);
  Size := -1;
  if P[0] <> nil then
    Size := IOOptSsize(P[0], -1);
  BufCheckInit(F);
  Result := BufReadline(F, Size);
end;

function BufferedTell(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  Pos: Int64;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('tell', A, [], 0, 0, 0);
  BufCheckInit(F);
  Pos := BufRawTell(F) - BufRawOffset(F);
  if Pos < 0 then
    Pos := 0;
  Result := VmCore.NewInt(Pos);
end;

function BufferedSeek(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
  Target, N, Current, Avail, Offset: Int64;
  Wh: Integer;
  R: TRef;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('seek', A, ['target', 'whence'], 1, 2, 2);
  Wh := 0;
  if P[1] <> nil then
    Wh := VmCore.IndexInt(P[1]);
  BufCheckInit(F);
  if (Wh < 0) or (Wh > 2) then
    raise VmCore.ValueErr(Format('whence value %d unsupported', [Wh]));
  BufCheckClosed(F, 'seek of closed file');
  { the raw stream must be seekable }
  R := VmCore.CallMethod(Ob(F.Raw), 'seekable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not seekable.');
  Target := VmCore.IndexInt(P[0]);
  if ((Wh = 0) or (Wh = 1)) and F.Readable then
  begin
    Current := BufRawTell(F);
    Avail := BufReadahead(F);
    if Avail > 0 then
    begin
      if Wh = 0 then
        Offset := Target - (Current - BufRawOffset(F))
      else
        Offset := Target;
      if (Offset >= -F.Pos) and (Offset <= Avail) then
      begin
        F.Pos := F.Pos + Offset;
        if Current - Avail + Offset < 0 then
          Exit(VmCore.NewInt(0));
        Exit(VmCore.NewInt(Current - Avail + Offset));
      end;
    end;
  end;
  BufEnter(F);
  try
    if F.Writable then
      BufWriterFlush(F);
    if Wh = 1 then
      Target := Target - BufRawOffset(F);
    N := BufRawSeek(F, Target, Wh);
    F.RawPos := -1;
    if F.Readable then
      BufReaderResetBuf(F);
    Result := VmCore.NewInt(N);
  finally
    BufLeave(F);
  end;
end;

function BufferedTruncate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('truncate', A, ['pos'], 0, 1, 1);
  BufCheckInit(F);
  BufCheckClosed(F, 'truncate of closed file');
  if not F.Writable then
    raise IOUnsupported('truncate');
  BufEnter(F);
  try
    BufFlushAndRewind(F);
    if (P[0] = nil) or (P[0] = VmCore.NoneO) then
      Result := VmCore.CallMethod(Ob(F.Raw), 'truncate',
        [VmCore.NoneO])
    else
      Result := VmCore.CallMethod(Ob(F.Raw), 'truncate', [P[0]]);
    try
      BufRawTell(F);
    except
      on E: EVmError do
        F.AbsPos := -1;
    end;
  finally
    BufLeave(F);
  end;
end;

function BufferedSizeof(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  VmCore.ParseKw('__sizeof__', A, [], 0, 0, 0);
  { an approximation, see the header of the unit }
  Result := VmCore.NewInt(96 + F.BufferSize);
end;

{ buffered_iternext }
function BufferedIterNext(S: TVmObj): TRef;
var
  F: TVmBuffered;
  Line: TRef;
begin
  F := TVmBuffered(S);
  BufCheckInit(F);
  Line := BufReadline(F, -1);
  if Length(TVmBytes(Ob(Line)).S) = 0 then
    Exit(nil);
  Result := Line;
end;

{ the writer method }

function BufferedWrite(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmBuffered;
  P: TObjs;
  Buf: TBufInfo;
  Data: RawByteString;
  Avail, Remaining, Written, N, Offset: Int64;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('write', A, ['buffer'], 1, 1, 1);
  if not VmCore.GetBuffer(P[0], Buf) then
    raise VmCore.TypeErr('a bytes-like object is required, not ''' +
      Copy(P[0].Typ.Name, 1, 50) + '''');
  SetLength(Data, Buf.Len);
  if Buf.Len > 0 then
    Move(Buf.P^, Data[1], Buf.Len);
  BufCheckInit(F);
  BufEnter(F);
  try
    if BufIsClosed(F) then
      raise VmCore.ValueErr('write to closed file');
    { fast path: the data can be fully buffered }
    if not BufValidRead(F) and not BufValidWrite(F) then
    begin
      F.Pos := 0;
      F.RawPos := 0;
    end;
    Avail := F.BufferSize - F.Pos;
    if Buf.Len <= Avail then
    begin
      if Buf.Len > 0 then
        Move(Data[1], F.Buffer[F.Pos + 1], Buf.Len);
      if not BufValidWrite(F) or (F.WritePos > F.Pos) then
        F.WritePos := F.Pos;
      BufAdjustPosition(F, F.Pos + Buf.Len);
      if F.Pos > F.WriteEnd then
        F.WriteEnd := F.Pos;
      Exit(VmCore.NewInt(Buf.Len));
    end;
    { first write the current buffer }
    BufWriterFlush(F);
    { adjust the raw position if it is away from the logical one }
    Offset := BufRawOffset(F);
    if Offset <> 0 then
    begin
      BufRawSeek(F, -Offset, 1);
      F.RawPos := F.RawPos - Offset;
    end;
    { then write the data itself }
    Remaining := Buf.Len;
    Written := 0;
    while Remaining > F.BufferSize do
    begin
      N := BufRawWrite(F, Data, Written, Buf.Len - Written);
      if N = -2 then
        raise VmCore.ErrOf(VmExc.exBlockingIOError,
          'write could not complete without blocking');
      Written := Written + N;
      Remaining := Remaining - N;
    end;
    if F.Readable then
      BufReaderResetBuf(F);
    if Remaining > 0 then
      Move(Data[Written + 1], F.Buffer[1], Remaining);
    Written := Written + Remaining;
    F.WritePos := 0;
    F.WriteEnd := Remaining;
    BufAdjustPosition(F, Remaining);
    F.RawPos := 0;
    Result := VmCore.NewInt(Written);
  finally
    BufLeave(F);
  end;
end;

{ the constructors }

procedure BufferedReaderInit(S: TVmObj; const A: TArgs);
var
  F: TVmBuffered;
  P: TObjs;
  R: TRef;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('BufferedReader', A, ['raw', 'buffer_size'],
    1, 0, 2);
  F.Ok := False;
  F.Detached := False;
  R := VmCore.CallMethod(P[0], 'readable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not readable.');
  F.Raw := P[0];
  if P[1] = nil then
    F.BufferSize := IO_DEFAULT_BUFFER_SIZE
  else
    F.BufferSize := VmCore.IndexInt(P[1]);
  F.Readable := True;
  F.Writable := False;
  BufInit(F);
  BufReaderResetBuf(F);
  F.Ok := True;
end;

procedure BufferedWriterInit(S: TVmObj; const A: TArgs);
var
  F: TVmBuffered;
  P: TObjs;
  R: TRef;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('BufferedWriter', A, ['raw', 'buffer_size'],
    1, 0, 2);
  F.Ok := False;
  F.Detached := False;
  R := VmCore.CallMethod(P[0], 'writable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not writable.');
  F.Raw := P[0];
  F.Readable := False;
  F.Writable := True;
  if P[1] = nil then
    F.BufferSize := IO_DEFAULT_BUFFER_SIZE
  else
    F.BufferSize := VmCore.IndexInt(P[1]);
  BufInit(F);
  BufWriterResetBuf(F);
  F.Pos := 0;
  F.Ok := True;
end;

procedure BufferedRandomInit(S: TVmObj; const A: TArgs);
var
  F: TVmBuffered;
  P: TObjs;
  R: TRef;
begin
  F := TVmBuffered(S);
  P := VmCore.ParseKw('BufferedRandom', A, ['raw', 'buffer_size'],
    1, 0, 2);
  F.Ok := False;
  F.Detached := False;
  R := VmCore.CallMethod(P[0], 'seekable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not seekable.');
  R := VmCore.CallMethod(P[0], 'readable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not readable.');
  R := VmCore.CallMethod(P[0], 'writable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not writable.');
  F.Raw := P[0];
  if P[1] = nil then
    F.BufferSize := IO_DEFAULT_BUFFER_SIZE
  else
    F.BufferSize := VmCore.IndexInt(P[1]);
  F.Readable := True;
  F.Writable := True;
  BufInit(F);
  BufReaderResetBuf(F);
  BufWriterResetBuf(F);
  F.Pos := 0;
  F.Ok := True;
end;

procedure BufferedNewInit(S: TVmObj);
var
  F: TVmBuffered;
begin
  F := TVmBuffered(S);
  F.Ok := False;
  F.Detached := False;
  F.AbsPos := -1;
  F.RawPos := -1;
  F.ReadEnd := -1;
  F.WriteEnd := -1;
  F.Pos := 0;
  F.WritePos := 0;
end;

function BufferedNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := VmCore.Alloc(T);
  BufferedNewInit(Ob(Result));
  Ob(Result).Track;
end;

{ ---- BufferedRWPair ---- }

procedure RWPairInit(S: TVmObj; const A: TArgs);
var
  W: TVmRWPair;
  P: TObjs;
  R: TRef;
  Refs: TRefs;
begin
  W := TVmRWPair(S);
  P := VmCore.ParseKw('BufferedRWPair', A,
    ['reader', 'writer', 'buffer_size'], 2, 3, 3);
  R := VmCore.CallMethod(P[0], 'readable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not readable.');
  R := VmCore.CallMethod(P[1], 'writable', []);
  if Ob(R) <> VmCore.TrueO then
    raise IOUnsupported('File or stream is not writable.');
  SetLength(Refs, 2);
  Refs[0] := P[0];
  if P[2] = nil then
    Refs[1] := VmCore.NewInt(IO_DEFAULT_BUFFER_SIZE)
  else
    Refs[1] := P[2];
  W.Reader := VmCore.CallRefs(Ob(tyBufferedReader), Refs);
  Refs[0] := P[1];
  W.Writer := VmCore.CallRefs(Ob(tyBufferedWriter), Refs);
end;

function RWPairNew(T: TVmType; const A: TArgs): TRef;
var
  W: TVmRWPair;
begin
  Result := VmCore.Alloc(T);
  W := TVmRWPair(Ob(Result));
  W.Reader := nil;
  W.Writer := nil;
  Ob(Result).Track;
end;

{ _forward_call }
function RWForward(W: TVmRWPair; Which: Integer; const Name: string;
  const A: TArgs): TRef;
var
  Target: TRef;
  Refs: TRefs;
  I: Integer;
begin
  if Which = 0 then
    Target := W.Reader
  else
    Target := W.Writer;
  if Target = nil then
    raise VmCore.ValueErr('I/O operation on uninitialized object');
  if A.NKw > 0 then
    raise VmCore.TypeErr(Name + '() takes no keyword arguments');
  SetLength(Refs, A.N);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  Result := VmCore.CallRefs(Ob(VmCore.GetAttrS(Ob(Target), Name)), Refs);
end;

function RWPairRead(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 0, 'read', A);
end;

function RWPairPeek(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 0, 'peek', A);
end;

function RWPairRead1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 0, 'read1', A);
end;

function RWPairReadInto(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 0, 'readinto', A);
end;

function RWPairReadInto1(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 0, 'readinto1', A);
end;

function RWPairWrite(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 1, 'write', A);
end;

function RWPairFlush(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 1, 'flush', A);
end;

function RWPairReadable(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 0, 'readable', A);
end;

function RWPairWritable(S: TVmObj; const A: TArgs): TRef;
begin
  Result := RWForward(TVmRWPair(S), 1, 'writable', A);
end;

function RWPairClose(S: TVmObj; const A: TArgs): TRef;
var
  W: TVmRWPair;
  Failed: Boolean;
  Err: Exception;
  R: TRef;
begin
  W := TVmRWPair(S);
  Failed := False;
  Err := nil;
  try
    R := RWForward(W, 1, 'close', A);
  except
    on E: Exception do
    begin
      Failed := True;
      Err := E;
    end;
  end;
  try
    R := RWForward(W, 0, 'close', A);
  except
    on E: Exception do
      if not Failed then
      begin
        Failed := True;
        Err := E;
      end;
  end;
  if Failed then
    raise Err;
  Result := R;
end;

function RWPairIsatty(S: TVmObj; const A: TArgs): TRef;
var
  W: TVmRWPair;
  R: TRef;
begin
  W := TVmRWPair(S);
  R := RWForward(W, 1, 'isatty', A);
  if Ob(R) <> VmCore.FalseO then
    Exit(R);
  Result := RWForward(W, 0, 'isatty', A);
end;

function RWPairClosedGet(S: TVmObj): TRef;
var
  W: TVmRWPair;
begin
  W := TVmRWPair(S);
  if W.Writer = nil then
    raise VmCore.ErrOf(VmCore.exRuntimeError,
      'the BufferedRWPair object is being garbage-collected');
  Result := VmCore.GetAttrS(Ob(W.Writer), 'closed');
end;

procedure MakeBufferedTypes;
var
  T: TVmType;
begin
  tyBufferedReader := VmCore.NewStatic('_io.BufferedReader',
    tyBufferedIOBase, TVmBuffered, [tfBase, tfDict, tfWeak]);
  T := tyBufferedReader;
  T.S[sNew] := @BufferedNew;
  T.S[sInit] := @BufferedReaderInit;
  T.S[sRepr] := @BufferedRepr;
  T.S[sIter] := @IOBaseIter;
  T.S[sNext] := @BufferedIterNext;
  VmCore.AddMethod(T, 'detach', @BufferedDetach, mkAny);
  VmCore.AddMethod(T, 'flush', @BufferedSimpleFlush, mkAny);
  VmCore.AddMethod(T, 'close', @BufferedClose, mkAny);
  VmCore.AddMethod(T, 'seekable', @BufferedSeekable, mkAny);
  VmCore.AddMethod(T, 'readable', @BufferedReadable, mkAny);
  VmCore.AddMethod(T, 'fileno', @BufferedFileno, mkAny);
  VmCore.AddMethod(T, 'isatty', @BufferedIsatty, mkAny);
  VmCore.AddMethod(T, '_dealloc_warn', @BufferedDeallocWarn, mkAny);
  VmCore.AddMethod(T, 'read', @BufferedRead, mkAny);
  VmCore.AddMethod(T, 'peek', @BufferedPeek, mkAny);
  VmCore.AddMethod(T, 'read1', @BufferedRead1, mkAny);
  VmCore.AddMethod(T, 'readinto', @BufferedReadInto, mkAny);
  VmCore.AddMethod(T, 'readinto1', @BufferedReadInto1, mkAny);
  VmCore.AddMethod(T, 'readline', @BufferedReadline, mkAny);
  VmCore.AddMethod(T, 'seek', @BufferedSeek, mkAny);
  VmCore.AddMethod(T, 'tell', @BufferedTell, mkAny);
  VmCore.AddMethod(T, 'truncate', @BufferedTruncate, mkAny);
  VmCore.AddMethod(T, '__sizeof__', @BufferedSizeof, mkAny);
  VmCore.AddMethod(T, '__reduce__', @IOCannotPickle, mkAny);
  VmCore.AddMethod(T, '__reduce_ex__', @IOCannotPickle, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @BufferedClosedGet);
  VmCore.AddGet(T, 'name', @BufferedNameGet);
  VmCore.AddGet(T, 'mode', @BufferedModeGet);
  VmCore.AddGet(T, 'raw', @BufferedRawGet);
  VmCore.AddGet(T, '_finalizing', @BufferedFinalizingGet,
    @BufferedFinalizingSet);
  T.Doc := 'Create a new buffered reader using the given readable raw ' +
    'IO object.';
  VmCore.ReadyType(T);

  tyBufferedWriter := VmCore.NewStatic('_io.BufferedWriter',
    tyBufferedIOBase, TVmBuffered, [tfBase, tfDict, tfWeak]);
  T := tyBufferedWriter;
  T.S[sNew] := @BufferedNew;
  T.S[sInit] := @BufferedWriterInit;
  T.S[sRepr] := @BufferedRepr;
  VmCore.AddMethod(T, 'close', @BufferedClose, mkAny);
  VmCore.AddMethod(T, 'detach', @BufferedDetach, mkAny);
  VmCore.AddMethod(T, 'seekable', @BufferedSeekable, mkAny);
  VmCore.AddMethod(T, 'writable', @BufferedWritable, mkAny);
  VmCore.AddMethod(T, 'fileno', @BufferedFileno, mkAny);
  VmCore.AddMethod(T, 'isatty', @BufferedIsatty, mkAny);
  VmCore.AddMethod(T, '_dealloc_warn', @BufferedDeallocWarn, mkAny);
  VmCore.AddMethod(T, 'write', @BufferedWrite, mkAny);
  VmCore.AddMethod(T, 'truncate', @BufferedTruncate, mkAny);
  VmCore.AddMethod(T, 'flush', @BufferedFlush, mkAny);
  VmCore.AddMethod(T, 'seek', @BufferedSeek, mkAny);
  VmCore.AddMethod(T, 'tell', @BufferedTell, mkAny);
  VmCore.AddMethod(T, '__sizeof__', @BufferedSizeof, mkAny);
  VmCore.AddMethod(T, '__reduce__', @IOCannotPickle, mkAny);
  VmCore.AddMethod(T, '__reduce_ex__', @IOCannotPickle, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @BufferedClosedGet);
  VmCore.AddGet(T, 'name', @BufferedNameGet);
  VmCore.AddGet(T, 'mode', @BufferedModeGet);
  VmCore.AddGet(T, 'raw', @BufferedRawGet);
  VmCore.AddGet(T, '_finalizing', @BufferedFinalizingGet,
    @BufferedFinalizingSet);
  T.Doc := 'A buffer for a writeable sequential RawIO object.'#10#10 +
    'The constructor creates a BufferedWriter for the given writeable ' +
    'raw stream. If the buffer_size is not given, it defaults to ' +
    'DEFAULT_BUFFER_SIZE.';
  VmCore.ReadyType(T);

  tyBufferedRandom := VmCore.NewStatic('_io.BufferedRandom',
    tyBufferedIOBase, TVmBuffered, [tfBase, tfDict, tfWeak]);
  T := tyBufferedRandom;
  T.S[sNew] := @BufferedNew;
  T.S[sInit] := @BufferedRandomInit;
  T.S[sRepr] := @BufferedRepr;
  T.S[sIter] := @IOBaseIter;
  T.S[sNext] := @BufferedIterNext;
  VmCore.AddMethod(T, 'close', @BufferedClose, mkAny);
  VmCore.AddMethod(T, 'detach', @BufferedDetach, mkAny);
  VmCore.AddMethod(T, 'seekable', @BufferedSeekable, mkAny);
  VmCore.AddMethod(T, 'readable', @BufferedReadable, mkAny);
  VmCore.AddMethod(T, 'writable', @BufferedWritable, mkAny);
  VmCore.AddMethod(T, 'fileno', @BufferedFileno, mkAny);
  VmCore.AddMethod(T, 'isatty', @BufferedIsatty, mkAny);
  VmCore.AddMethod(T, '_dealloc_warn', @BufferedDeallocWarn, mkAny);
  VmCore.AddMethod(T, 'flush', @BufferedFlush, mkAny);
  VmCore.AddMethod(T, 'seek', @BufferedSeek, mkAny);
  VmCore.AddMethod(T, 'tell', @BufferedTell, mkAny);
  VmCore.AddMethod(T, 'truncate', @BufferedTruncate, mkAny);
  VmCore.AddMethod(T, 'read', @BufferedRead, mkAny);
  VmCore.AddMethod(T, 'read1', @BufferedRead1, mkAny);
  VmCore.AddMethod(T, 'readinto', @BufferedReadInto, mkAny);
  VmCore.AddMethod(T, 'readinto1', @BufferedReadInto1, mkAny);
  VmCore.AddMethod(T, 'readline', @BufferedReadline, mkAny);
  VmCore.AddMethod(T, 'peek', @BufferedPeek, mkAny);
  VmCore.AddMethod(T, 'write', @BufferedWrite, mkAny);
  VmCore.AddMethod(T, '__sizeof__', @BufferedSizeof, mkAny);
  VmCore.AddMethod(T, '__reduce__', @IOCannotPickle, mkAny);
  VmCore.AddMethod(T, '__reduce_ex__', @IOCannotPickle, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @BufferedClosedGet);
  VmCore.AddGet(T, 'name', @BufferedNameGet);
  VmCore.AddGet(T, 'mode', @BufferedModeGet);
  VmCore.AddGet(T, 'raw', @BufferedRawGet);
  VmCore.AddGet(T, '_finalizing', @BufferedFinalizingGet,
    @BufferedFinalizingSet);
  T.Doc := 'A buffered interface to random access streams.'#10#10 +
    'The constructor creates a reader and writer for a seekable ' +
    'stream, raw, given in the first argument. If the buffer_size is ' +
    'omitted it defaults to DEFAULT_BUFFER_SIZE.';
  VmCore.ReadyType(T);

  tyBufferedRWPair := VmCore.NewStatic('_io.BufferedRWPair',
    tyBufferedIOBase, TVmRWPair, [tfBase, tfDict, tfWeak]);
  T := tyBufferedRWPair;
  T.S[sNew] := @RWPairNew;
  T.S[sInit] := @RWPairInit;
  VmCore.AddMethod(T, 'read', @RWPairRead, mkAny);
  VmCore.AddMethod(T, 'peek', @RWPairPeek, mkAny);
  VmCore.AddMethod(T, 'read1', @RWPairRead1, mkAny);
  VmCore.AddMethod(T, 'readinto', @RWPairReadInto, mkAny);
  VmCore.AddMethod(T, 'readinto1', @RWPairReadInto1, mkAny);
  VmCore.AddMethod(T, 'write', @RWPairWrite, mkAny);
  VmCore.AddMethod(T, 'flush', @RWPairFlush, mkAny);
  VmCore.AddMethod(T, 'readable', @RWPairReadable, mkAny);
  VmCore.AddMethod(T, 'writable', @RWPairWritable, mkAny);
  VmCore.AddMethod(T, 'close', @RWPairClose, mkAny);
  VmCore.AddMethod(T, 'isatty', @RWPairIsatty, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @RWPairClosedGet);
  T.Doc := 'A buffered reader and writer object together.'#10#10 +
    'A buffered reader object and buffered writer object put together ' +
    'to form a sequential IO object that can read and write. This is ' +
    'typically used with a socket or two-way pipe.'#10#10 +
    'reader and writer are RawIOBase objects that are readable and ' +
    'writeable respectively. If the buffer_size is omitted it defaults ' +
    'to DEFAULT_BUFFER_SIZE.';
  VmCore.ReadyType(T);
end;

{ ---- TextIOWrapper ---- }

{ TextIOWrapper of textio.c.  The specialized encodefunc fast paths are
  not kept: the incremental encoder is always called through the
  protocol, which gives the same bytes and the same errors.  The raw
  FileIO cache of the C struct is not kept either; it only speeds up
  the closed check.  decoded_chars is kept as code points, as in
  StringIO.  There are no locks: the machine runs one thread. }

const
  { the langinfo item of the codeset, as in the _locale section }
  {$IFDEF DARWIN}
  TIO_CODESET = 0;
  {$ELSE}
  TIO_CODESET = 14;
  {$ENDIF}

  { the byte offsets of the cookie fields, little-endian }
  TIO_COOKIE_LEN = 21;

{$IFDEF UNIX}
function tio_nl_langinfo(Item: LongInt): PChar; cdecl;
  external 'c' name 'nl_langinfo';
{$ELSE}
{ Windows has no nl_langinfo: the codeset of the locale is the ANSI
  code page, which CPython names 'cp<number>', as
  _Py_GetLocaleEncodingObject does. Only CODESET is ever asked }
var
  TioCodesetBuf: array[0..31] of Char;

function tio_nl_langinfo(Item: LongInt): PChar;
begin
  StrPCopy(@TioCodesetBuf[0], 'cp' + IntToStr(WinGetACP));
  Result := @TioCodesetBuf[0];
end;
{$ENDIF}

type
  { the textio of textio.c }
  TVmTextIO = class(TVmTextIOBase)
  public
    Ok: Boolean;
    Detached: Boolean;
    ChunkSize: Int64;
    Buffer: TRef;       { the binary buffer }
    Encoding: TRef;     { a str }
    Encoder: TRef;      { an incremental encoder, or nil }
    Decoder: TRef;      { an incremental decoder or TVmNlDecoder, or nil }
    ReadNl: TRef;       { a str, or nil }
    Errors: TRef;       { a str }
    WriteNl: string;    { '' stands for NULL, which means \n }
    LineBuffering: Boolean;
    WriteThrough: Boolean;
    ReadUniversal: Boolean;
    ReadTranslate: Boolean;
    WriteTranslate: Boolean;
    Seekable: Boolean;
    HasRead1: Boolean;
    Telling: Boolean;
    Finalizing: Boolean;
    Decoded: TIntArray; { decoded_chars, as code points }
    DecodedOn: Boolean; { decoded_chars is not NULL }
    DecodedUsed: Int64;
    Pending: RawByteString; { pending_bytes, joined; may be longer
      than PendingLen, which is the part in use, so that the appends
      are amortized constant, as the writer of textio.c is }
    PendingLen: Int64;
    PendingOn: Boolean;     { pending_bytes is not NULL }
    Snapshot: TRef;     { a tuple (dec_flags, next_input), or nil }
    B2CRatio: Double;
  end;

  { the cookie_type of textio.c }
  TIOCookie = record
    StartPos: Int64;
    DecFlags: Int64;
    BytesToFeed: Int64;
    CharsToSkip: Int64;
    NeedEof: Boolean;
  end;

var
  tyTextIO: TVmType;

procedure TIOCheckInit(F: TVmTextIO);
begin
  if not F.Ok then
    raise VmCore.ValueErr('I/O operation on uninitialized object');
end;

procedure TIOCheckAttached(F: TVmTextIO);
begin
  TIOCheckInit(F);
  if F.Detached then
    raise VmCore.ValueErr('underlying buffer has been detached');
end;

{ CHECK_CLOSED of textio.c }
{ the closed attribute of a stream, read from the fields when the
  stream is one of the native types, which gives the same answer as
  the attribute; Known is False when the attribute must be looked up
  through the machine }
function NativeClosed(O: TVmObj; out Known: Boolean): Boolean;
begin
  Known := True;
  if O is TVmFileIO then
    Exit(TVmFileIO(O).Fd < 0);
  if O is TVmBuffered then
    Exit(NativeClosed(Ob(TVmBuffered(O).Raw), Known));
  Known := False;
  Result := False;
end;

procedure TIOCheckClosed(F: TVmTextIO; S: TVmObj);
var
  R: TRef;
  Closed, Known: Boolean;
begin
  if S.Typ = tyTextIO then
  begin
    Closed := NativeClosed(Ob(F.Buffer), Known);
    if not Known then
    begin
      R := VmCore.GetAttrS(Ob(F.Buffer), 'closed');
      Closed := VmCore.Truth(Ob(R));
    end;
    if Closed then
      raise VmCore.ValueErr('I/O operation on closed file.');
  end
  else
    IOCheckClosed(S);
end;

{ validate_newline of textio.c }
procedure TIOValidateNewline(const Newline: string);
begin
  if (Newline <> '') and (Newline <> #10) and (Newline <> #13) and
    (Newline <> #13#10) then
    raise VmCore.ValueErr('illegal newline value: ' + Newline);
end;

{ set_newline of textio.c; IsNone says the argument was None }
procedure TIOSetNewline(F: TVmTextIO; const Newline: string; IsNone: Boolean);
begin
  if IsNone then
    F.ReadNl := nil
  else
    F.ReadNl := VmCore.NewStr(Newline);
  F.ReadUniversal := IsNone or (Newline = '');
  F.ReadTranslate := IsNone;
  F.WriteTranslate := IsNone or (Newline <> '');
  if not F.ReadUniversal and (F.ReadNl <> nil) then
  begin
    F.WriteNl := Newline;
    if F.WriteNl = #10 then
      F.WriteNl := '';
  end
  else
    { on Unix NULL stands for \n, so nothing is translated }
    F.WriteNl := '';
end;

{ _textiowrapper_set_decoder }
procedure TIOSetDecoder(F: TVmTextIO; CodecInfo: TRef; const Errors: string);
var
  R, D: TRef;
begin
  R := VmCore.CallMethod(Ob(F.Buffer), 'readable', []);
  if not VmCore.Truth(Ob(R)) then
    Exit;
  D := VmCore.Call1(Ob(VmCore.GetAttrS(Ob(CodecInfo),
    'incrementaldecoder')), Ob(VmCore.NewStr(Errors)));
  if F.ReadUniversal then
    D := VmCore.CallRefs(Ob(tyNlDecoder),
      [D, Ob(VmCore.NewBool(F.ReadTranslate))]);
  F.Decoder := D;
end;

{ _textiowrapper_set_encoder }
procedure TIOSetEncoder(F: TVmTextIO; CodecInfo: TRef; const Errors: string);
var
  R: TRef;
begin
  R := VmCore.CallMethod(Ob(F.Buffer), 'writable', []);
  if not VmCore.Truth(Ob(R)) then
    Exit;
  F.Encoder := VmCore.Call1(Ob(VmCore.GetAttrS(Ob(CodecInfo),
    'incrementalencoder')), Ob(VmCore.NewStr(Errors)));
end;

{ _textiowrapper_fix_encoder_state, without the encodefunc flag }
procedure TIOFixEncoderState(F: TVmTextIO);
var
  R: TRef;
begin
  if not F.Seekable or (F.Encoder = nil) then
    Exit;
  R := VmCore.CallMethod(Ob(F.Buffer), 'tell', []);
  if not VmCore.EqBool(Ob(R), Ob(VmCore.NewInt(0))) then
    VmCore.CallMethod(Ob(F.Encoder), 'setstate', [Ob(VmCore.NewInt(0))]);
end;

{ _textiowrapper_decode, with check_decoded }
function TIODecode(F: TVmTextIO; Input: TVmObj; Final: Boolean): TRef;
var
  D: TVmObj;
begin
  D := Ob(F.Decoder);
  if D is TVmNlDecoder then
    Result := NlDecoderDecode(TVmNlDecoder(D), Input, Final)
  else
    Result := VmCore.CallMethod(D, 'decode',
      [Input, Ob(VmCore.NewBool(Final))]);
  if not VmCore.IsStr(Ob(Result)) then
    raise VmCore.TypeErr('decoder should return a string result, not ''' +
      Copy(Ob(Result).Typ.Name, 1, 200) + '''');
end;

{ textiowrapper_set_decoded_chars }
procedure TIOSetDecoded(F: TVmTextIO; Chars: TRef);
begin
  if Chars = nil then
  begin
    F.DecodedOn := False;
    F.Decoded := nil;
  end
  else
  begin
    F.Decoded := PyStr.CodePoints(VmCore.SOf(Ob(Chars)));
    F.DecodedOn := True;
  end;
  F.DecodedUsed := 0;
end;

{ textiowrapper_get_decoded_chars }
function TIOGetDecoded(F: TVmTextIO; N: Int64): TRef;
var
  Avail: Int64;
  Cps: TIntArray;
  I: Int64;
begin
  if not F.DecodedOn then
    Exit(VmCore.NewStr(''));
  Avail := Length(F.Decoded) - F.DecodedUsed;
  if (N < 0) or (N > Avail) then
    N := Avail;
  if (F.DecodedUsed > 0) or (N < Avail) then
  begin
    SetLength(Cps, N);
    for I := 0 to N - 1 do
      Cps[I] := F.Decoded[F.DecodedUsed + I];
    Result := VmCore.NewStr(PyStr.FromCodePoints(Cps));
  end
  else
    Result := VmCore.NewStr(PyStr.FromCodePoints(F.Decoded));
  F.DecodedUsed := F.DecodedUsed + N;
end;

{ _textiowrapper_writeflush }
procedure TIOWriteFlush(F: TVmTextIO);
var
  B: TRef;
begin
  if not F.PendingOn then
    Exit;
  B := VmCore.NewBytes(Copy(F.Pending, 1, F.PendingLen));
  F.PendingLen := 0;
  F.PendingOn := False;
  VmCore.CallMethod(Ob(F.Buffer), 'write', [Ob(B)]);
end;

{ textiowrapper_read_chunk: True unless EOF was reached }
function TIOReadChunk(F: TVmTextIO; SizeHint: Int64): Boolean;
var
  DecBuffer, DecFlags, InputChunk, Decoded, NextInput: TRef;
  State: TRef;
  T: TVmTuple;
  B: TBufInfo;
  NBytes, NChars, Hint, ChunkSize: Int64;
  Eof: Boolean;
  MName: string;
  InputStr, DecStr: RawByteString;
begin
  if F.Decoder = nil then
    raise IOUnsupported('not readable');
  DecBuffer := nil;
  DecFlags := nil;
  if F.Telling then
  begin
    State := VmCore.CallMethod(Ob(F.Decoder), 'getstate', []);
    if not VmCore.IsTuple(Ob(State)) then
      raise VmCore.TypeErr('illegal decoder state');
    T := VmCore.TupleOf(State);
    if T.Count <> 2 then
      raise VmCore.TypeErr('illegal decoder state');
    DecBuffer := T.A[0];
    DecFlags := T.A[1];
    if not VmCore.IsBytes(Ob(DecBuffer)) then
      raise VmCore.TypeErr('illegal decoder state: the first item should ' +
        'be a bytes object, not ''' +
        Copy(Ob(DecBuffer).Typ.Name, 1, 200) + '''');
  end;
  Hint := SizeHint;
  if Hint > 0 then
    if F.B2CRatio > 1.0 then
      Hint := Trunc(F.B2CRatio * Hint);
  ChunkSize := F.ChunkSize;
  if Hint > ChunkSize then
    ChunkSize := Hint;
  if F.HasRead1 then
    MName := 'read1'
  else
    MName := 'read';
  InputChunk := VmCore.CallMethod(Ob(F.Buffer), MName,
    [Ob(VmCore.NewInt(ChunkSize))]);
  if not VmCore.GetBuffer(Ob(InputChunk), B) then
    raise VmCore.TypeErr(Format('underlying %s() should have returned a ' +
      'bytes-like object, not ''%.200s''', [MName, Ob(InputChunk).Typ.Name]));
  NBytes := B.Len;
  Eof := NBytes = 0;
  Decoded := TIODecode(F, Ob(InputChunk), Eof);
  TIOSetDecoded(F, Decoded);
  NChars := Length(F.Decoded);
  if NChars > 0 then
    F.B2CRatio := NBytes / NChars
  else
    F.B2CRatio := 0.0;
  if NChars > 0 then
    Eof := False;
  if F.Telling then
  begin
    DecStr := DataArg('read_chunk', Ob(DecBuffer));
    InputStr := DataArg('read_chunk', Ob(InputChunk));
    NextInput := VmCore.NewBytes(DecStr + InputStr);
    F.Snapshot := VmCore.Tuple2(Ob(DecFlags), Ob(NextInput));
  end;
  Result := not Eof;
end;

{ _PyIO_find_line_ending of textio.c, over code points.  Returns the
  end of the line relative to Start, or -1 and sets Consumed. }
function TIOFindLineEnding(F: TVmTextIO; const Cps: TIntArray;
  Start, Len: Int64; out Consumed: Int64): Int64;
var
  Nl: TIntArray;
  NlLen, I, J, E, S2, P: Int64;
begin
  Consumed := 0;
  if F.ReadTranslate then
  begin
    for I := Start to Start + Len - 1 do
      if Cps[I] = 10 then
        Exit(I - Start + 1);
    Consumed := Len;
    Exit(-1);
  end;
  if F.ReadUniversal then
  begin
    I := Start;
    while I < Start + Len do
    begin
      if Cps[I] = 10 then
        Exit(I - Start + 1);
      if Cps[I] = 13 then
      begin
        if (I + 1 < Start + Len) and (Cps[I + 1] = 10) then
          Exit(I - Start + 2);
        Exit(I - Start + 1);
      end;
      Inc(I);
    end;
    Consumed := Len;
    Exit(-1);
  end;
  Nl := PyStr.CodePoints(VmCore.SOf(Ob(F.ReadNl)));
  NlLen := Length(Nl);
  if NlLen = 1 then
  begin
    for I := Start to Start + Len - 1 do
      if Cps[I] = Nl[0] then
        Exit(I - Start + 1);
    Consumed := Len;
    Exit(-1);
  end;
  E := Start + Len - (NlLen - 1);
  if E < Start then
    E := Start;
  S2 := Start;
  while S2 < E do
  begin
    P := -1;
    for I := S2 to Start + Len - 1 do
      if Cps[I] = Nl[0] then
      begin
        P := I;
        Break;
      end;
    if (P < 0) or (P >= E) then
      Break;
    J := 1;
    while (J < NlLen) and (Cps[P + J] = Nl[J]) do
      Inc(J);
    if J = NlLen then
      Exit(P - Start + NlLen);
    S2 := P + 1;
  end;
  P := -1;
  for I := E to Start + Len - 1 do
    if Cps[I] = Nl[0] then
    begin
      P := I;
      Break;
    end;
  if P < 0 then
    Consumed := Len
  else
    Consumed := P - Start;
  Result := -1;
end;

{ a slice of a code point array }
function TIOSlice(const Cps: TIntArray; Start, N: Int64): TIntArray;
var
  I: Int64;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := Cps[Start + I];
end;

{ _textiowrapper_readline }
function TIOReadline(F: TVmTextIO; S: TVmObj; Limit: Int64): TRef;
var
  Line, Remaining: TIntArray;
  LineOn, RemainingOn, HasChunks, Res: Boolean;
  Chunks: array of TIntArray;
  Start, EndPos, Chunked, OffsetToBuffer, Consumed, LineLen: Int64;
  I, N: Int64;
  Out: string;
begin
  TIOCheckClosed(F, S);
  TIOWriteFlush(F);
  Chunked := 0;
  HasChunks := False;
  LineOn := False;
  RemainingOn := False;
  Line := nil;
  Remaining := nil;
  SetLength(Chunks, 0);
  Start := 0;
  EndPos := 0;
  OffsetToBuffer := 0;
  while True do
  begin
    Consumed := 0;
    Res := True;
    while (not F.DecodedOn) or (Length(F.Decoded) = 0) do
    begin
      Res := TIOReadChunk(F, 0);
      if not Res then
        Break;
    end;
    if not Res then
    begin
      { end of file }
      TIOSetDecoded(F, nil);
      F.Snapshot := nil;
      Start := 0;
      EndPos := 0;
      OffsetToBuffer := 0;
      Break;
    end;
    if not RemainingOn then
    begin
      Line := F.Decoded;
      LineOn := True;
      Start := F.DecodedUsed;
      OffsetToBuffer := 0;
    end
    else
    begin
      N := Length(Remaining) + Length(F.Decoded);
      SetLength(Line, N);
      for I := 0 to Length(Remaining) - 1 do
        Line[I] := Remaining[I];
      for I := 0 to Length(F.Decoded) - 1 do
        Line[Length(Remaining) + I] := F.Decoded[I];
      LineOn := True;
      Start := 0;
      OffsetToBuffer := Length(Remaining);
      RemainingOn := False;
    end;
    LineLen := Length(Line);
    EndPos := TIOFindLineEnding(F, Line, Start, LineLen - Start, Consumed);
    if EndPos >= 0 then
    begin
      EndPos := EndPos + Start;
      if (Limit >= 0) and ((EndPos - Start) + Chunked >= Limit) then
        EndPos := Start + Limit - Chunked;
      Break;
    end;
    EndPos := Consumed + Start;
    if (Limit >= 0) and ((EndPos - Start) + Chunked >= Limit) then
    begin
      EndPos := Start + Limit - Chunked;
      Break;
    end;
    if EndPos > Start then
    begin
      if not HasChunks then
      begin
        HasChunks := True;
        SetLength(Chunks, 0);
      end;
      N := Length(Chunks);
      SetLength(Chunks, N + 1);
      Chunks[N] := TIOSlice(Line, Start, EndPos - Start);
      Chunked := Chunked + (EndPos - Start);
    end;
    if EndPos < LineLen then
    begin
      Remaining := TIOSlice(Line, EndPos, LineLen - EndPos);
      RemainingOn := True;
    end;
    LineOn := False;
    TIOSetDecoded(F, nil);
  end;
  if LineOn then
  begin
    F.DecodedUsed := EndPos - OffsetToBuffer;
    if (Start > 0) or (EndPos < Length(Line)) then
      Line := TIOSlice(Line, Start, EndPos - Start);
  end;
  if RemainingOn then
  begin
    if not HasChunks then
    begin
      HasChunks := True;
      SetLength(Chunks, 0);
    end;
    N := Length(Chunks);
    SetLength(Chunks, N + 1);
    Chunks[N] := Remaining;
    RemainingOn := False;
  end;
  if HasChunks then
  begin
    if LineOn then
    begin
      N := Length(Chunks);
      SetLength(Chunks, N + 1);
      Chunks[N] := Line;
      LineOn := False;
    end;
    Out := '';
    for I := 0 to High(Chunks) do
      Out := Out + PyStr.FromCodePoints(Chunks[I]);
    Exit(VmCore.NewStr(Out));
  end;
  if not LineOn then
    Exit(VmCore.NewStr(''));
  Result := VmCore.NewStr(PyStr.FromCodePoints(Line));
end;

{ the cookie helpers of textio.c }

{ PyNumber_Long of the cookie object }
function TIOLongOf(O: TVmObj): TBigNum;
begin
  if O is TVmFloat then
    Result := BigFromDoubleExact(Trunc(TVmFloat(O).V))
  else if O is TVmInt then
    Result := BigOf(O)
  else
    Result := BigOf(Ob(VmCore.Index(O)));
end;

{ textiowrapper_parse_cookie }
procedure TIOParseCookie(out C: TIOCookie; O: TRef);
var
  B, M: TBigNum;
  V: Int64;
begin
  B := TIOLongOf(Ob(O));
  if BigSign(B) < 0 then
    raise VmCore.OverflowErr('can''t convert negative int to unsigned');
  if BigBitLength(B) > TIO_COOKIE_LEN * 8 then
    raise VmCore.OverflowErr('int too big to convert');
  M := BigFromUInt64(High(UInt64));
  V := BigToInt64(BigAnd(B, M));
  if V < 0 then
    C.StartPos := V
  else if BigCompare(BigAnd(B, M), BigFromInt64(High(Int64))) > 0 then
    C.StartPos := BigToInt64(BigSub(BigAnd(B, M),
      BigShl(BigFromInt64(1), 64)))
  else
    C.StartPos := V;
  C.DecFlags := BigToInt64(BigAnd(BigShr(B, 64),
    BigFromInt64($FFFFFFFF)));
  if C.DecFlags >= $80000000 then
    C.DecFlags := C.DecFlags - $100000000;
  C.BytesToFeed := BigToInt64(BigAnd(BigShr(B, 96),
    BigFromInt64($FFFFFFFF)));
  if C.BytesToFeed >= $80000000 then
    C.BytesToFeed := C.BytesToFeed - $100000000;
  C.CharsToSkip := BigToInt64(BigAnd(BigShr(B, 128),
    BigFromInt64($FFFFFFFF)));
  if C.CharsToSkip >= $80000000 then
    C.CharsToSkip := C.CharsToSkip - $100000000;
  C.NeedEof := BigToInt64(BigAnd(BigShr(B, 160),
    BigFromInt64($FF))) <> 0;
end;

{ textiowrapper_build_cookie }
function TIOBuildCookie(const C: TIOCookie): TRef;
var
  B: TBigNum;
begin
  B := BigFromInt64(C.StartPos);
  if C.StartPos < 0 then
    B := BigAdd(B, BigShl(BigFromInt64(1), 64));
  if C.DecFlags <> 0 then
    B := BigAdd(B, BigShl(BigFromInt64(C.DecFlags), 64));
  if C.BytesToFeed <> 0 then
    B := BigAdd(B, BigShl(BigFromInt64(C.BytesToFeed), 96));
  if C.CharsToSkip <> 0 then
    B := BigAdd(B, BigShl(BigFromInt64(C.CharsToSkip), 128));
  if C.NeedEof then
    B := BigAdd(B, BigShl(BigFromInt64(1), 160));
  Result := VmCore.NewBig(B);
end;

{ _textiowrapper_decoder_setstate }
procedure TIODecoderSetState(F: TVmTextIO; const C: TIOCookie);
var
  R: TRef;
begin
  if (C.StartPos = 0) and (C.DecFlags = 0) then
    VmCore.CallMethod(Ob(F.Decoder), 'reset', [])
  else
  begin
    R := VmCore.Tuple2(Ob(VmCore.NewBytes('')),
      Ob(VmCore.NewInt(C.DecFlags)));
    VmCore.CallMethod(Ob(F.Decoder), 'setstate', [Ob(R)]);
  end;
end;

{ _textiowrapper_encoder_reset }
procedure TIOEncoderReset(F: TVmTextIO; StartOfStream: Boolean);
begin
  if StartOfStream then
    VmCore.CallMethod(Ob(F.Encoder), 'reset', [])
  else
    VmCore.CallMethod(Ob(F.Encoder), 'setstate', [Ob(VmCore.NewInt(0))]);
end;

{ _textiowrapper_encoder_setstate }
procedure TIOEncoderSetState(F: TVmTextIO; const C: TIOCookie);
begin
  TIOEncoderReset(F, (C.StartPos = 0) and (C.DecFlags = 0));
end;

{ DECODER_GETSTATE of tell(): the buffered length and the flags }
procedure TIOGetStateLen(F: TVmTextIO; out BufLen: Int64; out Flags: Int64);
var
  St: TRef;
  T: TVmTuple;
begin
  St := VmCore.CallMethod(Ob(F.Decoder), 'getstate', []);
  if not VmCore.IsTuple(Ob(St)) then
    raise VmCore.TypeErr('illegal decoder state');
  T := VmCore.TupleOf(St);
  if T.Count <> 2 then
    raise VmCore.TypeErr('illegal decoder state');
  if not VmCore.IsBytes(Ob(T.A[0])) then
    raise VmCore.TypeErr('illegal decoder state: the first item should ' +
      'be a bytes object, not ''' + Copy(Ob(T.A[0]).Typ.Name, 1, 200) +
      '''');
  BufLen := VmCore.LenOf(Ob(T.A[0]));
  Flags := VmCore.IntVal(Ob(T.A[1]));
end;

{ DECODER_DECODE of tell(): decode Input[Off .. Off + Len) and return
  the number of characters }
function TIODecodeLen(F: TVmTextIO; const Input: RawByteString;
  Off, Len: Int64): Int64;
var
  R: TRef;
begin
  R := VmCore.CallMethod(Ob(F.Decoder), 'decode',
    [Ob(VmCore.NewBytes(Copy(Input, Off + 1, Len)))]);
  if not VmCore.IsStr(Ob(R)) then
    raise VmCore.TypeErr('decoder should return a string result, not ''' +
      Copy(Ob(R).Typ.Name, 1, 200) + '''');
  Result := PyStr.Len(VmCore.SOf(Ob(R)));
end;

{ ---- the methods of TextIOWrapper ---- }

{ _io_TextIOWrapper___init___impl }
procedure TextIOWrapperInit(S: TVmObj; const A: TArgs);
var
  F: TVmTextIO;
  P: TObjs;
  Enc, Err, Nl: string;
  EncGiven, NlGiven: Boolean;
  CodecInfo, R: TRef;
  CS: PChar;
begin
  F := TVmTextIO(S);
  P := VmCore.ParseKw('TextIOWrapper', A,
    ['buffer', 'encoding', 'errors', 'newline', 'line_buffering',
     'write_through'], 1, 0, 6);
  F.Ok := False;
  F.Detached := False;
  { the clinic converters of encoding and newline }
  EncGiven := False;
  Enc := '';
  if (P[1] <> nil) and (P[1] <> VmCore.NoneO) then
  begin
    if not VmCore.IsStr(P[1]) then
      raise VmCore.TypeErr('TextIOWrapper() argument ''encoding'' must ' +
        'be str or None, not ' + Copy(P[1].Typ.Name, 1, 200));
    Enc := VmCore.SOf(P[1]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
    EncGiven := True;
  end;
  if (P[2] <> nil) and (P[2] <> VmCore.NoneO) and not VmCore.IsStr(P[2]) then
    raise VmCore.TypeErr('TextIOWrapper() argument ''errors'' must be ' +
      'str or None, not ' + Copy(P[2].Typ.Name, 1, 50));
  if P[2] = nil then
    Err := 'strict'
  else if P[2] = VmCore.NoneO then
    Err := 'strict'
  else
    Err := VmCore.SOf(P[2]);
  if Pos(#0, Err) > 0 then
    raise VmCore.ValueErr('embedded null character');
  NlGiven := False;
  Nl := '';
  if (P[3] <> nil) and (P[3] <> VmCore.NoneO) then
  begin
    if not VmCore.IsStr(P[3]) then
      raise VmCore.TypeErr('TextIOWrapper() argument ''newline'' must ' +
        'be str or None, not ' + Copy(P[3].Typ.Name, 1, 200));
    Nl := VmCore.SOf(P[3]);
    if Pos(#0, Nl) > 0 then
      raise VmCore.ValueErr('embedded null character');
    NlGiven := True;
  end;
  if NlGiven then
    TIOValidateNewline(Nl);
  { clear the old state }
  F.Buffer := nil;
  F.Encoding := nil;
  F.Encoder := nil;
  F.Decoder := nil;
  F.ReadNl := nil;
  F.DecodedOn := False;
  F.Decoded := nil;
  F.Pending := '';
  F.PendingLen := 0;
  F.PendingOn := False;
  F.Snapshot := nil;
  F.Errors := nil;
  F.DecodedUsed := 0;
  F.B2CRatio := 0.0;
  { the encoding }
  if not EncGiven or (Enc = 'locale') then
  begin
    CS := tio_nl_langinfo(TIO_CODESET);
    if CS = nil then
      F.Encoding := VmCore.NewStr('UTF-8')
    else
      F.Encoding := VmCore.NewStr(String(CS));
    Enc := VmCore.SOf(Ob(F.Encoding));
  end
  else
    F.Encoding := VmCore.NewStr(Enc);
  CodecInfo := CodecLookupText(Enc, 'codecs.open()');
  F.Errors := VmCore.NewStr(Err);
  F.ChunkSize := 8192;
  F.LineBuffering := (P[4] <> nil) and VmCore.Truth(P[4]);
  F.WriteThrough := (P[5] <> nil) and VmCore.Truth(P[5]);
  TIOSetNewline(F, Nl, not NlGiven);
  F.Buffer := P[0];
  TIOSetDecoder(F, CodecInfo, Err);
  TIOSetEncoder(F, CodecInfo, Err);
  R := VmCore.CallMethod(Ob(F.Buffer), 'seekable', []);
  F.Seekable := VmCore.Truth(Ob(R));
  F.Telling := F.Seekable;
  F.HasRead1 := VmCore.TryAttrS(Ob(F.Buffer), 'read1') <> nil;
  TIOFixEncoderState(F);
  F.Ok := True;
end;

{ _io_TextIOWrapper_detach_impl }
function TextIODetach(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'detach', A);
  TIOCheckAttached(F);
  VmCore.CallMethod(S, 'flush', []);
  Result := F.Buffer;
  F.Buffer := nil;
  F.Detached := True;
end;

{ convert_optional_bool of textio.c }
function TIOOptBool(O: TVmObj; Default: Boolean): Boolean;
begin
  if (O = nil) or (O = VmCore.NoneO) then
    Exit(Default);
  Result := VmCore.IndexInt(O) <> 0;
end;

{ textiowrapper_change_encoding }
procedure TIOChangeEncoding(F: TVmTextIO; EncO, ErrO: TVmObj;
  NewlineChanged: Boolean);
var
  Enc, Err: string;
  EncRef, ErrRef, CodecInfo: TRef;
  CS: PChar;
begin
  if ((EncO = nil) or (EncO = VmCore.NoneO)) and
    ((ErrO = nil) or (ErrO = VmCore.NoneO)) and not NewlineChanged then
    Exit;
  if (EncO = nil) or (EncO = VmCore.NoneO) then
  begin
    EncRef := F.Encoding;
    if (ErrO = nil) or (ErrO = VmCore.NoneO) then
      ErrRef := F.Errors
    else
      ErrRef := ErrO;
  end
  else
  begin
    if VmCore.SOf(EncO) = 'locale' then
    begin
      CS := tio_nl_langinfo(TIO_CODESET);
      if CS = nil then
        EncRef := VmCore.NewStr('UTF-8')
      else
        EncRef := VmCore.NewStr(String(CS));
    end
    else
      EncRef := EncO;
    if (ErrO = nil) or (ErrO = VmCore.NoneO) then
      ErrRef := VmCore.NewStr('strict')
    else
      ErrRef := ErrO;
  end;
  Enc := VmCore.SOf(Ob(EncRef));
  Err := VmCore.SOf(Ob(ErrRef));
  CodecInfo := CodecLookupText(Enc, 'codecs.open()');
  TIOSetDecoder(F, CodecInfo, Err);
  TIOSetEncoder(F, CodecInfo, Err);
  F.Encoding := EncRef;
  F.Errors := ErrRef;
  TIOFixEncoderState(F);
end;

{ _io_TextIOWrapper_reconfigure_impl }
function TextIOReconfigure(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  P: TObjs;
  Lb, Wt: Boolean;
  Nl: string;
  NlGiven: Boolean;
begin
  F := TVmTextIO(S);
  P := VmCore.ParseKw('reconfigure', A,
    ['encoding', 'errors', 'newline', 'line_buffering', 'write_through'],
    0, 0, 0);
  if (P[0] <> nil) and (P[0] <> VmCore.NoneO) and not VmCore.IsStr(P[0]) then
    raise VmCore.TypeErr('reconfigure() argument ''encoding'' must be ' +
      'str or None, not ' + Copy(P[0].Typ.Name, 1, 200));
  if (P[1] <> nil) and (P[1] <> VmCore.NoneO) and not VmCore.IsStr(P[1]) then
    raise VmCore.TypeErr('reconfigure() argument ''errors'' must be ' +
      'str or None, not ' + Copy(P[1].Typ.Name, 1, 200));
  if (P[2] <> nil) and (P[2] <> VmCore.NoneO) and not VmCore.IsStr(P[2]) then
    raise VmCore.TypeErr('reconfigure() argument ''newline'' must be ' +
      'str or None, not ' + Copy(P[2].Typ.Name, 1, 200));
  if F.DecodedOn and (((P[0] <> nil) and (P[0] <> VmCore.NoneO)) or
    ((P[1] <> nil) and (P[1] <> VmCore.NoneO)) or (P[2] <> nil)) then
    raise IOUnsupported('It is not possible to set the encoding or ' +
      'newline of stream after the first read');
  NlGiven := P[2] <> nil;
  Nl := '';
  if NlGiven and (P[2] <> VmCore.NoneO) then
  begin
    Nl := VmCore.SOf(P[2]);
    if Pos(#0, Nl) > 0 then
      raise VmCore.ValueErr('embedded null character');
    TIOValidateNewline(Nl);
  end;
  Lb := TIOOptBool(P[3], F.LineBuffering);
  Wt := TIOOptBool(P[4], F.WriteThrough);
  VmCore.CallMethod(S, 'flush', []);
  F.B2CRatio := 0.0;
  if NlGiven then
    TIOSetNewline(F, Nl, P[2] = VmCore.NoneO);
  TIOChangeEncoding(F, P[0], P[1], NlGiven);
  F.LineBuffering := Lb;
  F.WriteThrough := Wt;
  Result := VmCore.None;
end;

{ _io_TextIOWrapper_write_impl }
function TextIOWrite(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  Text: string;
  TextLen, BytesLen: Int64;
  HasLf, NeedFlush, TextNeedFlush: Boolean;
  B: TRef;
  BStr: RawByteString;
  BArr: TByteArray;
  C: TVmIncCodec;
begin
  F := TVmTextIO(S);
  { METH_O }
  if A.NKw > 0 then
    raise VmCore.TypeErr(IOQual(S.Typ) +
      '.write() takes no keyword arguments');
  if A.N <> 1 then
    raise VmCore.TypeErr(Format('%s.write() takes exactly one argument ' +
      '(%d given)', [IOQual(S.Typ), A.N]));
  if not VmCore.IsStr(A.Arg(0)) then
    raise VmCore.TypeErr('write() argument must be str, not ' +
      Copy(A.Arg(0).Typ.Name, 1, 200));
  TIOCheckAttached(F);
  TIOCheckClosed(F, S);
  if F.Encoder = nil then
    raise IOUnsupported('not writable');
  Text := VmCore.SOf(A.Arg(0));
  TextLen := PyStr.Len(Text);
  HasLf := False;
  if ((F.WriteTranslate and (F.WriteNl <> '')) or F.LineBuffering) and
    (Pos(#10, Text) > 0) then
    HasLf := True;
  if HasLf and F.WriteTranslate and (F.WriteNl <> '') then
    Text := StringReplace(Text, #10, F.WriteNl, [rfReplaceAll]);
  TextNeedFlush := F.WriteThrough;
  NeedFlush := F.LineBuffering and (HasLf or (Pos(#13, Text) > 0));
  { the encoder is called as textiowrapper_write calls it; when it is
    the native incremental codec of this unit, the call goes straight
    to it, with the same checks and the same errors }
  if Ob(F.Encoder) is TVmIncCodec then
  begin
    C := TVmIncCodec(Ob(F.Encoder));
    try
      BArr := C.Enc.Encode(Text, False);
    except
      on E: Codecs.ECodecsUnicodeEncodeError do
        raise EncodeErrorOf(E, Ob(VmCore.NewStr(Text)));
      on E: Codecs.ECodecsUnicodeError do
        raise VmCore.ErrOf(VmCore.exUnicodeError, E.Message);
    end;
    BStr := ToText(BArr);
  end
  else
  begin
    B := VmCore.CallMethod(Ob(F.Encoder), 'encode',
      [Ob(VmCore.NewStr(Text))]);
    if not VmCore.IsBytes(Ob(B)) then
      raise VmCore.TypeErr('encoder should return a bytes object, not ''' +
        Copy(Ob(B).Typ.Name, 1, 200) + '''');
    BStr := DataArg('write', Ob(B));
  end;
  BytesLen := Length(BStr);
  if BytesLen >= F.ChunkSize then
    while F.PendingOn do
      TIOWriteFlush(F);
  if not F.PendingOn then
  begin
    F.Pending := BStr;
    F.PendingLen := BytesLen;
    F.PendingOn := True;
  end
  else if BytesLen > 0 then
  begin
    { append with room to grow, so that the appends are amortized
      constant, as the pending_bytes writer of textio.c is }
    if F.PendingLen + BytesLen > Length(F.Pending) then
      SetLength(F.Pending, (F.PendingLen + BytesLen) * 2 + 64);
    Move(BStr[1], F.Pending[F.PendingLen + 1], BytesLen);
    F.PendingLen := F.PendingLen + BytesLen;
  end;
  if (F.PendingLen >= F.ChunkSize) or NeedFlush or TextNeedFlush then
    TIOWriteFlush(F);
  if NeedFlush then
    VmCore.CallMethod(Ob(F.Buffer), 'flush', []);
  if F.Snapshot <> nil then
  begin
    TIOSetDecoded(F, nil);
    F.Snapshot := nil;
  end;
  if F.Decoder <> nil then
    if Ob(F.Decoder) is TVmIncCodec then
    begin
      { IncResetM, without the call through the machine }
      C := TVmIncCodec(Ob(F.Decoder));
      if C.Dec <> nil then
        C.Dec.Reset
      else
        C.Enc.Reset;
    end
    else
      VmCore.CallMethod(Ob(F.Decoder), 'reset', []);
  Result := VmCore.NewInt(TextLen);
end;

{ _io_TextIOWrapper_read_impl }
function TextIORead(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  N, Remaining: Int64;
  R, Bytes, Decoded: TRef;
  Parts: array of TRef;
  HasChunks, Res: Boolean;
  I, NP: Int64;
  Out: string;
begin
  F := TVmTextIO(S);
  IONoKw(S.Typ, 'read', A);
  VmCore.CheckPos('read', A, 0, 1);
  N := -1;
  if A.N > 0 then
    N := IOOptSsize(A.Arg(0), -1);
  TIOCheckAttached(F);
  TIOCheckClosed(F, S);
  if F.Decoder = nil then
    raise IOUnsupported('not readable');
  TIOWriteFlush(F);
  if N < 0 then
  begin
    { read everything }
    Bytes := VmCore.CallMethod(Ob(F.Buffer), 'read', []);
    Decoded := TIODecode(F, Ob(Bytes), True);
    R := TIOGetDecoded(F, -1);
    R := VmCore.NewStr(VmCore.SOf(Ob(R)) + VmCore.SOf(Ob(Decoded)));
    if F.Snapshot <> nil then
    begin
      TIOSetDecoded(F, nil);
      F.Snapshot := nil;
    end;
    Exit(R);
  end;
  Remaining := N;
  R := TIOGetDecoded(F, N);
  Remaining := Remaining - PyStr.Len(VmCore.SOf(Ob(R)));
  HasChunks := False;
  SetLength(Parts, 0);
  while Remaining > 0 do
  begin
    Res := TIOReadChunk(F, Remaining);
    if not Res then
      Break;
    if not HasChunks then
    begin
      HasChunks := True;
      SetLength(Parts, 0);
    end;
    if PyStr.Len(VmCore.SOf(Ob(R))) > 0 then
    begin
      NP := Length(Parts);
      SetLength(Parts, NP + 1);
      Parts[NP] := R;
    end;
    R := TIOGetDecoded(F, Remaining);
    Remaining := Remaining - PyStr.Len(VmCore.SOf(Ob(R)));
  end;
  if HasChunks then
  begin
    NP := Length(Parts);
    SetLength(Parts, NP + 1);
    Parts[NP] := R;
    Out := '';
    for I := 0 to High(Parts) do
      Out := Out + VmCore.SOf(Ob(Parts[I]));
    R := VmCore.NewStr(Out);
  end;
  Exit(R);
end;

{ _io_TextIOWrapper_readline_impl }
function TextIOReadline(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  N: Int64;
begin
  F := TVmTextIO(S);
  IONoKw(S.Typ, 'readline', A);
  VmCore.CheckPos('readline', A, 0, 1);
  N := -1;
  if A.N > 0 then
    N := VmCore.IndexInt(A.Arg(0));
  TIOCheckAttached(F);
  Result := TIOReadline(F, S, N);
end;

{ _io_TextIOWrapper_seek_impl }
function TextIOSeek(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  CookieObj, Res, InputChunk, Decoded, Snap: TRef;
  Whence: Integer;
  C: TIOCookie;
begin
  F := TVmTextIO(S);
  IONoKw(S.Typ, 'seek', A);
  VmCore.CheckPos('seek', A, 1, 2);
  CookieObj := A.Arg(0);
  Whence := 0;
  if A.N > 1 then
    Whence := VmCore.IndexInt(A.Arg(1));
  TIOCheckAttached(F);
  TIOCheckClosed(F, S);
  if not F.Seekable then
    raise IOUnsupported('underlying stream is not seekable');
  case Whence of
    1:
      begin
        { SEEK_CUR }
        if VmCore.CompareBool(Ob(CookieObj), Ob(VmCore.NewInt(0)), opEq)
          then
          CookieObj := VmCore.CallMethod(S, 'tell', [])
        else
          raise IOUnsupported('can''t do nonzero cur-relative seeks');
      end;
    2:
      begin
        { SEEK_END }
        if not VmCore.CompareBool(Ob(CookieObj), Ob(VmCore.NewInt(0)),
          opEq) then
          raise IOUnsupported('can''t do nonzero end-relative seeks');
        VmCore.CallMethod(S, 'flush', []);
        TIOSetDecoded(F, nil);
        F.Snapshot := nil;
        if F.Decoder <> nil then
          VmCore.CallMethod(Ob(F.Decoder), 'reset', []);
        Res := VmCore.CallMethod(Ob(F.Buffer), 'seek',
          [Ob(VmCore.NewInt(0)), Ob(VmCore.NewInt(2))]);
        if F.Encoder <> nil then
          TIOEncoderReset(F, VmCore.CompareBool(Ob(Res),
            Ob(VmCore.NewInt(0)), opEq));
        Exit(Res);
      end;
    0: ;
    else
      raise VmCore.ValueErr(Format('invalid whence (%d, should be 0, ' +
        '1 or 2)', [Whence]));
  end;
  if VmCore.CompareBool(Ob(CookieObj), Ob(VmCore.NewInt(0)), opLt) then
    raise VmCore.ValueErr('negative seek position ' +
      VmCore.ReprS(Ob(CookieObj)));
  VmCore.CallMethod(S, 'flush', []);
  TIOParseCookie(C, CookieObj);
  Res := VmCore.CallMethod(Ob(F.Buffer), 'seek',
    [Ob(VmCore.NewInt(C.StartPos))]);
  TIOSetDecoded(F, nil);
  F.Snapshot := nil;
  if F.Decoder <> nil then
    TIODecoderSetState(F, C);
  if C.CharsToSkip <> 0 then
  begin
    InputChunk := VmCore.CallMethod(Ob(F.Buffer), 'read',
      [Ob(VmCore.NewInt(C.BytesToFeed))]);
    if not VmCore.IsBytes(Ob(InputChunk)) then
      raise VmCore.TypeErr('underlying read() should have returned a ' +
        'bytes object, not ''' + Copy(Ob(InputChunk).Typ.Name, 1, 200) +
        '''');
    Snap := VmCore.Tuple2(Ob(VmCore.NewInt(C.DecFlags)), Ob(InputChunk));
    F.Snapshot := Snap;
    Decoded := VmCore.CallMethod(Ob(F.Decoder), 'decode',
      [Ob(InputChunk), Ob(VmCore.NewBool(C.NeedEof))]);
    if not VmCore.IsStr(Ob(Decoded)) then
      raise VmCore.TypeErr('decoder should return a string result, not ''' +
        Copy(Ob(Decoded).Typ.Name, 1, 200) + '''');
    TIOSetDecoded(F, Decoded);
    if Length(F.Decoded) < C.CharsToSkip then
      raise VmCore.ErrOf(VmCore.exOSError,
        'can''t restore logical file position');
    F.DecodedUsed := C.CharsToSkip;
  end
  else
  begin
    Snap := VmCore.Tuple2(Ob(VmCore.NewInt(C.DecFlags)),
      Ob(VmCore.NewBytes('')));
    F.Snapshot := Snap;
  end;
  if F.Encoder <> nil then
    TIOEncoderSetState(F, C);
  Result := CookieObj;
end;

{ _io_TextIOWrapper_tell_impl }
function TextIOTell(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  PosObj, NextInput, SavedState, Decoded: TRef;
  T: TVmTuple;
  C: TIOCookie;
  CharsToSkip, CharsDecoded, SkipBytes, SkipBack: Int64;
  DecBufferLen, DecFlags: Int64;
  Input: RawByteString;
  InputLen, I: Int64;
  Broken: Boolean;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'tell', A);
  TIOCheckAttached(F);
  TIOCheckClosed(F, S);
  if not F.Seekable then
    raise IOUnsupported('underlying stream is not seekable');
  if not F.Telling then
    raise VmCore.ErrOf(VmCore.exOSError,
      'telling position disabled by next() call');
  TIOWriteFlush(F);
  VmCore.CallMethod(S, 'flush', []);
  PosObj := VmCore.CallMethod(Ob(F.Buffer), 'tell', []);
  if (F.Decoder = nil) or (F.Snapshot = nil) then
    Exit(PosObj);
  C.StartPos := VmCore.IntVal(Ob(PosObj));
  C.DecFlags := 0;
  C.BytesToFeed := 0;
  C.CharsToSkip := 0;
  C.NeedEof := False;
  T := VmCore.TupleOf(F.Snapshot);
  C.DecFlags := VmCore.IntVal(Ob(T.A[0]));
  NextInput := T.A[1];
  Input := DataArg('tell', Ob(NextInput));
  InputLen := Length(Input);
  C.StartPos := C.StartPos - InputLen;
  if F.DecodedUsed = 0 then
    Exit(TIOBuildCookie(C));
  CharsToSkip := F.DecodedUsed;
  SavedState := VmCore.CallMethod(Ob(F.Decoder), 'getstate', []);
  try
    { fast search for an acceptable start point }
    SkipBytes := Trunc(F.B2CRatio * CharsToSkip);
    SkipBack := 1;
    while SkipBytes > 0 do
    begin
      TIODecoderSetState(F, C);
      CharsDecoded := TIODecodeLen(F, Input, 0, SkipBytes);
      if CharsDecoded <= CharsToSkip then
      begin
        TIOGetStateLen(F, DecBufferLen, DecFlags);
        if DecBufferLen = 0 then
        begin
          C.DecFlags := DecFlags;
          CharsToSkip := CharsToSkip - CharsDecoded;
          Break;
        end;
        SkipBytes := SkipBytes - DecBufferLen;
        SkipBack := 1;
      end
      else
      begin
        SkipBytes := SkipBytes - SkipBack;
        SkipBack := SkipBack * 2;
      end;
    end;
    if SkipBytes <= 0 then
    begin
      SkipBytes := 0;
      TIODecoderSetState(F, C);
    end;
    C.StartPos := C.StartPos + SkipBytes;
    C.CharsToSkip := CharsToSkip;
    if CharsToSkip <> 0 then
    begin
      { feed the decoder one byte at a time }
      CharsDecoded := 0;
      I := SkipBytes;
      C.BytesToFeed := 0;
      Broken := False;
      while I < InputLen do
      begin
        CharsDecoded := CharsDecoded + TIODecodeLen(F, Input, I, 1);
        C.BytesToFeed := C.BytesToFeed + 1;
        TIOGetStateLen(F, DecBufferLen, DecFlags);
        if (DecBufferLen = 0) and (CharsDecoded <= CharsToSkip) then
        begin
          C.StartPos := C.StartPos + C.BytesToFeed;
          CharsToSkip := CharsToSkip - CharsDecoded;
          C.DecFlags := DecFlags;
          C.BytesToFeed := 0;
          CharsDecoded := 0;
        end;
        if CharsDecoded >= CharsToSkip then
        begin
          Broken := True;
          Break;
        end;
        Inc(I);
      end;
      if not Broken then
      begin
        { signal EOF to get more }
        Decoded := VmCore.CallMethod(Ob(F.Decoder), 'decode',
          [Ob(VmCore.NewBytes('')), VmCore.TrueO]);
        if not VmCore.IsStr(Ob(Decoded)) then
          raise VmCore.TypeErr('decoder should return a string result, ' +
            'not ''' + Copy(Ob(Decoded).Typ.Name, 1, 200) + '''');
        CharsDecoded := CharsDecoded + PyStr.Len(VmCore.SOf(Ob(Decoded)));
        C.NeedEof := True;
        if CharsDecoded < CharsToSkip then
          raise VmCore.ErrOf(VmCore.exOSError,
            'can''t reconstruct logical file position');
      end;
    end;
    VmCore.CallMethod(Ob(F.Decoder), 'setstate', [Ob(SavedState)]);
    C.CharsToSkip := CharsToSkip;
    Result := TIOBuildCookie(C);
  except
    on E: Exception do
    begin
      try
        VmCore.CallMethod(Ob(F.Decoder), 'setstate', [Ob(SavedState)]);
      except
      end;
      raise;
    end;
  end;
end;

{ _io_TextIOWrapper_truncate_impl }
function TextIOTruncate(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  Pos: TVmObj;
begin
  F := TVmTextIO(S);
  IONoKw(S.Typ, 'truncate', A);
  VmCore.CheckPos('truncate', A, 0, 1);
  if A.N > 0 then
    Pos := A.Arg(0)
  else
    Pos := VmCore.NoneO;
  TIOCheckAttached(F);
  VmCore.CallMethod(S, 'flush', []);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'truncate', [Pos]);
end;

{ textiowrapper_repr }
function TextIORepr(S: TVmObj): TRef;
var
  F: TVmTextIO;
  NameObj, ModeObj: TRef;
  Out: string;
begin
  F := TVmTextIO(S);
  TIOCheckInit(F);
  Out := '<_io.TextIOWrapper';
  if not VmCore.ReprEnter(S) then
    raise VmCore.ErrOf(VmCore.exRuntimeError, 'reentrant call inside ' +
      S.Typ.Name + '.__repr__');
  try
    NameObj := VmCore.TryAttrS(S, 'name');
    if NameObj <> nil then
      Out := Out + ' name=' + VmCore.ReprS(Ob(NameObj));
    ModeObj := VmCore.TryAttrS(S, 'mode');
    if ModeObj <> nil then
      Out := Out + ' mode=' + VmCore.ReprS(Ob(ModeObj));
    Out := Out + ' encoding=' + VmCore.ReprS(Ob(F.Encoding)) + '>';
  finally
    VmCore.ReprLeave(S);
  end;
  Result := VmCore.NewStr(Out);
end;

{ the inquiries, each forwarding to the buffer }

function TextIOFileno(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'fileno', A);
  TIOCheckAttached(F);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'fileno', []);
end;

function TextIOSeekable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'seekable', A);
  TIOCheckAttached(F);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'seekable', []);
end;

function TextIOReadable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'readable', A);
  TIOCheckAttached(F);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'readable', []);
end;

function TextIOWritable(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'writable', A);
  TIOCheckAttached(F);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'writable', []);
end;

function TextIOIsatty(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'isatty', A);
  TIOCheckAttached(F);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'isatty', []);
end;

{ _io_TextIOWrapper_flush_impl }
function TextIOFlush(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'flush', A);
  TIOCheckAttached(F);
  TIOCheckClosed(F, S);
  F.Telling := F.Seekable;
  TIOWriteFlush(F);
  Result := VmCore.CallMethod(Ob(F.Buffer), 'flush', []);
end;

{ _io_TextIOWrapper_close_impl }
function TextIOClose(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmTextIO;
  R: TRef;
  Saved: Exception;
begin
  F := TVmTextIO(S);
  IONoArgs(S.Typ, 'close', A);
  TIOCheckAttached(F);
  R := VmCore.GetAttrS(Ob(F.Buffer), 'closed');
  if VmCore.Truth(Ob(R)) then
    Exit(VmCore.None);
  Saved := nil;
  if F.Finalizing then
    try
      VmCore.CallMethod(Ob(F.Buffer), '_dealloc_warn', [S]);
    except
    end;
  try
    VmCore.CallMethod(S, 'flush', []);
  except
    on E: Exception do
      Saved := E;
  end;
  try
    Result := VmCore.CallMethod(Ob(F.Buffer), 'close', []);
  except
    on E: Exception do
    begin
      if Saved <> nil then
        Saved.Free;
      raise;
    end;
  end;
  if Saved <> nil then
    raise Saved;
end;

{ textiowrapper_iternext }
function TextIOIterNext(S: TVmObj): TRef;
var
  F: TVmTextIO;
  Line: TRef;
begin
  F := TVmTextIO(S);
  TIOCheckAttached(F);
  F.Telling := False;
  if S.Typ = tyTextIO then
    Line := TIOReadline(F, S, -1)
  else
  begin
    Line := VmCore.CallMethod(S, 'readline', []);
    if not VmCore.IsStr(Ob(Line)) then
      raise VmCore.ErrOf(VmCore.exOSError,
        'readline() should have returned a str object, not ''' +
        Copy(Ob(Line).Typ.Name, 1, 200) + '''');
  end;
  if PyStr.Len(VmCore.SOf(Ob(Line))) = 0 then
  begin
    { reached EOF or would have blocked }
    F.Snapshot := nil;
    F.Telling := F.Seekable;
    Exit(nil);
  end;
  Result := Line;
end;

{ the getsets }

function TextIONameGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  TIOCheckAttached(F);
  Result := VmCore.GetAttrS(Ob(F.Buffer), 'name');
end;

function TextIOClosedGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  TIOCheckAttached(F);
  Result := VmCore.GetAttrS(Ob(F.Buffer), 'closed');
end;

function TextIONewlinesGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
  R: TRef;
begin
  F := TVmTextIO(S);
  TIOCheckAttached(F);
  if F.Decoder = nil then
    Exit(VmCore.None);
  R := VmCore.TryAttrS(Ob(F.Decoder), 'newlines');
  if R = nil then
    Exit(VmCore.None);
  Result := R;
end;

function TextIOErrorsGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  TIOCheckInit(F);
  Result := F.Errors;
end;

function TextIOEncodingGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  Result := F.Encoding;
end;

function TextIOBufferGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  Result := F.Buffer;
end;

function TextIOLineBufferingGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmTextIO(S).LineBuffering);
end;

function TextIOWriteThroughGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmTextIO(S).WriteThrough);
end;

function TextIOFinalizingGet(S: TVmObj): TRef;
begin
  Result := VmCore.NewBool(TVmTextIO(S).Finalizing);
end;

procedure TextIOFinalizingSet(S, V: TVmObj);
begin
  TVmTextIO(S).Finalizing := VmCore.Truth(V);
end;

function TextIOChunkSizeGet(S: TVmObj): TRef;
var
  F: TVmTextIO;
begin
  F := TVmTextIO(S);
  TIOCheckAttached(F);
  Result := VmCore.NewInt(F.ChunkSize);
end;

procedure TextIOChunkSizeSet(S, V: TVmObj);
var
  F: TVmTextIO;
  N: Int64;
begin
  F := TVmTextIO(S);
  TIOCheckAttached(F);
  N := VmCore.IndexInt(V);
  if N <= 0 then
    raise VmCore.ValueErr('a strictly positive integer is required');
  F.ChunkSize := N;
end;

procedure MakeTextIOType;
var
  T: TVmType;
begin
  tyTextIO := VmCore.NewStatic('_io.TextIOWrapper', tyTextIOBase,
    TVmTextIO, [tfBase, tfDict, tfWeak]);
  T := tyTextIO;
  T.S[sNew] := @VmTypes.ObjectNew;
  T.S[sInit] := @TextIOWrapperInit;
  T.S[sRepr] := @TextIORepr;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @TextIOIterNext;
  VmCore.AddMethod(T, 'detach', @TextIODetach, mkAny);
  VmCore.AddMethod(T, 'reconfigure', @TextIOReconfigure, mkAny);
  VmCore.AddMethod(T, 'write', @TextIOWrite, mkAny);
  VmCore.AddMethod(T, 'read', @TextIORead, mkAny);
  VmCore.AddMethod(T, 'readline', @TextIOReadline, mkAny);
  VmCore.AddMethod(T, 'flush', @TextIOFlush, mkAny);
  VmCore.AddMethod(T, 'close', @TextIOClose, mkAny);
  VmCore.AddMethod(T, 'fileno', @TextIOFileno, mkAny);
  VmCore.AddMethod(T, 'seekable', @TextIOSeekable, mkAny);
  VmCore.AddMethod(T, 'readable', @TextIOReadable, mkAny);
  VmCore.AddMethod(T, 'writable', @TextIOWritable, mkAny);
  VmCore.AddMethod(T, 'isatty', @TextIOIsatty, mkAny);
  VmCore.AddMethod(T, 'seek', @TextIOSeek, mkAny);
  VmCore.AddMethod(T, 'tell', @TextIOTell, mkAny);
  VmCore.AddMethod(T, 'truncate', @TextIOTruncate, mkAny);
  VmCore.AddMethod(T, '__reduce__', @IOCannotPickle, mkAny);
  VmCore.AddMethod(T, '__reduce_ex__', @IOCannotPickle, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'encoding', @TextIOEncodingGet);
  VmCore.AddGet(T, 'buffer', @TextIOBufferGet);
  VmCore.AddGet(T, 'line_buffering', @TextIOLineBufferingGet);
  VmCore.AddGet(T, 'write_through', @TextIOWriteThroughGet);
  VmCore.AddGet(T, '_finalizing', @TextIOFinalizingGet,
    @TextIOFinalizingSet);
  VmCore.AddGet(T, 'name', @TextIONameGet);
  VmCore.AddGet(T, 'closed', @TextIOClosedGet);
  VmCore.AddGet(T, 'newlines', @TextIONewlinesGet);
  VmCore.AddGet(T, 'errors', @TextIOErrorsGet);
  VmCore.AddGet(T, '_CHUNK_SIZE', @TextIOChunkSizeGet,
    @TextIOChunkSizeSet);
  T.Doc := 'Character and line based layer over a BufferedIOBase object, ' +
    'buffer.'#10#10 + 'encoding gives the name of the encoding that the ' +
    'stream will be decoded or encoded with. It defaults to ' +
    'locale.getencoding().'#10#10 + 'errors determines the strictness of ' +
    'encoding and decoding (see help(codecs.Codec) or the documentation ' +
    'for codecs.register) and defaults to "strict".'#10#10 +
    'newline controls how line endings are handled. It can be None, ' +
    ''''', ''\n'', ''\r'', and ''\r\n''.  It works as follows:'#10#10 +
    '* On input, if newline is None, universal newlines mode is enabled. ' +
    'Lines in the input can end in ''\n'', ''\r'', or ''\r\n'', and these ' +
    'are translated into ''\n'' before being returned to the caller. If ' +
    'it is '''', universal newline mode is enabled, but line endings are ' +
    'returned to the caller untranslated. If it has any of the other ' +
    'legal values, input lines are only terminated by the given string, ' +
    'and the line ending is returned to the caller untranslated.'#10#10 +
    '* On output, if newline is None, any ''\n'' characters written are ' +
    'translated to the system default line separator, os.linesep. If ' +
    'newline is '''' or ''\n'', no translation takes place. If newline is ' +
    'any of the other legal values, any ''\n'' characters written are ' +
    'translated to the given string.'#10#10 +
    'If line_buffering is True, a call to flush is implied when a call ' +
    'to write contains a newline character.';
  VmCore.ReadyType(T);
end;


{ ---- open, open_code, text_encoding of _iomodule.c ---- }

{ _io_open_impl.  The path is passed to FileIO as it is: FileIO does
  the same PyOS_FSPath conversion, and the "invalid file" check of the
  C code cannot fire after PyOS_FSPath.  On the error path the object
  built so far is closed, as in C, but the exceptions are not chained. }
function IoOpen(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  FileO, Opener: TVmObj;
  Mode, Enc, Err, Nl, RawMode: string;
  EncGiven, ErrGiven, NlGiven: Boolean;
  Buffering, BlkSize: Int64;
  CloseFd, LineBuffering, IsTty: Boolean;
  Creating, Reading, Writing, Appending, Updating: Boolean;
  Text, Binary: Boolean;
  I: Integer;
  PathOrFd, Raw, Buffer, Wrapper, ModeObj, R, OpenerRef: TRef;
  EncObj, ErrObj, NlObj: TRef;
  Res: TRef;
begin
  P := VmCore.ParseKw('open', A, ['file', 'mode', 'buffering', 'encoding',
    'errors', 'newline', 'closefd', 'opener'], 1, 0, 8);
  FileO := P[0];
  Mode := 'r';
  if P[1] <> nil then
  begin
    if not VmCore.IsStr(P[1]) then
      raise VmCore.TypeErr('open() argument ''mode'' must be str, not ' +
        Copy(P[1].Typ.Name, 1, 200));
    Mode := VmCore.SOf(P[1]);
    if Pos(#0, Mode) > 0 then
      raise VmCore.ValueErr('embedded null character');
  end;
  Buffering := -1;
  if P[2] <> nil then
    Buffering := VmCore.IndexInt(P[2]);
  EncGiven := False;
  Enc := '';
  if (P[3] <> nil) and (P[3] <> VmCore.NoneO) then
  begin
    if not VmCore.IsStr(P[3]) then
      raise VmCore.TypeErr('open() argument ''encoding'' must be str or ' +
        'None, not ' + Copy(P[3].Typ.Name, 1, 200));
    Enc := VmCore.SOf(P[3]);
    if Pos(#0, Enc) > 0 then
      raise VmCore.ValueErr('embedded null character');
    EncGiven := True;
  end;
  ErrGiven := False;
  Err := '';
  if (P[4] <> nil) and (P[4] <> VmCore.NoneO) then
  begin
    if not VmCore.IsStr(P[4]) then
      raise VmCore.TypeErr('open() argument ''errors'' must be str or ' +
        'None, not ' + Copy(P[4].Typ.Name, 1, 200));
    Err := VmCore.SOf(P[4]);
    if Pos(#0, Err) > 0 then
      raise VmCore.ValueErr('embedded null character');
    ErrGiven := True;
  end;
  NlGiven := False;
  Nl := '';
  if (P[5] <> nil) and (P[5] <> VmCore.NoneO) then
  begin
    if not VmCore.IsStr(P[5]) then
      raise VmCore.TypeErr('open() argument ''newline'' must be str or ' +
        'None, not ' + Copy(P[5].Typ.Name, 1, 200));
    Nl := VmCore.SOf(P[5]);
    if Pos(#0, Nl) > 0 then
      raise VmCore.ValueErr('embedded null character');
    NlGiven := True;
  end;
  CloseFd := True;
  if P[6] <> nil then
    CloseFd := VmCore.Truth(P[6]);
  Opener := VmCore.NoneO;
  if P[7] <> nil then
    Opener := P[7];
  { decode the mode }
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
        raise VmCore.ValueErr('invalid mode: ''' + Mode + '''');
    end;
    { a character must not be duplicated }
    if Pos(Mode[I], Copy(Mode, I + 1, MaxInt)) > 0 then
      raise VmCore.ValueErr('invalid mode: ''' + Mode + '''');
  end;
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
  { parameter validation }
  if Text and Binary then
    raise VmCore.ValueErr('can''t have text and binary mode at once');
  if Ord(Creating) + Ord(Reading) + Ord(Writing) + Ord(Appending) > 1 then
    raise VmCore.ValueErr('must have exactly one of create/read/write/' +
      'append mode');
  if Binary and EncGiven then
    raise VmCore.ValueErr('binary mode doesn''t take an encoding argument');
  if Binary and ErrGiven then
    raise VmCore.ValueErr('binary mode doesn''t take an errors argument');
  if Binary and NlGiven then
    raise VmCore.ValueErr('binary mode doesn''t take a newline argument');
  if Binary and (Buffering = 1) then
    if Assigned(VmTypes.WarnHook) then
      VmTypes.WarnHook(VmCore.exRuntimeWarning,
        'line buffering (buffering=1) isn''t supported in binary mode, ' +
        'the default buffer size will be used');
  Res := nil;
  try
    { the raw file stream }
    PathOrFd := FileO;
    OpenerRef := Opener;
    Raw := VmCore.CallRefs(Ob(tyFileIO), [PathOrFd,
      Ob(VmCore.NewStr(RawMode)), Ob(VmCore.NewBool(CloseFd)), OpenerRef]);
    Res := Raw;
    ModeObj := VmCore.NewStr(Mode);
    { buffering }
    IsTty := False;
    if Buffering < 0 then
    begin
      R := VmCore.CallMethod(Ob(Raw), 'isatty', []);
      IsTty := VmCore.Truth(Ob(R));
    end;
    if (Buffering = 1) or IsTty then
    begin
      Buffering := -1;
      LineBuffering := True;
    end
    else
      LineBuffering := False;
    if Buffering < 0 then
    begin
      R := VmCore.GetAttrS(Ob(Raw), '_blksize');
      BlkSize := VmCore.IntVal(Ob(R));
      Buffering := BlkSize;
    end;
    if Buffering < 0 then
      raise VmCore.ValueErr('invalid buffering size');
    if Buffering = 0 then
    begin
      if not Binary then
        raise VmCore.ValueErr('can''t have unbuffered text I/O');
      Exit(Raw);
    end;
    { wrap into a buffered file }
    if Updating then
      Buffer := VmCore.CallRefs(Ob(tyBufferedRandom),
        [Raw, Ob(VmCore.NewInt(Buffering))])
    else if Creating or Writing or Appending then
      Buffer := VmCore.CallRefs(Ob(tyBufferedWriter),
        [Raw, Ob(VmCore.NewInt(Buffering))])
    else if Reading then
      Buffer := VmCore.CallRefs(Ob(tyBufferedReader),
        [Raw, Ob(VmCore.NewInt(Buffering))])
    else
      raise VmCore.ValueErr('unknown mode: ''' + Mode + '''');
    Res := Buffer;
    if Binary then
      Exit(Buffer);
    { wrap into a TextIOWrapper }
    EncObj := VmCore.NoneO;
    if EncGiven then
      EncObj := VmCore.NewStr(Enc);
    ErrObj := VmCore.NoneO;
    if ErrGiven then
      ErrObj := VmCore.NewStr(Err);
    NlObj := VmCore.NoneO;
    if NlGiven then
      NlObj := VmCore.NewStr(Nl);
    Wrapper := VmCore.CallRefs(Ob(tyTextIO), [Buffer, EncObj, ErrObj,
      NlObj, Ob(VmCore.NewBool(LineBuffering))]);
    Res := Wrapper;
    VmCore.SetAttrS(Ob(Wrapper), 'mode', Ob(ModeObj));
    Exit(Wrapper);
  except
    on E: Exception do
    begin
      if Res <> nil then
        try
          VmCore.CallMethod(Ob(Res), 'close', []);
        except
        end;
      raise;
    end;
  end;
end;

{ _io_open_code_impl: PyFile_OpenCodeObject without the hook, which is
  _io.open(path, 'rb') }
function IoOpenCode(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Refs: TRefs;
begin
  P := VmCore.ParseKw('open_code', A, ['path'], 1, 0, 1);
  if not VmCore.IsStr(P[0]) then
    raise VmCore.TypeErr('open_code() argument ''path'' must be str, not ' +
      Copy(P[0].Typ.Name, 1, 200));
  SetLength(Refs, 2);
  Refs[0] := P[0];
  Refs[1] := VmCore.NewStr('rb');
  Result := VmCore.CallRefs(Ob(VmCore.GetAttrS(Ob(S), 'open')), Refs);
end;

{ _io_text_encoding_impl.  warn_default_encoding and utf8_mode are off. }
function IoTextEncoding(S: TVmObj; const A: TArgs): TRef;
var
  Enc: TVmObj;
begin
  { METH_FASTCALL, positional only }
  if A.NKw > 0 then
    raise VmCore.TypeErr('_io.text_encoding() takes no keyword arguments');
  VmCore.CheckPos('text_encoding', A, 0, 2);
  Enc := VmCore.NoneO;
  if A.N > 0 then
    Enc := A.Arg(0);
  if (Enc = nil) or (Enc = VmCore.NoneO) then
    Exit(VmCore.NewStr('locale'));
  Result := Enc;
end;


{ ---- the types of the module ---- }

{ UnsupportedOperation: type('UnsupportedOperation', (OSError,
  ValueError), an empty dict), with __module__ 'io' as the C module
  gets it }
procedure MakeUnsupported;
var
  D: TVmDict;
  R: TRef;
  M: TRef;
begin
  D := VmCore.DictOf(VmCore.NewDict);
  M := VmCore.NewStr('io');
  D.PutS('__module__', Ob(M));
  R := VmCore.MakeClass('UnsupportedOperation',
    [VmCore.exOSError, VmCore.exValueError], D);
  UnsupportedOpRef := R;
  tyUnsupportedOp := TVmType(Ob(R));
end;

{ iobase_finalize of iobase.c, the tp_finalize of _IOBase, which every
  io type inherits: when the object goes away and is not closed, close
  it. The errors of close are silenced, as CPython does outside dev
  mode; an object whose closed cannot be evaluated is left alone }
procedure IoBaseFinalize(S: TVmObj);
var
  R: TRef;
begin
  try
    R := VmCore.TryAttrS(S, 'closed');
    if (R = nil) or VmCore.Truth(Ob(R)) then
      Exit;
  except
    on EVmError do
      Exit;
  end;
  { signal close() that it runs as part of the finalization }
  try
    VmCore.SetAttrS(S, '_finalizing', Ob(VmCore.TrueO));
  except
    on EVmError do
      R := nil;
  end;
  try
    R := VmCore.CallMethod(S, 'close', []);
  except
    on EVmError do
      R := nil;
  end;
end;

procedure MakeIoBaseTypes;
var
  T: TVmType;
begin
  { _IOBase }
  tyIOBase := VmCore.NewStatic('_io._IOBase', nil, TVmIOBase,
    [tfBase, tfDict, tfWeak]);
  T := tyIOBase;
  T.S[sNew] := @VmTypes.ObjectNew;
  T.S[sInit] := @VmTypes.ObjectInit;
  T.S[sIter] := @IOBaseIter;
  T.S[sNext] := @IOBaseIterNext;
  { tp_finalize: the slot of VmCore that Dealloc and the collector call
    when the object goes away; the subclasses inherit it }
  T.S[sDel] := @IoBaseFinalize;
  VmCore.AddMethod(T, 'seek', @IOBaseSeek, mkAny);
  VmCore.AddMethod(T, 'tell', @IOBaseTell, mkAny);
  VmCore.AddMethod(T, 'truncate', @IOBaseTruncate, mkAny);
  VmCore.AddMethod(T, 'flush', @IOBaseFlush, mkAny);
  VmCore.AddMethod(T, 'close', @IOBaseClose, mkAny);
  VmCore.AddMethod(T, 'seekable', @IOBaseSeekable, mkAny);
  VmCore.AddMethod(T, 'readable', @IOBaseReadable, mkAny);
  VmCore.AddMethod(T, 'writable', @IOBaseWritable, mkAny);
  VmCore.AddMethod(T, '_checkClosed', @IOBaseCheckClosed, mkAny);
  VmCore.AddMethod(T, '_checkSeekable', @IOBaseCheckSeekable, mkAny);
  VmCore.AddMethod(T, '_checkReadable', @IOBaseCheckReadable, mkAny);
  VmCore.AddMethod(T, '_checkWritable', @IOBaseCheckWritable, mkAny);
  VmCore.AddMethod(T, 'fileno', @IOBaseFileno, mkAny);
  VmCore.AddMethod(T, 'isatty', @IOBaseIsatty, mkAny);
  VmCore.AddMethod(T, '__enter__', @IOBaseEnter, mkAny);
  VmCore.AddMethod(T, '__exit__', @IOBaseExit, mkAny);
  VmCore.AddMethod(T, 'readline', @IOBaseReadline, mkAny);
  VmCore.AddMethod(T, 'readlines', @IOBaseReadlines, mkAny);
  VmCore.AddMethod(T, 'writelines', @IOBaseWritelines, mkAny);
  VmCore.AddGet(T, '__dict__', @IOGetDict);
  VmCore.AddGet(T, 'closed', @IOBaseClosedGet);
  T.Doc := 'The abstract base class for all I/O classes, acting on ' +
    'streams of bytes. There is no public constructor.'#10#10 +
    'This class provides dummy implementations for many methods that ' +
    'subclasses can override selectively; see the documentation for ' +
    'details.'#10#10 +
    'In addition to the methods and attributes documented here, ' +
    'IOBase instances also support the iterator protocol, and the ' +
    'with statement.';
  VmCore.ReadyType(T);

  { _RawIOBase }
  tyRawIOBase := VmCore.NewStatic('_io._RawIOBase', tyIOBase,
    TVmRawIOBase, [tfBase, tfDict, tfWeak]);
  T := tyRawIOBase;
  T.S[sNew] := @VmTypes.ObjectNew;
  T.S[sInit] := @VmTypes.ObjectInit;
  VmCore.AddMethod(T, 'read', @RawRead, mkAny);
  VmCore.AddMethod(T, 'readall', @RawReadAll, mkAny);
  VmCore.AddMethod(T, 'readinto', @RawNotImpl, mkAny);
  VmCore.AddMethod(T, 'write', @RawNotImpl, mkAny);
  T.Doc := 'Base class for raw binary I/O.';
  VmCore.ReadyType(T);

  { _BufferedIOBase }
  tyBufferedIOBase := VmCore.NewStatic('_io._BufferedIOBase', tyIOBase,
    TVmBufferedIOBase, [tfBase, tfDict, tfWeak]);
  T := tyBufferedIOBase;
  T.S[sNew] := @VmTypes.ObjectNew;
  T.S[sInit] := @VmTypes.ObjectInit;
  VmCore.AddMethod(T, 'detach', @BUBDetach, mkAny);
  VmCore.AddMethod(T, 'read', @BUBRead, mkAny);
  VmCore.AddMethod(T, 'read1', @BUBRead1, mkAny);
  VmCore.AddMethod(T, 'readinto', @BUBReadInto, mkAny);
  VmCore.AddMethod(T, 'readinto1', @BUBReadInto1, mkAny);
  VmCore.AddMethod(T, 'write', @BUBWrite, mkAny);
  T.Doc := 'Base class for buffered IO objects.'#10#10 +
    'The main difference with RawIOBase is that the read() method ' +
    'supports omitting the size argument, and does not have a default ' +
    'implementation that defers to readinto().'#10#10 +
    'In addition, read(), readinto() and write() may raise ' +
    'BlockingIOError if the underlying raw stream is in non-blocking ' +
    'mode and not ready; unlike their raw counterparts, they will never ' +
    'return None.'#10#10 +
    'A typical implementation should not inherit from a RawIOBase ' +
    'implementation, but wrap one.';
  VmCore.ReadyType(T);

  { _TextIOBase }
  tyTextIOBase := VmCore.NewStatic('_io._TextIOBase', tyIOBase,
    TVmTextIOBase, [tfBase, tfDict, tfWeak]);
  T := tyTextIOBase;
  T.S[sNew] := @VmTypes.ObjectNew;
  T.S[sInit] := @VmTypes.ObjectInit;
  VmCore.AddMethod(T, 'detach', @TUBDetach, mkAny);
  VmCore.AddMethod(T, 'read', @TUBRead, mkAny);
  VmCore.AddMethod(T, 'readline', @TUBReadline, mkAny);
  VmCore.AddMethod(T, 'write', @TUBWrite, mkAny);
  VmCore.AddGet(T, 'encoding', @TUBNoneGet);
  VmCore.AddGet(T, 'errors', @TUBNoneGet);
  VmCore.AddGet(T, 'newlines', @TUBNoneGet);
  T.Doc := 'Base class for text I/O.'#10#10 +
    'This class provides a character and line based interface to ' +
    'stream I/O. There is no readinto method because Python''s ' +
    'character strings are immutable.';
  VmCore.ReadyType(T);
end;

{ the types of _io, once; the later parts add theirs here }
procedure EnsureIoTypes;
begin
  if IoTypesMade then
    Exit;
  IoTypesMade := True;
  MakeUnsupported;
  MakeIoBaseTypes;
  MakeFileIOType;
  MakeBytesIOTypes;
  MakeNlDecoderType;
  MakeStringIOType;
  MakeBufferedTypes;
  MakeTextIOType;
end;

{ create_stdio of Python/pylifecycle.c: the standard stream on the fd N
  (0 stdin, 1 stdout, 2 stderr), a TextIOWrapper over the buffered
  FileIO that io.open makes; None when the fd is not valid }
function MakeStdStream(N: Integer): TRef;
var
  Refs: TRefs;
  Ar: TArgs;
  Buf, Raw, Stream, R: TRef;
  Name, Enc, Err, Mode: string;
  WriteMode, IsTty: Boolean;
  P: Integer;
  CS: PChar;
begin
  { is_valid_fd: the fd must be open }
  if not Os.OsIsValidFd(N) then
    Exit(VmCore.None);
  WriteMode := N <> 0;
  case N of
    0: Name := '<stdin>';
    1: Name := '<stdout>';
    else
      Name := '<stderr>';
  end;
  { config->stdio_encoding: PYTHONIOENCODING, or the locale encoding,
    normalized to the canonical name of the codec, as config reading
    does with _PyCodec_Lookup }
  Enc := GetEnvironmentVariable('PYTHONIOENCODING');
  Err := '';
  if Enc <> '' then
  begin
    P := Pos(':', Enc);
    if P > 0 then
    begin
      Err := Copy(Enc, P + 1, MaxInt);
      Enc := Copy(Enc, 1, P - 1);
    end;
  end;
  if Enc = '' then
  begin
    CS := tio_nl_langinfo(TIO_CODESET);
    if CS = nil then
      Enc := 'UTF-8'
    else
      Enc := String(CS);
  end;
  Enc := Codecs.LookupCodec(Enc).Name;
  { init_sys_streams gives stderr backslashreplace whatever the
    configuration says }
  if N = 2 then
    Err := 'backslashreplace'
  else if Err = '' then
    Err := 'strict';
  { buf = io.open(fd, mode, -1, None, None, None, False) }
  if WriteMode then
    Mode := 'wb'
  else
    Mode := 'rb';
  SetLength(Refs, 7);
  Refs[0] := VmCore.NewInt(N);
  Refs[1] := VmCore.NewStr(Mode);
  Refs[2] := VmCore.NewInt(-1);
  Refs[3] := VmCore.None;
  Refs[4] := VmCore.None;
  Refs[5] := VmCore.None;
  Refs[6] := VmCore.NewBool(False);
  Ar := VmCore.MakeArgs(Refs, 7, nil);
  Buf := IoOpen(nil, Ar);
  { raw = buf.raw; raw.name = name }
  Raw := VmCore.GetAttrS(Ob(Buf), 'raw');
  VmCore.SetAttrS(Ob(Raw), 'name', Ob(VmCore.NewStr(Name)));
  R := VmCore.CallMethod(Ob(Raw), 'isatty', []);
  IsTty := VmCore.Truth(Ob(R));
  { stream = io.TextIOWrapper(buf, encoding, errors, '\n',
    line_buffering, write_through) }
  SetLength(Refs, 6);
  Refs[0] := Buf;
  Refs[1] := VmCore.NewStr(Enc);
  Refs[2] := VmCore.NewStr(Err);
  Refs[3] := VmCore.NewStr(#10);
  Refs[4] := VmCore.NewBool(IsTty or (N = 2));
  Refs[5] := VmCore.NewBool(False);
  Ar := VmCore.MakeArgs(Refs, 6, nil);
  Stream := VmCore.Call(Ob(tyTextIO), Ar);
  if WriteMode then
    Mode := 'w'
  else
    Mode := 'r';
  VmCore.SetAttrS(Ob(Stream), 'mode', Ob(VmCore.NewStr(Mode)));
  Result := Stream;
end;

function MakeIo: TRef;
var
  M: TRef;
  D: TVmDict;
  R: TRef;
begin
  InitModIo;
  M := VmTypes.NewModule('_io');
  D := VmCore.InstDict(Ob(M));
  R := VmCore.NewStr('The io module provides the Python interfaces to ' +
    'stream handling. The builtin open function is defined in this ' +
    'module.'#10#10 +
    'At the top of the I/O hierarchy is the abstract base class IOBase. ' +
    'It defines the basic interface to a stream. Note, however, that ' +
    'there is no separation between reading and writing to streams; ' +
    'implementations are allowed to raise an OSError if they do not ' +
    'support a given operation.'#10#10 +
    'Extending IOBase is RawIOBase which deals simply with the reading ' +
    'and writing of raw bytes to a stream. FileIO subclasses RawIOBase ' +
    'to provide an interface to OS files.'#10#10 +
    'BufferedIOBase deals with buffering on a raw byte stream ' +
    '(RawIOBase). Its subclasses, BufferedWriter, BufferedReader, and ' +
    'BufferedRWPair buffer streams that are readable, writable, and ' +
    'both respectively. BufferedRandom provides a buffered interface ' +
    'to random access streams. BytesIO is a simple stream of in-memory ' +
    'bytes.'#10#10 +
    'Another IOBase subclass, TextIOBase, deals with the encoding and ' +
    'decoding of streams into text. TextIOWrapper, which extends it, ' +
    'is a buffered text interface to a buffered raw stream ' +
    '(`BufferedIOBase`). Finally, StringIO is an in-memory stream for ' +
    'text.'#10#10 +
    'Argument names are not part of the specification, and only the ' +
    'arguments of open() are intended to be used as keyword arguments.'#10#10 +
    'data:'#10#10 +
    'DEFAULT_BUFFER_SIZE'#10#10 +
    '   An int containing the default buffer size used by the module''s ' +
    'buffered I/O classes. open() uses the file''s blksize (as obtained ' +
    'by os.stat) if possible.'#10);
  D.PutS('__doc__', Ob(R));
  AddIntConst(D, 'DEFAULT_BUFFER_SIZE', IO_DEFAULT_BUFFER_SIZE);
  D.PutS('UnsupportedOperation', tyUnsupportedOp);
  D.PutS('BlockingIOError', VmExc.exBlockingIOError);
  D.PutS('_IOBase', tyIOBase);
  D.PutS('_RawIOBase', tyRawIOBase);
  D.PutS('_BufferedIOBase', tyBufferedIOBase);
  D.PutS('_TextIOBase', tyTextIOBase);
  D.PutS('FileIO', tyFileIO);
  D.PutS('BytesIO', tyBytesIO);
  D.PutS('StringIO', tyStringIO);
  D.PutS('IncrementalNewlineDecoder', tyNlDecoder);
  D.PutS('BufferedReader', tyBufferedReader);
  D.PutS('BufferedWriter', tyBufferedWriter);
  D.PutS('BufferedRandom', tyBufferedRandom);
  D.PutS('BufferedRWPair', tyBufferedRWPair);
  D.PutS('TextIOWrapper', tyTextIO);
  VmTypes.AddFunc(Ob(M), 'open', @IoOpen, mkAny);
  VmTypes.AddFunc(Ob(M), 'open_code', @IoOpenCode, mkAny);
  VmTypes.AddFunc(Ob(M), 'text_encoding', @IoTextEncoding, mkAny);
  { init_set_builtins_open of pylifecycle.c: builtins.open is io.open,
    the very same object }
  VmCore.DictOf(VmEval.Builtins).PutS('open', D.GetS('open'));
  Result := M;
end;


{ ---- posix ---- }

{ The posix module of posixmodule.c, over the Os unit where it gives
  the same results.  Adaptations: the *at functions and dir_fd are not
  ported (the Os unit has no openat/fstatat); statvfs, the xattr
  family, chown and the id-setting calls, fork, the exec and spawn
  families, the sched calls, pathconf/confstr/sysconf and the Windows
  only functions are not ported.  st_flags, st_gen and st_birthtime of
  stat_result are None: the Os unit does not read them.  An integer
  path of chdir, chmod, fchmod, utime, scandir and listdir goes
  through F_GETPATH, the path of the descriptor, because the Os unit
  has no *at calls.  scandir reads all entries up front and
  does not hold the directory open during the iteration.  utime and
  link with follow_symlinks=False, and access with effective_ids=True
  or follow_symlinks=False, raise NotImplementedError: the Os unit
  has no lutimes, linkat or faccessat.  The count of read and pread
  is clamped to the Integer range of the Os unit.  Exceptions that C
  chains are not chained here. }

const
  { the field names of stat_result after the 10 tuple items }
  PX_STAT_XNAMES: array[0..11] of string = (
    'st_atime', 'st_mtime', 'st_ctime', 'st_atime_ns', 'st_mtime_ns',
    'st_ctime_ns', 'st_blksize', 'st_blocks', 'st_rdev', 'st_flags',
    'st_gen', 'st_birthtime');

type
  { a structseq of posixmodule.c: a tuple of the visible fields, and
    the attribute-only fields in X; a nil entry in X reads as None }
  TVmStructSeq = class(TVmTuple)
  public
    X: TRefs;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { a DirEntry of posixmodule.c; E keeps what the Os unit read, so
    that the is_* methods can use the d_type without a stat call }
  TVmDirEntry = class(TVmObj)
  public
    E: Os.TOsDirEntry;
    NameObj: TRef;      { .name, str or bytes }
    PathObj: TRef;      { .path, str or bytes }
    LStatCache: TRef;   { stat(follow_symlinks=False), once taken }
    StatCache: TRef;    { stat(follow_symlinks=True), once taken }
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { a ScandirIterator of posixmodule.c }
  TVmScandirIter = class(TVmObj)
  public
    Entries: Os.TOsDirEntryArray;
    Index: Integer;
    IsBytes: Boolean;
    FdMode: Boolean;    { scandir(fd): .path is the name itself }
    Closed: Boolean;
  end;

var
  tyStatResult, tyUnameResult, tyTimesResult, tyTerminalSize: TVmType;
  tyDirEntry, tyScandirIter: TVmType;
  PxEnviron: TRef = nil;
  PxTypesMade: Boolean = False;

procedure TVmStructSeq.Traverse(V: TVisit);
var
  I: Integer;
begin
  inherited Traverse(V);
  for I := 0 to High(X) do
    if X[I] <> nil then
      V(Ob(X[I]));
end;

procedure TVmStructSeq.ClearRefs;
var
  I: Integer;
begin
  inherited ClearRefs;
  for I := 0 to High(X) do
    X[I] := nil;
end;

procedure TVmDirEntry.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  if NameObj <> nil then V(Ob(NameObj));
  if PathObj <> nil then V(Ob(PathObj));
  if LStatCache <> nil then V(Ob(LStatCache));
  if StatCache <> nil then V(Ob(StatCache));
end;

procedure TVmDirEntry.ClearRefs;
begin
  inherited ClearRefs;
  NameObj := nil;
  PathObj := nil;
  LStatCache := nil;
  StatCache := nil;
end;

{ ---- the argument converters of posixmodule.c ---- }

{ _PyLong_AsInt of longobject.c }
function PxCIntOf(O: TVmObj): Integer;
var
  I: TVmInt;
begin
  I := TVmInt(Ob(VmCore.Index(O)));
  if I.IsBig or (I.V > 2147483647) or (I.V < -2147483648) then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := Integer(I.V);
end;

{ the 'i' format of getargs.c, for kill and waitpid }
function PxArgIntOf(O: TVmObj): Integer;
var
  I: TVmInt;
begin
  I := TVmInt(Ob(VmCore.Index(O)));
  if I.IsBig then
  begin
    if I.Big.Negative then
      raise VmCore.OverflowErr('signed integer is less than minimum');
    raise VmCore.OverflowErr('signed integer is greater than maximum');
  end;
  if I.V > 2147483647 then
    raise VmCore.OverflowErr('signed integer is greater than maximum');
  if I.V < -2147483648 then
    raise VmCore.OverflowErr('signed integer is less than minimum');
  Result := Integer(I.V);
end;

{ _fd_converter of posixmodule.c }
function PxFdOf(O: TVmObj): Int64;
var
  I: TVmInt;
begin
  I := TVmInt(Ob(VmCore.Index(O)));
  if I.IsBig then
  begin
    if I.Big.Negative then
      raise VmCore.OverflowErr('fd is less than minimum');
    raise VmCore.OverflowErr('fd is greater than maximum');
  end;
  if I.V > 2147483647 then
    raise VmCore.OverflowErr('fd is greater than maximum');
  if I.V < -2147483648 then
    raise VmCore.OverflowErr('fd is less than minimum');
  Result := I.V;
end;

{ the path of an open descriptor.  The Os unit has no fchdir, fchmod
  or futimes, and /dev/fd does not resolve arbitrary descriptors on
  darwin, so what CPython does with the *at calls goes through the
  path of the descriptor instead: over F_GETPATH on darwin, over
  /proc/self/fd on Linux, and over the final path of the handle on
  Windows. }
{$IFDEF DARWIN}
function c_fcntl(Fd: Integer; Cmd: Integer; Arg: Pointer): Integer;
  cdecl; external 'c' name 'fcntl';

const
  PX_F_GETPATH = 50;
{$ENDIF}

function PxFdPath(Fd: Integer): string;
{$IFDEF LINUX}
begin
  Result := Os.OsReadlink('/proc/self/fd/' + IntToStr(Fd));
end;
{$ELSE}
var
  Buf: array[0..1023] of char;
{$IFDEF WINDOWS}
  H: PtrInt;
  N: LongWord;
  S: string;
{$ENDIF}
begin
{$IFDEF DARWIN}
  FillChar(Buf, SizeOf(Buf), 0);
  if c_fcntl(Fd, PX_F_GETPATH, @Buf) <> 0 then
    raise PyErrors.PyOSError(BaseUnix.fpGetErrno);
  Result := string(PChar(@Buf));
{$ELSE}
  H := CrtGetOsFHandle(Fd);
  if H = -1 then
    raise PyErrors.PyOSError(CrtErrno^);
  FillChar(Buf, SizeOf(Buf), 0);
  N := WinGetFinalPathNameByHandle(H, @Buf[0], SizeOf(Buf), 0);
  if N = 0 then
    raise PyErrors.PyLastOSError;
  S := string(PChar(@Buf[0]));
  { GetFinalPathNameByHandle gives paths with a '\?\' prefix, which
    CPython strips }
  if Copy(S, 1, 7) = '\?\UNC\' then
    S := '\' + Copy(S, 8, MaxInt)
  else if Copy(S, 1, 3) = '\?\' then
    S := Copy(S, 4, MaxInt);
  Result := S;
{$ENDIF}
end;
{$ENDIF}

{ the path_t converter of posixmodule.c: a str, bytes or os.PathLike
  argument, an integer file descriptor when AllowFd, or None when
  Nullable.  S is the path as a Pascal string, Fd >= 0 when the
  argument was an integer, Obj the object to use as the filename of
  an error. }
procedure PxPathEx(const Fn, ArgName: string; O: TVmObj; AllowFd,
  Nullable: Boolean; out S: string; out IsBytes: Boolean;
  out Fd: Int64; out Obj: TRef);
var
  R: TRef;
  Ro: TVmObj;
  Kind: string;
begin
  S := '';
  IsBytes := False;
  Fd := -1;
  Obj := O;
  if (O = VmCore.NoneO) and Nullable then
    Exit;
  if VmCore.IsStr(O) then
    S := VmCore.SOf(O)
  else if VmCore.IsBytes(O) then
  begin
    S := string(TVmBytes(O).S);
    IsBytes := True;
  end
  else if AllowFd and VmCore.HasIndex(O) then
  begin
    Fd := PxFdOf(O);
    Exit;
  end
  else
  begin
    { inline PyOS_FSPath, for the better error messages }
    R := VmCore.CallMaybe(O, '__fspath__', []);
    if R = nil then
    begin
      if AllowFd and Nullable then
        Kind := 'string, bytes, os.PathLike, integer or None'
      else if AllowFd then
        Kind := 'string, bytes, os.PathLike or integer'
      else if Nullable then
        Kind := 'string, bytes, os.PathLike or None'
      else
        Kind := 'string, bytes or os.PathLike';
      raise VmCore.TypeErr(Fn + ': ' + ArgName + ' should be ' + Kind +
        ', not ' + IOTypeName(O.Typ));
    end;
    Ro := Ob(R);
    Obj := R;
    if VmCore.IsStr(Ro) then
      S := VmCore.SOf(Ro)
    else if VmCore.IsBytes(Ro) then
    begin
      S := string(TVmBytes(Ro).S);
      IsBytes := True;
    end
    else
      raise VmCore.TypeErr('expected ' + IOTypeName(O.Typ) +
        '.__fspath__() to return str or bytes, not ' +
        IOTypeName(Ro.Typ));
  end;
  if Pos(#0, S) > 0 then
    raise VmCore.ValueErr(Fn + ': embedded null character in ' +
      ArgName);
end;

{ PyUnicode_FSConverter of unicodeobject.c: a str, bytes or PathLike
  as the bytes of the file system, for putenv, unsetenv and system }
function PxFSConv(O: TVmObj): RawByteString;
var
  R: TRef;
  Ro: TVmObj;
begin
  if VmCore.IsStr(O) then
    Result := RawByteString(VmCore.SOf(O))
  else if VmCore.IsBytes(O) then
    Result := TVmBytes(O).S
  else
  begin
    R := VmCore.CallMaybe(O, '__fspath__', []);
    if R = nil then
      raise VmCore.TypeErr('expected str, bytes or os.PathLike ' +
        'object, not ' + IOTypeName(O.Typ));
    Ro := Ob(R);
    if VmCore.IsStr(Ro) then
      Result := RawByteString(VmCore.SOf(Ro))
    else if VmCore.IsBytes(Ro) then
      Result := TVmBytes(Ro).S
    else
      raise VmCore.TypeErr('expected ' + IOTypeName(O.Typ) +
        '.__fspath__() to return str or bytes, not ' +
        IOTypeName(Ro.Typ));
  end;
  if Pos(#0, string(Result)) > 0 then
    raise VmCore.ValueErr('embedded null byte');
end;

{ _PyArg_UnpackKeywords of getargs.c, as VmCore.ParseKw implements
  it, with the two messages that ParseKw gets wrong raised here
  first (a fault of VmCore, reported at the end): too many arguments
  in total always says 'at most' in C, and too many positional
  arguments says 'exactly' when Min = MaxPos.  All functions of this
  module take their arguments by name as well (PosOnly is 0). }
function PxParseKw(const Fn: string; const A: TArgs;
  const Names: array of string; Min, MaxPos: Integer): TObjs;
var
  N: Integer;
  Kw: string;
begin
  N := Length(Names);
  if A.Total > N then
  begin
    Kw := '';
    if A.N = 0 then
      Kw := 'keyword ';
    raise VmCore.TypeErr(Format('%s() takes at most %d %sargument%s ' +
      '(%d given)', [Fn, N, Kw, VmCore.Plural(N), A.Total]));
  end;
  if (A.N > MaxPos) and (MaxPos > 0) and (Min = MaxPos) then
    raise VmCore.TypeErr(Format('%s() takes exactly %d positional ' +
      'argument%s (%d given)', [Fn, MaxPos, VmCore.Plural(MaxPos),
      A.N]));
  Result := VmCore.ParseKw(Fn, A, Names, Min, 0, MaxPos);
end;

{ _PyArg_ParseStack with a fixed number of arguments, as kill and
  waitpid use it }
procedure PxFixedArgs(const Fn, Qual: string; const A: TArgs;
  N: Integer);
begin
  if A.NKw > 0 then
    VmCore.CheckNoKw(Qual, A);
  if A.N <> N then
    raise VmCore.TypeErr(Format('%s() takes exactly %d argument%s ' +
      '(%d given)', [Fn, N, VmCore.Plural(N), A.N]));
end;

{ the dir_fd keyword: accepted, but only None is supported }
procedure PxNoDirFd(const Fn: string; O: TVmObj);
begin
  if (O <> nil) and (O <> VmCore.NoneO) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      Fn + ': dir_fd unavailable on this platform');
end;

{ an OS error of the Os unit with two filenames, as
  PyErr_SetFromErrnoWithFilenameObjects does }
function PxOSError2(E: Exception; F1, F2: TVmObj): EVmError;
var
  R: EVmError;
begin
  R := IOOSError(E, F1);
  if (F2 <> nil) and (R.Val <> nil) and (Ob(R.Val) is TVmExc) then
    TVmExc(Ob(R.Val)).Extra[3] := F2;
  Result := R;
end;

{ ---- the structseq types ---- }

{ the attribute of a structseq field: a tuple item for a visible
  field, X for the others, None when unset }
function PxField(S: TVmObj; Idx, Visible: Integer): TRef;
var
  O: TVmStructSeq;
begin
  O := TVmStructSeq(S);
  if Idx < Visible then
    Exit(O.A[Idx]);
  if Idx - Visible < Length(O.X) then
  begin
    Result := O.X[Idx - Visible];
    if Result = nil then
      Result := VmCore.None;
    Exit;
  end;
  Result := VmCore.None;
end;

{ structseq_new of Objects/structseq.c, with the names of the
  attribute-only fields in XNames }
function PxStructNew(T: TVmType; const A: TArgs; Visible: Integer;
  const XNames: array of string; FixTimes: Boolean): TRef;
var
  P: TObjs;
  Seq, Dict: TVmObj;
  Items: TRefs;
  Len, Max, I: Integer;
  R: TRef;
  O: TVmStructSeq;
  D: TVmDict;
  V: TVmObj;
begin
  { the clinic wrapper of structseq.__new__: its fname is structseq }
  P := VmCore.ParseKw('structseq', A, ['sequence', 'dict'], 1, 0, 2);
  Seq := P[0];
  Dict := P[1];
  { C converts the sequence first, then checks the dict }
  Items := VmCore.ToRefsMsg(Seq, 'constructor requires a sequence');
  if (Dict <> nil) and not (Dict is TVmDict) then
    raise VmCore.TypeErr(T.Name + '() takes a dict as second arg, ' +
      'if any');
  Len := Length(Items);
  Max := Visible + Length(XNames);
  if Visible <> Max then
  begin
    if Len < Visible then
      raise VmCore.TypeErr(Format('%s() takes an at least %d-sequence ' +
        '(%d-sequence given)', [T.Name, Visible, Len]));
    if Len > Max then
      raise VmCore.TypeErr(Format('%s() takes an at most %d-sequence ' +
        '(%d-sequence given)', [T.Name, Max, Len]));
  end
  else if Len <> Visible then
    raise VmCore.TypeErr(Format('%s() takes a %d-sequence (%d-sequence ' +
      'given)', [T.Name, Visible, Len]));
  R := VmCore.Alloc(T);
  O := TVmStructSeq(Ob(R));
  SetLength(O.A, Visible);
  for I := 0 to Visible - 1 do
    if I < Len then
      O.A[I] := Items[I]
    else
      O.A[I] := VmCore.None;
  SetLength(O.X, Length(XNames));
  for I := 0 to High(XNames) do
  begin
    O.X[I] := nil;
    if Visible + I < Len then
      O.X[I] := Items[Visible + I]
    else if Dict is TVmDict then
    begin
      D := TVmDict(Dict);
      V := D.GetS(XNames[I]);
      if V <> nil then
        O.X[I] := V;
    end;
  end;
  { statresult_new: the float times fall back to the int slots }
  if FixTimes and (Length(O.X) >= 3) then
    for I := 0 to 2 do
      if (O.X[I] = nil) or (Ob(O.X[I]) = VmCore.NoneO) then
        O.X[I] := O.A[7 + I];
  Ob(R).Track;
  Result := R;
end;

{ the repr of a structseq: name(field=repr, ...) over the visible
  fields }
function PxStructRepr(S: TVmObj; const Names: array of string): TRef;
var
  O: TVmStructSeq;
  Out: string;
  I: Integer;
begin
  O := TVmStructSeq(S);
  Out := S.Typ.Name + '(';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Out := Out + ', ';
    Out := Out + Names[I] + '=' + VmCore.ReprS(Ob(O.A[I]));
  end;
  Out := Out + ')';
  Result := VmCore.NewStr(Out);
end;

{ ---- stat_result ---- }

const
  { the names the repr gives the 10 visible slots: tp_members skips
    the three unnamed int time fields, so the float time names come
    next }
  PX_STAT_VISIBLE: array[0..9] of string = (
    'st_mode', 'st_ino', 'st_dev', 'st_nlink', 'st_uid', 'st_gid',
    'st_size', 'st_atime', 'st_mtime', 'st_ctime');

function PxStNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := PxStructNew(T, A, 10, PX_STAT_XNAMES, True);
end;

function PxStRepr(S: TVmObj): TRef;
begin
  Result := PxStructRepr(S, PX_STAT_VISIBLE);
end;

function PxStMode(S: TVmObj): TRef; begin Result := PxField(S, 0, 10); end;
function PxStIno(S: TVmObj): TRef; begin Result := PxField(S, 1, 10); end;
function PxStDev(S: TVmObj): TRef; begin Result := PxField(S, 2, 10); end;
function PxStNlink(S: TVmObj): TRef; begin Result := PxField(S, 3, 10); end;
function PxStUid(S: TVmObj): TRef; begin Result := PxField(S, 4, 10); end;
function PxStGid(S: TVmObj): TRef; begin Result := PxField(S, 5, 10); end;
function PxStSize(S: TVmObj): TRef; begin Result := PxField(S, 6, 10); end;
function PxStAtime(S: TVmObj): TRef; begin Result := PxField(S, 10, 10); end;
function PxStMtime(S: TVmObj): TRef; begin Result := PxField(S, 11, 10); end;
function PxStCtime(S: TVmObj): TRef; begin Result := PxField(S, 12, 10); end;
function PxStAtimeNs(S: TVmObj): TRef; begin Result := PxField(S, 13, 10); end;
function PxStMtimeNs(S: TVmObj): TRef; begin Result := PxField(S, 14, 10); end;
function PxStCtimeNs(S: TVmObj): TRef; begin Result := PxField(S, 15, 10); end;
function PxStBlksize(S: TVmObj): TRef; begin Result := PxField(S, 16, 10); end;
function PxStBlocks(S: TVmObj): TRef; begin Result := PxField(S, 17, 10); end;
function PxStRdev(S: TVmObj): TRef; begin Result := PxField(S, 18, 10); end;
function PxStFlags(S: TVmObj): TRef; begin Result := PxField(S, 19, 10); end;
function PxStGen(S: TVmObj): TRef; begin Result := PxField(S, 20, 10); end;
function PxStBirthtime(S: TVmObj): TRef;
begin
  Result := PxField(S, 21, 10);
end;

{ a stat_result out of the Os unit's record.  st_flags, st_gen and
  st_birthtime stay None: the Os unit does not read them. }
function PxStatOf(const St: Os.TOsStatResult): TRef;
var
  R: TRef;
  O: TVmStructSeq;
  Items: TRefs;
begin
  SetLength(Items, 10);
  Items[0] := VmCore.NewInt(St.st_mode);
  Items[1] := VmCore.NewInt(Int64(St.st_ino));
  Items[2] := VmCore.NewInt(Int64(St.st_dev));
  Items[3] := VmCore.NewInt(St.st_nlink);
  Items[4] := VmCore.NewInt(St.st_uid);
  Items[5] := VmCore.NewInt(St.st_gid);
  Items[6] := VmCore.NewInt(St.st_size);
  Items[7] := VmCore.NewInt(St.st_atime_i);
  Items[8] := VmCore.NewInt(St.st_mtime_i);
  Items[9] := VmCore.NewInt(St.st_ctime_i);
  R := VmCore.Alloc(tyStatResult);
  O := TVmStructSeq(Ob(R));
  O.A := Items;
  SetLength(O.X, 12);
  O.X[0] := VmCore.NewFloat(St.st_atime);
  O.X[1] := VmCore.NewFloat(St.st_mtime);
  O.X[2] := VmCore.NewFloat(St.st_ctime);
  O.X[3] := VmCore.NewInt(St.st_atime_ns);
  O.X[4] := VmCore.NewInt(St.st_mtime_ns);
  O.X[5] := VmCore.NewInt(St.st_ctime_ns);
  O.X[6] := VmCore.NewInt(St.st_blksize);
  O.X[7] := VmCore.NewInt(St.st_blocks);
  O.X[8] := VmCore.NewInt(Int64(St.st_rdev));
  Ob(R).Track;
  Result := R;
end;

{ ---- uname_result, times_result, terminal_size ---- }

const
  PX_UNAME_NAMES: array[0..4] of string = (
    'sysname', 'nodename', 'release', 'version', 'machine');
  PX_TIMES_NAMES: array[0..4] of string = (
    'user', 'system', 'children_user', 'children_system', 'elapsed');
  PX_TS_NAMES: array[0..1] of string = ('columns', 'lines');

function PxUnameNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := PxStructNew(T, A, 5, [], False);
end;

function PxTimesNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := PxStructNew(T, A, 5, [], False);
end;

function PxTsNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := PxStructNew(T, A, 2, [], False);
end;

function PxUnameRepr(S: TVmObj): TRef;
begin
  Result := PxStructRepr(S, PX_UNAME_NAMES);
end;

function PxTimesRepr(S: TVmObj): TRef;
begin
  Result := PxStructRepr(S, PX_TIMES_NAMES);
end;

function PxTsRepr(S: TVmObj): TRef;
begin
  Result := PxStructRepr(S, PX_TS_NAMES);
end;

function PxUnameF0(S: TVmObj): TRef; begin Result := PxField(S, 0, 5); end;
function PxUnameF1(S: TVmObj): TRef; begin Result := PxField(S, 1, 5); end;
function PxUnameF2(S: TVmObj): TRef; begin Result := PxField(S, 2, 5); end;
function PxUnameF3(S: TVmObj): TRef; begin Result := PxField(S, 3, 5); end;
function PxUnameF4(S: TVmObj): TRef; begin Result := PxField(S, 4, 5); end;
function PxTimesF0(S: TVmObj): TRef; begin Result := PxField(S, 0, 5); end;
function PxTimesF1(S: TVmObj): TRef; begin Result := PxField(S, 1, 5); end;
function PxTimesF2(S: TVmObj): TRef; begin Result := PxField(S, 2, 5); end;
function PxTimesF3(S: TVmObj): TRef; begin Result := PxField(S, 3, 5); end;
function PxTimesF4(S: TVmObj): TRef; begin Result := PxField(S, 4, 5); end;
function PxTsF0(S: TVmObj): TRef; begin Result := PxField(S, 0, 2); end;
function PxTsF1(S: TVmObj): TRef; begin Result := PxField(S, 1, 2); end;

{ ---- stat, lstat, fstat, access ---- }

{ os.stat }
function PxStat(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes, Follow: Boolean;
  Fd: Int64;
  Obj: TRef;
  St: Os.TOsStatResult;
begin
  P := PxParseKw('stat', A, ['path', 'dir_fd', 'follow_symlinks'], 1, 1);
  PxNoDirFd('stat', P[1]);
  Follow := True;
  if P[2] <> nil then
    Follow := VmCore.Truth(P[2]);
  PxPathEx('stat', 'path', P[0], True, False, Path, IsBytes, Fd, Obj);
  if Fd >= 0 then
  begin
    { an integer file descriptor, as path_t allows it }
    if not Follow then
      raise VmCore.ValueErr('stat: cannot use fd and follow_symlinks ' +
        'together');
    try
      St := Os.OsFstat(Integer(Fd));
    except
      on E: Exception do
        raise IOOSError(E, P[0]);
    end;
    Exit(PxStatOf(St));
  end;
  try
    St := Os.OsStat(Path, Follow);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := PxStatOf(St);
end;

{ os.lstat }
function PxLstat(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  St: Os.TOsStatResult;
begin
  P := PxParseKw('lstat', A, ['path', 'dir_fd'], 1, 1);
  PxNoDirFd('lstat', P[1]);
  PxPathEx('lstat', 'path', P[0], False, False, Path, IsBytes, Fd, Obj);
  try
    St := Os.OsLstat(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := PxStatOf(St);
end;

{ os.fstat }
function PxFstat(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  St: Os.TOsStatResult;
begin
  P := PxParseKw('fstat', A, ['fd'], 1, 1);
  try
    St := Os.OsFstat(PxCIntOf(P[0]));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := PxStatOf(St);
end;

{ os.access }
function PxAccess(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Mode: Integer;
  R: Boolean;
begin
  P := PxParseKw('access', A, ['path', 'mode', 'dir_fd', 'effective_ids',
    'follow_symlinks'], 2, 2);
  PxNoDirFd('access', P[2]);
  if (P[3] <> nil) and VmCore.Truth(P[3]) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'access: effective_ids unavailable on this platform');
  if (P[4] <> nil) and not VmCore.Truth(P[4]) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'access: follow_symlinks unavailable on this platform');
  PxPathEx('access', 'path', P[0], False, False, Path, IsBytes, Fd, Obj);
  Mode := PxCIntOf(P[1]);
  try
    R := Os.OsAccess(Path, Mode);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.NewBool(R);
end;

{ ---- DirEntry and scandir ---- }

{ a DirEntry out of an Os entry }
function PxDirEntryOf(const E: Os.TOsDirEntry; NameObj, PathObj: TRef): TRef;
var
  R: TRef;
  O: TVmDirEntry;
begin
  R := VmCore.Alloc(tyDirEntry);
  O := TVmDirEntry(Ob(R));
  O.E := E;
  O.NameObj := NameObj;
  O.PathObj := PathObj;
  Ob(R).Track;
  Result := R;
end;

function PxEntryName(S: TVmObj): TRef;
begin
  Result := TVmDirEntry(S).NameObj;
end;

function PxEntryPath(S: TVmObj): TRef;
begin
  Result := TVmDirEntry(S).PathObj;
end;

function PxEntryRepr(S: TVmObj): TRef;
begin
  Result := VmCore.NewStr('<DirEntry ' +
    VmCore.ReprS(Ob(TVmDirEntry(S).NameObj)) + '>');
end;

function PxEntryFspath(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('__fspath__', A, 0, 0);
  Result := TVmDirEntry(S).PathObj;
end;

function PxEntryInode(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('inode', A, 0, 0);
  Result := VmCore.NewInt(Int64(Os.OsEntryInode(TVmDirEntry(S).E)));
end;

{ os.DirEntry.stat }
function PxEntryStat(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmDirEntry;
  P: TObjs;
  Follow: Boolean;
  St: Os.TOsStatResult;
begin
  O := TVmDirEntry(S);
  P := VmCore.ParseKw('stat', A, ['follow_symlinks'], 0, 0, 0);
  Follow := True;
  if P[0] <> nil then
    Follow := VmCore.Truth(P[0]);
  if Follow then
  begin
    if O.StatCache = nil then
    begin
      try
        St := Os.OsEntryStat(O.E, True);
      except
        on E: Exception do
          raise IOOSError(E, Ob(O.PathObj));
      end;
      O.StatCache := PxStatOf(St);
    end;
    Exit(O.StatCache);
  end;
  if O.LStatCache = nil then
  begin
    try
      St := Os.OsEntryStat(O.E, False);
    except
      on E: Exception do
        raise IOOSError(E, Ob(O.PathObj));
    end;
    O.LStatCache := PxStatOf(St);
  end;
  Result := O.LStatCache;
end;

{ is_dir and is_file: DirEntry_test_mode of posixmodule.c, over the
  Os unit, which gives the same answers }
function PxEntryIsDir(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmDirEntry;
  P: TObjs;
  Follow: Boolean;
begin
  O := TVmDirEntry(S);
  P := VmCore.ParseKw('is_dir', A, ['follow_symlinks'], 0, 0, 0);
  Follow := True;
  if P[0] <> nil then
    Follow := VmCore.Truth(P[0]);
  try
    Result := VmCore.NewBool(Os.OsEntryIsDir(O.E, Follow));
  except
    on E: Exception do
      raise IOOSError(E, Ob(O.PathObj));
  end;
end;

function PxEntryIsFile(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmDirEntry;
  P: TObjs;
  Follow: Boolean;
begin
  O := TVmDirEntry(S);
  P := VmCore.ParseKw('is_file', A, ['follow_symlinks'], 0, 0, 0);
  Follow := True;
  if P[0] <> nil then
    Follow := VmCore.Truth(P[0]);
  try
    Result := VmCore.NewBool(Os.OsEntryIsFile(O.E, Follow));
  except
    on E: Exception do
      raise IOOSError(E, Ob(O.PathObj));
  end;
end;

function PxEntryIsSymlink(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmDirEntry;
begin
  VmCore.CheckPos('is_symlink', A, 0, 0);
  O := TVmDirEntry(S);
  try
    Result := VmCore.NewBool(Os.OsEntryIsSymlink(O.E));
  except
    on E: Exception do
      raise IOOSError(E, Ob(O.PathObj));
  end;
end;

function PxEntryIsJunction(S: TVmObj; const A: TArgs): TRef;
var
  O: TVmDirEntry;
begin
  VmCore.CheckPos('is_junction', A, 0, 0);
  O := TVmDirEntry(S);
  Result := VmCore.NewBool(Os.OsEntryIsJunction(O.E));
end;

{ ---- scandir ---- }

function PxScandirNext(S: TVmObj): TRef;
var
  O: TVmScandirIter;
  E: Os.TOsDirEntry;
  N, Pth: TRef;
begin
  O := TVmScandirIter(S);
  if O.Closed or (O.Index >= Length(O.Entries)) then
    Exit(nil);
  E := O.Entries[O.Index];
  Inc(O.Index);
  if O.IsBytes then
    N := VmCore.NewBytes(E.Name)
  else
    N := VmCore.NewStr(E.Name);
  if O.FdMode then
    Pth := N
  else if O.IsBytes then
    Pth := VmCore.NewBytes(E.Path)
  else
    Pth := VmCore.NewStr(E.Path);
  Result := PxDirEntryOf(E, N, Pth);
end;

function PxScandirClose(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('close', A, 0, 0);
  TVmScandirIter(S).Closed := True;
  Result := VmCore.None;
end;

function PxScandirEnter(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('__enter__', A, 0, 0);
  Result := S;
end;

function PxScandirExit(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckPos('__exit__', A, 3, 3);
  TVmScandirIter(S).Closed := True;
  Result := VmCore.None;
end;

{ os.scandir }
function PxScandir(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  R: TRef;
  O: TVmScandirIter;
  D2: Integer;
begin
  P := PxParseKw('scandir', A, ['path'], 0, 1);
  R := VmCore.Alloc(tyScandirIter);
  O := TVmScandirIter(Ob(R));
  O.Index := 0;
  O.Closed := False;
  O.FdMode := False;
  if P[0] = nil then
  begin
    Path := '.';
    Obj := VmCore.NewStr('.');
    IsBytes := False;
    Fd := -1;
  end
  else
  begin
    PxPathEx('scandir', 'path', P[0], True, True, Path, IsBytes, Fd,
      Obj);
    if (Fd < 0) and (P[0] = VmCore.NoneO) then
    begin
      Path := '.';
      Obj := VmCore.NewStr('.');
    end;
  end;
  if Fd >= 0 then
  begin
    { a file descriptor: dup proves it is valid, then its path }
    O.FdMode := True;
    IsBytes := False;
    try
      D2 := Os.OsDup(Integer(Fd));
      Os.OsClose(D2);
      Path := PxFdPath(Integer(Fd));
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
  end;
  try
    O.Entries := Os.OsScandir(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  O.IsBytes := IsBytes;
  Ob(R).Track;
  Result := R;
end;

{ os.listdir }
function PxListdir(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Names: TStringArray;
  Items: TRefs;
  I: Integer;
  D2: Integer;
begin
  P := PxParseKw('listdir', A, ['path'], 0, 1);
  if P[0] = nil then
  begin
    Path := '.';
    Obj := VmCore.NewStr('.');
    IsBytes := False;
    Fd := -1;
  end
  else
  begin
    PxPathEx('listdir', 'path', P[0], True, True, Path, IsBytes, Fd,
      Obj);
    if (Fd < 0) and (P[0] = VmCore.NoneO) then
    begin
      Path := '.';
      Obj := VmCore.NewStr('.');
    end;
  end;
  if Fd >= 0 then
  begin
    try
      D2 := Os.OsDup(Integer(Fd));
      Os.OsClose(D2);
      Path := PxFdPath(Integer(Fd));
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
  end;
  try
    Names := Os.OsListdir(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  SetLength(Items, Length(Names));
  for I := 0 to High(Names) do
    if IsBytes then
      Items[I] := VmCore.NewBytes(Names[I])
    else
      Items[I] := VmCore.NewStr(Names[I]);
  Result := VmCore.ListOf(Items);
end;

{ ---- the environment ---- }

{ the environ dict, made once from the process environment; os.py
  wraps it in its own _Environ class }
function PxEnvironDict: TRef;
var
  Keys, Values: TStringArray;
  I: Integer;
begin
  if PxEnviron <> nil then
    Exit(PxEnviron);
  PxEnviron := VmCore.NewDict;
  Os.OsEnviron.Copy(Keys, Values);
  for I := 0 to High(Keys) do
    VmCore.DictOf(PxEnviron).Put(Ob(VmCore.NewBytes(Keys[I])),
      Ob(VmCore.NewBytes(Values[I])));
  Result := PxEnviron;
end;

{ os.putenv }
function PxPutenv(S: TVmObj; const A: TArgs): TRef;
var
  K, V: RawByteString;
begin
  VmCore.CheckNoKw('posix.putenv', A);
  VmCore.CheckPos('putenv', A, 2, 2);
  K := PxFSConv(A.Arg(0));
  V := PxFSConv(A.Arg(1));
  if Pos('=', string(K)) > 0 then
    raise VmCore.ValueErr('illegal environment variable name');
  try
    Os.OsPutenv(string(K), string(V));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  { posix.environ is a snapshot of the process environment, made when
    the module was made; putenv does not change it, as in CPython }
  Result := VmCore.None;
end;

{ os.unsetenv }
function PxUnsetenv(S: TVmObj; const A: TArgs): TRef;
var
  K: RawByteString;
begin
  K := PxFSConv(A.Arg(0));
  try
    Os.OsUnsetenv(string(K));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ ---- the directory and file functions ---- }

{ os.chdir }
function PxChdir(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  D2: Integer;
begin
  P := PxParseKw('chdir', A, ['path'], 1, 1);
  PxPathEx('chdir', 'path', P[0], True, False, Path, IsBytes, Fd, Obj);
  if Fd >= 0 then
  begin
    { fchdir: through /dev/fd, which Darwin resolves }
    try
      D2 := Os.OsDup(Integer(Fd));
      Os.OsClose(D2);
      Path := PxFdPath(Integer(Fd));
    except
      on E: Exception do
        raise IOOSError(E, P[0]);
    end;
  end;
  try
    Os.OsChdir(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.None;
end;

{ os.getcwd and os.getcwdb }
function PxGetcwd(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewStr(Os.OsGetcwd);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

function PxGetcwdb(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewBytes(Os.OsGetcwd);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

{ os.mkdir }
function PxMkdir(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Mode: Integer;
begin
  P := PxParseKw('mkdir', A, ['path', 'mode', 'dir_fd'], 1, 2);
  PxNoDirFd('mkdir', P[2]);
  PxPathEx('mkdir', 'path', P[0], False, False, Path, IsBytes, Fd, Obj);
  Mode := $1FF;
  if P[1] <> nil then
    Mode := PxCIntOf(P[1]);
  try
    Os.OsMkdir(Path, Mode);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.None;
end;

{ os.rmdir }
function PxRmdir(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
begin
  P := PxParseKw('rmdir', A, ['path', 'dir_fd'], 1, 1);
  PxNoDirFd('rmdir', P[1]);
  PxPathEx('rmdir', 'path', P[0], False, False, Path, IsBytes, Fd, Obj);
  try
    Os.OsRmdir(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.None;
end;

{ os.remove and os.unlink }
function PxRemoveLike(const Fn: string; S: TVmObj; const A: TArgs;
  UseUnlink: Boolean): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
begin
  P := PxParseKw(Fn, A, ['path', 'dir_fd'], 1, 1);
  PxNoDirFd(Fn, P[1]);
  PxPathEx(Fn, 'path', P[0], False, False, Path, IsBytes, Fd, Obj);
  try
    if UseUnlink then
      Os.OsUnlink(Path)
    else
      Os.OsRemove(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.None;
end;

function PxRemove(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PxRemoveLike('remove', S, A, False);
end;

function PxUnlink(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PxRemoveLike('unlink', S, A, True);
end;

{ os.rename and os.replace }
function PxRenameLike(const Fn: string; S: TVmObj; const A: TArgs;
  Replace: Boolean): TRef;
var
  P: TObjs;
  Src, Dst: string;
  IsBytes: Boolean;
  Fd: Int64;
  O1, O2: TRef;
begin
  P := PxParseKw(Fn, A, ['src', 'dst', 'src_dir_fd', 'dst_dir_fd'], 2, 2);
  PxNoDirFd(Fn, P[2]);
  PxNoDirFd(Fn, P[3]);
  PxPathEx(Fn, 'src', P[0], False, False, Src, IsBytes, Fd, O1);
  PxPathEx(Fn, 'dst', P[1], False, False, Dst, IsBytes, Fd, O2);
  try
    if Replace then
      Os.OsReplace(Src, Dst)
    else
      Os.OsRename(Src, Dst);
  except
    on E: Exception do
      raise PxOSError2(E, Ob(O1), Ob(O2));
  end;
  Result := VmCore.None;
end;

function PxRename(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PxRenameLike('rename', S, A, False);
end;

function PxReplace(S: TVmObj; const A: TArgs): TRef;
begin
  Result := PxRenameLike('replace', S, A, True);
end;

{ os.link }
function PxLink(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Src, Dst: string;
  IsBytes: Boolean;
  Fd: Int64;
  O1, O2: TRef;
  Follow: Boolean;
begin
  P := PxParseKw('link', A, ['src', 'dst', 'src_dir_fd', 'dst_dir_fd',
    'follow_symlinks'], 2, 2);
  PxNoDirFd('link', P[2]);
  PxNoDirFd('link', P[3]);
  Follow := True;
  if P[4] <> nil then
    Follow := VmCore.Truth(P[4]);
  if not Follow then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'link: follow_symlinks unavailable on this platform');
  PxPathEx('link', 'src', P[0], False, False, Src, IsBytes, Fd, O1);
  PxPathEx('link', 'dst', P[1], False, False, Dst, IsBytes, Fd, O2);
  try
    Os.OsLink(Src, Dst);
  except
    on E: Exception do
      raise PxOSError2(E, Ob(O1), Ob(O2));
  end;
  Result := VmCore.None;
end;

{ os.symlink }
function PxSymlink(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Src, Dst: string;
  IsBytes: Boolean;
  Fd: Int64;
  O1, O2: TRef;
begin
  P := PxParseKw('symlink', A, ['src', 'dst', 'target_is_directory',
    'dir_fd'], 2, 3);
  PxNoDirFd('symlink', P[3]);
  PxPathEx('symlink', 'src', P[0], False, False, Src, IsBytes, Fd, O1);
  PxPathEx('symlink', 'dst', P[1], False, False, Dst, IsBytes, Fd, O2);
  try
    Os.OsSymlink(Src, Dst);
  except
    on E: Exception do
      raise PxOSError2(E, Ob(O1), Ob(O2));
  end;
  Result := VmCore.None;
end;

{ os.readlink }
function PxReadlink(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
begin
  P := PxParseKw('readlink', A, ['path', 'dir_fd'], 1, 1);
  PxNoDirFd('readlink', P[1]);
  PxPathEx('readlink', 'path', P[0], False, False, Path, IsBytes, Fd,
    Obj);
  try
    Path := Os.OsReadlink(Path);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  if IsBytes then
    Result := VmCore.NewBytes(Path)
  else
    Result := VmCore.NewStr(Path);
end;

{ os.chmod and os.fchmod }
function PxChmod(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Mode: Integer;
  Follow: Boolean;
  D2: Integer;
begin
  P := PxParseKw('chmod', A, ['path', 'mode', 'dir_fd',
    'follow_symlinks'], 2, 2);
  PxNoDirFd('chmod', P[2]);
  Follow := True;
  if P[3] <> nil then
    Follow := VmCore.Truth(P[3]);
  PxPathEx('chmod', 'path', P[0], True, False, Path, IsBytes, Fd, Obj);
  Mode := PxCIntOf(P[1]);
  if Fd >= 0 then
  begin
    { fchmod: through /dev/fd, which Darwin resolves }
    if not Follow then
      raise VmCore.ValueErr('chmod: cannot use fd and follow_symlinks ' +
        'together');
    try
      D2 := Os.OsDup(Integer(Fd));
      Os.OsClose(D2);
      Path := PxFdPath(Integer(Fd));
    except
      on E: Exception do
        raise IOOSError(E, P[0]);
    end;
  end;
  try
    Os.OsChmod(Path, Mode, Follow);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.None;
end;

function PxFchmod(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Fd: Integer;
begin
  P := PxParseKw('fchmod', A, ['fd', 'mode'], 2, 2);
  Fd := PxCIntOf(P[0]);
  try
    Os.OsChmod(PxFdPath(Fd), PxCIntOf(P[1]), True);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.umask }
function PxUmask(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsUmask(PxCIntOf(A.Arg(0))));
end;

{ os.utime }
function PxUtime(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Times, Ns: TVmObj;
  T: TVmTuple;
  AT, MT: Double;
  AN, MN: Int64;
  D2: Integer;
begin
  P := PxParseKw('utime', A, ['path', 'times', 'ns', 'dir_fd',
    'follow_symlinks'], 1, 2);
  PxNoDirFd('utime', P[3]);
  if (P[4] <> nil) and not VmCore.Truth(P[4]) then
    raise VmCore.ErrOf(VmCore.exNotImplementedError,
      'utime: follow_symlinks unavailable on this platform');
  PxPathEx('utime', 'path', P[0], True, False, Path, IsBytes, Fd, Obj);
  if Fd >= 0 then
  begin
    try
      D2 := Os.OsDup(Integer(Fd));
      Os.OsClose(D2);
      Path := PxFdPath(Integer(Fd));
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
  end;
  Times := P[1];
  Ns := P[2];
  if (Times <> nil) and (Times <> VmCore.NoneO) and
    (Ns <> nil) and (Ns <> VmCore.NoneO) then
    raise VmCore.ValueErr('utime: you may specify either ''times'' or ' +
      '''ns'' but not both');
  if (Times <> nil) and (Times <> VmCore.NoneO) then
  begin
    if not (Times is TVmTuple) or (TVmTuple(Times).Count <> 2) then
      raise VmCore.TypeErr('utime: ''times'' must be either a tuple ' +
        'of two ints or None');
    T := TVmTuple(Times);
    { _PyTime_ObjectToTimespec: an int or a float }
    if VmCore.IsFloat(Ob(T.A[0])) then
      AT := VmCore.FloatVal(Ob(T.A[0]))
    else
      AT := VmCore.IndexInt(Ob(T.A[0]));
    if VmCore.IsFloat(Ob(T.A[1])) then
      MT := VmCore.FloatVal(Ob(T.A[1]))
    else
      MT := VmCore.IndexInt(Ob(T.A[1]));
    try
      Os.OsUtime(Path, AT, MT);
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
    Exit(VmCore.None);
  end;
  if (Ns <> nil) and (Ns <> VmCore.NoneO) then
  begin
    if not (Ns is TVmTuple) or (TVmTuple(Ns).Count <> 2) then
      raise VmCore.TypeErr('utime: ''ns'' must be a tuple of two ints');
    T := TVmTuple(Ns);
    AN := VmCore.IndexInt(Ob(T.A[0]));
    MN := VmCore.IndexInt(Ob(T.A[1]));
    try
      Os.OsUtimeNs(Path, AN, MN);
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
    Exit(VmCore.None);
  end;
  try
    Os.OsUtimeNow(Path);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.truncate and os.ftruncate }
function PxTruncate(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Len: Int64;
begin
  P := PxParseKw('truncate', A, ['path', 'length'], 2, 2);
  Len := VmCore.IndexInt(P[1]);
  PxPathEx('truncate', 'path', P[0], True, False, Path, IsBytes, Fd,
    Obj);
  if Fd >= 0 then
  begin
    try
      Os.OsFtruncate(Integer(Fd), Len);
    except
      on E: Exception do
        raise IOOSError(E, nil);
    end;
    Exit(VmCore.None);
  end;
  try
    Os.OsTruncate(Path, Len);
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
  Result := VmCore.None;
end;

function PxFtruncate(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckNoKw('posix.ftruncate', A);
  VmCore.CheckPos('ftruncate', A, 2, 2);
  try
    Os.OsFtruncate(PxCIntOf(A.Arg(0)), VmCore.IndexInt(A.Arg(1)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ ---- the file descriptor functions ---- }

{ os.open }
function PxOpen(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Path: string;
  IsBytes: Boolean;
  Fd: Int64;
  Obj: TRef;
  Flags, Mode: Integer;
begin
  P := PxParseKw('open', A, ['path', 'flags', 'mode', 'dir_fd'], 2, 3);
  PxNoDirFd('open', P[3]);
  PxPathEx('open', 'path', P[0], False, False, Path, IsBytes, Fd, Obj);
  Flags := PxCIntOf(P[1]);
  Mode := $1FF;
  if P[2] <> nil then
    Mode := PxCIntOf(P[2]);
  try
    Result := VmCore.NewInt(Os.OsOpen(Path, Flags, Mode));
  except
    on E: Exception do
      raise IOOSError(E, Ob(Obj));
  end;
end;

{ os.close }
function PxClose(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('close', A, ['fd'], 1, 1);
  try
    Os.OsClose(PxCIntOf(P[0]));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.closerange }
function PxCloserange(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckNoKw('posix.closerange', A);
  VmCore.CheckPos('closerange', A, 2, 2);
  Os.OsCloserange(PxCIntOf(A.Arg(0)), PxCIntOf(A.Arg(1)));
  Result := VmCore.None;
end;

{ os.read }
function PxRead(S: TVmObj; const A: TArgs): TRef;
var
  N: Int64;
  B: TByteArray;
begin
  VmCore.CheckNoKw('posix.read', A);
  VmCore.CheckPos('read', A, 2, 2);
  N := VmCore.IndexInt(A.Arg(1));
  { the Os unit reads an Integer count; a single read() never
    returns more than that in practice }
  if N > 2147483647 then
    N := 2147483647;
  try
    B := Os.OsRead(PxCIntOf(A.Arg(0)), Integer(N));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.NewBytes(ToText(B));
end;

{ os.write }
function PxWrite(S: TVmObj; const A: TArgs): TRef;
var
  B: RawByteString;
begin
  VmCore.CheckNoKw('posix.write', A);
  VmCore.CheckPos('write', A, 2, 2);
  B := DataArg('write', A.Arg(1));
  try
    Result := VmCore.NewInt(Os.OsWrite(PxCIntOf(A.Arg(0)), ToBytes(B)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

{ os.lseek }
function PxLseek(S: TVmObj; const A: TArgs): TRef;
var
  Pos: Int64;
begin
  VmCore.CheckNoKw('posix.lseek', A);
  VmCore.CheckPos('lseek', A, 3, 3);
  try
    Pos := Os.OsLseek(PxCIntOf(A.Arg(0)), VmCore.IndexInt(A.Arg(1)),
      PxCIntOf(A.Arg(2)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.NewInt(Pos);
end;

{ os.dup and os.dup2 }
function PxDup(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewInt(Os.OsDup(PxCIntOf(A.Arg(0))));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

function PxDup2(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Inherit: Boolean;
begin
  P := PxParseKw('dup2', A, ['fd', 'fd2', 'inheritable'], 2, 3);
  Inherit := True;
  if P[2] <> nil then
    Inherit := VmCore.Truth(P[2]);
  try
    Result := VmCore.NewInt(Os.OsDup2(PxCIntOf(P[0]), PxCIntOf(P[1]),
      Inherit));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

{ os.pipe }
function PxPipe(S: TVmObj; const A: TArgs): TRef;
var
  R, W: Integer;
  Items: TRefs;
begin
  try
    Os.OsPipe(R, W);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  SetLength(Items, 2);
  Items[0] := VmCore.NewInt(R);
  Items[1] := VmCore.NewInt(W);
  Result := VmCore.NewTuple(Items);
end;

{ os.isatty }
function PxIsatty(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewBool(Os.OsIsatty(PxCIntOf(A.Arg(0))));
end;

{ os.fsync }
function PxFsync(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('fsync', A, ['fd'], 1, 1);
  try
    Os.OsFsync(PxCIntOf(P[0]));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.get_inheritable and os.set_inheritable }
function PxGetInheritable(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewBool(Os.OsGetInheritable(PxCIntOf(A.Arg(0))));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

function PxSetInheritable(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckNoKw('posix.set_inheritable', A);
  VmCore.CheckPos('set_inheritable', A, 2, 2);
  try
    Os.OsSetInheritable(PxCIntOf(A.Arg(0)), VmCore.Truth(A.Arg(1)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.get_blocking and os.set_blocking }
function PxGetBlocking(S: TVmObj; const A: TArgs): TRef;
begin
  try
    Result := VmCore.NewBool(Os.OsGetBlocking(PxCIntOf(A.Arg(0))));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

function PxSetBlocking(S: TVmObj; const A: TArgs): TRef;
begin
  VmCore.CheckNoKw('posix.set_blocking', A);
  VmCore.CheckPos('set_blocking', A, 2, 2);
  try
    Os.OsSetBlocking(PxCIntOf(A.Arg(0)), VmCore.Truth(A.Arg(1)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.pread and os.pwrite }
function PxPread(S: TVmObj; const A: TArgs): TRef;
var
  N: Int64;
  B: TByteArray;
begin
  VmCore.CheckNoKw('posix.pread', A);
  VmCore.CheckPos('pread', A, 3, 3);
  N := VmCore.IndexInt(A.Arg(1));
  if N > 2147483647 then
    N := 2147483647;
  try
    B := Os.OsPread(PxCIntOf(A.Arg(0)), Integer(N),
      VmCore.IndexInt(A.Arg(2)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.NewBytes(ToText(B));
end;

function PxPwrite(S: TVmObj; const A: TArgs): TRef;
var
  B: RawByteString;
begin
  VmCore.CheckNoKw('posix.pwrite', A);
  VmCore.CheckPos('pwrite', A, 3, 3);
  B := DataArg('pwrite', A.Arg(1));
  try
    Result := VmCore.NewInt(Os.OsPwrite(PxCIntOf(A.Arg(0)), ToBytes(B),
      VmCore.IndexInt(A.Arg(2))));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
end;

{ ---- the process functions ---- }

{ os.getpid and friends }
function PxGetpid(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsGetpid);
end;

function PxGetppid(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsGetppid);
end;

function PxGetuid(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsGetuid);
end;

function PxGeteuid(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsGeteuid);
end;

function PxGetgid(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsGetgid);
end;

function PxGetegid(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(Os.OsGetegid);
end;

function PxGetgroups(S: TVmObj; const A: TArgs): TRef;
var
  G: TIntArray;
  Items: TRefs;
  I: Integer;
begin
  G := Os.OsGetgroups;
  SetLength(Items, Length(G));
  for I := 0 to High(G) do
    Items[I] := VmCore.NewInt(G[I]);
  Result := VmCore.ListOf(Items);
end;

{ os.kill }
function PxKill(S: TVmObj; const A: TArgs): TRef;
begin
  PxFixedArgs('kill', 'posix.kill', A, 2);
  try
    Os.OsKill(PxArgIntOf(A.Arg(0)), PxArgIntOf(A.Arg(1)));
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  Result := VmCore.None;
end;

{ os.system }
function PxSystem(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Cmd: RawByteString;
begin
  P := PxParseKw('system', A, ['command'], 1, 1);
  Cmd := PxFSConv(P[0]);
  Result := VmCore.NewInt(Os.OsSystem(string(Cmd)));
end;

{ os.abort }
function PxAbort(S: TVmObj; const A: TArgs): TRef;
begin
  Os.OsExit(128 + 6);
  Result := VmCore.None;
end;

{ os._exit }
function Px_Exit(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Code: Integer;
begin
  P := PxParseKw('_exit', A, ['status'], 1, 1);
  Code := PxCIntOf(P[0]);
  Os.OsExit(Code);
  Result := VmCore.None;
end;

{ os.times }
function PxTimes(S: TVmObj; const A: TArgs): TRef;
var
  T: Os.TOsTimes;
  R: TRef;
  O: TVmStructSeq;
  Items: TRefs;
begin
  T := Os.OsTimes;
  SetLength(Items, 5);
  Items[0] := VmCore.NewFloat(T.User);
  Items[1] := VmCore.NewFloat(T.System);
  Items[2] := VmCore.NewFloat(T.ChildrenUser);
  Items[3] := VmCore.NewFloat(T.ChildrenSystem);
  Items[4] := VmCore.NewFloat(T.Elapsed);
  R := VmCore.Alloc(tyTimesResult);
  O := TVmStructSeq(Ob(R));
  O.A := Items;
  SetLength(O.X, 0);
  Ob(R).Track;
  Result := R;
end;

{ os.uname }
function PxUname(S: TVmObj; const A: TArgs): TRef;
var
  U: Os.TOsUname;
  R: TRef;
  O: TVmStructSeq;
  Items: TRefs;
begin
  U := Os.OsUname;
  SetLength(Items, 5);
  Items[0] := VmCore.NewStr(U.Sysname);
  Items[1] := VmCore.NewStr(U.Nodename);
  Items[2] := VmCore.NewStr(U.Release);
  Items[3] := VmCore.NewStr(U.Version);
  Items[4] := VmCore.NewStr(U.Machine);
  R := VmCore.Alloc(tyUnameResult);
  O := TVmStructSeq(Ob(R));
  O.A := Items;
  SetLength(O.X, 0);
  Ob(R).Track;
  Result := R;
end;

{ os.urandom }
function PxUrandom(S: TVmObj; const A: TArgs): TRef;
var
  N: Int64;
begin
  N := VmCore.IndexInt(A.Arg(0));
  if N < 0 then
    raise VmCore.ValueErr('negative argument not allowed');
  if N > 2147483647 then
    raise VmCore.OverflowErr('Python int too large to convert to C int');
  Result := VmCore.NewBytes(ToText(Os.OsUrandom(Integer(N))));
end;

{ os.strerror }
function PxStrerror(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewStr(Os.OsStrerror(PxCIntOf(A.Arg(0))));
end;

{ os.cpu_count }
function PxCpuCount(S: TVmObj; const A: TArgs): TRef;
var
  N: Integer;
begin
  N := Os.OsCpuCount;
  if N <= 0 then
    Exit(VmCore.None);
  Result := VmCore.NewInt(N);
end;

{ os.getloadavg }
function PxGetloadavg(S: TVmObj; const A: TArgs): TRef;
var
  L1, L5, L15: Double;
  Items: TRefs;
begin
  Os.OsGetloadavg(L1, L5, L15);
  SetLength(Items, 3);
  Items[0] := VmCore.NewFloat(L1);
  Items[1] := VmCore.NewFloat(L5);
  Items[2] := VmCore.NewFloat(L15);
  Result := VmCore.NewTuple(Items);
end;

{ ---- the wait family, with the macros of the Darwin SDK ---- }

const
  PX_WSTOPPED = $7F;
  PX_WCONTINUED_SIG = $13;

function PxWIfExited(Status: Integer): Boolean;
begin
  Result := (Status and PX_WSTOPPED) = 0;
end;

function PxWExitStatus(Status: Integer): Integer;
begin
  Result := (Status shr 8) and $FF;
end;

function PxWIfSignaled(Status: Integer): Boolean;
var
  T: Integer;
begin
  T := Status and PX_WSTOPPED;
  Result := (T <> 0) and (T <> PX_WSTOPPED);
end;

function PxWTermSig(Status: Integer): Integer;
begin
  Result := Status and PX_WSTOPPED;
end;

function PxWStopSig(Status: Integer): Integer;
begin
  Result := Status shr 8;
end;

function PxWIfStopped(Status: Integer): Boolean;
begin
  Result := ((Status and PX_WSTOPPED) = PX_WSTOPPED) and
    (PxWStopSig(Status) <> PX_WCONTINUED_SIG);
end;

function PxWIfContinued(Status: Integer): Boolean;
begin
  Result := ((Status and PX_WSTOPPED) = PX_WSTOPPED) and
    (PxWStopSig(Status) = PX_WCONTINUED_SIG);
end;

function PxWIfExitedM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WIFEXITED', A, ['status'], 1, 1);
  Result := VmCore.NewBool(PxWIfExited(PxCIntOf(P[0])));
end;

function PxWExitStatusM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WEXITSTATUS', A, ['status'], 1, 1);
  Result := VmCore.NewInt(PxWExitStatus(PxCIntOf(P[0])));
end;

function PxWIfSignaledM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WIFSIGNALED', A, ['status'], 1, 1);
  Result := VmCore.NewBool(PxWIfSignaled(PxCIntOf(P[0])));
end;

function PxWTermSigM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WTERMSIG', A, ['status'], 1, 1);
  Result := VmCore.NewInt(PxWTermSig(PxCIntOf(P[0])));
end;

function PxWIfStoppedM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WIFSTOPPED', A, ['status'], 1, 1);
  Result := VmCore.NewBool(PxWIfStopped(PxCIntOf(P[0])));
end;

function PxWStopSigM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WSTOPSIG', A, ['status'], 1, 1);
  Result := VmCore.NewInt(PxWStopSig(PxCIntOf(P[0])));
end;

function PxWIfContinuedM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
begin
  P := PxParseKw('WIFCONTINUED', A, ['status'], 1, 1);
  Result := VmCore.NewBool(PxWIfContinued(PxCIntOf(P[0])));
end;

{ os.waitstatus_to_exitcode }
function PxWaitCode(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Status, Signum, Code: Integer;
begin
  P := PxParseKw('waitstatus_to_exitcode', A, ['status'], 1, 1);
  Status := PxCIntOf(P[0]);
  if PxWIfExited(Status) then
  begin
    Code := PxWExitStatus(Status);
    if Code < 0 then
      raise VmCore.ValueErr(Format('invalid WEXITSTATUS: %d', [Code]));
    Exit(VmCore.NewInt(Code));
  end;
  if PxWIfSignaled(Status) then
  begin
    Signum := PxWTermSig(Status);
    if Signum <= 0 then
      raise VmCore.ValueErr(Format('invalid WTERMSIG: %d', [Signum]));
    Exit(VmCore.NewInt(-Signum));
  end;
  if PxWIfStopped(Status) then
    raise VmCore.ValueErr(Format('process stopped by delivery of ' +
      'signal %d', [PxWStopSig(Status)]));
  raise VmCore.ValueErr(Format('invalid wait status: %d', [Status]));
end;

{ os.wait and os.waitpid }
function PxWait(S: TVmObj; const A: TArgs): TRef;
var
  Status, Pid: Integer;
  Items: TRefs;
begin
  try
    Pid := Os.OsWait(Status);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  SetLength(Items, 2);
  Items[0] := VmCore.NewInt(Pid);
  Items[1] := VmCore.NewInt(Status);
  Result := VmCore.NewTuple(Items);
end;

function PxWaitpid(S: TVmObj; const A: TArgs): TRef;
var
  Status, Pid: Integer;
  Items: TRefs;
begin
  PxFixedArgs('waitpid', 'posix.waitpid', A, 2);
  try
    Pid := Os.OsWaitpid(PxArgIntOf(A.Arg(0)), PxArgIntOf(A.Arg(1)),
      Status);
  except
    on E: Exception do
      raise IOOSError(E, nil);
  end;
  SetLength(Items, 2);
  Items[0] := VmCore.NewInt(Pid);
  Items[1] := VmCore.NewInt(Status);
  Result := VmCore.NewTuple(Items);
end;

{ ---- the remaining small functions ---- }

{ os.major, os.minor, os.makedev, as the Darwin macros give them;
  dev_t is a signed 32 bit int there }
function PxDevOf(O: TVmObj): Int64;
var
  I: TVmInt;
begin
  I := TVmInt(Ob(VmCore.Index(O)));
  if I.IsBig or (I.V > 2147483647) or (I.V < -2147483648) then
    raise VmCore.OverflowErr('Python int too large to convert to C ' +
      'dev_t');
  Result := I.V;
end;

function PxMajor(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt((PxDevOf(A.Arg(0)) shr 24) and $FFF);
end;

function PxMinor(S: TVmObj; const A: TArgs): TRef;
begin
  Result := VmCore.NewInt(PxDevOf(A.Arg(0)) and $FFFFFF);
end;

function PxMakedev(S: TVmObj; const A: TArgs): TRef;
var
  Ma, Mi: Int64;
begin
  VmCore.CheckNoKw('posix.makedev', A);
  VmCore.CheckPos('makedev', A, 2, 2);
  Ma := PxDevOf(A.Arg(0));
  Mi := PxDevOf(A.Arg(1));
  Result := VmCore.NewInt((Ma shl 24) or Mi);
end;

{ os.fspath, which is PyOS_FSPath of posixmodule.c }
function PxFspath(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  R: TRef;
  Ro: TVmObj;
begin
  P := PxParseKw('fspath', A, ['path'], 1, 1);
  if VmCore.IsStr(P[0]) or VmCore.IsBytes(P[0]) then
    Exit(P[0]);
  R := VmCore.CallMaybe(P[0], '__fspath__', []);
  if R = nil then
    raise VmCore.TypeErr('expected str, bytes or os.PathLike object, ' +
      'not ' + IOTypeName(P[0].Typ));
  Ro := Ob(R);
  if not VmCore.IsStr(Ro) and not VmCore.IsBytes(Ro) then
    raise VmCore.TypeErr('expected ' + IOTypeName(P[0].Typ) +
      '.__fspath__() to return str or bytes, not ' +
      IOTypeName(Ro.Typ));
  Result := R;
end;

{ os.device_encoding }
function PxDeviceEncoding(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  CS: PChar;
begin
  P := PxParseKw('device_encoding', A, ['fd'], 1, 1);
  if not Os.OsIsatty(PxCIntOf(P[0])) then
    Exit(VmCore.None);
  CS := tio_nl_langinfo(TIO_CODESET);
  if CS = nil then
    Exit(VmCore.NewStr('UTF-8'));
  Result := VmCore.NewStr(String(CS));
end;

{ os.get_terminal_size, over the TIOCGWINSZ ioctl on Unix and over
  GetConsoleScreenBufferInfo on Windows, as posixmodule.c does }
{$IFDEF UNIX}
type
  TPxWinSize = record
    Row, Col, XPixel, YPixel: Word;
  end;

function c_ioctl(Fd: Integer; Request: QWord; Arg: Pointer): Integer;
  cdecl; external 'c' name 'ioctl';

const
{$IFDEF DARWIN}
  PX_TIOCGWINSZ = $40087468;
{$ELSE}
  PX_TIOCGWINSZ = $5413;
{$ENDIF}
{$ENDIF}

function PxGetTermSize(S: TVmObj; const A: TArgs): TRef;
var
  Fd: Integer;
{$IFDEF UNIX}
  W: TPxWinSize;
{$ELSE}
  H: PtrInt;
  Info: TWinConsoleInfo;
  Col, Row: Integer;
{$ENDIF}
  R: TRef;
  O: TVmStructSeq;
  Items: TRefs;
begin
  VmCore.CheckNoKw('posix.get_terminal_size', A);
  VmCore.CheckPos('get_terminal_size', A, 0, 1);
  Fd := 1;
  if A.N > 0 then
    Fd := PxCIntOf(A.Arg(0));
{$IFDEF UNIX}
  FillChar(W, SizeOf(W), 0);
  if c_ioctl(Fd, PX_TIOCGWINSZ, @W) <> 0 then
    raise VmExc.OSErr(BaseUnix.fpGetErrno, nil);
  SetLength(Items, 2);
  Items[0] := VmCore.NewInt(W.Col);
  Items[1] := VmCore.NewInt(W.Row);
{$ELSE}
  H := CrtGetOsFHandle(Fd);
  if H = -1 then
    raise VmExc.FromPascal(PyErrors.PyOSError(CrtErrno^));
  if not WinGetConsoleScreenBufferInfo(H, Info) then
    raise VmExc.FromPascal(PyErrors.PyLastOSError);
  Col := Info.Window.Right - Info.Window.Left + 1;
  Row := Info.Window.Bottom - Info.Window.Top + 1;
  SetLength(Items, 2);
  Items[0] := VmCore.NewInt(Col);
  Items[1] := VmCore.NewInt(Row);
{$ENDIF}
  R := VmCore.Alloc(tyTerminalSize);
  O := TVmStructSeq(Ob(R));
  O.A := Items;
  SetLength(O.X, 0);
  Ob(R).Track;
  Result := R;
end;

{ ---- the types of the posix module ---- }

procedure MakePosixTypes;
var
  T: TVmType;
  procedure MatchArgs(Typ: TVmType; const N: array of string);
  begin
    VmCore.SetAttrS(Ob(Typ), '__match_args__', Ob(VmCore.StrTuple(N)));
  end;
begin
  if PxTypesMade then Exit;
  PxTypesMade := True;
  { stat_result: 22 slots, 10 visible in the tuple }
  tyStatResult := VmCore.NewStatic('os.stat_result', VmCore.tyTuple,
    TVmStructSeq, []);
  T := tyStatResult;
  T.S[sNew] := @PxStNew;
  T.S[sRepr] := @PxStRepr;
  VmCore.AddGet(T, 'st_mode', @PxStMode);
  VmCore.AddGet(T, 'st_ino', @PxStIno);
  VmCore.AddGet(T, 'st_dev', @PxStDev);
  VmCore.AddGet(T, 'st_nlink', @PxStNlink);
  VmCore.AddGet(T, 'st_uid', @PxStUid);
  VmCore.AddGet(T, 'st_gid', @PxStGid);
  VmCore.AddGet(T, 'st_size', @PxStSize);
  VmCore.AddGet(T, 'st_atime', @PxStAtime);
  VmCore.AddGet(T, 'st_mtime', @PxStMtime);
  VmCore.AddGet(T, 'st_ctime', @PxStCtime);
  VmCore.AddGet(T, 'st_atime_ns', @PxStAtimeNs);
  VmCore.AddGet(T, 'st_mtime_ns', @PxStMtimeNs);
  VmCore.AddGet(T, 'st_ctime_ns', @PxStCtimeNs);
  VmCore.AddGet(T, 'st_blksize', @PxStBlksize);
  VmCore.AddGet(T, 'st_blocks', @PxStBlocks);
  VmCore.AddGet(T, 'st_rdev', @PxStRdev);
  VmCore.AddGet(T, 'st_flags', @PxStFlags);
  VmCore.AddGet(T, 'st_gen', @PxStGen);
  VmCore.AddGet(T, 'st_birthtime', @PxStBirthtime);
  T.Doc := 'stat_result: Result from stat, fstat, or lstat.'#10#10 +
    'This plain tuple is intended to provide a low-level interface to '#10 +
    'the operating system.';
  VmCore.ReadyType(T);
  MatchArgs(T, ['st_mode', 'st_ino', 'st_dev', 'st_nlink', 'st_uid',
    'st_gid', 'st_size']);
  { uname_result }
  tyUnameResult := VmCore.NewStatic('posix.uname_result', VmCore.tyTuple,
    TVmStructSeq, []);
  T := tyUnameResult;
  T.S[sNew] := @PxUnameNew;
  T.S[sRepr] := @PxUnameRepr;
  VmCore.AddGet(T, 'sysname', @PxUnameF0);
  VmCore.AddGet(T, 'nodename', @PxUnameF1);
  VmCore.AddGet(T, 'release', @PxUnameF2);
  VmCore.AddGet(T, 'version', @PxUnameF3);
  VmCore.AddGet(T, 'machine', @PxUnameF4);
  T.Doc := 'uname_result: Result from posix.uname.'#10#10 +
    'This plain tuple is intended to provide a low-level interface to '#10 +
    'the operating system.';
  VmCore.ReadyType(T);
  MatchArgs(T, ['sysname', 'nodename', 'release', 'version', 'machine']);
  { times_result }
  tyTimesResult := VmCore.NewStatic('posix.times_result', VmCore.tyTuple,
    TVmStructSeq, []);
  T := tyTimesResult;
  T.S[sNew] := @PxTimesNew;
  T.S[sRepr] := @PxTimesRepr;
  VmCore.AddGet(T, 'user', @PxTimesF0);
  VmCore.AddGet(T, 'system', @PxTimesF1);
  VmCore.AddGet(T, 'children_user', @PxTimesF2);
  VmCore.AddGet(T, 'children_system', @PxTimesF3);
  VmCore.AddGet(T, 'elapsed', @PxTimesF4);
  T.Doc := 'times_result: Result from posix.times.'#10#10 +
    'This plain tuple is intended to provide a low-level interface to '#10 +
    'the operating system.';
  VmCore.ReadyType(T);
  MatchArgs(T, ['user', 'system', 'children_user', 'children_system',
    'elapsed']);
  { terminal_size }
  tyTerminalSize := VmCore.NewStatic('os.terminal_size', VmCore.tyTuple,
    TVmStructSeq, []);
  T := tyTerminalSize;
  T.S[sNew] := @PxTsNew;
  T.S[sRepr] := @PxTsRepr;
  VmCore.AddGet(T, 'columns', @PxTsF0);
  VmCore.AddGet(T, 'lines', @PxTsF1);
  T.Doc := 'terminal_size: Result from get_terminal_size.'#10#10 +
    'This plain tuple is intended to provide a low-level interface to '#10 +
    'the operating system.';
  VmCore.ReadyType(T);
  MatchArgs(T, ['columns', 'lines']);
  { DirEntry }
  tyDirEntry := VmCore.NewStatic('posix.DirEntry', VmCore.tyObject,
    TVmDirEntry, []);
  T := tyDirEntry;
  T.S[sRepr] := @PxEntryRepr;
  VmCore.AddMethod(T, 'inode', @PxEntryInode, mkNoArgs);
  VmCore.AddMethod(T, 'is_dir', @PxEntryIsDir, mkAny);
  VmCore.AddMethod(T, 'is_file', @PxEntryIsFile, mkAny);
  VmCore.AddMethod(T, 'is_symlink', @PxEntryIsSymlink, mkNoArgs);
  VmCore.AddMethod(T, 'is_junction', @PxEntryIsJunction, mkNoArgs);
  VmCore.AddMethod(T, 'stat', @PxEntryStat, mkAny);
  VmCore.AddMethod(T, '__fspath__', @PxEntryFspath, mkNoArgs);
  VmCore.AddGet(T, 'name', @PxEntryName);
  VmCore.AddGet(T, 'path', @PxEntryPath);
  T.Doc := 'An entry returned by os.scandir().'#10#10 +
    'Methods and attributes give information about the entry without '#10 +
    'further system calls in most cases.';
  VmCore.ReadyType(T);
  { ScandirIterator }
  tyScandirIter := VmCore.NewStatic('posix.ScandirIterator',
    VmCore.tyObject, TVmScandirIter, [tfBase]);
  T := tyScandirIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @PxScandirNext;
  VmCore.AddMethod(T, 'close', @PxScandirClose, mkNoArgs);
  VmCore.AddMethod(T, '__enter__', @PxScandirEnter, mkNoArgs);
  VmCore.AddMethod(T, '__exit__', @PxScandirExit, mkAny);
  T.Doc := 'An iterator of DirEntry objects for a directory.';
  VmCore.ReadyType(T);
end;

function MakePosix: TRef;
var
  M: TRef;
  D: TVmDict;
  St: TRef;
  procedure HF(const N: string);
  begin
    (Ob(St) as TVmSet).Add(Ob(VmCore.NewStr(N)));
  end;
begin
  InitModIo;
  MakePosixTypes;
  M := VmTypes.NewModule('posix');
  D := VmCore.InstDict(Ob(M));
  D.PutS('stat_result', tyStatResult);
  D.PutS('uname_result', tyUnameResult);
  D.PutS('times_result', tyTimesResult);
  D.PutS('terminal_size', tyTerminalSize);
  D.PutS('DirEntry', tyDirEntry);
  D.PutS('ScandirIterator', tyScandirIter);
  D.PutS('error', VmCore.exOSError);
  D.PutS('environ', Ob(PxEnvironDict));
  { os.py reads this set to build supports_dir_fd and friends; only
    list what this module really supports }
  St := VmSeq.NewSet(False);
  HF('HAVE_FCHMOD'); HF('HAVE_FCHDIR'); HF('HAVE_FSTAT');
  HF('HAVE_FSYNC'); HF('HAVE_FTRUNCATE'); HF('HAVE_GETCWDB');
  HF('HAVE_GETLOADAVG'); HF('HAVE_LINK'); HF('HAVE_LSTAT');
  HF('HAVE_MKDIR'); HF('HAVE_OPEN'); HF('HAVE_PIPE');
  HF('HAVE_PREAD'); HF('HAVE_PWRITE'); HF('HAVE_READLINK');
  HF('HAVE_RENAME'); HF('HAVE_RMDIR'); HF('HAVE_SCANDIR');
  HF('HAVE_STAT'); HF('HAVE_SYMLINK'); HF('HAVE_TRUNCATE');
  HF('HAVE_UNLINK'); HF('HAVE_UTIME'); HF('HAVE_WAIT');
  HF('HAVE_WAITPID');
  D.PutS('_have_functions', Ob(St));
  { the functions }
  VmTypes.AddFunc(Ob(M), 'stat', @PxStat, mkAny);
  VmTypes.AddFunc(Ob(M), 'lstat', @PxLstat, mkAny);
  VmTypes.AddFunc(Ob(M), 'fstat', @PxFstat, mkAny);
  VmTypes.AddFunc(Ob(M), 'access', @PxAccess, mkAny);
  VmTypes.AddFunc(Ob(M), 'chdir', @PxChdir, mkAny);
  VmTypes.AddFunc(Ob(M), 'getcwd', @PxGetcwd, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getcwdb', @PxGetcwdb, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'mkdir', @PxMkdir, mkAny);
  VmTypes.AddFunc(Ob(M), 'rmdir', @PxRmdir, mkAny);
  VmTypes.AddFunc(Ob(M), 'remove', @PxRemove, mkAny);
  VmTypes.AddFunc(Ob(M), 'unlink', @PxUnlink, mkAny);
  VmTypes.AddFunc(Ob(M), 'rename', @PxRename, mkAny);
  VmTypes.AddFunc(Ob(M), 'replace', @PxReplace, mkAny);
  VmTypes.AddFunc(Ob(M), 'link', @PxLink, mkAny);
  VmTypes.AddFunc(Ob(M), 'symlink', @PxSymlink, mkAny);
  VmTypes.AddFunc(Ob(M), 'readlink', @PxReadlink, mkAny);
  VmTypes.AddFunc(Ob(M), 'chmod', @PxChmod, mkAny);
  VmTypes.AddFunc(Ob(M), 'fchmod', @PxFchmod, mkAny);
  VmTypes.AddFunc(Ob(M), 'umask', @PxUmask, mkOne);
  VmTypes.AddFunc(Ob(M), 'utime', @PxUtime, mkAny);
  VmTypes.AddFunc(Ob(M), 'truncate', @PxTruncate, mkAny);
  VmTypes.AddFunc(Ob(M), 'ftruncate', @PxFtruncate, mkAny);
  VmTypes.AddFunc(Ob(M), 'open', @PxOpen, mkAny);
  VmTypes.AddFunc(Ob(M), 'close', @PxClose, mkAny);
  VmTypes.AddFunc(Ob(M), 'closerange', @PxCloserange, mkAny);
  VmTypes.AddFunc(Ob(M), 'read', @PxRead, mkAny);
  VmTypes.AddFunc(Ob(M), 'write', @PxWrite, mkAny);
  VmTypes.AddFunc(Ob(M), 'lseek', @PxLseek, mkAny);
  VmTypes.AddFunc(Ob(M), 'dup', @PxDup, mkOne);
  VmTypes.AddFunc(Ob(M), 'dup2', @PxDup2, mkAny);
  VmTypes.AddFunc(Ob(M), 'pipe', @PxPipe, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'isatty', @PxIsatty, mkOne);
  VmTypes.AddFunc(Ob(M), 'fsync', @PxFsync, mkAny);
  VmTypes.AddFunc(Ob(M), 'get_inheritable', @PxGetInheritable, mkOne);
  VmTypes.AddFunc(Ob(M), 'set_inheritable', @PxSetInheritable, mkAny);
  VmTypes.AddFunc(Ob(M), 'get_blocking', @PxGetBlocking, mkOne);
  VmTypes.AddFunc(Ob(M), 'set_blocking', @PxSetBlocking, mkAny);
  VmTypes.AddFunc(Ob(M), 'pread', @PxPread, mkAny);
  VmTypes.AddFunc(Ob(M), 'pwrite', @PxPwrite, mkAny);
  VmTypes.AddFunc(Ob(M), 'getpid', @PxGetpid, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getppid', @PxGetppid, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getuid', @PxGetuid, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'geteuid', @PxGeteuid, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getgid', @PxGetgid, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getegid', @PxGetegid, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getgroups', @PxGetgroups, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'kill', @PxKill, mkAny);
  VmTypes.AddFunc(Ob(M), 'system', @PxSystem, mkAny);
  VmTypes.AddFunc(Ob(M), 'abort', @PxAbort, mkNoArgs);
  VmTypes.AddFunc(Ob(M), '_exit', @Px_Exit, mkAny);
  VmTypes.AddFunc(Ob(M), 'times', @PxTimes, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'uname', @PxUname, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'urandom', @PxUrandom, mkOne);
  VmTypes.AddFunc(Ob(M), 'strerror', @PxStrerror, mkOne);
  VmTypes.AddFunc(Ob(M), 'cpu_count', @PxCpuCount, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'getloadavg', @PxGetloadavg, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'wait', @PxWait, mkNoArgs);
  VmTypes.AddFunc(Ob(M), 'waitpid', @PxWaitpid, mkAny);
  VmTypes.AddFunc(Ob(M), 'waitstatus_to_exitcode', @PxWaitCode, mkAny);
  VmTypes.AddFunc(Ob(M), 'WIFEXITED', @PxWIfExitedM, mkAny);
  VmTypes.AddFunc(Ob(M), 'WEXITSTATUS', @PxWExitStatusM, mkAny);
  VmTypes.AddFunc(Ob(M), 'WIFSIGNALED', @PxWIfSignaledM, mkAny);
  VmTypes.AddFunc(Ob(M), 'WTERMSIG', @PxWTermSigM, mkAny);
  VmTypes.AddFunc(Ob(M), 'WIFSTOPPED', @PxWIfStoppedM, mkAny);
  VmTypes.AddFunc(Ob(M), 'WSTOPSIG', @PxWStopSigM, mkAny);
  VmTypes.AddFunc(Ob(M), 'WIFCONTINUED', @PxWIfContinuedM, mkAny);
  VmTypes.AddFunc(Ob(M), 'major', @PxMajor, mkOne);
  VmTypes.AddFunc(Ob(M), 'minor', @PxMinor, mkOne);
  VmTypes.AddFunc(Ob(M), 'makedev', @PxMakedev, mkAny);
  VmTypes.AddFunc(Ob(M), 'fspath', @PxFspath, mkAny);
  VmTypes.AddFunc(Ob(M), 'device_encoding', @PxDeviceEncoding, mkAny);
  VmTypes.AddFunc(Ob(M), 'get_terminal_size', @PxGetTermSize, mkAny);
  VmTypes.AddFunc(Ob(M), 'putenv', @PxPutenv, mkAny);
  VmTypes.AddFunc(Ob(M), 'unsetenv', @PxUnsetenv, mkOne);
  VmTypes.AddFunc(Ob(M), 'scandir', @PxScandir, mkAny);
  VmTypes.AddFunc(Ob(M), 'listdir', @PxListdir, mkAny);
  { the constants }
  AddIntConst(D, 'O_RDONLY', Os.O_RDONLY);
  AddIntConst(D, 'O_WRONLY', Os.O_WRONLY);
  AddIntConst(D, 'O_RDWR', Os.O_RDWR);
  AddIntConst(D, 'O_APPEND', Os.O_APPEND);
  AddIntConst(D, 'O_CREAT', Os.O_CREAT);
  AddIntConst(D, 'O_EXCL', Os.O_EXCL);
  AddIntConst(D, 'O_TRUNC', Os.O_TRUNC);
  AddIntConst(D, 'O_NONBLOCK', Os.O_NONBLOCK);
  AddIntConst(D, 'O_NDELAY', Os.O_NONBLOCK);
  AddIntConst(D, 'O_CLOEXEC', Os.O_CLOEXEC);
  AddIntConst(D, 'O_DIRECTORY', Os.O_DIRECTORY);
  AddIntConst(D, 'O_NOFOLLOW', Os.O_NOFOLLOW);
  AddIntConst(D, 'O_SYNC', Os.O_SYNC);
  AddIntConst(D, 'O_NOCTTY', Os.O_NOCTTY);
  AddIntConst(D, 'SEEK_SET', Os.SEEK_SET);
  AddIntConst(D, 'SEEK_CUR', Os.SEEK_CUR);
  AddIntConst(D, 'SEEK_END', Os.SEEK_END);
  AddIntConst(D, 'F_OK', Os.F_OK);
  AddIntConst(D, 'R_OK', Os.R_OK);
  AddIntConst(D, 'W_OK', Os.W_OK);
  AddIntConst(D, 'X_OK', Os.X_OK);
  AddIntConst(D, 'WNOHANG', Os.WNOHANG);
  AddIntConst(D, 'WUNTRACED', Os.WUNTRACED);
  AddIntConst(D, 'P_WAIT', Os.P_WAIT);
  AddIntConst(D, 'P_NOWAIT', Os.P_NOWAIT);
  AddIntConst(D, 'P_NOWAITO', Os.P_NOWAITO);
  Result := M;
end;

{ ---- _locale ---- }

{ _locale is bound to the C library directly, as _localemodule.c does.
  The gettext family is not bound: this libc does not link gettext
  without -lintl, which the build does not use, so those functions are
  not in the module, as in a CPython built without libintl. }

const
{$IFDEF WINDOWS}
  { the C runtime of Windows, as OsNt binds it }
  cLibC = 'msvcrt.dll';
{$ELSE}
  cLibC = 'c';
{$ENDIF}

  { the LC_ constants of the C library; msvcrt has no LC_MESSAGES }
  {$IFDEF WINDOWS}
  cLC_ALL = 0;
  cLC_COLLATE = 1;
  cLC_CTYPE = 2;
  cLC_MONETARY = 3;
  cLC_NUMERIC = 4;
  cLC_TIME = 5;
  {$ELSE}
  {$IFDEF DARWIN}
  cLC_ALL = 0;
  cLC_COLLATE = 1;
  cLC_CTYPE = 2;
  cLC_MONETARY = 3;
  cLC_NUMERIC = 4;
  cLC_TIME = 5;
  cLC_MESSAGES = 6;
  {$ELSE}
  cLC_CTYPE = 0;
  cLC_NUMERIC = 1;
  cLC_TIME = 2;
  cLC_COLLATE = 3;
  cLC_MONETARY = 4;
  cLC_MESSAGES = 5;
  cLC_ALL = 6;
  {$ENDIF}
  {$ENDIF}
  cCHAR_MAX = 127;

{$IFDEF UNIX}
  { the langinfo constants of the C library; Windows has no langinfo.h,
    so the _locale module has no nl_langinfo and no such constants
    there, as in CPython }
  {$IFDEF DARWIN}
  cCODESET = 0;
  cD_T_FMT = 1;
  cD_FMT = 2;
  cT_FMT = 3;
  cT_FMT_AMPM = 4;
  cAM_STR = 5;
  cPM_STR = 6;
  cDAY_1 = 7;
  cABDAY_1 = 14;
  cMON_1 = 21;
  cABMON_1 = 33;
  cERA = 45;
  cERA_D_FMT = 46;
  cERA_D_T_FMT = 47;
  cERA_T_FMT = 48;
  cALT_DIGITS = 49;
  cRADIXCHAR = 50;
  cTHOUSEP = 51;
  cYESEXPR = 52;
  cNOEXPR = 53;
  cCRNCYSTR = 56;
  {$ELSE}
  cCODESET = 14;
  cD_T_FMT = $20028;
  cD_FMT = $20029;
  cT_FMT = $2002A;
  cT_FMT_AMPM = $2002B;
  cAM_STR = $20026;
  cPM_STR = $20027;
  cDAY_1 = $20007;
  cABDAY_1 = $20000;
  cMON_1 = $2001A;
  cABMON_1 = $2000E;
  cERA = $2002C;
  cERA_D_FMT = $2002E;
  cERA_D_T_FMT = $20030;
  cERA_T_FMT = $20031;
  cALT_DIGITS = $2002F;
  cRADIXCHAR = $10000;
  cTHOUSEP = $10001;
  cYESEXPR = $50000;
  cNOEXPR = $50001;
  cCRNCYSTR = $4000F;
  {$ENDIF}
{$ENDIF}

type
  { the record that localeconv gives, field by field. The first 18
    fields are the layout of glibc and of msvcrt alike; msvcrt appends
    the wide _W_ fields, which CPython reads on Windows instead of the
    narrow ones, because the narrow ones are in the ANSI code page }
  TLConv = record
    decimal_point, thousands_sep, grouping: PChar;
    int_curr_symbol, currency_symbol: PChar;
    mon_decimal_point, mon_thousands_sep, mon_grouping: PChar;
    positive_sign, negative_sign: PChar;
    int_frac_digits, frac_digits: ShortInt;
    p_cs_precedes, p_sep_by_space: ShortInt;
    n_cs_precedes, n_sep_by_space: ShortInt;
    p_sign_posn, n_sign_posn: ShortInt;
{$IFDEF WINDOWS}
    W_decimal_point, W_thousands_sep: PWideChar;
    W_int_curr_symbol, W_currency_symbol: PWideChar;
    W_mon_decimal_point, W_mon_thousands_sep, W_mon_grouping: PWideChar;
    W_positive_sign, W_negative_sign: PWideChar;
{$ENDIF}
  end;
  PLConv = ^TLConv;

  { the wide character of the C library: 4 bytes on Unix, the UTF-16
    unit of 2 bytes on Windows }
{$IFDEF WINDOWS}
  TWChar = Word;
{$ELSE}
  TWChar = LongWord;
{$ENDIF}
  PWChar = ^TWChar;

function c_setlocale(Category: LongInt; Loc: PChar): PChar; cdecl;
  external cLibC name 'setlocale';
function c_localeconv: PLConv; cdecl; external cLibC name 'localeconv';
{$IFDEF UNIX}
function c_nl_langinfo(Item: LongInt): PChar; cdecl;
  external cLibC name 'nl_langinfo';
{$ENDIF}
function c_wcscoll(A, B: PWChar): LongInt; cdecl;
  external cLibC name 'wcscoll';
function c_wcsxfrm(Dest, Src: PWChar; N: SizeUInt): SizeUInt; cdecl;
  external cLibC name 'wcsxfrm';

var
  tyLocaleError: TVmType = nil;

{ the __new__ of locale.Error, which VmExc does not export }
function LocaleErrorNew(T: TVmType; const A: TArgs): TRef;
var
  E: TVmExc;
  Refs: TRefs;
  I: Integer;
begin
  E := TVmExc.Create(T);
  Result := E;
  SetLength(Refs, A.Total);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  for I := 0 to A.NKw - 1 do
    Refs[A.N + I] := A.Arg(A.N + I);
  E.Args := VmCore.NewTuple(Refs);
  E.Track;
end;

function LocaleErrorClass: TVmType;
begin
  if tyLocaleError = nil then
  begin
    tyLocaleError := VmCore.NewStatic('locale.Error', VmCore.exException,
      TVmExc, [tfBase]);
    tyLocaleError.S[sNew] := @LocaleErrorNew;
    VmCore.ReadyType(tyLocaleError);
  end;
  Result := tyLocaleError;
end;

{ copy_grouping of _localemodule.c: the bytes up to and including the
  terminator, 0 or CHAR_MAX; an empty string gives an empty list }
function CopyGrouping(S: PChar): TRef;
var
  L: TRef;
  I: Integer;
  C: ShortInt;
begin
  L := VmCore.NewList;
  if (S = nil) or (S[0] = #0) then
    Exit(L);
  I := 0;
  while True do
  begin
    C := ShortInt(S[I]);
    VmCore.ListOfRef(L).Append(Ob(VmCore.NewInt(C)));
    if (C = 0) or (C = cCHAR_MAX) then
      Break;
    Inc(I);
  end;
  Result := L;
end;

function LocaleSetLocaleM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  Cat: Integer;
  R: PChar;
  Loc: string;
begin
  P := VmCore.ParseKw('setlocale', A, ['category', 'locale'], 1, 2, 2);
  Cat := VmCore.IndexInt(P[0]);
  if (P[1] = nil) or (P[1] = VmCore.NoneO) then
  begin
    R := c_setlocale(Cat, nil);
    if R = nil then
      raise VmCore.ErrOf(LocaleErrorClass, 'locale query failed');
  end
  else
  begin
    if not VmCore.IsStr(P[1]) then
      BadArgument('setlocale', 'argument 2', 'str or None', P[1]);
    Loc := VmCore.SOf(P[1]);
    R := c_setlocale(Cat, PChar(Loc));
    if R = nil then
      raise VmCore.ErrOf(LocaleErrorClass, 'unsupported locale setting');
  end;
  Result := VmCore.NewStr(String(R));
end;

{ put a string field of lconv into the dict }
procedure LcvString(D: TVmDict; const Name: string; S: PChar);
var
  V: TRef;
begin
  if S = nil then
    V := VmCore.NewStr('')
  else
    V := VmCore.NewStr(String(S));
  D.PutS(Name, Ob(V));
end;

{$IFDEF WINDOWS}
{ a null-terminated wide string as a string, as TextOf of OsNt makes
  it }
function WideText(P: PWideChar): string;
var
  W: UnicodeString;
begin
  if P = nil then
    Exit('');
  W := P;
  Result := UTF8Encode(W);
  SetCodePage(RawByteString(Result), DefaultSystemCodePage, False);
end;

{ put a wide _W_ field of lconv into the dict, as CPython reads the
  fields on Windows }
procedure LcvWide(D: TVmDict; const Name: string; S: PWideChar);
var
  V: TRef;
begin
  V := VmCore.NewStr(WideText(S));
  D.PutS(Name, Ob(V));
end;
{$ENDIF}

procedure LcvInt(D: TVmDict; const Name: string; V: ShortInt);
var
  R: TRef;
begin
  R := VmCore.NewInt(V);
  D.PutS(Name, Ob(R));
end;

function LocaleLocaleconvM(S: TVmObj; const A: TArgs): TRef;
var
  D: TRef;
  L: PLConv;
  R: TRef;
begin
  VmCore.CheckPos('localeconv', A, 0, 0);
  D := VmCore.NewDict;
  L := c_localeconv;
  if L = nil then
    raise VmCore.ErrOf(LocaleErrorClass, 'locale query failed');
{$IFDEF WINDOWS}
  { CPython reads the wide _W_ fields on Windows, because the narrow
    ones are in the ANSI code page; the groupings stay narrow, as
    there }
  LcvWide(VmCore.DictOf(D), 'int_curr_symbol', L^.W_int_curr_symbol);
  LcvWide(VmCore.DictOf(D), 'currency_symbol', L^.W_currency_symbol);
  LcvWide(VmCore.DictOf(D), 'mon_decimal_point', L^.W_mon_decimal_point);
  LcvWide(VmCore.DictOf(D), 'mon_thousands_sep', L^.W_mon_thousands_sep);
{$ELSE}
  LcvString(VmCore.DictOf(D), 'int_curr_symbol', L^.int_curr_symbol);
  LcvString(VmCore.DictOf(D), 'currency_symbol', L^.currency_symbol);
  LcvString(VmCore.DictOf(D), 'mon_decimal_point', L^.mon_decimal_point);
  LcvString(VmCore.DictOf(D), 'mon_thousands_sep', L^.mon_thousands_sep);
{$ENDIF}
  R := CopyGrouping(L^.mon_grouping);
  VmCore.DictOf(D).PutS('mon_grouping', Ob(R));
{$IFDEF WINDOWS}
  LcvWide(VmCore.DictOf(D), 'positive_sign', L^.W_positive_sign);
  LcvWide(VmCore.DictOf(D), 'negative_sign', L^.W_negative_sign);
{$ELSE}
  LcvString(VmCore.DictOf(D), 'positive_sign', L^.positive_sign);
  LcvString(VmCore.DictOf(D), 'negative_sign', L^.negative_sign);
{$ENDIF}
  LcvInt(VmCore.DictOf(D), 'int_frac_digits', L^.int_frac_digits);
  LcvInt(VmCore.DictOf(D), 'frac_digits', L^.frac_digits);
  LcvInt(VmCore.DictOf(D), 'p_cs_precedes', L^.p_cs_precedes);
  LcvInt(VmCore.DictOf(D), 'p_sep_by_space', L^.p_sep_by_space);
  LcvInt(VmCore.DictOf(D), 'n_cs_precedes', L^.n_cs_precedes);
  LcvInt(VmCore.DictOf(D), 'n_sep_by_space', L^.n_sep_by_space);
  LcvInt(VmCore.DictOf(D), 'p_sign_posn', L^.p_sign_posn);
  LcvInt(VmCore.DictOf(D), 'n_sign_posn', L^.n_sign_posn);
{$IFDEF WINDOWS}
  LcvWide(VmCore.DictOf(D), 'decimal_point', L^.W_decimal_point);
  LcvWide(VmCore.DictOf(D), 'thousands_sep', L^.W_thousands_sep);
{$ELSE}
  LcvString(VmCore.DictOf(D), 'decimal_point', L^.decimal_point);
  LcvString(VmCore.DictOf(D), 'thousands_sep', L^.thousands_sep);
{$ENDIF}
  R := CopyGrouping(L^.grouping);
  VmCore.DictOf(D).PutS('grouping', Ob(R));
  Result := D;
end;

{ a str as a null-terminated wide string of the C library }
function WideOf(O: TVmObj): PWChar;
var
  Cps: TIntArray;
  W: PWChar;
  I: Integer;
{$IFDEF WINDOWS}
  N, Cp: Integer;
{$ENDIF}
begin
  Cps := TVmStr(O).Cps;
{$IFDEF WINDOWS}
  { the wide character of Windows is a UTF-16 unit: a code point above
    $FFFF takes two units, a surrogate pair }
  N := 0;
  for I := 0 to High(Cps) do
    if Cps[I] > $FFFF then
      Inc(N, 2)
    else
      Inc(N);
  GetMem(W, (N + 1) * SizeOf(TWChar));
  N := 0;
  for I := 0 to High(Cps) do
  begin
    Cp := Cps[I];
    if Cp > $FFFF then
    begin
      Dec(Cp, $10000);
      W[N] := $D800 + (Cp shr 10);
      Inc(N);
      W[N] := $DC00 + (Cp and $3FF);
      Inc(N);
    end
    else
    begin
      W[N] := Cp;
      Inc(N);
    end;
  end;
  W[N] := 0;
{$ELSE}
  GetMem(W, (Length(Cps) + 1) * SizeOf(TWChar));
  for I := 0 to High(Cps) do
    W[I] := Cps[I];
  W[Length(Cps)] := 0;
{$ENDIF}
  Result := W;
end;

{$IFDEF WINDOWS}
{ the code points of N wide characters, combining the surrogate pairs
  that the UTF-16 of Windows makes of the code points above $FFFF }
function CpsOfWide(Buf: PWChar; N: Integer): TIntArray;
var
  I, J, Cp: Integer;
begin
  SetLength(Result, N);
  J := 0;
  I := 0;
  while I < N do
  begin
    Cp := Buf[I];
    if (Cp >= $D800) and (Cp <= $DBFF) and (I + 1 < N) then
    begin
      Cp := $10000 + ((Cp - $D800) shl 10) + (Buf[I + 1] - $DC00);
      Inc(I);
    end;
    Result[J] := Cp;
    Inc(J);
    Inc(I);
  end;
  SetLength(Result, J);
end;
{$ENDIF}

function LocaleStrcollM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  W1, W2: PWChar;
  R: LongInt;
begin
  P := VmCore.ParseKw('strcoll', A, ['os1', 'os2'], 2, 2, 2);
  if not VmCore.IsStr(P[0]) then
    BadArgument('strcoll', 'argument 1', 'str', P[0]);
  if not VmCore.IsStr(P[1]) then
    BadArgument('strcoll', 'argument 2', 'str', P[1]);
  W1 := WideOf(P[0]);
  W2 := WideOf(P[1]);
  R := c_wcscoll(W1, W2);
  FreeMem(W1);
  FreeMem(W2);
  Result := VmCore.NewInt(R);
end;

function LocaleStrxfrmM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  W, Buf: PWChar;
  N1, N2: SizeUInt;
  Cps: TIntArray;
  I: Integer;
  R: TRef;
begin
  P := VmCore.ParseKw('strxfrm', A, ['string'], 1, 1, 1);
  if not VmCore.IsStr(P[0]) then
    BadArgument('strxfrm', 'argument 1', 'str', P[0]);
  Cps := TVmStr(P[0]).Cps;
  for I := 0 to High(Cps) do
    if Cps[I] = 0 then
      raise VmCore.ValueErr('embedded null character');
  W := WideOf(P[0]);
{$IFDEF WINDOWS}
  { N1 counts the UTF-16 units, not the code points }
  N1 := 1;
  for I := 0 to High(Cps) do
    if Cps[I] > $FFFF then
      Inc(N1, 2)
    else
      Inc(N1);
{$ELSE}
  N1 := Length(Cps) + 1;
{$ENDIF}
  GetMem(Buf, N1 * SizeOf(TWChar));
  N2 := c_wcsxfrm(Buf, W, N1);
  if N2 >= N1 then
  begin
    FreeMem(Buf);
    GetMem(Buf, (N2 + 1) * SizeOf(TWChar));
    N2 := c_wcsxfrm(Buf, W, N2 + 1);
  end;
{$IFDEF WINDOWS}
  Cps := CpsOfWide(Buf, N2);
{$ELSE}
  SetLength(Cps, N2);
  for I := 0 to N2 - 1 do
    Cps[I] := Buf[I];
{$ENDIF}
  FreeMem(Buf);
  FreeMem(W);
  R := VmCore.NewStr(PyStr.FromCodePoints(Cps));
  Result := R;
end;

{$IFDEF UNIX}
{ the langinfo constants that this C library has, as name and value;
  Windows has no langinfo.h, so none of this is there, as in CPython }
const
  LangInfoCount = 40;
  LangInfoNames: array[0..LangInfoCount - 1] of string = (
    'CODESET', 'D_T_FMT', 'D_FMT', 'T_FMT', 'T_FMT_AMPM', 'AM_STR',
    'PM_STR', 'DAY_1', 'DAY_2', 'DAY_3', 'DAY_4', 'DAY_5', 'DAY_6',
    'DAY_7', 'ABDAY_1', 'ABDAY_2', 'ABDAY_3', 'ABDAY_4', 'ABDAY_5',
    'ABDAY_6', 'ABDAY_7', 'MON_1', 'MON_2', 'MON_3', 'MON_4', 'MON_5',
    'MON_6', 'MON_7', 'MON_8', 'MON_9', 'MON_10', 'MON_11', 'MON_12',
    'ABMON_1', 'ABMON_2', 'ABMON_3', 'ABMON_4', 'ABMON_5', 'ABMON_6',
    'ABMON_7');
  LangInfoMore: array[0..19] of string = (
    'ABMON_8', 'ABMON_9', 'ABMON_10', 'ABMON_11', 'ABMON_12', 'ERA',
    'ERA_D_FMT', 'ERA_D_T_FMT', 'ERA_T_FMT', 'ALT_DIGITS', 'RADIXCHAR',
    'THOUSEP', 'YESEXPR', 'NOEXPR', 'CRNCYSTR', '', '', '', '', '');

function LangInfoValue(const Name: string): Integer;
begin
  if Name = 'CODESET' then Exit(cCODESET);
  if Name = 'D_T_FMT' then Exit(cD_T_FMT);
  if Name = 'D_FMT' then Exit(cD_FMT);
  if Name = 'T_FMT' then Exit(cT_FMT);
  if Name = 'T_FMT_AMPM' then Exit(cT_FMT_AMPM);
  if Name = 'AM_STR' then Exit(cAM_STR);
  if Name = 'PM_STR' then Exit(cPM_STR);
  if Copy(Name, 1, 4) = 'DAY_' then
    Exit(cDAY_1 + StrToInt(Copy(Name, 5, 2)) - 1);
  if Copy(Name, 1, 6) = 'ABDAY_' then
    Exit(cABDAY_1 + StrToInt(Copy(Name, 7, 2)) - 1);
  if Copy(Name, 1, 4) = 'MON_' then
    Exit(cMON_1 + StrToInt(Copy(Name, 5, 2)) - 1);
  if Copy(Name, 1, 6) = 'ABMON_' then
    Exit(cABMON_1 + StrToInt(Copy(Name, 7, 2)) - 1);
  if Name = 'ERA' then Exit(cERA);
  if Name = 'ERA_D_FMT' then Exit(cERA_D_FMT);
  if Name = 'ERA_D_T_FMT' then Exit(cERA_D_T_FMT);
  if Name = 'ERA_T_FMT' then Exit(cERA_T_FMT);
  if Name = 'ALT_DIGITS' then Exit(cALT_DIGITS);
  if Name = 'RADIXCHAR' then Exit(cRADIXCHAR);
  if Name = 'THOUSEP' then Exit(cTHOUSEP);
  if Name = 'YESEXPR' then Exit(cYESEXPR);
  if Name = 'NOEXPR' then Exit(cNOEXPR);
  if Name = 'CRNCYSTR' then Exit(cCRNCYSTR);
  Result := -1;
end;

function LocaleNlLanginfoM(S: TVmObj; const A: TArgs): TRef;
var
  Item: Integer;
  I: Integer;
  Known: Boolean;
  R: PChar;
begin
  VmCore.CheckPos('nl_langinfo', A, 1, 1);
  Item := VmCore.IndexInt(A.Arg(0));
  Known := False;
  for I := 0 to LangInfoCount - 1 do
    if LangInfoValue(LangInfoNames[I]) = Item then
      Known := True;
  for I := 0 to High(LangInfoMore) do
    if (LangInfoMore[I] <> '') and
      (LangInfoValue(LangInfoMore[I]) = Item) then
      Known := True;
  if not Known then
    raise VmCore.ValueErr('unsupported langinfo constant');
  R := c_nl_langinfo(Item);
  if R = nil then
    Result := VmCore.NewStr('')
  else
    Result := VmCore.NewStr(String(R));
end;
{$ENDIF}

function LocaleGetencodingM(S: TVmObj; const A: TArgs): TRef;
{$IFDEF UNIX}
var
  R: PChar;
{$ENDIF}
begin
  VmCore.CheckPos('getencoding', A, 0, 0);
{$IFDEF UNIX}
  R := c_nl_langinfo(cCODESET);
  if R = nil then
    Result := VmCore.NewStr('UTF-8')
  else
    Result := VmCore.NewStr(String(R));
{$ELSE}
  { Windows has no nl_langinfo: the ANSI code page, named as
    _Py_GetLocaleEncodingObject names it }
  Result := VmCore.NewStr('cp' + IntToStr(WinGetACP));
{$ENDIF}
end;

function MakeLocale: TRef;
var
  M: TRef;
  D: TVmDict;
{$IFDEF UNIX}
  I: Integer;
{$ENDIF}
  R: TRef;
begin
  InitModIo;
  M := VmTypes.NewModule('_locale');
  D := VmCore.InstDict(Ob(M));
  R := VmCore.NewStr('Support for POSIX locales.');
  D.PutS('__doc__', Ob(R));
  VmTypes.AddFunc(Ob(M), 'setlocale', @LocaleSetLocaleM, mkAny);
  VmTypes.AddFunc(Ob(M), 'localeconv', @LocaleLocaleconvM, mkAny);
  VmTypes.AddFunc(Ob(M), 'strcoll', @LocaleStrcollM, mkAny);
  VmTypes.AddFunc(Ob(M), 'strxfrm', @LocaleStrxfrmM, mkAny);
{$IFDEF UNIX}
  VmTypes.AddFunc(Ob(M), 'nl_langinfo', @LocaleNlLanginfoM, mkAny);
{$ENDIF}
  VmTypes.AddFunc(Ob(M), 'getencoding', @LocaleGetencodingM, mkAny);
  D.PutS('Error', LocaleErrorClass);
  AddIntConst(D, 'LC_CTYPE', cLC_CTYPE);
  AddIntConst(D, 'LC_TIME', cLC_TIME);
  AddIntConst(D, 'LC_COLLATE', cLC_COLLATE);
  AddIntConst(D, 'LC_MONETARY', cLC_MONETARY);
{$IFNDEF WINDOWS}
  AddIntConst(D, 'LC_MESSAGES', cLC_MESSAGES);
{$ENDIF}
  AddIntConst(D, 'LC_NUMERIC', cLC_NUMERIC);
  AddIntConst(D, 'LC_ALL', cLC_ALL);
  AddIntConst(D, 'CHAR_MAX', cCHAR_MAX);
{$IFDEF UNIX}
  for I := 0 to LangInfoCount - 1 do
    AddIntConst(D, LangInfoNames[I], LangInfoValue(LangInfoNames[I]));
  for I := 0 to High(LangInfoMore) do
    if LangInfoMore[I] <> '' then
      AddIntConst(D, LangInfoMore[I], LangInfoValue(LangInfoMore[I]));
{$ENDIF}
  Result := M;
end;


{ ---- registration and initialization ---- }

procedure Register;
begin
  VmEval.RegisterModule('_io', @MakeIo);
  VmEval.RegisterModule('posix', @MakePosix);
  VmEval.RegisterModule('_codecs', @MakeCodecs);
  VmEval.RegisterModule('_string', @MakeString);
  VmEval.RegisterModule('_stat', @MakeStat);
  VmEval.RegisterModule('_locale', @MakeLocale);
end;

procedure InitModIo;
begin
  if Initialized then
    Exit;
  Initialized := True;
  { CPython sets LC_CTYPE from the environment at startup
    (config_init_locale), which is what makes nl_langinfo(CODESET)
    give the locale encoding }
  c_setlocale(cLC_CTYPE, '');
  EnsureIoTypes;
  { open works through _io.open from now on, and MakeSys makes the
    standard streams as create_stdio does }
  VmEval.OpenHook := @IoOpen;
  VmModSys.StdStreamHook := @MakeStdStream;
end;

end.
