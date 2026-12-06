unit tp_struct;

{ tp_struct - Turbo Pascal dialect struct subset (M9).

  Down-port subset of units/fpc/Struct/Struct.pas (itself a port of
  CPython Modules/_struct.c, 3.12 branch SHA 40533a4): binary
  pack/unpack over a bounded 256-byte buffer. Format engine
  supports prefixes < > ! = @ ('@' treated as '=' in this subset:
  standard sizes, no alignment padding — documented deviation),
  integer codes b B h H i I l L q Q, float codes f d, padding x,
  string s and Pascal string p. Half-float 'e' is a documented
  gap (bad char error). Values are a unified tp_Value list
  (kind-tagged) instead of the FPC unit's kind-split routines.

  Errors set tp_LastError codes:
    1 = bad format, 2 = wrong item count, 3 = integer out of
    range, 4 = buffer too small, 5 = size overflow

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxBytes = 256;
  tp_MaxValues = 32;
  tp_SErrNone = 0;
  tp_SErrBadFormat = 1;
  tp_SErrCount = 2;
  tp_SErrRange = 3;
  tp_SErrTooSmall = 4;
  tp_SErrOverflow = 5;

  tp_VKindInt = 0;
  tp_VKindUInt = 1;
  tp_VKindDouble = 2;
  tp_VKindBytes = 3;

type
  tp_ByteBuf = record
    Data: array[0..tp_MaxBytes - 1] of Byte;
    Count: Integer;
  end;

  tp_Value = record
    Kind: Integer;
    I: Int64;
    U: UInt64;
    F: Double;
    S: string[255];
  end;

  tp_ValueList = array[0..tp_MaxValues - 1] of tp_Value;

var
  tp_LastError: Integer;

function tp_CalcSize(Fmt: string): Integer;
function tp_Pack(Fmt: string; var Values: tp_ValueList;
  ValueCount: Integer; var OutBuf: tp_ByteBuf): Boolean;
function tp_Unpack(Fmt: string; var Data: tp_ByteBuf;
  Offset: Integer; var Values: tp_ValueList;
  var ValueCount: Integer): Boolean;
function tp_ByteAt(var B: tp_ByteBuf; Index: Integer): Byte;
function tp_BufAppendByte(var B: tp_ByteBuf; V: Byte): Boolean;

implementation

function tp_ByteAt(var B: tp_ByteBuf; Index: Integer): Byte;
begin
  tp_ByteAt := B.Data[Index];
end;

function tp_BufAppendByte(var B: tp_ByteBuf; V: Byte): Boolean;
begin
  if B.Count >= tp_MaxBytes then
    tp_BufAppendByte := False
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    tp_BufAppendByte := True;
  end;
end;

function IsDigitCh(C: Char): Boolean;
begin
  IsDigitCh := (C >= '0') and (C <= '9');
end;

function IsSpaceCh(C: Char): Boolean;
begin
  IsSpaceCh := C = ' ';
end;

function ScalarSize(Code: Char): Integer;
var
  R: Integer;
begin
  case Code of
    'b', 'B': R := 1;
    'h', 'H': R := 2;
    'i', 'I', 'l', 'L': R := 4;
    'q', 'Q': R := 8;
    'f': R := 4;
    'd': R := 8;
    else R := 0;
  end;
  ScalarSize := R;
end;

function IsIntCode(Code: Char): Boolean;
begin
  IsIntCode := Code in ['b', 'B', 'h', 'H', 'i', 'I', 'l', 'L', 'q', 'Q'];
end;

function IsFloatCode(Code: Char): Boolean;
begin
  IsFloatCode := (Code = 'f') or (Code = 'd');
end;

function IsUnsignedCode(Code: Char): Boolean;
begin
  IsUnsignedCode := Code in ['B', 'H', 'I', 'L', 'Q'];
end;

{ Parses one field at Fmt[I..]. Returns size consumed from format
  (including repeat digits), or -1 on bad format. Fills Code,
  RepeatCount (default 1; for s/p it is the field length). }
function ParseField(const Fmt: string; I: Integer;
  var Code: Char; var Rep: Integer;
  var Consumed: Integer): Boolean;
var
  HasRep: Boolean;
begin
  Rep := 0;
  HasRep := False;
  while (I <= Length(Fmt)) and IsDigitCh(Fmt[I]) do
  begin
    HasRep := True;
    Rep := Rep * 10 + (Ord(Fmt[I]) - Ord('0'));
    Inc(I);
  end;
  if I > Length(Fmt) then
  begin
    ParseField := False;
    Exit;
  end;
  Code := Fmt[I];
  Inc(I);
  if not HasRep then
    Rep := 1;
  if Code = 's' then
  begin
    { Rep is field length; no defaulting needed }
  end
  else if Code = 'p' then
  begin
    if not HasRep then
      Rep := 1;
  end
  else if (Code = 'x') or IsIntCode(Code) or IsFloatCode(Code) then
  begin
  end
  else
  begin
    ParseField := False;
    Exit;
  end;
  Consumed := I;
  ParseField := True;
end;

function FieldSize(Code: Char; Rep: Integer): Integer;
var
  R: Integer;
begin
  if Code = 'x' then
    R := Rep
  else if Code = 's' then
    R := Rep
  else if Code = 'p' then
    R := Rep
  else
    R := ScalarSize(Code) * Rep;
  FieldSize := R;
end;

procedure ParsePrefix(const Fmt: string; var BigEndian: Boolean;
  var Start: Integer);
begin
  BigEndian := False;
  Start := 1;
  if Length(Fmt) >= 1 then
  begin
    if Fmt[1] = '<' then
      Start := 2
    else if (Fmt[1] = '>') or (Fmt[1] = '!') then
    begin
      BigEndian := True;
      Start := 2;
    end
    else if (Fmt[1] = '=') or (Fmt[1] = '@') then
      Start := 2;
  end;
end;

function tp_CalcSize(Fmt: string): Integer;
var
  BigEndian: Boolean;
  I, Total, Consumed, Rep, FS: Integer;
  Code: Char;
  Ok: Boolean;
begin
  tp_LastError := tp_SErrNone;
  ParsePrefix(Fmt, BigEndian, I);
  Total := 0;
  Ok := True;
  while I <= Length(Fmt) do
  begin
    if IsSpaceCh(Fmt[I]) then
      Inc(I)
    else
    begin
      if not ParseField(Fmt, I, Code, Rep, Consumed) then
        Ok := False
      else
      begin
        FS := FieldSize(Code, Rep);
        Total := Total + FS;
        if Total > tp_MaxBytes then
          Ok := False;
        I := Consumed;
      end;
      if not Ok then
        I := Length(Fmt) + 1;
    end;
  end;
  if not Ok then
  begin
    tp_LastError := tp_SErrBadFormat;
    tp_CalcSize := -1;
  end
  else
    tp_CalcSize := Total;
end;

function ExpectedItems(const Fmt: string): Integer;
var
  BigEndian: Boolean;
  I, Total, Consumed, Rep: Integer;
  Code: Char;
  Ok: Boolean;
begin
  ParsePrefix(Fmt, BigEndian, I);
  Total := 0;
  Ok := True;
  while I <= Length(Fmt) do
  begin
    if IsSpaceCh(Fmt[I]) then
      Inc(I)
    else
    begin
      if not ParseField(Fmt, I, Code, Rep, Consumed) then
        Ok := False
      else
      begin
        if Code <> 'x' then
        begin
          if (Code = 's') or (Code = 'p') then
            Total := Total + 1
          else
            Total := Total + Rep;
        end;
        I := Consumed;
      end;
      if not Ok then
        I := Length(Fmt) + 1;
    end;
  end;
  ExpectedItems := Total;
end;

procedure PutUInt(var OutBuf: tp_ByteBuf; V: UInt64;
  Size: Integer; BigEndian: Boolean);
var
  I: Integer;
  B: Byte;
begin
  if BigEndian then
  begin
    for I := Size - 1 downto 0 do
    begin
      B := Byte((V shr (I * 8)) and $FF);
      tp_BufAppendByte(OutBuf, B);
    end;
  end
  else
  begin
    for I := 1 to Size do
    begin
      B := Byte(V and $FF);
      tp_BufAppendByte(OutBuf, B);
      V := V shr 8;
    end;
  end;
end;

function GetUInt(var Data: tp_ByteBuf; Offset: Integer;
  Size: Integer; BigEndian: Boolean): UInt64;
var
  I: Integer;
  R: UInt64;
begin
  R := 0;
  if BigEndian then
  begin
    for I := 0 to Size - 1 do
      R := (R shl 8) or Data.Data[Offset + I];
  end
  else
  begin
    for I := Size - 1 downto 0 do
      R := (R shl 8) or Data.Data[Offset + I];
  end;
  GetUInt := R;
end;

function SignExtend(V: UInt64; Size: Integer): Int64;
var
  Bits: Integer;
begin
  Bits := Size * 8;
  if Bits >= 64 then
    SignExtend := Int64(V)
  else if (V and (UInt64(1) shl (Bits - 1))) <> 0 then
    SignExtend := Int64(V) - Int64(UInt64(1) shl Bits)
  else
    SignExtend := Int64(V);
end;

function CheckSignedRange(V: Int64; Size: Integer): Boolean;
var
  Bits: Integer;
  MinV, MaxV: Int64;
begin
  Bits := Size * 8;
  if Bits >= 64 then
    CheckSignedRange := True
  else
  begin
    MaxV := Int64(UInt64(1) shl (Bits - 1)) - 1;
    MinV := -MaxV - 1;
    CheckSignedRange := (V >= MinV) and (V <= MaxV);
  end;
end;

function CheckUnsignedRange(V: UInt64; Size: Integer): Boolean;
begin
  if Size >= 8 then
    CheckUnsignedRange := True
  else
    CheckUnsignedRange := V < (UInt64(1) shl (Size * 8));
end;

function tp_Pack(Fmt: string; var Values: tp_ValueList;
  ValueCount: Integer; var OutBuf: tp_ByteBuf): Boolean;
var
  BigEndian: Boolean;
  I, Consumed, Rep, Expected, Idx, J, Size: Integer;
  Code: Char;
  Ok: Boolean;
  V: tp_Value;
  UV: UInt64;
  SV: Single;
  DV: Double;
  Bytes4: array[0..3] of Byte;
  Bytes8: array[0..7] of Byte;
  K: Integer;
begin
  tp_LastError := tp_SErrNone;
  OutBuf.Count := 0;
  tp_Pack := False;
  Expected := ExpectedItems(Fmt);
  { validate format first via CalcSize }
  if tp_CalcSize(Fmt) < 0 then
    Exit;
  if ValueCount <> Expected then
  begin
    tp_LastError := tp_SErrCount;
    Exit;
  end;
  ParsePrefix(Fmt, BigEndian, I);
  Idx := 0;
  Ok := True;
  while (I <= Length(Fmt)) and Ok do
  begin
    if IsSpaceCh(Fmt[I]) then
      Inc(I)
    else
    begin
      if not ParseField(Fmt, I, Code, Rep, Consumed) then
      begin
        tp_LastError := tp_SErrBadFormat;
        Ok := False;
      end
      else
      begin
        if Code = 'x' then
        begin
          for J := 1 to Rep do
            Ok := tp_BufAppendByte(OutBuf, 0) and Ok;
        end
        else if Code = 's' then
        begin
          V := Values[Idx];
          Inc(Idx);
          Size := Rep;
          for J := 1 to Size do
          begin
            if J <= Length(V.S) then
              Ok := tp_BufAppendByte(OutBuf, Byte(V.S[J])) and Ok
            else
              Ok := tp_BufAppendByte(OutBuf, 0) and Ok;
          end;
        end
        else if Code = 'p' then
        begin
          V := Values[Idx];
          Inc(Idx);
          Size := Rep;
          { length byte then bytes, total field size = Rep }
          if Size = 0 then
          begin
            tp_LastError := tp_SErrBadFormat;
            Ok := False;
          end
          else
          begin
            J := Length(V.S);
            if J > Size - 1 then
              J := Size - 1;
            Ok := tp_BufAppendByte(OutBuf, Byte(J)) and Ok;
            for K := 1 to J do
              Ok := tp_BufAppendByte(OutBuf, Byte(V.S[K])) and Ok;
            for K := J + 2 to Size do
              Ok := tp_BufAppendByte(OutBuf, 0) and Ok;
          end;
        end
        else if IsIntCode(Code) then
        begin
          Size := ScalarSize(Code);
          for J := 1 to Rep do
          begin
            V := Values[Idx];
            Inc(Idx);
            if IsUnsignedCode(Code) then
            begin
              if V.Kind = tp_VKindInt then
              begin
                if V.I < 0 then
                begin
                  tp_LastError := tp_SErrRange;
                  Ok := False;
                end
                else
                  UV := UInt64(V.I);
              end
              else
                UV := V.U;
              if Ok and not CheckUnsignedRange(UV, Size) then
              begin
                tp_LastError := tp_SErrRange;
                Ok := False;
              end;
            end
            else
            begin
              if V.Kind = tp_VKindUInt then
              begin
                UV := V.U;
                if Ok and not CheckUnsignedRange(UV, Size) then
                begin
                  tp_LastError := tp_SErrRange;
                  Ok := False;
                end
                else if Ok and (Size < 8) and
                    (UV > (UInt64(1) shl (Size * 8 - 1)) - 1) then
                begin
                  tp_LastError := tp_SErrRange;
                  Ok := False;
                end;
              end
              else
              begin
                UV := UInt64(V.I);
                if Ok and not CheckSignedRange(V.I, Size) then
                begin
                  tp_LastError := tp_SErrRange;
                  Ok := False;
                end;
              end;
            end;
            if Ok then
              PutUInt(OutBuf, UV, Size, BigEndian);
          end;
        end
        else if IsFloatCode(Code) then
        begin
          for J := 1 to Rep do
          begin
            V := Values[Idx];
            Inc(Idx);
            if Code = 'f' then
            begin
              SV := Single(V.F);
              Move(SV, Bytes4, 4);
              if BigEndian then
              begin
                for K := 3 downto 0 do
                  Ok := tp_BufAppendByte(OutBuf, Bytes4[K]) and Ok;
              end
              else
              begin
                for K := 0 to 3 do
                  Ok := tp_BufAppendByte(OutBuf, Bytes4[K]) and Ok;
              end;
            end
            else
            begin
              DV := V.F;
              Move(DV, Bytes8, 8);
              if BigEndian then
              begin
                for K := 7 downto 0 do
                  Ok := tp_BufAppendByte(OutBuf, Bytes8[K]) and Ok;
              end
              else
              begin
                for K := 0 to 7 do
                  Ok := tp_BufAppendByte(OutBuf, Bytes8[K]) and Ok;
              end;
            end;
          end;
        end;
        I := Consumed;
      end;
    end;
  end;
  if not Ok then
  begin
    if tp_LastError = tp_SErrNone then
      tp_LastError := tp_SErrTooSmall;
    OutBuf.Count := 0;
    Exit;
  end;
  tp_Pack := True;
end;

function tp_Unpack(Fmt: string; var Data: tp_ByteBuf;
  Offset: Integer; var Values: tp_ValueList;
  var ValueCount: Integer): Boolean;
var
  BigEndian: Boolean;
  I, Consumed, Rep, Idx, J, Size, Pos2: Integer;
  Code: Char;
  Ok: Boolean;
  V: tp_Value;
  UV: UInt64;
  SV: Single;
  DV: Double;
  Bytes4: array[0..3] of Byte;
  Bytes8: array[0..7] of Byte;
  K, L: Integer;
begin
  tp_LastError := tp_SErrNone;
  ValueCount := 0;
  tp_Unpack := False;
  if tp_CalcSize(Fmt) < 0 then
    Exit;
  if Offset < 0 then
  begin
    tp_LastError := tp_SErrTooSmall;
    Exit;
  end;
  ParsePrefix(Fmt, BigEndian, I);
  Pos2 := Offset;
  Idx := 0;
  Ok := True;
  while (I <= Length(Fmt)) and Ok do
  begin
    if IsSpaceCh(Fmt[I]) then
      Inc(I)
    else
    begin
      if not ParseField(Fmt, I, Code, Rep, Consumed) then
      begin
        tp_LastError := tp_SErrBadFormat;
        Ok := False;
      end
      else
      begin
        Size := FieldSize(Code, Rep);
        if Pos2 + Size > Data.Count then
        begin
          tp_LastError := tp_SErrTooSmall;
          Ok := False;
        end
        else if Code = 'x' then
        begin
          Pos2 := Pos2 + Rep;
        end
        else if Code = 's' then
        begin
          V.Kind := tp_VKindBytes;
          V.S := '';
          for J := 0 to Rep - 1 do
            V.S := V.S + Chr(Data.Data[Pos2 + J]);
          Values[Idx] := V;
          Inc(Idx);
          Pos2 := Pos2 + Rep;
        end
        else if Code = 'p' then
        begin
          V.Kind := tp_VKindBytes;
          V.S := '';
          if Rep > 0 then
          begin
            L := Data.Data[Pos2];
            if L > Rep - 1 then
              L := Rep - 1;
            for J := 1 to L do
              V.S := V.S + Chr(Data.Data[Pos2 + J]);
          end;
          Values[Idx] := V;
          Inc(Idx);
          Pos2 := Pos2 + Rep;
        end
        else if IsIntCode(Code) then
        begin
          Size := ScalarSize(Code);
          for J := 1 to Rep do
          begin
            UV := GetUInt(Data, Pos2, Size, BigEndian);
            if IsUnsignedCode(Code) then
            begin
              V.Kind := tp_VKindUInt;
              V.U := UV;
              V.I := Int64(UV);
            end
            else
            begin
              V.Kind := tp_VKindInt;
              V.I := SignExtend(UV, Size);
              V.U := UV;
            end;
            Values[Idx] := V;
            Inc(Idx);
            Pos2 := Pos2 + Size;
          end;
        end
        else if IsFloatCode(Code) then
        begin
          if Code = 'f' then
          begin
            for K := 0 to 3 do
              if BigEndian then
                Bytes4[K] := Data.Data[Pos2 + 3 - K]
              else
                Bytes4[K] := Data.Data[Pos2 + K];
            Move(Bytes4, SV, 4);
            V.Kind := tp_VKindDouble;
            V.F := Double(SV);
            Values[Idx] := V;
            Inc(Idx);
            Pos2 := Pos2 + 4;
          end
          else
          begin
            for K := 0 to 7 do
              if BigEndian then
                Bytes8[K] := Data.Data[Pos2 + 7 - K]
              else
                Bytes8[K] := Data.Data[Pos2 + K];
            Move(Bytes8, DV, 8);
            V.Kind := tp_VKindDouble;
            V.F := DV;
            Values[Idx] := V;
            Inc(Idx);
            Pos2 := Pos2 + 8;
          end;
        end;
        I := Consumed;
      end;
    end;
  end;
  if not Ok then
    Exit;
  ValueCount := Idx;
  tp_Unpack := True;
end;

end.
