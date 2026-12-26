unit Sftp;

{ Sftp - files over SSH: the client of paramiko's SFTPClient and the
  shortcuts of pysftp (original code, from
  draft-ietf-secsh-filexfer-02, version 3 of the protocol, which OpenSSH
  speaks).

  TSftpClient works over a TSshClient or an open channel: listing, reading,
  writing, attributes, links and whole folders. Get and Put send many
  requests at once, so that the way to the server costs little time.

  Bytes are strings; paths are those of the server, with /. Errors are
  ESftpError with the status of the server, or EPyFileNotFoundError and
  EPyPermissionError. Not here: the server side, and the versions of the
  protocol above 3. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, SshKeys, Ssh;

const
  { flags of Open }
  SFTP_READ = 1;
  SFTP_WRITE = 2;
  SFTP_APPEND = 4;
  SFTP_CREATE = 8;
  SFTP_TRUNCATE = 16;
  SFTP_EXCLUSIVE = 32;

type
  ESftpError = class(ESshError)
  public
    Status: LongWord;
  end;

  { SFTPAttributes; Has... tells what the server sent }
  TSftpAttributes = record
    FileName: string;
    { the line of ls -l that a listing has }
    LongName: string;
    HasSize, HasOwner, HasMode, HasTimes: Boolean;
    Size: Int64;
    Uid, Gid: LongWord;
    Mode: LongWord;
    { seconds since 1970 }
    AccessTime, ModifyTime: Int64;
  end;
  TSftpAttributesArray = array of TSftpAttributes;

  TSftpClient = class;

  TSftpFile = class
  private
    FClient: TSftpClient;
    FHandle: string;
    FPosition: Int64;
    FAppend, FClosed: Boolean;
    function ReadSome(Count: SizeInt): string;
  public
    destructor Destroy; override;
    { Count bytes, less only at the end of the file }
    function Read(Count: SizeInt): string;
    function ReadAll: string;
    procedure Write(const Data: string);
    function Stat: TSftpAttributes;
    procedure Truncate(Size: Int64);
    procedure Close;
    property Position: Int64 read FPosition write FPosition;
  end;

  TSftpProgress = procedure(Done, Total: Int64) of object;

  TSftpClient = class
  private
    FChannel: TSshChannel;
    FBuffer: string;
    FBufferPos: SizeInt;
    FNextId: LongWord;
    FVersion: LongWord;
    FExtensions: TStringArray;
    FCwd: string;
    FProgress: TSftpProgress;
    procedure Send(Kind: Byte; const Fields: string);
    function SendRequest(Kind: Byte; const Fields: string): LongWord;
    { a whole message; blocks until it is there }
    function Receive(out Kind: Byte): string;
    { the answer to one request, without its number }
    function Call(Kind: Byte; const Fields: string; Want: Byte): string;
    procedure CallStatus(Kind: Byte; const Fields: string);
    function Answer(Id: LongWord; Want: Byte): string;
    procedure RaiseStatus(var R: TSshReader; const Path: string);
    function Full(const Path: string): string;
    function PathAttributes(Kind: Byte; const Path: string):
      TSftpAttributes;
  public
    { over a session of the client }
    constructor Create(Client: TSshClient);
    { over a channel on which the subsystem runs already }
    constructor CreateChannel(Channel: TSshChannel);
    destructor Destroy; override;
    { names without . and .., in the order of the server }
    function ListDir(const Path: string = '.'): TStringArray;
    function ListDirAttr(const Path: string = '.'): TSftpAttributesArray;
    { relative paths start from here; '' (the first folder of the server) at
      the start }
    procedure ChDir(const Path: string);
    function GetCwd: string;
    function Normalize(const Path: string): string;
    function Stat(const Path: string): TSftpAttributes;
    function LStat(const Path: string): TSftpAttributes;
    function Exists(const Path: string): Boolean;
    function IsDir(const Path: string): Boolean;
    function IsFile(const Path: string): Boolean;
    procedure MkDir(const Path: string; Mode: LongWord = 511);
    { with the folders above it; no error if it is there }
    procedure MakeDirs(const Path: string; Mode: LongWord = 511);
    procedure RmDir(const Path: string);
    procedure Remove(const Path: string);
    procedure Rename(const OldPath, NewPath: string);
    { also over a file that exists; an extension of OpenSSH }
    procedure PosixRename(const OldPath, NewPath: string);
    procedure ChMod(const Path: string; Mode: LongWord);
    procedure ChOwn(const Path: string; Uid, Gid: LongWord);
    procedure Utime(const Path: string; AccessTime, ModifyTime: Int64);
    procedure Truncate(const Path: string; Size: Int64);
    { Target may be relative to the folder of Path }
    procedure SymLink(const Target, Path: string);
    function ReadLink(const Path: string): string;
    { Flags: SFTP_READ and so on. The file belongs to the caller }
    function Open(const Path: string; Flags: LongWord): TSftpFile;
    { by the mode of Python: 'r', 'w', 'a', 'x', and with '+' }
    function OpenMode(const Path: string; const Mode: string = 'r'):
      TSftpFile;
    { whole files }
    function ReadFile(const Path: string): string;
    procedure WriteFile(const Path, Data: string);
    procedure GetTo(const RemotePath: string; Local: TStream);
    function PutFrom(Local: TStream; const RemotePath: string): Int64;
    procedure Get(const RemotePath, LocalPath: string);
    { the size of the new file is checked, as paramiko does }
    procedure Put(const LocalPath, RemotePath: string);
    { a folder with all below it (get_r and put_r of pysftp); links are
      left out }
    procedure GetTree(const RemotePath, LocalPath: string);
    procedure PutTree(const LocalPath, RemotePath: string);
    procedure Close;
    property Channel: TSshChannel read FChannel;
    { called by the transfers after each block }
    property OnProgress: TSftpProgress read FProgress write FProgress;
  end;

{ '-rw-r--r--' }
function ModeString(Mode: LongWord): string;

implementation

const
  { the message types of version 3, draft-ietf-secsh-filexfer-02. Requests are
    below 100, answers from 101, extensions from 200 }
  FXP_INIT = 1;
  FXP_VERSION = 2;
  FXP_OPEN = 3;
  FXP_CLOSE = 4;
  FXP_READ = 5;
  FXP_WRITE = 6;
  FXP_LSTAT = 7;
  FXP_FSTAT = 8;
  FXP_SETSTAT = 9;
  FXP_FSETSTAT = 10;
  FXP_OPENDIR = 11;
  FXP_READDIR = 12;
  FXP_REMOVE = 13;
  FXP_MKDIR = 14;
  FXP_RMDIR = 15;
  FXP_REALPATH = 16;
  FXP_STAT = 17;
  FXP_RENAME = 18;
  FXP_READLINK = 19;
  FXP_SYMLINK = 20;
  FXP_STATUS = 101;
  FXP_HANDLE = 102;
  FXP_DATA = 103;
  FXP_NAME = 104;
  FXP_ATTRS = 105;
  FXP_EXTENDED = 200;

  { the codes of a STATUS answer that this unit tells apart }
  FX_OK = 0;
  FX_EOF = 1;
  FX_NO_SUCH_FILE = 2;
  FX_PERMISSION_DENIED = 3;

  { bits of the flags word in front of attributes; each says that a field
    follows }
  ATTR_SIZE = 1;
  ATTR_OWNER = 2;
  ATTR_MODE = 4;
  ATTR_TIMES = 8;
  ATTR_EXTENDED = LongWord($80000000);

  { bytes in one read or write request; every server takes at least 32 KB }
  BLOCK = 32768;
  { a length above this means that the stream is not SFTP or is out of step }
  MAX_MESSAGE = 1024 * 1024;
  { requests under way at once in a transfer }
  PIPELINE = 32;

  { the bits of a Unix mode that hold the kind of file }
  MODE_KIND = $F000;
  MODE_DIR = $4000;
  MODE_FILE = $8000;
  MODE_LINK = $A000;

{ ---- Attributes ---- }

{ attributes with nothing known }
function NoAttributes: TSftpAttributes;
begin
  Result.FileName := '';
  Result.LongName := '';
  Result.HasSize := False;
  Result.HasOwner := False;
  Result.HasMode := False;
  Result.HasTimes := False;
  Result.Size := 0;
  Result.Uid := 0;
  Result.Gid := 0;
  Result.Mode := 0;
  Result.AccessTime := 0;
  Result.ModifyTime := 0;
end;

function ReadAttributes(var R: TSshReader): TSftpAttributes;
var
  Flags, I, Count: LongWord;
begin
  Result := NoAttributes;
  { only the fields named in the flags are there, in this fixed order }
  Flags := R.ReadUInt32;
  Result.HasSize := Flags and ATTR_SIZE <> 0;
  Result.HasOwner := Flags and ATTR_OWNER <> 0;
  Result.HasMode := Flags and ATTR_MODE <> 0;
  Result.HasTimes := Flags and ATTR_TIMES <> 0;
  if Result.HasSize then
    { the top bit is dropped, so that the size is never negative }
    Result.Size := Int64(R.ReadUInt64 and High(Int64));
  if Result.HasOwner then
  begin
    Result.Uid := R.ReadUInt32;
    Result.Gid := R.ReadUInt32;
  end;
  if Result.HasMode then
    { the type of the file and its permissions, as st_mode in Unix }
    Result.Mode := R.ReadUInt32;
  if Result.HasTimes then
  begin
    { seconds since 1970, in 32 bits without a sign }
    Result.AccessTime := R.ReadUInt32;
    Result.ModifyTime := R.ReadUInt32;
  end;
  { pairs of a name and a value from extensions: read past, not kept }
  if Flags and ATTR_EXTENDED <> 0 then
  begin
    Count := R.ReadUInt32;
    I := 0;
    while I < Count do
    begin
      R.ReadString;
      R.ReadString;
      Inc(I);
    end;
  end;
end;

{ the mode as ls -l writes it, such as drwxr-xr-x }
function ModeString(Mode: LongWord): string;
const
  { indexed by the top four bits of the mode: 1 fifo, 2 character device, 4
    folder, 6 block device, 8 file, 10 link, 12 socket }
  KINDS: array[0..15] of Char = '?pc?d?b?-?l?s???';
  RIGHTS = 'rwxrwxrwx';
var
  I: Integer;
begin
  Result := KINDS[(Mode shr 12) and 15];
  { bit 8 is reading for the owner, bit 0 executing for all others }
  for I := 1 to 9 do
    if Mode and (LongWord(1) shl (9 - I)) <> 0 then
      Result := Result + RIGHTS[I]
    else
      Result := Result + '-';
  { set-uid shows in the place of the x of the owner: small if x is set as
    well, a capital if it is not }
  if Mode and $800 <> 0 then
    if Result[4] = 'x' then
      Result[4] := 's'
    else
      Result[4] := 'S';
  { set-gid, the same for the group }
  if Mode and $400 <> 0 then
    if Result[7] = 'x' then
      Result[7] := 's'
    else
      Result[7] := 'S';
  { the sticky bit, in the place of the last x }
  if Mode and $200 <> 0 then
    if Result[10] = 'x' then
      Result[10] := 't'
    else
      Result[10] := 'T';
end;

{ ---- Messages ---- }

constructor TSftpClient.Create(Client: TSshClient);
var
  C: TSshChannel;
begin
  { SFTP is a subsystem of SSH and runs over a session channel of its own }
  C := Client.Transport.OpenSession;
  C.InvokeSubsystem('sftp');
  CreateChannel(C);
end;

constructor TSftpClient.CreateChannel(Channel: TSshChannel);
var
  R: TSshReader;
  Kind: Byte;
  N: Integer;
begin
  inherited Create;
  FChannel := Channel;
  { the first message has no request number, only the version: 3 is what
    OpenSSH and paramiko speak }
  Send(FXP_INIT, SshKeys.PutUInt32(3));
  { the parameter Kind is filled by Receive before it is looked at }
  R := SshKeys.NewSshReader(Receive(Kind));
  if Kind <> FXP_VERSION then
    raise ESftpError.Create('Incompatible sftp protocol');
  FVersion := R.ReadUInt32;
  { the rest of VERSION is pairs of an extension and its data; only the names
    are kept }
  while not R.AtEnd do
  begin
    N := Length(FExtensions);
    SetLength(FExtensions, N + 1);
    FExtensions[N] := R.ReadString;
    R.ReadString;
  end;
end;

destructor TSftpClient.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TSftpClient.Close;
begin
  { after the connection has ended there is nothing left to tell the server }
  if (FChannel <> nil) and not FChannel.Transport.Closed then
    try
      FChannel.Close;
    except
      { the connection may just have ended }
      on E: ESshClosed do;
    end;
  { the channel itself belongs to the transport, which frees it }
  FChannel := nil;
end;

procedure TSftpClient.Send(Kind: Byte; const Fields: string);
begin
  if FChannel = nil then
    raise ESshClosed.Create('Socket is closed');
  { length (counting the type byte), type, fields }
  FChannel.SendAll(SshKeys.PutUInt32(Length(Fields) + 1) + Chr(Kind) +
    Fields);
end;

function TSftpClient.SendRequest(Kind: Byte; const Fields: string):
  LongWord;
begin
  { each request has a number, and the answer repeats it }
  Inc(FNextId);
  Result := FNextId;
  Send(Kind, SshKeys.PutUInt32(Result) + Fields);
end;

{ the next whole message: its fields as the result, its type in Kind }
function TSftpClient.Receive(out Kind: Byte): string;

  { reads from the channel until Count unread bytes are in the buffer }
  procedure Need(Count: SizeInt);
  var
    Part: string;
  begin
    while Length(FBuffer) - FBufferPos < Count do
    begin
      { whatever has arrived, as much as there is }
      Part := FChannel.Recv(MaxInt);
      { an empty string means the end of the channel }
      if Part = '' then
        raise ESshClosed.Create('Server connection dropped');
      { drop what has been read already before more is added, so that the
        buffer does not grow without end }
      if FBufferPos > 0 then
      begin
        System.Delete(FBuffer, 1, FBufferPos);
        FBufferPos := 0;
      end;
      FBuffer := FBuffer + Part;
    end;
  end;

var
  R: TSshReader;
  Len: LongWord;
begin
  { the length and the type byte, enough to know how much must follow }
  Need(5);
  R := SshKeys.NewSshReader(Copy(FBuffer, FBufferPos + 1, 5));
  Len := R.ReadUInt32;
  Kind := R.ReadByte;
  if (Len < 1) or (Len > MAX_MESSAGE) then
    raise ESftpError.Create('Garbage packet received');
  { the length does not count its own four bytes }
  Need(4 + SizeInt(Len));
  { skip 4 bytes of length and 1 of type }
  Result := Copy(FBuffer, FBufferPos + 6, Len - 1);
  Inc(FBufferPos, 4 + SizeInt(Len));
end;

{ turns a STATUS answer into the exception that Python has for it; returns if
  the status is OK }
procedure TSftpClient.RaiseStatus(var R: TSshReader; const Path: string);
var
  Code: LongWord;
  Text: string;
  Error: ESftpError;
begin
  { OK is the only code that is no error }
  Code := R.ReadUInt32;
  if Code = FX_OK then
    Exit;
  Text := '';
  { very old servers leave out the message }
  if not R.AtEnd then
    Text := R.ReadString;
  { these three have classes of their own, as in paramiko }
  case Code of
    FX_EOF: raise EPyEOFError.Create(Text);
    FX_NO_SUCH_FILE: raise EPyFileNotFoundError.CreateFmt('[Errno 2] %s',
      [Text]);
    FX_PERMISSION_DENIED: raise EPyPermissionError.CreateFmt(
      '[Errno 13] %s', [Text]);
  end;
  { for the others the path helps, as the texts of servers are often just
    Failure }
  if Path <> '' then
    Text := Text + ': ' + Path;
  Error := ESftpError.Create(Text);
  Error.Status := Code;
  raise Error;
end;

{ the answer to the request Id, which must be the next one }
function TSftpClient.Answer(Id: LongWord; Want: Byte): string;
var
  R: TSshReader;
  Kind: Byte;
begin
  { answers are read in the order in which the requests went out }
  R := SshKeys.NewSshReader(Receive(Kind));
  if R.ReadUInt32 <> Id then
    raise ESftpError.Create('an answer to another request');
  { a STATUS can answer any request, for it is how errors come }
  if Kind = FXP_STATUS then
  { raises if it is not OK }
  begin
    RaiseStatus(R, '');
    { OK is the whole answer to requests that return no data }
    if Want = FXP_STATUS then
      Exit('');
  end;
  { also reached by an OK where data were wanted }
  if Kind <> Want then
    raise ESftpError.CreateFmt('Expected response %d, got %d',
      [Want, Kind]);
  Result := R.Rest;
end;

{ one request and its answer, waiting for it }
function TSftpClient.Call(Kind: Byte; const Fields: string; Want: Byte):
  string;
begin
  Result := Answer(SendRequest(Kind, Fields), Want);
end;

{ for requests whose answer is only that they worked }
procedure TSftpClient.CallStatus(Kind: Byte; const Fields: string);
begin
  Call(Kind, Fields, FXP_STATUS);
end;

{ ---- Folders and names ---- }

{ a relative path starts at the folder of ChDir, which only this client knows:
  the protocol has no current folder }
function TSftpClient.Full(const Path: string): string;
begin
  { without ChDir the server takes a relative path from the home folder }
  if (FCwd = '') or (Copy(Path, 1, 1) = '/') then
    Exit(Path);
  { no double slash below the root }
  if FCwd = '/' then
    Result := '/' + Path
  else
    Result := FCwd + '/' + Path;
end;

{ the first name in an answer of the type NAME }
function OneName(const Data: string): string;
var
  R: TSshReader;
begin
  R := SshKeys.NewSshReader(Data);
  { REALPATH and READLINK answer with exactly one name }
  if R.ReadUInt32 <> 1 then
    raise ESftpError.Create('one name was expected');
  Result := R.ReadString;
end;

{ the server resolves links, . and .. and gives an absolute path }
function TSftpClient.Normalize(const Path: string): string;
begin
  Result := OneName(Call(FXP_REALPATH, SshKeys.PutString(Full(Path)),
    FXP_NAME));
end;

procedure TSftpClient.ChDir(const Path: string);
begin
  if Path = '' then
  begin
    FCwd := '';
    Exit;
  end;
  { checked now, so that the mistake does not show up at some later call }
  if not IsDir(Path) then
    raise EPyNotADirectoryError.CreateFmt(
      '[Errno 20] Not a directory: ''%s''', [Path]);
  { kept as an absolute path, so that later calls do not depend on the old one
    }
  FCwd := Normalize(Path);
end;

function TSftpClient.GetCwd: string;
begin
  Result := FCwd;
end;

function TSftpClient.ListDirAttr(const Path: string): TSftpAttributesArray;
var
  Handle: string;
  R: TSshReader;
  Count, I: LongWord;
  Item: TSftpAttributes;
  Name, LongName: string;
  N: Integer;
begin
  Result := nil;
  { a folder is opened like a file; the handle stands for it afterwards }
  R := SshKeys.NewSshReader(Call(FXP_OPENDIR, SshKeys.PutString(Full(Path)),
    FXP_HANDLE));
  Handle := R.ReadString;
  N := 0;
  try
    { each READDIR gives some names, until an EOF says that there are no more
      }
    repeat
      try
        R := SshKeys.NewSshReader(Call(FXP_READDIR,
          SshKeys.PutString(Handle), FXP_NAME));
      except
        on E: EPyEOFError do
          { leaves the repeat loop, not only the try block }
          Break;
      end;
      { how many names this answer has }
      Count := R.ReadUInt32;
      I := 0;
      while I < Count do
      begin
        Name := R.ReadString;
        { a line as from ls -l, meant for people }
        LongName := R.ReadString;
        Item := ReadAttributes(R);
        Item.FileName := Name;
        Item.LongName := LongName;
        { like listdir in Python, without the folder itself and its parent }
        if (Name <> '.') and (Name <> '..') then
        begin
          { grows by doubling, as the number of names is not known before the
            end }
          if N = Length(Result) then
            SetLength(Result, 2 * N + 16);
          Result[N] := Item;
          Inc(N);
        end;
        Inc(I);
      end;
    until False;
  finally
    { also after an error, since servers allow only some open handles }
    CallStatus(FXP_CLOSE, SshKeys.PutString(Handle));
  end;
  SetLength(Result, N);
end;

function TSftpClient.ListDir(const Path: string): TStringArray;
var
  Items: TSftpAttributesArray;
  I: Integer;
begin
  Items := ListDirAttr(Path);
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := Items[I].FileName;
end;

{ STAT and LSTAT differ only in the type of the request }
function TSftpClient.PathAttributes(Kind: Byte; const Path: string):
  TSftpAttributes;
var
  R: TSshReader;
begin
  R := SshKeys.NewSshReader(Call(Kind, SshKeys.PutString(Full(Path)),
    FXP_ATTRS));
  Result := ReadAttributes(R);
end;

{ follows links }
function TSftpClient.Stat(const Path: string): TSftpAttributes;
begin
  Result := PathAttributes(FXP_STAT, Path);
end;

{ a link itself, not where it points }
function TSftpClient.LStat(const Path: string): TSftpAttributes;
begin
  Result := PathAttributes(FXP_LSTAT, Path);
end;

{ other errors, such as a missing permission, are passed on }
function TSftpClient.Exists(const Path: string): Boolean;
begin
  try
    Stat(Path);
    Result := True;
  except
    on E: EPyFileNotFoundError do
      Result := False;
  end;
end;

{ the kind bits of the mode after following links, 0 if nothing is there }
function KindOf(Client: TSftpClient; const Path: string): LongWord;
begin
  try
    Result := Client.Stat(Path).Mode and MODE_KIND;
  except
    on E: EPyFileNotFoundError do
      Result := 0;
  end;
end;

function TSftpClient.IsDir(const Path: string): Boolean;
begin
  Result := KindOf(Self, Path) = MODE_DIR;
end;

function TSftpClient.IsFile(const Path: string): Boolean;
begin
  Result := KindOf(Self, Path) = MODE_FILE;
end;

{ used by MKDIR, which has to have attributes, and by SETSTAT }
{ attributes that only have a mode }
function ModeOnly(Mode: LongWord): string;
begin
  Result := SshKeys.PutUInt32(ATTR_MODE) + SshKeys.PutUInt32(Mode);
end;

procedure TSftpClient.MkDir(const Path: string; Mode: LongWord);
begin
  CallStatus(FXP_MKDIR, SshKeys.PutString(Full(Path)) + ModeOnly(Mode));
end;

{ like os.makedirs with exist_ok }
procedure TSftpClient.MakeDirs(const Path: string; Mode: LongWord);
var
  I: Integer;
  Part: string;
begin
  for I := 1 to Length(Path) do
    { at the end of each part of the path: the last character, or one before a
      slash. A slash itself counts only if the path ends with it }
    if (I = Length(Path)) or ((Path[I] <> '/') and (Path[I + 1] = '/')) then
    begin
      Part := Copy(Path, 1, I);
      { IsDir follows links, so a link to a folder will do }
      if not IsDir(Part) then
        MkDir(Part, Mode);
    end;
end;

procedure TSftpClient.RmDir(const Path: string);
begin
  CallStatus(FXP_RMDIR, SshKeys.PutString(Full(Path)));
end;

procedure TSftpClient.Remove(const Path: string);
begin
  CallStatus(FXP_REMOVE, SshKeys.PutString(Full(Path)));
end;

procedure TSftpClient.Rename(const OldPath, NewPath: string);
begin
  CallStatus(FXP_RENAME, SshKeys.PutString(Full(OldPath)) +
    SshKeys.PutString(Full(NewPath)));
end;

{ plain RENAME of version 3 fails if the new name exists; this extension of
  OpenSSH replaces it, as rename() does }
procedure TSftpClient.PosixRename(const OldPath, NewPath: string);
begin
  CallStatus(FXP_EXTENDED, SshKeys.PutString('posix-rename@openssh.com') +
    SshKeys.PutString(Full(OldPath)) + SshKeys.PutString(Full(NewPath)));
end;

procedure TSftpClient.ChMod(const Path: string; Mode: LongWord);
begin
  CallStatus(FXP_SETSTAT, SshKeys.PutString(Full(Path)) + ModeOnly(Mode));
end;

{ owner and group go together in one field, so both are always set }
procedure TSftpClient.ChOwn(const Path: string; Uid, Gid: LongWord);
begin
  CallStatus(FXP_SETSTAT, SshKeys.PutString(Full(Path)) +
    SshKeys.PutUInt32(ATTR_OWNER) + SshKeys.PutUInt32(Uid) +
    SshKeys.PutUInt32(Gid));
end;

{ both times are 32 bits without a sign in version 3 }
procedure TSftpClient.Utime(const Path: string; AccessTime,
  ModifyTime: Int64);
begin
  if (AccessTime < 0) or (ModifyTime < 0) or (AccessTime > High(LongWord)) or
    (ModifyTime > High(LongWord)) then
    raise EPyValueError.Create('the protocol has times from 1970 to 2106');
  CallStatus(FXP_SETSTAT, SshKeys.PutString(Full(Path)) +
    SshKeys.PutUInt32(ATTR_TIMES) + SshKeys.PutUInt32(AccessTime) +
    SshKeys.PutUInt32(ModifyTime));
end;

{ makes the file shorter, or longer with zeros }
procedure TSftpClient.Truncate(const Path: string; Size: Int64);
begin
  CallStatus(FXP_SETSTAT, SshKeys.PutString(Full(Path)) +
    SshKeys.PutUInt32(ATTR_SIZE) + SshKeys.PutUInt64(Size));
end;

procedure TSftpClient.SymLink(const Target, Path: string);
begin
  { OpenSSH has the two the other way round than the draft }
  CallStatus(FXP_SYMLINK, SshKeys.PutString(Target) +
    SshKeys.PutString(Full(Path)));
end;

{ where a link points, as it is written in the link }
function TSftpClient.ReadLink(const Path: string): string;
begin
  Result := OneName(Call(FXP_READLINK, SshKeys.PutString(Full(Path)),
    FXP_NAME));
end;

{ ---- Open files ---- }

function TSftpClient.Open(const Path: string; Flags: LongWord): TSftpFile;
var
  R: TSshReader;
begin
  { flags, then empty attributes: the server picks the permissions of a new
    file }
  R := SshKeys.NewSshReader(Call(FXP_OPEN, SshKeys.PutString(Full(Path)) +
    SshKeys.PutUInt32(Flags) + SshKeys.PutUInt32(0), FXP_HANDLE));
  Result := TSftpFile.Create;
  Result.FClient := Self;
  Result.FHandle := R.ReadString;
  Result.FAppend := Flags and SFTP_APPEND <> 0;
end;

{ the modes of open() in Python; b changes nothing, for SFTP knows no text
  files }
function TSftpClient.OpenMode(const Path: string; const Mode: string):
  TSftpFile;
var
  Flags: LongWord;
begin
  case StringReplace(Mode, 'b', '', []) of
    'r': Flags := SFTP_READ;
    'r+': Flags := SFTP_READ or SFTP_WRITE;
    { w empties a file that exists }
    'w': Flags := SFTP_WRITE or SFTP_CREATE or SFTP_TRUNCATE;
    'w+': Flags := SFTP_READ or SFTP_WRITE or SFTP_CREATE or SFTP_TRUNCATE;
    'a': Flags := SFTP_WRITE or SFTP_CREATE or SFTP_APPEND;
    'a+': Flags := SFTP_READ or SFTP_WRITE or SFTP_CREATE or SFTP_APPEND;
    { x fails if the file exists }
    'x': Flags := SFTP_WRITE or SFTP_CREATE or SFTP_EXCLUSIVE;
    'x+': Flags := SFTP_READ or SFTP_WRITE or SFTP_CREATE or SFTP_EXCLUSIVE;
  else
    raise EPyValueError.CreateFmt('invalid mode: ''%s''', [Mode]);
  end;
  Result := Open(Path, Flags);
end;

destructor TSftpFile.Destroy;
begin
  { an exception out of a destructor would leave the object half freed }
  try
    Close;
  except
    { without a connection there is nothing left to close }
    on E: Exception do;
  end;
  inherited Destroy;
end;

procedure TSftpFile.Close;
begin
  { a second Close does nothing }
  if FClosed then
    Exit;
  { set before the request, so that an error does not lead to another try }
  FClosed := True;
  FClient.CallStatus(FXP_CLOSE, SshKeys.PutString(FHandle));
end;

{ one answer, which may be shorter than asked for }
function TSftpFile.ReadSome(Count: SizeInt): string;
var
  R: TSshReader;
begin
  { a server may refuse longer reads, so one request asks for a block at most
    }
  if Count > BLOCK then
    Count := BLOCK;
  try
    R := SshKeys.NewSshReader(FClient.Call(FXP_READ,
      SshKeys.PutString(FHandle) + SshKeys.PutUInt64(FPosition) +
      SshKeys.PutUInt32(Count), FXP_DATA));
  except
    { reading at the end is no error here, just nothing }
    on E: EPyEOFError do
      Exit('');
  end;
  Result := R.ReadString;
  { more data than asked for would put the position out of step }
  if Length(Result) > Count then
    raise ESftpError.Create('the server sent more than was asked for');
  Inc(FPosition, Length(Result));
end;

{ exactly Count bytes, or fewer at the end of the file }
function TSftpFile.Read(Count: SizeInt): string;
var
  Part: string;
begin
  Result := '';
  while Length(Result) < Count do
  begin
    Part := ReadSome(Count - Length(Result));
    { the end of the file }
    if Part = '' then
      Exit;
    Result := Result + Part;
  end;
end;

{ one request at a time; GetTo is faster for large files }
function TSftpFile.ReadAll: string;
var
  S: TStringStream;
  Part: string;
begin
  S := TStringStream.Create('');
  try
    repeat
      Part := ReadSome(BLOCK);
      if Part <> '' then
        S.WriteBuffer(Part[1], Length(Part));
    until Part = '';
    Result := S.DataString;
  finally
    S.Free;
  end;
end;

procedure TSftpFile.Write(const Data: string);
var
  Done: SizeInt;
  Part: string;
begin
  { the server appends wherever the position is; the answer does not say
    where that was }
  if FAppend then
    FPosition := Stat.Size;
  Done := 0;
  while Done < Length(Data) do
  begin
    { a string can be longer than one request may be }
    Part := Copy(Data, Done + 1, BLOCK);
    FClient.CallStatus(FXP_WRITE, SshKeys.PutString(FHandle) +
      SshKeys.PutUInt64(FPosition) + SshKeys.PutString(Part));
    Inc(Done, Length(Part));
    Inc(FPosition, Length(Part));
  end;
end;

{ the size and the times of the open file, asked by its handle }
function TSftpFile.Stat: TSftpAttributes;
var
  R: TSshReader;
begin
  { FSTAT works also if the file was renamed or removed meanwhile }
  R := SshKeys.NewSshReader(FClient.Call(FXP_FSTAT,
    SshKeys.PutString(FHandle), FXP_ATTRS));
  Result := ReadAttributes(R);
end;

procedure TSftpFile.Truncate(Size: Int64);
begin
  FClient.CallStatus(FXP_FSETSTAT, SshKeys.PutString(FHandle) +
    SshKeys.PutUInt32(ATTR_SIZE) + SshKeys.PutUInt64(Size));
end;

{ ---- Transfers ---- }

{ Requests go out ahead of their answers, which come in the same order }
procedure TSftpClient.GetTo(const RemotePath: string; Local: TStream);
type
  TPart = record
    Id: LongWord;
    Offset: Int64;
    Size: Integer;
  end;
var
  F: TSftpFile;
  Parts: array of TPart;
  Total, Offset, Done: Int64;
  Ended: Boolean;
  First, Count, I: Integer;
  R: TSshReader;
  Kind: Byte;
  Data, Error: string;
  P: TPart;

  { asks for Size bytes at From and puts the request at the end of the ring }
  procedure Ask(From: Int64; Size: Integer);
  begin
    { the ring starts at First and holds Count requests; I is the first free
      place after them }
    I := (First + Count) mod Length(Parts);
    Parts[I].Offset := From;
    Parts[I].Size := Size;
    Parts[I].Id := SendRequest(FXP_READ, SshKeys.PutString(F.FHandle) +
      SshKeys.PutUInt64(From) + SshKeys.PutUInt32(Size));
    Inc(Count);
  end;

{ The file is read into Local. PIPELINE requests are always under way, so that
  the time of a round trip counts only once and not for each block }
begin
  F := Open(RemotePath, SFTP_READ);
  try
    { only a hint for how many requests make sense; the end is found by EOF }
    Total := F.Stat.Size;
    Parts := nil;
    { one place more than the pipeline, for the rest of a short answer }
    SetLength(Parts, PIPELINE + 1);
    First := 0;
    Count := 0;
    Offset := 0;
    Done := 0;
    Ended := False;
    Error := '';
    repeat
      while (Count < PIPELINE) and not Ended and
        { at Count = 0 one more request is sent, past the known size: the file
          may have grown, and only EOF says that it is over }
        ((Offset < Total) or (Count = 0)) do
      begin
        Ask(Offset, BLOCK);
        Inc(Offset, BLOCK);
      end;
      { the end was reached and every answer has been read }
      if Count = 0 then
        Break;
      { the oldest request is the one answered next }
      P := Parts[First];
      First := (First + 1) mod Length(Parts);
      Dec(Count);
      R := SshKeys.NewSshReader(Receive(Kind));
      if R.ReadUInt32 <> P.Id then
        raise ESftpError.Create('an answer to another request');
      if Kind = FXP_DATA then
      begin
        Data := R.ReadString;
        { a file that shrank in between may give less, or nothing }
        if (Data = '') or (Length(Data) > P.Size) then
          raise ESftpError.Create('Garbage packet received');
        { after an error the answers are still read, but no longer written }
        if Error = '' then
        begin
          { the rest of a short answer comes after later blocks, so the place
            in the file is set each time }
          Local.Position := P.Offset;
          Local.WriteBuffer(Data[1], Length(Data));
        end;
        Inc(Done, Length(Data));
        { a server may give less than asked for: ask for what is missing }
        if Length(Data) < P.Size then
          Ask(P.Offset + Length(Data), P.Size - Length(Data));
        if Assigned(FProgress) then
          FProgress(Done, Total);
      end
      else if Kind = FXP_STATUS then
      begin
        { no new requests after EOF or an error }
        Ended := True;
        try
          { raises for every status, and EOF is the expected one }
          RaiseStatus(R, RemotePath);
        except
          on E: EPyEOFError do;
          { the answers that are still under way must be read first }
          on E: Exception do
            Error := E.Message;
        end;
      end
      else
        raise ESftpError.CreateFmt('Expected response %d, got %d',
          [FXP_DATA, Kind]);
    until False;
    { raised only now, when no answer is left in the channel, so that the
      client can go on with other requests }
    if Error <> '' then
      raise ESftpError.Create(Error);
  finally
    F.Free;
  end;
end;

{ writes the stream to the remote file and returns the number of bytes }
function TSftpClient.PutFrom(Local: TStream; const RemotePath: string):
  Int64;
var
  F: TSftpFile;
  Ids: array of LongWord;
  First, Count: Integer;
  Part, Error: string;
  N, Offset, Total: Int64;

  { takes the answer to the oldest write }
  procedure One;
  begin
    try
      Answer(Ids[First], FXP_STATUS);
    except
      { a lost connection ends it at once: no more answers can come }
      on E: ESshClosed do
        raise;
      { the first error is kept; the other answers must still be read }
      on E: Exception do
        if Error = '' then
          Error := E.Message;
    end;
    First := (First + 1) mod Length(Ids);
    Dec(Count);
  end;

begin
  { an existing file is emptied first }
  F := Open(RemotePath, SFTP_WRITE or SFTP_CREATE or SFTP_TRUNCATE);
  try
    Ids := nil;
    SetLength(Ids, PIPELINE);
    First := 0;
    Count := 0;
    Offset := 0;
    Error := '';
    Total := Local.Size;
    repeat
      Part := '';
      SetLength(Part, BLOCK);
      { a stream may give less than a block before its end }
      N := Local.Read(Part[1], BLOCK);
      if N <= 0 then
        Break;
      SetLength(Part, N);
      { the pipeline is full: wait for one answer before the next request }
      if Count = Length(Ids) then
        One;
      Ids[(First + Count) mod Length(Ids)] := SendRequest(FXP_WRITE,
        SshKeys.PutString(F.FHandle) + SshKeys.PutUInt64(Offset) +
        SshKeys.PutString(Part));
      Inc(Count);
      Inc(Offset, N);
      if Assigned(FProgress) then
        FProgress(Offset, Total);
    { after a refused write it makes no sense to send the rest }
    until Error <> '';
    { the answers that are still under way }
    while Count > 0 do
      One;
    if Error <> '' then
      raise ESftpError.Create(Error);
    { closed here and not in the destructor, because the destructor hides
      errors, and a full disk can show up only at closing }
    F.Close;
    Result := Offset;
  finally
    F.Free;
  end;
end;

function TSftpClient.ReadFile(const Path: string): string;
var
  S: TStringStream;
begin
  S := TStringStream.Create('');
  try
    GetTo(Path, S);
    Result := S.DataString;
  finally
    S.Free;
  end;
end;

procedure TSftpClient.WriteFile(const Path, Data: string);
var
  S: TStringStream;
begin
  S := TStringStream.Create(Data);
  try
    PutFrom(S, Path);
  finally
    S.Free;
  end;
end;

procedure TSftpClient.Get(const RemotePath, LocalPath: string);
var
  F: TFileStream;
begin
  { an error about the remote file comes before a local one is made }
  Stat(RemotePath);
  F := TFileStream.Create(LocalPath, fmCreate);
  try
    GetTo(RemotePath, F);
  finally
    F.Free;
  end;
end;

procedure TSftpClient.Put(const LocalPath, RemotePath: string);
var
  F: TFileStream;
  Sent, Size: Int64;
begin
  if not FileExists(LocalPath) then
    raise EPyFileNotFoundError.CreateFmt(
      '[Errno 2] No such file or directory: ''%s''', [LocalPath]);
  F := TFileStream.Create(LocalPath, fmOpenRead or fmShareDenyNone);
  try
    Sent := PutFrom(F, RemotePath);
  finally
    F.Free;
  end;
  { as in paramiko: a size that differs means that something was lost on the
    way }
  Size := Stat(RemotePath).Size;
  if Size <> Sent then
    raise EPyOSError.CreateFmt('size mismatch in put!  %d != %d',
      [Size, Sent]);
end;

{ a name that a server sends must not lead out of the local folder }
procedure CheckName(const Name: string);
begin
  { only a plain name is allowed. Without this a hostile server could answer
    with ../../.bashrc and have the client write there }
  if (Name = '') or (Name = '..') or (Pos('/', Name) > 0) or
    (Pos('\', Name) > 0) or (Pos(#0, Name) > 0)
    {$IFDEF WINDOWS} or (Pos(':', Name) > 0) {$ENDIF} then
    raise ESftpError.CreateFmt('the server sent a bad file name: ''%s''',
      [Name]);
end;

{ copies a remote folder with all below it; links are left out }
procedure TSftpClient.GetTree(const RemotePath, LocalPath: string);
var
  Items: TSftpAttributesArray;
  I: Integer;
  Here, There: string;
begin
  { an error about the remote folder comes before the local one is made }
  Items := ListDirAttr(RemotePath);
  if not ForceDirectories(LocalPath) then
    raise EPyOSError.CreateFmt('cannot make the folder ''%s''', [LocalPath]);
  for I := 0 to High(Items) do
  begin
    There := RemotePath + '/' + Items[I].FileName;
    { following links could go round in circles or out of the tree }
    if Items[I].Mode and MODE_KIND = MODE_LINK then
      Continue;
    CheckName(Items[I].FileName);
    Here := IncludeTrailingPathDelimiter(LocalPath) + Items[I].FileName;
    if Items[I].Mode and MODE_KIND = MODE_DIR then
      { folders by calling itself }
      GetTree(There, Here)
    else if Items[I].Mode and MODE_KIND = MODE_FILE then
      { devices, pipes and sockets are left out }
      Get(There, Here);
  end;
end;

{ copies a local folder with all below it to the server; links are left out }
procedure TSftpClient.PutTree(const LocalPath, RemotePath: string);
var
  Found: TSearchRec;
  Names: TStringArray;
  Dirs: array of Boolean;
  I: Integer;
  Here: string;
begin
  if not DirectoryExists(LocalPath) then
    raise EPyFileNotFoundError.CreateFmt(
      '[Errno 2] No such file or directory: ''%s''', [LocalPath]);
  { the folder may exist already }
  MakeDirs(RemotePath);
  Names := nil;
  Dirs := nil;
  { faSymLink has a meaning only on some systems, and the compiler warns about
    that }
  {$PUSH}{$WARN SYMBOL_PLATFORM OFF}
  if FindFirst(IncludeTrailingPathDelimiter(LocalPath) + '*',
    faAnyFile or faSymLink, Found) = 0 then
  begin
    repeat
      { links are skipped for the same reason as in GetTree }
      if (Found.Name = '.') or (Found.Name = '..') or
        (Found.Attr and faSymLink <> 0) then
        Continue;
      SetLength(Names, Length(Names) + 1);
      SetLength(Dirs, Length(Names));
      Names[High(Names)] := Found.Name;
      Dirs[High(Dirs)] := Found.Attr and faDirectory <> 0;
    until FindNext(Found) <> 0;
    { the search ends before the transfer starts, so that nothing stays open
      during the recursion }
    SysUtils.FindClose(Found);
  end;
  {$POP}
  for I := 0 to High(Names) do
  begin
    Here := IncludeTrailingPathDelimiter(LocalPath) + Names[I];
    if Dirs[I] then
      PutTree(Here, RemotePath + '/' + Names[I])
    else
      Put(Here, RemotePath + '/' + Names[I]);
  end;
end;

end.
