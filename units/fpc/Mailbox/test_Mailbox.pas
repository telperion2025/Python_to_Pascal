program test_Mailbox;

{ Console test runner for Mailbox (mbox/MMDF subset).
  Goldens from real CPython 3.12 mailbox (probed
  2026-12-12). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Mailbox, Tempfile;

var
  Box: TMboxMailbox;
  Msg, Got: TMailboxMessage;
  Caught: Boolean;
  EMsg, EClass, Scratch, Path: string;
  K1, K2: Int64;
  KS: TInt64Array;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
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

function BytesText(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function ReadFileBytes(const Path: string): TByteArray;
var
  FS: TFileStream;
begin
  Result := nil;
  { share like CPython's open() on Windows: the mailbox may still hold
    the file open (Unix ignores share modes) }
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.Read(Result[0], FS.Size);
  finally
    FS.Free;
  end;
end;

procedure ExpectError(const What, ExpMsg: string);
begin
  Check(Caught, What + ' raises');
  CheckStr(ExpMsg, EMsg, What + ' msg');
end;

begin
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_mailbox_test';
  ForceDirectories(Scratch);
  Path := Scratch + '/test.mbox';
  DeleteFile(Path);

  Box := TMboxMailbox.CreateMbox(Path);
  Msg := TMailboxMessage.Create;
  Msg.AddHeader('Subject', 'First');
  Msg.AddHeader('From', 'alice@example.com');
  Msg.SetFrom('alice@example.com Mon Jan  1 00:00:00 2024');
  Msg.SetPayloadText('body one' + #10);
  K1 := Box.AddMessage(Msg);
  Msg.Free;
  Check(K1 = 0, 'k1 golden');

  Msg := TMailboxMessage.CreateFromBytes(TextBytes(
    'Subject: Second' + #10 + #10 + 'body two' + #10 +
    'From line in body' + #10));
  Msg.SetFrom('bob@example.com Tue Jan  2 00:00:00 2024');
  K2 := Box.AddMessage(Msg);
  Msg.Free;
  Check(K2 = 1, 'k2 golden');
  Check(Box.Count = 2, 'len golden');
  KS := Box.Keys;
  Check((Length(KS) = 2) and (KS[0] = 0) and (KS[1] = 1),
    'keys golden');
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024' + #10 +
    'Subject: First' + #10 +
    'From: alice@example.com' + #10 + #10 +
    'body one' + #10 + #10 +
    'From bob@example.com Tue Jan  2 00:00:00 2024' + #10 +
    'Subject: Second' + #10 + #10 +
    'body two' + #10 +
    '>From line in body' + #10 + #10,
    BytesText(ReadFileBytes(Path)), 'file bytes after adds golden');
  Got := Box.GetMessage(K1);
  CheckStr('First', Got.GetHeader('Subject'), 'get1 subject golden');
  CheckStr('alice@example.com Mon Jan  1 00:00:00 2024',
    Got.GetFrom, 'get1 from golden');
  CheckStr('body one' + #10, Got.GetPayloadText,
    'get1 payload golden');
  Got.Free;
  Got := Box.GetMessage(K2);
  CheckStr('body two' + #10 + '>From line in body' + #10,
    Got.GetPayloadText, 'get2 payload golden');
  Got.Free;
  CheckStr('Subject: First' + #10 +
    'From: alice@example.com' + #10 + #10 + 'body one' + #10,
    BytesText(Box.GetBytes(K1, False)), 'get_bytes golden');
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024' + #10 +
    'Subject: First' + #10 +
    'From: alice@example.com' + #10 + #10 + 'body one' + #10,
    BytesText(Box.GetBytes(K1, True)), 'get_bytes from golden');
  CheckStr('Subject: First' + #10 +
    'From: alice@example.com' + #10 + #10 + 'body one' + #10,
    Box.GetString(K1, False), 'get_string golden');
  Check(Box.Contains(K1) and not Box.Contains(99),
    'contains golden');
  Box.Flush;
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024' + #10 +
    'Subject: First' + #10 +
    'From: alice@example.com' + #10 + #10 +
    'body one' + #10 + #10 +
    'From bob@example.com Tue Jan  2 00:00:00 2024' + #10 +
    'Subject: Second' + #10 + #10 +
    'body two' + #10 +
    '>From line in body' + #10 + #10,
    BytesText(ReadFileBytes(Path)), 'file after flush golden');

  { flags (probed) }
  Got := Box.GetMessage(K1);
  Got.SetFlags('ROD');
  CheckStr('RO', Got.GetHeader('Status'), 'flags status golden');
  CheckStr('D', Got.GetHeader('X-Status'), 'flags xstatus golden');
  CheckStr('ROD', Got.GetFlags, 'flags combined golden');
  Got.AddFlag('F');
  CheckStr('DF', Got.GetHeader('X-Status'),
    'flags add F golden');
  Got.RemoveFlag('R');
  CheckStr('O', Got.GetHeader('Status'),
    'flags remove R golden');
  Box.SetItem(K1, Got);
  Got.Free;
  Box.Flush;
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024' + #10 +
    'Subject: First' + #10 +
    'From: alice@example.com' + #10 +
    'Status: O' + #10 +
    'X-Status: DF' + #10 + #10 +
    'body one' + #10 + #10 +
    'From bob@example.com Tue Jan  2 00:00:00 2024' + #10 +
    'Subject: Second' + #10 + #10 +
    'body two' + #10 +
    '>From line in body' + #10 + #10,
    BytesText(ReadFileBytes(Path)), 'file after setitem golden');

  Box.Remove(K2);
  KS := Box.Keys;
  Check((Length(KS) = 1) and (KS[0] = 0), 'keys after remove golden');
  Box.Flush;
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024' + #10 +
    'Subject: First' + #10 +
    'From: alice@example.com' + #10 +
    'Status: O' + #10 +
    'X-Status: DF' + #10 + #10 +
    'body one' + #10 + #10,
    BytesText(ReadFileBytes(Path)), 'file after remove golden');
  ResetCatch;
  try Box.Remove(99);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('EMailboxError', EClass, 'remove missing class golden');
  ExpectError('remove missing', 'No message with key: 99');
  Check(not Box.TryGetMessage(99, Got), 'tryget missing golden');
  Check(Box.PopItem(K1, Got), 'popitem golden');
  Check(K1 = 0, 'popitem key golden');
  Got.Free;
  Check(Box.Count = 0, 'empty after popitem golden');
  Box.Close;
  CheckStr('', BytesText(ReadFileBytes(Path)),
    'file after close empty golden');
  Box.Free;

  { raw bytes / text adds (probed) }
  Path := Scratch + '/raw.mbox';
  DeleteFile(Path);
  Box := TMboxMailbox.CreateMbox(Path);
  Check(Box.AddBytes(TextBytes(
    'From carol@example.com Wed Jan  3 00:00:00 2024' + #10 +
    'Subject: Raw' + #10 + #10 + 'hello' + #10)) = 0,
    'add raw bytes key golden');
  CheckStr('From carol@example.com Wed Jan  3 00:00:00 2024' + #10 +
    'Subject: Raw' + #10 + #10 + 'hello' + #10 + #10,
    BytesText(ReadFileBytes(Path)), 'raw file golden');
  Got := Box.GetMessage(0);
  CheckStr('carol@example.com Wed Jan  3 00:00:00 2024',
    Got.GetFrom, 'raw get_from golden');
  Got.Free;
  Check(Box.AddText('Subject: Str' + #10 + #10 + 'body' + #10) = 1,
    'add text key golden');
  ResetCatch;
  try Box.AddText('Subject: caf' + Chr($C3) + Chr($A9) + #10);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  ExpectError('add text nonascii',
    'String input must be ASCII-only; ' +
    'use bytes or a Message instead');
  Box.Close;
  Box.Free;

  { MMDF (probed) }
  Path := Scratch + '/test.mmdf';
  DeleteFile(Path);
  Box := TMboxMailbox.CreateMMDF(Path);
  Msg := TMailboxMessage.CreateFromBytes(TextBytes(
    'Subject: Mmdf' + #10 + #10 + 'body' + #10));
  Msg.SetFrom('dave@example.com Wed Jan  3 00:00:00 2024');
  Check(Box.AddMessage(Msg) = 0, 'mmdf add key golden');
  Msg.Free;
  CheckStr(#1#1#1#1 + #10 +
    'From dave@example.com Wed Jan  3 00:00:00 2024' + #10 +
    'Subject: Mmdf' + #10 + #10 + 'body' + #10 + #10 +
    #1#1#1#1 + #10,
    BytesText(ReadFileBytes(Path)), 'mmdf file golden');
  Got := Box.GetMessage(0);
  CheckStr('Mmdf', Got.GetHeader('Subject'), 'mmdf get golden');
  CheckStr('dave@example.com Wed Jan  3 00:00:00 2024',
    Got.GetFrom, 'mmdf get_from golden');
  Got.Free;
  Box.Remove(0);
  Box.Flush;
  CheckStr('', BytesText(ReadFileBytes(Path)),
    'mmdf after remove golden');
  Box.Close;
  Box.Free;

  { missing mailbox (probed) }
  ResetCatch;
  try Box := TMboxMailbox.CreateMbox(Scratch + '/nope.mbox', nil, False);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('ENoSuchMailboxError', EClass, 'nosuch class golden');

  { lock/unlock dotlock file (probed) }
  Path := Scratch + '/lock.mbox';
  DeleteFile(Path);
  DeleteFile(Path + '.lock');
  Box := TMboxMailbox.CreateMbox(Path);
  Box.Lock;
  Box.Lock;
  Check(FileExists(Path + '.lock'), 'lockfile exists golden');
  Box.Unlock;
  Check(not FileExists(Path + '.lock'), 'lockfile unlocked golden');
  Box.Close;
  Box.Free;

  { header operations }
  Msg := TMailboxMessage.CreateFromBytes(TextBytes(
    'Subject: folded' + #10 + #9 + 'continuation' + #10 +
    'X-Tag: one' + #10 +
    'X-Tag: two' + #10 + #10 + 'body' + #10));
  CheckStr('folded' + #10 + #9 + 'continuation',
    Msg.GetHeader('subject'), 'folded header golden');
  Check(Length(Msg.GetAllHeaders('x-tag')) = 2,
    'get all headers golden');
  Check(Msg.ReplaceHeader('X-Tag', 'replaced'),
    'replace header found golden');
  CheckStr('replaced', Msg.GetHeader('X-Tag'),
    'replace header value golden');
  Check(Length(Msg.GetAllHeaders('X-Tag')) = 1,
    'replace header dedup golden');
  Check(not Msg.ReplaceHeader('Missing', 'v'),
    'replace missing false golden');
  Msg.DelHeader('X-Tag');
  Check(not Msg.HasHeader('X-Tag'), 'del header golden');
  ResetCatch;
  try Msg.DelHeader('X-Tag');
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  Check(Caught, 'del missing raises golden');
  Msg.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
