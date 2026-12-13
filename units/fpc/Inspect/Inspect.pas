
unit Inspect;

{ Inspect - Pascal port of Python's inspect module
  (subset).

  Behaviour port of CPython 3.12 Lib/inspect.py
  documented semantics for the signature model:
  Parameter/Signature objects with CPython formatting
  ('(a, b=2, *args, c, d=4, **kw) -> bool'), parameter
  validation (ordering, duplicates, valid names),
  getfullargspec decomposition, signature construction
  from Ast 'arguments' nodes, annotation/default
  rendering from Ast expressions, source-line
  extraction for Ast function/class definitions, and
  type predicates over explicit callable descriptors
  (JsonObjects tagged '_callable'/'ckind').

  Documented gaps: Pascal has no runtime function
  objects, so predicates operate on the explicit
  descriptor model rather than live callables; frame
  introspection (currentframe/stack/getouterframes)
  returns empty results (no interpreter frames exist
  in this port); signature() of arbitrary callables
  is SignatureFromAst/SignatureFromDef only;
  annotation rendering covers common expression forms
  (Name, Constant, Attribute, Subscript, BinOp '|',
  Tuple, strings) via AstExprRepr. Signature.bind /
  bind_partial transliterate CPython's _bind state
  machine including BoundArguments formatting,
  args/kwargs reconstruction and apply_defaults. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, Ast, StringX;

type
  EInspectError = class(Exception);
  EInspectValueError = class(EInspectError);
  EInspectTypeError = class(EInspectError);

  TParamKind = (pkPositionalOnly, pkPositionalOrKeyword,
    pkVarPositional, pkKeywordOnly, pkVarKeyword);

  TParameterInfo = record
    Name: string;
    Kind: TParamKind;
    HasDefault: Boolean;
    Default: TJsonValue;
    Annotation: string; { '' = no annotation }
  end;

  TParameterArray = array of TParameterInfo;

  TSignatureInfo = record
    Params: TParameterArray;
    ReturnAnnotation: string; { '' = none }
  end;

function MakeParameter(const AName: string;
  AKind: TParamKind;
  HasDef: Boolean;
  const ADefault: TJsonValue;
  const AAnnotation: string): TParameterInfo;
function FormatParameter(const P: TParameterInfo): string;
function FormatAnnotation(const A: string): string;
function ValidateSignature(
  const Params: TParameterArray): Boolean;
function MakeSignature(
  const Params: TParameterArray;
  const ReturnAnnotation: string): TSignatureInfo;
function FormatSignature(const Sig: TSignatureInfo): string;
function ParamKindName(K: TParamKind): string;
function FullArgSpecJson(const Sig: TSignatureInfo): TJsonValue;
function SignatureFromAst(const ArgsNode: TJsonValue): TSignatureInfo;
function SignatureFromDef(const FuncNode: TJsonValue): TSignatureInfo;
function AstExprRepr(const Node: TJsonValue): string;
function AstConstEval(const Node: TJsonValue;
  out Value: TJsonValue): Boolean;
function GetSourceLines(const Source: string;
  const Node: TJsonValue;
  out FirstLine: Integer): TStringArray;
function IsFunctionDesc(const V: TJsonValue): Boolean;
function IsMethodDesc(const V: TJsonValue): Boolean;
function IsBuiltinDesc(const V: TJsonValue): Boolean;
function IsRoutineDesc(const V: TJsonValue): Boolean;
function IsClassDesc(const V: TJsonValue): Boolean;
function IsDataDescriptorDesc(const V: TJsonValue): Boolean;
function MakeCallableDesc(const CKind: string): TJsonValue;

type
  TBoundArguments = record
    Signature: TSignatureInfo;
    Arguments: TJsonValue; { ordered JsonObject }
  end;

function SignatureBind(const Sig: TSignatureInfo;
  const PosArgs: array of TJsonValue;
  const KwArgs: TJsonValue): TBoundArguments;
function SignatureBindPartial(const Sig: TSignatureInfo;
  const PosArgs: array of TJsonValue;
  const KwArgs: TJsonValue): TBoundArguments;
procedure BoundApplyDefaults(var Bound: TBoundArguments);
function BoundArgs(const Bound: TBoundArguments): TJsonValueArray;
function BoundKwargs(const Bound: TBoundArguments): TJsonValue;
function FormatBoundArguments(const Bound: TBoundArguments): string;
function BoundArgumentsEqual(const A, B: TBoundArguments): Boolean;

implementation

function ReprJsonValue(const V: TJsonValue): string; forward;
function JoinArr(const Parts: TStringArray;
  const Sep: string): string; forward;
function AstConstEvalToValue(const Node: TJsonValue): TJsonValue; forward;
function KindDisplay(K: TParamKind): string; forward;
function KindDisplayForRank(R: Integer): string; forward;
procedure ObjSet(var Obj: TJsonValue;
  const K: string; const V: TJsonValue); forward;
function IfJson(C: Boolean;
  const A, B: TJsonValue): TJsonValue; forward;
function IfThenObj(const O: TJsonValue): TJsonValue; forward;

var
  EmptyValArrI: array of TJsonValue;

function ParamKindRank(K: TParamKind): Integer;
begin
  case K of
    pkPositionalOnly: Result := 0;
    pkPositionalOrKeyword: Result := 1;
    pkVarPositional: Result := 2;
    pkKeywordOnly: Result := 3;
  else
    Result := 4;
  end;
end;

function ParamKindName(K: TParamKind): string;
begin
  case K of
    pkPositionalOnly: Result := 'POSITIONAL_ONLY';
    pkPositionalOrKeyword:
      Result := 'POSITIONAL_OR_KEYWORD';
    pkVarPositional: Result := 'VAR_POSITIONAL';
    pkKeywordOnly: Result := 'KEYWORD_ONLY';
  else
    Result := 'VAR_KEYWORD';
  end;
end;

function IsValidParamName(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if S = '' then
    Exit;
  for I := 1 to Length(S) do
  begin
    if I = 1 then
    begin
      if not (((S[I] >= 'a') and (S[I] <= 'z')) or
        ((S[I] >= 'A') and (S[I] <= 'Z')) or
        (S[I] = '_') or (Byte(S[I]) >= 128)) then
        Exit;
    end
    else if not (((S[I] >= 'a') and (S[I] <= 'z')) or
      ((S[I] >= 'A') and (S[I] <= 'Z')) or
      ((S[I] >= '0') and (S[I] <= '9')) or
      (S[I] = '_') or (Byte(S[I]) >= 128)) then
      Exit;
  end;
  Result := True;
end;

function MakeParameter(const AName: string;
  AKind: TParamKind;
  HasDef: Boolean;
  const ADefault: TJsonValue;
  const AAnnotation: string): TParameterInfo;
begin
  Result.Name := AName;
  Result.Kind := AKind;
  Result.HasDefault := HasDef;
  Result.Default := ADefault;
  Result.Annotation := AAnnotation;
end;

function FormatAnnotation(const A: string): string;
begin
  { CPython _formatannotation: types render by qualname;
    our annotations are already repr text }
  Result := A;
end;

function FormatParameter(const P: TParameterInfo): string;
var
  S: string;
begin
  S := P.Name;
  if P.Kind = pkVarKeyword then
    S := '**' + S
  else if P.Kind = pkVarPositional then
    S := '*' + S;
  if P.Annotation <> '' then
    S := S + ': ' + FormatAnnotation(P.Annotation);
  if P.HasDefault then
  begin
    if P.Annotation <> '' then
      S := S + ' = '
    else
      S := S + '=';
    S := S + ReprJsonValue(P.Default);
  end;
  Result := S;
end;

function ReprJsonValue(const V: TJsonValue): string;
var
  I: Integer;
  Parts: TStringArray;
begin
  case V.Kind of
    jkNull: Result := 'None';
    jkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    jkNumber:
      if V.IsInt then
        Result := IntToStr(V.IntValue)
      else
        Result := PythonFloatRepr(V.NumberValue);
    jkString: Result := PythonReprStr(V.StringValue);
    jkArray:
    begin
      Parts := nil;
      for I := 0 to High(V.Items) do
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := ReprJsonValue(V.Items[I]);
      end;
      Result := '[' + JoinArr(Parts, ', ') + ']';
    end;
    jkObject:
    begin
      Parts := nil;
      for I := 0 to High(V.Keys) do
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := PythonReprStr(V.Keys[I]) +
          ': ' + ReprJsonValue(V.Values[I]);
      end;
      Result := '{' + JoinArr(Parts, ', ') + '}';
    end;
  else
    Result := 'None';
  end;
end;

function JoinArr(const Parts: TStringArray;
  const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Parts[I];
  end;
end;

function ValidateSignature(
  const Params: TParameterArray): Boolean;
var
  I, J, PrevRank: Integer;
  KindName: string;
begin
  Result := True;
  for I := 0 to High(Params) do
  begin
    if not IsValidParamName(Params[I].Name) then
      raise EInspectValueError.Create(Format(
        '''%s'' is not a valid parameter name',
        [Params[I].Name]));
    for J := 0 to I - 1 do
      if Params[J].Name = Params[I].Name then
        raise EInspectValueError.Create(Format(
          'duplicate parameter name: ''%s''',
          [Params[I].Name]));
  end;
  PrevRank := -1;
  for I := 0 to High(Params) do
  begin
    if ParamKindRank(Params[I].Kind) < PrevRank then
    begin
      KindName := KindDisplayForRank(PrevRank);
      raise EInspectValueError.Create(Format(
        'wrong parameter order: %s parameter before %s parameter',
        [KindName, KindDisplay(Params[I].Kind)]));
    end;
    if ParamKindRank(Params[I].Kind) > PrevRank then
      PrevRank := ParamKindRank(Params[I].Kind);
  end;
end;


{ ---- Signature.bind (transliteration of inspect._bind) ---- }

function BindTypeError(const Msg: string): EInspectTypeError;
begin
  Result := EInspectTypeError.Create(Msg);
end;

function KwHasKey(const Kw: TJsonValue;
  const K: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Kw.Kind <> jkObject then
    Exit;
  for I := 0 to High(Kw.Keys) do
    if Kw.Keys[I] = K then
      Exit(True);
end;

function KwPop(var Kw: TJsonValue;
  const K: string; out V: TJsonValue): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  V := JsonNull;
  if Kw.Kind <> jkObject then
    Exit;
  for I := 0 to High(Kw.Keys) do
    if Kw.Keys[I] = K then
    begin
      V := Kw.Values[I];
      for J := I to High(Kw.Keys) - 1 do
      begin
        Kw.Keys[J] := Kw.Keys[J + 1];
        Kw.Values[J] := Kw.Values[J + 1];
      end;
      SetLength(Kw.Keys, Length(Kw.Keys) - 1);
      SetLength(Kw.Values, Length(Kw.Values) - 1);
      Exit(True);
    end;
end;

procedure BoundSet(var Bound: TBoundArguments;
  const K: string; const V: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(Bound.Arguments.Keys) do
    if Bound.Arguments.Keys[I] = K then
    begin
      Bound.Arguments.Values[I] := V;
      Exit;
    end;
  SetLength(Bound.Arguments.Keys,
    Length(Bound.Arguments.Keys) + 1);
  SetLength(Bound.Arguments.Values,
    Length(Bound.Arguments.Values) + 1);
  Bound.Arguments.Keys[High(Bound.Arguments.Keys)] := K;
  Bound.Arguments.Values[High(Bound.Arguments.Values)] := V;
end;

function BoundHas(const Bound: TBoundArguments;
  const K: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Bound.Arguments.Keys) do
    if Bound.Arguments.Keys[I] = K then
      Exit(True);
end;

function DoBind(const Sig: TSignatureInfo;
  const PosArgs: array of TJsonValue;
  const KwArgsIn: TJsonValue;
  Partial: Boolean): TBoundArguments;
var
  Params: TParameterArray;
  Kw: TJsonValue;
  PIdx, AIdx: Integer;
  ParamExIdx: Integer;
  HasParamEx: Boolean;
  PosOnlyInKwargs: TStringArray;
  KwParam: TParameterInfo;
  HasKwParam: Boolean;
  P: TParameterInfo;
  V: TJsonValue;
  ArgType: string;
  Names: string;
  I: Integer;
  StartIdx: Integer;
  Arr: TJsonValueArray;

  function NextParam: Boolean;
  begin
    if PIdx <= High(Params) then
    begin
      P := Params[PIdx];
      Inc(PIdx);
      Result := True;
    end
    else
      Result := False;
  end;

begin
  Params := Sig.Params;
  if KwArgsIn.Kind = jkObject then
    Kw := JsonObject(System.Copy(KwArgsIn.Keys),
      System.Copy(KwArgsIn.Values))
  else
    Kw := JsonObject(nil, EmptyValArrI);
  PIdx := 0;
  AIdx := 0;
  HasParamEx := False;
  ParamExIdx := -1;
  PosOnlyInKwargs := nil;
  KwParam := Default(TParameterInfo);
  HasKwParam := False;
  Result.Signature := Sig;
  Result.Arguments := JsonObject(nil, EmptyValArrI);

  { phase 1: positional arguments }
  while True do
  begin
    if AIdx > High(PosArgs) then
    begin
      if not NextParam then
        Break;
      if P.Kind = pkVarPositional then
        Break;
      if KwHasKey(Kw, P.Name) then
      begin
        if P.Kind = pkPositionalOnly then
        begin
          if not P.HasDefault then
            raise BindTypeError(Format(
              'missing a required positional-only argument: %s',
              [PythonReprStr(P.Name)]));
          SetLength(PosOnlyInKwargs,
            Length(PosOnlyInKwargs) + 1);
          PosOnlyInKwargs[High(PosOnlyInKwargs)] := P.Name;
          Continue;
        end;
        ParamExIdx := PIdx - 1;
        HasParamEx := True;
        Break;
      end;
      if (P.Kind = pkVarKeyword) or P.HasDefault then
      begin
        ParamExIdx := PIdx - 1;
        HasParamEx := True;
        Break;
      end;
      if Partial then
      begin
        ParamExIdx := PIdx - 1;
        HasParamEx := True;
        Break;
      end;
      if P.Kind = pkKeywordOnly then
        ArgType := ' keyword-only'
      else
        ArgType := '';
      raise BindTypeError(Format(
        'missing a required%s argument: %s',
        [ArgType, PythonReprStr(P.Name)]));
    end
    else
    begin
      if not NextParam then
        raise BindTypeError('too many positional arguments');
      if (P.Kind = pkVarKeyword) or
        (P.Kind = pkKeywordOnly) then
        raise BindTypeError('too many positional arguments');
      if P.Kind = pkVarPositional then
      begin
        Arr := nil;
        while AIdx <= High(PosArgs) do
        begin
          SetLength(Arr, Length(Arr) + 1);
          Arr[High(Arr)] := PosArgs[AIdx];
          Inc(AIdx);
        end;
        BoundSet(Result, P.Name, JsonArray(Arr));
        Break;
      end;
      if KwHasKey(Kw, P.Name) and
        (P.Kind <> pkPositionalOnly) then
        raise BindTypeError(Format(
          'multiple values for argument %s',
          [PythonReprStr(P.Name)]));
      BoundSet(Result, P.Name, PosArgs[AIdx]);
      Inc(AIdx);
    end;
  end;

  { phase 2: remaining parameters, processing keywords }
  if HasParamEx then
    StartIdx := ParamExIdx
  else
    StartIdx := PIdx;
  for I := StartIdx to High(Params) do
  begin
    P := Params[I];
    if P.Kind = pkVarKeyword then
    begin
      KwParam := P;
      HasKwParam := True;
      Continue;
    end;
    if P.Kind = pkVarPositional then
      Continue;
    if KwPop(Kw, P.Name, V) then
      BoundSet(Result, P.Name, V)
    else
    begin
      if (not Partial) and (not P.HasDefault) then
        raise BindTypeError(Format(
          'missing a required argument: %s',
          [PythonReprStr(P.Name)]));
    end;
  end;

  if Kw.Kind = jkObject then
    if Length(Kw.Keys) > 0 then
    begin
      if HasKwParam then
        BoundSet(Result, KwParam.Name, Kw)
      else if Length(PosOnlyInKwargs) > 0 then
      begin
        Names := '';
        for I := 0 to High(PosOnlyInKwargs) do
        begin
          if I > 0 then
            Names := Names + ', ';
          Names := Names + PosOnlyInKwargs[I];
        end;
        raise BindTypeError(Format(
          'got some positional-only arguments passed as keyword arguments: %s',
          [PythonReprStr(Names)]));
      end
      else
        raise BindTypeError(Format(
          'got an unexpected keyword argument %s',
          [PythonReprStr(Kw.Keys[0])]));
    end;
end;

function SignatureBind(const Sig: TSignatureInfo;
  const PosArgs: array of TJsonValue;
  const KwArgs: TJsonValue): TBoundArguments;
begin
  Result := DoBind(Sig, PosArgs, KwArgs, False);
end;

function SignatureBindPartial(const Sig: TSignatureInfo;
  const PosArgs: array of TJsonValue;
  const KwArgs: TJsonValue): TBoundArguments;
begin
  Result := DoBind(Sig, PosArgs, KwArgs, True);
end;

procedure BoundApplyDefaults(var Bound: TBoundArguments);
var
  I: Integer;
  P: TParameterInfo;
  NewArgs: TJsonValue;
begin
  NewArgs := JsonObject(nil, EmptyValArrI);
  for I := 0 to High(Bound.Signature.Params) do
  begin
    P := Bound.Signature.Params[I];
    if BoundHas(Bound, P.Name) then
      ObjSet(NewArgs, P.Name, JsonGet(Bound.Arguments, P.Name))
    else if P.HasDefault then
      ObjSet(NewArgs, P.Name, P.Default)
    else if P.Kind = pkVarPositional then
      ObjSet(NewArgs, P.Name, JsonArray(EmptyValArrI))
    else if P.Kind = pkVarKeyword then
      ObjSet(NewArgs, P.Name, JsonObject(nil, EmptyValArrI));
  end;
  Bound.Arguments := NewArgs;
end;

function BoundArgs(const Bound: TBoundArguments): TJsonValueArray;
var
  I, J: Integer;
  P: TParameterInfo;
  V: TJsonValue;
begin
  Result := nil;
  for I := 0 to High(Bound.Signature.Params) do
  begin
    P := Bound.Signature.Params[I];
    if (P.Kind = pkVarKeyword) or
      (P.Kind = pkKeywordOnly) then
      Break;
    if not BoundHas(Bound, P.Name) then
      Break;
    V := JsonGet(Bound.Arguments, P.Name);
    if P.Kind = pkVarPositional then
    begin
      for J := 0 to High(V.Items) do
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := V.Items[J];
      end;
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := V;
    end;
  end;
end;

function BoundKwargs(const Bound: TBoundArguments): TJsonValue;
var
  I, J: Integer;
  P: TParameterInfo;
  Started: Boolean;
  V: TJsonValue;
begin
  Result := JsonObject(nil, EmptyValArrI);
  Started := False;
  for I := 0 to High(Bound.Signature.Params) do
  begin
    P := Bound.Signature.Params[I];
    if not Started then
    begin
      if (P.Kind = pkVarKeyword) or
        (P.Kind = pkKeywordOnly) then
        Started := True
      else if not BoundHas(Bound, P.Name) then
      begin
        Started := True;
        Continue;
      end;
    end;
    if not Started then
      Continue;
    if BoundHas(Bound, P.Name) then
    begin
      V := JsonGet(Bound.Arguments, P.Name);
      if P.Kind = pkVarKeyword then
      begin
        for J := 0 to High(V.Keys) do
          ObjSet(Result, V.Keys[J], V.Values[J]);
      end
      else
        ObjSet(Result, P.Name, V);
    end;
  end;
end;

function BoundValueRepr(const Bound: TBoundArguments;
  const K: string): string;
var
  I, J: Integer;
  V: TJsonValue;
  Parts: TStringArray;
begin
  V := JsonGet(Bound.Arguments, K);
  for I := 0 to High(Bound.Signature.Params) do
    if (Bound.Signature.Params[I].Name = K) and
      (Bound.Signature.Params[I].Kind = pkVarPositional) then
    begin
      Parts := nil;
      for J := 0 to High(V.Items) do
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := ReprJsonValue(V.Items[J]);
      end;
      if Length(Parts) = 1 then
        Exit('(' + Parts[0] + ',)');
      Exit('(' + JoinArr(Parts, ', ') + ')');
    end;
  Result := ReprJsonValue(V);
end;

function FormatBoundArguments(
  const Bound: TBoundArguments): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  for I := 0 to High(Bound.Arguments.Keys) do
  begin
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := Bound.Arguments.Keys[I] + '=' +
      BoundValueRepr(Bound, Bound.Arguments.Keys[I]);
  end;
  Result := '<BoundArguments (' +
    JoinArr(Parts, ', ') + ')>';
end;

function BoundArgumentsEqual(const A, B: TBoundArguments): Boolean;
var
  I: Integer;
begin
  if FormatSignature(A.Signature) <>
    FormatSignature(B.Signature) then
    Exit(False);
  if Length(A.Arguments.Keys) <>
    Length(B.Arguments.Keys) then
    Exit(False);
  for I := 0 to High(A.Arguments.Keys) do
  begin
    if A.Arguments.Keys[I] <> B.Arguments.Keys[I] then
      Exit(False);
    if ReprJsonValue(A.Arguments.Values[I]) <>
      ReprJsonValue(B.Arguments.Values[I]) then
      Exit(False);
  end;
  Result := True;
end;


function KindDisplay(K: TParamKind): string;
begin
  case K of
    pkPositionalOnly: Result := 'positional-only';
    pkPositionalOrKeyword: Result := 'positional or keyword';
    pkVarPositional: Result := 'variadic positional';
    pkKeywordOnly: Result := 'keyword-only';
  else
    Result := 'variadic keyword';
  end;
end;

function KindDisplayForRank(R: Integer): string;
begin
  case R of
    0: Result := 'positional-only';
    1: Result := 'positional or keyword';
    2: Result := 'variadic positional';
    3: Result := 'keyword-only';
  else
    Result := 'variadic keyword';
  end;
end;

function MakeSignature(
  const Params: TParameterArray;
  const ReturnAnnotation: string): TSignatureInfo;
begin
  ValidateSignature(Params);
  Result.Params := System.Copy(Params);
  Result.ReturnAnnotation := ReturnAnnotation;
end;

function FormatSignature(const Sig: TSignatureInfo): string;
var
  Parts: TStringArray;
  I: Integer;
  HasVarPos, StarInserted: Boolean;

  procedure AddPart(const S: string);
  begin
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := S;
  end;

begin
  Parts := nil;
  HasVarPos := False;
  for I := 0 to High(Sig.Params) do
    if Sig.Params[I].Kind = pkVarPositional then
      HasVarPos := True;
  StarInserted := False;
  for I := 0 to High(Sig.Params) do
  begin
    if (Sig.Params[I].Kind = pkKeywordOnly) and
      (not HasVarPos) and (not StarInserted) then
    begin
      AddPart('*');
      StarInserted := True;
    end;
    AddPart(FormatParameter(Sig.Params[I]));
    if Sig.Params[I].Kind = pkPositionalOnly then
    begin
      if (I = High(Sig.Params)) or
        (Sig.Params[I + 1].Kind <> pkPositionalOnly) then
        AddPart('/');
    end;
  end;
  Result := '(' + JoinArr(Parts, ', ') + ')';
  if Sig.ReturnAnnotation <> '' then
    Result := Result + ' -> ' +
      FormatAnnotation(Sig.ReturnAnnotation);
end;

function NodeTypeName(const V: TJsonValue): string;
begin
  Result := '';
  if V.Kind = jkObject then
    Result := JsonGet(V, '_node').StringValue;
end;

function AstExprRepr(const Node: TJsonValue): string;
var
  NT: string;
  Parts: TStringArray;
  I: Integer;
  Elts: TJsonValue;
begin
  NT := NodeTypeName(Node);
  if NT = 'Name' then
    Exit(JsonGet(Node, 'id').StringValue);
  if NT = 'Constant' then
    Exit(ReprJsonValue(
      AstConstEvalToValue(Node)));
  if NT = 'Attribute' then
    Exit(AstExprRepr(JsonGet(Node, 'value')) + '.' +
      JsonGet(Node, 'attr').StringValue);
  if NT = 'Subscript' then
    Exit(AstExprRepr(JsonGet(Node, 'value')) + '[' +
      AstExprRepr(JsonGet(Node, 'slice')) + ']');
  if NT = 'BinOp' then
    Exit(AstExprRepr(JsonGet(Node, 'left')) + ' | ' +
      AstExprRepr(JsonGet(Node, 'right')));
  if NT = 'Tuple' then
  begin
    Elts := JsonGet(Node, 'elts');
    Parts := nil;
    for I := 0 to High(Elts.Items) do
    begin
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := AstExprRepr(Elts.Items[I]);
    end;
    Exit('(' + JoinArr(Parts, ', ') + ')');
  end;
  if NT = 'List' then
  begin
    Elts := JsonGet(Node, 'elts');
    Parts := nil;
    for I := 0 to High(Elts.Items) do
    begin
      SetLength(Parts, Length(Parts) + 1);
      Parts[High(Parts)] := AstExprRepr(Elts.Items[I]);
    end;
    Exit('[' + JoinArr(Parts, ', ') + ']');
  end;
  Result := AstDump(Node);
end;

function AstConstEvalToValue(const Node: TJsonValue): TJsonValue;
var
  Ok: Boolean;
begin
  if AstConstEval(Node, Result) then
    Exit(Result);
  Result := JsonString(AstDump(Node));
end;

function AstConstEval(const Node: TJsonValue;
  out Value: TJsonValue): Boolean;
var
  NT: string;
  V: TJsonValue;
  I: Integer;
  Items: array of TJsonValue;
  Vals: TJsonValueArray;
  KS: TStringArray;
  KK: TJsonValue;
begin
  Result := False;
  Value := JsonNull;
  NT := NodeTypeName(Node);
  if NT = 'Constant' then
  begin
    V := JsonGet(Node, 'value');
    { bytes/complex/bigint constants already in dump form }
    Value := V;
    Exit(True);
  end;
  if NT = 'UnaryOp' then
  begin
    if (NodeTypeName(JsonGet(Node, 'op')) = 'USub') and
      AstConstEval(JsonGet(Node, 'operand'), V) and
      (V.Kind = jkNumber) then
    begin
      if V.IsInt then
        Value := JsonInt(-V.IntValue)
      else
        Value := JsonNumber(-V.NumberValue);
      Exit(True);
    end;
    if (NodeTypeName(JsonGet(Node, 'op')) = 'UAdd') then
      Exit(AstConstEval(JsonGet(Node, 'operand'), Value));
    Exit(False);
  end;
  if (NT = 'List') or (NT = 'Tuple') then
  begin
    V := JsonGet(Node, 'elts');
    Items := nil;
    for I := 0 to High(V.Items) do
    begin
      if not AstConstEval(V.Items[I], Value) then
        Exit(False);
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := Value;
    end;
    Value := JsonArray(Items);
    Exit(True);
  end;
  if NT = 'Dict' then
  begin
    KS := nil;
    Vals := nil;
    V := JsonGet(Node, 'keys');
    KK := JsonGet(Node, 'values');
    for I := 0 to High(V.Items) do
    begin
      if V.Items[I].Kind = jkNull then
        Exit(False);
      if not AstConstEval(V.Items[I], Value) then
        Exit(False);
      SetLength(KS, Length(KS) + 1);
      KS[High(KS)] := ReprJsonValue(Value);
      if not AstConstEval(KK.Items[I], Value) then
        Exit(False);
      SetLength(Vals, Length(Vals) + 1);
      Vals[High(Vals)] := Value;
    end;
    Value := JsonObject(KS, Vals);
    Exit(True);
  end;
  Result := False;
end;

function ArgAnnotationText(const ArgNode: TJsonValue): string;
var
  A: TJsonValue;
begin
  A := JsonGet(ArgNode, 'annotation');
  if A.Kind = jkNull then
    Exit('');
  Result := AstExprRepr(A);
end;

procedure AppendParam(
  var Arr: TParameterArray;
  const PName: string;
  AKind: TParamKind;
  HasDef: Boolean;
  const ADef: TJsonValue;
  const AAnnot: string);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := MakeParameter(PName, AKind,
    HasDef, ADef, AAnnot);
end;

function SignatureFromAst(
  const ArgsNode: TJsonValue): TSignatureInfo;
var
  PosOnly, Args, KwOnly, Defaults, KwDefaults: TJsonValue;
  I, DefStart: Integer;
  HasDef: Boolean;
  DefVal: TJsonValue;
begin
  Result.Params := nil;
  Result.ReturnAnnotation := '';
  PosOnly := JsonGet(ArgsNode, 'posonlyargs');
  Args := JsonGet(ArgsNode, 'args');
  Defaults := JsonGet(ArgsNode, 'defaults');
  DefStart := (Length(PosOnly.Items) + Length(Args.Items)) -
    Length(Defaults.Items);
  for I := 0 to High(PosOnly.Items) do
  begin
    HasDef := I >= DefStart;
    DefVal := JsonNull;
    if HasDef then
      DefVal := AstConstEvalToValue(
        Defaults.Items[I - (Length(PosOnly.Items) -
        Length(Defaults.Items))]) ;
    AppendParam(Result.Params,
      JsonGet(PosOnly.Items[I], 'arg').StringValue,
      pkPositionalOnly, HasDef, DefVal,
      ArgAnnotationText(PosOnly.Items[I]));
  end;
  for I := 0 to High(Args.Items) do
  begin
    HasDef := (Length(PosOnly.Items) + I) >= DefStart;
    DefVal := JsonNull;
    if HasDef then
      DefVal := AstConstEvalToValue(
        Defaults.Items[(Length(PosOnly.Items) + I) -
        DefStart]);
    AppendParam(Result.Params,
      JsonGet(Args.Items[I], 'arg').StringValue,
      pkPositionalOrKeyword, HasDef, DefVal,
      ArgAnnotationText(Args.Items[I]));
  end;
  if JsonGet(ArgsNode, 'vararg').Kind <> jkNull then
    AppendParam(Result.Params,
      JsonGet(JsonGet(ArgsNode, 'vararg'), 'arg').StringValue,
      pkVarPositional, False, JsonNull,
      ArgAnnotationText(JsonGet(ArgsNode, 'vararg')));
  KwOnly := JsonGet(ArgsNode, 'kwonlyargs');
  KwDefaults := JsonGet(ArgsNode, 'kw_defaults');
  for I := 0 to High(KwOnly.Items) do
  begin
    HasDef := (I <= High(KwDefaults.Items)) and
      (KwDefaults.Items[I].Kind <> jkNull);
    DefVal := JsonNull;
    if HasDef then
      DefVal := AstConstEvalToValue(KwDefaults.Items[I]);
    AppendParam(Result.Params,
      JsonGet(KwOnly.Items[I], 'arg').StringValue,
      pkKeywordOnly, HasDef, DefVal,
      ArgAnnotationText(KwOnly.Items[I]));
  end;
  if JsonGet(ArgsNode, 'kwarg').Kind <> jkNull then
    AppendParam(Result.Params,
      JsonGet(JsonGet(ArgsNode, 'kwarg'), 'arg').StringValue,
      pkVarKeyword, False, JsonNull,
      ArgAnnotationText(JsonGet(ArgsNode, 'kwarg')));
  ValidateSignature(Result.Params);
end;

function SignatureFromDef(
  const FuncNode: TJsonValue): TSignatureInfo;
var
  R: TJsonValue;
begin
  Result := SignatureFromAst(JsonGet(FuncNode, 'args'));
  R := JsonGet(FuncNode, 'returns');
  if R.Kind <> jkNull then
    Result.ReturnAnnotation := AstExprRepr(R)
  else
    Result.ReturnAnnotation := '';
end;

function FullArgSpecJson(
  const Sig: TSignatureInfo): TJsonValue;
var
  ArgsArr, KwOnlyArr, DefaultsArr: TJsonValueArray;
  KwOnlyDefsObj: TJsonValue;
  AnnotObj: TJsonValue;
  VarArgs, VarKw: TJsonValue;
  I, PosCount: Integer;
  SeenDefault: Boolean;
begin
  ArgsArr := nil;
  KwOnlyArr := nil;
  DefaultsArr := nil;
  KwOnlyDefsObj := JsonObject(nil, EmptyValArrI);
  AnnotObj := JsonObject(nil, EmptyValArrI);
  VarArgs := JsonNull;
  VarKw := JsonNull;
  PosCount := 0;
  for I := 0 to High(Sig.Params) do
    if (Sig.Params[I].Kind = pkPositionalOnly) or
      (Sig.Params[I].Kind = pkPositionalOrKeyword) then
      Inc(PosCount);
  SeenDefault := False;
  for I := 0 to High(Sig.Params) do
    if Sig.Params[I].HasDefault and
      (Sig.Params[I].Kind <> pkKeywordOnly) then
      SeenDefault := True;
  for I := 0 to High(Sig.Params) do
  begin
    case Sig.Params[I].Kind of
      pkPositionalOnly, pkPositionalOrKeyword:
      begin
        SetLength(ArgsArr, Length(ArgsArr) + 1);
        ArgsArr[High(ArgsArr)] :=
          JsonString(Sig.Params[I].Name);
        if Sig.Params[I].HasDefault then
        begin
          SetLength(DefaultsArr, Length(DefaultsArr) + 1);
          DefaultsArr[High(DefaultsArr)] :=
            Sig.Params[I].Default;
        end;
      end;
      pkVarPositional:
        VarArgs := JsonString(Sig.Params[I].Name);
      pkKeywordOnly:
      begin
        SetLength(KwOnlyArr, Length(KwOnlyArr) + 1);
        KwOnlyArr[High(KwOnlyArr)] :=
          JsonString(Sig.Params[I].Name);
        if Sig.Params[I].HasDefault then
          ObjSet(KwOnlyDefsObj, Sig.Params[I].Name,
            Sig.Params[I].Default);
      end;
      pkVarKeyword:
        VarKw := JsonString(Sig.Params[I].Name);
    end;
    if Sig.Params[I].Annotation <> '' then
      ObjSet(AnnotObj, Sig.Params[I].Name,
        JsonString(Sig.Params[I].Annotation));
  end;
  if Sig.ReturnAnnotation <> '' then
    ObjSet(AnnotObj, 'return',
      JsonString(Sig.ReturnAnnotation));
  Result := JsonObject(
    ['args', 'varargs', 'varkw', 'defaults',
    'kwonlyargs', 'kwonlydefaults', 'annotations'],
    [JsonArray(ArgsArr), VarArgs, VarKw,
    IfJson(SeenDefault, JsonArray(DefaultsArr), JsonNull),
    JsonArray(KwOnlyArr),
    IfThenObj(KwOnlyDefsObj),
    AnnotObj]);
end;

function IfJson(C: Boolean;
  const A, B: TJsonValue): TJsonValue;
begin
  if C then
    Result := A
  else
    Result := B;
end;

function IfThenObj(const O: TJsonValue): TJsonValue;
begin
  if Length(O.Keys) = 0 then
    Result := JsonNull
  else
    Result := O;
end;

procedure ObjSet(var Obj: TJsonValue;
  const K: string; const V: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = K then
    begin
      Obj.Values[I] := V;
      Exit;
    end;
  SetLength(Obj.Keys, Length(Obj.Keys) + 1);
  SetLength(Obj.Values, Length(Obj.Values) + 1);
  Obj.Keys[High(Obj.Keys)] := K;
  Obj.Values[High(Obj.Values)] := V;
end;

function GetSourceLines(const Source: string;
  const Node: TJsonValue;
  out FirstLine: Integer): TStringArray;
var
  Lines: TStringArray;
  Cur: string;
  I, StartLn, EndLn, Up: Integer;
  T: string;
begin
  Lines := nil;
  Cur := '';
  I := 1;
  while I <= Length(Source) do
  begin
    if Source[I] = #10 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := Cur;
      Cur := '';
      Inc(I);
    end
    else if Source[I] = #13 then
      Inc(I)
    else
    begin
      Cur := Cur + Source[I];
      Inc(I);
    end;
  end;
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := Cur;

  StartLn := JsonGet(Node, '_lineno').IntValue;
  EndLn := JsonGet(Node, '_endlineno').IntValue;
  { walk up over decorator lines }
  Up := StartLn - 1;
  while (Up >= 1) do
  begin
    T := TrimLeft(Lines[Up - 1]);
    if (Length(T) > 0) and (T[1] = '@') then
      Dec(Up)
    else
      Break;
  end;
  FirstLine := Up + 1;
  if EndLn > Length(Lines) then
    EndLn := Length(Lines);
  Result := nil;
  for I := FirstLine to EndLn do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Lines[I - 1];
  end;
end;

function MakeCallableDesc(const CKind: string): TJsonValue;
begin
  Result := JsonObject(['_callable', 'ckind'],
    [JsonBool(True), JsonString(CKind)]);
end;

function DescKind(const V: TJsonValue): string;
var
  I: Integer;
begin
  Result := '';
  if V.Kind <> jkObject then
    Exit;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = 'ckind' then
      Exit(V.Values[I].StringValue);
end;

function IsFunctionDesc(const V: TJsonValue): Boolean;
begin
  Result := DescKind(V) = 'function';
end;

function IsMethodDesc(const V: TJsonValue): Boolean;
begin
  Result := (DescKind(V) = 'method') or
    (DescKind(V) = 'boundmethod');
end;

function IsBuiltinDesc(const V: TJsonValue): Boolean;
begin
  Result := DescKind(V) = 'builtin';
end;

function IsRoutineDesc(const V: TJsonValue): Boolean;
begin
  Result := (DescKind(V) = 'function') or
    (DescKind(V) = 'method') or
    (DescKind(V) = 'boundmethod') or
    (DescKind(V) = 'builtin');
end;

function IsClassDesc(const V: TJsonValue): Boolean;
begin
  Result := DescKind(V) = 'class';
end;

function IsDataDescriptorDesc(const V: TJsonValue): Boolean;
begin
  Result := DescKind(V) = 'data-descriptor';
end;

end.
