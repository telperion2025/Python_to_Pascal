unit VmSeq;

{ VmSeq - tuple, list, dict, set, slice, range and the iterators of the
  virtual machine.

  A translation of Objects/tupleobject.c, listobject.c (with its sort),
  dictobject.c (the methods and the views; the table is in VmCore),
  setobject.c, sliceobject.c, rangeobject.c, iterobject.c, enumobject.c and
  of map, filter and zip of Python/bltinmodule.c of CPython v3.12.13. Sets
  keep the order of CPython, as their table is the same. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore;

type
  TSetEntry = record
    Key: TRef;
    Hash: Int64;
  end;

  { PySetObject, set and frozenset: the table of setobject.c with its linear
    probes, so that the order is the same }
  TVmSet = class(TVmObj)
  public
    Table: array of TSetEntry;
    Mask, Fill, Used: Int64;
    { changes with every change of the set }
    Version: QWord;
    HashV: Int64;
    HashDone: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    function Has(K: TVmObj): Boolean;
    procedure Add(K: TVmObj);
    { False: it was not there }
    function Discard(K: TVmObj): Boolean;
    procedure Clear;
    { the next key from Pos on, in the order of the table }
    function Next(var Pos: Int64; out K: TVmObj): Boolean;
  end;

  TVmSlice = class(TVmObj)
  public
    Start, Stop, Step: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tySlice, tyRange, tySet, tyFrozenSet, tyDictKeys, tyDictValues,
    tyDictItems, tyEnumerate, tyReversed, tyMap, tyFilter, tyZip,
    tySeqIter, tyCallIter: TVmType;

function NewSet(Frozen: Boolean): TRef;
function SetOf(O: TVmObj; Frozen: Boolean): TRef;
function NewSlice(Start, Stop, Step: TVmObj): TRef;
{ PySlice_Unpack and PySlice_AdjustIndices: N is the number of items }
procedure SliceIndices(S: TVmSlice; Len: Int64; out Start, Stop, Step,
  N: Int64);
function NewRange(Start, Stop, Step: TVmObj): TRef;
{ list.sort(key=, reverse=): Key may be nil }
procedure SortListKey(L: TVmList; Key: TVmObj; Reverse: Boolean);
procedure ListExtend(L: TVmList; O: TVmObj);
{ dict.update(O) for one argument }
procedure DictUpdate(D: TVmDict; O: TVmObj);
{ for f(**O): TypeError for a key that is there already, with the name of the
  function F }
procedure DictMergeCall(D: TVmDict; O, F: TVmObj);
function DictView(D: TVmObj; T: TVmType): TRef;
{ iter(Callable, Sentinel) }
function NewCallIter(F, Sentinel: TVmObj): TRef;
procedure InitSeq;

implementation

procedure TVmSet.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmSet.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

function TVmSet.Has(K: TVmObj): Boolean;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmSet.Add(K: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

function TVmSet.Discard(K: TVmObj): Boolean;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmSet.Clear;
begin
  raise VmCore.SystemErr('not written');
end;

function TVmSet.Next(var Pos: Int64; out K: TVmObj): Boolean;
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmSlice.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmSlice.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

function NewSet(Frozen: Boolean): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function SetOf(O: TVmObj; Frozen: Boolean): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function NewSlice(Start, Stop, Step: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure SliceIndices(S: TVmSlice; Len: Int64; out Start, Stop, Step,
  N: Int64);
begin
  raise VmCore.SystemErr('not written');
end;

function NewRange(Start, Stop, Step: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure SortListKey(L: TVmList; Key: TVmObj; Reverse: Boolean);
begin
  raise VmCore.SystemErr('not written');
end;

procedure ListExtend(L: TVmList; O: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

procedure DictUpdate(D: TVmDict; O: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

procedure DictMergeCall(D: TVmDict; O, F: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

function DictView(D: TVmObj; T: TVmType): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

function NewCallIter(F, Sentinel: TVmObj): TRef;
begin
  raise VmCore.SystemErr('not written');
end;

procedure InitSeq;
begin
  raise VmCore.SystemErr('not written');
end;

end.
