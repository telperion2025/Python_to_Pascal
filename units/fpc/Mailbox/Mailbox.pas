unit Mailbox;

{ Mailbox - Pascal port of Python's mailbox module (subset).

  Ported from CPython 3.12 Lib/mailbox.py: the Mailbox base
  dict-like API, _singlefileMailbox (TOC generation,
  add/remove/replace with deferred rewrite on flush,
  external-clash detection, temp-file + rename flush with
  dotlock/lockf locking), _mboxMMDF message installation
  (From-line handling, mangle_from_), and the mbox/MMDF
  formats with their _generate_toc algorithms. Message
  objects carry raw header lines plus payload lines with
  email.message-style header access and the
  _mboxMMDFMessage From/flags semantics (Status/X-Status).

  Documented gaps and adaptations:
  - Maildir, MH and Babyl mailboxes and their message
    classes are not ported (mbox and MMDF only).
  - Messages are modelled as raw header lines + payload
    lines (the email package is not ported): get_string()
    returns the stored bytes decoded, without CPython's
    email-library reserialization normalization.
  - The factory hook takes a TStream of the message bytes
    instead of a Python file object.
  - KeyError/ValueError/TypeError conditions raise
    EMailboxError subclasses with CPython message text.
  - Flush preserves file mode but not ownership (chown
    skipped); temp names match CPython's pattern
    (path.seconds.hostname.pid) with a counter if needed.
  - get_file() materializes the message slice in memory
    instead of a lazy _PartialFile proxy. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EMailboxError = class(Exception);
  ENoSuchMailboxError = class(EMailboxError);
  EExternalClashError = class(EMailboxError);
  EFormatError = class(EMailboxError);

  TMailboxMessage = class
  private
    FHeadLines: TStringArray;
    FPayloadLines: TStringArray;
    FFromStr: string;
    function SegmentName(const SegLines: TStringArray): string;
    function SegmentValue(const SegLines: TStringArray): string;
  public
    constructor Create;
    constructor CreateFromBytes(const Data: TByteArray);
    constructor CreateFromText(const S: string);
    function Clone: TMailboxMessage;
    function GetHeader(const Name: string;
      const DefaultValue: string = ''): string;
    function GetAllHeaders(const Name: string): TStringArray;
    function HasHeader(const Name: string): Boolean;
    procedure AddHeader(const Name, Value: string);
    function ReplaceHeader(const Name, Value: string): Boolean;
    procedure DelHeader(const Name: string);
    function GetPayloadText: string;
    procedure SetPayloadText(const S: string);
    function GetFrom: string;
    procedure SetFrom(const FromStr: string);
    procedure SetFromWithTime(const FromStr,
      TimeText: string);
    procedure SetFromNow(const FromStr: string);
    function GetUnixFrom: string;
    function GetFlags: string;
    procedure SetFlags(const Flags: string);
    procedure AddFlag(const Flag: string);
    procedure RemoveFlag(const Flag: string);
    function AsBytes: TByteArray;
  end;

  TMailboxFactory = function(Stream: TStream): TMailboxMessage;

  TPairOffsets = record
    Start: Int64;
    Stop: Int64;
  end;

  TMailboxMessageArray = array of TMailboxMessage;

  TMboxMailbox = class
  private
    FPath: string;
    FStream: TStream;
    FIsMMDF: Boolean;
    FFactory: TMailboxFactory;
    FHasToc: Boolean;
    FTocKeys: array of Int64;
    FTocStarts: array of Int64;
    FTocStops: array of Int64;
    FNextKey: Int64;
    FPending: Boolean;
    FPendingSync: Boolean;
    FLocked: Boolean;
    FFileLength: Int64;
    FClosed: Boolean;
    procedure GenerateTocMbox;
    procedure GenerateTocMMDF;
    procedure GenerateToc;
    procedure CheckOpen;
    function TocIndex(Key: Int64): Integer;
    function LookupToc(Key: Int64;
      out Start, Stop: Int64): Boolean;
    procedure PreMessageHook(Stream: TStream);
    procedure PostMessageHook(Stream: TStream);
    function InstallMessage(const MsgBytes: TByteArray;
      MessageObj: TMailboxMessage;
      IsBytes: Boolean): TPairOffsets;
    function AppendMessageBytes(const Data: TByteArray): TPairOffsets;
    function AppendMessageObj(Msg: TMailboxMessage): TPairOffsets;
    procedure DumpMessageBytes(const Data: TByteArray;
      Stream: TStream);
    procedure LockFileInternal(DotLock: Boolean);
    procedure UnlockFileInternal;
  public
    constructor CreateMbox(const APath: string;
      Factory: TMailboxFactory = nil;
      CreateIfMissing: Boolean = True);
    constructor CreateMMDF(const APath: string;
      Factory: TMailboxFactory = nil;
      CreateIfMissing: Boolean = True);
    destructor Destroy; override;
    procedure Close;
    function Closed: Boolean;
    function AddMessage(Msg: TMailboxMessage): Int64;
    function AddBytes(const Data: TByteArray): Int64;
    function AddText(const S: string): Int64;
    procedure Remove(Key: Int64);
    procedure Discard(Key: Int64);
    procedure SetItem(Key: Int64; Msg: TMailboxMessage);
    function GetMessage(Key: Int64): TMailboxMessage;
    function GetBytes(Key: Int64;
      FromLine: Boolean = False): TByteArray;
    function GetString(Key: Int64;
      FromLine: Boolean = False): string;
    function GetFile(Key: Int64;
      FromLine: Boolean = False): TMemoryStream;
    function Keys: TInt64Array;
    function Contains(Key: Int64): Boolean;
    function Count: Integer;
    procedure Clear;
    function TryGetMessage(Key: Int64;
      out Msg: TMailboxMessage): Boolean;
    function TryPop(Key: Int64;
      out Msg: TMailboxMessage): Boolean;
    function PopItem(out Key: Int64;
      out Msg: TMailboxMessage): Boolean;
    procedure UpdateFrom(Other: TMboxMailbox);
    function Values: TMailboxMessageArray;
    procedure Lock;
    procedure Unlock;
    procedure Flush;
    function IsMMDF: Boolean;
    function Path: string;
  end;

  TMmdfMailbox = TMboxMailbox;

implementation

{$IFDEF UNIX}
uses
  BaseUnix, UnixType;

function libc_lockf(Fd, Cmd: Integer): Integer; cdecl;
  external 'c' name 'lockf';

function libc_link(OldPath, NewPath: PChar): Integer; cdecl;
  external 'c' name 'link';

function libc_fsync(Fd: Integer): Integer; cdecl;
  external 'c' name 'fsync';

function libc_gethostname(Name: PChar; Len: NativeUInt): Integer;
  cdecl; external 'c' name 'gethostname';
{$ELSE}
{ Windows: the descriptor-level routines the Unix code calls, mapped to
  their Win32/SysUtils equivalents as CPython's mailbox behaves there.
  Descriptors are file handles. }
uses
  Windows;

const
  O_RDONLY = 0;
  O_WRONLY = 1;
  O_RDWR = 2;
  O_CREAT = $100;
  O_TRUNC = $200;
  O_EXCL = $400;
  MB_ComputerNameDnsHostname = 1;

function MB_CreateHardLinkW(NewName, Existing: PWideChar;
  Sa: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'CreateHardLinkW';
function MB_GetComputerNameExA(NameType: Integer; Buf: PChar;
  var Size: Cardinal): LongBool;
  stdcall; external 'kernel32.dll' name 'GetComputerNameExA';

{ CPython's mailbox has no fcntl/lockf on Windows and relies on dot
  locking alone, so the lockf step always succeeds. }
function libc_lockf(Fd, Cmd: Integer): Integer;
begin
  Result := 0;
end;

{ os.link on Windows is CreateHardLinkW (fails if the target exists). }
function libc_link(OldPath, NewPath: PChar): Integer;
begin
  if MB_CreateHardLinkW(PWideChar(UnicodeString(StrPas(NewPath))),
    PWideChar(UnicodeString(StrPas(OldPath))), nil) then
    Result := 0
  else
    Result := -1;
end;

function libc_fsync(Fd: Integer): Integer;
begin
  if FlushFileBuffers(THandle(Fd)) then
    Result := 0
  else
    Result := -1;
end;

{ socket.gethostname: the DNS host name. }
function libc_gethostname(Name: PChar; Len: NativeUInt): Integer;
var
  N: Cardinal;
begin
  N := Len;
  if MB_GetComputerNameExA(MB_ComputerNameDnsHostname, Name, N) then
    Result := 0
  else
    Result := -1;
end;

function FpGetpid: Integer;
begin
  Result := Integer(GetProcessID);
end;

function FpOpen(const Path: string; Flags, Mode: Integer): Integer;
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
  H := CreateFileW(PWideChar(UnicodeString(Path)), Access,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, Disp,
    FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    Result := -1
  else
    Result := Integer(H);
end;

function FpClose(Fd: Integer): Integer;
begin
  FileClose(THandle(Fd));
  Result := 0;
end;

function FpRead(Fd: Integer; var Buf; Count: NativeUInt): Integer;
begin
  Result := FileRead(THandle(Fd), Buf, Count);
end;

function FpWrite(Fd: Integer; const Buf; Count: NativeUInt): Integer;
begin
  Result := FileWrite(THandle(Fd), Buf, Count);
end;

function FpLseek(Fd: Integer; Offset: Int64; Whence: Integer): Int64;
begin
  Result := FileSeek(THandle(Fd), Offset, Whence);
end;

function FpFtruncate(Fd: Integer; Size: Int64): Integer;
begin
  if FileTruncate(THandle(Fd), Size) then
    Result := 0
  else
    Result := -1;
end;

procedure FpTime(out T: Int64);
begin
  T := Trunc((Now + GetLocalTimeOffset / MinsPerDay - UnixDateDelta) *
    SecsPerDay);
end;
{$ENDIF}

{ ---- small helpers ---- }

procedure AppendByte(var Arr: TByteArray; B: Byte);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := B;
end;

function BytesToText(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function TextBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

procedure EmitLine(const Data: TByteArray; AStart, AStop: Integer;
  var Lines: TStringArray);
var
  Cur: string;
  Len: Integer;
begin
  Len := AStop - AStart;
  Cur := '';
  SetLength(Cur, Len);
  if Len > 0 then
    Move(Data[AStart], Cur[1], Len);
  { strip trailing CR for CRLF inputs }
  if (Length(Cur) > 0) and (Cur[Length(Cur)] = #13) then
    Delete(Cur, Length(Cur), 1);
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := Cur;
end;

function SplitLines(const Data: TByteArray): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 0;
  for I := 0 to High(Data) do
    if Data[I] = 10 then
    begin
      EmitLine(Data, Start, I, Result);
      Start := I + 1;
    end;
  if Start < Length(Data) then
    EmitLine(Data, Start, Length(Data), Result);
end;

function SplitTextLines(const S: string): TStringArray;
begin
  Result := SplitLines(TextBytes(S));
end;

procedure AppendBytesText(var Arr: TByteArray; const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    AppendByte(Arr, Byte(S[I]));
end;

function JoinLines(const Lines: TStringArray): TByteArray;
var
  I: Integer;
  Line: string;
begin
  Result := nil;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    if Length(Line) > 0 then
      AppendBytesText(Result, Line);
    AppendByte(Result, 10);
  end;
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Char(Ord(Result[I]) + 32);
end;

function TrimLeftSpacesTabs(const S: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(S)) and
    ((S[I] = ' ') or (S[I] = #9)) do
    Inc(I);
  Result := Copy(S, I, Length(S) - I + 1);
end;

type
  TFdStream = class(TStream)
  private
    FFd: Integer;
    FFileName: string;
  public
    constructor CreateFd(AFd: Integer;
      const AFileName: string);
    destructor Destroy; override;
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64;
      Origin: TSeekOrigin): Int64; override;
    function GetSize: Int64; override;
    property FileDescriptor: Integer read FFd;
    property FileName: string read FFileName;
  end;

constructor TFdStream.CreateFd(AFd: Integer;
  const AFileName: string);
begin
  inherited Create;
  FFd := AFd;
  FFileName := AFileName;
end;

destructor TFdStream.Destroy;
begin
  if FFd >= 0 then
    FpClose(FFd);
  inherited Destroy;
end;

function TFdStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := FpRead(FFd, Buffer, NativeUInt(Count));
end;

function TFdStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := FpWrite(FFd, Buffer, NativeUInt(Count));
end;

function TFdStream.Seek(const Offset: Int64;
  Origin: TSeekOrigin): Int64;
var
  Whence: Integer;
begin
  case Origin of
    soBeginning: Whence := 0;
    soCurrent: Whence := 1;
  else
    Whence := 2;
  end;
  Result := FpLseek(FFd, Offset, Whence);
end;

function TFdStream.GetSize: Int64;
{$IFDEF UNIX}
var
  St: Stat;
begin
  if FpFstat(FFd, St) <> 0 then
    Raise EMailboxError.Create('fstat failed');
  Result := St.st_size;
end;
{$ELSE}
var
  Cur: Int64;
begin
  Cur := FileSeek(THandle(FFd), Int64(0), 1);
  Result := FileSeek(THandle(FFd), Int64(0), 2);
  FileSeek(THandle(FFd), Cur, 0);
  if Result < 0 then
    raise EMailboxError.Create('fstat failed');
end;
{$ENDIF}

function OpenFdStream(const Path: string;
  Flags: Integer; Mode: Integer): TFdStream;
var
  Fd: Integer;
begin
  Fd := FpOpen(Path, Flags, Mode);
  if Fd < 0 then
    {$IFDEF UNIX}
    raise EMailboxError.Create(Format('[Errno %d] %s',
      [GetLastOSError, SysErrorMessage(GetLastOSError)]));
    {$ELSE}
    { CPython's os.open on Windows reports the C runtime's errno }
    raise EMailboxError.Create(Format('[Errno %d] %s',
      [PyWinErrToErrno(GetLastOSError),
       PyErrnoText(PyWinErrToErrno(GetLastOSError))]));
    {$ENDIF}
  Result := TFdStream.CreateFd(Fd, Path);
end;

{ ---- civil date helpers (for asctime From lines) ---- }

function FloorDivI(A, B: Integer): Integer;
begin
  if A >= 0 then
    Result := A div B
  else
    Result := - ((-A + B - 1) div B);
end;

procedure CivilFromDays(Z: Integer;
  out Y, M, D: Integer);
var
  Era, Doe, Yoe, YTmp, Doy, Mp: Integer;
begin
  Z := Z + 719468;
  Era := FloorDivI(Z, 146097);
  Doe := Z - Era * 146097;
  Yoe := (Doe - Doe div 1460 + Doe div 36524 -
    Doe div 146096) div 365;
  YTmp := Yoe + Era * 400;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  Mp := (5 * Doy + 2) div 153;
  D := Doy - (153 * Mp + 2) div 5 + 1;
  if Mp < 10 then
    M := Mp + 3
  else
    M := Mp - 9;
  Y := YTmp;
  if M <= 2 then
    Inc(Y);
end;

function CtimeFromUnix(Secs: Int64): string;
const
  Weekdays: array[0..6] of string =
    ('Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat');
  Months: array[1..12] of string =
    ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug',
     'Sep', 'Oct', 'Nov', 'Dec');
var
  Days, Rem, Y, Mo, D, H, Mi, Se, Wd: Integer;
  DayStr: string;
begin
  Days := Integer(Secs div 86400);
  Rem := Integer(Secs - Int64(Days) * 86400);
  if Rem < 0 then
  begin
    Dec(Days);
    Rem := Rem + 86400;
  end;
  CivilFromDays(Days, Y, Mo, D);
  H := Rem div 3600;
  Mi := (Rem div 60) mod 60;
  Se := Rem mod 60;
  Wd := ((Days + 4) mod 7 + 7) mod 7;
  DayStr := IntToStr(D);
  if D < 10 then
    DayStr := ' ' + DayStr;
  Result := Weekdays[Wd] + ' ' + Months[Mo] + ' ' + DayStr +
    ' ' + Format('%.2d:%.2d:%.2d', [H, Mi, Se]) + ' ' +
    IntToStr(Y);
end;

function MailboxNowUnix: Int64;
var
  T: Int64;
begin
  FpTime(T);
  Result := T;
end;

function NowCtime: string;
begin
  Result := CtimeFromUnix(MailboxNowUnix);
end;

function ExpandUserPath(const P: string): string;
var
  Home: string;
begin
  Result := P;
  if (Length(P) >= 1) and (P[1] = '~') then
  begin
    Home := SysUtils.GetEnvironmentVariable('HOME');
    if Home = '' then
      Exit;
    if Length(P) = 1 then
      Result := Home
    else if P[2] = '/' then
      Result := Home + Copy(P, 2, Length(P) - 1);
  end;
end;

{ ---- message ---- }

constructor TMailboxMessage.Create;
begin
  inherited Create;
  FHeadLines := nil;
  FPayloadLines := nil;
  FFromStr := 'MAILER-DAEMON ' + NowCtime;
end;

constructor TMailboxMessage.CreateFromBytes(const Data: TByteArray);
var
  Lines: TStringArray;
  I: Integer;
begin
  Create;
  Lines := SplitLines(Data);
  I := 0;
  while I <= High(Lines) do
  begin
    if Lines[I] = '' then
      Break;
    SetLength(FHeadLines, Length(FHeadLines) + 1);
    FHeadLines[High(FHeadLines)] := Lines[I];
    Inc(I);
  end;
  if I <= High(Lines) then
    Inc(I);
  while I <= High(Lines) do
  begin
    SetLength(FPayloadLines, Length(FPayloadLines) + 1);
    FPayloadLines[High(FPayloadLines)] := Lines[I];
    Inc(I);
  end;
end;

constructor TMailboxMessage.CreateFromText(const S: string);
begin
  CreateFromBytes(TextBytes(S));
end;

function TMailboxMessage.Clone: TMailboxMessage;
begin
  Result := TMailboxMessage.Create;
  Result.FHeadLines := Copy(FHeadLines);
  Result.FPayloadLines := Copy(FPayloadLines);
  Result.FFromStr := FFromStr;
end;

function TMailboxMessage.SegmentName(
  const SegLines: TStringArray): string;
var
  Line: string;
  P: Integer;
begin
  Result := '';
  if Length(SegLines) = 0 then
    Exit;
  Line := SegLines[0];
  P := Pos(':', Line);
  if P = 0 then
    Exit;
  Result := Copy(Line, 1, P - 1);
end;

function TMailboxMessage.SegmentValue(
  const SegLines: TStringArray): string;
var
  I, P: Integer;
  Line: string;
begin
  Result := '';
  if Length(SegLines) = 0 then
    Exit;
  Line := SegLines[0];
  P := Pos(':', Line);
  if P = 0 then
    Exit;
  Result := TrimLeftSpacesTabs(Copy(Line, P + 1,
    Length(Line) - P));
  for I := 1 to High(SegLines) do
    Result := Result + #10 + SegLines[I];
end;

{ Header segment iteration is implemented directly in the
  accessors below by scanning FHeadLines. }

function HeaderSegStarts(const Lines: TStringArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Lines) do
  begin
    if (I = 0) or ((Lines[I] <> '') and
      (Lines[I][1] <> ' ') and (Lines[I][1] <> #9)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := I;
    end;
  end;
end;

function SegmentLines(const Lines: TStringArray;
  const Starts: TIntArray; SegIdx: Integer): TStringArray;
var
  I, A, B: Integer;
begin
  Result := nil;
  A := Starts[SegIdx];
  if SegIdx < High(Starts) then
    B := Starts[SegIdx + 1] - 1
  else
    B := High(Lines);
  for I := A to B do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Lines[I];
  end;
end;

function TMailboxMessage.GetHeader(const Name: string;
  const DefaultValue: string): string;
var
  Starts: TIntArray;
  I: Integer;
  Seg: TStringArray;
  SName: string;
begin
  Result := DefaultValue;
  Starts := HeaderSegStarts(FHeadLines);
  for I := 0 to High(Starts) do
  begin
    Seg := SegmentLines(FHeadLines, Starts, I);
    SName := SegmentName(Seg);
    if LowerAsciiStr(SName) = LowerAsciiStr(Name) then
      Exit(SegmentValue(Seg));
  end;
end;

function TMailboxMessage.GetAllHeaders(
  const Name: string): TStringArray;
var
  Starts: TIntArray;
  I: Integer;
  Seg: TStringArray;
begin
  Result := nil;
  Starts := HeaderSegStarts(FHeadLines);
  for I := 0 to High(Starts) do
  begin
    Seg := SegmentLines(FHeadLines, Starts, I);
    if LowerAsciiStr(SegmentName(Seg)) =
      LowerAsciiStr(Name) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := SegmentValue(Seg);
    end;
  end;
end;

function TMailboxMessage.HasHeader(const Name: string): Boolean;
begin
  Result := Length(GetAllHeaders(Name)) > 0;
end;

procedure TMailboxMessage.AddHeader(const Name,
  Value: string);
begin
  SetLength(FHeadLines, Length(FHeadLines) + 1);
  FHeadLines[High(FHeadLines)] := Name + ': ' + Value;
end;

function TMailboxMessage.ReplaceHeader(const Name,
  Value: string): Boolean;
var
  Starts: TIntArray;
  I, SegIdx, A, B, DelStart: Integer;
  Seg: TStringArray;
  NewLines: TStringArray;
  Found: Boolean;
begin
  Result := False;
  Starts := HeaderSegStarts(FHeadLines);
  Found := False;
  NewLines := nil;
  for SegIdx := 0 to High(Starts) do
  begin
    Seg := SegmentLines(FHeadLines, Starts, SegIdx);
    A := Starts[SegIdx];
    if SegIdx < High(Starts) then
      B := Starts[SegIdx + 1] - 1
    else
      B := High(FHeadLines);
    if LowerAsciiStr(SegmentName(Seg)) =
      LowerAsciiStr(Name) then
    begin
      if not Found then
      begin
        for I := A to B do
          ;
        SetLength(NewLines, Length(NewLines) + 1);
        NewLines[High(NewLines)] := Name + ': ' + Value;
        Found := True;
      end;
      { later duplicates dropped }
      DelStart := A;
      DelStart := DelStart;
    end
    else
    begin
      for I := A to B do
      begin
        SetLength(NewLines, Length(NewLines) + 1);
        NewLines[High(NewLines)] := FHeadLines[I];
      end;
    end;
  end;
  if Found then
  begin
    FHeadLines := NewLines;
    Result := True;
  end;
end;

procedure TMailboxMessage.DelHeader(const Name: string);
var
  Starts: TIntArray;
  I, SegIdx, A, B: Integer;
  Seg: TStringArray;
  NewLines: TStringArray;
  Found: Boolean;
begin
  Found := False;
  Starts := HeaderSegStarts(FHeadLines);
  NewLines := nil;
  for SegIdx := 0 to High(Starts) do
  begin
    Seg := SegmentLines(FHeadLines, Starts, SegIdx);
    A := Starts[SegIdx];
    if SegIdx < High(Starts) then
      B := Starts[SegIdx + 1] - 1
    else
      B := High(FHeadLines);
    if LowerAsciiStr(SegmentName(Seg)) =
      LowerAsciiStr(Name) then
      Found := True
    else
      for I := A to B do
      begin
        SetLength(NewLines, Length(NewLines) + 1);
        NewLines[High(NewLines)] := FHeadLines[I];
      end;
  end;
  if not Found then
    raise EMailboxError.Create(Format('''%s''', [Name]));
  FHeadLines := NewLines;
end;

function TMailboxMessage.GetPayloadText: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(FPayloadLines) do
    Result := Result + FPayloadLines[I] + #10;
end;

procedure TMailboxMessage.SetPayloadText(const S: string);
begin
  FPayloadLines := SplitTextLines(S);
end;

function TMailboxMessage.GetFrom: string;
begin
  Result := FFromStr;
end;

procedure TMailboxMessage.SetFrom(const FromStr: string);
begin
  FFromStr := FromStr;
end;

procedure TMailboxMessage.SetFromWithTime(const FromStr,
  TimeText: string);
begin
  FFromStr := FromStr + ' ' + TimeText;
end;

procedure TMailboxMessage.SetFromNow(const FromStr: string);
begin
  FFromStr := FromStr + ' ' + NowCtime;
end;

function TMailboxMessage.GetUnixFrom: string;
begin
  Result := 'From ' + FFromStr;
end;

function TMailboxMessage.GetFlags: string;
begin
  Result := GetHeader('Status', '') +
    GetHeader('X-Status', '');
end;

procedure TMailboxMessage.SetFlags(const Flags: string);
var
  StatusFlags, XStatusFlags, Rest, Suffix: string;
  I, J, K, PrefixLen: Integer;
  C, TmpC: Char;

  function Has(Chars: string; Ch: Char): Boolean;
  begin
    Result := Pos(Ch, Chars) > 0;
  end;

begin
  Rest := Flags;
  StatusFlags := '';
  XStatusFlags := '';
  if Has(Rest, 'R') then
    StatusFlags := StatusFlags + 'R';
  if Has(Rest, 'O') then
    StatusFlags := StatusFlags + 'O';
  if Has(Rest, 'D') then
    XStatusFlags := XStatusFlags + 'D';
  if Has(Rest, 'F') then
    XStatusFlags := XStatusFlags + 'F';
  if Has(Rest, 'A') then
    XStatusFlags := XStatusFlags + 'A';
  { remaining unique chars sorted }
  for I := 1 to Length(Rest) do
  begin
    C := Rest[I];
    if (C <> 'R') and (C <> 'O') and (C <> 'D') and
      (C <> 'F') and (C <> 'A') and
      (Pos(C, XStatusFlags) = 0) then
      XStatusFlags := XStatusFlags + C;
  end;
  { sort the remaining tail of XStatusFlags (after the
    D/F/A prefix) }
  PrefixLen := 0;
  while (PrefixLen < Length(XStatusFlags)) and
    ((XStatusFlags[PrefixLen + 1] = 'D') or
     (XStatusFlags[PrefixLen + 1] = 'F') or
     (XStatusFlags[PrefixLen + 1] = 'A')) do
    Inc(PrefixLen);
  Suffix := Copy(XStatusFlags, PrefixLen + 1,
    Length(XStatusFlags) - PrefixLen);
  for K := 2 to Length(Suffix) do
    for J := 1 to K - 1 do
      if Suffix[J] > Suffix[J + 1] then
      begin
        TmpC := Suffix[J];
        Suffix[J] := Suffix[J + 1];
        Suffix[J + 1] := TmpC;
      end;
  XStatusFlags := Copy(XStatusFlags, 1, PrefixLen) + Suffix;
  if not ReplaceHeader('Status', StatusFlags) then
    AddHeader('Status', StatusFlags);
  if not ReplaceHeader('X-Status', XStatusFlags) then
    AddHeader('X-Status', XStatusFlags);
end;

procedure TMailboxMessage.AddFlag(const Flag: string);
var
  Combined, Union: string;
  I: Integer;
  C: Char;
begin
  Combined := GetFlags + Flag;
  Union := '';
  for I := 1 to Length(Combined) do
  begin
    C := Combined[I];
    if Pos(C, Union) = 0 then
      Union := Union + C;
  end;
  SetFlags(Union);
end;

procedure TMailboxMessage.RemoveFlag(const Flag: string);
var
  Cur, Kept: string;
  I: Integer;
begin
  if HasHeader('Status') or HasHeader('X-Status') then
  begin
    Cur := GetFlags;
    Kept := '';
    for I := 1 to Length(Cur) do
      if Pos(Cur[I], Flag) = 0 then
        Kept := Kept + Cur[I];
    SetFlags(Kept);
  end;
end;

function TMailboxMessage.AsBytes: TByteArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FHeadLines) do
  begin
    AppendBytesText(Result, FHeadLines[I]);
    AppendByte(Result, 10);
  end;
  AppendByte(Result, 10);
  for I := 0 to High(FPayloadLines) do
  begin
    AppendBytesText(Result, FPayloadLines[I]);
    AppendByte(Result, 10);
  end;
  if (Length(FHeadLines) = 0) and (Length(FPayloadLines) = 0) then
  begin
    Result := nil;
    AppendByte(Result, 10);
  end;
end;

{ ---- stream line IO ---- }

function ReadStreamLine(Stream: TStream): TByteArray;
var
  B: Byte;
  N: Integer;
begin
  Result := nil;
  while True do
  begin
    N := Stream.Read(B, 1);
    if N = 0 then
      Exit;
    AppendByte(Result, B);
    if B = 10 then
      Exit;
  end;
end;

function LineStartsWith(const Line: TByteArray;
  const Prefix: TByteArray): Boolean;
var
  I: Integer;
begin
  Result := Length(Line) >= Length(Prefix);
  if not Result then
    Exit;
  for I := 0 to High(Prefix) do
    if Line[I] <> Prefix[I] then
      Exit(False);
end;

function LineEquals(const Line: TByteArray;
  const Other: TByteArray): Boolean;
var
  I: Integer;
begin
  Result := Length(Line) = Length(Other);
  if not Result then
    Exit;
  for I := 0 to High(Line) do
    if Line[I] <> Other[I] then
      Exit(False);
end;

{ ---- mailbox ---- }

constructor TMboxMailbox.CreateMbox(const APath: string;
  Factory: TMailboxFactory; CreateIfMissing: Boolean);
begin
  inherited Create;
  FIsMMDF := False;
  FFactory := Factory;
  FPath := ExpandUserPath(APath);
  if not FileExists(FPath) then
  begin
    if not CreateIfMissing then
      raise ENoSuchMailboxError.Create(FPath);
    FStream := OpenFdStream(FPath,
      O_RDWR or O_CREAT or O_TRUNC, $1B6);
  end
  else
  begin
    try
      FStream := OpenFdStream(FPath, O_RDWR, $1B6);
    except
      FStream := OpenFdStream(FPath, O_RDONLY, $1B6);
    end;
  end;
  FHasToc := False;
  FTocKeys := nil;
  FTocStarts := nil;
  FTocStops := nil;
  FNextKey := 0;
  FPending := False;
  FPendingSync := False;
  FLocked := False;
  FFileLength := -1;
  FClosed := False;
end;

constructor TMboxMailbox.CreateMMDF(const APath: string;
  Factory: TMailboxFactory; CreateIfMissing: Boolean);
begin
  CreateMbox(APath, Factory, CreateIfMissing);
  FIsMMDF := True;
end;

destructor TMboxMailbox.Destroy;
begin
  try
    Close;
  except
  end;
  inherited Destroy;
end;

function TMboxMailbox.IsMMDF: Boolean;
begin
  Result := FIsMMDF;
end;

function TMboxMailbox.Path: string;
begin
  Result := FPath;
end;

function TMboxMailbox.Closed: Boolean;
begin
  Result := FClosed;
end;

procedure TMboxMailbox.CheckOpen;
begin
  if FClosed then
    raise EMailboxError.Create('I/O operation on closed file');
end;

procedure TMboxMailbox.Close;
begin
  if FClosed then
    Exit;
  try
    Flush;
  finally
    FClosed := True;
    try
      if FLocked then
      begin
        UnlockFileInternal;
        FLocked := False;
      end;
    finally
      if FStream <> nil then
      begin
        FStream.Free;
        FStream := nil;
      end;
    end;
  end;
end;

procedure TMboxMailbox.GenerateTocMbox;
var
  Starts, Stops: array of Int64;
  LastWasEmpty: Boolean;
  LinePos: Int64;
  Line: TByteArray;
  EmptyLine: TByteArray;
  I: Integer;
begin
  Starts := nil;
  Stops := nil;
  LastWasEmpty := False;
  SetLength(EmptyLine, 1);
  EmptyLine[0] := 10;
  FStream.Position := 0;
  while True do
  begin
    LinePos := FStream.Position;
    Line := ReadStreamLine(FStream);
    if LineStartsWith(Line, TextBytes('From ')) then
    begin
      if Length(Stops) < Length(Starts) then
      begin
        SetLength(Stops, Length(Stops) + 1);
        if LastWasEmpty then
          Stops[High(Stops)] := LinePos - 1
        else
          Stops[High(Stops)] := LinePos;
      end;
      SetLength(Starts, Length(Starts) + 1);
      Starts[High(Starts)] := LinePos;
      LastWasEmpty := False;
    end
    else if Length(Line) = 0 then
    begin
      if Length(Stops) < Length(Starts) then
      begin
        SetLength(Stops, Length(Stops) + 1);
        if LastWasEmpty then
          Stops[High(Stops)] := LinePos - 1
        else
          Stops[High(Stops)] := LinePos;
      end;
      Break;
    end
    else if LineEquals(Line, EmptyLine) then
      LastWasEmpty := True
    else
      LastWasEmpty := False;
  end;
  FTocKeys := nil;
  FTocStarts := Starts;
  FTocStops := Stops;
  SetLength(FTocKeys, Length(Starts));
  for I := 0 to High(Starts) do
    FTocKeys[I] := I;
  FNextKey := Length(Starts);
  FFileLength := FStream.Position;
  FHasToc := True;
end;

procedure TMboxMailbox.GenerateTocMMDF;
var
  Starts, Stops: array of Int64;
  Marker: TByteArray;
  LinePos, NextPos: Int64;
  Line: TByteArray;
  I: Integer;
begin
  Starts := nil;
  Stops := nil;
  Marker := TextBytes(#1#1#1#1) ;
  SetLength(Marker, 5);
  Marker[4] := 10;
  FStream.Position := 0;
  NextPos := 0;
  while True do
  begin
    LinePos := NextPos;
    Line := ReadStreamLine(FStream);
    NextPos := FStream.Position;
    if LineEquals(Line, Marker) then
    begin
      SetLength(Starts, Length(Starts) + 1);
      Starts[High(Starts)] := NextPos;
      while True do
      begin
        LinePos := NextPos;
        Line := ReadStreamLine(FStream);
        NextPos := FStream.Position;
        if LineEquals(Line, Marker) then
        begin
          SetLength(Stops, Length(Stops) + 1);
          Stops[High(Stops)] := LinePos - 1;
          Break;
        end
        else if Length(Line) = 0 then
        begin
          SetLength(Stops, Length(Stops) + 1);
          Stops[High(Stops)] := LinePos;
          Break;
        end;
      end;
    end
    else if Length(Line) = 0 then
      Break;
  end;
  FTocKeys := nil;
  FTocStarts := Starts;
  FTocStops := Stops;
  SetLength(FTocKeys, Length(Starts));
  for I := 0 to High(Starts) do
    FTocKeys[I] := I;
  FNextKey := Length(Starts);
  FStream.Position := FStream.Size;
  FFileLength := FStream.Position;
  FHasToc := True;
end;

procedure TMboxMailbox.GenerateToc;
begin
  if FIsMMDF then
    GenerateTocMMDF
  else
    GenerateTocMbox;
end;

function TMboxMailbox.TocIndex(Key: Int64): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FTocKeys) do
    if FTocKeys[I] = Key then
      Exit(I);
end;

function TMboxMailbox.LookupToc(Key: Int64;
  out Start, Stop: Int64): Boolean;
var
  Idx: Integer;
begin
  if not FHasToc then
    GenerateToc;
  Idx := TocIndex(Key);
  if Idx < 0 then
    raise EMailboxError.Create(Format(
      'No message with key: %d', [Key]));
  Start := FTocStarts[Idx];
  Stop := FTocStops[Idx];
  Result := True;
end;

procedure TMboxMailbox.PreMessageHook(Stream: TStream);
var
  Marker: array[0..4] of Byte;
begin
  if FIsMMDF then
  begin
    Marker[0] := 1;
    Marker[1] := 1;
    Marker[2] := 1;
    Marker[3] := 1;
    Marker[4] := 10;
    Stream.Write(Marker, 5);
  end;
end;

procedure TMboxMailbox.PostMessageHook(Stream: TStream);
var
  NL: Byte;
  Marker: array[0..4] of Byte;
begin
  NL := 10;
  if FIsMMDF then
  begin
    Marker[0] := 1;
    Marker[1] := 1;
    Marker[2] := 1;
    Marker[3] := 1;
    Marker[4] := 10;
    Stream.Write(NL, 1);
    Stream.Write(Marker, 5);
  end
  else
    Stream.Write(NL, 1);
end;

procedure TMboxMailbox.DumpMessageBytes(const Data: TByteArray;
  Stream: TStream);
var
  OutData: TByteArray;
  I: Integer;
  NLByte: Byte;
begin
  NLByte := 10;
  OutData := Copy(Data);
  { mangle_from_: lines starting with 'From ' after a newline }
  I := 0;
  while I <= High(OutData) - 5 do
  begin
    if (I = 0) or (OutData[I - 1] = 10) then
    begin
      if (OutData[I] = Byte('F')) and
        (OutData[I + 1] = Byte('r')) and
        (OutData[I + 2] = Byte('o')) and
        (OutData[I + 3] = Byte('m')) and
        (OutData[I + 4] = Byte(' ')) then
      begin
        SetLength(OutData, Length(OutData) + 1);
        if I + 1 <= High(OutData) then
          Move(OutData[I], OutData[I + 1],
            Length(OutData) - I - 1);
        OutData[I] := Byte('>');
        Inc(I, 6);
        Continue;
      end;
    end;
    Inc(I);
  end;
  if Length(OutData) > 0 then
    Stream.Write(OutData[0], Length(OutData));
  if not FIsMMDF then
  begin
    if (Length(OutData) = 0) or
      (OutData[High(OutData)] <> 10) then
      Stream.Write(NLByte, 1);
  end;
end;

function TMboxMailbox.InstallMessage(const MsgBytes: TByteArray;
  MessageObj: TMailboxMessage;
  IsBytes: Boolean): TPairOffsets;
var
  FromLine: TByteArray;
  Data: TByteArray;
  NLPos, I: Integer;
  StartPos: Int64;
  FromText: string;
  NLByte2: Byte;
begin
  NLByte2 := 10;
  FromLine := nil;
  Data := nil;
  if IsBytes then
  begin
    Data := MsgBytes;
    if (Length(Data) >= 5) and
      (Data[0] = Byte('F')) and (Data[1] = Byte('r')) and
      (Data[2] = Byte('o')) and (Data[3] = Byte('m')) and
      (Data[4] = Byte(' ')) then
    begin
      NLPos := -1;
      for I := 0 to High(Data) do
        if Data[I] = 10 then
        begin
          NLPos := I;
          Break;
        end;
      if NLPos >= 0 then
      begin
        SetLength(FromLine, NLPos);
        Move(Data[0], FromLine[0], NLPos);
        Data := Copy(Data, NLPos + 1, Length(Data) - NLPos - 1);
      end
      else
      begin
        FromLine := Copy(Data);
        Data := nil;
      end;
    end;
  end
  else
  begin
    FromText := MessageObj.GetFrom;
    for I := 1 to Length(FromText) do
      if Byte(FromText[I]) >= $80 then
        raise EMailboxError.Create(
          'ascii codec can''t encode from line');
    FromLine := TextBytes('From ' + FromText);
    Data := MessageObj.AsBytes;
  end;
  if FromLine = nil then
    FromLine := TextBytes('From MAILER-DAEMON ' + NowCtime);
  StartPos := FStream.Position;
  FStream.Write(FromLine[0], Length(FromLine));
  FStream.Write(NLByte2, 1);
  DumpMessageBytes(Data, FStream);
  Result.Start := StartPos;
  Result.Stop := FStream.Position;
end;

function TMboxMailbox.AppendMessageBytes(
  const Data: TByteArray): TPairOffsets;
var
  Before: Int64;
begin
  FStream.Position := FStream.Size;
  Before := FStream.Position;
  if (Length(FTocKeys) = 0) and (not FPending) then
  begin
    { _pre_mailbox_hook: no-op for mbox/MMDF }
  end;
  try
    PreMessageHook(FStream);
    Result := InstallMessage(Data, nil, True);
    PostMessageHook(FStream);
  except
    FpFtruncate(TFdStream(FStream).FileDescriptor, Before);
    FStream.Position := Before;
    raise;
  end;
  FFileLength := FStream.Position;
end;

function TMboxMailbox.AppendMessageObj(
  Msg: TMailboxMessage): TPairOffsets;
var
  Before: Int64;
begin
  FStream.Position := FStream.Size;
  Before := FStream.Position;
  try
    PreMessageHook(FStream);
    Result := InstallMessage(nil, Msg, False);
    PostMessageHook(FStream);
  except
    FpFtruncate(TFdStream(FStream).FileDescriptor, Before);
    FStream.Position := Before;
    raise;
  end;
  FFileLength := FStream.Position;
end;

function TMboxMailbox.AddMessage(Msg: TMailboxMessage): Int64;
var
  Off: TPairOffsets;
begin
  CheckOpen;
  if not FHasToc then
    GenerateToc;
  Off := AppendMessageObj(Msg);
  SetLength(FTocKeys, Length(FTocKeys) + 1);
  SetLength(FTocStarts, Length(FTocStarts) + 1);
  SetLength(FTocStops, Length(FTocStops) + 1);
  FTocKeys[High(FTocKeys)] := FNextKey;
  FTocStarts[High(FTocStarts)] := Off.Start;
  FTocStops[High(FTocStops)] := Off.Stop;
  Result := FNextKey;
  Inc(FNextKey);
  FPendingSync := True;
end;

function TMboxMailbox.AddBytes(const Data: TByteArray): Int64;
var
  Off: TPairOffsets;
begin
  CheckOpen;
  if not FHasToc then
    GenerateToc;
  Off := AppendMessageBytes(Data);
  SetLength(FTocKeys, Length(FTocKeys) + 1);
  SetLength(FTocStarts, Length(FTocStarts) + 1);
  SetLength(FTocStops, Length(FTocStops) + 1);
  FTocKeys[High(FTocKeys)] := FNextKey;
  FTocStarts[High(FTocStarts)] := Off.Start;
  FTocStops[High(FTocStops)] := Off.Stop;
  Result := FNextKey;
  Inc(FNextKey);
  FPendingSync := True;
end;

function TMboxMailbox.AddText(const S: string): Int64;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if Byte(S[I]) >= $80 then
      raise EMailboxError.Create(
        'String input must be ASCII-only; ' +
        'use bytes or a Message instead');
  Result := AddBytes(TextBytes(S));
end;

procedure TMboxMailbox.Remove(Key: Int64);
var
  Idx: Integer;
  DS, DE: Int64;
begin
  CheckOpen;
  LookupToc(Key, DS, DE);
  Idx := TocIndex(Key);
  if Idx < High(FTocKeys) then
  begin
    Move(FTocKeys[Idx + 1], FTocKeys[Idx],
      (Length(FTocKeys) - Idx - 1) * SizeOf(Int64));
    Move(FTocStarts[Idx + 1], FTocStarts[Idx],
      (Length(FTocStarts) - Idx - 1) * SizeOf(Int64));
    Move(FTocStops[Idx + 1], FTocStops[Idx],
      (Length(FTocStops) - Idx - 1) * SizeOf(Int64));
  end;
  SetLength(FTocKeys, Length(FTocKeys) - 1);
  SetLength(FTocStarts, Length(FTocStarts) - 1);
  SetLength(FTocStops, Length(FTocStops) - 1);
  FPending := True;
end;

procedure TMboxMailbox.Discard(Key: Int64);
begin
  try
    Remove(Key);
  except
  end;
end;

procedure TMboxMailbox.SetItem(Key: Int64;
  Msg: TMailboxMessage);
var
  Off: TPairOffsets;
  Idx: Integer;
  S, E: Int64;
begin
  CheckOpen;
  LookupToc(Key, S, E);
  Off := AppendMessageObj(Msg);
  Idx := TocIndex(Key);
  FTocStarts[Idx] := Off.Start;
  FTocStops[Idx] := Off.Stop;
  FPending := True;
end;

function TMboxMailbox.GetMessage(Key: Int64): TMailboxMessage;
var
  Start, Stop: Int64;
  FromLine: TByteArray;
  Rest: TByteArray;
  MS: TMemoryStream;
  FromText: string;
begin
  CheckOpen;
  LookupToc(Key, Start, Stop);
  FStream.Position := Start;
  FromLine := ReadStreamLine(FStream);
  SetLength(Rest, Integer(Stop - FStream.Position));
  if Length(Rest) > 0 then
    FStream.Read(Rest[0], Length(Rest));
  if Assigned(FFactory) then
  begin
    MS := TMemoryStream.Create;
    try
      if Length(Rest) > 0 then
        MS.Write(Rest[0], Length(Rest));
      MS.Position := 0;
      Result := FFactory(MS);
    finally
      MS.Free;
    end;
  end
  else
    Result := TMailboxMessage.CreateFromBytes(Rest);
  FromText := BytesToText(FromLine);
  if (Length(FromText) > 0) and
    (FromText[Length(FromText)] = #10) then
    Delete(FromText, Length(FromText), 1);
  if (Length(FromText) > 0) and
    (FromText[Length(FromText)] = #13) then
    Delete(FromText, Length(FromText), 1);
  Result.SetFrom(Copy(FromText, 6, Length(FromText) - 5));
end;

function TMboxMailbox.TryGetMessage(Key: Int64;
  out Msg: TMailboxMessage): Boolean;
begin
  Msg := nil;
  Result := False;
  try
    Msg := GetMessage(Key);
    Result := True;
  except
    on E: EMailboxError do
      Result := False;
  end;
end;

function TMboxMailbox.GetBytes(Key: Int64;
  FromLine: Boolean): TByteArray;
var
  Start, Stop: Int64;
  FirstLine: TByteArray;
begin
  Result := nil;
  CheckOpen;
  LookupToc(Key, Start, Stop);
  FStream.Position := Start;
  if not FromLine then
    FirstLine := ReadStreamLine(FStream);
  SetLength(Result, Integer(Stop - FStream.Position));
  if Length(Result) > 0 then
    FStream.Read(Result[0], Length(Result));
end;

function TMboxMailbox.GetString(Key: Int64;
  FromLine: Boolean): string;
begin
  Result := BytesToText(GetBytes(Key, FromLine));
end;

function TMboxMailbox.GetFile(Key: Int64;
  FromLine: Boolean): TMemoryStream;
var
  Data: TByteArray;
begin
  Data := GetBytes(Key, FromLine);
  Result := TMemoryStream.Create;
  if Length(Data) > 0 then
    Result.Write(Data[0], Length(Data));
  Result.Position := 0;
end;

function TMboxMailbox.Keys: TInt64Array;
begin
  CheckOpen;
  if not FHasToc then
    GenerateToc;
  Result := Copy(FTocKeys);
end;

function TMboxMailbox.Contains(Key: Int64): Boolean;
begin
  CheckOpen;
  if not FHasToc then
    GenerateToc;
  Result := TocIndex(Key) >= 0;
end;

function TMboxMailbox.Count: Integer;
begin
  CheckOpen;
  if not FHasToc then
    GenerateToc;
  Result := Length(FTocKeys);
end;

procedure TMboxMailbox.Clear;
var
  Ks: array of Int64;
  I: Integer;
begin
  Ks := Keys;
  for I := 0 to High(Ks) do
    Discard(Ks[I]);
end;

function TMboxMailbox.TryPop(Key: Int64;
  out Msg: TMailboxMessage): Boolean;
begin
  Msg := nil;
  Result := False;
  try
    Msg := GetMessage(Key);
  except
    Exit;
  end;
  Discard(Key);
  Result := True;
end;

function TMboxMailbox.PopItem(out Key: Int64;
  out Msg: TMailboxMessage): Boolean;
var
  Ks: array of Int64;
begin
  Ks := Keys;
  if Length(Ks) = 0 then
    raise EMailboxError.Create('No messages in mailbox');
  Key := Ks[0];
  Msg := nil;
  Result := TryPop(Key, Msg);
end;

procedure TMboxMailbox.UpdateFrom(Other: TMboxMailbox);
var
  Ks: array of Int64;
  I: Integer;
  Msg: TMailboxMessage;
  BadKey: Boolean;
begin
  Ks := Other.Keys;
  BadKey := False;
  for I := 0 to High(Ks) do
  begin
    Msg := Other.GetMessage(Ks[I]);
    try
      SetItem(Ks[I], Msg);
    except
      on E: EMailboxError do
        BadKey := True;
    end;
    Msg.Free;
  end;
  if BadKey then
    raise EMailboxError.Create('No message with key(s)');
end;

function TMboxMailbox.Values: TMailboxMessageArray;
var
  Ks: array of Int64;
  I: Integer;
  Msg: TMailboxMessage;
begin
  Result := nil;
  Ks := Keys;
  for I := 0 to High(Ks) do
    if TryGetMessage(Ks[I], Msg) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Msg;
    end;
end;

function HostName: string;
var
  Buf: array[0..255] of Char;
begin
  if libc_gethostname(@Buf[0], SizeOf(Buf)) = 0 then
    Result := StrPas(Buf)
  else
    Result := 'localhost';
end;

function CreateCarefully(const Path: string): TFdStream;
begin
  Result := OpenFdStream(Path,
    O_RDWR or O_CREAT or O_EXCL, $1B6);
end;

function CreateTemporary(const Path: string): TFdStream;
var
  Candidate: string;
  Counter: Integer;
begin
  Counter := 0;
  while True do
  begin
    Candidate := Format('%s.%d.%s.%d',
      [Path, MailboxNowUnix, HostName,
       Integer(FpGetpid)]);
    if Counter > 0 then
      Candidate := Candidate + '.' + IntToStr(Counter);
    try
      Result := CreateCarefully(Candidate);
      Exit;
    except
      Inc(Counter);
      if Counter > 100 then
        raise;
    end;
  end;
end;

procedure TMboxMailbox.LockFileInternal(DotLock: Boolean);
var
  Fd: Integer;
  PreLock: TFdStream;
  LockPath, TmpPath: string;
begin
  Fd := TFdStream(FStream).FileDescriptor;
  if libc_lockf(Fd, 2)  { F_TLOCK } <> 0 then
  begin
    if (GetLastOSError = 11) or (GetLastOSError = 13) or
      (GetLastOSError = 30) then
      raise EExternalClashError.Create(Format(
        'lockf: lock unavailable: %s', [FPath]));
    raise EMailboxError.Create(Format(
      '[Errno %d] %s', [GetLastOSError,
        SysErrorMessage(GetLastOSError)]));
  end;
  if DotLock then
  begin
    LockPath := FPath + '.lock';
    try
      TmpPath := Format('%s.%d.%s.%d',
        [LockPath, MailboxNowUnix, HostName,
         Integer(FpGetpid)]);
      PreLock := CreateCarefully(TmpPath);
      PreLock.Free;
    except
      libc_lockf(Fd, 3);  { F_ULOCK }
      Exit;
    end;
    if libc_link(PChar(TmpPath), PChar(LockPath)) = 0 then
    begin
      SysUtils.DeleteFile(TmpPath);
    end
    else
    begin
      SysUtils.DeleteFile(TmpPath);
      libc_lockf(Fd, 3);  { F_ULOCK }
      raise EExternalClashError.Create(Format(
        'dot lock unavailable: %s', [FPath]));
    end;
  end;
end;

procedure TMboxMailbox.UnlockFileInternal;
begin
  libc_lockf(TFdStream(FStream).FileDescriptor, 3);  { F_ULOCK }
  if FileExists(FPath + '.lock') then
    SysUtils.DeleteFile(FPath + '.lock');
end;

procedure TMboxMailbox.Lock;
begin
  CheckOpen;
  if not FLocked then
  begin
    LockFileInternal(True);
    FLocked := True;
  end;
end;

procedure TMboxMailbox.Unlock;
begin
  CheckOpen;
  if FLocked then
  begin
    UnlockFileInternal;
    FLocked := False;
  end;
end;

procedure TMboxMailbox.Flush;
var
  CurLen: Int64;
  NewFile: TFdStream;
  NewKeys, NewStarts, NewStops: array of Int64;
  I, Idx: Integer;
  Start, Stop, Pos: Int64;
  Remaining: Integer;
  Buf: array[0..4095] of Byte;
  N: Integer;
  {$IFDEF UNIX}
  St: Stat;
  {$ENDIF}
  NewPath: string;
begin
  CheckOpen;
  if not FPending then
  begin
    if FPendingSync then
    begin
      libc_fsync(TFdStream(FStream).FileDescriptor);
      FPendingSync := False;
    end;
    Exit;
  end;
  FStream.Position := FStream.Size;
  CurLen := FStream.Position;
  if CurLen <> FFileLength then
    raise EExternalClashError.Create(Format(
      'Size of mailbox file changed (expected %d, found %d)',
      [FFileLength, CurLen]));
  NewFile := CreateTemporary(FPath);
  NewPath := NewFile.FileName;
  NewKeys := nil;
  NewStarts := nil;
  NewStops := nil;
  try
    { _pre_mailbox_hook: no-op for mbox/MMDF }
    for Idx := 0 to High(FTocKeys) do
    begin
      Start := FTocStarts[Idx];
      Stop := FTocStops[Idx];
      FStream.Position := Start;
      PreMessageHook(NewFile);
      SetLength(NewKeys, Length(NewKeys) + 1);
      SetLength(NewStarts, Length(NewStarts) + 1);
      SetLength(NewStops, Length(NewStops) + 1);
      NewKeys[High(NewKeys)] := FTocKeys[Idx];
      NewStarts[High(NewStarts)] := NewFile.Position;
      Remaining := Integer(Stop - Start);
      while Remaining > 0 do
      begin
        N := FStream.Read(Buf, Remaining);
        if N = 0 then
          Break;
        NewFile.Write(Buf, N);
        Dec(Remaining, N);
      end;
      NewStops[High(NewStops)] := NewFile.Position;
      PostMessageHook(NewFile);
    end;
    FFileLength := NewFile.Position;
  except
    NewFile.Free;
    SysUtils.DeleteFile(NewPath);
    raise;
  end;
  libc_fsync(TFdStream(NewFile).FileDescriptor);
  NewFile.Free;
  FStream.Free;
  {$IFDEF UNIX}
  if FpStat(FPath, St) = 0 then
    FpChmod(NewPath, St.st_mode and $0FFF);
  if FpRename(NewPath, FPath) <> 0 then
  begin
    SysUtils.DeleteFile(FPath);
    FpRename(NewPath, FPath);
  end;
  {$ELSE}
  { os.rename cannot replace an existing file on Windows; CPython's
    mailbox then removes the old file and renames again }
  if not RenameFile(NewPath, FPath) then
  begin
    SysUtils.DeleteFile(FPath);
    RenameFile(NewPath, FPath);
  end;
  {$ENDIF}
  FStream := OpenFdStream(FPath, O_RDWR, $1B6);
  FTocKeys := NewKeys;
  FTocStarts := NewStarts;
  FTocStops := NewStops;
  FPending := False;
  FPendingSync := False;
  if FLocked then
    LockFileInternal(False);
end;

end.
