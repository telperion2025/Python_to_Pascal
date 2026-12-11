unit TarFileX;

{ TarFileX - Free Pascal port of Python's tarfile module
  (subset).

  Translated from CPython Lib/tarfile.py documented behaviour
  (3.12 branch, SHA 40533a4), probed against real CPython 3.12
  tarfile on 2026-12-11. Archives are held wholly in memory
  (documented adaptation): reading parses all entries up
  front; writing serializes at Close.

  Supported: USTAR and PAX formats (read and write), GNU
  longname/longlink reading and GNU writing, transparent gzip
  reading ('r') and 'w:gz' writing via GzipX, pax extended
  headers ('x'/'g'), base-256 numeric fields on read.
  Not supported: bzip2/xz compression, sparse files, and
  extract-to-disk semantics (ExtractFileBytes returns bytes). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ETarError = class(Exception);
  EReadError = class(ETarError);
  EHeaderError = class(ETarError);
  EInvalidHeaderError = class(EHeaderError);
  ECompressionError = class(ETarError);
  EStreamError = class(ETarError);

const
  TFmtUSTAR = 0;
  TFmtGNU = 1;
  TFmtPAX = 2;

type
  TTarInfo = class
  public
    Name: string;
    Size: Int64;
    Mtime: Int64;
    Mode: Integer;
    TypeFlag: string; { single char: '0','5','2','1','x',... }
    LinkName: string;
    Uid: Integer;
    Gid: Integer;
    Uname: string;
    Gname: string;
    PaxKeys: TStringArray;
    PaxValues: TStringArray;
    constructor Create(const AName: string = '');
    function IsRegFile: Boolean;
    function IsDir: Boolean;
    function IsSymlink: Boolean;
    function IsHardlink: Boolean;
    function PaxGet(const Key: string;
      const Default: string = ''): string;
  end;

  TTarInfoArray = array of TTarInfo;

  TTarEntry = record
    Info: TTarInfo;
    DataOffset: Integer;
    DataSize: Int64;
    PendingData: TByteArray; { write mode }
  end;

  TTarFile = class
  private
    FEntries: array of TTarEntry;
    FFormat: Integer;
    FMode: Char; { 'r' or 'w' }
    FWriteGz: Boolean;
    FOutStream: TStream;
    FOwnStream: Boolean;
    FOutName: string;
    FClosed: Boolean;
    FReadData: TByteArray;
    function FindEntry(const Name: string): Integer;
    procedure ParseAll(const Data: TByteArray;
      const Transparent: Boolean);
    procedure SerializeTo(const Dest: TStream);
  public
    constructor CreateFromFile(const Filename: string;
      const Mode: string = 'r'; Format: Integer = TFmtPAX);
    constructor CreateFromStream(AStream: TStream;
      const Mode: string = 'r'; Format: Integer = TFmtPAX);
    constructor CreateFromBytes(const Data: TByteArray);
    destructor Destroy; override;
    procedure GetMembers(out Members: TTarInfoArray);
    procedure GetNames(out Names: TStringArray);
    function GetMember(const Name: string): TTarInfo;
    function ExtractFileBytes(const Name: string): TByteArray;
    function ExtractFileBytesInfo(const Info: TTarInfo): TByteArray;
    procedure AddBytes(const Info: TTarInfo;
      const Data: TByteArray);
    procedure AddFile(const RealPath: string;
      const ArcName: string = '');
    procedure Close;
    function GetClosed: Boolean;
    property Closed: Boolean read GetClosed;
    property Format: Integer read FFormat write FFormat;
  end;

implementation

uses
  GzipX
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{ ---- byte helpers ---- }

procedure AppendBytes(var B: TByteArray; const Src: TByteArray);
var
  I: Integer;
begin
  SetLength(B, Length(B) + Length(Src));
  for I := 0 to High(Src) do
    B[Length(B) - Length(Src) + I] := Src[I];
end;

procedure AppendStrBytes(var B: TByteArray; const S: string);
var
  I: Integer;
begin
  SetLength(B, Length(B) + Length(S));
  for I := 1 to Length(S) do
    B[Length(B) - Length(S) + I - 1] := Byte(Ord(S[I]));
end;

procedure AppendByteArr(var B: TByteArray; V: Byte);
begin
  SetLength(B, Length(B) + 1);
  B[High(B)] := V;
end;

function StrFromBytes(const B: TByteArray; Start,
  Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I + 1] := Chr(B[Start + I]);
end;

function StrFromBytesZ(const B: TByteArray; Start,
  MaxCount: Integer): string;
var
  L: Integer;
begin
  L := 0;
  while (L < MaxCount) and (Start + L < Length(B)) and
    (B[Start + L] <> 0) do
    Inc(L);
  Result := StrFromBytes(B, Start, L);
end;

function PyReprStr(const S: string): string;
var
  I, B: Integer;
  Q: Char;
begin
  Q := Chr(39);
  if (Pos(Chr(39), S) > 0) and (Pos(Chr(34), S) = 0) then
    Q := Chr(34);
  Result := Q;
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    if S[I] = Q then
      Result := Result + Chr(92) + Q
    else if B = 92 then
      Result := Result + Chr(92) + Chr(92)
    else if B = 10 then
      Result := Result + Chr(92) + 'n'
    else if B = 13 then
      Result := Result + Chr(92) + 'r'
    else if B = 9 then
      Result := Result + Chr(92) + 't'
    else if (B < 32) or (B = 127) then
      Result := Result + SysUtils.Format('\x%.2x', [B])
    else
      Result := Result + S[I];
  end;
  Result := Result + Q;
end;

function HasNonAscii(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to Length(S) do
    if Ord(S[I]) > 127 then
      Exit(True);
end;

{ ---- octal / base-256 numeric fields ---- }

function ParseOctalField(const B: TByteArray; Start,
  Count: Integer): Int64;
var
  I: Integer;
  V: Byte;
begin
  Result := 0;
  if Count <= 0 then
    Exit;
  V := B[Start];
  if (V and $80) <> 0 then
  begin
    { base-256 binary (GNU/PAX large values) }
    Result := Int64(V and $7F);
    for I := Start + 1 to Start + Count - 1 do
      Result := (Result shl 8) or Int64(B[I]);
    Exit;
  end;
  for I := Start to Start + Count - 1 do
  begin
    if (B[I] >= Byte('0')) and (B[I] <= Byte('7')) then
      Result := (Result shl 3) or Int64(B[I] - Byte('0'))
    else if B[I] = 0 then
    begin
      if Result <> 0 then
        Break;
    end;
  end;
end;

procedure PutOctalField(var B: TByteArray; Start,
  Count: Integer; Value: Int64);
var
  I: Integer;
  V: UInt64;
begin
  { CPython style: '0'-padded octal in Count-1 digits + NUL }
  for I := 0 to Count - 1 do
    B[Start + I] := 0;
  for I := Start to Start + Count - 2 do
    B[I] := Byte('0');
  V := UInt64(Value);
  I := Start + Count - 2;
  while (I >= Start) and (V > 0) do
  begin
    B[I] := Byte(Ord('0') + Integer(V and 7));
    V := V shr 3;
    Dec(I);
  end;
end;

procedure PutStrField(var B: TByteArray; Start,
  Count: Integer; const S: string);
var
  I, L: Integer;
begin
  for I := 0 to Count - 1 do
    B[Start + I] := 0;
  L := Length(S);
  if L > Count then
    L := Count;
  for I := 1 to L do
    B[Start + I - 1] := Byte(Ord(S[I]));
end;

{ ---- TarInfo ---- }

constructor TTarInfo.Create(const AName: string = '');
begin
  inherited Create;
  Name := AName;
  Size := 0;
  Mtime := 0;
  Mode := $1A4; { 0o644 }
  TypeFlag := '0';
  LinkName := '';
  Uid := 0;
  Gid := 0;
  Uname := '';
  Gname := '';
  PaxKeys := nil;
  PaxValues := nil;
end;

function TTarInfo.IsRegFile: Boolean;
begin
  Result := (TypeFlag = '0') or (TypeFlag = '');
end;

function TTarInfo.IsDir: Boolean;
begin
  Result := TypeFlag = '5';
end;

function TTarInfo.IsSymlink: Boolean;
begin
  Result := TypeFlag = '2';
end;

function TTarInfo.IsHardlink: Boolean;
begin
  Result := TypeFlag = '1';
end;

function TTarInfo.PaxGet(const Key: string;
  const Default: string = ''): string;
var
  I: Integer;
begin
  Result := Default;
  for I := 0 to High(PaxKeys) do
    if PaxKeys[I] = Key then
      Exit(PaxValues[I]);
end;

procedure PaxSet(Info: TTarInfo; const Key, Value: string);
var
  I: Integer;
begin
  for I := 0 to High(Info.PaxKeys) do
    if Info.PaxKeys[I] = Key then
    begin
      Info.PaxValues[I] := Value;
      Exit;
    end;
  SetLength(Info.PaxKeys, Length(Info.PaxKeys) + 1);
  SetLength(Info.PaxValues, Length(Info.PaxValues) + 1);
  Info.PaxKeys[High(Info.PaxKeys)] := Key;
  Info.PaxValues[High(Info.PaxValues)] := Value;
end;

{ ---- header writing ---- }

procedure BuildHeaderBlock(const Info: TTarInfo;
  const NameField, PrefixField: string;
  GNU: Boolean; out Block: TByteArray);
var
  I, Sum: Integer;
  Magic: string;
begin
  SetLength(Block, 512);
  for I := 0 to 511 do
    Block[I] := 0;
  PutStrField(Block, 0, 100, NameField);
  PutOctalField(Block, 100, 8, Info.Mode);
  PutOctalField(Block, 108, 8, Info.Uid);
  PutOctalField(Block, 116, 8, Info.Gid);
  PutOctalField(Block, 124, 12, Info.Size);
  PutOctalField(Block, 136, 12, Info.Mtime);
  for I := 148 to 155 do
    Block[I] := Byte(' ');
  if Length(Info.TypeFlag) > 0 then
    Block[156] := Byte(Ord(Info.TypeFlag[1]))
  else
    Block[156] := Byte('0');
  PutStrField(Block, 157, 100, Info.LinkName);
  if GNU then
    Magic := 'ustar  '
  else
    Magic := 'ustar' + Chr(0) + '00';
  for I := 1 to Length(Magic) do
    Block[256 + I] := Byte(Ord(Magic[I]));
  PutStrField(Block, 265, 32, Info.Uname);
  PutStrField(Block, 297, 32, Info.Gname);
  PutOctalField(Block, 329, 8, 0);
  PutOctalField(Block, 337, 8, 0);
  PutStrField(Block, 345, 155, PrefixField);
  Sum := 0;
  for I := 0 to 511 do
    Sum := Sum + Integer(Block[I]);
  { checksum field: 6 octal digits, NUL, space }
  for I := 148 to 155 do
    Block[I] := 0;
  Block[148] := Byte(Ord('0') + ((Sum shr 15) and 7));
  Block[149] := Byte(Ord('0') + ((Sum shr 12) and 7));
  Block[150] := Byte(Ord('0') + ((Sum shr 9) and 7));
  Block[151] := Byte(Ord('0') + ((Sum shr 6) and 7));
  Block[152] := Byte(Ord('0') + ((Sum shr 3) and 7));
  Block[153] := Byte(Ord('0') + (Sum and 7));
  Block[154] := 0;
  Block[155] := Byte(' ');
end;

function UstarSplitName(const Name: string;
  out Prefix: string): Boolean;
var
  I, BestPos: Integer;
begin
  Result := False;
  Prefix := '';
  if Length(Name) <= 100 then
    Exit(True);
  BestPos := -1;
  for I := 1 to Length(Name) do
    if Name[I] = '/' then
    begin
      if (I - 1 <= 155) and (Length(Name) - I <= 100) then
        BestPos := I;
    end;
  if BestPos < 0 then
    Exit(False);
  Prefix := Copy(Name, 1, BestPos - 1);
  Result := True;
end;

function PaxRecord(const Key, Value: string): string;
var
  Body, LenStr: string;
  TotalLen: Integer;
begin
  Body := Key + '=' + Value + #10;
  { length includes the digits of the length itself + space }
  TotalLen := Length(Body) + 2;
  repeat
    LenStr := IntToStr(TotalLen);
    TotalLen := Length(LenStr) + Length(Body) + 1;
  until Length(IntToStr(TotalLen)) = Length(LenStr);
  Result := IntToStr(TotalLen) + ' ' + Body;
end;

procedure Pad512(var B: TByteArray);
var
  Rem: Integer;
  I: Integer;
begin
  Rem := Length(B) mod 512;
  if Rem = 0 then
    Exit;
  SetLength(B, Length(B) + (512 - Rem));
  for I := Length(B) - (512 - Rem) to High(B) do
    B[I] := 0;
end;

{ ---- parsing ---- }

function SignedByteSum(const H: TByteArray;
  Start: Integer): Integer;
var
  I: Integer;
  B: Byte;
begin
  Result := 0;
  for I := 0 to 511 do
  begin
    if (I >= 148) and (I < 156) then
      B := Byte(' ')
    else
      B := H[Start + I];
    Result := Result + Integer(ShortInt(B));
  end;
end;

function UnsignedByteSum(const H: TByteArray;
  Start: Integer): Integer;
var
  I: Integer;
  B: Byte;
begin
  Result := 0;
  for I := 0 to 511 do
  begin
    if (I >= 148) and (I < 156) then
      B := Byte(' ')
    else
      B := H[Start + I];
    Result := Result + Integer(B);
  end;
end;

procedure ParsePaxData(const Data: TByteArray;
  Info: TTarInfo);
var
  CurPos, SpPos, RecLen, EqPos, DotPos: Integer;
  LenStr, RecordStr, Key, Value: string;
begin
  CurPos := 0;
  while CurPos < Length(Data) do
  begin
    SpPos := CurPos;
    while (SpPos < Length(Data)) and (Data[SpPos] <> Byte(' ')) do
      Inc(SpPos);
    LenStr := StrFromBytes(Data, CurPos, SpPos - CurPos);
    RecLen := StrToIntDef(LenStr, 0);
    if RecLen <= 0 then
      Break;
    RecordStr := StrFromBytes(Data, CurPos, RecLen);
    EqPos := Pos('=', RecordStr);
    if EqPos > 0 then
    begin
      Key := Copy(RecordStr, Length(LenStr) + 2,
        EqPos - Length(LenStr) - 2);
      Value := Copy(RecordStr, EqPos + 1,
        Length(RecordStr) - EqPos - 1);
      if (Length(Value) > 0) and
        (Value[Length(Value)] = #10) then
        Delete(Value, Length(Value), 1);
      PaxSet(Info, Key, Value);
      case Key of
        'path': Info.Name := Value;
        'linkpath': Info.LinkName := Value;
        'size': Info.Size := StrToInt64Def(Value, Info.Size);
        'mtime':
        begin
          DotPos := Pos('.', Value);
          if DotPos > 0 then
            Info.Mtime := StrToInt64Def(
              Copy(Value, 1, DotPos - 1), Info.Mtime)
          else
            Info.Mtime := StrToInt64Def(Value, Info.Mtime);
        end;
        'uid': Info.Uid := StrToIntDef(Value, Info.Uid);
        'gid': Info.Gid := StrToIntDef(Value, Info.Gid);
        'uname': Info.Uname := Value;
        'gname': Info.Gname := Value;
      end;
    end;
    CurPos := CurPos + RecLen;
  end;
end;

procedure TTarFile.ParseAll(const Data: TByteArray;
  const Transparent: Boolean);
var
  BlkPos, StoredSum, I, Rem, J: Integer;
  AllZero: Boolean;
  MVal: string;
  DotP: Integer;
  IsZeroBlock, First: Boolean;
  Info: TTarInfo;
  Size, DataStart: Int64;
  TypeCh: Char;
  PendingPax: TTarInfo;
  GlobalPax: TTarInfo;
  NextName, NextLink: string;
  Prefix: string;
  MagicOk: Boolean;

  function TarErrText(const PlainMsg: string;
    const GzMsg: string): string;
  begin
    if Transparent then
      Result := SysUtils.Format(
        'file could not be opened successfully:' + #10 +
        '- method gz: ReadError(%s)' + #10 +
        '- method tar: ReadError(%s)',
        [PyReprStr(GzMsg), PyReprStr(PlainMsg)])
    else
      Result := PlainMsg;
  end;

begin
  FReadData := Data;
  FEntries := nil;
  if Length(Data) = 0 then
    raise EReadError.Create(
      TarErrText('empty file', 'empty file'));
  BlkPos := 0;
  First := True;
  PendingPax := nil;
  GlobalPax := TTarInfo.Create('');
  NextName := '';
  NextLink := '';
  while BlkPos + 512 <= Length(Data) do
  begin
    IsZeroBlock := True;
    for I := 0 to 511 do
      if Data[BlkPos + I] <> 0 then
      begin
        IsZeroBlock := False;
        Break;
      end;
    if IsZeroBlock then
      Break;
    StoredSum := Integer(ParseOctalField(Data, BlkPos + 148, 8));
    if (StoredSum <> UnsignedByteSum(Data, BlkPos)) and
      (StoredSum <> SignedByteSum(Data, BlkPos)) then
    begin
      MagicOk := (StrFromBytes(Data, BlkPos + 257, 5) = 'ustar');
      if First and not MagicOk then
        raise EReadError.Create(
          TarErrText('invalid header', 'not a gzip file'));
      raise EReadError.Create(
        TarErrText('bad checksum', 'not a gzip file'));
    end;
    Info := TTarInfo.Create('');
    Info.Name := StrFromBytesZ(Data, BlkPos, 100);
    Info.Mode := Integer(ParseOctalField(Data, BlkPos + 100, 8));
    Info.Uid := Integer(ParseOctalField(Data, BlkPos + 108, 8));
    Info.Gid := Integer(ParseOctalField(Data, BlkPos + 116, 8));
    Size := ParseOctalField(Data, BlkPos + 124, 12);
    Info.Mtime := ParseOctalField(Data, BlkPos + 136, 12);
    TypeCh := Chr(Data[BlkPos + 156]);
    if TypeCh = #0 then
      TypeCh := '0';
    Info.TypeFlag := TypeCh;
    Info.LinkName := StrFromBytesZ(Data, BlkPos + 157, 100);
    Info.Uname := StrFromBytesZ(Data, BlkPos + 265, 32);
    Info.Gname := StrFromBytesZ(Data, BlkPos + 297, 32);
    Prefix := StrFromBytesZ(Data, BlkPos + 345, 155);
    if Prefix <> '' then
      Info.Name := Prefix + '/' + Info.Name;
    DataStart := BlkPos + 512;
    if DataStart + Size > Length(Data) then
      raise EReadError.Create(
        TarErrText('unexpected end of data', 'not a gzip file'));
    if TypeCh = 'x' then
    begin
      if not Assigned(PendingPax) then
        PendingPax := TTarInfo.Create('');
      ParsePaxData(Copy(Data, Integer(DataStart),
        Integer(Size)), PendingPax);
    end
    else if TypeCh = 'g' then
    begin
      ParsePaxData(Copy(Data, Integer(DataStart),
        Integer(Size)), GlobalPax);
    end
    else if TypeCh = 'L' then
    begin
      NextName := StrFromBytesZ(Data, Integer(DataStart),
        Integer(Size));
    end
    else if TypeCh = 'K' then
    begin
      NextLink := StrFromBytesZ(Data, Integer(DataStart),
        Integer(Size));
    end
    else
    begin
      Info.Size := Size;
      if Assigned(PendingPax) then
      begin
        Info.PaxKeys := PendingPax.PaxKeys;
        Info.PaxValues := PendingPax.PaxValues;
        if Info.PaxGet('path') <> '' then
          Info.Name := Info.PaxGet('path');
        if Info.PaxGet('linkpath') <> '' then
          Info.LinkName := Info.PaxGet('linkpath');
        if Info.PaxGet('size') <> '' then
          Info.Size := StrToInt64Def(Info.PaxGet('size'), Info.Size);
        if Info.PaxGet('mtime') <> '' then
        begin
          MVal := Info.PaxGet('mtime');
          DotP := Pos('.', MVal);
          if DotP > 0 then
            Info.Mtime := StrToInt64Def(Copy(MVal, 1, DotP - 1),
              Info.Mtime)
          else
            Info.Mtime := StrToInt64Def(MVal, Info.Mtime);
        end;
        if Info.PaxGet('uid') <> '' then
          Info.Uid := StrToIntDef(Info.PaxGet('uid'), Info.Uid);
        if Info.PaxGet('gid') <> '' then
          Info.Gid := StrToIntDef(Info.PaxGet('gid'), Info.Gid);
        if Info.PaxGet('uname') <> '' then
          Info.Uname := Info.PaxGet('uname');
        if Info.PaxGet('gname') <> '' then
          Info.Gname := Info.PaxGet('gname');
        PendingPax.Free;
        PendingPax := nil;
      end;
      if NextName <> '' then
      begin
        Info.Name := NextName;
        NextName := '';
      end;
      if NextLink <> '' then
      begin
        Info.LinkName := NextLink;
        NextLink := '';
      end;
      SetLength(FEntries, Length(FEntries) + 1);
      FEntries[High(FEntries)].Info := Info;
      FEntries[High(FEntries)].DataOffset := Integer(DataStart);
      FEntries[High(FEntries)].DataSize := Size;
      FEntries[High(FEntries)].PendingData := nil;
    end;
    BlkPos := Integer(DataStart + ((Size + 511) div 512) * 512);
    First := False;
  end;
  if BlkPos < Length(Data) then
  begin
    { trailing partial block }
    Rem := Length(Data) - BlkPos;
    if (Rem > 0) and (Rem < 512) then
    begin
      AllZero := True;
      for J := BlkPos to Length(Data) - 1 do
        if Data[J] <> 0 then
          AllZero := False;
      if not AllZero then
        raise EReadError.Create(
          TarErrText('truncated header', 'not a gzip file'));
    end;
  end;
  GlobalPax.Free;
  if Assigned(PendingPax) then
    PendingPax.Free;
end;

{ ---- construction ---- }

function ReadAllFromStream(S: TStream): TByteArray;
var
  StartPos: Int64;
begin
  StartPos := S.Position;
  Result := nil;
  SetLength(Result, S.Size - StartPos);
  if Length(Result) > 0 then
    S.ReadBuffer(Result[0], Length(Result));
end;

constructor TTarFile.CreateFromStream(AStream: TStream;
  const Mode: string = 'r'; Format: Integer = TFmtPAX);
var
  M: string;
  Data: TByteArray;
begin
  inherited Create;
  FEntries := nil;
  FFormat := Format;
  FClosed := False;
  FOutStream := AStream;
  FOwnStream := False;
  FWriteGz := False;
  M := Mode;
  if (M = 'r') or (M = 'r:') or (M = 'r:gz') or (M = 'r:tar') then
  begin
    FMode := 'r';
    AStream.Position := 0;
    Data := ReadAllFromStream(AStream);
    if (M = 'r') or (M = 'r:gz') then
    begin
      if (Length(Data) >= 2) and (Data[0] = $1F) and
        (Data[1] = $8B) then
      begin
        try
          Data := GzipDecompressBytes(Data);
        except
          on E: Exception do
            raise EReadError.Create(SysUtils.Format(
              'file could not be opened successfully:' + #10 +
              '- method gz: ReadError(%s)' + #10 +
              '- method tar: ReadError(%s)',
              [PyReprStr(E.Message), PyReprStr('not a gzip file')]));
        end;
        ParseAll(Data, (M = 'r'));
      end
      else if M = 'r:gz' then
        raise EReadError.Create(
          'not a gzip file')
      else
      begin
        if Length(Data) = 0 then
          raise EReadError.Create(SysUtils.Format(
            'file could not be opened successfully:' + #10 +
            '- method gz: ReadError(%s)' + #10 +
            '- method tar: ReadError(%s)',
            [PyReprStr('empty file'), PyReprStr('empty file')]));
        ParseAll(Data, True);
      end;
    end
    else
      ParseAll(Data, False);
  end
  else if (M = 'w') or (M = 'w:') or (M = 'w:gz') or
    (M = 'w:tar') then
  begin
    FMode := 'w';
    FWriteGz := (M = 'w:gz');
    try
      AStream.Position := 0;
      AStream.Size := 0;
    except
      on E: Exception do
        ;
    end;
  end
  else
    raise EStreamError.Create(SysUtils.Format(
      'Unknown mode: %s', [PyReprStr(Mode)]));
end;

constructor TTarFile.CreateFromFile(const Filename: string;
  const Mode: string = 'r'; Format: Integer = TFmtPAX);
var
  FS: TFileStream;
  M: string;
begin
  M := Mode;
  if Pos('r', M) = 1 then
  begin
    if not FileExists(Filename) then
      raise EReadError.Create(SysUtils.Format(
        '[Errno 2] No such file or directory: %s',
        [PyReprStr(Filename)]));
    FS := TFileStream.Create(Filename,
      fmOpenRead or fmShareDenyNone);
  end
  else
    FS := TFileStream.Create(Filename, fmCreate);
  try
    CreateFromStream(FS, Mode, Format);
  except
    FS.Free;
    raise;
  end;
  FOwnStream := True;
  FOutName := Filename;
end;

constructor TTarFile.CreateFromBytes(const Data: TByteArray);
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  if Length(Data) > 0 then
    MS.WriteBuffer(Data[0], Length(Data));
  MS.Position := 0;
  try
    CreateFromStream(MS, 'r:');
  except
    MS.Free;
    raise;
  end;
  FOwnStream := True;
end;

destructor TTarFile.Destroy;
var
  I: Integer;
begin
  try
    Close;
  except
    on E: Exception do
      ;
  end;
  for I := 0 to High(FEntries) do
    FEntries[I].Info.Free;
  inherited Destroy;
end;

function TTarFile.GetClosed: Boolean;
begin
  Result := FClosed;
end;

function TTarFile.FindEntry(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FEntries) do
    if FEntries[I].Info.Name = Name then
      Exit(I);
end;

procedure TTarFile.GetMembers(out Members: TTarInfoArray);
var
  I: Integer;
begin
  Members := nil;
  SetLength(Members, Length(FEntries));
  for I := 0 to High(FEntries) do
    Members[I] := FEntries[I].Info;
end;

procedure TTarFile.GetNames(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FEntries));
  for I := 0 to High(FEntries) do
    Names[I] := FEntries[I].Info.Name;
end;

function TTarFile.GetMember(const Name: string): TTarInfo;
var
  Idx: Integer;
begin
  Idx := FindEntry(Name);
  if Idx < 0 then
    raise ETarError.Create(SysUtils.Format(
      'filename %s not found', [PyReprStr(Name)]));
  Result := FEntries[Idx].Info;
end;

function TTarFile.ExtractFileBytesInfo(
  const Info: TTarInfo): TByteArray;
var
  Idx, I: Integer;
begin
  Result := nil;
  Idx := -1;
  for I := 0 to High(FEntries) do
    if FEntries[I].Info = Info then
      Idx := I;
  if Idx < 0 then
    raise ETarError.Create(SysUtils.Format(
      'filename %s not found', [PyReprStr(Info.Name)]));
  if not Info.IsRegFile then
    Exit;
  if FMode = 'w' then
  begin
    Result := FEntries[Idx].PendingData;
    Exit;
  end;
  if (FEntries[Idx].DataOffset + FEntries[Idx].DataSize >
    Length(FReadData)) then
    raise EStreamError.Create('unexpected end of data');
  Result := Copy(FReadData, FEntries[Idx].DataOffset,
    Integer(FEntries[Idx].DataSize));
end;

function TTarFile.ExtractFileBytes(const Name: string): TByteArray;
begin
  Result := ExtractFileBytesInfo(GetMember(Name));
end;

procedure TTarFile.AddBytes(const Info: TTarInfo;
  const Data: TByteArray);
var
  CopyInfo: TTarInfo;
  K: Integer;
begin
  if FMode <> 'w' then
    raise EStreamError.Create('cannot add to read-mode archive');
  { clone: AddBytes does not take ownership of the caller's info }
  CopyInfo := TTarInfo.Create(Info.Name);
  CopyInfo.Size := Length(Data);
  CopyInfo.Mtime := Info.Mtime;
  CopyInfo.Mode := Info.Mode;
  CopyInfo.TypeFlag := Info.TypeFlag;
  CopyInfo.LinkName := Info.LinkName;
  CopyInfo.Uid := Info.Uid;
  CopyInfo.Gid := Info.Gid;
  CopyInfo.Uname := Info.Uname;
  CopyInfo.Gname := Info.Gname;
  SetLength(CopyInfo.PaxKeys, Length(Info.PaxKeys));
  SetLength(CopyInfo.PaxValues, Length(Info.PaxValues));
  for K := 0 to High(Info.PaxKeys) do
  begin
    CopyInfo.PaxKeys[K] := Info.PaxKeys[K];
    CopyInfo.PaxValues[K] := Info.PaxValues[K];
  end;
  SetLength(FEntries, Length(FEntries) + 1);
  FEntries[High(FEntries)].Info := CopyInfo;
  FEntries[High(FEntries)].DataOffset := 0;
  FEntries[High(FEntries)].DataSize := Length(Data);
  SetLength(FEntries[High(FEntries)].PendingData, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], FEntries[High(FEntries)].PendingData[0],
      Length(Data));
end;

procedure TTarFile.AddFile(const RealPath: string;
  const ArcName: string = '');

  procedure AddOne(const APath, AArc: string);
  var
    Info: TTarInfo;
    Data: TByteArray;
    FS: TFileStream;
    {$IFDEF UNIX}
    St: BaseUnix.Stat;
    IsDir: Boolean;
    {$ENDIF}
  begin
    Info := TTarInfo.Create(AArc);
    {$IFDEF UNIX}
    if BaseUnix.FpStat(APath, St) <> 0 then
      raise ETarError.Create(SysUtils.Format(
        '[Errno 2] No such file or directory: %s',
        [PyReprStr(APath)]));
    Info.Mode := Integer(St.st_mode and $FFFF);
    Info.Mtime := St.st_mtime;
    Info.Uid := Integer(St.st_uid);
    Info.Gid := Integer(St.st_gid);
    IsDir := (St.st_mode and $F000) = $4000;
    {$ELSE}
    IsDir := DirectoryExists(APath);
    {$ENDIF}
    if IsDir then
    begin
      if (Length(Info.Name) = 0) or
        (Info.Name[Length(Info.Name)] <> '/') then
        Info.Name := Info.Name + '/';
      Info.TypeFlag := '5';
      Info.Size := 0;
      AddBytes(Info, nil);
    end
    else
    begin
      FS := TFileStream.Create(APath,
        fmOpenRead or fmShareDenyNone);
      try
        SetLength(Data, FS.Size);
        if FS.Size > 0 then
          FS.ReadBuffer(Data[0], FS.Size);
      finally
        FS.Free;
      end;
      AddBytes(Info, Data);
    end;
  end;

  procedure Walk(const DirPath, DirArc: string);
  var
    SR: TSearchRec;
    Kids: TStringArray;
    I, J: Integer;
    Tmp, ChildArc: string;
  begin
    Kids := nil;
    if FindFirst(IncludeTrailingPathDelimiter(DirPath) + '*',
      faAnyFile, SR) = 0 then
    begin
      repeat
        if (SR.Name <> '.') and (SR.Name <> '..') then
        begin
          SetLength(Kids, Length(Kids) + 1);
          Kids[High(Kids)] := SR.Name;
        end;
      until FindNext(SR) <> 0;
      FindClose(SR);
    end;
    { sort kids (CPython order is OS-dependent; ours is sorted) }
    for I := 1 to High(Kids) do
    begin
      Tmp := Kids[I];
      J := I - 1;
      while (J >= 0) and (Kids[J] > Tmp) do
      begin
        Kids[J + 1] := Kids[J];
        Dec(J);
      end;
      Kids[J + 1] := Tmp;
    end;
    for I := 0 to High(Kids) do
    begin
      ChildArc := DirArc + Kids[I];
      if DirectoryExists(
        IncludeTrailingPathDelimiter(DirPath) + Kids[I]) then
      begin
        AddOne(IncludeTrailingPathDelimiter(DirPath) + Kids[I],
          ChildArc);
        Walk(IncludeTrailingPathDelimiter(DirPath) + Kids[I],
          ChildArc + '/');
      end
      else
        AddOne(IncludeTrailingPathDelimiter(DirPath) + Kids[I],
          ChildArc);
    end;
  end;

var
  Arc: string;
begin
  if FMode <> 'w' then
    raise EStreamError.Create('cannot add to read-mode archive');
  Arc := ArcName;
  if Arc = '' then
  begin
    Arc := RealPath;
    while (Length(Arc) > 0) and
      ((Arc[1] = '/') or (Arc[1] = '.')) do
      Delete(Arc, 1, 1);
    if Arc = '' then
      Arc := '.';
  end;
  if DirectoryExists(RealPath) then
  begin
    AddOne(RealPath, Arc);
    Walk(RealPath, Arc + '/');
  end
  else
    AddOne(RealPath, Arc);
end;

{ ---- serialization ---- }

function NeedsPax(const Info: TTarInfo): Boolean;
var
  Prefix: string;
begin
  Result := False;
  if HasNonAscii(Info.Name) or HasNonAscii(Info.LinkName) then
    Exit(True);
  if Length(Info.LinkName) > 100 then
    Exit(True);
  if not UstarSplitName(Info.Name, Prefix) then
    Exit(True);
  if Length(Info.PaxKeys) > 0 then
    Exit(True);
end;

procedure TTarFile.SerializeTo(const Dest: TStream);
var
  Archive: TByteArray;
  I, J: Integer;
  Info: TTarInfo;
  Block: TByteArray;
  Prefix, NameField: string;
  PaxData: TByteArray;
  PaxInfo, LongInfo: TTarInfo;
  Rec: string;
  K: Integer;
begin
  Archive := nil;
  for I := 0 to High(FEntries) do
  begin
    Info := FEntries[I].Info;
    Prefix := '';
    if (FFormat = TFmtPAX) and NeedsPax(Info) then
    begin
      PaxData := nil;
      if HasNonAscii(Info.Name) or (Length(Info.Name) > 100) or
        not UstarSplitName(Info.Name, Prefix) then
        AppendStrBytes(PaxData, PaxRecord('path', Info.Name));
      if HasNonAscii(Info.LinkName) or
        (Length(Info.LinkName) > 100) then
        AppendStrBytes(PaxData,
          PaxRecord('linkpath', Info.LinkName));
      for K := 0 to High(Info.PaxKeys) do
        AppendStrBytes(PaxData, PaxRecord(Info.PaxKeys[K],
          Info.PaxValues[K]));
      PaxInfo := TTarInfo.Create('PaxHeaders.0/' +
        Copy(Info.Name, 1, 80));
      PaxInfo.TypeFlag := 'x';
      PaxInfo.Size := Length(PaxData);
      PaxInfo.Mtime := Info.Mtime;
      BuildHeaderBlock(PaxInfo,
        Copy('PaxHeaders.0/' + Info.Name, 1, 100), '',
        False, Block);
      AppendBytes(Archive, Block);
      AppendBytes(Archive, PaxData);
      Pad512(Archive);
      PaxInfo.Free;
      NameField := Copy(Info.Name, 1, 100);
      BuildHeaderBlock(Info, NameField, '', False, Block);
    end
    else if FFormat = TFmtGNU then
    begin
      if Length(Info.Name) > 100 then
      begin
        LongInfo := TTarInfo.Create('././@LongLink');
        LongInfo.TypeFlag := 'L';
        AppendStrBytes(PaxData, Info.Name);
        AppendByteArr(PaxData, 0);
        LongInfo.Size := Length(PaxData);
        LongInfo.Mtime := Info.Mtime;
        BuildHeaderBlock(LongInfo, '././@LongLink', '', True, Block);
        AppendBytes(Archive, Block);
        AppendBytes(Archive, PaxData);
        Pad512(Archive);
        LongInfo.Free;
        NameField := Copy(Info.Name, 1, 100);
      end
      else
        NameField := Info.Name;
      BuildHeaderBlock(Info, NameField, '', True, Block);
    end
    else
    begin
      if not UstarSplitName(Info.Name, Prefix) then
        raise EStreamError.Create('name is too long');
      if Length(Info.LinkName) > 100 then
        raise EStreamError.Create('linkname is too long');
      NameField := Info.Name;
      if Prefix <> '' then
        NameField := Copy(Info.Name, Length(Prefix) + 2,
          Length(Info.Name) - Length(Prefix) - 1);
      BuildHeaderBlock(Info, NameField, Prefix, False, Block);
    end;
    AppendBytes(Archive, Block);
    if Length(FEntries[I].PendingData) > 0 then
      AppendBytes(Archive, FEntries[I].PendingData);
    Pad512(Archive);
  end;
  { two zero blocks + pad to 10240 }
  SetLength(Archive, Length(Archive) + 1024);
  for I := Length(Archive) - 1024 to High(Archive) do
    Archive[I] := 0;
  while (Length(Archive) mod 10240) <> 0 do
  begin
    SetLength(Archive, Length(Archive) + 512);
    for I := Length(Archive) - 512 to High(Archive) do
      Archive[I] := 0;
  end;
  if FWriteGz then
    Archive := GzipCompressBytes(Archive, 9, -1);
  if Length(Archive) > 0 then
    Dest.WriteBuffer(Archive[0], Length(Archive));
end;

procedure TTarFile.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FMode = 'w' then
  begin
    SerializeTo(FOutStream);
  end;
  if FOwnStream and Assigned(FOutStream) then
  begin
    FOutStream.Free;
    FOutStream := nil;
  end;
end;

end.
