program test_CjkCodecs;

{ Tests of CjkCodecs against CPython 3.12.13 (src/cjkcodecs_goldens.py):
  digests over all characters and byte sequences, and sessions with the
  incremental encoders and decoders. Set CKCASE to run one session. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, md5, PyTypes, Codecs, CjkCodecs, TestKit;

{$I cjkcodecs_goldens.inc}

const
  { as ESCAPES in the script }
  ESCAPES: array[0..16] of string = (#27'(B', #27'(J', #27'(I', #27'(A',
    #27'$@', #27'$A', #27'$B', #27'$(C', #27'$(D', #27'$(O', #27'$(P',
    #27'$(Q', #27'$)C'#14, #27'&@'#27'$B', #27'.A'#27'N', #27'.F'#27'N',
    #27'N');

type
  { collects the text whose digest is wanted }
  TDigest = record
    Ctx: TMD5Context;
  end;

procedure Add(var D: TDigest; const B: TByteArray);
begin
  if Length(B) > 0 then
    md5.MDUpdate(D.Ctx, PByte(B)^, Length(B));
end;

procedure Add(var D: TDigest; const S: string);
begin
  if S <> '' then
    md5.MDUpdate(D.Ctx, PChar(S)^, Length(S));
end;

function Finish(var D: TDigest): string;
var
  Sum: TMDDigest;
begin
  md5.MDFinal(D.Ctx, Sum);
  Result := md5.MDPrint(Sum);
end;

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function TextOf(const B: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(B));
  if Length(B) > 0 then
    Move(B[0], Result[1], Length(B));
end;

function HexOf(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Byte(S[I]), 2));
end;

function UnHex(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(S) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(S, 2 * I - 1, 2)));
end;

function Utf8Of(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

function EncodeDigest(Codec: TMultibyteCodec): string;
var
  D: TDigest;
  Part: string;
  Cp, N: Integer;
begin
  md5.MD5Init(D.Ctx);
  Part := '';
  N := 0;
  Cp := 0;
  while Cp < $110000 do
  begin
    if (Cp < $D800) or (Cp > $DFFF) then
    begin
      Part := Part + Utf8Of(Cp) + #10;
      Inc(N);
      if N = 1024 then
      begin
        Add(D, Codec.EncodeText(Part, 'ignore'));
        Part := '';
        N := 0;
      end;
    end;
    if Cp < $30000 then
      Inc(Cp)
    else
      Inc(Cp, 251);
  end;
  Add(D, Codec.EncodeText(Part, 'ignore'));
  Result := Finish(D);
end;

function DecodeDigest(Codec: TMultibyteCodec): string;
var
  D: TDigest;
  Name: string;
  I, N, C1, C2, C3: Integer;

  procedure One(const Seq: string);
  begin
    Add(D, Codec.DecodeBytes(BytesOf(Seq), 'replace') + #10);
  end;

begin
  md5.MD5Init(D.Ctx);
  Name := Codec.Name;
  if Copy(Name, 1, 7) = 'iso2022' then
  begin
    for I := 0 to High(ESCAPES) do
      for C1 := $1E to $81 do
        for C2 := $1E to $81 do
          One(ESCAPES[I] + Chr(C1) + Chr(C2));
    Exit(Finish(D));
  end;
  if Name = 'hz' then
  begin
    for C1 := $1E to $81 do
      for C2 := $1E to $81 do
        One('~{' + Chr(C1) + Chr(C2));
    Exit(Finish(D));
  end;
  for C1 := $80 to $FF do
    for C2 := 0 to $FF do
      One(Chr(C1) + Chr(C2));
  if Copy(Name, 1, 5) = 'euc_j' then
    for C1 := $9E to $FF do
      for C2 := $9E to $FF do
        One(#$8F + Chr(C1) + Chr(C2));
  if Name = 'gb18030' then
  begin
    N := 0;
    while N < 126 * 12600 do
    begin
      One(Chr(N div 12600 + $81) + Chr(N div 1260 mod 10 + $30) +
        Chr(N div 10 mod 126 + $81) + Chr(N mod 10 + $30));
      Inc(N, 5);
    end;
  end;
  if Name = 'euc_kr' then
    for C1 := $A0 to $BF do
      for C2 := $BE to $D4 do
        for C3 := $A0 to $D5 do
          One(#$A4#$D4#$A4 + Chr(C1) + #$A4 + Chr(C2) + #$A4 + Chr(C3));
  Result := Finish(D);
end;

procedure TestDigests;
var
  I: Integer;
  Codec: TMultibyteCodec;
begin
  for I := 0 to High(CkEncodeDigests) do
  begin
    Codec := CjkCodecs.GetCodec(CkEncodeDigests[I, 0]);
    try
      TestKit.CheckStr(CkEncodeDigests[I, 1], EncodeDigest(Codec),
        'encode ' + Codec.Name);
      TestKit.CheckStr(CkDecodeDigests[I, 1], DecodeDigest(Codec),
        'decode ' + Codec.Name);
    finally
      Codec.Free;
    end;
  end;
end;

{ ---- error handlers, as in the script ---- }

type
  THandlers = class
    function TextHandler(const Info: TUnicodeErrorInfo): TErrorHandlerResult;
    function BytesHandler(const Info: TUnicodeErrorInfo): TErrorHandlerResult;
  end;

function THandlers.TextHandler(
  const Info: TUnicodeErrorInfo): TErrorHandlerResult;
var
  I, N: Integer;
begin
  Result := Default(TErrorHandlerResult);
  Result.ReplacementText := '<'#$E4#$B8#$80'>';
  if Info.IsDecode then
    N := Length(Info.InputBytes)
  else
  begin
    N := 0;
    for I := 1 to Length(Info.InputText) do
      if (Byte(Info.InputText[I]) and $C0) <> $80 then
        Inc(N);
  end;
  Result.NewPosition := Info.EndPos + 1;
  if Result.NewPosition > N then
    Result.NewPosition := N;
end;

function THandlers.BytesHandler(
  const Info: TUnicodeErrorInfo): TErrorHandlerResult;
begin
  Result := Default(TErrorHandlerResult);
  if Info.IsDecode then
    Result.ReplacementText := '?'
  else
    Result.ReplacementBytes := BytesOf(#$FF#0);
  Result.NewPosition := Info.EndPos;
end;

{ ---- sessions ---- }

function Part(var S: string; Sep: Char): string;
var
  I: Integer;
begin
  I := Pos(Sep, S);
  if I = 0 then
    I := Length(S) + 1;
  Result := Copy(S, 1, I - 1);
  Delete(S, 1, I);
end;

function RunSession(const Name: string; IsDecoder: Boolean;
  const Errors: string; Steps: string): string;
var
  Codec: TMultibyteCodec;
  Enc: TIncrementalEncoder;
  Dec: TIncrementalDecoder;
  Step, Answer: string;
  SavedPending: TByteArray;
  SavedFlags: Int64;

  procedure Save;
  begin
    if IsDecoder then
    begin
      SavedPending := Dec.GetState;
      SavedFlags := Dec.GetStateFlags;
    end
    else
    begin
      SavedPending := Enc.GetState;
      SavedFlags := Enc.GetStateFlags;
    end;
  end;

  procedure Restore(const Pending: TByteArray; Flags: Int64);
  begin
    if IsDecoder then
    begin
      Dec.SetState(Pending);
      Dec.SetStateFlags(Flags);
    end
    else
    begin
      Enc.SetState(Pending);
      Enc.SetStateFlags(Flags);
    end;
  end;

begin
  Result := '';
  Enc := nil;
  Dec := nil;
  SavedPending := nil;
  SavedFlags := 0;
  Codec := CjkCodecs.GetCodec(Name);
  try
    if IsDecoder then
      Dec := Codec.MakeIncrementalDecoder(Errors) as TIncrementalDecoder
    else
      Enc := Codec.MakeIncrementalEncoder(Errors) as TIncrementalEncoder;
    Save;
    while Steps <> '' do
    begin
      Step := Part(Steps, ',');
      Answer := '';
      case Step[1] of
        's':
        begin
          Save;
          Answer := HexOf(TextOf(SavedPending)) + ':' + IntToStr(SavedFlags);
        end;
        'r':
          if IsDecoder then
            Dec.Reset
          else
            Enc.Reset;
        'b': Restore(SavedPending, SavedFlags);
        'z': Restore(nil, 0);
      else
        try
          if IsDecoder then
            Answer := HexOf(Dec.Decode(BytesOf(UnHex(Copy(Step, 2, MaxInt))),
              Step[1] = '*'))
          else
            Answer := HexOf(TextOf(Enc.Encode(UnHex(Copy(Step, 2, MaxInt)),
              Step[1] = '*')));
        except
          on E: ECodecsError do
            Answer := 'ERR ' + E.Message;
        end;
      end;
      if not (Step[1] in ['r', 'b', 'z']) then
      begin
        if Result <> '' then
          Result := Result + #2;
        Result := Result + Answer;
        { an empty first answer still needs its divider }
        if Result = '' then
          Result := #3;
      end;
    end;
  finally
    Enc.Free;
    Dec.Free;
    Codec.Free;
  end;
  if (Result <> '') and (Result[1] = #3) then
    Delete(Result, 1, 1);
end;

procedure TestSessions;
var
  I, Only: Integer;
  Line, Name, Kind, Errors, Steps: string;
begin
  Only := StrToIntDef(GetEnvironmentVariable('CKCASE'), -1);
  for I := 0 to High(CkGoldens) do
  begin
    if (Only >= 0) and (I <> Only) then
      Continue;
    Line := CkGoldens[I];
    Name := Part(Line, #1);
    Kind := Part(Line, #1);
    Errors := Part(Line, #1);
    Steps := Part(Line, #1);
    TestKit.CheckStr(Line, RunSession(Name, Kind = 'd', Errors, Steps),
      Format('session %d: %s %s %s %s', [I, Name, Kind, Errors, Steps]));
  end;
end;

procedure TestOthers;
var
  Codec: TMultibyteCodec;
  Enc: TIncrementalEncoder;
  Names: TStringArray;
begin
  Names := CjkCodecs.CjkCodecNames;
  TestKit.CheckInt(Length(CkEncodeDigests), Length(Names), 'all codecs');
  try
    CjkCodecs.GetCodec('utf-8');
    TestKit.Check(False, 'an unknown codec raises');
  except
    on E: ECodecsLookupError do
      TestKit.CheckStr('no such codec is supported.', E.Message,
        'unknown codec');
  end;
  Codec := CjkCodecs.GetCodec('big5hkscs');
  Enc := Codec.MakeIncrementalEncoder('strict') as TIncrementalEncoder;
  try
    Enc.SetState(BytesOf('123456789'));
    TestKit.Check(False, 'too much for the state raises');
  except
    on E: ECodecsUnicodeError do
      TestKit.CheckStr('pending buffer too large', E.Message, 'large state');
  end;
  Enc.Free;
  Codec.Free;
end;

var
  Handlers: THandlers;
begin
  Handlers := THandlers.Create;
  Codecs.RegisterErrorHandler('cktext', @Handlers.TextHandler);
  Codecs.RegisterErrorHandler('ckbytes', @Handlers.BytesHandler);
  if GetEnvironmentVariable('CKCASE') = '' then
  begin
    TestDigests;
    TestOthers;
  end;
  TestSessions;
  Handlers.Free;
  ExitCode := TestKit.TestFinish;
end.
