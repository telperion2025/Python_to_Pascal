unit XmlEvents;

{ XmlEvents - the event parser under xmlrpc: what the ExpatParser class of
  Lib/xmlrpc/client.py uses of pyexpat, translated from the expat that
  CPython 3.12 contains (Modules/expat: xmltok.c, xmltok_impl.c, xmlrole.c,
  xmlparse.c; MIT license, see NOTICE.md) and from Modules/pyexpat.c.

  TXmlEventParser takes a document in pieces and reports start tags, end
  tags and character data in document order. The errors are expat's, with
  its texts and its positions, as ExpatError.

  Deviations and gaps:
  - Only the three events that xmlrpc uses are reported. The attributes of
    a tag are checked but not passed on.
  - No external entities and no external DTD subset, as pyexpat without
    their handlers. No namespace processing.
  - The text is converted to UTF-8 first and then scanned. In a document
    in an 8-bit encoding the characters allowed in names are therefore those
    of UTF-8; expat has a slightly different table for ISO-8859-1.
  - The limit on what entities may expand to (100 times the input, above
    8 MiB) counts the text of the entities and not each reference. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors;

type
  { xml.parsers.expat.ExpatError }
  EExpatError = class(EPyError)
  public
    Code, Line, Offset: Integer;
    function PyName: string; override;
  end;

  TXmlTextEvent = procedure(const Text: string) of object;

  TXmlEncoding = (xeUnknown, xeUtf8, xeUtf16LE, xeUtf16BE, xeMapped);

  TXmlEntity = record
    Name, Text: string;
    HasText, IsBinary, IsOpen: Boolean;
  end;

  TXmlOpenEntity = record
    Index: Integer;       { in FEntities }
    Position: Integer;    { how much of the text has been read }
    StartLevel: Integer;
  end;

  TXmlEventParser = class
  private
    FOnStart, FOnEnd, FOnData: TXmlTextEvent;
    FProtocolUtf8: Boolean;
    FEncoding: TXmlEncoding;
    FMap: array[Char] of string;
    FRaw: RawByteString;        { bytes that are not converted yet }
    FTail: Integer;             { what an incomplete character at the end is }
    FHasBom: Boolean;
    FBuf: string;               { the text from the current token on }
    FEvent: Integer;            { where an error is, an offset in FBuf }
    FAfter: Integer;            { where to go on after an entity }
    FCounted: Integer;          { how much of FBuf is in FLine, FColumn }
    FLine, FColumn: Integer;
    FFinal, FFinished: Boolean;
    FWaiting: Integer;          { bytes of a token that was incomplete }
    FPhase: Integer;
    FState: Integer;            { of the prolog }
    FLevel: Integer;
    FConnectors: string;
    FStandalone, FKeepProcessing, FHasParamRefs: Boolean;
    FHasDeclEntity: Boolean;
    FDeclEntity: Integer;
    FInCdata: Boolean;
    FTags: array of string;
    FTagCount: Integer;
    FEntities: array of TXmlEntity;
    FOpen: array of TXmlOpenEntity;
    FDirect, FIndirect: Int64;
    procedure Fail(Code: Integer);
    procedure FailAt(Code, Position: Integer);
    procedure CountTo(Position: Integer);
    procedure Account(Main: Boolean; Count: Integer);
    procedure Convert;
    procedure ConvertUtf16;
    procedure UseCodec(const Name: string);
    procedure XmlDecl(S, Next: PChar);
    function FindEntity(const Name: string): Integer;
    function NewEntity(const Name: string): Integer;
    function Role(Tok: Integer; S, Next: PChar): Integer;
    procedure CheckAttributeValue(Main: Boolean; P, E: PChar);
    procedure CheckAttributes(Main: Boolean; P: PChar);
    function EntityValue(P, E: PChar): string;
    procedure CheckPublicId(P, E: PChar);
    procedure Consume(var S: PChar; Next: PChar);
    function RunProlog: Boolean;
    function RunContent: Boolean;
    function RunEpilog: Boolean;
    function Content(Main: Boolean; var S: PChar; E: PChar;
      StartLevel: Integer): Boolean;
    function Cdata(Main: Boolean; var S: PChar; E: PChar): Boolean;
    procedure Run;
    procedure Data(P, E: PChar);
    function MainEnd: PChar;
  public
    { ProtocolUtf8: the text is UTF-8 whatever the document says, as when
      Python passes a str }
    constructor Create(ProtocolUtf8: Boolean = False);
    procedure Feed(const Bytes: RawByteString; IsFinal: Boolean = False);
    procedure Close;
    property OnStart: TXmlTextEvent read FOnStart write FOnStart;
    property OnEnd: TXmlTextEvent read FOnEnd write FOnEnd;
    property OnData: TXmlTextEvent read FOnData write FOnData;
  end;

{ XML_ErrorString }
function XmlErrorString(Code: Integer): string;

implementation

uses
  PyTypes, Codecs, Encodings;

type
  { the classes of bytes, BT_... in xmltok_impl.h }
  TByteType = (btNonXml, btMalform, btLt, btAmp, btRsqb, btLead2, btLead3,
    btLead4, btTrail, btCr, btLf, btGt, btQuot, btApos, btEquals, btQuest,
    btExcl, btSol, btSemi, btNum, btLsqb, btS, btNmStrt, btHex, btDigit,
    btName, btMinus, btOther, btPercnt, btLpar, btRpar, btAst, btPlus,
    btComma, btVerbar);

{$I expat_names.inc}

const
  { tokens, XML_TOK_... }
  tkTrailingRsqb = -5;
  tkNone = -4;
  tkTrailingCr = -3;
  tkPartialChar = -2;
  tkPartial = -1;
  tkInvalid = 0;
  tkStartTagAtts = 1;
  tkStartTag = 2;
  tkEmptyElementAtts = 3;
  tkEmptyElement = 4;
  tkEndTag = 5;
  tkDataChars = 6;
  tkDataNewline = 7;
  tkCdataOpen = 8;
  tkEntityRef = 9;
  tkCharRef = 10;
  tkPi = 11;
  tkXmlDecl = 12;
  tkComment = 13;
  tkPrologS = 15;
  tkDeclOpen = 16;
  tkDeclClose = 17;
  tkName = 18;
  tkNmToken = 19;
  tkPoundName = 20;
  tkOr = 21;
  tkPercent = 22;
  tkOpenParen = 23;
  tkCloseParen = 24;
  tkOpenBracket = 25;
  tkCloseBracket = 26;
  tkLiteral = 27;
  tkParamEntityRef = 28;
  tkInstanceStart = 29;
  tkNameQuestion = 30;
  tkNameAsterisk = 31;
  tkNamePlus = 32;
  tkCondSectOpen = 33;
  tkCondSectClose = 34;
  tkCloseParenQuestion = 35;
  tkCloseParenAsterisk = 36;
  tkCloseParenPlus = 37;
  tkComma = 38;
  tkAttributeValueS = 39;
  tkCdataClose = 40;

  { errors, XML_ERROR_... }
  xerSyntax = 2;
  xerNoElements = 3;
  xerInvalidToken = 4;
  xerUnclosedToken = 5;
  xerPartialChar = 6;
  xerTagMismatch = 7;
  xerDuplicateAttribute = 8;
  xerJunkAfterDoc = 9;
  xerParamEntityRef = 10;
  xerUndefinedEntity = 11;
  xerRecursiveEntity = 12;
  xerAsyncEntity = 13;
  xerBadCharRef = 14;
  xerBinaryEntity = 15;
  xerAttributeExternal = 16;
  xerMisplacedPi = 17;
  xerUnknownEncoding = 18;
  xerIncorrectEncoding = 19;
  xerUnclosedCdata = 20;
  xerXmlDecl = 30;
  xerPublicId = 32;
  xerAmplification = 43;

  ErrorTexts: array[2..20] of string = (
    'syntax error',
    'no element found',
    'not well-formed (invalid token)',
    'unclosed token',
    'partial character',
    'mismatched tag',
    'duplicate attribute',
    'junk after document element',
    'illegal parameter entity reference',
    'undefined entity',
    'recursive entity reference',
    'asynchronous entity',
    'reference to invalid character number',
    'reference to binary entity',
    'reference to external entity in attribute',
    'XML or text declaration not at start of entity',
    'unknown encoding',
    'encoding specified in XML declaration is incorrect',
    'unclosed CDATA section');

  { what the parser is reading, instead of a processor function }
  phProlog = 0;
  phContent = 1;
  phEpilog = 2;

  { the states of the prolog, the handlers of xmlrole.c }
  psProlog0 = 0;
  psProlog1 = 1;
  psProlog2 = 2;
  psDoctype0 = 3;
  psDoctype1 = 4;
  psDoctype2 = 5;
  psDoctype3 = 6;
  psDoctype4 = 7;
  psDoctype5 = 8;
  psInternalSubset = 9;
  psEntity0 = 10;
  psEntity1 = 11;
  psEntity2 = 12;
  psEntity3 = 13;
  psEntity4 = 14;
  psEntity5 = 15;
  psEntity6 = 16;
  psEntity7 = 17;
  psEntity8 = 18;
  psEntity9 = 19;
  psEntity10 = 20;
  psNotation0 = 21;
  psNotation1 = 22;
  psNotation2 = 23;
  psNotation3 = 24;
  psNotation4 = 25;
  psAttlist0 = 26;
  psAttlist1 = 27;
  psAttlist2 = 28;
  psAttlist3 = 29;
  psAttlist4 = 30;
  psAttlist5 = 31;
  psAttlist6 = 32;
  psAttlist7 = 33;
  psAttlist8 = 34;
  psAttlist9 = 35;
  psElement0 = 36;
  psElement1 = 37;
  psElement2 = 38;
  psElement3 = 39;
  psElement4 = 40;
  psElement5 = 41;
  psElement6 = 42;
  psElement7 = 43;
  psDeclClose = 44;
  psError = 45;

  { roles, XML_ROLE_...: those that RunProlog acts on; every other role
    is roNone }
  roError = -1;
  roNone = 0;
  roXmlDecl = 1;
  roInstanceStart = 2;
  roPublicId = 3;
  roDoctypePublicId = 4;
  roDoctypeSystemId = 5;
  roGeneralEntityName = 6;
  roParamEntityName = 7;
  roEntityValue = 8;
  roNotationName = 9;
  roAttributeValue = 10;
  roGroupOpen = 11;
  roGroupSequence = 12;
  roGroupChoice = 13;
  roParamEntityRef = 14;

  { XML_AMPLIFICATION_... }
  MaxAmplification = 100;
  AmplificationThreshold = 8388608;

var
  Types: array[Char] of TByteType;

procedure InitTypes;
var
  C: Char;
begin
  for C := #0 to #255 do
    case C of
      #9, ' ': Types[C] := btS;
      #10: Types[C] := btLf;
      #13: Types[C] := btCr;
      '!': Types[C] := btExcl;
      '"': Types[C] := btQuot;
      '#': Types[C] := btNum;
      '%': Types[C] := btPercnt;
      '&': Types[C] := btAmp;
      '''': Types[C] := btApos;
      '(': Types[C] := btLpar;
      ')': Types[C] := btRpar;
      '*': Types[C] := btAst;
      '+': Types[C] := btPlus;
      ',': Types[C] := btComma;
      '-': Types[C] := btMinus;
      '.': Types[C] := btName;
      '/': Types[C] := btSol;
      '0'..'9': Types[C] := btDigit;
      ';': Types[C] := btSemi;
      '<': Types[C] := btLt;
      '=': Types[C] := btEquals;
      '>': Types[C] := btGt;
      '?': Types[C] := btQuest;
      'A'..'F', 'a'..'f': Types[C] := btHex;
      { a colon is a letter without namespace processing }
      ':', 'G'..'Z', 'g'..'z', '_': Types[C] := btNmStrt;
      '[': Types[C] := btLsqb;
      ']': Types[C] := btRsqb;
      '|': Types[C] := btVerbar;
      '$', '@', '\', '^', '`', '{', '}', '~', #127: Types[C] := btOther;
      #$80..#$BF: Types[C] := btTrail;
      #$C0..#$DF: Types[C] := btLead2;
      #$E0..#$EF: Types[C] := btLead3;
      #$F0..#$F4: Types[C] := btLead4;
      #$FE, #$FF: Types[C] := btMalform;
    else
      Types[C] := btNonXml;
    end;
end;

{ ---- characters, xmltok.c ---- }

function InvalidChar(P: PChar; N: Integer): Boolean;
var
  A, B, C, D: Byte;
begin
  A := Byte(P[0]);
  B := Byte(P[1]);
  case N of
    2: Result := (A < $C2) or (B and $C0 <> $80);
    3:
      begin
        C := Byte(P[2]);
        Result := (B and $C0 <> $80) or (C and $C0 <> $80) or
          ((A = $EF) and (B = $BF) and (C > $BD)) or
          ((A = $E0) and (B < $A0)) or ((A = $ED) and (B > $9F));
      end;
  else
    C := Byte(P[2]);
    D := Byte(P[3]);
    Result := (B and $C0 <> $80) or (C and $C0 <> $80) or
      (D and $C0 <> $80) or ((A = $F0) and (B < $90)) or
      ((A = $F4) and (B > $8F));
  end;
end;

function IsNameChar(P: PChar; N: Integer; Start: Boolean): Boolean;
var
  A, B, Last, Page, Index: Integer;
begin
  A := Byte(P[0]);
  B := Byte(P[1]);
  case N of
    2:
      begin
        Page := (A shr 2) and 7;
        Index := ((A and 3) shl 1) + ((B shr 5) and 1);
        Last := B and $1F;
      end;
    3:
      begin
        Page := ((A and $F) shl 4) + ((B shr 2) and $F);
        Last := Byte(P[2]);
        Index := ((B and 3) shl 1) + ((Last shr 5) and 1);
        Last := Last and $1F;
      end;
  else
    Exit(False);
  end;
  if Start then
    Page := NmStrtPages[Page]
  else
    Page := NamePages[Page];
  Result := NamingBitmap[Page shl 3 + Index] and (LongWord(1) shl Last) <> 0;
end;

function LeadLength(T: TByteType): Integer;
begin
  Result := Ord(T) - Ord(btLead2) + 2;
end;

type
  TStep = (stDone, stOther, stFail);

{ CHECK_NAME_CASES and CHECK_NMSTRT_CASES: steps over a character of a
  name; stOther when the byte needs another case, stFail with the token }
function NameStep(var P: PChar; E: PChar; Start: Boolean; out Tok: Integer;
  var Next: PChar): TStep;
var
  T: TByteType;
  N: Integer;
begin
  Tok := tkInvalid;
  T := Types[P^];
  case T of
    btNmStrt, btHex:
      begin
        Inc(P);
        Result := stDone;
      end;
    btDigit, btName, btMinus:
      if Start then
        Result := stOther
      else
      begin
        Inc(P);
        Result := stDone;
      end;
    btLead2, btLead3, btLead4:
      begin
        N := LeadLength(T);
        Result := stFail;
        if E - P < N then
          Tok := tkPartialChar
        else if InvalidChar(P, N) or not IsNameChar(P, N, Start) then
          Next := P
        else
        begin
          Inc(P, N);
          Result := stDone;
        end;
      end;
  else
    Result := stOther;
  end;
end;

{ INVALID_CASES: steps over a character of more than one byte; stOther for
  a valid character of one byte }
function AnyStep(var P: PChar; E: PChar; out Tok: Integer;
  var Next: PChar): TStep;
var
  T: TByteType;
  N: Integer;
begin
  Tok := tkInvalid;
  T := Types[P^];
  case T of
    btLead2, btLead3, btLead4:
      begin
        N := LeadLength(T);
        Result := stFail;
        if E - P < N then
          Tok := tkPartialChar
        else if InvalidChar(P, N) then
          Next := P
        else
        begin
          Inc(P, N);
          Result := stDone;
        end;
      end;
    btNonXml, btMalform, btTrail:
      begin
        Next := P;
        Result := stFail;
      end;
  else
    Result := stOther;
  end;
end;

{ ---- tokens, xmltok_impl.c ---- }

function Invalid(P: PChar; var Next: PChar): Integer;
begin
  Next := P;
  Result := tkInvalid;
end;

{ P points beyond "<!-" }
function ScanComment(P, E: PChar; var Next: PChar): Integer;
begin
  if P < E then
  begin
    if P^ <> '-' then
      Exit(Invalid(P, Next));
    Inc(P);
    while P < E do
      case AnyStep(P, E, Result, Next) of
        stFail: Exit;
        stOther:
          begin
            Inc(P);
            if P[-1] = '-' then
            begin
              if P >= E then
                Exit(tkPartial);
              if P^ = '-' then
              begin
                Inc(P);
                if P >= E then
                  Exit(tkPartial);
                if P^ <> '>' then
                  Exit(Invalid(P, Next));
                Next := P + 1;
                Exit(tkComment);
              end;
            end;
          end;
      end;
  end;
  Result := tkPartial;
end;

{ P points beyond "<!" }
function ScanDecl(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkPartial);
  case Types[P^] of
    btMinus: Exit(ScanComment(P + 1, E, Next));
    btLsqb:
      begin
        Next := P + 1;
        Exit(tkCondSectOpen);
      end;
    btNmStrt, btHex: Inc(P);
  else
    Exit(Invalid(P, Next));
  end;
  while P < E do
    case Types[P^] of
      btPercnt:
        begin
          if E - P < 2 then
            Exit(tkPartial);
          { don't allow <!ENTITY% foo "whatever"> }
          if Types[P[1]] in [btS, btCr, btLf, btPercnt] then
            Exit(Invalid(P, Next));
          Next := P;
          Exit(tkDeclOpen);
        end;
      btS, btCr, btLf:
        begin
          Next := P;
          Exit(tkDeclOpen);
        end;
      btNmStrt, btHex: Inc(P);
    else
      Exit(Invalid(P, Next));
    end;
  Result := tkPartial;
end;

{ False for a target like "XML" }
function CheckPiTarget(P, E: PChar; out Tok: Integer): Boolean;
begin
  Tok := tkPi;
  Result := True;
  if (E - P <> 3) or not (P[0] in ['x', 'X']) or not (P[1] in ['m', 'M']) or
    not (P[2] in ['l', 'L']) then
    Exit;
  if (P[0] = 'X') or (P[1] = 'M') or (P[2] = 'L') then
    Exit(False);
  Tok := tkXmlDecl;
end;

{ P points beyond "<?" }
function ScanPi(P, E: PChar; var Next: PChar): Integer;
var
  Target: PChar;
  Tok: Integer;
begin
  Target := P;
  if P >= E then
    Exit(tkPartial);
  case NameStep(P, E, True, Result, Next) of
    stFail: Exit;
    stOther: Exit(Invalid(P, Next));
  end;
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        case Types[P^] of
          btS, btCr, btLf:
            begin
              if not CheckPiTarget(Target, P, Tok) then
                Exit(Invalid(P, Next));
              Inc(P);
              while P < E do
                case AnyStep(P, E, Result, Next) of
                  stFail: Exit;
                  stOther:
                    begin
                      Inc(P);
                      if P[-1] = '?' then
                      begin
                        if P >= E then
                          Exit(tkPartial);
                        if P^ = '>' then
                        begin
                          Next := P + 1;
                          Exit(Tok);
                        end;
                      end;
                    end;
                end;
              Exit(tkPartial);
            end;
          btQuest:
            begin
              if not CheckPiTarget(Target, P, Tok) then
                Exit(Invalid(P, Next));
              Inc(P);
              if P >= E then
                Exit(tkPartial);
              if P^ = '>' then
              begin
                Next := P + 1;
                Exit(Tok);
              end;
              Exit(Invalid(P, Next));
            end;
        else
          Exit(Invalid(P, Next));
        end;
    end;
  Result := tkPartial;
end;

function ScanCdataSection(P, E: PChar; var Next: PChar): Integer;
const
  Word: array[0..5] of Char = 'CDATA[';
var
  I: Integer;
begin
  if E - P < 6 then
    Exit(tkPartial);
  for I := 0 to 5 do
  begin
    if P^ <> Word[I] then
      Exit(Invalid(P, Next));
    Inc(P);
  end;
  Next := P;
  Result := tkCdataOpen;
end;

{ the characters of a run of data, up to one that needs another case }
procedure SkipData(var P: PChar; E: PChar);
var
  T: TByteType;
  N: Integer;
begin
  while P < E do
  begin
    T := Types[P^];
    case T of
      btLead2, btLead3, btLead4:
        begin
          N := LeadLength(T);
          if (E - P < N) or InvalidChar(P, N) then
            Exit;
          Inc(P, N);
        end;
      btNonXml, btMalform, btTrail, btCr, btLf, btRsqb, btAmp, btLt: Exit;
    else
      Inc(P);
    end;
  end;
end;

function CdataSectionTok(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkNone);
  case Types[P^] of
    btRsqb:
      begin
        Inc(P);
        if P >= E then
          Exit(tkPartial);
        if P^ = ']' then
        begin
          Inc(P);
          if P >= E then
            Exit(tkPartial);
          if P^ = '>' then
          begin
            Next := P + 1;
            Exit(tkCdataClose);
          end;
          Dec(P);
        end;
      end;
    btCr:
      begin
        Inc(P);
        if P >= E then
          Exit(tkPartial);
        if P^ = #10 then
          Inc(P);
        Next := P;
        Exit(tkDataNewline);
      end;
    btLf:
      begin
        Next := P + 1;
        Exit(tkDataNewline);
      end;
  else
    case AnyStep(P, E, Result, Next) of
      stFail: Exit;
      stOther: Inc(P);
    end;
  end;
  repeat
    SkipData(P, E);
    { these are data here }
    if (P < E) and (P^ in ['&', '<']) then
      Inc(P)
    else
      Break;
  until False;
  Next := P;
  Result := tkDataChars;
end;

{ P points beyond "</" }
function ScanEndTag(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkPartial);
  case NameStep(P, E, True, Result, Next) of
    stFail: Exit;
    stOther: Exit(Invalid(P, Next));
  end;
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        begin
          while (P < E) and (Types[P^] in [btS, btCr, btLf]) do
            Inc(P);
          if P >= E then
            Exit(tkPartial);
          if P^ <> '>' then
            Exit(Invalid(P, Next));
          Next := P + 1;
          Exit(tkEndTag);
        end;
    end;
  Result := tkPartial;
end;

{ P points beyond "&#" }
function ScanCharRef(P, E: PChar; var Next: PChar): Integer;
var
  Digits: set of TByteType;
begin
  Digits := [btDigit];
  if P < E then
  begin
    if P^ = 'x' then
    begin
      Digits := [btDigit, btHex];
      Inc(P);
      if P >= E then
        Exit(tkPartial);
    end;
    if not (Types[P^] in Digits) then
      Exit(Invalid(P, Next));
    Inc(P);
    while P < E do
    begin
      if P^ = ';' then
      begin
        Next := P + 1;
        Exit(tkCharRef);
      end;
      if not (Types[P^] in Digits) then
        Exit(Invalid(P, Next));
      Inc(P);
    end;
  end;
  Result := tkPartial;
end;

{ a name, then the byte Stop; P points beyond "&" or "%" }
function ScanNameRef(P, E: PChar; Tok: Integer; var Next: PChar): Integer;
begin
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        begin
          if P^ <> ';' then
            Exit(Invalid(P, Next));
          Next := P + 1;
          Exit(Tok);
        end;
    end;
  Result := tkPartial;
end;

{ P points beyond "&" }
function ScanRef(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkPartial);
  case NameStep(P, E, True, Result, Next) of
    stFail: Exit;
    stOther:
      if P^ = '#' then
        Exit(ScanCharRef(P + 1, E, Next))
      else
        Exit(Invalid(P, Next));
  end;
  Result := ScanNameRef(P, E, tkEntityRef, Next);
end;

{ the ">" or "/>" of a start tag }
function ScanTagEnd(P, E: PChar; Atts: Boolean; var Next: PChar): Integer;
begin
  if P^ = '>' then
  begin
    Next := P + 1;
    if Atts then
      Result := tkStartTagAtts
    else
      Result := tkStartTag;
    Exit;
  end;
  Inc(P);
  if P >= E then
    Exit(tkPartial);
  if P^ <> '>' then
    Exit(Invalid(P, Next));
  Next := P + 1;
  if Atts then
    Result := tkEmptyElementAtts
  else
    Result := tkEmptyElement;
end;

{ P points beyond the first character of the first attribute name }
function ScanAtts(P, E: PChar; var Next: PChar): Integer;
var
  Open: Char;
  Rest: PChar;
begin
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        begin
          while Types[P^] in [btS, btCr, btLf] do
          begin
            Inc(P);
            if P >= E then
              Exit(tkPartial);
          end;
          if P^ <> '=' then
            Exit(Invalid(P, Next));
          repeat
            Inc(P);
            if P >= E then
              Exit(tkPartial);
          until not (Types[P^] in [btS, btCr, btLf]);
          Open := P^;
          if not (Open in ['"', '''']) then
            Exit(Invalid(P, Next));
          Inc(P);
          { in attribute value }
          repeat
            if P >= E then
              Exit(tkPartial);
            if P^ = Open then
              Break;
            case AnyStep(P, E, Result, Next) of
              stFail: Exit;
              stOther:
                case P^ of
                  '&':
                    begin
                      Rest := P;
                      Result := ScanRef(P + 1, E, Rest);
                      P := Rest;
                      if Result <= 0 then
                      begin
                        if Result = tkInvalid then
                          Next := P;
                        Exit;
                      end;
                    end;
                  '<': Exit(Invalid(P, Next));
                else
                  Inc(P);
                end;
            end;
          until False;
          Inc(P);
          if P >= E then
            Exit(tkPartial);
          if P^ in ['/', '>'] then
            Exit(ScanTagEnd(P, E, True, Next));
          if not (Types[P^] in [btS, btCr, btLf]) then
            Exit(Invalid(P, Next));
          { P points to the closing quote }
          repeat
            Inc(P);
            if P >= E then
              Exit(tkPartial);
          until not (Types[P^] in [btS, btCr, btLf]);
          case NameStep(P, E, True, Result, Next) of
            stFail: Exit;
            stOther:
              if P^ in ['/', '>'] then
                Exit(ScanTagEnd(P, E, True, Next))
              else
                Exit(Invalid(P, Next));
          end;
        end;
    end;
  Result := tkPartial;
end;

{ P points beyond "<" }
function ScanLt(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkPartial);
  case NameStep(P, E, True, Result, Next) of
    stFail: Exit;
    stOther:
      case P^ of
        '!':
          begin
            Inc(P);
            if P >= E then
              Exit(tkPartial);
            case P^ of
              '-': Exit(ScanComment(P + 1, E, Next));
              '[': Exit(ScanCdataSection(P + 1, E, Next));
            end;
            Exit(Invalid(P, Next));
          end;
        '?': Exit(ScanPi(P + 1, E, Next));
        '/': Exit(ScanEndTag(P + 1, E, Next));
      else
        Exit(Invalid(P, Next));
      end;
  end;
  { we have a start-tag }
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        case Types[P^] of
          btS, btCr, btLf:
            begin
              while (P < E) and (Types[P^] in [btS, btCr, btLf]) do
                Inc(P);
              if P >= E then
                Exit(tkPartial);
              case NameStep(P, E, True, Result, Next) of
                stFail: Exit;
                stOther:
                  if P^ in ['>', '/'] then
                    Exit(ScanTagEnd(P, E, False, Next))
                  else
                    Exit(Invalid(P, Next));
              end;
              Exit(ScanAtts(P, E, Next));
            end;
          btGt, btSol: Exit(ScanTagEnd(P, E, False, Next));
        else
          Exit(Invalid(P, Next));
        end;
    end;
  Result := tkPartial;
end;

function ContentTok(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkNone);
  case Types[P^] of
    btLt: Exit(ScanLt(P + 1, E, Next));
    btAmp: Exit(ScanRef(P + 1, E, Next));
    btCr:
      begin
        Inc(P);
        if P >= E then
          Exit(tkTrailingCr);
        if P^ = #10 then
          Inc(P);
        Next := P;
        Exit(tkDataNewline);
      end;
    btLf:
      begin
        Next := P + 1;
        Exit(tkDataNewline);
      end;
    btRsqb:
      begin
        Inc(P);
        if P >= E then
          Exit(tkTrailingRsqb);
        if P^ = ']' then
        begin
          Inc(P);
          if P >= E then
            Exit(tkTrailingRsqb);
          if P^ = '>' then
            Exit(Invalid(P, Next));
          Dec(P);
        end;
      end;
  else
    case AnyStep(P, E, Result, Next) of
      stFail: Exit;
      stOther: Inc(P);
    end;
  end;
  repeat
    SkipData(P, E);
    { a bracket that cannot begin the end of a CDATA section }
    if (E - P >= 2) and (P^ = ']') then
    begin
      if P[1] = ']' then
      begin
        if E - P < 3 then
          Break;
        if P[2] = '>' then
          Exit(Invalid(P + 2, Next));
      end;
      Inc(P);
    end
    else
      Break;
  until False;
  Next := P;
  Result := tkDataChars;
end;

{ P points beyond "%" }
function ScanPercent(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkPartial);
  case NameStep(P, E, True, Result, Next) of
    stFail: Exit;
    stOther:
      begin
        Next := P;
        if Types[P^] in [btS, btLf, btCr, btPercnt] then
          Result := tkPercent
        else
          Result := tkInvalid;
        Exit;
      end;
  end;
  Result := ScanNameRef(P, E, tkParamEntityRef, Next);
end;

function ScanPoundName(P, E: PChar; var Next: PChar): Integer;
begin
  if P >= E then
    Exit(tkPartial);
  case NameStep(P, E, True, Result, Next) of
    stFail: Exit;
    stOther: Exit(Invalid(P, Next));
  end;
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        begin
          Next := P;
          if Types[P^] in [btCr, btLf, btS, btRpar, btGt, btPercnt, btVerbar]
          then
            Result := tkPoundName
          else
            Result := tkInvalid;
          Exit;
        end;
    end;
  Result := -tkPoundName;
end;

function ScanLit(Open: Char; P, E: PChar; var Next: PChar): Integer;
begin
  while P < E do
    case AnyStep(P, E, Result, Next) of
      stFail: Exit;
      stOther:
        begin
          Inc(P);
          if P[-1] = Open then
          begin
            if P >= E then
              Exit(-tkLiteral);
            Next := P;
            if Types[P^] in [btS, btCr, btLf, btGt, btPercnt, btLsqb] then
              Result := tkLiteral
            else
              Result := tkInvalid;
            Exit;
          end;
        end;
    end;
  Result := tkPartial;
end;

function PrologTok(P, E: PChar; var Next: PChar): Integer;
var
  Tok, N: Integer;
begin
  if P >= E then
    Exit(tkNone);
  Tok := tkInvalid;
  Next := P + 1;
  case Types[P^] of
    btQuot, btApos: Exit(ScanLit(P^, P + 1, E, Next));
    btLt:
      begin
        Inc(P);
        if P >= E then
          Exit(tkPartial);
        case Types[P^] of
          btExcl: Exit(ScanDecl(P + 1, E, Next));
          btQuest: Exit(ScanPi(P + 1, E, Next));
          btNmStrt, btHex, btLead2, btLead3, btLead4:
            begin
              Next := P - 1;
              Exit(tkInstanceStart);
            end;
        end;
        Exit(Invalid(P, Next));
      end;
    btCr, btS, btLf:
      begin
        if (P^ = #13) and (P + 1 = E) then
        begin
          { indicate that this might be part of CR/LF pair }
          Next := E;
          Exit(-tkPrologS);
        end;
        repeat
          Inc(P);
        until (P >= E) or not (Types[P^] in [btS, btLf, btCr]) or
          { don't split CR/LF pair }
          ((P^ = #13) and (P + 1 = E));
        Next := P;
        Exit(tkPrologS);
      end;
    btPercnt: Exit(ScanPercent(P + 1, E, Next));
    btComma: Exit(tkComma);
    btLsqb: Exit(tkOpenBracket);
    btRsqb:
      begin
        Inc(P);
        if P >= E then
          Exit(-tkCloseBracket);
        if P^ = ']' then
        begin
          if E - P < 2 then
            Exit(tkPartial);
          if P[1] = '>' then
          begin
            Next := P + 2;
            Exit(tkCondSectClose);
          end;
        end;
        Exit(tkCloseBracket);
      end;
    btLpar: Exit(tkOpenParen);
    btRpar:
      begin
        Inc(P);
        if P >= E then
          Exit(-tkCloseParen);
        case Types[P^] of
          btAst: Result := tkCloseParenAsterisk;
          btQuest: Result := tkCloseParenQuestion;
          btPlus: Result := tkCloseParenPlus;
          btCr, btLf, btS, btGt, btComma, btVerbar, btRpar:
            Exit(tkCloseParen);
        else
          Exit(Invalid(P, Next));
        end;
        Next := P + 1;
        Exit;
      end;
    btVerbar: Exit(tkOr);
    btGt: Exit(tkDeclClose);
    btNum: Exit(ScanPoundName(P + 1, E, Next));
    btLead2, btLead3, btLead4:
      begin
        N := LeadLength(Types[P^]);
        if E - P < N then
          Exit(tkPartialChar);
        if InvalidChar(P, N) then
          Exit(Invalid(P, Next));
        if IsNameChar(P, N, True) then
          Tok := tkName
        else if IsNameChar(P, N, False) then
          Tok := tkNmToken
        else
          Exit(Invalid(P, Next));
        Inc(P, N);
      end;
    btNmStrt, btHex:
      begin
        Tok := tkName;
        Inc(P);
      end;
    btDigit, btName, btMinus:
      begin
        Tok := tkNmToken;
        Inc(P);
      end;
  else
    Exit(Invalid(P, Next));
  end;
  while P < E do
    case NameStep(P, E, False, Result, Next) of
      stFail: Exit;
      stOther:
        begin
          Next := P;
          case Types[P^] of
            btGt, btRpar, btComma, btVerbar, btLsqb, btPercnt, btS, btCr,
            btLf: Exit(Tok);
            btPlus: Result := tkNamePlus;
            btAst: Result := tkNameAsterisk;
            btQuest: Result := tkNameQuestion;
          else
            Exit(tkInvalid);
          end;
          if Tok = tkNmToken then
            Exit(tkInvalid);
          Next := P + 1;
          Exit;
        end;
    end;
  Result := -Tok;
end;

{ an attribute value (IsEntity False) or the value of an entity }
function ValueTok(P, E: PChar; IsEntity: Boolean; var Next: PChar): Integer;
var
  Start: PChar;
begin
  if P >= E then
    Exit(tkNone);
  Start := P;
  while P < E do
  begin
    case Types[P^] of
      btLead2, btLead3, btLead4:
        begin
          Inc(P, LeadLength(Types[P^]));
          Continue;
        end;
      btAmp:
        if P = Start then
          Exit(ScanRef(P + 1, E, Next))
        else
          Break;
      btLt:
        { this is for inside entity references }
        if not IsEntity then
          Exit(Invalid(P, Next));
      btPercnt:
        if IsEntity then
        begin
          if P <> Start then
            Break;
          Result := ScanPercent(P + 1, E, Next);
          if Result = tkPercent then
            Result := tkInvalid;
          Exit;
        end;
      btLf:
        begin
          if P <> Start then
            Break;
          Next := P + 1;
          Exit(tkDataNewline);
        end;
      btCr:
        begin
          if P <> Start then
            Break;
          Inc(P);
          if P >= E then
            Exit(tkTrailingCr);
          if P^ = #10 then
            Inc(P);
          Next := P;
          Exit(tkDataNewline);
        end;
      btS:
        if not IsEntity then
        begin
          if P <> Start then
            Break;
          Next := P + 1;
          Exit(tkAttributeValueS);
        end;
    end;
    Inc(P);
  end;
  Next := P;
  Result := tkDataChars;
end;

{ the number of a reference, P at its "&"; -1 for a character that XML does
  not have }
function CharRefNumber(P: PChar): Integer;
begin
  Result := 0;
  Inc(P, 2);
  if P^ = 'x' then
  begin
    Inc(P);
    while P^ <> ';' do
    begin
      Result := Result shl 4;
      case P^ of
        '0'..'9': Inc(Result, Ord(P^) - Ord('0'));
        'A'..'F': Inc(Result, Ord(P^) - Ord('A') + 10);
        'a'..'f': Inc(Result, Ord(P^) - Ord('a') + 10);
      end;
      if Result >= $110000 then
        Exit(-1);
      Inc(P);
    end;
  end
  else
    while P^ <> ';' do
    begin
      Result := Result * 10 + Ord(P^) - Ord('0');
      if Result >= $110000 then
        Exit(-1);
      Inc(P);
    end;
  { checkCharRefNumber }
  if ((Result >= $D800) and (Result <= $DFFF)) or (Result = $FFFE) or
    (Result = $FFFF) or
    ((Result < 32) and (Types[Chr(Result)] = btNonXml)) then
    Result := -1;
end;

function EncodeUtf8(Cp: Integer): string;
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

function TextOf(P, E: PChar): string;
begin
  SetString(Result, P, E - P);
end;

{ XmlPredefinedEntityName; #0 for another name }
function PredefinedEntity(const Name: string): Char;
begin
  case Name of
    'lt': Result := '<';
    'gt': Result := '>';
    'amp': Result := '&';
    'quot': Result := '"';
    'apos': Result := '''';
  else
    Result := #0;
  end;
end;

{ the end of the name at P }
function NameEnd(P: PChar): PChar;
begin
  Result := P;
  repeat
    case Types[Result^] of
      btNmStrt, btHex, btDigit, btName, btMinus: Inc(Result);
      btLead2, btLead3, btLead4: Inc(Result, LeadLength(Types[Result^]));
    else
      Break;
    end;
  until False;
end;

{ ---- the XML declaration, xmltok.c ---- }

function IsDeclSpace(C: Char): Boolean;
begin
  Result := C in [' ', #13, #10, #9];
end;

{ Return False if there's a syntax error, with Rest at the error. An empty
  Name is the end of the declaration. }
function PseudoAttribute(P, E: PChar; out Name, Value: string;
  out NameAt, ValueAt, Rest: PChar): Boolean;
var
  Open: Char;

  function At(Q: PChar): Char;
  begin
    if Q < E then
      Result := Q^
    else
      Result := #255;
  end;

  function Bad: Boolean;
  begin
    Rest := P;
    Result := False;
  end;

begin
  Name := '';
  Value := '';
  NameAt := P;
  ValueAt := P;
  Rest := P;
  Result := True;
  if P = E then
    Exit;
  if not IsDeclSpace(P^) then
    Exit(Bad);
  while IsDeclSpace(At(P)) do
    Inc(P);
  if P = E then
    Exit;
  NameAt := P;
  while (At(P) <> '=') and not IsDeclSpace(At(P)) do
  begin
    if At(P) >= #128 then
      Exit(Bad);
    Inc(P);
  end;
  Name := TextOf(NameAt, P);
  while IsDeclSpace(At(P)) do
    Inc(P);
  if (At(P) <> '=') or (Name = '') then
    Exit(Bad);
  Inc(P);
  while IsDeclSpace(At(P)) do
    Inc(P);
  Open := At(P);
  if not (Open in ['"', '''']) then
    Exit(Bad);
  Inc(P);
  ValueAt := P;
  while At(P) <> Open do
  begin
    if not (At(P) in ['a'..'z', 'A'..'Z', '0'..'9', '.', '-', '_']) then
      Exit(Bad);
    Inc(P);
  end;
  Value := TextOf(ValueAt, P);
  Rest := P + 1;
end;

{ "1." and digits: the versions of XML 1.0 (fifth edition) }
function CheckVersion(const Version: string): Boolean;
var
  I: Integer;
begin
  Result := (Length(Version) > 2) and (Copy(Version, 1, 2) = '1.');
  for I := 3 to Length(Version) do
    Result := Result and (Version[I] in ['0'..'9']);
end;

{ ---- the parser, xmlparse.c ---- }

function XmlErrorString(Code: Integer): string;
begin
  case Code of
    Low(ErrorTexts)..High(ErrorTexts): Result := ErrorTexts[Code];
    xerXmlDecl: Result := 'XML declaration not well-formed';
    xerPublicId: Result := 'illegal character(s) in public id';
    xerAmplification:
      Result := 'limit on input amplification factor (from DTD and ' +
        'entities) breached';
  else
    Result := '';
  end;
end;

function EExpatError.PyName: string;
begin
  Result := 'xml.parsers.expat.ExpatError';
end;

constructor TXmlEventParser.Create(ProtocolUtf8: Boolean);
begin
  inherited Create;
  FProtocolUtf8 := ProtocolUtf8;
  FLine := 1;
  FKeepProcessing := True;
  FTail := tkNone;
end;

{ XmlUpdatePosition }
procedure TXmlEventParser.CountTo(Position: Integer);
var
  P, E: PChar;
begin
  if Position <= FCounted then
    Exit;
  P := PChar(FBuf) + FCounted;
  E := PChar(FBuf) + Position;
  while P < E do
    case Types[P^] of
      btLead2, btLead3, btLead4:
        begin
          Inc(P, LeadLength(Types[P^]));
          Inc(FColumn);
        end;
      btLf:
        begin
          FColumn := 0;
          Inc(FLine);
          Inc(P);
        end;
      btCr:
        begin
          Inc(FLine);
          Inc(P);
          if (P < E) and (P^ = #10) then
            Inc(P);
          FColumn := 0;
        end;
    else
      Inc(P);
      Inc(FColumn);
    end;
  FCounted := Position;
end;

procedure TXmlEventParser.Fail(Code: Integer);
var
  E: EExpatError;
begin
  CountTo(FEvent);
  FFinished := True;
  E := EExpatError.CreateFmt('%s: line %d, column %d',
    [XmlErrorString(Code), FLine, FColumn]);
  E.Code := Code;
  E.Line := FLine;
  E.Offset := FColumn;
  raise E;
end;

procedure TXmlEventParser.FailAt(Code, Position: Integer);
begin
  FEvent := Position;
  Fail(Code);
end;

procedure TXmlEventParser.Account(Main: Boolean; Count: Integer);
var
  Total: Int64;
begin
  if Main then
    Inc(FDirect, Count)
  else
  begin
    Inc(FIndirect, Count);
    Total := FDirect + FIndirect;
    if (Total >= AmplificationThreshold) and
      (Total > FDirect * MaxAmplification) then
      Fail(xerAmplification);
  end;
end;

procedure TXmlEventParser.Data(P, E: PChar);
begin
  if Assigned(FOnData) and (E > P) then
    FOnData(TextOf(P, E));
end;

function TXmlEventParser.MainEnd: PChar;
begin
  Result := PChar(FBuf) + Length(FBuf);
end;

{ ---- encodings ---- }

procedure TXmlEventParser.ConvertUtf16;
var
  I, N, U, V: Integer;
  Text: string;

  function UnitAt(Index: Integer): Integer;
  begin
    if FEncoding = xeUtf16LE then
      Result := Ord(FRaw[Index]) or (Ord(FRaw[Index + 1]) shl 8)
    else
      Result := Ord(FRaw[Index + 1]) or (Ord(FRaw[Index]) shl 8);
  end;

begin
  N := Length(FRaw);
  Text := '';
  I := 1;
  FTail := tkNone;
  while I < N do
  begin
    U := UnitAt(I);
    if (U >= $D800) and (U < $DC00) then
    begin
      if I + 3 > N then
      begin
        FTail := tkPartialChar;
        Break;
      end;
      V := UnitAt(I + 2);
      if (V >= $DC00) and (V < $E000) then
      begin
        Text := Text + EncodeUtf8($10000 + (U - $D800) shl 10 + V - $DC00);
        Inc(I, 4);
        Continue;
      end;
    end;
    if ((U >= $D800) and (U < $E000)) or (U >= $FFFE) then
      Text := Text + #$FF
    else
      Text := Text + EncodeUtf8(U);
    Inc(I, 2);
  end;
  if I = N then
    FTail := tkPartial;
  FRaw := Copy(FRaw, I, MaxInt);
  FBuf := FBuf + Text;
end;

{ moves what has arrived into FBuf as UTF-8, and initScan }
procedure TXmlEventParser.Convert;
var
  I, N: Integer;
  Text: string;
begin
  if FEncoding = xeUnknown then
  begin
    N := Length(FRaw);
    if N = 0 then
      Exit;
    { only a single byte available for auto-detection, or a UTF-8 BOM that
      has not arrived }
    if ((N = 1) and (FRaw[1] in [#$FE, #$FF, #$EF, #0, '<'])) or
      ((N = 2) and (FRaw = #$EF#$BB)) then
    begin
      if FFinal then
        Fail(xerUnclosedToken);
      Exit;
    end;
    FEncoding := xeUtf8;
    if (N > 1) and (((FRaw[1] = #$FE) and (FRaw[2] = #$FF)) or
      (FRaw[1] = #0)) then
      FEncoding := xeUtf16BE
    else if (N > 1) and (((FRaw[1] = #$FF) and (FRaw[2] = #$FE)) or
      (FRaw[2] = #0)) then
      FEncoding := xeUtf16LE;
    FHasBom := (Copy(FRaw, 1, 2) = #$FE#$FF) or
      (Copy(FRaw, 1, 2) = #$FF#$FE) or (Copy(FRaw, 1, 3) = #$EF#$BB#$BF);
  end;
  case FEncoding of
    xeUtf8:
      begin
        if FBuf = '' then
          FBuf := FRaw
        else
          FBuf := FBuf + FRaw;
        FRaw := '';
      end;
    xeUtf16LE, xeUtf16BE: ConvertUtf16;
  else
    N := 0;
    for I := 1 to Length(FRaw) do
      Inc(N, Length(FMap[FRaw[I]]));
    SetLength(Text, N);
    N := 1;
    for I := 1 to Length(FRaw) do
      if Length(FMap[FRaw[I]]) = 1 then
      begin
        Text[N] := FMap[FRaw[I]][1];
        Inc(N);
      end
      else
      begin
        Move(FMap[FRaw[I]][1], Text[N], Length(FMap[FRaw[I]]));
        Inc(N, Length(FMap[FRaw[I]]));
      end;
    FBuf := FBuf + Text;
    FRaw := '';
  end;
end;

{ PyUnknownEncodingHandler and XmlInitUnknownEncoding: an 8-bit encoding
  that Python has a codec for. FEvent is at the name. }
procedure TXmlEventParser.UseCodec(const Name: string);
var
  Bytes: TByteArray;
  Text: string;
  Cps: array[0..255] of Integer;
  I, N, Count: Integer;
  P, E: PChar;
begin
  Bytes := nil;
  SetLength(Bytes, 256);
  for I := 0 to 255 do
    Bytes[I] := I;
  try
    Text := CodecDecodeBytes(Bytes, Name, 'replace');
  except
    on E: ECodecsLookupError do
      raise EPyLookupError.Create(E.Message);
  end;
  P := PChar(Text);
  E := P + Length(Text);
  Count := 0;
  while P < E do
  begin
    N := 1;
    if Types[P^] in [btLead2, btLead3, btLead4] then
      N := LeadLength(Types[P^]);
    if Count < 256 then
      case N of
        1: Cps[Count] := Ord(P^);
        2: Cps[Count] := (Ord(P^) and $1F) shl 6 or (Ord(P[1]) and $3F);
        3:
          Cps[Count] := (Ord(P^) and $F) shl 12 or
            (Ord(P[1]) and $3F) shl 6 or (Ord(P[2]) and $3F);
      else
        Cps[Count] := (Ord(P^) and 7) shl 18 or (Ord(P[1]) and $3F) shl 12 or
          (Ord(P[2]) and $3F) shl 6 or (Ord(P[3]) and $3F);
      end;
    Inc(Count);
    Inc(P, N);
  end;
  if Count <> 256 then
    raise EPyValueError.Create('multi-byte encodings are not supported');
  for I := 0 to 255 do
    if (Cps[I] = $FFFD) or ((Cps[I] >= $D800) and (Cps[I] <= $DFFF)) then
      FMap[Chr(I)] := #$FF
    else
      FMap[Chr(I)] := EncodeUtf8(Cps[I]);
  { the characters that markup consists of must be those of ASCII }
  for I := 0 to 127 do
    if not (Types[Chr(I)] in [btOther, btNonXml]) and
      (FMap[Chr(I)] <> Chr(I)) then
      Fail(xerUnknownEncoding);
  for I := 0 to 255 do
    if (Cps[I] < 128) and (Cps[I] <> I) and
      not (Types[Chr(Cps[I])] in [btOther, btNonXml]) then
      Fail(xerUnknownEncoding);
end;

{ processXmlDecl and doParseXmlDecl }
procedure TXmlEventParser.XmlDecl(S, Next: PChar);
var
  Name, Value, Encoding: string;
  NameAt, ValueAt, P, E: PChar;
  EncodingAt, Rest: Integer;
  C: Char;

  procedure Bad(At: PChar);
  begin
    FailAt(xerXmlDecl, At - PChar(FBuf));
  end;

  procedure Attribute;
  begin
    if not PseudoAttribute(P, E, Name, Value, NameAt, ValueAt, P) then
      Bad(P);
  end;

  procedure Standalone;
  begin
    if Name <> 'standalone' then
      Bad(NameAt);
    if Value = 'yes' then
      FStandalone := True
    else if Value <> 'no' then
      Bad(ValueAt);
    while (P < E) and IsDeclSpace(P^) do
      Inc(P);
    if P <> E then
      Bad(P);
  end;

begin
  P := S + 5;
  E := Next - 2;
  Encoding := '';
  EncodingAt := 0;
  Attribute;
  if Name = '' then
    Bad(P);
  if Name <> 'version' then
    Bad(NameAt);
  if not CheckVersion(Value) then
    Bad(ValueAt);
  Attribute;
  if Name = 'encoding' then
  begin
    if (Value = '') or not (Value[1] in ['a'..'z', 'A'..'Z']) then
      Bad(ValueAt);
    Encoding := Value;
    EncodingAt := ValueAt - PChar(FBuf);
    Attribute;
  end;
  if Name <> '' then
    Standalone;
  if FProtocolUtf8 or (Encoding = '') then
    Exit;
  FEvent := EncodingAt;
  Rest := Next - PChar(FBuf);
  case LowerCase(Encoding) of
    'utf-8':
      if FEncoding <> xeUtf8 then
        Fail(xerIncorrectEncoding);
    'utf-16':
      if FEncoding = xeUtf8 then
        Fail(xerIncorrectEncoding);
    'utf-16le':
      if FEncoding <> xeUtf16LE then
        Fail(xerIncorrectEncoding);
    'utf-16be':
      if FEncoding <> xeUtf16BE then
        Fail(xerIncorrectEncoding);
  else
    case LowerCase(Encoding) of
      'iso-8859-1', 'us-ascii':
        begin
          if FEncoding <> xeUtf8 then
            Fail(xerIncorrectEncoding);
          for C := #0 to #255 do
            if C < #128 then
              FMap[C] := C
            else if LowerCase(Encoding) = 'us-ascii' then
              FMap[C] := #$FF
            else
              FMap[C] := EncodeUtf8(Ord(C));
        end;
    else
      UseCodec(Encoding);
      { from here on expat would read the UTF-16 as single bytes }
      if FEncoding <> xeUtf8 then
        FailAt(xerInvalidToken, Rest);
    end;
    { a byte order mark is counted in the new encoding }
    if (FCounted = 0) and (Copy(FBuf, 1, 3) = #$EF#$BB#$BF) then
      Inc(FColumn, 2);
    { what follows the declaration has not been converted }
    CountTo(Rest);
    FRaw := Copy(FBuf, Rest + 1, MaxInt);
    SetLength(FBuf, Rest);
    FEncoding := xeMapped;
    Convert;
  end;
end;

{ ---- the roles of the tokens of the prolog, xmlrole.c ---- }

function TXmlEventParser.Role(Tok: Integer; S, Next: PChar): Integer;

  procedure Go(State: Integer);
  begin
    FState := State;
    Result := roNone;
  end;

  procedure GoRole(State, ARole: Integer);
  begin
    FState := State;
    Result := ARole;
  end;

  { the word after Skip characters }
  function Word(Skip: Integer = 0): string;
  begin
    Result := TextOf(S + Skip, Next);
  end;

begin
  Result := roError;
  if (FState = psError) then
    Exit(roNone);
  { white space is allowed everywhere; it can only change the first state }
  if Tok = tkPrologS then
  begin
    if FState = psProlog0 then
      FState := psProlog1;
    Exit(roNone);
  end;
  case FState of
    psProlog0, psProlog1, psProlog2:
      case Tok of
        tkXmlDecl:
          if FState = psProlog0 then
            GoRole(psProlog1, roXmlDecl);
        tkPi, tkComment:
          if FState = psProlog0 then
            Go(psProlog1)
          else
            Result := roNone;
        tkDeclOpen:
          if (FState <> psProlog2) and (Word(2) = 'DOCTYPE') then
            Go(psDoctype0);
        tkInstanceStart: GoRole(psError, roInstanceStart);
      end;
    psDoctype0:
      if Tok = tkName then
        Go(psDoctype1);
    psDoctype1:
      case Tok of
        tkOpenBracket: Go(psInternalSubset);
        tkDeclClose: Go(psProlog2);
        tkName:
          case Word of
            'SYSTEM': Go(psDoctype3);
            'PUBLIC': Go(psDoctype2);
          end;
      end;
    psDoctype2:
      if Tok = tkLiteral then
        GoRole(psDoctype3, roDoctypePublicId);
    psDoctype3:
      if Tok = tkLiteral then
        GoRole(psDoctype4, roDoctypeSystemId);
    psDoctype4:
      case Tok of
        tkOpenBracket: Go(psInternalSubset);
        tkDeclClose: Go(psProlog2);
      end;
    psDoctype5:
      if Tok = tkDeclClose then
        Go(psProlog2);
    psInternalSubset:
      case Tok of
        tkDeclOpen:
          case Word(2) of
            'ENTITY': Go(psEntity0);
            'ATTLIST': Go(psAttlist0);
            'ELEMENT': Go(psElement0);
            'NOTATION': Go(psNotation0);
          end;
        tkPi, tkComment: Result := roNone;
        tkParamEntityRef: Result := roParamEntityRef;
        tkCloseBracket: Go(psDoctype5);
      end;
    psEntity0:
      case Tok of
        tkPercent: Go(psEntity1);
        tkName: GoRole(psEntity2, roGeneralEntityName);
      end;
    psEntity1:
      if Tok = tkName then
        GoRole(psEntity7, roParamEntityName);
    psEntity2, psEntity7:
      case Tok of
        tkName:
          case Word of
            'SYSTEM': Go(FState + 2);
            'PUBLIC': Go(FState + 1);
          end;
        tkLiteral: GoRole(psDeclClose, roEntityValue);
      end;
    psEntity3, psEntity8:
      if Tok = tkLiteral then
        GoRole(FState + 1, roPublicId);
    psEntity4, psEntity9:
      if Tok = tkLiteral then
        Go(FState + 1);
    psEntity5:
      case Tok of
        tkDeclClose: Go(psInternalSubset);
        tkName:
          if Word = 'NDATA' then
            Go(psEntity6);
      end;
    psEntity6:
      if Tok = tkName then
        GoRole(psDeclClose, roNotationName);
    psEntity10:
      if Tok = tkDeclClose then
        Go(psInternalSubset);
    psNotation0:
      if Tok = tkName then
        Go(psNotation1);
    psNotation1:
      if Tok = tkName then
        case Word of
          'SYSTEM': Go(psNotation3);
          'PUBLIC': Go(psNotation2);
        end;
    psNotation2:
      if Tok = tkLiteral then
        GoRole(psNotation4, roPublicId);
    psNotation3:
      if Tok = tkLiteral then
        Go(psDeclClose);
    psNotation4:
      case Tok of
        tkLiteral: Go(psDeclClose);
        tkDeclClose: Go(psInternalSubset);
      end;
    psAttlist0:
      if Tok = tkName then
        Go(psAttlist1);
    psAttlist1:
      case Tok of
        tkDeclClose: Go(psInternalSubset);
        tkName: Go(psAttlist2);
      end;
    psAttlist2:
      case Tok of
        tkName:
          case Word of
            'CDATA', 'ID', 'IDREF', 'IDREFS', 'ENTITY', 'ENTITIES',
            'NMTOKEN', 'NMTOKENS': Go(psAttlist8);
            'NOTATION': Go(psAttlist5);
          end;
        tkOpenParen: Go(psAttlist3);
      end;
    psAttlist3:
      if Tok in [tkNmToken, tkName] then
        Go(psAttlist4);
    psAttlist4:
      case Tok of
        tkCloseParen: Go(psAttlist8);
        tkOr: Go(psAttlist3);
      end;
    psAttlist5:
      if Tok = tkOpenParen then
        Go(psAttlist6);
    psAttlist6:
      if Tok = tkName then
        Go(psAttlist7);
    psAttlist7:
      case Tok of
        tkCloseParen: Go(psAttlist8);
        tkOr: Go(psAttlist6);
      end;
    psAttlist8:
      { default value }
      case Tok of
        tkPoundName:
          case Word(1) of
            'IMPLIED', 'REQUIRED': Go(psAttlist1);
            'FIXED': Go(psAttlist9);
          end;
        tkLiteral: GoRole(psAttlist1, roAttributeValue);
      end;
    psAttlist9:
      if Tok = tkLiteral then
        GoRole(psAttlist1, roAttributeValue);
    psElement0:
      if Tok = tkName then
        Go(psElement1);
    psElement1:
      case Tok of
        tkName:
          if (Word = 'EMPTY') or (Word = 'ANY') then
            Go(psDeclClose);
        tkOpenParen:
          begin
            FLevel := 1;
            GoRole(psElement2, roGroupOpen);
          end;
      end;
    psElement2, psElement6:
      case Tok of
        tkPoundName:
          if (FState = psElement2) and (Word(1) = 'PCDATA') then
            Go(psElement3);
        tkOpenParen:
          begin
            if FState = psElement2 then
              FLevel := 2
            else
              Inc(FLevel);
            GoRole(psElement6, roGroupOpen);
          end;
        tkName, tkNameQuestion, tkNameAsterisk, tkNamePlus: Go(psElement7);
      end;
    psElement3:
      case Tok of
        tkCloseParen, tkCloseParenAsterisk: Go(psDeclClose);
        tkOr: Go(psElement4);
      end;
    psElement4:
      if Tok = tkName then
        Go(psElement5);
    psElement5:
      case Tok of
        tkCloseParenAsterisk: Go(psDeclClose);
        tkOr: Go(psElement4);
      end;
    psElement7:
      case Tok of
        tkCloseParen, tkCloseParenAsterisk, tkCloseParenQuestion,
        tkCloseParenPlus:
          begin
            Dec(FLevel);
            if FLevel = 0 then
              Go(psDeclClose)
            else
              Result := roNone;
          end;
        tkComma: GoRole(psElement6, roGroupSequence);
        tkOr: GoRole(psElement6, roGroupChoice);
      end;
    psDeclClose:
      if Tok = tkDeclClose then
        Go(psInternalSubset);
  end;
  if Result = roError then
    FState := psError;
end;

{ ---- entities ---- }

function TXmlEventParser.FindEntity(const Name: string): Integer;
begin
  for Result := 0 to High(FEntities) do
    if FEntities[Result].Name = Name then
      Exit;
  Result := -1;
end;

function TXmlEventParser.NewEntity(const Name: string): Integer;
begin
  Result := Length(FEntities);
  SetLength(FEntities, Result + 1);
  FEntities[Result].Name := Name;
end;

{ storeEntityValue }
function TXmlEventParser.EntityValue(P, E: PChar): string;
var
  Next: PChar;
  Tok, N: Integer;
begin
  Result := '';
  while P < E do
  begin
    Next := P;
    Tok := ValueTok(P, E, True, Next);
    case Tok of
      tkParamEntityRef:
        { in the internal subset, PE references are not legal within markup
          declarations, e.g entity values in this case }
        FailAt(xerParamEntityRef, P - PChar(FBuf));
      tkEntityRef, tkDataChars: Result := Result + TextOf(P, Next);
      tkTrailingCr:
        begin
          Next := P + 1;
          Result := Result + #10;
        end;
      tkDataNewline: Result := Result + #10;
      tkCharRef:
        begin
          N := CharRefNumber(P);
          if N < 0 then
            FailAt(xerBadCharRef, P - PChar(FBuf));
          Result := Result + EncodeUtf8(N);
        end;
      tkInvalid: FailAt(xerInvalidToken, Next - PChar(FBuf));
    else
      FailAt(xerInvalidToken, P - PChar(FBuf));
    end;
    P := Next;
  end;
end;

{ appendAttributeValue without the value: the errors of the references in
  an attribute, with those of the entities they stand for }
procedure TXmlEventParser.CheckAttributeValue(Main: Boolean; P, E: PChar);
var
  Next: PChar;
  Name: string;
  Tok, I, Depth: Integer;
  Stack: array of record
    P, E: PChar;
    Main: Boolean;
    Entity: Integer;
  end;

  procedure FailHere(Code: Integer; At: PChar);
  begin
    if Main then
      FEvent := At - PChar(FBuf);
    Fail(Code);
  end;

begin
  Stack := nil;
  Depth := 0;
  repeat
    Next := P;
    Tok := ValueTok(P, E, False, Next);
    if not Main then
      Account(False, Next - P);
    case Tok of
      tkNone:
        begin
          if Depth = 0 then
            Exit;
          Dec(Depth);
          FEntities[Stack[Depth].Entity].IsOpen := False;
          Next := Stack[Depth].P;
          E := Stack[Depth].E;
          Main := Stack[Depth].Main;
        end;
      tkInvalid: FailHere(xerInvalidToken, Next);
      tkPartial, tkPartialChar: FailHere(xerInvalidToken, P);
      tkCharRef:
        if CharRefNumber(P) < 0 then
          FailHere(xerBadCharRef, P);
      tkTrailingCr: Next := P + 1;
      tkEntityRef:
        begin
          Name := TextOf(P + 1, Next - 1);
          if PredefinedEntity(Name) = #0 then
          begin
            I := FindEntity(Name);
            if I < 0 then
            begin
              if not FHasParamRefs or FStandalone then
                Fail(xerUndefinedEntity);
            end
            else if FEntities[I].IsOpen then
              FailHere(xerRecursiveEntity, P)
            else if FEntities[I].IsBinary then
              FailHere(xerBinaryEntity, P)
            else if not FEntities[I].HasText then
              FailHere(xerAttributeExternal, P)
            else
            begin
              if Depth = Length(Stack) then
                SetLength(Stack, Depth * 2 + 4);
              Stack[Depth].P := Next;
              Stack[Depth].E := E;
              Stack[Depth].Main := Main;
              Stack[Depth].Entity := I;
              Inc(Depth);
              FEntities[I].IsOpen := True;
              Main := False;
              Next := PChar(FEntities[I].Text);
              E := Next + Length(FEntities[I].Text);
            end;
          end;
        end;
    end;
    P := Next;
  until False;
end;

{ getAtts and storeAtts: P at the "<" of a start tag with attributes }
procedure TXmlEventParser.CheckAttributes(Main: Boolean; P: PChar);
var
  Names: array of string;
  Count, I: Integer;
  Name: string;
  Start: PChar;
  Open: Char;
  HasRef: Boolean;
begin
  Names := nil;
  Count := 0;
  P := NameEnd(P + 1);
  repeat
    while Types[P^] in [btS, btCr, btLf] do
      Inc(P);
    if P^ in ['>', '/'] then
      Exit;
    Start := P;
    P := NameEnd(P);
    Name := TextOf(Start, P);
    for I := 0 to Count - 1 do
      if Names[I] = Name then
      begin
        if Main then
          FEvent := Start - PChar(FBuf);
        Fail(xerDuplicateAttribute);
      end;
    if Count = Length(Names) then
      SetLength(Names, Count * 2 + 4);
    Names[Count] := Name;
    Inc(Count);
    while not (P^ in ['"', '''']) do
      Inc(P);
    Open := P^;
    Inc(P);
    Start := P;
    HasRef := False;
    while P^ <> Open do
    begin
      HasRef := HasRef or (P^ = '&');
      Inc(P);
    end;
    if HasRef then
      CheckAttributeValue(Main, Start, P);
    Inc(P);
  until False;
end;

{ XmlIsPublicId: the literal from P to E }
procedure TXmlEventParser.CheckPublicId(P, E: PChar);
begin
  Inc(P);
  Dec(E);
  while P < E do
  begin
    if not (P^ in ['0'..'9', 'A'..'Z', 'a'..'z', '-', '''', '(', ')', '+',
      ',', '/', '=', '?', #13, #10, ';', '!', '*', '%', '#', ':', ' ', '.',
      '_', '$', '@']) then
      FailAt(xerPublicId, P - PChar(FBuf));
    Inc(P);
  end;
end;

{ ---- reading ---- }

{ the token from S to Next is done }
procedure TXmlEventParser.Consume(var S: PChar; Next: PChar);
begin
  S := Next;
  FEvent := S - PChar(FBuf);
end;

{ doProlog; True when the document element begins }
function TXmlEventParser.RunProlog: Boolean;
var
  S, E, Next: PChar;
  Tok: Integer;
  Name: string;
begin
  Result := False;
  S := PChar(FBuf) + FEvent;
  if FHasBom then
  begin
    if Length(FBuf) < 3 then
      Exit;
    FHasBom := False;
    Consume(S, S + 3);
  end;
  repeat
    E := MainEnd;
    Next := S;
    Tok := PrologTok(S, E, Next);
    if (Tok = tkNone) and FFinal then
      Tok := FTail;
    if Tok <= 0 then
    begin
      if not FFinal and (Tok <> tkInvalid) then
        Exit;
      case Tok of
        tkInvalid: FailAt(xerInvalidToken, Next - PChar(FBuf));
        tkPartial: Fail(xerUnclosedToken);
        tkPartialChar: Fail(xerPartialChar);
        tkNone: Fail(xerNoElements);
      end;
      if Tok <> -tkPrologS then
        Next := E;
      Tok := -Tok;
    end;
    Account(True, Next - S);
    case Role(Tok, S, Next) of
      roXmlDecl:
        begin
          Tok := Next - PChar(FBuf);
          XmlDecl(S, Next);
          { the buffer may have been replaced }
          Next := PChar(FBuf) + Tok;
        end;
      roInstanceStart: Exit(True);
      roPublicId: CheckPublicId(S, Next);
      roDoctypePublicId:
        begin
          FHasParamRefs := True;
          CheckPublicId(S, Next);
        end;
      roDoctypeSystemId: FHasParamRefs := True;
      roGeneralEntityName:
        begin
          FHasDeclEntity := False;
          Name := TextOf(S, Next);
          { the first declaration counts }
          if (PredefinedEntity(Name) = #0) and FKeepProcessing and
            (FindEntity(Name) < 0) then
          begin
            FHasDeclEntity := True;
            FDeclEntity := NewEntity(Name);
          end;
        end;
      roParamEntityName: FHasDeclEntity := False;
      roEntityValue:
        if FKeepProcessing then
        begin
          Name := EntityValue(S + 1, Next - 1);
          if FHasDeclEntity then
          begin
            FEntities[FDeclEntity].Text := Name;
            FEntities[FDeclEntity].HasText := True;
          end;
        end;
      roNotationName:
        if FKeepProcessing and FHasDeclEntity then
          FEntities[FDeclEntity].IsBinary := True;
      roAttributeValue:
        if FKeepProcessing then
          CheckAttributeValue(True, S + 1, Next - 1);
      roGroupOpen:
        begin
          if Length(FConnectors) < FLevel then
            SetLength(FConnectors, FLevel * 2 + 16);
          FConnectors[FLevel] := #0;
        end;
      roGroupSequence:
        begin
          if FConnectors[FLevel] = '|' then
            Fail(xerSyntax);
          FConnectors[FLevel] := ',';
        end;
      roGroupChoice:
        begin
          if FConnectors[FLevel] = ',' then
            Fail(xerSyntax);
          FConnectors[FLevel] := '|';
        end;
      roParamEntityRef:
        begin
          { parameter entities are not read, so what follows may depend on
            one that is missing }
          FHasParamRefs := True;
          FKeepProcessing := FStandalone;
        end;
      roError:
        case Tok of
          tkParamEntityRef: Fail(xerParamEntityRef);
          tkXmlDecl: Fail(xerMisplacedPi);
        else
          Fail(xerSyntax);
        end;
    end;
    Consume(S, Next);
  until False;
end;

{ doCdataSection: S beyond "<![CDATA["; False when more text is needed }
function TXmlEventParser.Cdata(Main: Boolean; var S: PChar;
  E: PChar): Boolean;
var
  Next: PChar;
  Tok: Integer;
begin
  repeat
    if Main then
      FEvent := S - PChar(FBuf);
    Next := S;
    Tok := CdataSectionTok(S, E, Next);
    if (Tok = tkNone) and Main and FFinal then
      Tok := FTail;
    Account(Main, Next - S);
    case Tok of
      tkCdataClose:
        begin
          S := Next;
          Exit(True);
        end;
      tkDataNewline:
        if Assigned(FOnData) then
          FOnData(#10);
      tkDataChars: Data(S, Next);
      tkInvalid:
        begin
          if Main then
            FEvent := Next - PChar(FBuf);
          Fail(xerInvalidToken);
        end;
    else
      if Main and not FFinal then
        Exit(False);
      if Tok = tkPartialChar then
        Fail(xerPartialChar)
      else
        Fail(xerUnclosedCdata);
    end;
    S := Next;
  until False;
end;

{ doContent. False when the text is at its end or needs more of it; True
  when something else has to be read first: an entity (FOpen is longer) or
  what follows the document element (FPhase has changed). }
function TXmlEventParser.Content(Main: Boolean; var S: PChar; E: PChar;
  StartLevel: Integer): Boolean;
var
  Next, NameAt: PChar;
  Tok, N, I: Integer;
  Name: string;
  C: Char;

  procedure CheckLevel;
  begin
    if StartLevel = 0 then
      Fail(xerNoElements);
    if FTagCount <> StartLevel then
      Fail(xerAsyncEntity);
  end;

begin
  Result := False;
  repeat
    if Main then
      FEvent := S - PChar(FBuf);
    Next := S;
    Tok := ContentTok(S, E, Next);
    if (Tok = tkNone) and Main and FFinal then
      Tok := FTail;
    Account(Main, Next - S);
    if (Tok < 0) and Main and not FFinal then
      Exit;
    case Tok of
      tkTrailingCr:
        begin
          if Assigned(FOnData) then
            FOnData(#10);
          CheckLevel;
          S := E;
          Exit;
        end;
      tkNone:
        begin
          CheckLevel;
          Exit;
        end;
      tkTrailingRsqb:
        begin
          Data(S, E);
          if Main then
            FEvent := E - PChar(FBuf);
          CheckLevel;
          S := E;
          Exit;
        end;
      tkInvalid:
        begin
          if Main then
            FEvent := Next - PChar(FBuf);
          Fail(xerInvalidToken);
        end;
      tkPartial: Fail(xerUnclosedToken);
      tkPartialChar: Fail(xerPartialChar);
      tkEntityRef:
        begin
          Name := TextOf(S + 1, Next - 1);
          C := PredefinedEntity(Name);
          if C <> #0 then
          begin
            if Assigned(FOnData) then
              FOnData(C);
          end
          else
          begin
            I := FindEntity(Name);
            { First, determine if a check for an existing declaration is
              needed; if yes, check that the entity exists. }
            if I < 0 then
            begin
              if not FHasParamRefs or FStandalone then
                Fail(xerUndefinedEntity);
            end
            else if FEntities[I].IsOpen then
              Fail(xerRecursiveEntity)
            else if FEntities[I].IsBinary then
              Fail(xerBinaryEntity)
            else if FEntities[I].HasText then
            begin
              FEntities[I].IsOpen := True;
              N := Length(FOpen);
              SetLength(FOpen, N + 1);
              FOpen[N].Index := I;
              FOpen[N].Position := 0;
              FOpen[N].StartLevel := FTagCount;
              S := Next;
              Exit(True);
            end;
          end;
        end;
      tkStartTag, tkStartTagAtts, tkEmptyElement, tkEmptyElementAtts:
        begin
          Name := TextOf(S + 1, NameEnd(S + 1));
          if Tok in [tkStartTagAtts, tkEmptyElementAtts] then
            CheckAttributes(Main, S);
          if Tok in [tkStartTag, tkStartTagAtts] then
          begin
            if FTagCount = Length(FTags) then
              SetLength(FTags, FTagCount * 2 + 16);
            FTags[FTagCount] := Name;
            Inc(FTagCount);
            if Assigned(FOnStart) then
              FOnStart(Name);
          end
          else
          begin
            if Assigned(FOnStart) then
              FOnStart(Name);
            if Assigned(FOnEnd) then
              FOnEnd(Name);
            if FTagCount = 0 then
            begin
              S := Next;
              FPhase := phEpilog;
              Exit(True);
            end;
          end;
        end;
      tkEndTag:
        begin
          if FTagCount = StartLevel then
            Fail(xerAsyncEntity);
          NameAt := S + 2;
          Name := TextOf(NameAt, NameEnd(NameAt));
          if FTags[FTagCount - 1] <> Name then
          begin
            if Main then
              FEvent := NameAt - PChar(FBuf);
            Fail(xerTagMismatch);
          end;
          Dec(FTagCount);
          if Assigned(FOnEnd) then
            FOnEnd(Name);
          if FTagCount = 0 then
          begin
            S := Next;
            FPhase := phEpilog;
            Exit(True);
          end;
        end;
      tkCharRef:
        begin
          N := CharRefNumber(S);
          if N < 0 then
            Fail(xerBadCharRef);
          if Assigned(FOnData) then
            FOnData(EncodeUtf8(N));
        end;
      tkXmlDecl: Fail(xerMisplacedPi);
      tkDataNewline:
        if Assigned(FOnData) then
          FOnData(#10);
      tkCdataOpen:
        if not Cdata(Main, Next, E) then
        begin
          S := Next;
          FInCdata := True;
          Exit;
        end;
      tkDataChars: Data(S, Next);
    end;
    S := Next;
  until False;
end;

{ contentProcessor, cdataSectionProcessor and internalEntityProcessor; True
  when the document element has ended }
function TXmlEventParser.RunContent: Boolean;
var
  S: PChar;
  Entity, Top: Integer;
  Text: string;
  More: Boolean;
begin
  repeat
    Top := High(FOpen);
    if Top >= 0 then
    begin
      Entity := FOpen[Top].Index;
      Text := FEntities[Entity].Text;
      S := PChar(Text) + FOpen[Top].Position;
      More := Content(False, S, PChar(Text) + Length(Text),
        FOpen[Top].StartLevel);
      FOpen[Top].Position := S - PChar(Text);
      if not More then
      begin
        FEntities[Entity].IsOpen := False;
        SetLength(FOpen, Top);
      end;
      Continue;
    end;
    if FAfter > 0 then
      FEvent := FAfter;
    FAfter := 0;
    S := PChar(FBuf) + FEvent;
    if FInCdata then
    begin
      More := Cdata(True, S, MainEnd);
      FEvent := S - PChar(FBuf);
      if not More then
        Exit(False);
      FInCdata := False;
    end;
    More := Content(True, S, MainEnd, 0);
    { an error in an entity is reported at the reference to it }
    if High(FOpen) < 0 then
      FEvent := S - PChar(FBuf)
    else
      FAfter := S - PChar(FBuf);
    if not More then
      Exit(False);
  until FPhase = phEpilog;
  Result := True;
end;

{ epilogProcessor }
function TXmlEventParser.RunEpilog: Boolean;
var
  S, Next: PChar;
  Tok: Integer;
begin
  Result := False;
  S := PChar(FBuf) + FEvent;
  repeat
    Next := S;
    Tok := PrologTok(S, MainEnd, Next);
    if (Tok = tkNone) and FFinal then
      Tok := FTail;
    case Tok of
      -tkPrologS:
        begin
          Consume(S, Next);
          Exit;
        end;
      tkNone: Exit;
      tkPrologS, tkPi, tkComment: ;
      tkInvalid: FailAt(xerInvalidToken, Next - PChar(FBuf));
      tkPartial, tkPartialChar:
        begin
          if not FFinal then
            Exit;
          if Tok = tkPartial then
            Fail(xerUnclosedToken)
          else
            Fail(xerPartialChar);
        end;
    else
      Fail(xerJunkAfterDoc);
    end;
    Consume(S, Next);
  until False;
end;

procedure TXmlEventParser.Run;
begin
  if (FPhase = phProlog) and RunProlog then
    FPhase := phContent;
  if FPhase = phContent then
    RunContent;
  if FPhase = phEpilog then
    RunEpilog;
end;

{ pyexpat's Parse: Bytes may be cut anywhere }
procedure TXmlEventParser.Feed(const Bytes: RawByteString;
  IsFinal: Boolean);
begin
  if FFinished then
  begin
    FEvent := 0;
    Exit;
  end;
  { forget what has been read }
  CountTo(FEvent);
  Delete(FBuf, 1, FEvent);
  Dec(FCounted, FEvent);
  FEvent := 0;
  if FRaw = '' then
    FRaw := Bytes
  else
    FRaw := FRaw + Bytes;
  FFinal := IsFinal;
  Convert;
  { callProcessor: a token that was incomplete is not scanned again before
    twice as much of it is there }
  if not FFinal and (Length(FBuf) < 2 * FWaiting) then
    Exit;
  Run;
  FWaiting := 0;
  if FEvent = 0 then
    FWaiting := Length(FBuf);
  FFinished := IsFinal;
end;

procedure TXmlEventParser.Close;
begin
  Feed('', True);
end;

initialization
  InitTypes;
end.
