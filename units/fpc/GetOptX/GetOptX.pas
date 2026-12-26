unit GetOptX;

{ GetOptX - Free Pascal port of Python's getopt module.

  Translated from CPython 3.12.13 Lib/getopt.py: getopt, gnu_getopt and
  GetoptError, with do_longs, long_has_args, do_shorts and short_has_arg.
  See NOTICE.md for attribution and the change summary (PSF-2.0; full
  license text in LICENSE-PSF.txt).

  The unit is GetOptX because Free Pascal has a unit GetOpts, which works
  on the program's own command line with other rules.

  Adaptations:
    - The options come back as an array of TOptPair, and what is left of the
      arguments as an array of strings.
    - A short option is one character of UTF-8 text.
    - gettext is not asked for the messages, which are the English ones.
  Down-port seams:
    - dynamic arrays -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  { getopt.GetoptError; Message is its msg }
  EGetoptError = class(Exception)
  private
    FOpt: string;
  public
    constructor Create(const AMsg, AOpt: string);
    { the option that the message is about, without its hyphens }
    property Opt: string read FOpt;
  end;

  { an option as it was found, with its hyphens, and its argument or '' }
  TOptPair = record
    Name, Value: string;
  end;
  TOptPairArray = array of TOptPair;

{ getopt.getopt(Args, ShortOpts, LongOpts): the options, up to the first
  argument that is none; Rest is what comes after them. A letter of
  ShortOpts with ':' after it, and a name of LongOpts that ends with '=',
  takes an argument. Raises EGetoptError. }
function GetOpt(const Args: array of string; const ShortOpts: string;
  const LongOpts: array of string; out Rest: TStringArray): TOptPairArray;
{ getopt.gnu_getopt: options may also stand after other arguments, unless
  ShortOpts begins with '+' or POSIXLY_CORRECT is in the environment }
function GnuGetOpt(const Args: array of string; const ShortOpts: string;
  const LongOpts: array of string; out Rest: TStringArray): TOptPairArray;

implementation

constructor EGetoptError.Create(const AMsg, AOpt: string);
begin
  inherited Create(AMsg);
  FOpt := AOpt;
end;

procedure RaiseGetopt(const Fmt, Opt: string);
begin
  { DOWNPORT: raise -> error code }
  raise EGetoptError.Create(Format(Fmt, [Opt]), Opt);
end;

procedure AddOpt(var Opts: TOptPairArray; const Name, Value: string);
begin
  SetLength(Opts, Length(Opts) + 1);
  Opts[High(Opts)].Name := Name;
  Opts[High(Opts)].Value := Value;
end;

{ Returns has_arg; Opt becomes the full option name }
function LongHasArgs(var Opt: string;
  const LongOpts: array of string): Boolean;
var
  Possibilities: TStringArray;
  I: Integer;
begin
  { collect all names that begin with what was typed }
  Possibilities := nil;
  for I := 0 to High(LongOpts) do
    if Copy(LongOpts[I], 1, Length(Opt)) = Opt then
    begin
      SetLength(Possibilities, Length(Possibilities) + 1);
      Possibilities[High(Possibilities)] := LongOpts[I];
    end;
  if Length(Possibilities) = 0 then
    RaiseGetopt('option --%s not recognized', Opt);
  { Is there an exact match? }
  for I := 0 to High(Possibilities) do
    if Possibilities[I] = Opt then
      Exit(False);
  for I := 0 to High(Possibilities) do
    if Possibilities[I] = Opt + '=' then
      Exit(True);
  { No exact match, so better be unique. }
  if Length(Possibilities) > 1 then
    RaiseGetopt('option --%s not a unique prefix', Opt);
  Opt := Possibilities[0];
  { the = tells that a value must follow }
  Result := Opt[Length(Opt)] = '=';
  if Result then
    SetLength(Opt, Length(Opt) - 1);
end;

{ do_longs; Next is the index of the argument after this one }
procedure DoLongs(var Opts: TOptPairArray; Opt: string;
  const LongOpts, Args: array of string; var Next: Integer);
var
  I: Integer;
  OptArg: string;
  HasOptArg: Boolean;
begin
  { the value can stand in the same argument }
  I := Pos('=', Opt);
  HasOptArg := I > 0;
  OptArg := '';
  if HasOptArg then
  begin
    OptArg := Copy(Opt, I + 1, MaxInt);
    Opt := Copy(Opt, 1, I - 1);
  end;
  if LongHasArgs(Opt, LongOpts) then
  begin
    if not HasOptArg then
    begin
      { else it is the next argument }
      if Next > High(Args) then
        RaiseGetopt('option --%s requires argument', Opt);
      OptArg := Args[Next];
      Inc(Next);
    end;
  end
  else if HasOptArg then
    RaiseGetopt('option --%s must not have an argument', Opt);
  AddOpt(Opts, '--' + Opt, OptArg);
end;

{ the bytes of the first character of S from Index on }
function CharLength(const S: string; Index: Integer): Integer;
begin
  Result := 1;
  while (Index + Result <= Length(S)) and
    { the followers of a character in UTF-8 }
    ((Ord(S[Index + Result]) and $C0) = $80) do
    Inc(Result);
end;

function ShortHasArg(const Opt, ShortOpts: string): Boolean;
var
  I, Len: Integer;
begin
  Result := False;
  I := 1;
  while I <= Length(ShortOpts) do
  begin
    Len := CharLength(ShortOpts, I);
    if (Opt <> ':') and (Copy(ShortOpts, I, Len) = Opt) then
      { a colon behind the letter tells that a value must follow }
      Exit((I + Len <= Length(ShortOpts)) and (ShortOpts[I + Len] = ':'));
    Inc(I, Len);
  end;
  RaiseGetopt('option -%s not recognized', Opt);
end;

{ do_shorts }
procedure DoShorts(var Opts: TOptPairArray; OptString: string;
  const ShortOpts: string; const Args: array of string; var Next: Integer);
var
  Opt, OptArg: string;
begin
  while OptString <> '' do
  begin
    Opt := Copy(OptString, 1, CharLength(OptString, 1));
    { the rest can be more letters or the value }
    OptString := Copy(OptString, Length(Opt) + 1, MaxInt);
    OptArg := '';
    if ShortHasArg(Opt, ShortOpts) then
    begin
      { nothing left here, so the value is the next argument }
      if OptString = '' then
      begin
        if Next > High(Args) then
          RaiseGetopt('option -%s requires argument', Opt);
        OptString := Args[Next];
        Inc(Next);
      end;
      OptArg := OptString;
      OptString := '';
    end;
    AddOpt(Opts, '-' + Opt, OptArg);
  end;
end;

procedure AddRest(var Rest: TStringArray; const Args: array of string;
  First: Integer);
var
  I, Old: Integer;
begin
  if First > High(Args) then
    Exit;
  Old := Length(Rest);
  SetLength(Rest, Old + Length(Args) - First);
  for I := First to High(Args) do
    Rest[Old + I - First] := Args[I];
end;

function GetOpt(const Args: array of string; const ShortOpts: string;
  const LongOpts: array of string; out Rest: TStringArray): TOptPairArray;
var
  Next: Integer;
  Arg: string;
begin
  Result := nil;
  Rest := nil;
  Next := 0;
  while (Next <= High(Args)) and (Copy(Args[Next], 1, 1) = '-') and
    { a lone dash is a name, as for the standard input }
    (Args[Next] <> '-') do
  begin
    Arg := Args[Next];
    Inc(Next);
    if Arg = '--' then
      { two dashes end the options }
      Break;
    if Copy(Arg, 1, 2) = '--' then
      DoLongs(Result, Copy(Arg, 3, MaxInt), LongOpts, Args, Next)
    else
      DoShorts(Result, Copy(Arg, 2, MaxInt), ShortOpts, Args, Next);
  end;
  AddRest(Rest, Args, Next);
end;

function GnuGetOpt(const Args: array of string; const ShortOpts: string;
  const LongOpts: array of string; out Rest: TStringArray): TOptPairArray;
var
  Next: Integer;
  Arg, Shorts: string;
  AllOptionsFirst: Boolean;
begin
  Result := nil;
  Rest := nil;
  { Allow options after non-option arguments? }
  Shorts := ShortOpts;
  if Copy(Shorts, 1, 1) = '+' then
  begin
    Delete(Shorts, 1, 1);
    AllOptionsFirst := True;
  end
  else
    AllOptionsFirst := GetEnvironmentVariable('POSIXLY_CORRECT') <> '';
  Next := 0;
  while Next <= High(Args) do
  begin
    Arg := Args[Next];
    Inc(Next);
    if Arg = '--' then
    begin
      { all that comes after the two dashes is no option }
      AddRest(Rest, Args, Next);
      Break;
    end;
    if Copy(Arg, 1, 2) = '--' then
      DoLongs(Result, Copy(Arg, 3, MaxInt), LongOpts, Args, Next)
    { a lone dash is a name, not an option }
    else if (Copy(Arg, 1, 1) = '-') and (Arg <> '-') then
      DoShorts(Result, Copy(Arg, 2, MaxInt), Shorts, Args, Next)
    else if AllOptionsFirst then
    begin
      { the first name ends the options }
      AddRest(Rest, Args, Next - 1);
      Break;
    end
    else
    begin
      { keep the name and go on with the options }
      SetLength(Rest, Length(Rest) + 1);
      Rest[High(Rest)] := Arg;
    end;
  end;
end;

end.
