program test_Ftplib;

{ Console test runner for Ftplib. Expected values from
  real CPython 3.12 ftplib probed 2026-12-13 over
  scripted fake-server streams.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Classes, PyTypes, StringX, Ftplib;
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
  else if E is EFtpEOFError then Result := 'EOFError ' + E.Message
  else if E is EFtpValueError then Result := 'ValueError ' + E.Message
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
    procedure CloseData(Stream: TStream); override;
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
procedure TFakeConnector.CloseData(Stream: TStream);
begin
  { retain for inspection; freed by case cleanup }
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

begin
  Total := 0; Bad := 0; CaseNo := 0;
  Chunk0;
  Chunk1;
  WriteLn('passed: ', Total - Bad, ' failed: ', Bad);
  if Bad > 0 then Halt(1);
end.
