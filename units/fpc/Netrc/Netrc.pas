unit Netrc;

{ Netrc - Pascal port of Python's netrc module.
  Ported from CPython 3.12 Lib/netrc.py: the _netrclex token
  lexer (quoted tokens, backslash escapes, pushback) and the
  netrc parser transliterate the CPython logic, including
  comment-line skipping, macdef macro blocks, entry
  replacement on duplicate machine names, default-entry
  fallback in authenticators, and the __repr__ dump format.

  Deviations and Pascal adaptations (documented):
  - ENetrcParseError carries Msg/FileName/LineNo properties
    mirroring CPython's attributes; its Message is the
    CPython __str__ form ("msg (file, line N)", with None
    for missing parts).
  - The default ~/.netrc path uses HOME via SysUtils; the
    POSIX security check runs for the default file only.
  - A file that is not UTF-8 is read again in the encoding of
    the locale (PyIO.DefaultEncoding), as in CPython; when it
    is not in that either, the error is the
    ECodecsUnicodeDecodeError of the Codecs unit.
  - Missing files raise ENetrcError with an errno-style
    message instead of OSError.
  - Pascal-ergonomic addition: TNetrc.CreateFromText parses
    an in-memory string (never security-checked). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ENetrcError = class(Exception);

  ENetrcParseError = class(Exception)
  private
    FMsg: string;
    FFileName: string;
    FLineNo: Integer;
  public
    constructor Create(const Msg: string;
      const FileName: string = ''; LineNo: Integer = 0);
    property Msg: string read FMsg;
    property FileName: string read FFileName;
    property LineNo: Integer read FLineNo;
  end;

  TStrArrArray = array of TStringArray;

  TNetrc = class
  private
    FHostNames: TStringArray;
    FHostLogin: TStringArray;
    FHostAccount: TStringArray;
    FHostPassword: TStringArray;
    FMacroNames: TStringArray;
    FMacroLines: TStrArrArray;
    procedure SetHost(const Name, Login, Account,
      Password: string);
    procedure AddMacroLine(const Name, Line: string);
    procedure ResetMacro(const Name: string);
    procedure SecurityCheck(const FileName: string;
      DefaultNetrc: Boolean; const Login: string);
    procedure ParseText(const DisplayFile: string;
      const Text: string; DefaultNetrc: Boolean);
  public
    constructor Create;
    constructor CreateFromFile(const FileName: string);
    constructor CreateDefault;
    constructor CreateFromText(const Text: string;
      const DisplayFileName: string = '');
    function Authenticators(const Host: string;
      out Login, Account, Password: string): Boolean;
    function HostCount: Integer;
    function HostNameAt(Index: Integer): string;
    function MacroCount: Integer;
    function MacroNameAt(Index: Integer): string;
    function MacroLinesAt(Index: Integer): TStringArray;
    function ToNetrcText: string;
  end;

implementation

uses
{$IFDEF UNIX}
  BaseUnix, UnixType, PyErrors, PwdX,
{$ENDIF}
  Codecs, PyIO;

{ ---- helpers ---- }

{ CPython's netrc opens the file in text mode, whose universal newlines
  turn CRLF and lone CR into LF. Without this a .netrc saved on Windows
  never ends a macdef block (its blank line is #13#10, not #10). }
function UniversalNewlines(const S: string): string;
var
  I, J: Integer;
begin
  SetLength(Result, Length(S));
  J := 0;
  I := 1;
  while I <= Length(S) do
  begin
    Inc(J);
    if S[I] = #13 then
    begin
      Result[J] := #10;
      if (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
    end
    else
      Result[J] := S[I];
    Inc(I);
  end;
  SetLength(Result, J);
end;

function ReadWholeFile(const FileName: string): string;
var
  FS: TFileStream;
  Bytes: TByteArray;
  N: Integer;
begin
  Bytes := nil;
  FS := TFileStream.Create(FileName, fmOpenRead);
  try
    SetLength(Bytes, FS.Size);
    if FS.Size > 0 then
    begin
      N := FS.Read(Bytes[0], FS.Size);
      SetLength(Bytes, N);
    end;
  finally
    FS.Free;
  end;
  try
    Result := Codecs.CodecDecodeBytes(Bytes, 'utf-8');
  except
    on ECodecsUnicodeDecodeError do
      Result := Codecs.CodecDecodeBytes(Bytes, PyIO.DefaultEncoding);
  end;
  Result := UniversalNewlines(Result);
end;

function PyReprStr(const S: string): string;
var
  I: Integer;
  Quote: Char;
begin
  Quote := '''';
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      '\': Result := Result + '\\';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #9: Result := Result + '\t';
    else
      if S[I] = Quote then
        Result := Result + '\' + Quote
      else if Ord(S[I]) < 32 then
        Result := Result + Format('\x%02x', [Ord(S[I])])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + Quote;
end;

{ ---- error ---- }

constructor ENetrcParseError.Create(const Msg: string;
  const FileName: string; LineNo: Integer);
var
  FilePart, LinePart: string;
begin
  FMsg := Msg;
  FFileName := FileName;
  FLineNo := LineNo;
  if FileName = '' then
    FilePart := 'None'
  else
    FilePart := FileName;
  if LineNo = 0 then
    LinePart := 'None'
  else
    LinePart := IntToStr(LineNo);
  inherited Create(Format('%s (%s, line %s)',
    [Msg, FilePart, LinePart]));
end;

{ ---- lexer (transliterated _netrclex) ---- }

type
  TNetrcLexer = class
  private
    FText: string;
    FPos: Integer;
    FLineNo: Integer;
    FPushback: TStringArray;
    function ReadChar: string;
    function IsWhitespace(const Ch: string): Boolean;
  public
    constructor Create(const Text: string);
    function GetToken: string;
    procedure PushToken(const Token: string);
    function ReadLineRaw: string;
    property LineNo: Integer read FLineNo;
  end;

constructor TNetrcLexer.Create(const Text: string);
begin
  inherited Create;
  FText := Text;
  FPos := 1;
  FLineNo := 1;
  FPushback := nil;
end;

function TNetrcLexer.ReadChar: string;
begin
  if FPos > Length(FText) then
    Exit('');
  Result := FText[FPos];
  Inc(FPos);
  if Result = #10 then
    Inc(FLineNo);
end;

function TNetrcLexer.IsWhitespace(const Ch: string): Boolean;
begin
  Result := (Ch = #10) or (Ch = #9) or (Ch = #13) or
    (Ch = ' ');
end;

function TNetrcLexer.GetToken: string;
var
  Ch: string;
  I: Integer;
begin
  Result := '';
  if Length(FPushback) > 0 then
  begin
    Result := FPushback[0];
    for I := 0 to High(FPushback) - 1 do
      FPushback[I] := FPushback[I + 1];
    SetLength(FPushback, Length(FPushback) - 1);
    Exit;
  end;
  while True do
  begin
    Ch := ReadChar;
    if Ch = '' then
      Exit(Result);
    if IsWhitespace(Ch) then
      Continue;
    if Ch = '"' then
    begin
      while True do
      begin
        Ch := ReadChar;
        if Ch = '' then
          Exit(Result);
        if Ch = '"' then
          Exit(Result);
        if Ch = '\' then
          Ch := ReadChar;
        Result := Result + Ch;
      end;
    end
    else
    begin
      if Ch = '\' then
        Ch := ReadChar;
      Result := Result + Ch;
      while True do
      begin
        Ch := ReadChar;
        if Ch = '' then
          Exit(Result);
        if IsWhitespace(Ch) then
          Exit(Result);
        if Ch = '\' then
          Ch := ReadChar;
        Result := Result + Ch;
      end;
    end;
  end;
end;

procedure TNetrcLexer.PushToken(const Token: string);
begin
  SetLength(FPushback, Length(FPushback) + 1);
  FPushback[High(FPushback)] := Token;
end;

function TNetrcLexer.ReadLineRaw: string;
var
  Start: Integer;
begin
  Start := FPos;
  while (FPos <= Length(FText)) and (FText[FPos] <> #10) do
    Inc(FPos);
  if FPos <= Length(FText) then
    Inc(FPos); { include the newline }
  Result := Copy(FText, Start, FPos - Start);
end;

{ ---- TNetrc ---- }

constructor TNetrc.Create;
begin
  inherited Create;
  FHostNames := nil;
  FHostLogin := nil;
  FHostAccount := nil;
  FHostPassword := nil;
  FMacroNames := nil;
  FMacroLines := nil;
end;

constructor TNetrc.CreateFromFile(const FileName: string);
var
  Text: string;
begin
  Create;
  if not FileExists(FileName) then
    raise ENetrcError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [FileName]));
  Text := ReadWholeFile(FileName);
  ParseText(FileName, Text, False);
end;

constructor TNetrc.CreateDefault;
var
  FileName, Text: string;
begin
  Create;
  FileName := IncludeTrailingPathDelimiter(
    GetEnvironmentVariable('HOME')) + '.netrc';
  if not FileExists(FileName) then
    raise ENetrcError.Create(Format(
      '[Errno 2] No such file or directory: ''%s''',
      [FileName]));
  Text := ReadWholeFile(FileName);
  ParseText(FileName, Text, True);
end;

constructor TNetrc.CreateFromText(const Text: string;
  const DisplayFileName: string);
begin
  Create;
  ParseText(DisplayFileName, Text, False);
end;

procedure TNetrc.SetHost(const Name, Login, Account,
  Password: string);
var
  I: Integer;
begin
  for I := 0 to High(FHostNames) do
    if FHostNames[I] = Name then
    begin
      FHostLogin[I] := Login;
      FHostAccount[I] := Account;
      FHostPassword[I] := Password;
      Exit;
    end;
  SetLength(FHostNames, Length(FHostNames) + 1);
  SetLength(FHostLogin, Length(FHostLogin) + 1);
  SetLength(FHostAccount, Length(FHostAccount) + 1);
  SetLength(FHostPassword, Length(FHostPassword) + 1);
  FHostNames[High(FHostNames)] := Name;
  FHostLogin[High(FHostLogin)] := Login;
  FHostAccount[High(FHostAccount)] := Account;
  FHostPassword[High(FHostPassword)] := Password;
end;

procedure TNetrc.ResetMacro(const Name: string);
var
  I: Integer;
begin
  for I := 0 to High(FMacroNames) do
    if FMacroNames[I] = Name then
    begin
      FMacroLines[I] := nil;
      Exit;
    end;
  SetLength(FMacroNames, Length(FMacroNames) + 1);
  SetLength(FMacroLines, Length(FMacroLines) + 1);
  FMacroNames[High(FMacroNames)] := Name;
  FMacroLines[High(FMacroLines)] := nil;
end;

procedure TNetrc.AddMacroLine(const Name, Line: string);
var
  I: Integer;
begin
  for I := 0 to High(FMacroNames) do
    if FMacroNames[I] = Name then
    begin
      SetLength(FMacroLines[I], Length(FMacroLines[I]) + 1);
      FMacroLines[I][High(FMacroLines[I])] := Line;
      Exit;
    end;
end;

{$IFDEF UNIX}
{ pwd.getpwuid(uid)[0], or the number of an unknown user }
function OwnerName(Uid: Int64): string;
begin
  try
    Result := PwdX.GetPwUid(Uid).PwName;
  except
    on EPyKeyError do
      Result := 'uid ' + IntToStr(Uid);
  end;
end;
{$ENDIF}

procedure TNetrc.SecurityCheck(const FileName: string;
  DefaultNetrc: Boolean; const Login: string);
{$IFDEF UNIX}
var
  St: Stat;
  Rc: cint;
{$ENDIF}
begin
  if not DefaultNetrc then
    Exit;
  if Login = 'anonymous' then
    Exit;
  {$IFDEF UNIX}
  Rc := FpStat(FileName, St);
  if Rc <> 0 then
    Exit;
  if St.st_uid <> FpGetuid then
    raise ENetrcParseError.Create(Format(
      '~/.netrc file owner (%s, %s) does not match current user',
      [OwnerName(St.st_uid), OwnerName(FpGetuid)]));
  if (St.st_mode and (S_IRWXG or S_IRWXO)) <> 0 then
    raise ENetrcParseError.Create(
      '~/.netrc access too permissive: access permissions ' +
      'must restrict access to only the owner');
  {$ENDIF}
end;

procedure TNetrc.ParseText(const DisplayFile: string;
  const Text: string; DefaultNetrc: Boolean);
var
  Lexer: TNetrcLexer;
  Toplevel, EntryName, Login, Account, Password, Tt, Line: string;
  SavedLineno, PrevLineno: Integer;
begin
  Lexer := TNetrcLexer.Create(Text);
  try
    while True do
    begin
      SavedLineno := Lexer.LineNo;
      Toplevel := Lexer.GetToken;
      if Toplevel = '' then
        Break;
      if Toplevel[1] = '#' then
      begin
        if (Lexer.LineNo = SavedLineno) and
          (Length(Toplevel) = 1) then
          Lexer.ReadLineRaw;
        Continue;
      end;
      if Toplevel = 'machine' then
        EntryName := Lexer.GetToken
      else if Toplevel = 'default' then
        EntryName := 'default'
      else if Toplevel = 'macdef' then
      begin
        EntryName := Lexer.GetToken;
        ResetMacro(EntryName);
        while True do
        begin
          Line := Lexer.ReadLineRaw;
          if Line = '' then
            raise ENetrcParseError.Create(
              'Macro definition missing null line terminator.',
              DisplayFile, Lexer.LineNo);
          if Line = #10 then
            Break;
          AddMacroLine(EntryName, Line);
        end;
        Continue;
      end
      else
        raise ENetrcParseError.Create(Format(
          'bad toplevel token %s', [PyReprStr(Toplevel)]),
          DisplayFile, Lexer.LineNo);
      if EntryName = '' then
        raise ENetrcParseError.Create(Format(
          'missing %s name', [PyReprStr(Toplevel)]),
          DisplayFile, Lexer.LineNo);
      Login := '';
      Account := '';
      Password := '';
      while True do
      begin
        PrevLineno := Lexer.LineNo;
        Tt := Lexer.GetToken;
        if (Tt <> '') and (Tt[1] = '#') then
        begin
          if Lexer.LineNo = PrevLineno then
            Lexer.ReadLineRaw;
          Continue;
        end;
        if (Tt = '') or (Tt = 'machine') or
          (Tt = 'default') or (Tt = 'macdef') then
        begin
          SetHost(EntryName, Login, Account, Password);
          Lexer.PushToken(Tt);
          Break;
        end
        else if (Tt = 'login') or (Tt = 'user') then
          Login := Lexer.GetToken
        else if Tt = 'account' then
          Account := Lexer.GetToken
        else if Tt = 'password' then
          Password := Lexer.GetToken
        else
          raise ENetrcParseError.Create(Format(
            'bad follower token %s', [PyReprStr(Tt)]),
            DisplayFile, Lexer.LineNo);
      end;
      SecurityCheck(DisplayFile, DefaultNetrc, Login);
    end;
  finally
    Lexer.Free;
  end;
end;

function TNetrc.Authenticators(const Host: string;
  out Login, Account, Password: string): Boolean;
var
  I: Integer;
begin
  Login := '';
  Account := '';
  Password := '';
  for I := 0 to High(FHostNames) do
    if FHostNames[I] = Host then
    begin
      Login := FHostLogin[I];
      Account := FHostAccount[I];
      Password := FHostPassword[I];
      Exit(True);
    end;
  for I := 0 to High(FHostNames) do
    if FHostNames[I] = 'default' then
    begin
      Login := FHostLogin[I];
      Account := FHostAccount[I];
      Password := FHostPassword[I];
      Exit(True);
    end;
  Result := False;
end;

function TNetrc.HostCount: Integer;
begin
  Result := Length(FHostNames);
end;

function TNetrc.HostNameAt(Index: Integer): string;
begin
  Result := FHostNames[Index];
end;

function TNetrc.MacroCount: Integer;
begin
  Result := Length(FMacroNames);
end;

function TNetrc.MacroNameAt(Index: Integer): string;
begin
  Result := FMacroNames[Index];
end;

function TNetrc.MacroLinesAt(Index: Integer): TStringArray;
begin
  Result := Copy(FMacroLines[Index]);
end;

function TNetrc.ToNetrcText: string;
var
  I, J: Integer;
begin
  Result := '';
  for I := 0 to High(FHostNames) do
  begin
    Result := Result + Format('machine %s'#10#9'login %s'#10,
      [FHostNames[I], FHostLogin[I]]);
    if FHostAccount[I] <> '' then
      Result := Result + Format(#9'account %s'#10,
        [FHostAccount[I]]);
    Result := Result + Format(#9'password %s'#10,
      [FHostPassword[I]]);
  end;
  for I := 0 to High(FMacroNames) do
  begin
    Result := Result + Format('macdef %s'#10,
      [FMacroNames[I]]);
    for J := 0 to High(FMacroLines[I]) do
      Result := Result + FMacroLines[I][J];
    Result := Result + #10;
  end;
end;

end.
