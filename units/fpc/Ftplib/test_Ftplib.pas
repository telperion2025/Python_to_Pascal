program test_Ftplib;

{ Console test runner for Ftplib. The steps in ftplib_goldens.inc talk to
  the scripted server of ServerKit, as src/ftplib_goldens.py did in real
  CPython 3.12. The numbered cases over a TStream are from CPython 3.12
  too, probed 2026-12-13.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, PyTypes, PyErrors,
  PyIO, SocketX, Ssl, StringX, TestKit, ServerKit, Ftplib;

{$I ftplib_goldens.inc}

var Total, Bad, CaseNo, I, NN: Integer;
var Acc, Summ: string;
var Ftp: TFTPClient;
var Ctrl: TStringStream;
var SentStream: TStringStream;
function HexOf(const B: TByteArray): string;
const H: string = '0123456789abcdef';
var J: Integer;
begin
  Result := '';
  for J := 0 to High(B) do
    Result := Result + H[(B[J] shr 4) + 1] + H[(B[J] and 15) + 1];
end;
function StrBytesOf(const S: string): TByteArray;
var J: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for J := 1 to System.Length(S) do Result[J-1] := Byte(S[J]);
end;
function ErrCat(E: Exception): string;
begin
  if E is EFtpErrorReply then Result := 'error_reply ' + E.Message
  else if E is EFtpErrorTemp then Result := 'error_temp ' + E.Message
  else if E is EFtpErrorPerm then Result := 'error_perm ' + E.Message
  else if E is EFtpErrorProto then Result := 'error_proto ' + E.Message
  else if E is EPyEOFError then Result := 'EOFError ' + E.Message
  else if E is EPyValueError then Result := 'ValueError ' + E.Message
  else if E is EFtpError then Result := 'Error ' + E.Message
  else Result := 'Other ' + E.ClassName + ' ' + E.Message;
end;
procedure Chk(const Got, Exp: string);
begin Inc(Total);
  if Got <> Exp then begin Inc(Bad); WriteLn('MISMATCH case=', CaseNo, #10, ' exp=[', Exp, ']', #10, ' got=[', Got, ']'); end;
end;
procedure AddLog(const S: string);
begin
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
type
  TRecStream = class(TStream)
  private
    FIn: TStringStream;
    FOut: TStringStream;
  public
    constructor Create(AIn, AOut: TStringStream);
    function Read(var Buffer; Count: LongInt): LongInt; override;
    function Write(const Buffer; Count: LongInt): LongInt; override;
    function Seek(const Offset: Int64; Origin: TSeekOrigin): Int64; override;
  end;
constructor TRecStream.Create(AIn, AOut: TStringStream);
begin
  inherited Create;
  FIn := AIn;
  FOut := AOut;
end;
function TRecStream.Read(var Buffer; Count: LongInt): LongInt;
begin
  Result := FIn.Read(Buffer, Count);
end;
function TRecStream.Write(const Buffer; Count: LongInt): LongInt;
begin
  Result := FOut.Write(Buffer, Count);
end;
function TRecStream.Seek(const Offset: Int64; Origin: TSeekOrigin): Int64;
begin
  Result := FIn.Seek(Offset, Origin);
end;
type
  TCollectData = class
  public
    Data: TByteArray;
    procedure OnData(const D: TByteArray);
  end;
procedure TCollectData.OnData(const D: TByteArray);
begin
  SetLength(Data, System.Length(Data) + System.Length(D));
  if System.Length(D) > 0 then
    Move(D[0], Data[System.Length(Data) - System.Length(D)], System.Length(D));
end;
type
  TCollectLines = class
  public
    Lines: TStringArray;
    procedure OnLine(const L: string);
  end;
procedure TCollectLines.OnLine(const L: string);
begin
  SetLength(Lines, System.Length(Lines) + 1);
  Lines[High(Lines)] := L;
end;
type
  TFakeConnector = class(TFTPDataConnector)
  public
    CannedData: string;
    LastPassiveHost: string;
    LastPassivePort: Integer;
    LastDataStream: TStringStream;
    LastWritten: TStringStream;
    constructor Create(const AData: string);
    function ConnectPassive(const AHost: string; APort: Integer): TStream; override;
    function BeginActive(Client: TFTPClient): TStream; override;
    function AcceptActive(ListenStream: TStream): TStream; override;
  end;
constructor TFakeConnector.Create(const AData: string);
begin
  inherited Create;
  CannedData := AData;
  LastPassiveHost := '';
  LastPassivePort := 0;
  LastDataStream := nil;
end;
function TFakeConnector.ConnectPassive(const AHost: string; APort: Integer): TStream;
begin
  LastPassiveHost := AHost;
  LastPassivePort := APort;
  LastWritten := TStringStream.Create('');
  LastDataStream := TStringStream.Create(CannedData);
  Result := TRecStream.Create(LastDataStream, LastWritten);
end;
function TFakeConnector.BeginActive(Client: TFTPClient): TStream;
begin
  Client.SendPort('127.0.0.1', 1234);
  Result := TStringStream.Create('');
end;
function TFakeConnector.AcceptActive(ListenStream: TStream): TStream;
begin
  LastWritten := TStringStream.Create('');
  LastDataStream := TStringStream.Create(CannedData);
  Result := TRecStream.Create(LastDataStream, LastWritten);
end;
var Conn: TFakeConnector;
var CollD: TCollectData;
var CollL: TCollectLines;
function ConnAddrLog: string;
begin
  if Conn.LastPassivePort > 0 then
    Result := '[(' + Chr(39) + Conn.LastPassiveHost + Chr(39) + ', ' + IntToStr(Conn.LastPassivePort) + ')]'
  else
    Result := '[]';
end;
procedure StartCase(const ControlText, DataText: string;
  Active, Af6: Boolean);
begin
  Conn := TFakeConnector.Create(DataText);
  SentStream := TStringStream.Create('');
  Ctrl := TStringStream.Create(ControlText);
  Ftp := TFTPClient.Create(TRecStream.Create(Ctrl, SentStream),
    'example.com', Conn);
  Ftp.PeerHost := '127.0.0.1';
  if Active then
    Ftp.SetPasv(False);
  if Af6 then
    Ftp.AddressFamily := 10;
end;

var LinesArr: TStringArray;
var MlsdRes: TFTPMlsdArray;
var NN64: Int64;
function JoinSortedPairs(const P: TStringArray): string;
var A: TStringArray; I, J: Integer; Tmp: string;
begin
  A := System.Copy(P);
  for I := 1 to High(A) do
  begin
    Tmp := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > Tmp) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := Tmp;
  end;
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Copy(A[I], 1, Pos('=', A[I]) - 1)) + ', ' + PythonReprStr(Copy(A[I], Pos('=', A[I]) + 1, System.Length(A[I]))) + ')';
  end;
end;

procedure EndCase;
begin
  Ftp.Close;
  Ftp.Free;
  Ftp := nil;
  if Conn.LastDataStream <> nil then
  begin
    AddLog('datasent ' + HexOf(StrBytesOf(Conn.LastWritten.DataString)));
    Conn.LastDataStream.Free;
    Conn.LastDataStream := nil;
    Conn.LastWritten.Free;
  end
  else
    AddLog('datasent ');
  AddLog('connaddrs ' + ConnAddrLog);
  AddLog('sent ' + HexOf(StrBytesOf(SentStream.DataString)));
  Ctrl.Free;
  SentStream.Free;
  Conn.Free;
end;


function ReprStrList(const L: TStringArray): string;
var J: Integer;
begin
  Result := '[';
  for J := 0 to High(L) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(L[J]);
  end;
  Result := Result + ']';
end;
function MlsdRepr(const Entries: TFTPMlsdArray): string;
var I, J: Integer; Pairs: TStringArray;
begin
  Result := '[';
  for I := 0 to High(Entries) do
  begin
    if I > 0 then Result := Result + ', ';
    Pairs := nil;
    for J := 0 to High(Entries[I].FactKeys) do
    begin
      SetLength(Pairs, System.Length(Pairs) + 1);
      Pairs[High(Pairs)] := Entries[I].FactKeys[J] + '=' + Entries[I].FactValues[J];
    end;
    { sort pairs like Python sorted(dict.items()) on keys }
    Result := Result + '(' + PythonReprStr(Entries[I].Name) + ', [' +
      JoinSortedPairs(Pairs) + '])';
  end;
  Result := Result + ']';
end;

procedure Chunk0;
begin
  Inc(CaseNo);
  Acc := '';
  try StartCase('220 Welcome' + Chr(13) + '' + Chr(10) + '331 Password required' + Chr(13) + '' + Chr(10) + '230 Logged in' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('welcome ' + PythonReprStr(Ftp.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('login ' + PythonReprStr(Ftp.Login('bob', 'secret', '')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'welcome ''220 Welcome''' + Chr(10) + 'login ''230 Logged in''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5553455220626f620d0a50415353207365637265740d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('331 Password required' + Chr(13) + '' + Chr(10) + '230 Logged in' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('login ' + PythonReprStr(Ftp.Login('', '', '')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'login ''230 Logged in''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5553455220616e6f6e796d6f75730d0a5041535320616e6f6e796d6f7573400d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('331 Password required' + Chr(13) + '' + Chr(10) + '332 Need account' + Chr(13) + '' + Chr(10) + '230 OK' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('login ' + PythonReprStr(Ftp.Login('bob', 'pw', 'acct1')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'login ''230 OK''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5553455220626f620d0a504153532070770d0a414343542061636374310d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('257 "/home/""quoted"" dir" is the current directory' + Chr(13) + '' + Chr(10) + '257 "/new dir" created' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('pwd ' + PythonReprStr(Ftp.Pwd));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('mkd ' + PythonReprStr(Ftp.Mkd('new dir')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'pwd ''/home/"quoted" dir''' + Chr(10) + 'mkd ''/new dir''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5057440d0a4d4b44206e6577206469720d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 TYPE is now ASCII' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '150 Opening binary mode data connection for x.txt (11 bytes)' + Chr(13) + '' + Chr(10) + '226 Transfer complete' + Chr(13) + '' + Chr(10) + '', 'hello world', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    CollD := TCollectData.Create;
    Summ := Ftp.RetrBinary('RETR x.txt', @CollD.OnData);
    AddLog('retrbinary resp=' + PythonReprStr(Summ) + ' data=' + HexOf(CollD.Data));
    CollD.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'retrbinary resp=''226 Transfer complete'' data=68656c6c6f20776f726c64' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520490d0a504153560d0a5245545220782e7478740d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 TYPE is now ASCII' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '350 REST OK' + Chr(13) + '' + Chr(10) + '550 Failed to open file' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    CollD := TCollectData.Create;
    Summ := Ftp.RetrBinary('RETR x.txt', @CollD.OnData);
    AddLog('retrbinary resp=' + PythonReprStr(Summ) + ' data=' + HexOf(CollD.Data));
    CollD.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'ERR error_reply 350 REST OK' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520490d0a504153560d0a5245545220782e7478740d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to A' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '150 Here comes the directory listing' + Chr(13) + '' + Chr(10) + '226 Directory send OK' + Chr(13) + '' + Chr(10) + '', 'file1.txt' + Chr(13) + '' + Chr(10) + 'file2.txt' + Chr(13) + '' + Chr(10) + '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    CollL := TCollectLines.Create;
    Summ := Ftp.RetrLines('LIST', @CollL.OnLine);
    AddLog('retrlines resp=' + PythonReprStr(Summ) + ' lines=' + ReprStrList(CollL.Lines));
    CollL.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'retrlines resp=''226 Directory send OK'' lines=[''file1.txt'', ''file2.txt'']' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520410d0a504153560d0a4c4953540d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to A' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '150 Ok to send data' + Chr(13) + '' + Chr(10) + '226 Transfer complete' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Summ := Ftp.StorLines('STOR up.txt', ['alpha','beta' + Chr(13) + '' + Chr(10) + '','gamma' + Chr(10) + '','delta']);
    AddLog('storlines resp=' + PythonReprStr(Summ) + ' sent=' + HexOf(StrBytesOf(Conn.LastWritten.DataString)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'storlines resp=''226 Transfer complete'' sent=616c7068610d0a626574610d0a67616d6d610d0a64656c74610d0a' + Chr(10) + 'datasent 616c7068610d0a626574610d0a67616d6d610d0a64656c74610d0a' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520410d0a504153560d0a53544f522075702e7478740d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to I' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '150 Ok to send data' + Chr(13) + '' + Chr(10) + '226 Transfer complete' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Summ := Ftp.StorBinary('STOR blob.bin', StrBytesOf('' + Chr(0) + '' + Chr(1) + '' + Chr(2) + '' + Chr(3) + '' + Chr(4) + '' + Chr(5) + '' + Chr(6) + '' + Chr(7) + '' + Chr(8) + '' + Chr(9) + '' + Chr(10) + '' + Chr(11) + '' + Chr(12) + '' + Chr(13) + '' + Chr(14) + '' + Chr(15) + '' + Chr(16) + '' + Chr(17) + '' + Chr(18) + '' + Chr(19) + '' + Chr(20) + '' + Chr(21) + '' + Chr(22) + '' + Chr(23) + '' + Chr(24) + '' + Chr(25) + '' + Chr(26) + '' + Chr(27) + '' + Chr(28) + '' + Chr(29) + '' + Chr(30) + '' + Chr(31) + ' !"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[' + Chr(92) + ']^_`abcdefghijklmnopqrstuvwxyz{|}~' + Chr(127) + '' + Chr(128) + '' + Chr(129) + '' + Chr(130) + '' + Chr(131) + '' + Chr(132) + '' + Chr(133) + '' + Chr(134) + '' + Chr(135) + '' + Chr(136) + '' + Chr(137) + '' + Chr(138) + '' + Chr(139) + '' + Chr(140) + '' + Chr(141) + '' + Chr(142) + '' + Chr(143) + '' + Chr(144) + '' + Chr(145) + '' + Chr(146) + '' + Chr(147) + '' + Chr(148) + '' + Chr(149) + '' + Chr(150) + '' + Chr(151) + '' + Chr(152) + '' + Chr(153) + '' + Chr(154) + '' + Chr(155) + '' + Chr(156) + '' + Chr(157) + '' + Chr(158) + '' + Chr(159) + '' + Chr(160) + '' + Chr(161) + '' + Chr(162) + '' + Chr(163) + '' + Chr(164) + '' + Chr(165) + '' + Chr(166) + '' + Chr(167) + '' + Chr(168) + '' + Chr(169) + '' + Chr(170) + '' + Chr(171) + '' + Chr(172) + '' + Chr(173) + '' + Chr(174) + '' + Chr(175) + '' + Chr(176) + '' + Chr(177) + '' + Chr(178) + '' + Chr(179) + '' + Chr(180) + '' + Chr(181) + '' + Chr(182) + '' + Chr(183) + '' + Chr(184) + '' + Chr(185) + '' + Chr(186) + '' + Chr(187) + '' + Chr(188) + '' + Chr(189) + '' + Chr(190) + '' + Chr(191) + '' + Chr(192) + '' + Chr(193) + '' + Chr(194) + '' + Chr(195) + '' + Chr(196) + '' + Chr(197) + '' + Chr(198) + '' + Chr(199) + '' + Chr(200) + '' + Chr(201) + '' + Chr(202) + '' + Chr(203) + '' + Chr(204) + '' + Chr(205) + '' + Chr(206) + '' + Chr(207) + '' + Chr(208) + '' + Chr(209) + '' + Chr(210) + '' + Chr(211) + '' + Chr(212) + '' + Chr(213) + '' + Chr(214) + '' + Chr(215) + '' + Chr(216) + '' + Chr(217) + '' + Chr(218) + '' + Chr(219) + '' + Chr(220) + '' + Chr(221) + '' + Chr(222) + '' + Chr(223) + '' + Chr(224) + '' + Chr(225) + '' + Chr(226) + '' + Chr(227) + '' + Chr(228) + '' + Chr(229) + '' + Chr(230) + '' + Chr(231) + '' + Chr(232) + '' + Chr(233) + '' + Chr(234) + '' + Chr(235) + '' + Chr(236) + '' + Chr(237) + '' + Chr(238) + '' + Chr(239) + '' + Chr(240) + '' + Chr(241) + '' + Chr(242) + '' + Chr(243) + '' + Chr(244) + '' + Chr(245) + '' + Chr(246) + '' + Chr(247) + '' + Chr(248) + '' + Chr(249) + '' + Chr(250) + '' + Chr(251) + '' + Chr(252) + '' + Chr(253) + '' + Chr(254) + '' + Chr(255) + ''));
    AddLog('storbinary resp=' + PythonReprStr(Summ) + ' sent=' + HexOf(StrBytesOf(Conn.LastWritten.DataString)));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'storbinary resp=''226 Transfer complete'' sent=000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff' + Chr(10) + 'datasent 000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520490d0a504153560d0a53544f5220626c6f622e62696e0d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to A' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '150 Ok' + Chr(13) + '' + Chr(10) + '226 Done' + Chr(13) + '' + Chr(10) + '', 'a.txt' + Chr(13) + '' + Chr(10) + 'b.txt' + Chr(13) + '' + Chr(10) + '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    LinesArr := Ftp.Nlst([]);
    AddLog('nlst ' + ReprStrList(LinesArr));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'nlst [''a.txt'', ''b.txt'']' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520410d0a504153560d0a4e4c53540d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to A' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (127,0,0,1,4,210)' + Chr(13) + '' + Chr(10) + '150 Ok' + Chr(13) + '' + Chr(10) + '226 Done' + Chr(13) + '' + Chr(10) + '', ' modify=20240101;size=42;type=file; name with spaces.txt' + Chr(13) + '' + Chr(10) + 'type=dir;perm=adfr; subdir' + Chr(13) + '' + Chr(10) + '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    MlsdRes := Ftp.Mlsd('', ['type','size','perm','modify']);
    AddLog('mlsd ' + MlsdRepr(MlsdRes));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'ERR error_reply 150 Ok' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 4f505453204d4c535420747970653b73697a653b7065726d3b6d6f646966793b0d0a5459504520410d0a504153560d0a');
end;

procedure Chunk1;
begin
  Inc(CaseNo);
  Acc := '';
  try StartCase('213 12345' + Chr(13) + '' + Chr(10) + '550 No such file' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    if Ftp.Size('f.txt', NN64) then AddLog('size ' + IntToStr(NN64)) else AddLog('size None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    if Ftp.Size('gone.txt', NN64) then AddLog('size ' + IntToStr(NN64)) else AddLog('size None');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'size 12345' + Chr(10) + 'ERR error_perm 550 No such file' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 53495a4520662e7478740d0a53495a4520676f6e652e7478740d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('350 Ready for RNFR' + Chr(13) + '' + Chr(10) + '250 RNTO successful' + Chr(13) + '' + Chr(10) + '200 DELE ok' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('rename ' + PythonReprStr(Ftp.Rename('old.txt', 'new.txt')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('delete ' + PythonReprStr(Ftp.Delete('new.txt')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'rename ''250 RNTO successful''' + Chr(10) + 'delete ''200 DELE ok''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 524e4652206f6c642e7478740d0a524e544f206e65772e7478740d0a44454c45206e65772e7478740d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('500 CDUP not understood' + Chr(13) + '' + Chr(10) + '250 CWD successful' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('cwd ' + PythonReprStr(Ftp.Cwd('..')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'cwd ''250 CWD successful''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 434455500d0a435744202e2e0d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('421 Service not available' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('login ' + PythonReprStr(Ftp.Login('bob', 'pw', '')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'ERR error_temp 421 Service not available' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5553455220626f620d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('230-multiline welcome' + Chr(13) + '' + Chr(10) + '230 second line' + Chr(13) + '' + Chr(10) + '331 Password' + Chr(13) + '' + Chr(10) + '230 Logged in' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('welcome ' + PythonReprStr(Ftp.ConnectWelcome));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('login ' + PythonReprStr(Ftp.Login('u', 'p', '')));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'welcome ''230-multiline welcome' + Chr(92) + 'n230 second line''' + Chr(10) + 'login ''230 Logged in''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5553455220750d0a5041535320700d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('221 Goodbye' + Chr(13) + '' + Chr(10) + '', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    AddLog('quit ' + PythonReprStr(Ftp.Quit));
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'quit ''221 Goodbye''' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 515549540d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to I' + Chr(13) + '' + Chr(10) + '200 PORT command successful' + Chr(13) + '' + Chr(10) + '150 Ok' + Chr(13) + '' + Chr(10) + '226 Done' + Chr(13) + '' + Chr(10) + '', 'active-data', True, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    CollD := TCollectData.Create;
    Summ := Ftp.RetrBinary('RETR a.bin', @CollD.OnData);
    AddLog('retrbinary resp=' + PythonReprStr(Summ) + ' data=' + HexOf(CollD.Data));
    CollD.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'retrbinary resp=''226 Done'' data=6163746976652d64617461' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent 5459504520490d0a504f5254203132372c302c302c312c342c3231300d0a5245545220612e62696e0d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to I' + Chr(13) + '' + Chr(10) + '229 Entering Extended Passive Mode (|||1234|)' + Chr(13) + '' + Chr(10) + '150 Ok' + Chr(13) + '' + Chr(10) + '226 Done' + Chr(13) + '' + Chr(10) + '', 'epsv-data', False, True);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    CollD := TCollectData.Create;
    Summ := Ftp.RetrBinary('RETR e.bin', @CollD.OnData);
    AddLog('retrbinary resp=' + PythonReprStr(Summ) + ' data=' + HexOf(CollD.Data));
    CollD.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'retrbinary resp=''226 Done'' data=657073762d64617461' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520490d0a455053560d0a5245545220652e62696e0d0a');
  Inc(CaseNo);
  Acc := '';
  try StartCase('', '', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    Ftp.PutLine('bad' + Chr(10) + 'line');
    AddLog('putline ok');
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'ERR ValueError an illegal newline character should not be contained' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs []' + Chr(10) + 'sent ');
  Inc(CaseNo);
  Acc := '';
  try StartCase('200 Type set to I' + Chr(13) + '' + Chr(10) + '227 Entering Passive Mode (10,0,0,9,4,210)' + Chr(13) + '' + Chr(10) + '150 Ok' + Chr(13) + '' + Chr(10) + '226 Done' + Chr(13) + '' + Chr(10) + '', 'zz', False, False);
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  try
    CollD := TCollectData.Create;
    Summ := Ftp.RetrBinary('RETR z', @CollD.OnData);
    AddLog('retrbinary resp=' + PythonReprStr(Summ) + ' data=' + HexOf(CollD.Data));
    CollD.Free;
  except on E: Exception do AddLog('ERR ' + ErrCat(E));
  end;
  EndCase;
  Chk(Acc, 'retrbinary resp=''226 Done'' data=7a7a' + Chr(10) + 'datasent ' + Chr(10) + 'connaddrs [(''127.0.0.1'', 1234)]' + Chr(10) + 'sent 5459504520490d0a504153560d0a52455452207a0d0a');
end;

type
  { what the callbacks get }
  TGot = class
    Blocks, Lines: TStringArray;
    Largest: Integer;
    procedure Print(const Line: string);
    procedure AddBlock(const Data: TByteArray);
    procedure AddLine(const Line: string);
    procedure Clear;
  end;

var
  Client: TFTPClient;
  Heard: TGot;
  Checking, Strict: TSSLContext;

{ the port in the answer to PASV, when the debug output shows it }
function HidePort(const S: string): string;
var
  P, Q: Integer;
begin
  Result := S;
  P := Pos('127,0,0,1,', Result);
  if P = 0 then
    Exit;
  Q := P;
  while (Q <= Length(Result)) and (Result[Q] in ['0'..'9', ',']) do
    Inc(Q);
  if Copy(Result, Q, 1) = ')' then
    Result := Copy(Result, 1, P - 1) + '<address>' + Copy(Result, Q, MaxInt);
end;

function StrOf(const Data: TByteArray): RawByteString;
begin
  Result := '';
  SetString(Result, PAnsiChar(Data), Length(Data));
end;

procedure TGot.Print(const Line: string);
begin
  KitPrint(HidePort(Line));
end;

procedure TGot.AddBlock(const Data: TByteArray);
begin
  SetLength(Blocks, Length(Blocks) + 1);
  Blocks[High(Blocks)] := StrOf(Data);
  if Length(Data) > Largest then
    Largest := Length(Data);
end;

procedure TGot.AddLine(const Line: string);
begin
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := Line;
end;

procedure TGot.Clear;
begin
  Blocks := nil;
  Lines := nil;
  Largest := 0;
end;

function ContextOf(const Kind: string): TSSLContext;
begin
  case Kind of
    'check': Result := Checking;
    'strict': Result := Strict;
  else
    Result := nil;
  end;
end;

function AddressText(const Host: string; Port: Integer): string;
begin
  Result := Format('(%s, %d)', [PythonReprStr(Host), Port]);
end;

{ the dictionaries in their order }
function FactsText(const Entries: TFTPMlsdArray): string;
var
  I, J: Integer;
begin
  Result := '[';
  for I := 0 to High(Entries) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '(' + PythonReprStr(Entries[I].Name) + ', {';
    for J := 0 to High(Entries[I].FactKeys) do
    begin
      if J > 0 then
        Result := Result + ', ';
      Result := Result + PythonReprStr(Entries[I].FactKeys[J]) + ': ' +
        PythonReprStr(Entries[I].FactValues[J]);
    end;
    Result := Result + '})';
  end;
  Result := Result + ']';
end;

procedure DropClient;
var
  Was: TFTPClient;
begin
  Was := Client;
  Client := nil;
  try
    if Was <> nil then
      Was.Close;
  finally
    Was.Free;
  end;
end;

procedure UseClient(NewClient: TFTPClient);
begin
  Client := NewClient;
  Client.OnDebug := @Heard.Print;
end;

{ what makes a client, and the functions of the unit; False if Verb is
  something else }
function HandleNew(const Verb: string; const A: TStringArray;
  out Answer: string): Boolean;
var
  Host: string;
  Port: Integer;
  Size: Int64;
begin
  Result := True;
  Answer := '';
  case Verb of
    '':
      DropClient;
    'connect', 'connecttls':
      begin
        DropClient;
        if Verb = 'connect' then
          UseClient(TFTPClient.Create)
        else
          UseClient(TFTPTLSClient.Create('', '', '', '',
            ContextOf(KitArg(A, 2))));
        Client.Connect(KitArg(A, 0, '127.0.0.1'), KitPort,
          StrToFloat(KitArg(A, 1, '20')));
        Answer := Client.GetWelcome;
      end;
    'new':
      begin
        DropClient;
        if KitArg(A, 0) = 'tls' then
          UseClient(TFTPTLSClient.Create('', '', '', '', nil,
            StrToFloat(KitArg(A, 1, '20'))))
        else
          UseClient(TFTPClient.Create('', '', '', '',
            StrToFloat(KitArg(A, 1, '20')), KitArg(A, 2, 'utf-8')));
        Answer := 'None';
      end;
    'open', 'opentls':
      begin
        DropClient;
        TFTPClient.DefaultPort := KitPort;
        try
          if Verb = 'open' then
            UseClient(TFTPClient.Create('127.0.0.1', KitArg(A, 0),
              KitArg(A, 1), KitArg(A, 2), 20))
          else
            UseClient(TFTPTLSClient.Create('127.0.0.1', KitArg(A, 0),
              KitArg(A, 1), KitArg(A, 2), nil, 20));
        finally
          TFTPClient.DefaultPort := FTP_PORT;
        end;
        Answer := Client.LastResp;
      end;
    'copy':
      begin
        FtpCopy(Client, A[0], Client, KitArg(A, 1), KitArg(A, 2, 'I'));
        Answer := 'None';
      end;
    'parse150':
      if FtpParse150(KitArg(A, 0), Size) then
        Answer := IntToStr(Size)
      else
        Answer := 'None';
    'parse227':
      begin
        FtpParse227(KitArg(A, 0), Host, Port);
        Answer := AddressText(Host, Port);
      end;
    'parse229':
      begin
        FtpParse229(A[0], 'peer', Host, Port);
        Answer := AddressText(Host, Port);
      end;
    'parse257':
      Answer := FtpParse257(KitArg(A, 0));
  else
    Result := False;
  end;
end;

{ the transfers }
function HandleData(const Verb: string; const A: TStringArray;
  out Answer: string): Boolean;
var
  Host: string;
  Port: Integer;
  Size: Int64;
  Known: Boolean;
  Conn: TPySocket;
  Fp: TBytesIO;
  Block: TByteArray;
  Data: RawByteString;
begin
  Result := True;
  Answer := '';
  Heard.Clear;
  case Verb of
    'makepasv':
      begin
        Client.MakePasv(Host, Port);
        Answer := AddressText(Host, Port);
      end;
    'ntransfer':
      begin
        Conn := Client.NTransferCmd(A[0], KitArg(A, 1), Length(A) > 1, Size,
          Known);
        Data := '';
        repeat
          Block := Conn.Recv(8192);
          Data := Data + StrOf(Block);
        until Block = nil;
        Conn.Free;
        Answer := 'None ';
        if Known then
          Answer := IntToStr(Size) + ' ';
        Answer := Answer + PythonReprBytes(Data);
      end;
    'retrbinary':
      begin
        Port := StrToInt(KitArg(A, 1, '8192'));
        Answer := Client.RetrBinary(A[0], @Heard.AddBlock, Port,
          KitArg(A, 2), Length(A) > 2);
        Data := '';
        for Host in Heard.Blocks do
          Data := Data + Host;
        Answer := Format('%s %d %s', [Answer, Ord(Heard.Largest <= Port),
          PythonReprBytes(Data)]);
      end;
    'retrlines', 'printlines':
      begin
        { printlines calls print() in Python, which nothing catches here }
        Answer := Client.RetrLines(A[0], @Heard.AddLine);
        if Verb = 'retrlines' then
          Answer := Answer + ' ' + KitStrList(Heard.Lines)
        else
          for Host in Heard.Lines do
            KitPrint(Host);
      end;
    'storbinary':
      begin
        Answer := Client.StorBinary(A[0], StrBytesOf(KitArg(A, 1)),
          StrToInt(KitArg(A, 2, '8192')), @Heard.AddBlock, KitArg(A, 3),
          Length(A) > 3);
        Answer := Answer + ' ' + KitBytesList(Heard.Blocks);
      end;
    'storlines':
      begin
        Fp := TBytesIO.Create(StrBytesOf(A[1]));
        try
          Answer := Client.StorLines(A[0], Fp, @Heard.AddBlock);
        finally
          Fp.Free;
        end;
        Answer := Answer + ' ' + KitBytesList(Heard.Blocks);
      end;
    'storlist':
      Answer := Client.StorLines(A[0], Copy(A, 1, MaxInt));
    'nlst':
      if A = nil then
        Answer := KitStrList(Client.Nlst)
      else
        Answer := KitStrList(Client.Nlst(A));
    'dir':
      begin
        Client.Dir(A, @Heard.AddLine);
        Answer := KitStrList(Heard.Lines);
      end;
    'mlsd':
      Answer := FactsText(Client.Mlsd(KitArg(A, 0), Copy(A, 1, MaxInt)));
  else
    Result := False;
  end;
end;

function Handle(const Verb: string; const A: TStringArray): string;
var
  Size: Int64;
begin
  if HandleNew(Verb, A, Result) or HandleData(Verb, A, Result) then
    Exit;
  Result := 'None';
  case Verb of
    'dial':
      begin
        Client.Connect('127.0.0.1', KitPort);
        Result := Client.GetWelcome;
      end;
    'dialfrom':
      begin
        Client.Connect('127.0.0.1', KitPort, FtpTimeoutKeep,
          InetAddr('127.0.0.1', 0));
        Result := AddrRepr(Client.SourceAddress);
      end;
    'debug': Client.SetDebuglevel(StrToInt(A[0]));
    'pasv': Client.SetPasv(A[0] = '1');
    'trust': Client.TrustPasvIPv4 := True;
    'maxline': Client.MaxLine := StrToInt(A[0]);
    'family':
      if A[0] = '6' then
        Client.AddressFamily := AF_INET6
      else
        Client.AddressFamily := 99;
    'close', 'exit':
      begin
        if Verb = 'close' then
          Client.Close
        else
          Client.CloseWithQuit;
        if Client.Sock <> nil then
          Result := 'a socket';
      end;
    'putline': Client.PutLine(A[0]);
    'size':
      if Client.Size(A[0], Size) then
        Result := IntToStr(Size);
    'welcome': Result := Client.GetWelcome;
    'last': Result := Client.LastResp;
    'sanitize': Result := Client.Sanitize(A[0]);
    'eprt': Result := Client.SendEprt(A[0], StrToInt(A[1]));
    'port': Result := Client.SendPort(A[0], StrToInt(A[1]));
    'sendcmd': Result := Client.SendCmd(A[0]);
    'voidcmd': Result := Client.VoidCmd(A[0]);
    'getline': Result := Client.GetLine;
    'getmultiline': Result := Client.GetMultiLine;
    'getresp': Result := Client.GetResp;
    'voidresp': Result := Client.VoidResp;
    'abort': Result := Client.Abort;
    'login': Result := Client.Login(KitArg(A, 0), KitArg(A, 1),
      KitArg(A, 2));
    'acct': Result := Client.Acct(A[0]);
    'rename': Result := Client.Rename(A[0], A[1]);
    'delete': Result := Client.Delete(A[0]);
    'cwd': Result := Client.Cwd(KitArg(A, 0));
    'mkd': Result := Client.Mkd(A[0]);
    'rmd': Result := Client.Rmd(A[0]);
    'pwd': Result := Client.Pwd;
    'quit': Result := Client.Quit;
    'loginplain': Result := (Client as TFTPTLSClient).Login(KitArg(A, 0),
      KitArg(A, 1), '', False);
    'auth': Result := (Client as TFTPTLSClient).Auth;
    'ccc': Result := (Client as TFTPTLSClient).Ccc;
    'prot_p': Result := (Client as TFTPTLSClient).ProtP;
    'prot_c': Result := (Client as TFTPTLSClient).ProtC;
  else
    Result := 'unknown verb';
  end;
end;

{ not from CPython: the machine that made the goldens has no IPv6. The
  steps follow Lib/ftplib.py. }
procedure RunIPv6;
const
  Own: array[0..7] of TKitStep = (
    (C: ''; R: 'Active and passive transfers (IPv6)'),
    (C: 'server6|send 220 hello\r\n'#10'line'#10'send 200 binary\r\n'#10 +
      'line'#10'send 200 fine\r\n'#10'line'#10'send 150 coming\r\n'#10 +
      'dconnect'#10'dsend hello'#10'dclose'#10'send 226 done\r\n'#10 +
      'line'#10'send 200 binary\r\n'#10'listen'#10'line'#10 +
      'send 229 Entering Extended Passive Mode (\p\p\p%E\p)\r\n'#10 +
      'daccept'#10'line'#10'send 150 coming\r\n'#10'dsend again'#10 +
      'dclose'#10'send 226 done\r\n';
     R: ''),
    (C: 'connect|::1'; R: '220 hello'),
    (C: 'pasv|0'; R: 'None'),
    (C: 'retrbinary|RETR x'; R: '226 done 1 b''hello'''),
    (C: 'pasv|1'; R: 'None'),
    (C: 'retrbinary|RETR x'; R: '226 done 1 b''again'''),
    (C: 'end'; R: 'b''TYPE I\r\n'''#10'b''EPRT <address>\r\n'''#10 +
      'b''RETR x\r\n'''#10'b''TYPE I\r\n'''#10'b''EPSV\r\n'''#10 +
      'b''RETR x\r\n'''));
begin
  KitRun(Own, @Handle);
end;

procedure RunGoldens;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  Heard := TGot.Create;
  Checking := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  Strict := CreateDefaultContext;
  KitRun(STEPS, @Handle);
  RunIPv6;
  Strict.Free;
  Checking.Free;
  Heard.Free;
end;

procedure CheckAllErrors(E: Exception; Expected: Boolean);
begin
  CheckBool(Expected, FtpAllErrors(E), 'all_errors: ' + E.ClassName);
  E.Free;
end;

begin
  PassCount := 0;
  FailCount := 0;
  Total := 0; Bad := 0; CaseNo := 0;
  Chunk0;
  Chunk1;
  PassCount := Total - Bad;
  FailCount := Bad;
  RunGoldens;
  CheckAllErrors(EFtpErrorPerm.Create(''), True);
  CheckAllErrors(EPyEOFError.Create(''), True);
  CheckAllErrors(EPyTimeoutError.Create(''), True);
  CheckAllErrors(EPyValueError.Create(''), False);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
