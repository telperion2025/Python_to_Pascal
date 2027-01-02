program test_VmSeq;

{ Console test runner for VmSeq: set and frozenset, dict and its views and
  iterators, enumerate, reversed, map, filter and zip. Exits 0 on success,
  1 on failure.

  The expected values are the output of CPython 3.12.13 (python3.12 -V)
  run with PYTHONHASHSEED=0 (src/pyvmseq_goldens.py): PyHash uses the
  same zero secret, so the hash of a str and with it the order of a set
  are the same as CPython's.

  VmNum, VmText and VmExc are not written yet, so MakeShims puts the slots
  of int, bool, float, str and None and the exception types in place, as
  those units will do. Delete MakeShims and its routines when they are
  written. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, BigNum, PyHash, VmCore, VmTypes, VmSeq;

var
  PassCount, FailCount: Integer;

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

procedure CheckStr(const Got, Expected, What: string);
begin
  if Got = Expected then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
    WriteLn('  got:      ', Got);
    WriteLn('  expected: ', Expected);
  end;
end;

{ ---- interim shims, until VmNum, VmText and VmExc are written ---- }

function ExcNew(T: TVmType; const A: TArgs): TRef;
var
  E: TVmExc;
  Refs: TRefs;
  I: Integer;
begin
  E := TVmExc.Create(T);
  Result := E;
  SetLength(Refs, A.Total);
  for I := 0 to A.N - 1 do
    Refs[I] := A.Arg(I);
  for I := 0 to A.NKw - 1 do
    Refs[A.N + I] := A.Arg(A.N + I);
  E.Args := NewTuple(Refs);
  E.Track;
end;

function MakeExc(const Name: string; Base: TVmType): TVmType;
var
  T: TVmType;
begin
  T := NewStatic(Name, Base, TVmExc, [tfBase]);
  T.S[sNew] := @ExcNew;
  ReadyType(T);
  Result := T;
end;

function IntHashShim(S: TVmObj): Int64;
begin
  if TVmInt(S).IsBig then
    Result := PyHash.HashBigInt(TVmInt(S).Big)
  else
    Result := PyHash.HashInt(TVmInt(S).V);
end;

function IntRichShim(A, B: TVmObj; Op: Integer): TRef;
var
  VA, VB: Int64;
begin
  if not (B is TVmInt) then
    Exit(NotImplO);
  VA := TVmInt(A).V;
  VB := TVmInt(B).V;
  case Op of
    opLt: Result := NewBool(VA < VB);
    opLe: Result := NewBool(VA <= VB);
    opEq: Result := NewBool(VA = VB);
    opNe: Result := NewBool(VA <> VB);
    opGt: Result := NewBool(VA > VB);
    opGe: Result := NewBool(VA >= VB);
  else
    Result := NotImplO;
  end;
end;

function IntReprShim(S: TVmObj): TRef;
begin
  Result := NewStr(IntToStr(TVmInt(S).V));
end;

function IntBoolShim(S: TVmObj): Boolean;
begin
  Result := TVmInt(S).V <> 0;
end;

{ int arithmetic, until VmNum is written: the slice and range code of
  VmSeq calls Binary with nbAdd/nbSub/nbMul/nbFloorDiv/nbMod on ints }
function IntAddShim(A, B: TVmObj): TRef;
begin
  if not (A is TVmInt) or not (B is TVmInt) then
    Exit(NotImplO);
  Result := NewInt(TVmInt(A).V + TVmInt(B).V);
end;

function IntSubShim(A, B: TVmObj): TRef;
begin
  if not (A is TVmInt) or not (B is TVmInt) then
    Exit(NotImplO);
  Result := NewInt(TVmInt(A).V - TVmInt(B).V);
end;

function IntMulShim(A, B: TVmObj): TRef;
begin
  if not (A is TVmInt) or not (B is TVmInt) then
    Exit(NotImplO);
  Result := NewInt(TVmInt(A).V * TVmInt(B).V);
end;

function IntFloorDivShim(A, B: TVmObj): TRef;
var
  VA, VB: Int64;
begin
  if not (A is TVmInt) or not (B is TVmInt) then
    Exit(NotImplO);
  VA := TVmInt(A).V;
  VB := TVmInt(B).V;
  if VB = 0 then
    raise ErrOf(exZeroDivisionError, 'integer division or modulo by zero');
  if (VA < 0) <> (VB < 0) then
    Result := NewInt(-((-VA + VB - 1) div VB))
  else
    Result := NewInt(VA div VB);
end;

function IntModShim(A, B: TVmObj): TRef;
var
  VA, VB, R: Int64;
begin
  if not (A is TVmInt) or not (B is TVmInt) then
    Exit(NotImplO);
  VA := TVmInt(A).V;
  VB := TVmInt(B).V;
  if VB = 0 then
    raise ErrOf(exZeroDivisionError, 'integer division or modulo by zero');
  R := VA mod VB;
  if (R < 0) <> (VB < 0) then
    Inc(R, VB);
  Result := NewInt(R);
end;

function BoolReprShim(S: TVmObj): TRef;
begin
  if TVmInt(S).V <> 0 then
    Result := NewStr('True')
  else
    Result := NewStr('False');
end;

function StrReprShim(S: TVmObj): TRef;
begin
  { only for the simple texts of this test }
  Result := NewStr('''' + TVmStr(S).S + '''');
end;

function StrRichShim(A, B: TVmObj; Op: Integer): TRef;
var
  SA, SB: string;
begin
  if not IsStr(B) then
    Exit(NotImplO);
  SA := TVmStr(A).S;
  SB := TVmStr(B).S;
  case Op of
    opLt: Result := NewBool(SA < SB);
    opLe: Result := NewBool(SA <= SB);
    opEq: Result := NewBool(SA = SB);
    opNe: Result := NewBool(SA <> SB);
    opGt: Result := NewBool(SA > SB);
    opGe: Result := NewBool(SA >= SB);
  else
    Result := NotImplO;
  end;
end;

function StrLenShim(S: TVmObj): Int64;
begin
  Result := TVmStr(S).Len;
end;

function StrBoolShim(S: TVmObj): Boolean;
begin
  Result := TVmStr(S).Len <> 0;
end;

function StrItemShim(S: TVmObj; I: Int64): TRef;
begin
  if (I < 0) or (I >= TVmStr(S).Len) then
    raise IndexErr('string index out of range');
  Result := NewStr(Copy(TVmStr(S).S, I + 1, 1));
end;

function FloatBoolShim(S: TVmObj): Boolean;
begin
  Result := TVmFloat(S).V <> 0;
end;

function NoneReprShim(S: TVmObj): TRef;
begin
  Result := NewStr('None');
end;

procedure MakeShims;
begin
  { the exceptions, until VmExc is written }
  exBaseException := MakeExc('BaseException', tyObject);
  exException := MakeExc('Exception', exBaseException);
  exTypeError := MakeExc('TypeError', exException);
  exValueError := MakeExc('ValueError', exException);
  exAttributeError := MakeExc('AttributeError', exException);
  exLookupError := MakeExc('LookupError', exException);
  exKeyError := MakeExc('KeyError', exLookupError);
  exIndexError := MakeExc('IndexError', exLookupError);
  exRuntimeError := MakeExc('RuntimeError', exException);
  exRecursionError := MakeExc('RecursionError', exRuntimeError);
  exOverflowError := MakeExc('OverflowError', exException);
  exSystemError := MakeExc('SystemError', exException);
  exStopIteration := MakeExc('StopIteration', exException);
  exMemoryError := MakeExc('MemoryError', exException);
  exNotImplementedError := MakeExc('NotImplementedError', exException);
  exZeroDivisionError := MakeExc('ZeroDivisionError', exException);
  { int and bool, until VmNum is written }
  tyInt.S[sHash] := @IntHashShim;
  tyInt.S[sRich] := @IntRichShim;
  tyInt.S[sRepr] := @IntReprShim;
  tyInt.S[nbBool] := @IntBoolShim;
  tyInt.S[nbAdd] := @IntAddShim;
  tyInt.S[nbSub] := @IntSubShim;
  tyInt.S[nbMul] := @IntMulShim;
  tyInt.S[nbFloorDiv] := @IntFloorDivShim;
  tyInt.S[nbMod] := @IntModShim;
  tyBool.S[sHash] := @IntHashShim;
  tyBool.S[sRich] := @IntRichShim;
  tyBool.S[sRepr] := @BoolReprShim;
  tyBool.S[nbBool] := @IntBoolShim;
  tyBool.S[nbAdd] := @IntAddShim;
  tyBool.S[nbSub] := @IntSubShim;
  tyBool.S[nbMul] := @IntMulShim;
  tyBool.S[nbFloorDiv] := @IntFloorDivShim;
  tyBool.S[nbMod] := @IntModShim;
  { str, until VmText is written }
  tyStr.S[sRepr] := @StrReprShim;
  tyStr.S[sRich] := @StrRichShim;
  tyStr.S[sqLen] := @StrLenShim;
  tyStr.S[nbBool] := @StrBoolShim;
  tyStr.S[sqItem] := @StrItemShim;
  { float and None }
  tyFloat.S[nbBool] := @FloatBoolShim;
  tyNone.S[sRepr] := @NoneReprShim;
end;

{ ---- helpers ---- }

function StrRefs(const Items: array of string): TRefs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := NewStr(Items[I]);
end;

function IntRefs(const Items: array of Int64): TRefs;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := NewInt(Items[I]);
end;

function RangeRefs(Lo, Hi: Int64): TRefs;
var
  I: Int64;
begin
  Result := nil;
  SetLength(Result, Hi - Lo);
  for I := Lo to Hi - 1 do
    Result[I - Lo] := NewInt(I);
end;

{ a list of strings }
function LStr(const Items: array of string): TRef;
begin
  Result := ListOf(StrRefs(Items));
end;

{ a list of ints }
function LInt(const Items: array of Int64): TRef;
begin
  Result := ListOf(IntRefs(Items));
end;

{ a set of strings }
function SStr(const Items: array of string): TRef;
begin
  Result := SetOf(Ob(LStr(Items)), False);
end;

{ a set of ints }
function SInt(const Items: array of Int64): TRef;
begin
  Result := SetOf(Ob(LInt(Items)), False);
end;

{ the items of an iterable as a list, printed }
function ListText(O: TVmObj): string;
begin
  Result := ReprS(Ob(ListOf(ToRefs(O))));
end;

{ str(E) of a Python exception, as CPython prints it }
function ExcText(E: EVmError): string;
var
  X: TVmExc;
begin
  X := E.Exc;
  if (X.Args <> nil) and (TupleOf(X.Args).Count > 0) then
  begin
    if X.Typ = exKeyError then
      Exit(ReprS(TupleOf(X.Args).Item(0)));
    Exit(StrS(TupleOf(X.Args).Item(0)));
  end;
  Result := '';
end;

{ a dict from alternating keys and values }
function DictOfPairs(const Items: array of TVmObj): TRef;
var
  D: TRef;
  I: Integer;
begin
  D := NewDict;
  I := 0;
  while I + 1 < Length(Items) do
  begin
    DictOf(D).Put(Items[I], Items[I + 1]);
    Inc(I, 2);
  end;
  Result := D;
end;

function SDict: TRef;
begin
  Result := DictOfPairs([Ob(NewStr('a')), Ob(NewInt(1)),
    Ob(NewStr('b')), Ob(NewInt(2)), Ob(NewStr('c')), Ob(NewInt(3))]);
end;

{ native functions for map and filter }
function PlusOne(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewInt(IntVal(A.Arg(0)) + 1);
end;

function Plus(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewInt(IntVal(A.Arg(0)) + IntVal(A.Arg(1)));
end;

function IsBig(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewBool(IntVal(A.Arg(0)) > 1);
end;

{ ---- checks for the sort, the stack guard, sizeof and __reduce__ ---- }

var
  SortTarget, SortOther: TRef;
  SortKeyCalls: Integer;
  SortKeyLens: string;
  FakeIter, FakeReversed: TRef;

{ the key is called for every element, also for one }
function KeyCount(S: TVmObj; const A: TArgs): TRef;
begin
  Inc(SortKeyCalls);
  Result := A.Arg(0);
end;

{ while the list sorts, it is empty }
function KeyLen(S: TVmObj; const A: TArgs): TRef;
begin
  SortKeyLens := SortKeyLens + IntToStr(LenOf(Ob(SortTarget))) + ' ';
  Result := A.Arg(0);
end;

{ a sort inside a key function, of another list }
function KeySortOther(S: TVmObj; const A: TArgs): TRef;
begin
  SortListKey(TVmList(Ob(SortOther)), nil, False);
  Result := A.Arg(0);
end;

{ a sort inside a key function, of the list being sorted }
function KeySortSame(S: TVmObj; const A: TArgs): TRef;
begin
  SortListKey(TVmList(Ob(SortTarget)), nil, False);
  Result := A.Arg(0);
end;

{ a key that raises }
function KeyRaise(S: TVmObj; const A: TArgs): TRef;
begin
  if IntVal(A.Arg(0)) = 1 then
    raise ValueErr('boom');
  Result := A.Arg(0);
end;

{ a key that changes the list being sorted }
function KeyAppend(S: TVmObj; const A: TArgs): TRef;
begin
  TVmList(Ob(SortTarget)).Append(Ob(NewInt(9)));
  Result := A.Arg(0);
end;

{ a repr that calls repr again: endless recursion }
function LoopRepr(S: TVmObj): TRef;
begin
  Result := VmCore.Repr(S);
end;

{ a sequence without __reversed__, for the reversed object }
function SeqLenShim(S: TVmObj): Int64;
begin
  Result := 3;
end;

function SeqItemShim(S: TVmObj; I: Int64): TRef;
begin
  if (I < 0) or (I >= 3) then
    raise IndexErr('sequence index out of range');
  Result := NewInt(I);
end;

function DummyCall(F: TVmObj; const A: TArgs): TRef;
begin
  Result := NoneO;
end;

{ a builtins module for ImportModule, with iter and reversed }
function FakeImport(const Name: string): TRef;
var
  M: TRef;
begin
  M := NewModule(Name);
  InstDict(Ob(M)).PutS('iter', Ob(FakeIter));
  InstDict(Ob(M)).PutS('reversed', Ob(FakeReversed));
  Result := M;
end;

{ call the sort method with a key function }
procedure SortWithKey(L: TRef; Key: TRef);
var
  Refs: TRefs;
  Ar: TArgs;
  M, Res: TRef;
begin
  M := GetAttrS(Ob(L), 'sort');
  SetLength(Refs, 1);
  Refs[0] := Key;
  Ar := MakeArgs(Refs, 0, TupleOf(StrTuple(['key'])));
  Res := Call(Ob(M), Ar);
end;

{ the I-th element of a tuple }
function ItemOf(R: TRef; I: Integer): TRef;
begin
  Result := TupleOf(R).Item(I);
end;

{ a tuple of ints }
function TInt(const Items: array of Int64): TRef;
begin
  Result := NewTuple(IntRefs(Items));
end;

{ ---- sort stress tests: merges of two runs, 64 to 5000 items ---- }

{ a list of N items: list(range(N div 2, N)) + list(range(N div 2)),
  the pattern of sortstress.py kind==1; the two runs do not overlap }
procedure SortStressTwoRuns(N: Integer; Rev: Boolean);
var
  L: TRef;
  Refs: TRefs;
  K, Half: Integer;
  Ok: Boolean;
  V: Int64;
begin
  Half := N div 2;
  SetLength(Refs, N);
  for K := 0 to N - Half - 1 do
    Refs[K] := NewInt(Half + K);
  for K := N - Half to N - 1 do
    Refs[K] := NewInt(K - (N - Half));
  L := ListOf(Refs);
  SortListKey(TVmList(Ob(L)), nil, Rev);
  Ok := TVmList(Ob(L)).Count = N;
  if Ok then
  begin
    K := 0;
    while (K < N) and Ok do
    begin
      V := IntVal(Ob(TVmList(Ob(L)).A[K]));
      if Rev then
      begin
        if V <> N - 1 - K then
          Ok := False;
      end
      else
      begin
        if V <> K then
          Ok := False;
      end;
      Inc(K);
    end;
  end;
  Check(Ok, 'sort_stress_two_runs_' + IntToStr(N) +
    '_' + IntToStr(Ord(Rev)));
end;

{ a pseudo-random list of N items, sorted and verified }
procedure SortStressRandom(N: Integer; Seed: Int64; Rev: Boolean);
var
  L: TRef;
  Refs: TRefs;
  J: Integer;
  S: Int64;
  Ok: Boolean;
  Prev, Cur: Int64;
begin
  S := Seed;
  SetLength(Refs, N);
  for J := 0 to N - 1 do
  begin
    S := (S * 1103515245 + 12345) mod 2147483648;
    Refs[J] := NewInt((S shr 8) mod (N + 1));
  end;
  L := ListOf(Refs);
  SortListKey(TVmList(Ob(L)), nil, Rev);
  Ok := TVmList(Ob(L)).Count = N;
  if Ok and (N > 1) then
  begin
    Prev := IntVal(Ob(TVmList(Ob(L)).A[0]));
    for J := 1 to N - 1 do
    begin
      Cur := IntVal(Ob(TVmList(Ob(L)).A[J]));
      if Rev then
      begin
        if Cur > Prev then
        begin
          Ok := False;
          Break;
        end;
      end
      else
      begin
        if Cur < Prev then
        begin
          Ok := False;
          Break;
        end;
      end;
      Prev := Cur;
    end;
  end;
  Check(Ok, 'sort_stress_random_' + IntToStr(N) +
    '_' + IntToStr(Ord(Rev)));
end;

var
  S, S2, T, T2, F, D, D2, R, M: TRef;
  LO: TVmType;
  Ar: TArgs;
  Refs: TRefs;
  I: Int64;

begin
  PassCount := 0;
  FailCount := 0;
  InitCore;
  InitTypes;
  InitSeq;
  MakeShims;

  { ---- sets ---- }
  S := SStr(['a', 'b', 'c', 'd', 'e']);
  CheckStr(ListText(Ob(S)), '[''d'', ''b'', ''c'', ''a'', ''e'']',
    'set_order');
  Check(LenOf(Ob(S)) = 5, 'set_len');
  Check(Contains(Ob(S), Ob(NewStr('a'))), 'set_has_a');
  Check(not Contains(Ob(S), Ob(NewStr('z'))), 'set_has_z');
  CheckStr(ReprS(Ob(S)), '{''d'', ''b'', ''c'', ''a'', ''e''}', 'set_repr');
  S2 := SStr(['c', 'd', 'e', 'f', 'g']);
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbOr))),
    '[''d'', ''f'', ''g'', ''b'', ''c'', ''a'', ''e'']', 'set_or');
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbAnd))),
    '[''d'', ''e'', ''c'']', 'set_and');
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbSub))),
    '[''a'', ''b'']', 'set_sub');
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbXor))),
    '[''f'', ''a'', ''g'', ''b'']', 'set_xor');
  CheckStr(ListText(Ob(CallMethod(Ob(S), 'union', [Ob(S2)]))),
    '[''d'', ''f'', ''g'', ''b'', ''c'', ''a'', ''e'']', 'set_union_m');
  CheckStr(ListText(Ob(CallMethod(Ob(S), 'intersection', [Ob(S2)]))),
    '[''d'', ''e'', ''c'']', 'set_inter_m');
  CheckStr(ListText(Ob(CallMethod(Ob(S), 'difference', [Ob(S2)]))),
    '[''a'', ''b'']', 'set_diff_m');
  CheckStr(ListText(Ob(CallMethod(Ob(S), 'symmetric_difference',
    [Ob(S2)]))), '[''f'', ''a'', ''g'', ''b'']', 'set_symdiff_m');
  Check(Truth(Ob(CallMethod(Ob(S), 'issubset', [Ob(S2)]))) = False,
    'set_issubset');
  Check(Truth(Ob(CallMethod(Ob(S), 'issuperset', [Ob(S2)]))) = False,
    'set_issuperset');
  Check(Truth(Ob(CallMethod(Ob(S), 'isdisjoint', [Ob(S2)]))) = False,
    'set_isdisjoint');
  Check(Truth(Ob(RichCompare(Ob(S), Ob(S2), opEq))) = False, 'set_eq');
  Check(Truth(Ob(RichCompare(Ob(S), Ob(S2), opNe))) = True, 'set_ne');
  Check(Truth(Ob(RichCompare(Ob(S), Ob(S2), opLt))) = False, 'set_lt');
  Check(Truth(Ob(RichCompare(Ob(S), Ob(SStr(['a', 'b', 'c', 'd', 'e',
    'f'])), opLe))) = True, 'set_le');
  Check(Truth(Ob(RichCompare(Ob(S), Ob(SStr(['a', 'b'])), opGt))) = True,
    'set_gt');
  Check(Truth(Ob(RichCompare(Ob(S), Ob(SStr(['a', 'b', 'c'])), opGe)))
    = True, 'set_ge');
  T := SetOf(Ob(S), False);
  CallMethod(Ob(T), 'add', [Ob(NewStr('z'))]);
  CheckStr(ListText(Ob(T)), '[''d'', ''c'', ''a'', ''z'', ''e'', ''b'']',
    'set_add');
  CallMethod(Ob(T), 'discard', [Ob(NewStr('a'))]);
  CheckStr(ListText(Ob(T)), '[''d'', ''c'', ''z'', ''e'', ''b'']',
    'set_discard');
  CallMethod(Ob(T), 'discard', [Ob(NewStr('qq'))]);
  CheckStr(ListText(Ob(T)), '[''d'', ''c'', ''z'', ''e'', ''b'']',
    'set_discard_missing');
  Check(Truth(Ob(RichCompare(Ob(CallMethod(Ob(T), 'copy', [])), Ob(T),
    opEq))), 'set_copy_eq');
  CheckStr(ReprS(Ob(CallMethod(Ob(S), 'pop', []))), '''d''', 'set_pop');
  CheckStr(ReprS(Ob(S)), '{''b'', ''c'', ''a'', ''e''}', 'set_pop_repr');
  try
    CallMethod(Ob(NewSet(False)), 'pop', []);
    Check(False, 'set_pop_empty raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''pop from an empty set''', 'set_pop_empty');
  end;
  try
    CallMethod(Ob(S), 'remove', [Ob(NewStr('qq'))]);
    Check(False, 'set_remove_missing raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''qq''', 'set_remove_missing');
  end;
  { int keys: resize and merge keep the order of CPython }
  S := SetOf(Ob(ListOf(RangeRefs(0, 20))), False);
  CheckStr(ListText(Ob(S)),
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, ' +
    '18, 19]', 'set_int_order');
  S2 := SetOf(Ob(ListOf(RangeRefs(10, 30))), False);
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbOr))),
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, ' +
    '18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]', 'set_int_or');
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbAnd))),
    '[10, 11, 12, 13, 14, 15, 16, 17, 18, 19]', 'set_int_and');
  CheckStr(ListText(Ob(Binary(Ob(S), Ob(S2), nbSub))),
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9]', 'set_int_sub');
  T := SetOf(Ob(ListOf(RangeRefs(0, 5))), False);
  CallMethod(Ob(T), 'update', [Ob(S)]);
  CheckStr(ListText(Ob(T)),
    '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, ' +
    '18, 19]', 'set_int_update');
  Check(IntVal(Ob(CallMethod(Ob(NewSet(False)), '__sizeof__', [])))
    = 200, 'set_sizeof_empty');
  Check(IntVal(Ob(CallMethod(Ob(SetOf(Ob(ListOf(RangeRefs(0, 9))),
    False)), '__sizeof__', []))) = 712, 'set_sizeof_9');
  Check(IntVal(Ob(CallMethod(Ob(S), '__sizeof__', []))) = 2248,
    'set_sizeof_20');
  { frozenset }
  F := SetOf(Ob(LStr(['a', 'b', 'c'])), True);
  CheckStr(ReprS(Ob(F)), 'frozenset({''c'', ''a'', ''b''})',
    'frozenset_repr');
  CheckStr(IntToStr(HashOf(Ob(F))), '8636088911049444515',
    'frozenset_hash');
  CheckStr(IntToStr(HashOf(Ob(SetOf(Ob(ListOf(RangeRefs(0, 10))),
    True)))), '3895031357313128696', 'frozenset_hash_ints');
  SetLength(Refs, 1);
  Refs[0] := F;
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyFrozenSet), Ar);
  Check(Ob(R) = Ob(F), 'frozenset_idem');
  CheckStr(ListText(Ob(Binary(Ob(F),
    Ob(SetOf(Ob(LStr(['c', 'd'])), True)), nbOr))),
    '[''d'', ''c'', ''a'', ''b'']', 'frozenset_or');
  Check(Truth(Ob(RichCompare(Ob(F), Ob(SStr(['a', 'b', 'c'])), opEq))),
    'frozenset_eq_set');
  { set iterator }
  CheckStr(ListText(Ob(Iter(Ob(SStr(['a', 'b', 'c']))))),
    '[''c'', ''a'', ''b'']', 'setiter_list');
  S := SStr(['a', 'b', 'c']);
  R := Iter(Ob(S));
  IterNext(Ob(R));
  CallMethod(Ob(S), 'add', [Ob(NewStr('z'))]);
  try
    IterNext(Ob(R));
    Check(False, 'setiter_changed raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'Set changed size during iteration',
        'setiter_changed');
  end;
  try
    HashOf(Ob(SStr(['a'])));
    Check(False, 'set_unhashable raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'unhashable type: ''set''', 'set_unhashable');
  end;
  try
    SetOf(Ob(LInt([1])), False);
    Check(True, 'set_unhashable_add placeholder');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'unhashable type: ''list''',
        'set_unhashable_add');
  end;
  F := SetOf(Ob(LStr(['a'])), True);
  S := NewSet(False);
  TVmSet(Ob(S)).Add(Ob(F));
  Check(Contains(Ob(S), Ob(F)), 'set_contains_frozenset');

  { ---- dicts ---- }
  D := SDict;
  CheckStr(ListText(Ob(D)), '[''a'', ''b'', ''c'']', 'dict_order');
  CheckStr(ListText(Ob(CallMethod(Ob(D), 'values', []))), '[1, 2, 3]',
    'dict_values');
  CheckStr(ListText(Ob(CallMethod(Ob(D), 'items', []))),
    '[(''a'', 1), (''b'', 2), (''c'', 3)]', 'dict_items');
  CheckStr(ReprS(Ob(D)), '{''a'': 1, ''b'': 2, ''c'': 3}', 'dict_repr');
  Check(LenOf(Ob(D)) = 3, 'dict_len');
  Check(IntVal(Ob(GetItem(Ob(D), Ob(NewStr('a'))))) = 1, 'dict_get_a');
  Check(Ob(CallMethod(Ob(D), 'get', [Ob(NewStr('z'))])) = NoneO,
    'dict_get_z');
  Check(IntVal(Ob(CallMethod(Ob(D), 'get', [Ob(NewStr('z')),
    Ob(NewInt(9))]))) = 9, 'dict_get_z9');
  Check(Contains(Ob(D), Ob(NewStr('a'))), 'dict_contains');
  Check(not Contains(Ob(D), Ob(NewStr('z'))), 'dict_contains_z');
  D2 := DictOfPairs([Ob(NewStr('b')), Ob(NewInt(20)),
    Ob(NewStr('d')), Ob(NewInt(4))]);
  CheckStr(ReprS(Ob(Binary(Ob(D), Ob(D2), nbOr))),
    '{''a'': 1, ''b'': 20, ''c'': 3, ''d'': 4}', 'dict_or');
  Check(Truth(Ob(RichCompare(Ob(D), Ob(SDict), opEq))), 'dict_eq');
  Check(Truth(Ob(RichCompare(Ob(D), Ob(D2), opNe))), 'dict_ne');
  D2 := SDict;
  R := InPlace(Ob(D2), Ob(DictOfPairs([Ob(NewStr('b')), Ob(NewInt(20)),
    Ob(NewStr('d')), Ob(NewInt(4))])), nbOr);
  CheckStr(ReprS(Ob(R)), '{''a'': 1, ''b'': 20, ''c'': 3, ''d'': 4}',
    'dict_ior');
  D2 := SDict;
  CallMethod(Ob(D2), 'update', [Ob(DictOfPairs([Ob(NewStr('x')),
    Ob(NewInt(9))]))]);
  CheckStr(ReprS(Ob(D2)), '{''a'': 1, ''b'': 2, ''c'': 3, ''x'': 9}',
    'dict_update_dict');
  D2 := SDict;
  CallMethod(Ob(D2), 'update', [Ob(ListOf(
    [Tuple2(Ob(NewStr('x')), Ob(NewInt(9))),
     Tuple2(Ob(NewStr('y')), Ob(NewInt(8)))]))]);
  CheckStr(ReprS(Ob(D2)),
    '{''a'': 1, ''b'': 2, ''c'': 3, ''x'': 9, ''y'': 8}',
    'dict_update_pairs');
  D2 := SDict;
  M := GetAttrS(Ob(D2), 'update');
  SetLength(Refs, 1);
  Refs[0] := NewInt(9);
  Ar := MakeArgs(Refs, 0, TupleOf(StrTuple(['x'])));
  Call(Ob(M), Ar);
  CheckStr(ReprS(Ob(D2)), '{''a'': 1, ''b'': 2, ''c'': 3, ''x'': 9}',
    'dict_update_kw');
  R := CallMethod(Ob(tyDict), 'fromkeys',
    [Ob(LStr(['a', 'b'])), Ob(NewInt(7))]);
  CheckStr(ReprS(Ob(R)), '{''a'': 7, ''b'': 7}', 'dict_fromkeys');
  R := CallMethod(Ob(tyDict), 'fromkeys', [Ob(LStr(['a', 'b']))]);
  CheckStr(ReprS(Ob(R)), '{''a'': None, ''b'': None}',
    'dict_fromkeys_none');
  D2 := SDict;
  Check(IntVal(Ob(CallMethod(Ob(D2), 'setdefault', [Ob(NewStr('z')),
    Ob(NewInt(5))]))) = 5, 'dict_setdefault');
  Check(IntVal(Ob(CallMethod(Ob(D2), 'setdefault', [Ob(NewStr('a')),
    Ob(NewInt(5))]))) = 1, 'dict_setdefault_there');
  D2 := SDict;
  Check(IntVal(Ob(CallMethod(Ob(D2), 'pop', [Ob(NewStr('b'))]))) = 2,
    'dict_pop');
  Check(IntVal(Ob(CallMethod(Ob(D2), 'pop', [Ob(NewStr('zz')),
    Ob(NewInt(42))]))) = 42, 'dict_pop_default');
  try
    CallMethod(Ob(D2), 'pop', [Ob(NewStr('zz'))]);
    Check(False, 'dict_pop_missing raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''zz''', 'dict_pop_missing');
  end;
  D2 := SDict;
  CheckStr(ReprS(Ob(CallMethod(Ob(D2), 'popitem', []))), '(''c'', 3)',
    'dict_popitem');
  CheckStr(ReprS(Ob(CallMethod(Ob(D2), 'popitem', []))), '(''b'', 2)',
    'dict_popitem2');
  try
    CallMethod(Ob(NewDict), 'popitem', []);
    Check(False, 'dict_popitem_empty raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''popitem(): dictionary is empty''',
        'dict_popitem_empty');
  end;
  try
    GetItem(Ob(SDict), Ob(NewStr('zz')));
    Check(False, 'dict_missing raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''zz''', 'dict_missing');
  end;
  D2 := DictOfPairs([Ob(NewStr('a')), Ob(NewInt(1))]);
  SetItem(Ob(D2), Ob(NewStr('a')), nil);
  CheckStr(ReprS(Ob(D2)), '{}', 'dict_del');
  try
    SetItem(Ob(D2), Ob(NewStr('a')), nil);
    Check(False, 'dict_del_missing raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''a''', 'dict_del_missing');
  end;
  Check(IntVal(Ob(CallMethod(Ob(NewDict), '__sizeof__', []))) = 48,
    'dict_sizeof_empty');
  Check(IntVal(Ob(CallMethod(Ob(DictOfPairs([Ob(NewStr('a')),
    Ob(NewInt(1))])), '__sizeof__', []))) = 168, 'dict_sizeof_1str');
  D2 := NewDict;
  for I := 0 to 4 do
    DictOf(D2).Put(Ob(NewInt(I)), Ob(NewInt(I)));
  Check(IntVal(Ob(CallMethod(Ob(D2), '__sizeof__', []))) = 208,
    'dict_sizeof_5int');
  for I := 5 to 9 do
    DictOf(D2).Put(Ob(NewInt(I)), Ob(NewInt(I)));
  Check(IntVal(Ob(CallMethod(Ob(D2), '__sizeof__', []))) = 336,
    'dict_sizeof_10int');
  D2 := SDict;
  CallMethod(Ob(D2), 'clear', []);
  CheckStr(ReprS(Ob(D2)), '{}', 'dict_clear');

  { ---- dict views ---- }
  D := SDict;
  R := CallMethod(Ob(D), 'keys', []);
  CheckStr(ListText(Ob(R)), '[''a'', ''b'', ''c'']', 'keys_list');
  CheckStr(ReprS(Ob(R)), 'dict_keys([''a'', ''b'', ''c''])', 'keys_repr');
  Check(LenOf(Ob(R)) = 3, 'keys_len');
  Check(Contains(Ob(R), Ob(NewStr('a'))), 'keys_contains');
  Check(Truth(Ob(RichCompare(Ob(R), Ob(SStr(['a', 'b', 'c'])), opEq))),
    'keys_eq_set');
  CheckStr(ReprS(Ob(Binary(Ob(R), Ob(SStr(['a', 'x'])), nbAnd))),
    '{''a''}', 'keys_and');
  CheckStr(ListText(Ob(Binary(Ob(R), Ob(SStr(['x'])), nbOr))),
    '[''c'', ''a'', ''x'', ''b'']', 'keys_or');
  CheckStr(ReprS(Ob(Binary(Ob(R), Ob(SStr(['a'])), nbSub))),
    '{''c'', ''b''}', 'keys_sub');
  CheckStr(ListText(Ob(Binary(Ob(R), Ob(SStr(['a', 'x'])), nbXor))),
    '[''c'', ''x'', ''b'']', 'keys_xor');
  Check(Truth(Ob(CallMethod(Ob(R), 'isdisjoint',
    [Ob(SStr(['x', 'y']))]))), 'keys_isdisjoint');
  CheckStr(ListText(Ob(CallMethod(Ob(R), '__reversed__', []))),
    '[''c'', ''b'', ''a'']', 'keys_reversed');
  Check(Truth(Ob(RichCompare(Ob(R), Ob(SStr(['a', 'b', 'c', 'x'])),
    opLt))), 'keys_lt');
  M := GetAttrS(Ob(R), 'mapping');
  CheckStr(Ob(M).Typ.Name, 'mappingproxy', 'keys_mapping');
  R := CallMethod(Ob(D), 'items', []);
  CheckStr(ListText(Ob(R)), '[(''a'', 1), (''b'', 2), (''c'', 3)]',
    'items_list');
  CheckStr(ReprS(Ob(R)),
    'dict_items([(''a'', 1), (''b'', 2), (''c'', 3)])', 'items_repr');
  Check(Contains(Ob(R), Ob(Tuple2(Ob(NewStr('a')), Ob(NewInt(1))))),
    'items_contains');
  Check(not Contains(Ob(R), Ob(Tuple2(Ob(NewStr('a')), Ob(NewInt(2))))),
    'items_contains_no');
  T := SetOf(Ob(ListOf(
    [Tuple2(Ob(NewStr('a')), Ob(NewInt(1))),
     Tuple2(Ob(NewStr('b')), Ob(NewInt(2))),
     Tuple2(Ob(NewStr('c')), Ob(NewInt(3)))])), False);
  Check(Truth(Ob(RichCompare(Ob(R), Ob(T), opEq))), 'items_eq_set');
  T := SetOf(Ob(ListOf(
    [Tuple2(Ob(NewStr('a')), Ob(NewInt(1))),
     Tuple2(Ob(NewStr('x')), Ob(NewInt(9)))])), False);
  CheckStr(ReprS(Ob(Binary(Ob(R), Ob(T), nbAnd))), '{(''a'', 1)}',
    'items_and');
  CheckStr(ListText(Ob(CallMethod(Ob(R), '__reversed__', []))),
    '[(''c'', 3), (''b'', 2), (''a'', 1)]', 'items_reversed');
  R := CallMethod(Ob(D), 'values', []);
  CheckStr(ListText(Ob(R)), '[1, 2, 3]', 'values_list');
  CheckStr(ReprS(Ob(R)), 'dict_values([1, 2, 3])', 'values_repr');
  CheckStr(ListText(Ob(CallMethod(Ob(R), '__reversed__', []))),
    '[3, 2, 1]', 'values_reversed');

  { ---- dict iterators ---- }
  D := SDict;
  CheckStr(ListText(Ob(Iter(Ob(D)))), '[''a'', ''b'', ''c'']',
    'dict_iter');
  R := Iter(Ob(D));
  IterNext(Ob(R));
  DictOf(D).PutS('new', Ob(NewInt(9)));
  try
    IterNext(Ob(R));
    Check(False, 'dictiter_changed raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'dictionary changed size during iteration',
        'dictiter_changed');
  end;
  DictOf(D).DelS('new');
  D := SDict;
  R := Iter(Ob(D));
  Check(IntVal(Ob(CallMethod(Ob(R), '__length_hint__', []))) = 3,
    'dictiter_hint');
  IterNext(Ob(R));
  Check(IntVal(Ob(CallMethod(Ob(R), '__length_hint__', []))) = 2,
    'dictiter_hint2');
  CheckStr(ListText(Ob(CallMethod(Ob(D), '__reversed__', []))),
    '[''c'', ''b'', ''a'']', 'dict_reversed');
  D2 := SDict;
  try
    CallMethod(Ob(D2), 'update', [Ob(ListOf(
      [Tuple3(Ob(NewStr('a')), Ob(NewInt(1)), Ob(NewInt(2)))]))]);
    Check(False, 'dict_update_len raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'dictionary update sequence element #0 has length 3; 2 is ' +
        'required', 'dict_update_len');
  end;
  D2 := SDict;
  try
    CallMethod(Ob(D2), 'update', [Ob(LInt([7]))]);
    Check(False, 'dict_update_seq raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'cannot convert dictionary update sequence element #0 to a ' +
        'sequence', 'dict_update_seq');
  end;
  { DictMergeCall: f(**O) with a key that is there already }
  D := NewDict;
  DictOf(D).PutS('a', Ob(NewInt(1)));
  D2 := NewDict;
  DictOf(D2).PutS('a', Ob(NewInt(2)));
  M := NewNative('f', @PlusOne, mkAny);
  { a native answers __qualname__ with its name, so FuncStr sees f() }
  try
    DictMergeCall(DictOf(D), Ob(D2), Ob(M));
    Check(False, 'dict_mergecall raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'f() got multiple values for keyword argument ''a''',
        'dict_mergecall');
  end;

  { ---- enumerate ---- }
  SetLength(Refs, 1);
  Refs[0] := LStr(['a', 'b', 'c']);
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyEnumerate), Ar);
  CheckStr(ListText(Ob(R)), '[(0, ''a''), (1, ''b''), (2, ''c'')]',
    'enum_list');
  SetLength(Refs, 2);
  Refs[0] := LStr(['a', 'b']);
  Refs[1] := NewInt(5);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyEnumerate), Ar);
  CheckStr(ListText(Ob(R)), '[(5, ''a''), (6, ''b'')]', 'enum_start');
  SetLength(Refs, 2);
  Refs[0] := LStr(['a', 'b']);
  Refs[1] := NewInt(7);
  Ar := MakeArgs(Refs, 1, TupleOf(StrTuple(['start'])));
  R := Call(Ob(tyEnumerate), Ar);
  CheckStr(ListText(Ob(R)), '[(7, ''a''), (8, ''b'')]', 'enum_start_kw');
  SetLength(Refs, 1);
  Refs[0] := NewStr('ab');
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyEnumerate), Ar);
  CheckStr(ListText(Ob(R)), '[(0, ''a''), (1, ''b'')]', 'enum_tuple');
  try
    Ar := MakeArgs(nil, 0, nil);
    Call(Ob(tyEnumerate), Ar);
    Check(False, 'enum_noargs raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'enumerate() missing required argument ''iterable''',
        'enum_noargs');
  end;
  try
    SetLength(Refs, 3);
    Refs[0] := LStr([]);
    Refs[1] := NewInt(1);
    Refs[2] := NewInt(2);
    Ar := MakeArgs(Refs, 3, nil);
    Call(Ob(tyEnumerate), Ar);
    Check(False, 'enum_toomany raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'enumerate() takes at most 2 arguments (3 given)',
        'enum_toomany');
  end;
  try
    SetLength(Refs, 2);
    Refs[0] := LStr([]);
    Refs[1] := NewInt(1);
    Ar := MakeArgs(Refs, 1, TupleOf(StrTuple(['bad'])));
    Call(Ob(tyEnumerate), Ar);
    Check(False, 'enum_badkw raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        '''bad'' is an invalid keyword argument for enumerate()',
        'enum_badkw');
  end;

  { ---- reversed ---- }
  SetLength(Refs, 1);
  Refs[0] := LInt([1, 2, 3]);
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  CheckStr(ListText(Ob(R)), '[3, 2, 1]', 'rev_list');
  Refs[0] := NewTuple(StrRefs(['a', 'b']));
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  CheckStr(ListText(Ob(R)), '[''b'', ''a'']', 'rev_tuple');
  Refs[0] := NewStr('abc');
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  CheckStr(ListText(Ob(R)), '[''c'', ''b'', ''a'']', 'rev_str');
  Refs[0] := LInt([1, 2, 3]);
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  Check(IntVal(Ob(CallMethod(Ob(R), '__length_hint__', []))) = 3,
    'rev_hint');
  IterNext(Ob(R));
  Check(IntVal(Ob(CallMethod(Ob(R), '__length_hint__', []))) = 2,
    'rev_hint2');
  try
    Refs[0] := NewInt(1);
    Ar := MakeArgs(Refs, 1, nil);
    Call(Ob(tyReversed), Ar);
    Check(False, 'rev_notrev raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), '''int'' object is not reversible',
        'rev_notrev');
  end;
  Refs[0] := NewRange(Ob(NewInt(0)), Ob(NewInt(4)), Ob(NewInt(1)));
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  CheckStr(ListText(Ob(R)), '[3, 2, 1, 0]', 'rev_range');

  { ---- map, filter, zip ---- }
  M := NewNative('plusone', @PlusOne, mkAny);
  SetLength(Refs, 2);
  Refs[0] := M;
  Refs[1] := LInt([1, 2, 3]);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyMap), Ar);
  CheckStr(ListText(Ob(R)), '[2, 3, 4]', 'map_list');
  M := NewNative('plus', @Plus, mkAny);
  SetLength(Refs, 3);
  Refs[0] := M;
  Refs[1] := LInt([1, 2]);
  Refs[2] := LInt([10, 20]);
  Ar := MakeArgs(Refs, 3, nil);
  R := Call(Ob(tyMap), Ar);
  CheckStr(ListText(Ob(R)), '[11, 22]', 'map_multi');
  SetLength(Refs, 3);
  Refs[0] := M;
  Refs[1] := LInt([1, 2, 3]);
  Refs[2] := LInt([10, 20]);
  Ar := MakeArgs(Refs, 3, nil);
  R := Call(Ob(tyMap), Ar);
  CheckStr(ListText(Ob(R)), '[11, 22]', 'map_short');
  try
    SetLength(Refs, 1);
    Refs[0] := M;
    Ar := MakeArgs(Refs, 1, nil);
    Call(Ob(tyMap), Ar);
    Check(False, 'map_noargs raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'map() must have at least two arguments.',
        'map_noargs');
  end;
  SetLength(Refs, 2);
  Refs[0] := NoneO;
  Refs[1] := ListOf(
    [NewInt(0), NewInt(1), NewStr(''), NewStr('a'), NewFloat(0.0),
     NewInt(2)]);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyFilter), Ar);
  CheckStr(ListText(Ob(R)), '[1, ''a'', 2]', 'filter_none');
  M := NewNative('isbig', @IsBig, mkAny);
  SetLength(Refs, 2);
  Refs[0] := M;
  Refs[1] := LInt([1, 2, 3]);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyFilter), Ar);
  CheckStr(ListText(Ob(R)), '[2, 3]', 'filter_func');
  SetLength(Refs, 2);
  Refs[0] := tyBool;
  Refs[1] := LInt([0, 1, 2]);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyFilter), Ar);
  CheckStr(ListText(Ob(R)), '[1, 2]', 'filter_bool');
  SetLength(Refs, 2);
  Refs[0] := LInt([1, 2]);
  Refs[1] := LStr(['a', 'b']);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyZip), Ar);
  CheckStr(ListText(Ob(R)), '[(1, ''a''), (2, ''b'')]', 'zip_list');
  SetLength(Refs, 2);
  Refs[0] := LInt([1, 2, 3]);
  Refs[1] := LStr(['a', 'b']);
  Ar := MakeArgs(Refs, 2, nil);
  R := Call(Ob(tyZip), Ar);
  CheckStr(ListText(Ob(R)), '[(1, ''a''), (2, ''b'')]', 'zip_uneven');
  Ar := MakeArgs(nil, 0, nil);
  R := Call(Ob(tyZip), Ar);
  CheckStr(ListText(Ob(R)), '[]', 'zip_empty');
  SetLength(Refs, 1);
  Refs[0] := LInt([1, 2]);
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyZip), Ar);
  CheckStr(ListText(Ob(R)), '[(1,), (2,)]', 'zip_one');
  { zip with strict }
  SetLength(Refs, 3);
  Refs[0] := LInt([1, 2]);
  Refs[1] := LStr(['a']);
  Refs[2] := TrueO;
  Ar := MakeArgs(Refs, 2, TupleOf(StrTuple(['strict'])));
  R := Call(Ob(tyZip), Ar);
  try
    ToRefs(Ob(R));
    Check(False, 'zip_strict_short raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'zip() argument 2 is shorter than argument 1',
        'zip_strict_short');
  end;
  SetLength(Refs, 3);
  Refs[0] := LInt([1]);
  Refs[1] := LStr(['a', 'b']);
  Refs[2] := TrueO;
  Ar := MakeArgs(Refs, 2, TupleOf(StrTuple(['strict'])));
  R := Call(Ob(tyZip), Ar);
  try
    ToRefs(Ob(R));
    Check(False, 'zip_strict_long raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'zip() argument 2 is longer than argument 1', 'zip_strict_long');
  end;
  SetLength(Refs, 3);
  Refs[0] := LInt([1, 2]);
  Refs[1] := LStr(['a', 'b', 'c']);
  Refs[2] := TrueO;
  Ar := MakeArgs(Refs, 2, TupleOf(StrTuple(['strict'])));
  R := Call(Ob(tyZip), Ar);
  try
    ToRefs(Ob(R));
    Check(False, 'zip_strict_long2 raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'zip() argument 2 is longer than argument 1',
        'zip_strict_long2');
  end;
  SetLength(Refs, 3);
  Refs[0] := LInt([1, 2]);
  Refs[1] := LStr(['a', 'b']);
  Refs[2] := TrueO;
  Ar := MakeArgs(Refs, 2, TupleOf(StrTuple(['strict'])));
  R := Call(Ob(tyZip), Ar);
  CheckStr(ListText(Ob(R)), '[(1, ''a''), (2, ''b'')]', 'zip_strict_ok');
  try
    SetLength(Refs, 2);
    Refs[0] := LInt([1]);
    Refs[1] := TrueO;
    Ar := MakeArgs(Refs, 1, TupleOf(StrTuple(['bad'])));
    Call(Ob(tyZip), Ar);
    Check(False, 'zip_badkw raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        '''bad'' is an invalid keyword argument for zip()', 'zip_badkw');
  end;

  { ---- tuple, list, slice and range ---- }
  CheckStr(ReprS(Ob(EmptyTuple)), '()', 'tuple_repr_empty');
  CheckStr(ReprS(Ob(TInt([1]))), '(1,)', 'tuple_repr_1');
  CheckStr(ReprS(Ob(TInt([1, 2, 3]))), '(1, 2, 3)', 'tuple_repr_3');
  T := TInt([1, 2]);
  T2 := TInt([3, 4]);
  CheckStr(ReprS(Ob(Binary(Ob(T), Ob(T2), nbAdd))), '(1, 2, 3, 4)',
    'tuple_concat');
  CheckStr(ReprS(Ob(Binary(Ob(T), Ob(NewInt(3)), nbMul))),
    '(1, 2, 1, 2, 1, 2)', 'tuple_repeat');
  T := TInt([1, 2, 3]);
  Check(IntVal(Ob(GetItem(Ob(T), Ob(NewInt(0))))) = 1, 'tuple_getitem0');
  Check(IntVal(Ob(GetItem(Ob(T), Ob(NewInt(-1))))) = 3,
    'tuple_getitem_neg');
  CheckStr(ReprS(Ob(GetItem(Ob(T), Ob(NewSlice(Ob(NewInt(1)),
    Ob(NewInt(2)), nil))))), '(2,)', 'tuple_slice_1_2');
  T := TInt([1, 2, 3, 4, 5]);
  CheckStr(ReprS(Ob(GetItem(Ob(T), Ob(NewSlice(nil, nil,
    Ob(NewInt(2))))))), '(1, 3, 5)', 'tuple_slice_step2');
  CheckStr(ReprS(Ob(GetItem(Ob(T), Ob(NewSlice(nil, nil,
    Ob(NewInt(-1))))))), '(5, 4, 3, 2, 1)', 'tuple_slice_rev');
  Check(LenOf(Ob(TInt([1, 2, 3]))) = 3, 'tuple_len');
  Check(Contains(Ob(TInt([1, 2, 3])), Ob(NewInt(2))), 'tuple_contains_2');
  Check(not Contains(Ob(TInt([1, 2, 3])), Ob(NewInt(5))),
    'tuple_contains_5');
  Check(CompareBool(Ob(TInt([1, 2, 3])), Ob(TInt([1, 2, 3])), opEq),
    'tuple_eq');
  Check(not CompareBool(Ob(TInt([1, 2, 3])), Ob(TInt([1, 2, 4])), opEq),
    'tuple_ne');
  Check(CompareBool(Ob(TInt([1, 2])), Ob(TInt([1, 3])), opLt), 'tuple_lt');
  Check(HashOf(Ob(EmptyTuple)) = 5740354900026072187, 'tuple_hash_empty');
  Check(HashOf(Ob(TInt([1, 2, 3]))) = 529344067295497451,
    'tuple_hash_123');
  T := TInt([1, 2, 3]);
  CheckStr(ListText(Ob(Iter(Ob(T)))), '[1, 2, 3]', 'tuple_iter');
  R := CallMethod(Ob(T), 'index', [Ob(NewInt(2))]);
  Check(IntVal(Ob(R)) = 1, 'tuple_index_method');
  R := CallMethod(Ob(TInt([1, 2, 3, 2])), 'count', [Ob(NewInt(2))]);
  Check(IntVal(Ob(R)) = 2, 'tuple_count_method');
  try
    R := Binary(Ob(TInt([1, 2])), Ob(LInt([3])), nbAdd);
    Check(False, 'tuple_add_list raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'can only concatenate tuple (not "list") to tuple',
        'tuple_add_list');
  end;
  try
    R := GetItem(Ob(TInt([1, 2, 3])), Ob(NewInt(5)));
    Check(False, 'tuple_getitem_error raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'tuple index out of range',
        'tuple_getitem_error');
  end;

  CheckStr(ReprS(Ob(NewList)), '[]', 'list_repr_empty');
  CheckStr(ReprS(Ob(LInt([1, 2, 3]))), '[1, 2, 3]', 'list_repr_3');
  CheckStr(ReprS(Ob(Binary(Ob(LInt([1, 2])), Ob(LInt([3, 4])), nbAdd))),
    '[1, 2, 3, 4]', 'list_concat');
  CheckStr(ReprS(Ob(Binary(Ob(LInt([1, 2])), Ob(NewInt(3)), nbMul))),
    '[1, 2, 1, 2, 1, 2]', 'list_repeat');
  T := LInt([3, 1, 2]);
  SortListKey(TVmList(Ob(T)), nil, False);
  CheckStr(ListText(Ob(T)), '[1, 2, 3]', 'list_sort');
  T := LInt([3, 1, 2]);
  SortListKey(TVmList(Ob(T)), nil, True);
  CheckStr(ListText(Ob(T)), '[3, 2, 1]', 'list_sort_reverse');
  T := LInt([5, 2, 8, 1, 9, 3, 7, 4, 6, 0]);
  SortListKey(TVmList(Ob(T)), nil, False);
  CheckStr(ListText(Ob(T)), '[0, 1, 2, 3, 4, 5, 6, 7, 8, 9]',
    'list_sort_10');
  T := LInt([42, 7, 99, 13, 55, 21, 88, 3, 64, 30, 17, 76, 2, 91, 38, 60,
    11, 84, 26, 49, 95, 8, 33, 71, 19, 57, 4, 80, 24, 68, 15, 93, 36, 62,
    9, 77, 29, 52, 96, 1, 44, 85, 22, 65, 12, 90, 35, 58, 5, 73]);
  SortListKey(TVmList(Ob(T)), nil, False);
  CheckStr(ListText(Ob(T)),
    '[1, 2, 3, 4, 5, 7, 8, 9, 11, 12, 13, 15, 17, 19, 21, 22, 24, 26, ' +
    '29, 30, 33, 35, 36, 38, 42, 44, 49, 52, 55, 57, 58, 60, 62, 64, 65, ' +
    '68, 71, 73, 76, 77, 80, 84, 85, 88, 90, 91, 93, 95, 96, 99]',
    'list_sort_50');
  T := LInt([1, 2, 3]);
  R := CallMethod(Ob(T), 'append', [Ob(NewInt(4))]);
  CheckStr(ListText(Ob(T)), '[1, 2, 3, 4]', 'list_append');
  R := CallMethod(Ob(T), 'pop', []);
  Check(IntVal(Ob(R)) = 4, 'list_pop');
  CheckStr(ListText(Ob(Iter(Ob(LInt([1, 2, 3]))))), '[1, 2, 3]',
    'list_iter');
  T := LInt([1, 2, 3]);
  R := CallMethod(Ob(T), 'extend', [Ob(LInt([4, 5]))]);
  CheckStr(ListText(Ob(T)), '[1, 2, 3, 4, 5]', 'list_extend');
  R := CallMethod(Ob(T), 'insert', [Ob(NewInt(0)), Ob(NewInt(99))]);
  CheckStr(ListText(Ob(T)), '[99, 1, 2, 3, 4, 5]', 'list_insert');
  R := CallMethod(Ob(T), 'pop', [Ob(NewInt(0))]);
  Check(IntVal(Ob(R)) = 99, 'list_pop0');
  R := CallMethod(Ob(T), 'reverse', []);
  CheckStr(ListText(Ob(T)), '[5, 4, 3, 2, 1]', 'list_reverse');
  R := CallMethod(Ob(T), 'count', [Ob(NewInt(3))]);
  Check(IntVal(Ob(R)) = 1, 'list_count');
  R := CallMethod(Ob(T), 'index', [Ob(NewInt(4))]);
  Check(IntVal(Ob(R)) = 1, 'list_index');
  R := CallMethod(Ob(T), 'remove', [Ob(NewInt(3))]);
  CheckStr(ListText(Ob(T)), '[5, 4, 2, 1]', 'list_remove');
  R := CallMethod(Ob(T), 'clear', []);
  CheckStr(ListText(Ob(T)), '[]', 'list_clear');
  T := LInt([1, 2, 3]);
  R := CallMethod(Ob(T), 'copy', []);
  CheckStr(ListText(Ob(R)), '[1, 2, 3]', 'list_copy');

  T := NewSlice(Ob(NewInt(1)), Ob(NewInt(5)), Ob(NewInt(2)));
  CheckStr(ReprS(Ob(T)), 'slice(1, 5, 2)', 'slice_repr_1');
  Check(IntVal(Ob(TVmSlice(Ob(T)).Start)) = 1, 'slice_start');
  T := NewSlice(nil, nil, nil);
  R := CallMethod(Ob(T), 'indices', [Ob(NewInt(10))]);
  CheckStr(ReprS(Ob(R)), '(0, 10, 1)', 'slice_indices_1');
  T := NewSlice(nil, Ob(NewInt(5)), nil);
  CheckStr(ReprS(Ob(T)), 'slice(None, 5, None)', 'slice_repr_2');
  T := NewSlice(Ob(NewInt(1)), Ob(NewInt(5)), nil);
  CheckStr(ReprS(Ob(T)), 'slice(1, 5, None)', 'slice_repr_3');
  T := NewSlice(nil, nil, nil);
  CheckStr(ReprS(Ob(T)), 'slice(None, None, None)', 'slice_repr_4');
  T := NewSlice(Ob(NewInt(1)), Ob(NewInt(5)), Ob(NewInt(2)));
  R := CallMethod(Ob(T), 'indices', [Ob(NewInt(10))]);
  CheckStr(ReprS(Ob(R)), '(1, 5, 2)', 'slice_indices_2');
  T := NewSlice(nil, nil, Ob(NewInt(-1)));
  R := CallMethod(Ob(T), 'indices', [Ob(NewInt(10))]);
  CheckStr(ReprS(Ob(R)), '(9, -1, -1)', 'slice_indices_3');
  T := NewSlice(Ob(NewInt(-3)), nil, nil);
  R := CallMethod(Ob(T), 'indices', [Ob(NewInt(10))]);
  CheckStr(ReprS(Ob(R)), '(7, 10, 1)', 'slice_indices_4');

  T := NewRange(Ob(NewInt(0)), Ob(NewInt(5)), Ob(NewInt(1)));
  CheckStr(ReprS(Ob(T)), 'range(0, 5)', 'range_repr');
  Check(LenOf(Ob(T)) = 5, 'range_len');
  CheckStr(ListText(Ob(Iter(Ob(T)))), '[0, 1, 2, 3, 4]', 'range_iter');
  Check(IntVal(Ob(GetItem(Ob(T), Ob(NewInt(0))))) = 0, 'range_getitem');
  Check(Contains(Ob(T), Ob(NewInt(3))), 'range_contains');
  Check(HashOf(Ob(T)) = 5795932985296280846, 'range_hash');

  { ---- the sort of listobject.c ---- }
  { the key is called for a list of one element }
  SortKeyCalls := 0;
  T := ListOf([NewInt(5)]);
  SortWithKey(T, NewNative('key', @KeyCount, mkOne));
  Check(SortKeyCalls = 1, 'sort_key_one_called');
  CheckStr(ListText(Ob(T)), '[5]', 'sort_key_one_list');

  { while the list sorts, it is empty }
  SortTarget := ListOf([NewInt(3), NewInt(1), NewInt(2)]);
  SortKeyLens := '';
  SortWithKey(SortTarget, NewNative('key', @KeyLen, mkOne));
  CheckStr(SortKeyLens, '0 0 0 ', 'sort_len_during');
  CheckStr(ListText(Ob(SortTarget)), '[1, 2, 3]', 'sort_len_sorted');

  { a sort inside a key function, of another list }
  SortOther := ListOf([NewInt(2), NewInt(1)]);
  T := ListOf([NewInt(3), NewInt(1), NewInt(2)]);
  SortWithKey(T, NewNative('key', @KeySortOther, mkOne));
  CheckStr(ListText(Ob(SortOther)), '[1, 2]', 'sort_nested_other');
  CheckStr(ListText(Ob(T)), '[1, 2, 3]', 'sort_nested_other_main');

  { a sort inside a key function, of the list being sorted }
  SortTarget := ListOf([NewInt(3), NewInt(1), NewInt(2)]);
  SortWithKey(SortTarget, NewNative('key', @KeySortSame, mkOne));
  CheckStr(ListText(Ob(SortTarget)), '[1, 2, 3]', 'sort_nested_same');

  { a key that raises: the items are back unchanged }
  T := ListOf([NewInt(3), NewInt(1), NewInt(2)]);
  try
    SortWithKey(T, NewNative('key', @KeyRaise, mkOne));
    Check(False, 'sort_key_raises raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'boom', 'sort_key_raises');
  end;
  CheckStr(ListText(Ob(T)), '[3, 1, 2]', 'sort_key_raises_list');

  { a key that changes the list: 'list modified during sort', and the
    sorted items are back }
  SortTarget := ListOf([NewInt(3), NewInt(1), NewInt(2)]);
  try
    SortWithKey(SortTarget, NewNative('key', @KeyAppend, mkOne));
    Check(False, 'sort_changed raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E), 'list modified during sort', 'sort_changed');
  end;
  CheckStr(ListText(Ob(SortTarget)), '[1, 2, 3]', 'sort_changed_list');

  { ---- sort stress: merges of two runs, 64 to 5000 items ---- }
  SortStressTwoRuns(64, False);
  SortStressTwoRuns(64, True);
  SortStressTwoRuns(100, False);
  SortStressTwoRuns(128, False);
  SortStressTwoRuns(129, False);
  SortStressTwoRuns(500, False);
  SortStressTwoRuns(1000, False);
  SortStressTwoRuns(5000, False);
  SortStressRandom(64, 12345, False);
  SortStressRandom(64, 12345, True);
  SortStressRandom(100, 999, False);
  SortStressRandom(128, 777, False);
  SortStressRandom(500, 42, False);
  SortStressRandom(1000, 31337, False);
  SortStressRandom(5000, 1, False);
  { ---- the stack guard of EnterCall ---- }
  { 900 nested calls work }
  T := ListOf([NewInt(1)]);
  for I := 1 to 899 do
    T := ListOf([T]);
  CheckStr(ReprS(Ob(T)), StringOfChar('[', 900) + '1' +
    StringOfChar(']', 900), 'stack_900');

  { endless recursion gives RecursionError }
  LO := NewStatic('looper', tyObject, TVmObj, [tfBase]);
  LO.S[sRepr] := @LoopRepr;
  ReadyType(LO);
  T := Alloc(LO);
  try
    R := Repr(Ob(T));
    Check(False, 'stack_endless raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'maximum recursion depth exceeded while getting the repr of' +
        ' an object', 'stack_endless');
  end;

  { with a huge depth limit the native stack guard still stops it }
  VmCore.RecursionLimit := 1000000;
  try
    R := Repr(Ob(T));
    Check(False, 'stack_guard raises');
  except
    on E: EVmError do
      CheckStr(ExcText(E),
        'maximum recursion depth exceeded while getting the repr of' +
        ' an object', 'stack_guard');
  end;
  VmCore.RecursionLimit := 1000;

  { ---- list __sizeof__: 40 + 8 * allocated ---- }
  Check(IntVal(Ob(CallMethod(Ob(NewList), '__sizeof__', []))) = 40,
    'list_sizeof_empty');
  T := ListOf([NewInt(1)]);
  Check(IntVal(Ob(CallMethod(Ob(T), '__sizeof__', []))) = 48,
    'list_sizeof_exact1');
  T := ListOf([NewInt(1), NewInt(2), NewInt(3)]);
  Check(IntVal(Ob(CallMethod(Ob(T), '__sizeof__', []))) = 64,
    'list_sizeof_exact3');
  T := NewList;
  for I := 1 to 5 do
    TVmList(Ob(T)).Append(Ob(NewInt(I)));
  Check(IntVal(Ob(CallMethod(Ob(T), '__sizeof__', []))) = 104,
    'list_sizeof_append5');
  T := NewList;
  for I := 1 to 9 do
    TVmList(Ob(T)).Append(Ob(NewInt(I)));
  Check(IntVal(Ob(CallMethod(Ob(T), '__sizeof__', []))) = 168,
    'list_sizeof_append9');
  T := NewList;
  for I := 1 to 20 do
    TVmList(Ob(T)).Append(Ob(NewInt(I)));
  for I := 1 to 15 do
    R := CallMethod(Ob(T), 'pop', []);
  Check(IntVal(Ob(CallMethod(Ob(T), '__sizeof__', []))) = 104,
    'list_sizeof_pop');
  CheckStr(ListText(Ob(T)), '[1, 2, 3, 4, 5]', 'list_sizeof_pop_list');
  T := ListOf([NewInt(1), NewInt(2), NewInt(3)]);
  R := CallMethod(Ob(T), 'clear', []);
  Check(IntVal(Ob(CallMethod(Ob(T), '__sizeof__', []))) = 40,
    'list_sizeof_clear');

  { ---- __reduce__ of the iterators, with ImportModule set ---- }
  FakeIter := NewNative('iter', @DummyCall, mkAny);
  FakeReversed := NewNative('reversed', @DummyCall, mkAny);
  VmCore.ImportModule := @FakeImport;

  { a list iterator: (iter, (seq,), index) }
  T := ListOf([NewInt(1), NewInt(2)]);
  R := Iter(Ob(T));
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 3, 'reduce_listiter_len');
  Check(Ob(ItemOf(R, 0)) = Ob(FakeIter), 'reduce_listiter_iter');
  Check(TupleOf(ItemOf(R, 1)).Count = 1, 'reduce_listiter_args');
  Check(Ob(ItemOf(ItemOf(R, 1), 0)) = Ob(T), 'reduce_listiter_seq');
  Check(IntVal(Ob(ItemOf(R, 2))) = 0, 'reduce_listiter_index');

  { after one step the index is 1 }
  R := Iter(Ob(T));
  IterNext(Ob(R));
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(IntVal(Ob(ItemOf(R, 2))) = 1, 'reduce_listiter_index1');

  { an exhausted list iterator: (iter, ([],)) }
  R := Iter(Ob(T));
  while IterNext(Ob(R)) <> nil do
    ;
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 2, 'reduce_listiter_ex_len');
  Check(TupleOf(ItemOf(R, 1)).Count = 1, 'reduce_listiter_ex_args');
  Check(TVmList(Ob(ItemOf(ItemOf(R, 1), 0))).Count = 0,
    'reduce_listiter_ex_empty');

  { a tuple iterator: (iter, (seq,), index) }
  T := NewTuple(StrRefs(['a', 'b']));
  R := Iter(Ob(T));
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 3, 'reduce_tupleiter_len');
  Check(Ob(ItemOf(R, 0)) = Ob(FakeIter), 'reduce_tupleiter_iter');
  Check(Ob(ItemOf(ItemOf(R, 1), 0)) = Ob(T), 'reduce_tupleiter_seq');
  Check(IntVal(Ob(ItemOf(R, 2))) = 0, 'reduce_tupleiter_index');

  { an exhausted tuple iterator: (iter, ((),)) }
  R := Iter(Ob(T));
  while IterNext(Ob(R)) <> nil do
    ;
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 2, 'reduce_tupleiter_ex_len');
  Check(Ob(ItemOf(ItemOf(R, 1), 0)) = Ob(EmptyTuple),
    'reduce_tupleiter_ex_empty');

  { a set iterator: (iter, (list,)) }
  S := SetOf(Ob(LInt([1, 2])), False);
  R := Iter(Ob(S));
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 2, 'reduce_setiter_len');
  Check(Ob(ItemOf(R, 0)) = Ob(FakeIter), 'reduce_setiter_iter');
  Check(TVmList(Ob(ItemOf(ItemOf(R, 1), 0))).Count = 2,
    'reduce_setiter_list');

  { a dict iterator: (iter, (list,)) }
  R := Iter(Ob(SDict));
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 2, 'reduce_dictiter_len');
  Check(TVmList(Ob(ItemOf(ItemOf(R, 1), 0))).Count = 3,
    'reduce_dictiter_list');

  { a range iterator: (iter, (range,), None) }
  T := NewRange(Ob(NewInt(0)), Ob(NewInt(3)), Ob(NewInt(1)));
  R := Iter(Ob(T));
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 3, 'reduce_rangeiter_len');
  Check(Ob(ItemOf(R, 0)) = Ob(FakeIter), 'reduce_rangeiter_iter');
  Check(Ob(ItemOf(R, 2)) = Ob(NoneO), 'reduce_rangeiter_none');

  { reversed of a list delegates to list.__reversed__: the reduce of
    the list reverse iterator is (reversed, (seq,), index) }
  SetLength(Refs, 1);
  Refs[0] := LInt([1, 2]);
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 3, 'reduce_listreviter_len');
  Check(Ob(ItemOf(R, 0)) = Ob(FakeReversed), 'reduce_listreviter_fn');
  Check(IntVal(Ob(ItemOf(R, 2))) = 1, 'reduce_listreviter_index');

  { reversed of a sequence without __reversed__ is a reversed object:
    (reversed, (seq,), index) }
  LO := NewStatic('seq', tyObject, TVmObj, [tfBase]);
  LO.S[sqLen] := @SeqLenShim;
  LO.S[mpLen] := @SeqLenShim;
  LO.S[sqItem] := @SeqItemShim;
  ReadyType(LO);
  T := Alloc(LO);
  SetLength(Refs, 1);
  Refs[0] := T;
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyReversed), Ar);
  Check(Ob(R).Typ = tyReversed, 'reduce_reversed_istype');
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 3, 'reduce_reversed_len');
  Check(Ob(ItemOf(R, 0)) = Ob(tyReversed), 'reduce_reversed_type');
  Check(IntVal(Ob(ItemOf(R, 2))) = 2, 'reduce_reversed_index');

  { an enumerate: (enumerate, (sit, index)) }
  SetLength(Refs, 1);
  Refs[0] := LStr(['a', 'b']);
  Ar := MakeArgs(Refs, 1, nil);
  R := Call(Ob(tyEnumerate), Ar);
  R := CallMethod(Ob(R), '__reduce__', []);
  Check(TupleOf(R).Count = 2, 'reduce_enum_len');
  Check(Ob(ItemOf(R, 0)) = Ob(tyEnumerate), 'reduce_enum_type');
  Check(IntVal(Ob(ItemOf(ItemOf(R, 1), 1))) = 0, 'reduce_enum_index');

  VmCore.ImportModule := nil;

  WriteLn('passed: ', PassCount, ', failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
