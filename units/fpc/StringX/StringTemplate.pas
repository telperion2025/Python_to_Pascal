unit StringTemplate;

{ StringTemplate - string.Template with patterns of its own.

  Translated from the class Template of CPython 3.12.13 Lib/string.py
  (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt). In Python a subclass sets
  the attributes delimiter, idpattern, braceidpattern, flags or pattern.
  Here they are properties of TPatternTemplate, a TTemplate of StringX that
  finds its placeholders with the unit Re. TTemplate itself knows the
  default pattern only, and needs no Re.

  Adaptations:
  - The pattern is compiled when it is first needed, so an error in it is
    raised by the first method, not when a class is made.
  - The ValueError for a pattern that matches with none of its groups has
    the text without the pattern.
  - BraceIdPattern and Pattern are '' for None.
  - A Pattern needs all four groups. Python raises the IndexError for a
    missing one only when it comes to it. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, StringX, Re;

type
  TPatternTemplate = class(TTemplate)
  private
    FIdPattern: string;
    FBraceIdPattern: string;
    FFlags: Integer;
    FPattern: string;
    { what FCompiled was made of }
    FSource: string;
    FSourceFlags: Integer;
    FCompiled: TRePattern;
    FMatches: TReMatchList;
    procedure ClearMatches;
    procedure Compile;
    function GroupOf(const Name: string): Integer;
  protected
    function NextMatch(var Cursor: Integer; out Kind: TMatchKind;
      out Name: string; out MatchStart, MatchEnd: Integer): Boolean; override;
    procedure ValidateDelimiter; override;
  public
    constructor Create(const ATemplate: string);
    destructor Destroy; override;
    { an expression for the names, and one for those in braces }
    property IdPattern: string read FIdPattern write FIdPattern;
    property BraceIdPattern: string read FBraceIdPattern
      write FBraceIdPattern;
    { RE_IGNORECASE, unless the program sets others }
    property Flags: Integer read FFlags write FFlags;
    { the whole expression, with the groups escaped, named, braced and
      invalid; the other attributes but Flags do not count then }
    property Pattern: string read FPattern write FPattern;
  end;

implementation

constructor TPatternTemplate.Create(const ATemplate: string);
begin
  inherited Create(ATemplate);
  { r'[a-z]' matches to non-ASCII letters when used with IGNORECASE, but
    without the ASCII flag. }
  FIdPattern := '(?a:[_a-z][_a-z0-9]*)';
  FFlags := RE_IGNORECASE;
end;

destructor TPatternTemplate.Destroy;
begin
  ClearMatches;
  FCompiled.Free;
  inherited Destroy;
end;

procedure TPatternTemplate.ClearMatches;
var
  I: Integer;
begin
  for I := 0 to High(FMatches) do
    FMatches[I].Free;
  FMatches := nil;
end;

procedure TPatternTemplate.ValidateDelimiter;
begin
  { an empty one is allowed: the expression copes with it }
end;

{ __init_subclass__ }
procedure TPatternTemplate.Compile;
var
  Source, Delim, BraceId: string;
begin
  Source := FPattern;
  if Source = '' then
  begin
    Delim := Re.ReEscape(Delimiter);
    BraceId := FBraceIdPattern;
    if BraceId = '' then
      BraceId := FIdPattern;
    { an escaped delimiter, a name, a name in braces, or something wrong }
    Source := Delim + '(?:'#10 +
      '(?P<escaped>' + Delim + ')|'#10 +
      '(?P<named>' + FIdPattern + ')|'#10 +
      '{(?P<braced>' + BraceId + ')}|'#10 +
      '(?P<invalid>)'#10 +
      ')'#10;
  end;
  if (FCompiled <> nil) and (Source = FSource) and
    (FFlags = FSourceFlags) then
    Exit;
  { its matches belong to it }
  ClearMatches;
  FreeAndNil(FCompiled);
  FCompiled := TRePattern.Create(Source, FFlags or RE_VERBOSE);
  FSource := Source;
  FSourceFlags := FFlags;
end;

{ the number of a group of the pattern }
function TPatternTemplate.GroupOf(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 1 to FCompiled.Groups do
    if FCompiled.IndexGroup[I] = Name then
      Exit(I);
  raise EPyIndexError.Create('no such group');
end;

{ Cursor is the number of the next match }
function TPatternTemplate.NextMatch(var Cursor: Integer;
  out Kind: TMatchKind; out Name: string;
  out MatchStart, MatchEnd: Integer): Boolean;
var
  M: TReMatch;
begin
  Kind := mkUnknown;
  Name := '';
  MatchStart := 0;
  MatchEnd := 0;
  FInvalidAt := 0;
  if Cursor = 1 then
  begin
    Compile;
    ClearMatches;
    FMatches := FCompiled.FindIter(TemplateText);
  end;
  if Cursor > Length(FMatches) then
    Exit(False);
  M := FMatches[Cursor - 1];
  Inc(Cursor);
  Result := True;
  MatchStart := M.ByteStart + 1;
  MatchEnd := M.ByteEnd;
  if M.Matched(GroupOf('invalid')) then
    FInvalidAt := M.ByteStart(GroupOf('invalid')) + 1;
  { named = mo.group('named') or mo.group('braced') }
  Name := M.Group(GroupOf('named'));
  if Name <> '' then
    Kind := mkNamed
  else if M.Matched(GroupOf('braced')) then
  begin
    Kind := mkBraced;
    Name := M.Group(GroupOf('braced'));
  end
  else if M.Matched(GroupOf('escaped')) then
    Kind := mkEscaped
  else if FInvalidAt > 0 then
    Kind := mkInvalid
  else if M.Matched(GroupOf('named')) then
    Kind := mkEmpty;
end;

end.
