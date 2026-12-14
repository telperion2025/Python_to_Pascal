unit Glob;

{ Glob - Free Pascal port of Python's glob module (host subset).

  Translated from CPython Lib/glob.py (3.12 branch, SHA 40533a4):
  glob()/iglob() shape with root_dir, recursive ('**'), include_hidden,
  trailing-slash directory-only patterns, and escape(). Matching uses
  the FnMatch unit; path splitting uses OsPath for the host flavour.

  Documented gaps:
    - Host filesystem only (separator/case from host flavour); no
      dir_fd support.
    - Result order is filesystem order (like CPython scandir); callers
      needing determinism should sort.
    - Symlinked directories are followed when recursing '**'.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, OsPath, FnMatch;

type
  EGlobError = class(EArgumentException);

function GlobEscape(const S: string): string;
function Glob(const Pattern: string; const RootDir: string = '';
  Recursive: Boolean = False; IncludeHidden: Boolean = False): TStringArray;

implementation

function HostLib: TPathLib;
begin
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

function HasMagic(const S: string): Boolean;
begin
  Result := (Pos('*', S) > 0) or (Pos('?', S) > 0) or (Pos('[', S) > 0);
end;

function IsHiddenName(const S: string): Boolean;
begin
  Result := (Length(S) > 0) and (S[1] = '.');
end;

function JoinPath(const A, B: string; SepC: Char): string;
begin
  if A = '' then
    Result := B
  else if A[Length(A)] = SepC then
    Result := A + B
  else
    Result := A + SepC + B;
end;

function ListDir(const Dir: string): TStringArray;
var
  SR: TSearchRec;
  Pat: string;
  SepC: Char;
begin
  Result := nil;
  SepC := '/';
  {$IFDEF WINDOWS}
  SepC := '\';
  {$ENDIF}
  if Dir = '' then
    Pat := '*'
  else if Dir[Length(Dir)] = SepC then
    Pat := Dir + '*'
  else
    Pat := Dir + SepC + '*';
  if FindFirst(Pat, faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := SR.Name;
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
end;

function GlobEscape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    case S[I] of
      '*': Result := Result + '[*]';
      '?': Result := Result + '[?]';
      '[': Result := Result + '[[]';
    else
      Result := Result + S[I];
    end;
  end;
end;

type
  TGlobState = record
    FsDir: string;
    RelDir: string;
  end;
  TGlobStateArray = array of TGlobState;

procedure WalkAll(const FsDir, RelDir: string; SepC: Char;
  IncludeHidden: Boolean; DirOnly: Boolean; var Results: TStringArray);

  procedure AddResult(const R: string);
  begin
    SetLength(Results, Length(Results) + 1);
    if DirOnly and (R <> '') and (R[Length(R)] <> SepC) then
      Results[High(Results)] := R + SepC
    else
      Results[High(Results)] := R;
  end;

  procedure Recurse(const CurFs, CurRel: string);
  var
    Names: TStringArray;
    I: Integer;
    Name, FsChild, RelChild: string;
  begin
    Names := ListDir(CurFs);
    for I := 0 to High(Names) do
    begin
      Name := Names[I];
      if (not IncludeHidden) and IsHiddenName(Name) then
        Continue;
      FsChild := JoinPath(CurFs, Name, SepC);
      RelChild := JoinPath(CurRel, Name, SepC);
      if DirectoryExists(FsChild) then
      begin
        AddResult(RelChild);
        Recurse(FsChild, RelChild);
      end
      else if not DirOnly then
        AddResult(RelChild);
    end;
  end;

begin
  Recurse(FsDir, RelDir);
end;

procedure CollectDirs(const FsDir, RelDir: string; SepC: Char;
  IncludeHidden: Boolean; var States: TGlobStateArray);

  procedure AddState(const Fs, Rel: string);
  var
    N: Integer;
  begin
    N := Length(States);
    SetLength(States, N + 1);
    States[N].FsDir := Fs;
    States[N].RelDir := Rel;
  end;

  procedure Recurse(const CurFs, CurRel: string);
  var
    Names: TStringArray;
    I: Integer;
    Name, FsChild, RelChild: string;
  begin
    AddState(CurFs, CurRel);
    Names := ListDir(CurFs);
    for I := 0 to High(Names) do
    begin
      Name := Names[I];
      if (not IncludeHidden) and IsHiddenName(Name) then
        Continue;
      FsChild := JoinPath(CurFs, Name, SepC);
      if DirectoryExists(FsChild) then
      begin
        RelChild := JoinPath(CurRel, Name, SepC);
        Recurse(FsChild, RelChild);
      end;
    end;
  end;

begin
  Recurse(FsDir, RelDir);
end;

function Glob(const Pattern: string; const RootDir: string;
  Recursive, IncludeHidden: Boolean): TStringArray;
var
  Lib: TPathLib;
  SepC: Char;
  DirOnly: Boolean;
  Pat: string;
  Comps: TStringArray;
  States, NewStates: TGlobStateArray;
  I, J, Ci: Integer;
  Comp: string;
  Last: Boolean;
  FsChild, RelChild: string;
  Names: TStringArray;
  StartFs, StartRel: string;
  Start: Integer;
  AbsPat: Boolean;

  procedure AddResult(const R: string);
  begin
    SetLength(Result, Length(Result) + 1);
    if DirOnly and (R <> '') and (R[Length(R)] <> SepC) then
      Result[High(Result)] := R + SepC
    else
      Result[High(Result)] := R;
  end;

  function Lex(const P: string): Boolean;
  begin
    Result := FileExists(P) or DirectoryExists(P);
  end;

begin
  Result := nil;
  if Pattern = '' then
    Exit;
  Lib := HostLib;
  try
    SepC := Lib.Sep;
    { On Windows '/' is the alternate separator (ntpath.altsep). }
    DirOnly := (Length(Pattern) > 1) and ((Pattern[Length(Pattern)] = SepC)
      or ((SepC = '\') and (Pattern[Length(Pattern)] = '/')));
    Pat := Pattern;
    if DirOnly then
      Pat := Copy(Pat, 1, Length(Pat) - 1);
    AbsPat := Lib.IsAbs(Pat);

    { split on host separator }
    Comps := nil;
    Start := 1;
    for I := 1 to Length(Pat) + 1 do
      if (I > Length(Pat)) or (Pat[I] = SepC) or
        ((SepC = '\') and (Pat[I] = '/')) then
      begin
        SetLength(Comps, Length(Comps) + 1);
        Comps[High(Comps)] := Copy(Pat, Start, I - Start);
        Start := I + 1;
      end;

    if AbsPat then
    begin
      StartFs := Copy(Pat, 1, 1);
      StartRel := Copy(Pat, 1, 1);
      { drop leading empty component produced by leading separator }
      if (Length(Comps) > 0) and (Comps[0] = '') then
      begin
        for I := 1 to High(Comps) do
          Comps[I - 1] := Comps[I];
        SetLength(Comps, Length(Comps) - 1);
      end;
    end
    else
    begin
      StartFs := RootDir;
      StartRel := '';
    end;

    if Length(Comps) = 0 then
    begin
      { pattern was '/' (or separator only) }
      if AbsPat and DirectoryExists(StartFs) then
        AddResult(StartRel);
      Exit;
    end;

    SetLength(States, 1);
    States[0].FsDir := StartFs;
    States[0].RelDir := StartRel;

    for Ci := 0 to High(Comps) do
    begin
      Comp := Comps[Ci];
      Last := Ci = High(Comps);
      NewStates := nil;
      for I := 0 to High(States) do
      begin
        if Recursive and (Comp = '**') then
        begin
          if Last then
            WalkAll(States[I].FsDir, States[I].RelDir, SepC,
              IncludeHidden, DirOnly, Result)
          else
          begin
            CollectDirs(States[I].FsDir, States[I].RelDir, SepC,
              IncludeHidden, NewStates);
          end;
          Continue;
        end;
        if HasMagic(Comp) then
        begin
          Names := ListDir(States[I].FsDir);
          for J := 0 to High(Names) do
          begin
            if FnMatchCase(Names[J], Comp) then
            begin
              if (not IncludeHidden) and IsHiddenName(Names[J]) and
                 not IsHiddenName(Comp) then
                Continue;
              FsChild := JoinPath(States[I].FsDir, Names[J], SepC);
              RelChild := JoinPath(States[I].RelDir, Names[J], SepC);
              if Last then
              begin
                if (not DirOnly) or DirectoryExists(FsChild) then
                  AddResult(RelChild);
              end
              else if DirectoryExists(FsChild) then
              begin
                SetLength(NewStates, Length(NewStates) + 1);
                NewStates[High(NewStates)].FsDir := FsChild;
                NewStates[High(NewStates)].RelDir := RelChild;
              end;
            end;
          end;
        end
        else
        begin
          FsChild := JoinPath(States[I].FsDir, Comp, SepC);
          RelChild := JoinPath(States[I].RelDir, Comp, SepC);
          if Last then
          begin
            if Lex(FsChild) and ((not DirOnly) or DirectoryExists(FsChild)) then
              AddResult(RelChild);
          end
          else if DirectoryExists(FsChild) then
          begin
            SetLength(NewStates, Length(NewStates) + 1);
            NewStates[High(NewStates)].FsDir := FsChild;
            NewStates[High(NewStates)].RelDir := RelChild;
          end;
        end;
      end;
      States := NewStates;
      if Length(States) = 0 then
        Break;
    end;
  finally
    Lib.Free;
  end;
end;

end.
