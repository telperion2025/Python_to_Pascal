program test_Email;

{ Console test runner for Email. Expected values from
  real CPython 3.12 email probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Email;

var
  PassCount, FailCount: Integer;
  M, M2, Built: TEmailMessage;
  Addrs: TEmailAddressArray;
  DT: TEmailDateTime;
  Parts, WalkArr: TEmailMessageArray;
  Raw, Raw2: string;
  OneAddr: TEmailAddressArray;
  Round: TEmailMessage;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

begin
  PassCount := 0;
  FailCount := 0;

  Raw :=
    'From: Alice <alice@example.com>' + #13#10 +
    'To: bob@example.org, carol@example.net' + #13#10 +
    'Subject: Hello =?utf-8?q?caf=C3=A9?=' + #13#10 +
    'Date: Mon, 01 Jan 2024 10:00:00 +0000' + #13#10 +
    'Message-ID: <abc123@example.com>' + #13#10 +
    #13#10 +
    'Body text here.' + #13#10;
  M := ParseEmail(Raw);
  CheckStr('Hello caf' + Chr(195) + Chr(169),
    M.GetSubject, 'subject decoded');
  Addrs := M.GetAddresses('From');
  Check(Length(Addrs) = 1, 'from count');
  CheckStr('Alice', Addrs[0].DisplayName, 'from display');
  CheckStr('alice', Addrs[0].Username, 'from username');
  CheckStr('example.com', Addrs[0].Domain, 'from domain');
  CheckStr('Alice <alice@example.com>',
    FormatAddress(Addrs[0]), 'from formatted');
  Addrs := M.GetAddresses('To');
  Check(Length(Addrs) = 2, 'to count');
  CheckStr('bob', Addrs[0].Username, 'to[0] user');
  CheckStr('example.net', Addrs[1].Domain, 'to[1] domain');
  CheckStr('', Addrs[0].DisplayName, 'to[0] no display');
  Check(M.GetDate(DT), 'date parses');
  CheckStr('Mon, 01 Jan 2024 10:00:00 +0000',
    FormatEmailDate(DT), 'date formatted');
  Check(EmailDateToUnix(DT) = 1704103200, 'date unix');
  CheckStr('<abc123@example.com>', M.GetMessageID, 'msgid');
  CheckStr('Body text here.' + #10, M.GetPayloadRaw,
    'payload raw');
  Check(not M.IsMultipart, 'not multipart');
  CheckStr('text/plain', M.GetContentType, 'default ctype');
  M.Free;

  Raw2 :=
    'From: a@b.c' + #13#10 +
    'MIME-Version: 1.0' + #13#10 +
    'Content-Type: multipart/mixed; boundary="BOUND"' +
    #13#10 +
    #13#10 +
    '--BOUND' + #13#10 +
    'Content-Type: text/plain; charset="utf-8"' + #13#10 +
    'Content-Transfer-Encoding: base64' + #13#10 +
    #13#10 +
    'aGVsbG8gd29ybGQ=' + #13#10 +
    '--BOUND' + #13#10 +
    'Content-Type: application/octet-stream' + #13#10 +
    'Content-Transfer-Encoding: base64' + #13#10 +
    'Content-Disposition: attachment; filename="x.bin"' +
    #13#10 +
    #13#10 +
    'AAEC' + #13#10 +
    '--BOUND--' + #13#10;
  M2 := ParseEmail(Raw2);
  Check(M2.IsMultipart, 'is multipart');
  Parts := M2.Parts;
  Check(Length(Parts) = 2, 'two parts');
  CheckStr('text/plain', Parts[0].GetContentType,
    'part0 ctype');
  CheckStr('application/octet-stream',
    Parts[1].GetContentType, 'part1 ctype');
  CheckStr('attachment', Parts[1].GetContentDisposition,
    'part1 disposition');
  CheckStr('x.bin', Parts[1].GetFilename, 'part1 filename');
  CheckStr('hello world', Parts[0].GetContentText,
    'part0 decoded text');
  Check(Length(Parts[1].GetContentBytes) = 3,
    'part1 decoded bytes len');
  Check(Parts[1].GetContentBytes[0] = 0, 'part1 byte0');
  Check(Parts[1].GetContentBytes[2] = 2, 'part1 byte2');
  WalkArr := M2.Walk;
  Check(Length(WalkArr) = 3, 'walk count');
  M2.Free;

  { building (CPython EmailMessage.set_content shape) }
  Built := TEmailMessage.Create;
  Built.SetHeader('From', 'me@example.com');
  SetLength(OneAddr, 1);
  OneAddr[0].DisplayName := 'Bob';
  OneAddr[0].Username := 'bob';
  OneAddr[0].Domain := 'example.org';
  Built.SetAddresses('To', OneAddr);
  Built.SetSubject('T' + Chr(195) + Chr(171) + 'st ' +
    Chr(207) + Chr(128));
  Built.SetContentText('H' + Chr(195) + Chr(169) +
    'llo w' + Chr(195) + Chr(182) + 'rld' + #10);
  CheckStr(
    'From: me@example.com' + #10 +
    'To: Bob <bob@example.org>' + #10 +
    'Subject: =?utf-8?q?T=C3=ABst_=CF=80?=' + #10 +
    'Content-Type: text/plain; charset="utf-8"' + #10 +
    'Content-Transfer-Encoding: base64' + #10 +
    'MIME-Version: 1.0' + #10 +
    #10 +
    'SMOpbGxvIHfDtnJsZAo=' + #10,
    Built.AsString, 'built message');
  Round := ParseEmail(Built.AsString);
  CheckStr('T' + Chr(195) + Chr(171) + 'st ' +
    Chr(207) + Chr(128), Round.GetSubject,
    'roundtrip subject');
  CheckStr('H' + Chr(195) + Chr(169) + 'llo w' +
    Chr(195) + Chr(182) + 'rld' + #10,
    Round.GetContentText, 'roundtrip content');
  Round.Free;
  Built.Free;

  { encoded-word decoding variants }
  CheckStr('café now',
    DecodeEncodedWords(
      '=?utf-8?q?caf=C3=A9?= now'),
    'q word with trailing text');
  CheckStr('café',
    DecodeEncodedWords('=?utf-8?b?Y2Fmw6k=?='),
    'b word');
  CheckStr('ab',
    DecodeEncodedWords(
      '=?utf-8?q?a?= =?utf-8?q?b?='),
    'adjacent words join');
  CheckStr('plain text',
    DecodeEncodedWords('plain text'),
    'plain passthrough');

  { quoted-printable decode via content }
  M := ParseEmail(
    'Content-Type: text/plain; charset=utf-8' + #13#10 +
    'Content-Transfer-Encoding: quoted-printable' +
    #13#10 + #13#10 +
    'caf=C3=A9 = soft=' + #13#10 + 'wrap' + #13#10);
  CheckStr('caf' + Chr(195) + Chr(169) + ' = softwrap' + #10,
    M.GetContentText, 'quoted-printable content');
  M.Free;

  { date with named zone and obsolete year }
  Check(ParseEmailDate(
    'Wed, 01 Jan 69 10:00:00 EST', DT) and
    (DT.Year = 1969) and (DT.TzOffsetMinutes = -300),
    'obsolete date EST');
  Check(ParseEmailDate(
    '01 Jan 2024 10:00:00 +0530', DT) and
    (DT.TzOffsetMinutes = 330), 'date +0530 no dow');
  Check(not ParseEmailDate('not a date', DT),
    'bad date rejected');

  { address quoting }
  OneAddr[0].DisplayName := 'Doe, John';
  CheckStr('"Doe, John" <bob@example.org>',
    FormatAddress(OneAddr[0]), 'address quoting');

  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
