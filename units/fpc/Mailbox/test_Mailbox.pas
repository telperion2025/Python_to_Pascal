program test_Mailbox;

{ Tests for Mailbox.

  1. Golden sessions: 700 scripted sessions recorded from CPython
     3.12.13 by src/mailbox_goldens.py (mailbox_goldens.inc). Each op's
     result is compared; a case stops at its first mismatch because
     later ops depend on the earlier state. 200 more sessions
     (mailbox_parts_goldens.inc) have messages with parts.
  2. Scenario checks carried over from the first version of this test,
     with expected values re-probed against CPython 3.12.13.
  3. Host checks that the scripts cannot express: Maildir with the
     default ':' colon (POSIX), the factory hook, clean(), locking.

  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  Email, SysUtils, Classes, PyTypes, Codecs, TestKit, Mailbox;

{$I mailbox_goldens.inc}
{$I mailbox_parts_goldens.inc}

var
  { the sessions of mailbox_parts_goldens.inc are running }
  WithParts: Boolean = False;

function TSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

procedure SortStrs(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(A[J], T) > 0) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function JoinStrs(const A: TStringArray; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

procedure AppendS(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function BytesToStrT(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function ReadFileStr(const Path: string): string;
var
  FS: TFileStream;
begin
  Result := '';
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[1], FS.Size);
  finally
    FS.Free;
  end;
end;

procedure WriteFileStr(const Path, Data: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      FS.WriteBuffer(Data[1], Length(Data));
  finally
    FS.Free;
  end;
end;

function ListDir(const P: string): TStringArray;
var
  SR: TSearchRec;
begin
  Result := nil;
  if FindFirst(IncludeTrailingPathDelimiter(P) + '*', faAnyFile, SR) = 0
    then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        AppendS(Result, SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  SortStrs(Result);
end;

procedure RemoveTree(const P: string);
var
  N: TStringArray;
  I: Integer;
  Q: string;
begin
  N := ListDir(P);
  for I := 0 to High(N) do
  begin
    Q := IncludeTrailingPathDelimiter(P) + N[I];
    if DirectoryExists(Q) and not FileExists(Q) then
      RemoveTree(Q)
    else
      DeleteFile(Q);
  end;
  RemoveDir(P);
end;

{ ------------------------------------------------------------------ }
{ golden session interpreter (mirrors Session in the generator)       }
{ ------------------------------------------------------------------ }

type
  TBoxSlot = record
    Name: string;
    Box: TMailbox;
  end;
  TMsgSlot = record
    Name: string;
    Msg: TMailboxMessage;
  end;
  TTokenEntry = record
    Uniq: string;
    Tok: string;
  end;

var
  D: string;
  Boxes: array of TBoxSlot;
  Msgs: array of TMsgSlot;
  Tokens: array of TTokenEntry;
  NTok: Integer;

function PyKeyErr(const S: string): EMailboxKeyError;
begin
  Result := EMailboxKeyError.CreatePy('KeyError', '''' + S + '''');
end;

function FindBox(const Name: string): TMailbox;
var
  I: Integer;
begin
  for I := 0 to High(Boxes) do
    if Boxes[I].Name = Name then
      Exit(Boxes[I].Box);
  raise PyKeyErr(Name);
end;

procedure SetBox(const Name: string; B: TMailbox);
var
  I: Integer;
begin
  for I := 0 to High(Boxes) do
    if Boxes[I].Name = Name then
    begin
      Boxes[I].Box.Free;
      Boxes[I].Box := B;
      Exit;
    end;
  SetLength(Boxes, Length(Boxes) + 1);
  Boxes[High(Boxes)].Name := Name;
  Boxes[High(Boxes)].Box := B;
end;

function FindMsg(const Name: string): TMailboxMessage;
var
  I: Integer;
begin
  for I := 0 to High(Msgs) do
    if Msgs[I].Name = Name then
      Exit(Msgs[I].Msg);
  raise PyKeyErr(Name);
end;

procedure SetMsg(const Name: string; M: TMailboxMessage);
var
  I: Integer;
begin
  for I := 0 to High(Msgs) do
    if Msgs[I].Name = Name then
    begin
      Msgs[I].Msg.Free;
      Msgs[I].Msg := M;
      Exit;
    end;
  SetLength(Msgs, Length(Msgs) + 1);
  Msgs[High(Msgs)].Name := Name;
  Msgs[High(Msgs)].Msg := M;
end;

procedure ResetSession;
var
  I: Integer;
begin
  for I := 0 to High(Boxes) do
  begin
    try
      Boxes[I].Box.Close;
    except
      on Exception do
        ;
    end;
    Boxes[I].Box.Free;
  end;
  Boxes := nil;
  for I := 0 to High(Msgs) do
    Msgs[I].Msg.Free;
  Msgs := nil;
  Tokens := nil;
  NTok := 0;
end;

function Tok(const Uniq: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Tokens) do
    if Tokens[I].Uniq = Uniq then
      Exit(Tokens[I].Tok);
  SetLength(Tokens, Length(Tokens) + 1);
  Tokens[High(Tokens)].Uniq := Uniq;
  Tokens[High(Tokens)].Tok := 'K' + IntToStr(NTok);
  Inc(NTok);
  Result := Tokens[High(Tokens)].Tok;
end;

function MdKey(const T: string): string;
var
  I: Integer;
begin
  for I := 0 to High(Tokens) do
    if Tokens[I].Tok = T then
      Exit(Tokens[I].Uniq);
  Result := T;
end;

function IntKey(const T: string): Int64;
begin
  Result := StrToInt64(T);
end;

{ MAILER-DAEMON / From nobody followed by a current-time asctime }
function MaskNow(const S: string): string;
const
  Prefixes: array[0..1] of string = ('MAILER-DAEMON ', 'From nobody ');
var
  I, P, K: Integer;
  T: string;
  Ok: Boolean;

  function IsW(C: Char): Boolean;
  begin
    Result := C in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
  end;

  function IsD(C: Char): Boolean;
  begin
    Result := C in ['0'..'9'];
  end;

begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    Ok := False;
    for K := 0 to 1 do
      if Copy(S, I, Length(Prefixes[K])) = Prefixes[K] then
      begin
        P := I + Length(Prefixes[K]);
        T := Copy(S, P, 24);
        if (Length(T) = 24) and IsW(T[1]) and IsW(T[2]) and IsW(T[3]) and
          (T[4] = ' ') and IsW(T[5]) and IsW(T[6]) and IsW(T[7]) and
          (T[8] = ' ') and ((T[9] = ' ') or IsD(T[9])) and IsD(T[10]) and
          (T[11] = ' ') and IsD(T[12]) and IsD(T[13]) and (T[14] = ':') and
          IsD(T[15]) and IsD(T[16]) and (T[17] = ':') and IsD(T[18]) and
          IsD(T[19]) and (T[20] = ' ') and IsD(T[21]) and IsD(T[22]) and
          IsD(T[23]) and IsD(T[24]) and (StrToInt(Copy(T, 21, 4)) >= 2025)
          then
        begin
          Result := Result + Prefixes[K] + '<now>';
          I := P + 24;
          Ok := True;
          Break;
        end;
      end;
    if not Ok then
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function Norm(const S: string): string;
var
  I: Integer;
begin
  Result := StringReplace(S, D, '<D>', [rfReplaceAll]);
  Result := MaskNow(Result);
  for I := 0 to High(Tokens) do
    Result := StringReplace(Result, Tokens[I].Uniq, Tokens[I].Tok,
      [rfReplaceAll]);
end;

function ClsLetter(M: TMailboxMessage): string;
begin
  if M is TMaildirMessage then
    Result := 'D'
  else if M is TMboxMessage then
    Result := 'X'
  else if M is TMMDFMessage then
    Result := 'F'
  else if M is TMHMessage then
    Result := 'H'
  else if M is TBabylMessage then
    Result := 'Y'
  else
    Result := 'P';
end;

function ClassFor(const L: string): TMailboxMessageClass;
begin
  case L of
    'D': Result := TMaildirMessage;
    'X': Result := TMboxMessage;
    'F': Result := TMMDFMessage;
    'H': Result := TMHMessage;
    'Y': Result := TBabylMessage;
  else
    Result := TMailboxMessage;
  end;
end;

function LabelsStr(const L: TMbLabelArray; Sorted: Boolean): string;
var
  A: TStringArray;
  I: Integer;
begin
  A := nil;
  for I := 0 to High(L) do
    if L[I].IsBytes then
      AppendS(A, 'b:' + L[I].Text)
    else
      AppendS(A, 's:' + L[I].Text);
  if Sorted then
    SortStrs(A);
  Result := JoinStrs(A, ',');
end;

{ a str that may hold surrogate escapes, as one char per byte }
function ToBytes(const S: string): string;
begin
  Result := BytesToStrT(Codecs.CodecEncodeText(S, 'utf-8',
    'surrogateescape'));
end;

{ the payload; a list as the headers and the payload of each part }
function PartsTree(M: Email.TMessage): string;
var
  Items, List: TStringArray;
  F: Email.TField;
  I: Integer;
begin
  if not M.IsMultipart then
  begin
    if M.PayloadKind = pkNone then
      Exit('~');
    Exit(ToBytes(M.RawPayload.S));
  end;
  List := nil;
  for I := 0 to M.PartCount - 1 do
  begin
    Items := nil;
    for F in M.GetPayloadItem(I).RawItems do
      AppendS(Items, ToBytes(F.Name) + #4 + ToBytes(F.Value.S));
    AppendS(List, JoinStrs(Items, #3) + #6 +
      PartsTree(M.GetPayloadItem(I)));
  end;
  Result := '[' + JoinStrs(List, #5) + ']';
end;

{ PartsTree of a message of a mailbox }
function PayloadTree(M: TMailboxMessage): string;
var
  E: Email.TMessage;
begin
  E := M.ToEmail;
  try
    Result := PartsTree(E);
  finally
    E.Free;
  end;
end;

{ what walk() and get_payload(decode=True) give }
function DecodedParts(M: TMailboxMessage): string;
var
  E, P: Email.TMessage;
  List: TStringArray;
  Text: string;
begin
  List := nil;
  E := M.ToEmail;
  try
    for P in E.Walk do
    begin
      Text := '~';
      if not P.IsMultipart then
        Text := P.GetPayloadDecoded.S;
      AppendS(List, P.GetContentType + '=' + Text);
    end;
  finally
    E.Free;
  end;
  Result := JoinStrs(List, #3);
end;

function Show(M: TMailboxMessage): string;
var
  Parts, H: TStringArray;
  I: Integer;
  Dt: Double;
  DateStr: string;
  V: TMailboxMessage;
begin
  Parts := nil;
  AppendS(Parts, ClsLetter(M));
  if M.HasUnixFrom then
    AppendS(Parts, 'uf=' + M.GetUnixFrom)
  else
    AppendS(Parts, 'uf=~');
  H := nil;
  for I := 0 to M.HeaderCount - 1 do
    AppendS(H, M.HeaderName(I) + #4 + M.HeaderValue(I));
  AppendS(Parts, 'h=' + JoinStrs(H, #3));
  if M.IsMultipart then
    AppendS(Parts, 'p=' + PayloadTree(M))
  else if M.HasPayload then
    AppendS(Parts, 'p=' + M.GetPayload)
  else
    AppendS(Parts, 'p=~');
  if M is TMaildirMessage then
  begin
    Dt := TMaildirMessage(M).GetDate;
    if Dt >= 1.7e9 then
      DateStr := '<now>'
    else
      DateStr := FormatFloat('0.000', Dt, InvariantFloatSettings);
    AppendS(Parts, Format('sub=%s info=%s flags=%s date=%s',
      [TMaildirMessage(M).GetSubdir, TMaildirMessage(M).GetInfo,
       TMaildirMessage(M).GetFlags, DateStr]));
  end
  else if M is TMboxMMDFMessage then
    AppendS(Parts, Format('from=%s flags=%s',
      [TMboxMMDFMessage(M).GetFrom, TMboxMMDFMessage(M).GetFlags]))
  else if M is TMHMessage then
    AppendS(Parts, 'seq=' + JoinStrs(TMHMessage(M).GetSequences, ','))
  else if M is TBabylMessage then
  begin
    AppendS(Parts, 'lab=' + LabelsStr(TBabylMessage(M).GetLabels, False));
    V := TBabylMessage(M).GetVisible;
    try
      AppendS(Parts, 'vis=' + V.Flatten);
    finally
      V.Free;
    end;
  end;
  try
    AppendS(Parts, 'fl=' + M.Flatten);
  except
    on E: EMailboxPyError do
      AppendS(Parts, 'fl=E:' + E.PyName);
  end;
  Result := JoinStrs(Parts, '|');
end;

{ a message of the sessions that run now }
function Corpus(I: Integer): string;
begin
  if WithParts then
    Result := MbPartsCorpus[I]
  else
    Result := MbCorpus[I];
end;

function SrcFor(const T: string; out Owned: TStream): TMbSource;
var
  N: string;
begin
  Owned := nil;
  N := Copy(T, 2, MaxInt);
  case T[1] of
    'm': Result := SrcMessage(FindMsg(N));
    'c': Result := Mailbox.SrcBytesStr(Corpus(StrToInt(N)));
    't': Result := Mailbox.SrcText(Corpus(StrToInt(N)));
  else
    begin
      Owned := TStringStream.Create(Corpus(StrToInt(N)));
      Result := SrcStream(Owned);
    end;
  end;
end;

function FirstLabelsSorted(const S: string): string;
var
  P, E: Integer;
  Items: TStringArray;
begin
  Result := S;
  P := 1;
  while P <= Length(S) do
  begin
    if ((P = 1) or (S[P - 1] = #10)) and (Copy(S, P, 7) = 'Labels:') then
    begin
      E := P + 7;
      while (E <= Length(S)) and (S[E] <> #10) do
        Inc(E);
      Items := TSplit(Copy(S, P + 7, E - P - 7), ',');
      SortStrs(Items);
      Result := Copy(S, 1, P + 6) + JoinStrs(Items, ',') + Copy(S, E, MaxInt);
      Exit;
    end;
    Inc(P);
  end;
end;

{ files written with linesep CRLF (Windows) compared against LF text }
function HostText(const S: string): string;
begin
  if LineSep = #13#10 then
    Result := StringReplace(S, #13#10, #10, [rfReplaceAll])
  else
    Result := S;
end;

function DumpBox(B: TMailbox): string;
const
  Subs: array[0..2] of string = ('cur', 'new', 'tmp');
var
  Names, Ents, Parts, Extra: TStringArray;
  I, K: Integer;
  P, Data: string;
begin
  if B is TMaildir then
  begin
    Parts := nil;
    for K := 0 to 2 do
    begin
      P := IncludeTrailingPathDelimiter(B.Path) + Subs[K];
      Names := ListDir(P);
      Ents := nil;
      for I := 0 to High(Names) do
        AppendS(Ents, Norm(Names[I]) + #4 +
          HostText(ReadFileStr(IncludeTrailingPathDelimiter(P) + Names[I])));
      SortStrs(Ents);
      AppendS(Parts, Subs[K] + ':' + JoinStrs(Ents, #3));
    end;
    Extra := nil;
    Names := ListDir(B.Path);
    for I := 0 to High(Names) do
      if (Names[I] <> 'cur') and (Names[I] <> 'new') and
        (Names[I] <> 'tmp') then
        AppendS(Extra, Names[I]);
    AppendS(Parts, 'top:' + JoinStrs(Extra, ','));
    Exit(JoinStrs(Parts, '|'));
  end;
  if B is TMHMailbox then
  begin
    Names := ListDir(B.Path);
    Ents := nil;
    for I := 0 to High(Names) do
    begin
      P := IncludeTrailingPathDelimiter(B.Path) + Names[I];
      if DirectoryExists(P) and not FileExists(P) then
        AppendS(Ents, Names[I] + '/')
      else
        AppendS(Ents, Names[I] + #4 + HostText(ReadFileStr(P)));
    end;
    Exit(JoinStrs(Ents, #3));
  end;
  Data := HostText(ReadFileStr(B.Path));
  if B is TBabylMailbox then
    Data := FirstLabelsSorted(Data);
  Names := ListDir(ExtractFileDir(B.Path));
  Extra := nil;
  for I := 0 to High(Names) do
    if Copy(Names[I], Length(Names[I]) - 4, 5) = '.lock' then
      AppendS(Extra, Names[I]);
  Result := Data + '|locks=' + JoinStrs(Extra, ',');
end;

function LsDir(const Rel: string): string;
var
  P: string;
  N, Outp: TStringArray;
  I: Integer;
begin
  P := IncludeTrailingPathDelimiter(D) + Rel;
  N := ListDir(P);
  Outp := nil;
  for I := 0 to High(N) do
    if DirectoryExists(IncludeTrailingPathDelimiter(P) + N[I]) and
      not FileExists(IncludeTrailingPathDelimiter(P) + N[I]) then
      AppendS(Outp, N[I] + '/')
    else
      AppendS(Outp, N[I]);
  Result := JoinStrs(Outp, ',');
end;

function BoolStr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function SplitNonEmpty(const S: string): TStringArray;
var
  A: TStringArray;
  I: Integer;
begin
  Result := nil;
  A := TSplit(S, ',');
  for I := 0 to High(A) do
    if A[I] <> '' then
      AppendS(Result, A[I]);
end;

function MsgOp(const C: string; M: TMailboxMessage;
  const A: TStringArray): string;
var
  Vals: TStringArray;
  V: TMailboxMessage;
begin
  Result := 'ok';
  if C = 'hadd' then
    M.AddHeader(A[0], A[1])
  else if C = 'hdel' then
    M.DelHeader(A[0])
  else if C = 'hrep' then
    M.ReplaceHeader(A[0], A[1])
  else if C = 'hget' then
  begin
    Vals := M.GetAll(A[0]);
    if Length(Vals) = 0 then
      Result := '~'
    else
      Result := JoinStrs(Vals, #3);
  end
  else if C = 'has' then
    Result := BoolStr(M.HasHeader(A[0]))
  else if C = 'pay' then
    M.SetPayload(A[0])
  else if C = 'ufrom' then
  begin
    if A[0] = '~' then
      M.ClearUnixFrom
    else
      M.SetUnixFrom(A[0]);
  end
  else if C = 'sub' then
    TMaildirMessage(M).SetSubdir(A[0])
  else if C = 'info' then
    TMaildirMessage(M).SetInfo(A[0])
  else if (C = 'flags') and (M is TMaildirMessage) then
    TMaildirMessage(M).SetFlags(A[0])
  else if C = 'flags' then
    TMboxMMDFMessage(M).SetFlags(A[0])
  else if (C = 'aflag') and (M is TMaildirMessage) then
    TMaildirMessage(M).AddFlag(A[0])
  else if C = 'aflag' then
    TMboxMMDFMessage(M).AddFlag(A[0])
  else if (C = 'rflag') and (M is TMaildirMessage) then
    TMaildirMessage(M).RemoveFlag(A[0])
  else if C = 'rflag' then
    TMboxMMDFMessage(M).RemoveFlag(A[0])
  else if C = 'date' then
    TMaildirMessage(M).SetDate(StrToFloat(A[0], InvariantFloatSettings))
  else if C = 'from' then
  begin
    if A[1] = '-' then
      TMboxMMDFMessage(M).SetFrom(A[0])
    else
      TMboxMMDFMessage(M).SetFromTime(A[0], StrToInt64(A[1]));
  end
  else if C = 'seqs' then
    TMHMessage(M).SetSequences(SplitNonEmpty(A[0]))
  else if C = 'aseq' then
    TMHMessage(M).AddSequence(A[0])
  else if C = 'rseq' then
    TMHMessage(M).RemoveSequence(A[0])
  else if C = 'labels' then
    TBabylMessage(M).SetLabels(SplitNonEmpty(A[0]))
  else if C = 'alab' then
    TBabylMessage(M).AddLabel(A[0])
  else if C = 'rlab' then
    TBabylMessage(M).RemoveLabel(A[0])
  else if C = 'vis' then
    TBabylMessage(M).SetVisible(FindMsg(A[0]))
  else if C = 'visb' then
    TBabylMessage(M).SetVisibleBytes(Corpus(StrToInt(A[0])))
  else if C = 'uvis' then
    TBabylMessage(M).UpdateVisible
  else if C = 'show' then
    Result := Show(M)
  else if C = 'flat' then
    Result := M.Flatten(A[0] = '1', A[1] = '1')
  else if (C = 'gfl') and (M is TMaildirMessage) then
    Result := TMaildirMessage(M).GetFlags
  else if C = 'gfl' then
    Result := TMboxMMDFMessage(M).GetFlags
  else if C = 'gseqm' then
    Result := JoinStrs(TMHMessage(M).GetSequences, ',')
  else if C = 'glabm' then
    Result := LabelsStr(TBabylMessage(M).GetLabels, False)
  else if C = 'gvis' then
  begin
    V := TBabylMessage(M).GetVisible;
    try
      Result := Show(V);
    finally
      V.Free;
    end;
  end
  else if C = 'str' then
    Result := ToBytes(M.AsString(A[0] = '1'))
  else if C = 'decp' then
    Result := DecodedParts(M)
  else if C = 'setp' then
    M.GetPayloadItem(StrToInt(A[0])).SetPayload(Email.OS(A[1]))
  else if C = 'att' then
    M.Attach(Email.MessageFromBytes(Corpus(StrToInt(A[0]))))
  else
    raise Exception.Create('unknown msg op ' + C);
end;

function ShowOrNil(M: TMailboxMessage): string;
begin
  if M = nil then
    Exit('~');
  try
    Result := Show(M);
  finally
    M.Free;
  end;
end;

function Run1(const Op: TStringArray): string;
var
  C, Fmt, Rel: string;
  A: TStringArray;
  B: TMailbox;
  IB: TIntKeyMailbox;
  MD: TMaildir;
  Owned, Owned2: TStream;
  Src: TMbSource;
  I: Integer;
  IK: TInt64Array;
  SK, Vals: TStringArray;
  Seqs: TMHSequenceArray;
  M: TMailboxMessage;
  K64: Int64;
  KS: string;
  F: TMemoryStream;
  IPairs: TIntKeyPairArray;
  SPairs: TStrKeyPairArray;
  Arr: TMailboxMessageArray;
  Spec: TStringArray;
  P: Integer;
begin
  C := Op[0];
  A := Copy(Op, 1, MaxInt);
  Result := 'ok';
  if C = 'new' then
    SetMsg(A[0], ClassFor(A[1]).Create)
  else if C = 'parse' then
    SetMsg(A[0], ClassFor(A[1]).CreateFromString(Corpus(StrToInt(A[2]))))
  else if C = 'conv' then
    SetMsg(A[0], ClassFor(A[1]).CreateFromMessage(FindMsg(A[2])))
  else if (C = 'hadd') or (C = 'hdel') or (C = 'hrep') or (C = 'hget') or
    (C = 'pay') or (C = 'ufrom') or (C = 'sub') or (C = 'info') or
    (C = 'flags') or (C = 'aflag') or (C = 'rflag') or (C = 'date') or
    (C = 'from') or (C = 'seqs') or (C = 'aseq') or (C = 'rseq') or
    (C = 'labels') or (C = 'alab') or (C = 'rlab') or (C = 'vis') or
    (C = 'visb') or (C = 'uvis') or (C = 'show') or (C = 'flat') or
    (C = 'gfl') or (C = 'gseqm') or (C = 'glabm') or (C = 'gvis') or
    (C = 'has') or (C = 'str') or (C = 'decp') or (C = 'setp') or
    (C = 'att') then
    Result := MsgOp(C, FindMsg(A[0]), Copy(A, 1, MaxInt))
  else if C = 'open' then
  begin
    Fmt := A[1];
    Rel := IncludeTrailingPathDelimiter(D) + A[2];
    case Fmt of
      'mbox': B := TMboxMailbox.Create(Rel, nil, A[3] = '1');
      'mmdf': B := TMMDFMailbox.Create(Rel, nil, A[3] = '1');
      'babyl': B := TBabylMailbox.Create(Rel, nil, A[3] = '1');
      'mh': B := TMHMailbox.Create(Rel, nil, A[3] = '1');
    else
      B := TMaildir.Create(Rel, nil, A[3] = '1');
    end;
    SetBox(A[0], B);
  end
  else if C = 'wraw' then
    WriteFileStr(IncludeTrailingPathDelimiter(D) + A[0],
      MbRaw[StrToInt(A[1])])
  else if C = 'mkd' then
    ForceDirectories(IncludeTrailingPathDelimiter(D) + A[0])
  else if C = 'rmf' then
    DeleteFile(IncludeTrailingPathDelimiter(D) + A[0])
  else if C = 'ls' then
    Result := LsDir(A[0])
  else
  begin
    B := FindBox(A[0]);
    IB := nil;
    MD := nil;
    if B is TMaildir then
      MD := TMaildir(B)
    else
      IB := TIntKeyMailbox(B);
    Owned := nil;
    Owned2 := nil;
    try
      if C = 'add' then
      begin
        Src := SrcFor(A[1], Owned);
        if MD <> nil then
          Result := Tok(MD.Add(Src))
        else
          Result := IntToStr(IB.Add(Src));
      end
      else if C = 'set' then
      begin
        Src := SrcFor(A[2], Owned);
        if MD <> nil then
          MD.SetItemSrc(MdKey(A[1]), Src)
        else
          IB.SetItemSrc(IntKey(A[1]), Src);
      end
      else if (C = 'rm') or (C = 'del') then
      begin
        if MD <> nil then
          MD.Remove(MdKey(A[1]))
        else
          IB.Remove(IntKey(A[1]));
      end
      else if C = 'disc' then
      begin
        if MD <> nil then
          MD.Discard(MdKey(A[1]))
        else
          IB.Discard(IntKey(A[1]));
      end
      else if C = 'get' then
      begin
        if MD <> nil then
          M := MD.GetMessage(MdKey(A[1]))
        else
          M := IB.GetMessage(IntKey(A[1]));
        Result := ShowOrNil(M);
      end
      else if C = 'item' then
      begin
        if MD <> nil then
          M := MD.Item(MdKey(A[1]))
        else
          M := IB.Item(IntKey(A[1]));
        Result := ShowOrNil(M);
      end
      else if C = 'getd' then
      begin
        if MD <> nil then
          M := MD.GetDefault(MdKey(A[1]))
        else
          M := IB.GetDefault(IntKey(A[1]));
        Result := ShowOrNil(M);
      end
      else if C = 'getb' then
      begin
        if MD <> nil then
          Result := MD.GetBytesStr(MdKey(A[1]))
        else if Length(A) > 2 then
          Result := TMboxMMDFMailbox(IB).GetBytesFrom(IntKey(A[1]), True)
        else
          Result := IB.GetBytesStr(IntKey(A[1]));
      end
      else if C = 'gets' then
      begin
        if MD <> nil then
          Result := MD.GetString(MdKey(A[1]))
        else if IB is TMboxMMDFMailbox then
          Result := TMboxMMDFMailbox(IB).GetString(IntKey(A[1]),
            Length(A) > 2)
        else
          Result := IB.GetStringKey(IntKey(A[1]));
      end
      else if C = 'getf' then
      begin
        if MD <> nil then
          F := MD.GetFile(MdKey(A[1]))
        else if Length(A) > 2 then
          F := TMboxMMDFMailbox(IB).GetFile(IntKey(A[1]), True)
        else
          F := IB.GetFileStream(IntKey(A[1]));
        try
          SetLength(Result, F.Size);
          if F.Size > 0 then
            F.ReadBuffer(Result[1], F.Size);
        finally
          F.Free;
        end;
        Result := HostText(Result);
      end
      else if C = 'keys' then
      begin
        SK := nil;
        if MD <> nil then
        begin
          Vals := MD.Keys;
          for I := 0 to High(Vals) do
            AppendS(SK, Tok(Vals[I]));
          { sort by token number }
          for I := 1 to High(SK) do
          begin
            KS := SK[I];
            P := I - 1;
            while (P >= 0) and (StrToInt(Copy(SK[P], 2, MaxInt)) >
              StrToInt(Copy(KS, 2, MaxInt))) do
            begin
              SK[P + 1] := SK[P];
              Dec(P);
            end;
            SK[P + 1] := KS;
          end;
        end
        else
        begin
          IK := IB.Keys;
          for I := 0 to High(IK) do
            AppendS(SK, IntToStr(IK[I]));
        end;
        Result := JoinStrs(SK, ',');
      end
      else if C = 'len' then
      begin
        if MD <> nil then
          Result := IntToStr(MD.Count)
        else
          Result := IntToStr(IB.Count);
      end
      else if C = 'in' then
      begin
        if MD <> nil then
          Result := BoolStr(MD.Contains(MdKey(A[1])))
        else
          Result := BoolStr(IB.Contains(IntKey(A[1])));
      end
      else if C = 'flush' then
        B.Flush
      else if C = 'close' then
        B.Close
      else if C = 'lock' then
        B.Lock
      else if C = 'unlock' then
        B.Unlock
      else if C = 'dump' then
        Result := DumpBox(B)
      else if C = 'clear' then
      begin
        if MD <> nil then
          MD.Clear
        else
          IB.Clear;
      end
      else if C = 'pop' then
      begin
        if MD <> nil then
          M := MD.Pop(MdKey(A[1]))
        else
          M := IB.Pop(IntKey(A[1]));
        Result := ShowOrNil(M);
      end
      else if C = 'popitem' then
      begin
        if MD <> nil then
        begin
          M := MD.PopItem(KS);
          KS := Tok(KS);
        end
        else
        begin
          M := IB.PopItem(K64);
          KS := IntToStr(K64);
        end;
        Result := KS + '=' + ShowOrNil(M);
      end
      else if C = 'values' then
      begin
        SK := nil;
        if MD <> nil then
        begin
          Vals := MD.Keys;
          for I := 0 to High(Vals) do
          begin
            try
              M := MD.Item(Vals[I]);
            except
              on EMailboxKeyError do
                Continue;
            end;
            AppendS(SK, Tok(Vals[I]) + '=' + ShowOrNil(M));
          end;
          for I := 1 to High(SK) do
          begin
            KS := SK[I];
            P := I - 1;
            while (P >= 0) and
              (StrToInt(Copy(SK[P], 2, Pos('=', SK[P]) - 2)) >
               StrToInt(Copy(KS, 2, Pos('=', KS) - 2))) do
            begin
              SK[P + 1] := SK[P];
              Dec(P);
            end;
            SK[P + 1] := KS;
          end;
        end
        else
        begin
          IK := IB.Keys;
          Arr := nil;
          for I := 0 to High(IK) do
          begin
            try
              M := IB.Item(IK[I]);
            except
              on EMailboxKeyError do
                Continue;
            end;
            AppendS(SK, IntToStr(IK[I]) + '=' + ShowOrNil(M));
          end;
          if Arr = nil then ;
        end;
        Result := JoinStrs(SK, #3);
      end
      else if C = 'upd' then
      begin
        IPairs := nil;
        SPairs := nil;
        I := 1;
        while I + 1 <= High(A) do
        begin
          if MD <> nil then
          begin
            SetLength(SPairs, Length(SPairs) + 1);
            SPairs[High(SPairs)].Key := MdKey(A[I]);
            if Owned = nil then
              SPairs[High(SPairs)].Src := SrcFor(A[I + 1], Owned)
            else
              SPairs[High(SPairs)].Src := SrcFor(A[I + 1], Owned2);
          end
          else
          begin
            SetLength(IPairs, Length(IPairs) + 1);
            IPairs[High(IPairs)].Key := IntKey(A[I]);
            if Owned = nil then
              IPairs[High(IPairs)].Src := SrcFor(A[I + 1], Owned)
            else
              IPairs[High(IPairs)].Src := SrcFor(A[I + 1], Owned2);
          end;
          Inc(I, 2);
        end;
        if MD <> nil then
          MD.Update(SPairs)
        else
          IB.Update(IPairs);
      end
      else if C = 'gseq' then
      begin
        Seqs := TMHMailbox(B).GetSequences;
        SK := nil;
        for I := 0 to High(Seqs) do
        begin
          Vals := nil;
          for P := 0 to High(Seqs[I].Keys) do
            AppendS(Vals, IntToStr(Seqs[I].Keys[P]));
          AppendS(SK, Seqs[I].Name + '=' + JoinStrs(Vals, ','));
        end;
        Result := JoinStrs(SK, #3);
      end
      else if C = 'sseq' then
      begin
        Seqs := nil;
        for I := 1 to High(A) do
        begin
          P := Pos('=', A[I]);
          SetLength(Seqs, Length(Seqs) + 1);
          Seqs[High(Seqs)].Name := Copy(A[I], 1, P - 1);
          Spec := SplitNonEmpty(Copy(A[I], P + 1, MaxInt));
          SetLength(Seqs[High(Seqs)].Keys, Length(Spec));
          for P := 0 to High(Spec) do
            Seqs[High(Seqs)].Keys[P] := StrToInt64(Spec[P]);
        end;
        TMHMailbox(B).SetSequences(Seqs);
      end
      else if C = 'pack' then
        TMHMailbox(B).Pack
      else if C = 'lsf' then
      begin
        if MD <> nil then
          SK := MD.ListFolders
        else
          SK := TMHMailbox(B).ListFolders;
        SortStrs(SK);
        Result := JoinStrs(SK, ',');
      end
      else if C = 'addf' then
      begin
        if MD <> nil then
          SetBox(A[1], MD.AddFolder(A[2]))
        else
          SetBox(A[1], TMHMailbox(B).AddFolder(A[2]));
      end
      else if C = 'getfo' then
      begin
        if MD <> nil then
          SetBox(A[1], MD.GetFolder(A[2]))
        else
          SetBox(A[1], TMHMailbox(B).GetFolder(A[2]));
      end
      else if C = 'rmfo' then
      begin
        if MD <> nil then
          MD.RemoveFolder(A[1])
        else
          TMHMailbox(B).RemoveFolder(A[1]);
      end
      else if C = 'glab' then
        Result := LabelsStr(TBabylMailbox(B).GetLabels, True)
      else if C = 'clean' then
        MD.Clean
      else
        raise Exception.Create('unknown op ' + C);
    finally
      Owned.Free;
      Owned2.Free;
    end;
  end;
end;

function Run(const Op: TStringArray): string;
begin
  try
    Result := Run1(Op);
  except
    on E: EMailboxPyError do
      Result := 'E:' + E.PyName + ':' + E.Message;
    on E: Exception do
      Result := 'E:Pascal:' + E.ClassName + ':' + E.Message;
  end;
  Result := Norm(Result);
end;

{ results that name host paths or host error texts compare by class on
  Windows (CPython there reports [WinError n] and backslash paths) }
function SameResult(const Exp, Got: string): Boolean;
{$IFDEF WINDOWS}
var
  P: Integer;
{$ENDIF}
begin
  Result := Exp = Got;
  {$IFDEF WINDOWS}
  if not Result and (Copy(Exp, 1, 2) = 'E:') and
    ((Pos('<D>', Exp) > 0) or (Pos('Errno', Exp) > 0)) then
  begin
    P := Pos(':', Copy(Exp, 3, MaxInt));
    Result := Copy(Exp, 1, P + 2) = Copy(Got, 1, P + 2);
  end;
  {$ENDIF}
end;

function Esc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if (S[I] >= ' ') and (S[I] < #127) and (S[I] <> '\') then
      Result := Result + S[I]
    else
      Result := Result + '\x' + IntToHex(Ord(S[I]), 2);
end;

procedure DebugDiff(const E, G: string);
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(E)) and (I <= Length(G)) and (E[I] = G[I]) do
    Inc(I);
  WriteLn('DIFF at ', I, ' exp len ', Length(E), ' got len ', Length(G));
  WriteLn('  common: ', Esc(Copy(E, I - 120, 120)));
  WriteLn('  exp: ', Esc(Copy(E, I, 160)));
  WriteLn('  got: ', Esc(Copy(G, I, 160)));
end;

{ runs the sessions of one of the two files }
procedure RunGoldens(Count: Integer; AllOps, AllExpected: PString);
var
  Base: string;
  C, J, Ran: Integer;
  Ops, Exp: TStringArray;
  Got: string;
begin
  MaildirColon := '!';
  { the goldens were recorded on Linux, where linesep is LF; mailbox.py
    reads and writes os.linesep, so run them with the recording value }
  LineSep := #10;
  Base := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_mailbox_gold';
  RemoveTree(Base);
  ForceDirectories(Base);
  Ran := 0;
  for C := 0 to Count - 1 do
  begin
    if (GetEnvironmentVariable('MBCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('MBCASE')) then
      Continue;
    Inc(Ran);
    D := IncludeTrailingPathDelimiter(Base) + 'c' + IntToStr(C);
    ForceDirectories(D);
    Ops := TSplit(AllOps[C], #2);
    Exp := TSplit(AllExpected[C], #2);
    for J := 0 to High(Ops) do
    begin
      Got := Run(TSplit(Ops[J], #1));
      if (J > High(Exp)) or not SameResult(Exp[J], Got) then
      begin
        if (J <= High(Exp)) and (GetEnvironmentVariable('MBDEBUG') <> '') then
          DebugDiff(Exp[J], Got);
        if J <= High(Exp) then
          CheckStr(Exp[J], Got, Format('golden %d op %d [%s]',
            [C, J, StringReplace(Ops[J], #1, ' ', [rfReplaceAll])]))
        else
          Check(False, Format('golden %d op %d: no expected value', [C, J]));
        Break;
      end
      else
        Check(True, '');
    end;
    ResetSession;
    RemoveTree(D);
  end;
  RemoveTree(Base);
  MaildirColon := ':';
  LineSep := {$IFDEF WINDOWS}#13#10{$ELSE}#10{$ENDIF};
  WriteLn('golden cases run: ', Ran);
end;

procedure TestGoldens;
begin
  RunGoldens(MbGoldenCount, @MbGoldenOps[0], @MbGoldenExpected[0]);
  WithParts := True;
  RunGoldens(MbPartsGoldenCount, @MbPartsGoldenOps[0],
    @MbPartsGoldenExpected[0]);
  WithParts := False;
end;


{ ------------------------------------------------------------------ }
{ scenario checks (expected values probed from CPython 3.12.13)       }
{ ------------------------------------------------------------------ }

var
  Caught: Boolean;
  EMsg, EName: string;

procedure ResetCatch;
begin
  Caught := False;
  EMsg := '';
  EName := '';
end;

procedure Catch(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  if E is EMailboxPyError then
    EName := EMailboxPyError(E).PyName
  else
    EName := E.ClassName;
end;

function KeysStr(const K: TInt64Array): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(K) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + IntToStr(K[I]);
  end;
end;

{$IFDEF UNIX}
type
  TUtimBuf = record
    ActTime: PtrInt;
    ModTime: PtrInt;
  end;

function c_utime(Path: PChar; Buf: Pointer): LongInt; cdecl;
  external 'c' name 'utime';
{$ENDIF}

function FacMH(Stream: TStream): TMailboxMessage;
begin
  Result := TMHMessage.CreateFromStream(Stream);
end;

procedure TestScenarios;
var
  Scratch, P, Name, Data: string;
  Box: TMboxMailbox;
  MMDF: TMMDFMailbox;
  Msg, Got: TMailboxMessage;
  K: Int64;
  Names: TStringArray;
  MD: TMaildir;
  MH: TMHMailbox;
  Key, Key2: string;
  Seqs: TMHSequenceArray;
  {$IFDEF UNIX}
  UB: TUtimBuf;
  {$ENDIF}
begin
  MaildirColon := ':';
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_mailbox_scen';
  RemoveTree(Scratch);
  ForceDirectories(Scratch);
  P := IncludeTrailingPathDelimiter(Scratch) + 'test.mbox';
  Box := TMboxMailbox.Create(P, nil, True);
  Msg := TMboxMessage.Create;
  Msg.AddHeader('Subject', 'First');
  Msg.AddHeader('From', 'alice@example.com');
  TMboxMessage(Msg).SetFrom('alice@example.com Mon Jan  1 00:00:00 2024');
  Msg.SetPayload('body one' + #10);
  CheckInt64(0, Box.AddMessage(Msg), 'scenario add 1');
  Msg.Free;
  Msg := TMboxMessage.CreateFromString('Subject: Second' + #10#10 +
    'body two' + #10 + 'From line in body' + #10);
  TMboxMessage(Msg).SetFrom('bob@example.com Tue Jan  2 00:00:00 2024');
  CheckInt64(1, Box.AddMessage(Msg), 'scenario add 2');
  Msg.Free;
  CheckInt(2, Box.Count, 'scenario len');
  Got := Box.Next;
  CheckStr('First', Got.GetHeader('Subject'), 'next');
  Got.Free;
  Got := Box.Next;
  CheckStr('Second', Got.GetHeader('Subject'), 'next 2');
  Got.Free;
  Check(Box.Next = nil, 'next at the end');
  CheckStr('0,1', KeysStr(Box.Keys), 'scenario keys');
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024'#10 +
    'Subject: First'#10'From: alice@example.com'#10#10'body one'#10#10 +
    'From bob@example.com Tue Jan  2 00:00:00 2024'#10 +
    'Subject: Second'#10#10'body two'#10'>From line in body'#10#10,
    HostText(ReadFileStr(P)), 'scenario file after adds');
  Got := Box.GetMessage(0);
  CheckStr('First', Got.GetHeader('Subject'), 'scenario get subject');
  CheckStr('alice@example.com Mon Jan  1 00:00:00 2024',
    TMboxMessage(Got).GetFrom, 'scenario get_from');
  CheckStr('body one'#10, Got.GetPayload, 'scenario payload');
  Got.Free;
  Got := Box.GetMessage(1);
  CheckStr('body two'#10'>From line in body'#10, Got.GetPayload,
    'scenario payload 2');
  Got.Free;
  CheckStr('Subject: First'#10'From: alice@example.com'#10#10'body one'#10,
    BytesToStrT(Box.GetBytes(0)), 'scenario get_bytes');
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024'#10 +
    'Subject: First'#10'From: alice@example.com'#10#10'body one'#10,
    BytesToStrT(Box.GetBytes(0, True)), 'scenario get_bytes from_');
  CheckStr('Subject: First'#10'From: alice@example.com'#10#10'body one'#10,
    Box.GetString(0), 'scenario get_string');
  Check(Box.Contains(0) and not Box.Contains(99), 'scenario contains');
  Box.Flush;
  Got := Box.GetMessage(0);
  TMboxMessage(Got).SetFlags('ROD');
  CheckStr('RO', Got.GetHeader('Status'), 'scenario flags Status');
  CheckStr('D', Got.GetHeader('X-Status'), 'scenario flags X-Status');
  CheckStr('ROD', TMboxMessage(Got).GetFlags, 'scenario get_flags');
  TMboxMessage(Got).AddFlag('F');
  CheckStr('DF', Got.GetHeader('X-Status'), 'scenario add_flag');
  TMboxMessage(Got).RemoveFlag('R');
  CheckStr('O', Got.GetHeader('Status'), 'scenario remove_flag');
  Box.SetItem(0, Got);
  Got.Free;
  Box.Flush;
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024'#10 +
    'Subject: First'#10'From: alice@example.com'#10'Status: O'#10 +
    'X-Status: DF'#10#10'body one'#10#10 +
    'From bob@example.com Tue Jan  2 00:00:00 2024'#10 +
    'Subject: Second'#10#10'body two'#10'>From line in body'#10#10,
    HostText(ReadFileStr(P)), 'scenario file after setitem');
  Box.Remove(1);
  CheckStr('0', KeysStr(Box.Keys), 'scenario keys after remove');
  Box.Flush;
  CheckStr('From alice@example.com Mon Jan  1 00:00:00 2024'#10 +
    'Subject: First'#10'From: alice@example.com'#10'Status: O'#10 +
    'X-Status: DF'#10#10'body one'#10#10,
    HostText(ReadFileStr(P)), 'scenario file after remove');
  ResetCatch;
  try
    Box.Remove(99);
  except
    on E: Exception do
      Catch(E);
  end;
  Check(Caught and (EName = 'KeyError'), 'scenario remove missing raises');
  CheckStr('''No message with key: 99''', EMsg, 'scenario remove missing msg');
  Check(Box.GetDefault(99) = nil, 'scenario get missing');
  Got := Box.PopItem(K);
  CheckInt64(0, K, 'scenario popitem key');
  Got.Free;
  CheckInt(0, Box.Count, 'scenario empty after popitem');
  Box.Close;
  CheckStr('', ReadFileStr(P), 'scenario file empty after close');
  Box.Free;

  P := IncludeTrailingPathDelimiter(Scratch) + 'raw.mbox';
  Box := TMboxMailbox.Create(P, nil, True);
  CheckInt64(0, Box.Add(SrcBytesStr(
    'From carol@example.com Wed Jan  3 00:00:00 2024'#10 +
    'Subject: Raw'#10#10'hello'#10)), 'scenario raw add');
  CheckStr('From carol@example.com Wed Jan  3 00:00:00 2024'#10 +
    'Subject: Raw'#10#10'hello'#10#10, HostText(ReadFileStr(P)),
    'scenario raw file');
  Got := Box.GetMessage(0);
  CheckStr('carol@example.com Wed Jan  3 00:00:00 2024',
    TMboxMessage(Got).GetFrom, 'scenario raw get_from');
  Got.Free;
  CheckInt64(1, Box.AddText('Subject: Str'#10#10'body'#10),
    'scenario text add');
  ResetCatch;
  try
    Box.AddText('Subject: caf'#$C3#$A9#10);
  except
    on E: Exception do
      Catch(E);
  end;
  CheckStr('String input must be ASCII-only; use bytes or a Message ' +
    'instead', EMsg, 'scenario text non-ASCII');
  CheckStr('ValueError', EName, 'scenario text non-ASCII class');
  Box.Close;
  Box.Free;

  { linesep = b'\r\n' (the Windows value), probed with CPython 3.12.13
    by setting mailbox.linesep }
  LineSep := #13#10;
  P := IncludeTrailingPathDelimiter(Scratch) + 'crlf.mbox';
  Box := TMboxMailbox.Create(P, nil, True);
  CheckInt64(0, Box.Add(SrcBytesStr(
    'From carol@example.com Wed Jan  3 00:00:00 2024'#10 +
    'Subject: Raw'#10#10'hello'#10)), 'scenario crlf add');
  CheckInt64(1, Box.AddText('Subject: Two'#10#10'body'#10),
    'scenario crlf add text');
  Box.Close;
  Box.Free;
  Data := ReadFileStr(P);
  CheckStr('From carol@example.com Wed Jan  3 00:00:00 2024'#13#10 +
    'Subject: Raw'#13#10#13#10'hello'#13#10#13#10'From MAILER-DAEMON ',
    Copy(Data, 1, 93), 'scenario crlf file head');
  CheckStr(#13#10'Subject: Two'#13#10#13#10'body'#13#10#13#10,
    Copy(Data, Length(Data) - 25, MaxInt), 'scenario crlf file tail');
  Box := TMboxMailbox.Create(P, nil, True);
  CheckInt(2, Box.Count, 'scenario crlf reopen count');
  Got := Box.GetMessage(1);
  CheckStr('Two', Got.GetHeader('Subject'), 'scenario crlf subject');
  CheckStr('body'#10, Got.GetPayloadText, 'scenario crlf payload');
  Got.Free;
  CheckStr('Subject: Raw'#10#10'hello'#10, Box.GetString(0),
    'scenario crlf get_bytes');
  Got := Box.GetMessage(0);
  CheckStr('carol@example.com Wed Jan  3 00:00:00 2024',
    TMboxMessage(Got).GetFrom, 'scenario crlf get_from');
  Got.Free;
  Box.Close;
  Box.Free;
  LineSep := {$IFDEF WINDOWS}#13#10{$ELSE}#10{$ENDIF};

  P := IncludeTrailingPathDelimiter(Scratch) + 'test.mmdf';
  MMDF := TMMDFMailbox.Create(P, nil, True);
  Msg := TMMDFMessage.CreateFromString('Subject: Mmdf'#10#10'body'#10);
  TMMDFMessage(Msg).SetFrom('dave@example.com Wed Jan  3 00:00:00 2024');
  CheckInt64(0, MMDF.AddMessage(Msg), 'scenario mmdf add');
  Msg.Free;
  CheckStr(#1#1#1#1#10'From dave@example.com Wed Jan  3 00:00:00 2024'#10 +
    'Subject: Mmdf'#10#10'body'#10#10#1#1#1#1#10, HostText(ReadFileStr(P)),
    'scenario mmdf file');
  Got := MMDF.GetMessage(0);
  CheckStr('Mmdf', Got.GetHeader('Subject'), 'scenario mmdf subject');
  CheckStr('dave@example.com Wed Jan  3 00:00:00 2024',
    TMMDFMessage(Got).GetFrom, 'scenario mmdf get_from');
  Check(Got is TMMDFMessage, 'scenario mmdf class');
  Got.Free;
  MMDF.Remove(0);
  MMDF.Flush;
  CheckStr('', ReadFileStr(P), 'scenario mmdf after remove');
  MMDF.Close;
  MMDF.Free;

  ResetCatch;
  try
    TMboxMailbox.Create(IncludeTrailingPathDelimiter(Scratch) + 'nope.mbox',
      nil, False).Free;
  except
    on E: Exception do
      Catch(E);
  end;
  CheckStr('NoSuchMailboxError', EName, 'scenario nosuch class');
  CheckStr(IncludeTrailingPathDelimiter(Scratch) + 'nope.mbox', EMsg,
    'scenario nosuch message is the path');

  P := IncludeTrailingPathDelimiter(Scratch) + 'lock.mbox';
  Box := TMboxMailbox.Create(P, nil, True);
  Box.Lock;
  Box.Lock;
  Check(FileExists(P + '.lock'), 'scenario dot lock present');
  Box.Unlock;
  Check(not FileExists(P + '.lock'), 'scenario dot lock removed');
  Box.Close;
  Box.Free;

  Msg := TMailboxMessage.CreateFromString('Subject: folded'#10#9 +
    'continuation'#10'X-Tag: one'#10'X-Tag: two'#10#10'body'#10);
  CheckStr('folded'#10#9'continuation', Msg.GetHeader('subject'),
    'scenario folded header');
  CheckInt(2, Length(Msg.GetAll('x-tag')), 'scenario get_all');
  Msg.ReplaceHeader('X-Tag', 'replaced');
  CheckStr('replaced', Msg.GetHeader('X-Tag'), 'scenario replace_header');
  CheckStr('replaced,two', JoinStrs(Msg.GetAll('X-Tag'), ','),
    'scenario replace_header keeps the later ones');
  ResetCatch;
  try
    Msg.ReplaceHeader('Missing', 'v');
  except
    on E: Exception do
      Catch(E);
  end;
  CheckStr('KeyError', EName, 'scenario replace missing class');
  CheckStr('''missing''', EMsg, 'scenario replace missing msg');
  Msg.DelHeader('X-Tag');
  Check(not Msg.HasHeader('X-Tag'), 'scenario del header');
  ResetCatch;
  try
    Msg.DelHeader('X-Tag');
  except
    on E: Exception do
      Catch(E);
  end;
  Check(not Caught, 'scenario del missing header is silent');
  Msg.Free;

  Msg := TMboxMessage.Create;
  Msg.AddHeader('X-Status', 'A'#9#10'abc');
  ResetCatch;
  try
    Msg.Flatten;
  except
    on E: Exception do
      Catch(E);
  end;
  CheckStr('HeaderWriteError', EName, 'scenario header write check');
  CheckStr('folded header contains newline: b''X-Status: A\t\nabc\n''',
    EMsg, 'scenario header write message');
  Msg.Free;

  { factory: __getitem__ uses it, get_message does not }
  P := IncludeTrailingPathDelimiter(Scratch) + 'f.mbox';
  Box := TMboxMailbox.Create(P, @FacMH, True);
  Box.Add(SrcBytesStr('From x Mon Jan  1 00:00:00 2001'#10 +
    'Subject: fac'#10#10'fb'#10));
  Got := Box.Item(0);
  Check(Got is TMHMessage, 'scenario factory class');
  CheckStr('fac', Got.GetHeader('Subject'), 'scenario factory subject');
  CheckStr('fb'#10, Got.GetPayload, 'scenario factory payload');
  Check(not Got.HasUnixFrom, 'scenario factory no unixfrom');
  Got.Free;
  Got := Box.GetMessage(0);
  Check(Got is TMboxMessage, 'scenario get_message ignores the factory');
  Got.Free;
  Box.Close;
  Box.Free;

  { MH locking and sequences }
  MH := TMHMailbox.Create(IncludeTrailingPathDelimiter(Scratch) + 'mh', nil,
    True);
  MH.Lock;
  CheckStr('.mh_sequences,.mh_sequences.lock',
    JoinStrs(ListDir(MH.Path), ','), 'scenario MH lock files');
  Msg := TMHMessage.CreateFromString('Subject: s'#10#10'x'#10);
  TMHMessage(Msg).AddSequence('unseen');
  TMHMessage(Msg).AddSequence('mine');
  CheckInt64(1, MH.AddMessage(Msg), 'scenario MH add 1');
  CheckInt64(2, MH.AddMessage(Msg), 'scenario MH add 2');
  Msg.Free;
  CheckStr('unseen: 1-2'#10'mine: 1-2'#10,
    HostText(ReadFileStr(IncludeTrailingPathDelimiter(MH.Path) +
    '.mh_sequences')), 'scenario MH sequences file');
  Seqs := MH.GetSequences;
  CheckInt(2, Length(Seqs), 'scenario MH get_sequences');
  MH.Unlock;
  CheckStr('.mh_sequences,1,2', JoinStrs(ListDir(MH.Path), ','),
    'scenario MH unlocked');
  MH.Close;
  MH.Free;

  { Maildir with the default colon (POSIX hosts allow ':' in names) }
  {$IFDEF UNIX}
  MD := TMaildir.Create(IncludeTrailingPathDelimiter(Scratch) + 'md', nil,
    True);
  Msg := TMaildirMessage.CreateFromString('Subject: md'#10#10'body'#10);
  TMaildirMessage(Msg).SetSubdir('cur');
  TMaildirMessage(Msg).SetInfo('2,S');
  TMaildirMessage(Msg).SetDate(1234567890.5);
  Key := MD.AddMessage(Msg);
  Msg.Free;
  Names := ListDir(IncludeTrailingPathDelimiter(MD.Path) + 'cur');
  CheckInt(1, Length(Names), 'scenario maildir cur entries');
  if Length(Names) = 1 then
    CheckStr(Key + ':2,S', Names[0], 'scenario maildir file name');
  CheckInt(0, Length(ListDir(IncludeTrailingPathDelimiter(MD.Path) + 'new')),
    'scenario maildir new empty');
  Got := MD.GetMessage(Key);
  CheckStr('cur', TMaildirMessage(Got).GetSubdir, 'scenario maildir subdir');
  CheckStr('2,S', TMaildirMessage(Got).GetInfo, 'scenario maildir info');
  CheckStr('S', TMaildirMessage(Got).GetFlags, 'scenario maildir flags');
  Check(TMaildirMessage(Got).GetDate = 1234567890.5,
    'scenario maildir date from mtime');
  Got.Free;
  CheckStr('Subject: md'#10#10'body'#10, MD.GetBytesStr(Key),
    'scenario maildir get_bytes');
  Key2 := MD.Add(SrcBytesStr('Subject: plain'#10#10'b'#10));
  Names := ListDir(IncludeTrailingPathDelimiter(MD.Path) + 'new');
  CheckStr(Key2, JoinStrs(Names, ','), 'scenario maildir plain in new');
  { next(): one time through the keys that the first call finds }
  Got := MD.Next;
  CheckStr('md', Got.GetHeader('Subject'), 'maildir next');
  Got.Free;
  MD.Add(SrcBytesStr('Subject: late'#10#10'c'#10));
  MD.Remove(Key2);
  Check(MD.Next = nil, 'maildir next skips a removed message');
  Check(MD.Next = nil, 'maildir next stays at the end');
  Name := IncludeTrailingPathDelimiter(MD.Path) + 'tmp' + PathDelim;
  WriteFileStr(Name + 'old', '');
  WriteFileStr(Name + 'young', '');
  UB.ActTime := Trunc((Now - 25569) * 86400) - 200000;
  UB.ModTime := UB.ActTime;
  c_utime(PChar(Name + 'old'), @UB);
  MD.Clean;
  CheckStr('young', JoinStrs(ListDir(Name), ','), 'scenario maildir clean');
  MD.Free;
  {$ENDIF}

  RemoveTree(Scratch);
  if Key2 = '' then ;
end;

begin
  TestGoldens;
  TestScenarios;
  if TestFinish <> 0 then
    Halt(1);
end.
