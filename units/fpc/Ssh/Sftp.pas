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

  FX_OK = 0;
  FX_EOF = 1;
  FX_NO_SUCH_FILE = 2;
  FX_PERMISSION_DENIED = 3;

  ATTR_SIZE = 1;
  ATTR_OWNER = 2;
  ATTR_MODE = 4;
  ATTR_TIMES = 8;
  ATTR_EXTENDED = LongWord($80000000);

  BLOCK = 32768;
  MAX_MESSAGE = 1024 * 1024;
  { requests under way at once in a transfer }
  PIPELINE = 32;

  MODE_KIND = $F000;
  MODE_DIR = $4000;
  MODE_FILE = $8000;
  MODE_LINK = $A000;

{ ---- Attributes ---- }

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
  Flags := R.ReadUInt32;
  Result.HasSize := Flags and ATTR_SIZE <> 0;
  Result.HasOwner := Flags and ATTR_OWNER <> 0;
  Result.HasMode := Flags and ATTR_MODE <> 0;
  Result.HasTimes := Flags and ATTR_TIMES <> 0;
  if Result.HasSize then
    Result.Size := Int64(R.ReadUInt64 and High(Int64));
  if Result.HasOwner then
  begin
    Result.Uid := R.ReadUInt32;
    Result.Gid := R.ReadUInt32;
  end;
  if Result.HasMode then
    Result.Mode := R.ReadUInt32;
  if Result.HasTimes then
  begin
    Result.AccessTime := R.ReadUInt32;
    Result.ModifyTime := R.ReadUInt32;
  end;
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

function ModeString(Mode: LongWord): string;
const
  KINDS: array[0..15] of Char = '?pc?d?b?-?l?s???';
  RIGHTS = 'rwxrwxrwx';
var
  I: Integer;
begin
  Result := KINDS[(Mode shr 12) and 15];
  for I := 1 to 9 do
    if Mode and (LongWord(1) shl (9 - I)) <> 0 then
      Result := Result + RIGHTS[I]
    else
      Result := Result + '-';
  if Mode and $800 <> 0 then
    if Result[4] = 'x' then
      Result[4] := 's'
    else
      Result[4] := 'S';
  if Mode and $400 <> 0 then
    if Result[7] = 'x' then
      Result[7] := 's'
    else
      Result[7] := 'S';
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
  Send(FXP_INIT, SshKeys.PutUInt32(3));
  R := SshKeys.NewSshReader(Receive(Kind));
  if Kind <> FXP_VERSION then
    raise ESftpError.Create('Incompatible sftp protocol');
  FVersion := R.ReadUInt32;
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
  if (FChannel <> nil) and not FChannel.Transport.Closed then
    try
      FChannel.Close;
    except
      { the connection may just have ended }
      on E: ESshClosed do;
    end;
  FChannel := nil;
end;

procedure TSftpClient.Send(Kind: Byte; const Fields: string);
begin
  if FChannel = nil then
    raise ESshClosed.Create('Socket is closed');
  FChannel.SendAll(SshKeys.PutUInt32(Length(Fields) + 1) + Chr(Kind) +
    Fields);
end;

function TSftpClient.SendRequest(Kind: Byte; const Fields: string):
  LongWord;
begin
  Inc(FNextId);
  Result := FNextId;
  Send(Kind, SshKeys.PutUInt32(Result) + Fields);
end;

function TSftpClient.Receive(out Kind: Byte): string;

  procedure Need(Count: SizeInt);
  var
    Part: string;
  begin
    while Length(FBuffer) - FBufferPos < Count do
    begin
      Part := FChannel.Recv(MaxInt);
      if Part = '' then
        raise ESshClosed.Create('Server connection dropped');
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
  Need(5);
  R := SshKeys.NewSshReader(Copy(FBuffer, FBufferPos + 1, 5));
  Len := R.ReadUInt32;
  Kind := R.ReadByte;
  if (Len < 1) or (Len > MAX_MESSAGE) then
    raise ESftpError.Create('Garbage packet received');
  Need(4 + SizeInt(Len));
  Result := Copy(FBuffer, FBufferPos + 6, Len - 1);
  Inc(FBufferPos, 4 + SizeInt(Len));
end;

procedure TSftpClient.RaiseStatus(var R: TSshReader; const Path: string);
var
  Code: LongWord;
  Text: string;
  Error: ESftpError;
begin
  Code := R.ReadUInt32;
  if Code = FX_OK then
    Exit;
  Text := '';
  if not R.AtEnd then
    Text := R.ReadString;
  case Code of
    FX_EOF: raise EPyEOFError.Create(Text);
    FX_NO_SUCH_FILE: raise EPyFileNotFoundError.CreateFmt('[Errno 2] %s',
      [Text]);
    FX_PERMISSION_DENIED: raise EPyPermissionError.CreateFmt(
      '[Errno 13] %s', [Text]);
  end;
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
  R := SshKeys.NewSshReader(Receive(Kind));
  if R.ReadUInt32 <> Id then
    raise ESftpError.Create('an answer to another request');
  if Kind = FXP_STATUS then
  begin
    RaiseStatus(R, '');
    if Want = FXP_STATUS then
      Exit('');
  end;
  if Kind <> Want then
    raise ESftpError.CreateFmt('Expected response %d, got %d',
      [Want, Kind]);
  Result := R.Rest;
end;

function TSftpClient.Call(Kind: Byte; const Fields: string; Want: Byte):
  string;
begin
  Result := Answer(SendRequest(Kind, Fields), Want);
end;

procedure TSftpClient.CallStatus(Kind: Byte; const Fields: string);
begin
  Call(Kind, Fields, FXP_STATUS);
end;

{ ---- Folders and names ---- }

function TSftpClient.Full(const Path: string): string;
begin
  if (FCwd = '') or (Copy(Path, 1, 1) = '/') then
    Exit(Path);
  if FCwd = '/' then
    Result := '/' + Path
  else
    Result := FCwd + '/' + Path;
end;

function OneName(const Data: string): string;
var
  R: TSshReader;
begin
  R := SshKeys.NewSshReader(Data);
  if R.ReadUInt32 <> 1 then
    raise ESftpError.Create('one name was expected');
  Result := R.ReadString;
end;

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
  if not IsDir(Path) then
    raise EPyNotADirectoryError.CreateFmt(
      '[Errno 20] Not a directory: ''%s''', [Path]);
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
  R := SshKeys.NewSshReader(Call(FXP_OPENDIR, SshKeys.PutString(Full(Path)),
    FXP_HANDLE));
  Handle := R.ReadString;
  N := 0;
  try
    repeat
      try
        R := SshKeys.NewSshReader(Call(FXP_READDIR,
          SshKeys.PutString(Handle), FXP_NAME));
      except
        on E: EPyEOFError do
          Break;
      end;
      Count := R.ReadUInt32;
      I := 0;
      while I < Count do
      begin
        Name := R.ReadString;
        LongName := R.ReadString;
        Item := ReadAttributes(R);
        Item.FileName := Name;
        Item.LongName := LongName;
        if (Name <> '.') and (Name <> '..') then
        begin
          if N = Length(Result) then
            SetLength(Result, 2 * N + 16);
          Result[N] := Item;
          Inc(N);
        end;
        Inc(I);
      end;
    until False;
  finally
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

function TSftpClient.PathAttributes(Kind: Byte; const Path: string):
  TSftpAttributes;
var
  R: TSshReader;
begin
  R := SshKeys.NewSshReader(Call(Kind, SshKeys.PutString(Full(Path)),
    FXP_ATTRS));
  Result := ReadAttributes(R);
end;

function TSftpClient.Stat(const Path: string): TSftpAttributes;
begin
  Result := PathAttributes(FXP_STAT, Path);
end;

function TSftpClient.LStat(const Path: string): TSftpAttributes;
begin
  Result := PathAttributes(FXP_LSTAT, Path);
end;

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

{ attributes that only have a mode }
function ModeOnly(Mode: LongWord): string;
begin
  Result := SshKeys.PutUInt32(ATTR_MODE) + SshKeys.PutUInt32(Mode);
end;

procedure TSftpClient.MkDir(const Path: string; Mode: LongWord);
begin
  CallStatus(FXP_MKDIR, SshKeys.PutString(Full(Path)) + ModeOnly(Mode));
end;

procedure TSftpClient.MakeDirs(const Path: string; Mode: LongWord);
var
  I: Integer;
  Part: string;
begin
  for I := 1 to Length(Path) do
    if (I = Length(Path)) or ((Path[I] <> '/') and (Path[I + 1] = '/')) then
    begin
      Part := Copy(Path, 1, I);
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

procedure TSftpClient.PosixRename(const OldPath, NewPath: string);
begin
  CallStatus(FXP_EXTENDED, SshKeys.PutString('posix-rename@openssh.com') +
    SshKeys.PutString(Full(OldPath)) + SshKeys.PutString(Full(NewPath)));
end;

procedure TSftpClient.ChMod(const Path: string; Mode: LongWord);
begin
  CallStatus(FXP_SETSTAT, SshKeys.PutString(Full(Path)) + ModeOnly(Mode));
end;

procedure TSftpClient.ChOwn(const Path: string; Uid, Gid: LongWord);
begin
  CallStatus(FXP_SETSTAT, SshKeys.PutString(Full(Path)) +
    SshKeys.PutUInt32(ATTR_OWNER) + SshKeys.PutUInt32(Uid) +
    SshKeys.PutUInt32(Gid));
end;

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
  R := SshKeys.NewSshReader(Call(FXP_OPEN, SshKeys.PutString(Full(Path)) +
    SshKeys.PutUInt32(Flags) + SshKeys.PutUInt32(0), FXP_HANDLE));
  Result := TSftpFile.Create;
  Result.FClient := Self;
  Result.FHandle := R.ReadString;
  Result.FAppend := Flags and SFTP_APPEND <> 0;
end;

function TSftpClient.OpenMode(const Path: string; const Mode: string):
  TSftpFile;
var
  Flags: LongWord;
begin
  case StringReplace(Mode, 'b', '', []) of
    'r': Flags := SFTP_READ;
    'r+': Flags := SFTP_READ or SFTP_WRITE;
    'w': Flags := SFTP_WRITE or SFTP_CREATE or SFTP_TRUNCATE;
    'w+': Flags := SFTP_READ or SFTP_WRITE or SFTP_CREATE or SFTP_TRUNCATE;
    'a': Flags := SFTP_WRITE or SFTP_CREATE or SFTP_APPEND;
    'a+': Flags := SFTP_READ or SFTP_WRITE or SFTP_CREATE or SFTP_APPEND;
    'x': Flags := SFTP_WRITE or SFTP_CREATE or SFTP_EXCLUSIVE;
    'x+': Flags := SFTP_READ or SFTP_WRITE or SFTP_CREATE or SFTP_EXCLUSIVE;
  else
    raise EPyValueError.CreateFmt('invalid mode: ''%s''', [Mode]);
  end;
  Result := Open(Path, Flags);
end;

destructor TSftpFile.Destroy;
begin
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
  if FClosed then
    Exit;
  FClosed := True;
  FClient.CallStatus(FXP_CLOSE, SshKeys.PutString(FHandle));
end;

{ one answer, which may be shorter than asked for }
function TSftpFile.ReadSome(Count: SizeInt): string;
var
  R: TSshReader;
begin
  if Count > BLOCK then
    Count := BLOCK;
  try
    R := SshKeys.NewSshReader(FClient.Call(FXP_READ,
      SshKeys.PutString(FHandle) + SshKeys.PutUInt64(FPosition) +
      SshKeys.PutUInt32(Count), FXP_DATA));
  except
    on E: EPyEOFError do
      Exit('');
  end;
  Result := R.ReadString;
  if Length(Result) > Count then
    raise ESftpError.Create('the server sent more than was asked for');
  Inc(FPosition, Length(Result));
end;

function TSftpFile.Read(Count: SizeInt): string;
var
  Part: string;
begin
  Result := '';
  while Length(Result) < Count do
  begin
    Part := ReadSome(Count - Length(Result));
    if Part = '' then
      Exit;
    Result := Result + Part;
  end;
end;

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
    Part := Copy(Data, Done + 1, BLOCK);
    FClient.CallStatus(FXP_WRITE, SshKeys.PutString(FHandle) +
      SshKeys.PutUInt64(FPosition) + SshKeys.PutString(Part));
    Inc(Done, Length(Part));
    Inc(FPosition, Length(Part));
  end;
end;

function TSftpFile.Stat: TSftpAttributes;
var
  R: TSshReader;
begin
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

  procedure Ask(From: Int64; Size: Integer);
  begin
    I := (First + Count) mod Length(Parts);
    Parts[I].Offset := From;
    Parts[I].Size := Size;
    Parts[I].Id := SendRequest(FXP_READ, SshKeys.PutString(F.FHandle) +
      SshKeys.PutUInt64(From) + SshKeys.PutUInt32(Size));
    Inc(Count);
  end;

begin
  F := Open(RemotePath, SFTP_READ);
  try
    Total := F.Stat.Size;
    Parts := nil;
    SetLength(Parts, PIPELINE + 1);
    First := 0;
    Count := 0;
    Offset := 0;
    Done := 0;
    Ended := False;
    Error := '';
    repeat
      while (Count < PIPELINE) and not Ended and
        ((Offset < Total) or (Count = 0)) do
      begin
        Ask(Offset, BLOCK);
        Inc(Offset, BLOCK);
      end;
      if Count = 0 then
        Break;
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
        if Error = '' then
        begin
          Local.Position := P.Offset;
          Local.WriteBuffer(Data[1], Length(Data));
        end;
        Inc(Done, Length(Data));
        if Length(Data) < P.Size then
          Ask(P.Offset + Length(Data), P.Size - Length(Data));
        if Assigned(FProgress) then
          FProgress(Done, Total);
      end
      else if Kind = FXP_STATUS then
      begin
        Ended := True;
        try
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
    if Error <> '' then
      raise ESftpError.Create(Error);
  finally
    F.Free;
  end;
end;

function TSftpClient.PutFrom(Local: TStream; const RemotePath: string):
  Int64;
var
  F: TSftpFile;
  Ids: array of LongWord;
  First, Count: Integer;
  Part, Error: string;
  N, Offset, Total: Int64;

  procedure One;
  begin
    try
      Answer(Ids[First], FXP_STATUS);
    except
      on E: ESshClosed do
        raise;
      on E: Exception do
        if Error = '' then
          Error := E.Message;
    end;
    First := (First + 1) mod Length(Ids);
    Dec(Count);
  end;

begin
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
      N := Local.Read(Part[1], BLOCK);
      if N <= 0 then
        Break;
      SetLength(Part, N);
      if Count = Length(Ids) then
        One;
      Ids[(First + Count) mod Length(Ids)] := SendRequest(FXP_WRITE,
        SshKeys.PutString(F.FHandle) + SshKeys.PutUInt64(Offset) +
        SshKeys.PutString(Part));
      Inc(Count);
      Inc(Offset, N);
      if Assigned(FProgress) then
        FProgress(Offset, Total);
    until Error <> '';
    while Count > 0 do
      One;
    if Error <> '' then
      raise ESftpError.Create(Error);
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
  Size := Stat(RemotePath).Size;
  if Size <> Sent then
    raise EPyOSError.CreateFmt('size mismatch in put!  %d != %d',
      [Size, Sent]);
end;

{ a name that a server sends must not lead out of the local folder }
procedure CheckName(const Name: string);
begin
  if (Name = '') or (Name = '..') or (Pos('/', Name) > 0) or
    (Pos('\', Name) > 0) or (Pos(#0, Name) > 0)
    {$IFDEF WINDOWS} or (Pos(':', Name) > 0) {$ENDIF} then
    raise ESftpError.CreateFmt('the server sent a bad file name: ''%s''',
      [Name]);
end;

procedure TSftpClient.GetTree(const RemotePath, LocalPath: string);
var
  Items: TSftpAttributesArray;
  I: Integer;
  Here, There: string;
begin
  Items := ListDirAttr(RemotePath);
  if not ForceDirectories(LocalPath) then
    raise EPyOSError.CreateFmt('cannot make the folder ''%s''', [LocalPath]);
  for I := 0 to High(Items) do
  begin
    There := RemotePath + '/' + Items[I].FileName;
    if Items[I].Mode and MODE_KIND = MODE_LINK then
      Continue;
    CheckName(Items[I].FileName);
    Here := IncludeTrailingPathDelimiter(LocalPath) + Items[I].FileName;
    if Items[I].Mode and MODE_KIND = MODE_DIR then
      GetTree(There, Here)
    else if Items[I].Mode and MODE_KIND = MODE_FILE then
      Get(There, Here);
  end;
end;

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
  MakeDirs(RemotePath);
  Names := nil;
  Dirs := nil;
  {$PUSH}{$WARN SYMBOL_PLATFORM OFF}
  if FindFirst(IncludeTrailingPathDelimiter(LocalPath) + '*',
    faAnyFile or faSymLink, Found) = 0 then
  begin
    repeat
      if (Found.Name = '.') or (Found.Name = '..') or
        (Found.Attr and faSymLink <> 0) then
        Continue;
      SetLength(Names, Length(Names) + 1);
      SetLength(Dirs, Length(Names));
      Names[High(Names)] := Found.Name;
      Dirs[High(Dirs)] := Found.Attr and faDirectory <> 0;
    until FindNext(Found) <> 0;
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
