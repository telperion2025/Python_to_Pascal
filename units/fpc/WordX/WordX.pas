unit WordX;

{ WordX - reads, makes and changes Word documents (.docx).

    Doc := TWordDocument.Create;
    try
      Doc.AddHeading('Report', 0);
      P := Doc.AddParagraph('A plain paragraph with some ');
      P.AddRun('bold').Bold := True;
      P.AddRun(' and some ');
      P.AddRun('italic.').Italic := True;
      Doc.AddParagraph('first item', 'List Bullet');
      Doc.AddPicture('chart.png', WordX.Inches(3));
      T := Doc.AddTable(2, 3, 'Light Grid Accent 1');
      T.Cell(0, 0).Text := 'Name';
      Doc.AddPageBreak;
      Doc.Save('report.docx');
    finally
      Doc.Free;
    end;

    Doc := TWordDocument.Create('letter.docx');
    for P in Doc.Paragraphs do
      WriteLn(P.Text);

  A document has paragraphs and tables. A paragraph has runs, which are
  pieces of text that look the same. How things look comes from their
  style, unless they say it themselves; "inherit" means that they do not.
  Sections have the size of the page, the margins, the headers and the
  footers.

  The units of WordX:

    WordX          documents
    WordPackage    the file and its parts
    WordXml        the XML inside
    WordImages     the sizes of pictures

  What WordX has no words for can be done with the XML itself: every
  object has its Element.

  Translated from the package python-docx 1.2.0 (MIT; see NOTICE.md and
  LICENSE-python-docx.txt). With the same calls the parts of the file are
  the same, byte for byte.

  Adaptations:
  - The objects belong to the document and are freed with it. For the same
    thing it is always the same object.
  - None is the value ...Inherit or ...None of an enumeration, WORD_NONE
    for lengths and numbers, '' for texts and nil for objects.
  - Lengths are whole numbers of 1/914400 inch (EMU), made by Inches, Cm,
    Mm, Pt and Twips.
  - The spacing of lines is LineSpacing, in lines, or LineHeight, a length.
    In python-docx one property has both.
  - Dates are TDateTime in UTC; 0 is none.
  - Row and column numbers below 0 are errors.
  - A style that is asked for by its id gives no warning.

  Not here, as in python-docx: lists with numbers of their own,
  footnotes, charts, fields such as page numbers, and tracked changes. They
  stay as they are when a document is read and saved. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, DateUtils, PyTypes, PyErrors, PyStr, WordXml,
  WordImages, WordPackage;

const
  { no length or number is given }
  WORD_NONE = Low(Integer);

type
  { InvalidSpanError: cells that cannot be joined }
  EWordSpanError = class(EPyValueError);

  { True and False may be assigned to it }
  TWordFlag = (wfInherit, wfOff, wfOn);

  TWordAlignment = (waInherit, waLeft, waCenter, waRight, waJustify,
    waDistribute, waJustifyMedium, waJustifyHigh, waJustifyLow,
    waThaiJustify);
  { how the height of a line is told }
  TWordLineRule = (lrInherit, lrSingle, lrOnePointFive, lrDouble,
    lrAtLeast, lrExactly, lrMultiple);
  { True (a single line) and False may be assigned to it }
  TWordUnderline = (ulInherit, ulNone, ulSingle, ulWords, ulDouble,
    ulDotted, ulThick, ulDash, ulDotDash, ulDotDotDash, ulWavy,
    ulDottedHeavy, ulDashHeavy, ulDotDashHeavy, ulDotDotDashHeavy,
    ulWavyHeavy, ulDashLong, ulWavyDouble, ulDashLongHeavy);
  TWordHighlight = (hiInherit, hiAuto, hiBlack, hiBlue, hiBrightGreen,
    hiDarkBlue, hiDarkRed, hiDarkYellow, hiGray25, hiGray50, hiGreen,
    hiPink, hiRed, hiTeal, hiTurquoise, hiViolet, hiWhite, hiYellow);
  TWordThemeColor = (thNone, thAccent1, thAccent2, thAccent3, thAccent4,
    thAccent5, thAccent6, thBackground1, thBackground2, thDark1, thDark2,
    thFollowedHyperlink, thHyperlink, thLight1, thLight2, thText1,
    thText2);
  TWordColorKind = (ckNone, ckRgb, ckTheme, ckAuto);
  TWordTabAlignment = (tbLeft, tbCenter, tbRight, tbDecimal, tbBar, tbList,
    tbClear, tbEnd, tbNum, tbStart);
  TWordTabLeader = (tlSpaces, tlDots, tlDashes, tlLines, tlHeavy,
    tlMiddleDot);
  TWordBreak = (bkLine, bkPage, bkColumn, bkLineClearLeft,
    bkLineClearRight, bkLineClearAll);
  TWordOrientation = (woPortrait, woLandscape);
  TWordSectionStart = (ssContinuous, ssNewColumn, ssNewPage, ssEvenPage,
    ssOddPage);
  { which pages a header is for }
  TWordHeaderKind = (hkPrimary, hkFirstPage, hkEvenPage);
  TWordCellAlignment = (caInherit, caTop, caCenter, caBottom, caBoth);
  TWordHeightRule = (hrInherit, hrAuto, hrAtLeast, hrExactly);
  TWordDirection = (tdInherit, tdLeftToRight, tdRightToLeft);
  TWordStyleKind = (skParagraph, skCharacter, skTable, skList);
  TWordShapeKind = (shOther, shPicture, shLinkedPicture, shChart,
    shSmartArt);

  TWordDocument = class;
  TWordParagraph = class;
  TWordTable = class;
  TWordStyle = class;

  { what all objects of a document have }
  TWordObject = class(TWordProxy)
  public
    { the part of the file in which it is }
    function Part: TWordPart;
    function Document: TWordDocument;
  end;
  TWordObjects = array of TWordObject;

  { ---- how texts look ---- }

  TWordColor = class(TWordObject)
  private
    function GetRgb: Integer;
    procedure SetRgb(Value: Integer);
    function GetTheme: TWordThemeColor;
    procedure SetTheme(Value: TWordThemeColor);
    function Node: TWordNode;
  public
    function Kind: TWordColorKind;
    { as $RRGGBB; WORD_NONE for none }
    property Rgb: Integer read GetRgb write SetRgb;
    property Theme: TWordThemeColor read GetTheme write SetTheme;
  end;

  { the look of a run or of a style }
  TWordFont = class(TWordObject)
  private
    function GetFlag(Index: Integer): TWordFlag;
    procedure SetFlag(Index: Integer; Value: TWordFlag);
    function GetRaised(Index: Integer): TWordFlag;
    procedure SetRaised(Index: Integer; Value: TWordFlag);
    function GetName: string;
    procedure SetName(const Value: string);
    function GetSize: Int64;
    procedure SetSize(Value: Int64);
    function GetUnderline: TWordUnderline;
    procedure SetUnderline(Value: TWordUnderline);
    function GetHighlight: TWordHighlight;
    procedure SetHighlight(Value: TWordHighlight);
    function GetColor: TWordColor;
    function Looks: TWordNode;
  public
    property Bold: TWordFlag index 2 read GetFlag write SetFlag;
    property Italic: TWordFlag index 4 read GetFlag write SetFlag;
    property AllCaps: TWordFlag index 6 read GetFlag write SetFlag;
    property SmallCaps: TWordFlag index 7 read GetFlag write SetFlag;
    property Strike: TWordFlag index 8 read GetFlag write SetFlag;
    property DoubleStrike: TWordFlag index 9 read GetFlag write SetFlag;
    property Outline: TWordFlag index 10 read GetFlag write SetFlag;
    property Shadow: TWordFlag index 11 read GetFlag write SetFlag;
    property Emboss: TWordFlag index 12 read GetFlag write SetFlag;
    property Imprint: TWordFlag index 13 read GetFlag write SetFlag;
    property NoProof: TWordFlag index 14 read GetFlag write SetFlag;
    property SnapToGrid: TWordFlag index 15 read GetFlag write SetFlag;
    property Hidden: TWordFlag index 16 read GetFlag write SetFlag;
    property WebHidden: TWordFlag index 17 read GetFlag write SetFlag;
    { for texts written from right to left }
    property RightToLeft: TWordFlag index 32 read GetFlag write SetFlag;
    property ComplexScript: TWordFlag index 33 read GetFlag write SetFlag;
    property ComplexBold: TWordFlag index 3 read GetFlag write SetFlag;
    property ComplexItalic: TWordFlag index 5 read GetFlag write SetFlag;
    property SpecVanish: TWordFlag index 37 read GetFlag write SetFlag;
    property Math: TWordFlag index 38 read GetFlag write SetFlag;
    property Subscript: TWordFlag index 0 read GetRaised write SetRaised;
    property Superscript: TWordFlag index 1 read GetRaised write SetRaised;
    { '' for none }
    property Name: string read GetName write SetName;
    property Size: Int64 read GetSize write SetSize;
    property Underline: TWordUnderline read GetUnderline
      write SetUnderline;
    property Highlight: TWordHighlight read GetHighlight
      write SetHighlight;
    property Color: TWordColor read GetColor;
  end;

  TWordTabStop = class(TWordObject)
  private
    function GetPosition: Int64;
    procedure SetPosition(Value: Int64);
    function GetAlignment: TWordTabAlignment;
    procedure SetAlignment(Value: TWordTabAlignment);
    function GetLeader: TWordTabLeader;
    procedure SetLeader(Value: TWordTabLeader);
  public
    property Position: Int64 read GetPosition write SetPosition;
    property Alignment: TWordTabAlignment read GetAlignment
      write SetAlignment;
    property Leader: TWordTabLeader read GetLeader write SetLeader;
  end;

  { sorted by the position }
  TWordTabStops = class(TWordObject)
  private
    function GetItem(Index: Integer): TWordTabStop;
  public
    function Count: Integer;
    function Add(Position: Int64; Alignment: TWordTabAlignment = tbLeft;
      Leader: TWordTabLeader = tlSpaces): TWordTabStop;
    procedure Delete(Index: Integer);
    procedure Clear;
    property Items[Index: Integer]: TWordTabStop read GetItem; default;
  end;

  { the look of a paragraph or of a style }
  TWordParagraphFormat = class(TWordObject)
  private
    function GetAlignment: TWordAlignment;
    procedure SetAlignment(Value: TWordAlignment);
    function GetFlag(Index: Integer): TWordFlag;
    procedure SetFlag(Index: Integer; Value: TWordFlag);
    function GetFirstLine: Int64;
    procedure SetFirstLine(Value: Int64);
    function GetMeasure(Index: Integer): Int64;
    procedure SetMeasure(Index: Integer; Value: Int64);
    function GetSpacing: Double;
    procedure SetSpacing(Value: Double);
    function GetHeight: Int64;
    procedure SetHeight(Value: Int64);
    function GetRule: TWordLineRule;
    procedure SetRule(Value: TWordLineRule);
    function GetTabStops: TWordTabStops;
    function Looks: TWordNode;
  public
    property Alignment: TWordAlignment read GetAlignment
      write SetAlignment;
    property LeftIndent: Int64 index 0 read GetMeasure write SetMeasure;
    property RightIndent: Int64 index 1 read GetMeasure write SetMeasure;
    { below 0 for a hanging indent }
    property FirstLineIndent: Int64 read GetFirstLine write SetFirstLine;
    property SpaceBefore: Int64 index 2 read GetMeasure write SetMeasure;
    property SpaceAfter: Int64 index 3 read GetMeasure write SetMeasure;
    { in lines; 0 if it is not given or is a height }
    property LineSpacing: Double read GetSpacing write SetSpacing;
    { WORD_NONE if it is not given or is in lines. Setting it to WORD_NONE
      takes away LineSpacing too. }
    property LineHeight: Int64 read GetHeight write SetHeight;
    property LineSpacingRule: TWordLineRule read GetRule write SetRule;
    property KeepWithNext: TWordFlag index 1 read GetFlag write SetFlag;
    property KeepTogether: TWordFlag index 2 read GetFlag write SetFlag;
    property PageBreakBefore: TWordFlag index 3 read GetFlag write SetFlag;
    { no single lines at the top or the bottom of a page }
    property WidowControl: TWordFlag index 5 read GetFlag write SetFlag;
    property TabStops: TWordTabStops read GetTabStops;
  end;

  { ---- what is in a paragraph ---- }

  { a picture, or something else that stands in a line of text }
  TWordInlineShape = class(TWordObject)
  private
    function GetSize(Index: Integer): Int64;
    procedure SetSize(Index: Integer; Value: Int64);
    function Data: TWordNode;
  public
    function Kind: TWordShapeKind;
    property Width: Int64 index 0 read GetSize write SetSize;
    property Height: Int64 index 1 read GetSize write SetSize;
  end;
  TWordInlineShapes = array of TWordInlineShape;

  TWordDrawing = class(TWordObject)
  public
    function HasPicture: Boolean;
    function Image: TWordImage;
  end;

  { where Word began a new page when it saved the document }
  TWordPageBreak = class(TWordObject)
  private
    function InHyperlink: Boolean;
    function Copied(out Mark: TWordNode): TWordNode;
  public
    { the paragraph up to there, or from there on; nil if there is
      nothing }
    function PrecedingFragment: TWordParagraph;
    function FollowingFragment: TWordParagraph;
  end;
  TWordPageBreaks = array of TWordPageBreak;

  { only one of them }
  TWordRunItem = record
    Text: string;
    Drawing: TWordDrawing;
    PageBreak: TWordPageBreak;
  end;
  TWordRunItems = array of TWordRunItem;

  TWordRun = class(TWordObject)
  private
    function GetText: string;
    procedure SetText(const Value: string);
    function GetFont: TWordFont;
    function GetBold: TWordFlag;
    procedure SetBold(Value: TWordFlag);
    function GetItalic: TWordFlag;
    procedure SetItalic(Value: TWordFlag);
    function GetUnderline: TWordUnderline;
    procedure SetUnderline(Value: TWordUnderline);
    function GetStyle: TWordStyle;
    procedure SetStyle(Value: TWordStyle);
    function GetStyleName: string;
    procedure SetStyleName(const Value: string);
    function AddImage(const Image: TWordImage; Width, Height: Int64):
      TWordInlineShape;
  public
    { as it is, without a change to tabs and ends of lines }
    procedure AddText(const S: string);
    procedure AddTab;
    procedure AddBreak(Kind: TWordBreak = bkLine);
    { in its own size if none is given; if one is given, the other one
      follows. 0 is not given. }
    function AddPicture(const FileName: string; Width: Int64 = 0;
      Height: Int64 = 0): TWordInlineShape;
    function AddPictureData(const Data: RawByteString; Width: Int64 = 0;
      Height: Int64 = 0): TWordInlineShape;
    { keeps the look }
    procedure Clear;
    function ContainsPageBreak: Boolean;
    { its texts, drawings and page breaks }
    function Items: TWordRunItems;
    { the comment is about the runs from this one to Last }
    procedure MarkCommentRange(Last: TWordRun; CommentId: Integer);
    { #9 is a tab and #10 a new line }
    property Text: string read GetText write SetText;
    property Bold: TWordFlag read GetBold write SetBold;
    property Italic: TWordFlag read GetItalic write SetItalic;
    property Underline: TWordUnderline read GetUnderline
      write SetUnderline;
    property Font: TWordFont read GetFont;
    { nil takes it away }
    property Style: TWordStyle read GetStyle write SetStyle;
    property StyleName: string read GetStyleName write SetStyleName;
  end;
  TWordRuns = array of TWordRun;

  TWordHyperlink = class(TWordObject)
  public
    { without what comes after the #; '' if it leads into the document }
    function Address: string;
    { the place in the page or document }
    function Fragment: string;
    { both; '' if it leads into the document }
    function Url: string;
    function Text: string;
    function Runs: TWordRuns;
    function ContainsPageBreak: Boolean;
  end;
  TWordHyperlinks = array of TWordHyperlink;

  TWordParagraph = class(TWordObject)
  private
    function GetText: string;
    procedure SetText(const Value: string);
    function GetAlignment: TWordAlignment;
    procedure SetAlignment(Value: TWordAlignment);
    function GetFormat: TWordParagraphFormat;
    function GetStyle: TWordStyle;
    procedure SetStyle(Value: TWordStyle);
    function GetStyleName: string;
    procedure SetStyleName(const Value: string);
    procedure SetStyleId(const Id: string);
  public
    function AddRun(const AText: string = ''; const AStyle: string = ''):
      TWordRun;
    function InsertParagraphBefore(const AText: string = '';
      const AStyle: string = ''): TWordParagraph;
    { keeps the look }
    procedure Clear;
    { without those in hyperlinks }
    function Runs: TWordRuns;
    function Hyperlinks: TWordHyperlinks;
    { runs and hyperlinks }
    function Items: TWordObjects;
    function ContainsPageBreak: Boolean;
    function PageBreaks: TWordPageBreaks;
    property Text: string read GetText write SetText;
    property Alignment: TWordAlignment read GetAlignment
      write SetAlignment;
    property Format: TWordParagraphFormat read GetFormat;
    property Style: TWordStyle read GetStyle write SetStyle;
    property StyleName: string read GetStyleName write SetStyleName;
  end;
  TWordParagraphs = array of TWordParagraph;
  TWordTables = array of TWordTable;

  { ---- what has paragraphs and tables ---- }

  { the text of a document, a cell, a header, a footer, a comment }
  TWordContainer = class(TWordObject)
  protected
    function Box: TWordNode; virtual;
    { the elements that must come after its content }
    function After: string; virtual;
    function JoinedText: string;
    function NewTable(RowCount, ColumnCount: Integer; TotalWidth: Int64):
      TWordTable;
  public
    function AddParagraph(const AText: string = '';
      const AStyle: string = ''): TWordParagraph; virtual;
    function Paragraphs: TWordParagraphs;
    function Tables: TWordTables;
    { TWordParagraph and TWordTable, as they come }
    function Items: TWordObjects;
  end;

  TWordBody = class(TWordContainer)
  protected
    function After: string; override;
  public
    function AddTable(RowCount, ColumnCount: Integer; TotalWidth: Int64):
      TWordTable;
    procedure Clear;
  end;

  { ---- tables ---- }

  TWordCell = class(TWordContainer)
  private
    function GetText: string;
    procedure SetText(const Value: string);
    function GetAlignment: TWordCellAlignment;
    procedure SetAlignment(Value: TWordCellAlignment);
    function GetWidth: Int64;
    procedure SetWidth(Value: Int64);
  public
    { with an empty paragraph after it, which Word needs }
    function AddTable(RowCount, ColumnCount: Integer): TWordTable;
    { joins all cells between the two; the result has their texts }
    function Merge(Other: TWordCell): TWordCell;
    { how many columns it takes }
    function GridSpan: Integer;
    { of its paragraphs, with #10 in between }
    property Text: string read GetText write SetText;
    property VerticalAlignment: TWordCellAlignment read GetAlignment
      write SetAlignment;
    property Width: Int64 read GetWidth write SetWidth;
  end;
  TWordCells = array of TWordCell;

  TWordRow = class(TWordObject)
  private
    function GetHeight: Int64;
    procedure SetHeight(Value: Int64);
    function GetRule: TWordHeightRule;
    procedure SetRule(Value: TWordHeightRule);
  public
    { a cell that takes several columns is there several times }
    function Cells: TWordCells;
    function Table: TWordTable;
    function Index: Integer;
    { columns that are left out at the ends }
    function GridColumnsBefore: Integer;
    function GridColumnsAfter: Integer;
    property Height: Int64 read GetHeight write SetHeight;
    property HeightRule: TWordHeightRule read GetRule write SetRule;
  end;
  TWordRows = array of TWordRow;

  TWordColumn = class(TWordObject)
  private
    function GetWidth: Int64;
    procedure SetWidth(Value: Int64);
  public
    function Cells: TWordCells;
    function Table: TWordTable;
    function Index: Integer;
    property Width: Int64 read GetWidth write SetWidth;
  end;
  TWordColumns = array of TWordColumn;

  TWordTable = class(TWordObject)
  private
    function GetAlignment: TWordAlignment;
    procedure SetAlignment(Value: TWordAlignment);
    function GetAutoFit: Boolean;
    procedure SetAutoFit(Value: Boolean);
    function GetDirection: TWordDirection;
    procedure SetDirection(Value: TWordDirection);
    function GetStyle: TWordStyle;
    procedure SetStyle(Value: TWordStyle);
    function GetStyleName: string;
    procedure SetStyleName(const Value: string);
    function Looks: TWordNode;
    function Grid: TWordNodes;
    function AllCells: TWordNodes;
  public
    function AddRow: TWordRow;
    function AddColumn(Width: Int64): TWordColumn;
    { from 0 }
    function Cell(Row, Column: Integer): TWordCell;
    function RowCells(Row: Integer): TWordCells;
    function ColumnCells(Column: Integer): TWordCells;
    function Rows: TWordRows;
    function Columns: TWordColumns;
    { of the table on the page }
    property Alignment: TWordAlignment read GetAlignment
      write SetAlignment;
    { the widths follow the texts }
    property AutoFit: Boolean read GetAutoFit write SetAutoFit;
    property Direction: TWordDirection read GetDirection
      write SetDirection;
    property Style: TWordStyle read GetStyle write SetStyle;
    property StyleName: string read GetStyleName write SetStyleName;
  end;

  { ---- sections ---- }

  { a header or footer. One without a text of its own shows that of the
    section before; to write into it changes that one. }
  TWordHeaderFooter = class(TWordContainer)
  private
    FFooter: Boolean;
    FKind: TWordHeaderKind;
    function Reference: TWordNode;
    function Definition: TWordPart;
    function Prior: TWordHeaderFooter;
    function AddDefinition: TWordPart;
    function GetLinked: Boolean;
    procedure SetLinked(Value: Boolean);
  protected
    function Box: TWordNode; override;
  public
    constructor CreateFor(ASection: TWordNode; AFooter: Boolean;
      AKind: TWordHeaderKind);
    function AddTable(RowCount, ColumnCount: Integer; TotalWidth: Int64):
      TWordTable;
    { the section has no header of its own }
    property IsLinkedToPrevious: Boolean read GetLinked write SetLinked;
  end;

  TWordSection = class(TWordObject)
  private
    FHeaders: array[0..5] of TWordHeaderFooter;
    function GetHeader(Index: Integer): TWordHeaderFooter;
    function GetMargin(Index: Integer): Int64;
    procedure SetMargin(Index: Integer; Value: Int64);
    function GetPage(Index: Integer): Int64;
    procedure SetPage(Index: Integer; Value: Int64);
    function GetOrientation: TWordOrientation;
    procedure SetOrientation(Value: TWordOrientation);
    function GetStart: TWordSectionStart;
    procedure SetStart(Value: TWordSectionStart);
    function GetFirst: Boolean;
    procedure SetFirst(Value: Boolean);
  public
    destructor Destroy; override;
    { its paragraphs and tables }
    function Items: TWordObjects;
    property Header: TWordHeaderFooter index 0 read GetHeader;
    property Footer: TWordHeaderFooter index 1 read GetHeader;
    { shown if DifferentFirstPage is set }
    property FirstPageHeader: TWordHeaderFooter index 2 read GetHeader;
    property FirstPageFooter: TWordHeaderFooter index 3 read GetHeader;
    { shown if OddAndEvenHeaders of the document is set }
    property EvenPageHeader: TWordHeaderFooter index 4 read GetHeader;
    property EvenPageFooter: TWordHeaderFooter index 5 read GetHeader;
    property DifferentFirstPage: Boolean read GetFirst write SetFirst;
    { exchange the width and the height too }
    property Orientation: TWordOrientation read GetOrientation
      write SetOrientation;
    property PageWidth: Int64 index 0 read GetPage write SetPage;
    property PageHeight: Int64 index 1 read GetPage write SetPage;
    property TopMargin: Int64 index 0 read GetMargin write SetMargin;
    property RightMargin: Int64 index 1 read GetMargin write SetMargin;
    property BottomMargin: Int64 index 2 read GetMargin write SetMargin;
    property LeftMargin: Int64 index 3 read GetMargin write SetMargin;
    { from the edge of the page }
    property HeaderDistance: Int64 index 4 read GetMargin write SetMargin;
    property FooterDistance: Int64 index 5 read GetMargin write SetMargin;
    property Gutter: Int64 index 6 read GetMargin write SetMargin;
    property StartType: TWordSectionStart read GetStart write SetStart;
  end;
  TWordSections = array of TWordSection;

  { ---- styles ---- }

  TWordStyle = class(TWordObject)
  private
    function GetName: string;
    procedure SetName(const Value: string);
    function GetId: string;
    procedure SetId(const Value: string);
    function GetFlag(Index: Integer): Boolean;
    procedure SetFlag(Index: Integer; Value: Boolean);
    function GetPriority: Integer;
    procedure SetPriority(Value: Integer);
    function GetBase: TWordStyle;
    procedure SetBase(Value: TWordStyle);
    function GetNext: TWordStyle;
    procedure SetNext(Value: TWordStyle);
    function GetFont: TWordFont;
    function GetFormat: TWordParagraphFormat;
  public
    function Kind: TWordStyleKind;
    { one of those that Word knows by itself }
    function BuiltIn: Boolean;
    { takes it out of the document. The object is not to be used any
      more. }
    procedure Delete;
    property Name: string read GetName write SetName;
    property StyleId: string read GetId write SetId;
    { nil if it is based on nothing }
    property BaseStyle: TWordStyle read GetBase write SetBase;
    { of the paragraph that comes after one in this style }
    property NextStyle: TWordStyle read GetNext write SetNext;
    property Font: TWordFont read GetFont;
    property ParagraphFormat: TWordParagraphFormat read GetFormat;
    { where Word shows it }
    property Hidden: Boolean index 8 read GetFlag write SetFlag;
    property UnhideWhenUsed: Boolean index 9 read GetFlag write SetFlag;
    property QuickStyle: Boolean index 10 read GetFlag write SetFlag;
    property Locked: Boolean index 11 read GetFlag write SetFlag;
    property Priority: Integer read GetPriority write SetPriority;
  end;
  TWordStyleList = array of TWordStyle;

  { a style that Word knows but the document does not have }
  TWordLatentStyle = class(TWordObject)
  private
    function GetFlag(Index: Integer): TWordFlag;
    procedure SetFlag(Index: Integer; Value: TWordFlag);
    function GetPriority: Integer;
    procedure SetPriority(Value: Integer);
  public
    function Name: string;
    procedure Delete;
    property Hidden: TWordFlag index 0 read GetFlag write SetFlag;
    property Locked: TWordFlag index 1 read GetFlag write SetFlag;
    property QuickStyle: TWordFlag index 2 read GetFlag write SetFlag;
    property UnhideWhenUsed: TWordFlag index 3 read GetFlag write SetFlag;
    property Priority: Integer read GetPriority write SetPriority;
  end;
  TWordLatentStyleList = array of TWordLatentStyle;

  TWordLatentStyles = class(TWordObject)
  private
    function GetFlag(Index: Integer): Boolean;
    procedure SetFlag(Index: Integer; Value: Boolean);
    function GetNumber(Index: Integer): Integer;
    procedure SetNumber(Index: Integer; Value: Integer);
    function GetByName(const Name: string): TWordLatentStyle;
  public
    function Items: TWordLatentStyleList;
    function Add(const Name: string): TWordLatentStyle;
    property ByName[const Name: string]: TWordLatentStyle read GetByName;
      default;
    { for the styles that do not say it themselves }
    property DefaultToHidden: Boolean index 0 read GetFlag write SetFlag;
    property DefaultToLocked: Boolean index 1 read GetFlag write SetFlag;
    property DefaultToQuickStyle: Boolean index 2 read GetFlag
      write SetFlag;
    property DefaultToUnhideWhenUsed: Boolean index 3 read GetFlag
      write SetFlag;
    property DefaultPriority: Integer index 0 read GetNumber
      write SetNumber;
    property LoadCount: Integer index 1 read GetNumber write SetNumber;
  end;

  TWordStyles = class(TWordObject)
  private
    function GetByName(const Name: string): TWordStyle;
    function GetLatent: TWordLatentStyles;
  public
    function Items: TWordStyleList;
    function Has(const Name: string): Boolean;
    function Add(const Name: string; Kind: TWordStyleKind;
      BuiltIn: Boolean = False): TWordStyle;
    { the one that things without a style have; nil if there is none }
    function DefaultOf(Kind: TWordStyleKind): TWordStyle;
    { the default one if there is no such style }
    function ById(const Id: string; Kind: TWordStyleKind): TWordStyle;
    { what stands in the document: '' for the default one }
    function IdOf(Style: TWordStyle; Kind: TWordStyleKind): string;
    { EPyKeyError without one }
    property ByName[const Name: string]: TWordStyle read GetByName;
      default;
    property LatentStyles: TWordLatentStyles read GetLatent;
  end;

  { ---- comments ---- }

  TWordComment = class(TWordContainer)
  private
    function GetAuthor: string;
    procedure SetAuthor(const Value: string);
    function GetInitials: string;
    procedure SetInitials(const Value: string);
  public
    function AddParagraph(const AText: string = '';
      const AStyle: string = ''): TWordParagraph; override;
    function AddTable(RowCount, ColumnCount: Integer; TotalWidth: Int64):
      TWordTable;
    function Id: Integer;
    function Text: string;
    function Time: TDateTime;
    property Author: string read GetAuthor write SetAuthor;
    property Initials: string read GetInitials write SetInitials;
  end;
  TWordCommentList = array of TWordComment;

  { ---- the document ---- }

  { who wrote it, and when }
  TWordCoreProperties = class(TWordObject)
  private
    function GetText(Index: Integer): string;
    procedure SetText(Index: Integer; const Value: string);
    function GetTime(Index: Integer): TDateTime;
    procedure SetTime(Index: Integer; Value: TDateTime);
    function GetRevision: Integer;
    procedure SetRevision(Value: Integer);
  public
    { up to 255 letters }
    property Author: string index 0 read GetText write SetText;
    property Category: string index 1 read GetText write SetText;
    property Comments: string index 2 read GetText write SetText;
    property ContentStatus: string index 3 read GetText write SetText;
    property Identifier: string index 4 read GetText write SetText;
    property Keywords: string index 5 read GetText write SetText;
    property Language: string index 6 read GetText write SetText;
    property LastModifiedBy: string index 7 read GetText write SetText;
    property Subject: string index 8 read GetText write SetText;
    property Title: string index 9 read GetText write SetText;
    property Version: string index 10 read GetText write SetText;
    property Created: TDateTime index 0 read GetTime write SetTime;
    property LastPrinted: TDateTime index 1 read GetTime write SetTime;
    property Modified: TDateTime index 2 read GetTime write SetTime;
    { from 1; 0 if there is none }
    property Revision: Integer read GetRevision write SetRevision;
  end;

  TWordDocument = class
  private
    FPackage: TWordPackage;
    FPart: TWordPart;
    procedure Open(APackage: TWordPackage; const Source: string);
    function GetBody: TWordBody;
    function GetStyles: TWordStyles;
    function GetProperties: TWordCoreProperties;
    function GetOddAndEven: Boolean;
    procedure SetOddAndEven(Value: Boolean);
    function RelatedPart(const Kind, Name, ContentType, Template: string):
      TWordPart;
    function CommentsRoot: TWordNode;
    function SettingsRoot: TWordNode;
    function SectionNodes: TWordNodes;
    function BlockWidth: Int64;
  public
    { an empty document }
    constructor Create; overload;
    { a file, or a folder with the parts of one }
    constructor Create(const FileName: string); overload;
    constructor CreateFromData(const Data: RawByteString);
    destructor Destroy; override;
    procedure Save(const FileName: string);
    procedure SaveToStream(Stream: TStream);
    function SaveData: RawByteString;

    { all of these add to the end }
    function AddParagraph(const Text: string = '';
      const StyleName: string = ''): TWordParagraph;
    { 0 for the title, or 1 to 9 }
    function AddHeading(const Text: string = ''; Level: Integer = 1):
      TWordParagraph;
    function AddPageBreak: TWordParagraph;
    function AddPicture(const FileName: string; Width: Int64 = 0;
      Height: Int64 = 0): TWordInlineShape;
    function AddPictureData(const Data: RawByteString; Width: Int64 = 0;
      Height: Int64 = 0): TWordInlineShape;
    { as wide as the text }
    function AddTable(RowCount, ColumnCount: Integer;
      const StyleName: string = ''): TWordTable;
    { with the looks of the last one }
    function AddSection(Start: TWordSectionStart = ssNewPage):
      TWordSection;
    { a comment about the text of these runs }
    function AddComment(const Runs: array of TWordRun; const Text: string;
      const Author: string = ''; const Initials: string = ''):
      TWordComment;

    function Paragraphs: TWordParagraphs;
    function Tables: TWordTables;
    { TWordParagraph and TWordTable, as they come }
    function Items: TWordObjects;
    function Sections: TWordSections;
    function InlineShapes: TWordInlineShapes;
    function Comments: TWordCommentList;
    { nil if there is none }
    function CommentById(Id: Integer): TWordComment;

    property Body: TWordBody read GetBody;
    property Styles: TWordStyles read GetStyles;
    property Properties: TWordCoreProperties read GetProperties;
    { headers of their own for even pages }
    property OddAndEvenHeaders: Boolean read GetOddAndEven
      write SetOddAndEven;
    property Package: TWordPackage read FPackage;
    property Part: TWordPart read FPart;
  end;

operator := (Value: Boolean): TWordFlag;
operator := (Value: Boolean): TWordUnderline;

{ lengths }
function Inches(Value: Double): Int64;
function Cm(Value: Double): Int64;
function Mm(Value: Double): Int64;
function Pt(Value: Double): Int64;
function Twips(Value: Double): Int64;
function ToInches(Length: Int64): Double;
function ToCm(Length: Int64): Double;
function ToMm(Length: Int64): Double;
function ToPt(Length: Int64): Double;

var
  { the time that comments and new properties get; 0 for the clock }
  FixedTime: TDateTime = 0;

implementation

const
  { the order that the elements must have }
  ORDER_RUN = 'w:rStyle w:rFonts w:b w:bCs w:i w:iCs w:caps w:smallCaps ' +
    'w:strike w:dstrike w:outline w:shadow w:emboss w:imprint w:noProof ' +
    'w:snapToGrid w:vanish w:webHidden w:color w:spacing w:w w:kern ' +
    'w:position w:sz w:szCs w:highlight w:u w:effect w:bdr w:shd ' +
    'w:fitText w:vertAlign w:rtl w:cs w:em w:lang w:eastAsianLayout ' +
    'w:specVanish w:oMath';
  ORDER_PARAGRAPH = 'w:pStyle w:keepNext w:keepLines w:pageBreakBefore ' +
    'w:framePr w:widowControl w:numPr w:suppressLineNumbers w:pBdr ' +
    'w:shd w:tabs w:suppressAutoHyphens w:kinsoku w:wordWrap ' +
    'w:overflowPunct w:topLinePunct w:autoSpaceDE w:autoSpaceDN w:bidi ' +
    'w:adjustRightInd w:snapToGrid w:spacing w:ind w:contextualSpacing ' +
    'w:mirrorIndents w:suppressOverlap w:jc w:textDirection ' +
    'w:textAlignment w:textboxTightWrap w:outlineLvl w:divId w:cnfStyle ' +
    'w:rPr w:sectPr w:pPrChange';
  ORDER_STYLE = 'w:name w:aliases w:basedOn w:next w:link ' +
    'w:autoRedefine w:hidden w:uiPriority w:semiHidden ' +
    'w:unhideWhenUsed w:qFormat w:locked w:personal w:personalCompose ' +
    'w:personalReply w:rsid w:pPr w:rPr w:tblPr w:trPr w:tcPr ' +
    'w:tblStylePr';
  ORDER_SECTION = 'w:footnotePr w:endnotePr w:type w:pgSz w:pgMar ' +
    'w:paperSrc w:pgBorders w:lnNumType w:pgNumType w:cols w:formProt ' +
    'w:vAlign w:noEndnote w:titlePg w:textDirection w:bidi w:rtlGutter ' +
    'w:docGrid w:printerSettings w:sectPrChange';
  ORDER_TABLE = 'w:tblStyle w:tblpPr w:tblOverlap w:bidiVisual ' +
    'w:tblStyleRowBandSize w:tblStyleColBandSize w:tblW w:jc ' +
    'w:tblCellSpacing w:tblInd w:tblBorders w:shd w:tblLayout ' +
    'w:tblCellMar w:tblLook w:tblCaption w:tblDescription w:tblPrChange';
  ORDER_ROW = 'w:cnfStyle w:divId w:gridBefore w:gridAfter w:wBefore ' +
    'w:wAfter w:cantSplit w:trHeight w:tblHeader w:tblCellSpacing w:jc ' +
    'w:hidden w:ins w:del w:trPrChange';
  ORDER_CELL = 'w:cnfStyle w:tcW w:gridSpan w:hMerge w:vMerge ' +
    'w:tcBorders w:shd w:noWrap w:tcMar w:textDirection w:tcFitText ' +
    'w:vAlign w:hideMark w:headers w:cellIns w:cellDel w:cellMerge ' +
    'w:tcPrChange';
  { what comes after w:evenAndOddHeaders }
  ORDER_SETTINGS = 'w:evenAndOddHeaders w:bookFoldRevPrinting ' +
    'w:bookFoldPrinting w:bookFoldPrintingSheets ' +
    'w:drawingGridHorizontalSpacing w:drawingGridVerticalSpacing ' +
    'w:displayHorizontalDrawingGridEvery ' +
    'w:displayVerticalDrawingGridEvery ' +
    'w:doNotUseMarginsForDrawingGridOrigin ' +
    'w:drawingGridHorizontalOrigin w:drawingGridVerticalOrigin ' +
    'w:doNotShadeFormData w:noPunctuationKerning ' +
    'w:characterSpacingControl w:printTwoOnOne ' +
    'w:strictFirstAndLastChars w:noLineBreaksAfter ' +
    'w:noLineBreaksBefore w:savePreviewPicture ' +
    'w:doNotValidateAgainstSchema w:saveInvalidXml ' +
    'w:ignoreMixedContent w:alwaysShowPlaceholderText ' +
    'w:doNotDemarcateInvalidXml w:saveXmlDataOnly ' +
    'w:useXSLTWhenSaving w:saveThroughXslt w:showXMLTags ' +
    'w:alwaysMergeEmptyNamespace w:updateFields w:hdrShapeDefaults ' +
    'w:footnotePr w:endnotePr w:compat w:docVars w:rsids m:mathPr ' +
    'w:attachedSchema w:themeFontLang w:clrSchemeMapping ' +
    'w:doNotIncludeSubdocsInStats w:doNotAutoCompressPictures ' +
    'w:forceUpgrade w:captions w:readModeInkLockDown w:smartTagType ' +
    'sl:schemaLibrary w:shapeDefaults w:doNotEmbedSmartTags ' +
    'w:decimalSymbol w:listSeparator';

  NAME_ALIGNMENT: array[TWordAlignment] of string = ('', 'left', 'center',
    'right', 'both', 'distribute', 'mediumKashida', 'highKashida',
    'lowKashida', 'thaiDistribute');
  NAME_LINE: array[TWordLineRule] of string = ('', '', '', '', 'atLeast',
    'exact', 'auto');
  NAME_UNDERLINE: array[TWordUnderline] of string = ('', 'none', 'single',
    'words', 'double', 'dotted', 'thick', 'dash', 'dotDash',
    'dotDotDash', 'wave', 'dottedHeavy', 'dashedHeavy', 'dashDotHeavy',
    'dashDotDotHeavy', 'wavyHeavy', 'dashLong', 'wavyDouble',
    'dashLongHeavy');
  NAME_HIGHLIGHT: array[TWordHighlight] of string = ('', 'default',
    'black', 'blue', 'green', 'darkBlue', 'darkRed', 'darkYellow',
    'lightGray', 'darkGray', 'darkGreen', 'magenta', 'red', 'darkCyan',
    'cyan', 'darkMagenta', 'white', 'yellow');
  NAME_THEME: array[TWordThemeColor] of string = ('', 'accent1',
    'accent2', 'accent3', 'accent4', 'accent5', 'accent6', 'background1',
    'background2', 'dark1', 'dark2', 'followedHyperlink', 'hyperlink',
    'light1', 'light2', 'text1', 'text2');
  NAME_TAB: array[TWordTabAlignment] of string = ('left', 'center',
    'right', 'decimal', 'bar', 'list', 'clear', 'end', 'num', 'start');
  NAME_LEADER: array[TWordTabLeader] of string = ('none', 'dot', 'hyphen',
    'underscore', 'heavy', 'middleDot');
  NAME_START: array[TWordSectionStart] of string = ('continuous',
    'nextColumn', 'nextPage', 'evenPage', 'oddPage');
  NAME_HEADER: array[TWordHeaderKind] of string = ('default', 'first',
    'even');
  NAME_CELL: array[TWordCellAlignment] of string = ('', 'top', 'center',
    'bottom', 'both');
  NAME_HEIGHT: array[TWordHeightRule] of string = ('', 'auto', 'atLeast',
    'exact');
  NAME_STYLE: array[TWordStyleKind] of string = ('paragraph', 'character',
    'table', 'numbering');

operator := (Value: Boolean): TWordFlag;
begin
  if Value then
    Result := wfOn
  else
    Result := wfOff;
end;

operator := (Value: Boolean): TWordUnderline;
begin
  if Value then
    Result := ulSingle
  else
    Result := ulNone;
end;

{ ---- lengths ---- }

function Inches(Value: Double): Int64;
begin
  Value := Value * 914400;
  Result := Trunc(Value);
end;

function Cm(Value: Double): Int64;
begin
  Value := Value * 360000;
  Result := Trunc(Value);
end;

function Mm(Value: Double): Int64;
begin
  Value := Value * 36000;
  Result := Trunc(Value);
end;

function Pt(Value: Double): Int64;
begin
  Value := Value * 12700;
  Result := Trunc(Value);
end;

function Twips(Value: Double): Int64;
begin
  Value := Value * 635;
  Result := Trunc(Value);
end;

function ToInches(Length: Int64): Double;
begin
  Result := Length / 914400;
end;

function ToCm(Length: Int64): Double;
begin
  Result := Length / 360000;
end;

function ToMm(Length: Int64): Double;
begin
  Result := Length / 36000;
end;

function ToPt(Length: Int64): Double;
begin
  Result := Length / 12700;
end;

{ ---- the values of attributes ---- }

procedure WrongValue(const Kind, Value: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(Kind + ' has no XML mapping for ''' + Value +
    '''');
end;

procedure WrongIndex;
begin
  { DOWNPORT: raise -> error code }
  raise EPyIndexError.Create('list index out of range');
end;

{ the place of S in Names, from First on }
function PlaceOf(const S: string; const Names: array of string;
  First: Integer; const Kind: string): Integer;
begin
  for Result := First to High(Names) do
    if Names[Result] = S then
      Exit;
  Result := First;
  WrongValue(Kind, S);
end;

{ int(S) }
function NumberIn(const S: string): Int64;
var
  Clean: string;
  I: Integer;
  Good: Boolean;
begin
  Clean := PyStr.Strip(S);
  Good := Clean <> '';
  for I := 1 to Length(Clean) do
    Good := Good and ((Clean[I] in ['0'..'9']) or
      (I = 1) and (Length(Clean) > 1) and (Clean[1] in ['+', '-']));
  Result := 0;
  if not (Good and TryStrToInt64(Clean, Result)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'invalid literal for int() with base 10: ''' + S + '''');
end;

{ ST_UniversalMeasure, such as 2.5cm }
function MeasureWithUnit(const S: string): Int64;
var
  V: Double;
  Factor: Integer;
begin
  Factor := 0;
  case System.Copy(S, Length(S) - 1, 2) of
    'mm': Factor := 36000;
    'cm': Factor := 360000;
    'in': Factor := 914400;
    'pt': Factor := 12700;
    'pc', 'pi': Factor := 152400;
  end;
  if (Factor = 0) or not TryStrToFloat(System.Copy(S, 1, Length(S) - 2), V,
    PyTypes.InvariantFloatSettings) then
    WrongValue('ST_UniversalMeasure', S);
  V := V * Factor;
  Result := Round(V);
end;

function HasLetter(const S, Letters: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(Letters) do
    if System.Pos(Letters[I], S) > 0 then
      Exit(True);
  Result := False;
end;

{ Signed: ST_SignedTwipsMeasure, which may have a fraction }
function TwipsIn(const S: string; Signed: Boolean): Int64;
var
  V: Double;
begin
  if HasLetter(S, 'imp') then
    Exit(MeasureWithUnit(S));
  if not Signed then
    Exit(NumberIn(S) * 635);
  if not TryStrToFloat(PyStr.Strip(S), V, PyTypes.InvariantFloatSettings)
    then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('could not convert string to float: ''' +
      S + '''');
  Result := Round(V) * 635;
end;

procedure NeedsRange(Value, Low, High: Int64);
begin
  if (Value < Low) or (Value > High) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('value must be in range ' + IntToStr(Low) +
      ' to ' + IntToStr(High) + ' inclusive, got ' + IntToStr(Value));
end;

procedure NeedsPositive(Value: Int64);
begin
  if Value < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('value must be in range 0 to ' +
      '18446744073709551615 inclusive, got ' + IntToStr(Value));
end;

function InTwips(Value: Int64): Int64;
var
  V: Double;
begin
  V := Value / 635;
  Result := Round(V);
end;

function TwipsText(Value: Int64; Signed: Boolean): string;
begin
  if Signed then
    NeedsRange(Value, Low(LongInt), High(LongInt))
  else
    NeedsPositive(Value);
  Result := IntToStr(InTwips(Value));
end;

function IsOn(const S: string): Boolean;
begin
  Result := False;
  case S of
    '1', 'true', 'on': Result := True;
    '0', 'false', 'off': ;
  else
    { DOWNPORT: raise -> error code }
    raise EWordXmlError.Create('value must be one of ''1'', ''0'', ' +
      '''true'', ''false'', ''on'', or ''off'', got ''' + S + '''');
  end;
end;

function Needed(Node: TWordNode; const Name: string): string;
begin
  if not Node.Has(Name) then
    { DOWNPORT: raise -> error code }
    raise EWordXmlError.Create('required ''' + Name +
      ''' attribute not present on element ' + Node.Tag);
  Result := Node.Get(Name);
end;

function NeededChild(Node: TWordNode; const Tag: string): TWordNode;
begin
  Result := Node.Find(Tag);
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise EWordXmlError.Create('required ``<' + Tag +
      '>`` child element not present');
end;

{ Find for a node that may be nil }
function ChildOf(Node: TWordNode; const Tag: string): TWordNode;
begin
  Result := nil;
  if Node <> nil then
    Result := Node.Find(Tag);
end;

{ w:val of a child; '' if there is no such child }
function ValueOf(Node: TWordNode; const Tag: string): string;
var
  N: TWordNode;
begin
  Result := '';
  N := ChildOf(Node, Tag);
  if N <> nil then
    Result := Needed(N, 'w:val');
end;

{ takes the element away for '' }
procedure SetValueOf(Node: TWordNode; const Tag, Order, Value: string);
begin
  if Value = '' then
    Node.RemoveAll(Tag)
  else
    Node.GetOrAdd(Tag, Order).Put('w:val', Value);
end;

{ CT_OnOff }
function FlagOf(Node: TWordNode; const Tag: string): TWordFlag;
var
  N: TWordNode;
begin
  Result := wfInherit;
  N := ChildOf(Node, Tag);
  if N <> nil then
    Result := IsOn(N.Get('w:val', '1'));
end;

procedure SetFlagOf(Node: TWordNode; const Tag, Order: string;
  Value: TWordFlag);
var
  N: TWordNode;
begin
  if Value = wfInherit then
  begin
    Node.RemoveAll(Tag);
    Exit;
  end;
  N := Node.GetOrAdd(Tag, Order);
  if Value = wfOn then
    N.Drop('w:val')
  else
    N.Put('w:val', '0');
end;

function MeasureOf(Node: TWordNode; const Name: string; Signed: Boolean):
  Int64;
begin
  if (Node = nil) or not Node.Has(Name) then
    Result := WORD_NONE
  else
    Result := TwipsIn(Node.Get(Name), Signed);
end;

procedure SetMeasureOf(Node: TWordNode; const Name: string; Value: Int64;
  Signed: Boolean);
begin
  if Value = WORD_NONE then
    Node.Drop(Name)
  else
    Node.Put(Name, TwipsText(Value, Signed));
end;

{ the name with this number in a list with blanks }
function NameAt(const Order: string; Index: Integer): string;
var
  I, Start: Integer;
begin
  Start := 1;
  for I := 1 to Length(Order) + 1 do
    if (I > Length(Order)) or (Order[I] = ' ') then
    begin
      if Index = 0 then
        Exit(System.Copy(Order, Start, I - Start));
      Dec(Index);
      Start := I + 1;
    end;
  Result := '';
end;

{ ---- times ---- }

function CurrentTime: TDateTime;
begin
  Result := FixedTime;
  if Result = 0 then
    Result := DateUtils.LocalTimeToUniversal(SysUtils.Now);
end;

function TimeText(Value: TDateTime): string;
begin
  Result := SysUtils.FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    Value);
end;

{ the number in Len digits at a place; -1 if there are no digits }
function DigitsAt(const S: string; At, Len: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  if Length(S) < At + Len - 1 then
    Exit;
  for I := At to At + Len - 1 do
    if not (S[I] in ['0'..'9']) then
      Exit;
  Result := StrToInt(System.Copy(S, At, Len));
end;

{ 2024, 2024-05, 2024-05-06 or 2024-05-06T07:08:09, and then Z or +01:00.
  False if it is none of these. }
function TimeOfText(const S: string; out Time: TDateTime): Boolean;
const
  MARKS = '    -  -  T  :  :';
var
  Y, M, D, H, N, Sec, I, Off: Integer;
  Rest: string;
begin
  Time := 0;
  Result := False;
  for I := 1 to Length(MARKS) do
    if (MARKS[I] <> ' ') and (Length(S) >= I) and (S[I] <> MARKS[I]) then
      Exit;
  M := 1;
  D := 1;
  H := 0;
  N := 0;
  Sec := 0;
  Y := DigitsAt(S, 1, 4);
  if Length(S) > 4 then
    M := DigitsAt(S, 6, 2);
  if Length(S) > 7 then
    D := DigitsAt(S, 9, 2);
  if Length(S) > 10 then
  begin
    H := DigitsAt(S, 12, 2);
    N := DigitsAt(S, 15, 2);
    Sec := DigitsAt(S, 18, 2);
  end;
  if (Y < 1) or (M < 1) or (D < 1) or (H < 0) or (N < 0) or (Sec < 0) then
    Exit;
  if not TryEncodeDateTime(Y, M, D, H, N, Sec, 0, Time) then
  begin
    Time := 0;
    Exit;
  end;
  Result := True;
  Rest := System.Copy(S, 20, Length(S));
  if Length(Rest) <> 6 then
    Exit;
  H := DigitsAt(Rest, 2, 2);
  N := DigitsAt(Rest, 5, 2);
  if not (Rest[1] in ['+', '-']) or (Rest[4] <> ':') or (H < 0) or
    (N < 0) then
  begin
    Time := 0;
    Exit(False);
  end;
  Off := H * 60 + N;
  if Rest[1] = '+' then
    Off := -Off;
  Time := DateUtils.IncMinute(Time, Off);
end;

{ ---- the objects for nodes ---- }

function TWordObject.Part: TWordPart;
begin
  Result := TWordPart(Element.Tree.Owner);
end;

function TWordObject.Document: TWordDocument;
begin
  Result := TWordDocument(Part.Package.Owner);
end;

function RunFor(Node: TWordNode): TWordRun;
begin
  Result := TWordRun(Node.Proxy(TWordRun));
end;

function RunsFor(Node: TWordNode): TWordRuns;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Node.FindAll('w:r');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := RunFor(L[I]);
end;

function ParagraphFor(Node: TWordNode): TWordParagraph;
begin
  Result := TWordParagraph(Node.Proxy(TWordParagraph));
end;

function TableFor(Node: TWordNode): TWordTable;
begin
  Result := TWordTable(Node.Proxy(TWordTable));
end;

function CellFor(Node: TWordNode): TWordCell;
begin
  Result := TWordCell(Node.Proxy(TWordCell));
end;

function SectionFor(Node: TWordNode): TWordSection;
begin
  Result := TWordSection(Node.Proxy(TWordSection));
end;

function StyleFor(Node: TWordNode): TWordStyle;
begin
  Result := nil;
  if Node <> nil then
    Result := TWordStyle(Node.Proxy(TWordStyle));
end;

function BlocksFor(const Nodes: TWordNodes): TWordObjects;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Nodes));
  for I := 0 to High(Nodes) do
    if Nodes[I].Tag = 'w:p' then
      Result[I] := ParagraphFor(Nodes[I])
    else
      Result[I] := TableFor(Nodes[I]);
end;

{ the element that has the looks of a run, a paragraph or a cell; it comes
  first, except in a style }
function LooksOf(Node: TWordNode; const Tag: string): TWordNode;
begin
  Result := Node.Find(Tag);
  if Result <> nil then
    Exit;
  if Node.Tag = 'w:style' then
    Exit(Node.Add(Tag, ORDER_STYLE));
  Result := Node.Tree.NewNode(Tag);
  Node.InsertFirst(Result);
end;

{ the style with this name, or nil for '' }
function StyleNamed(Document: TWordDocument; const Name: string):
  TWordStyle;
begin
  Result := nil;
  if Name <> '' then
    Result := Document.Styles[Name];
end;

function NameOfStyle(Style: TWordStyle): string;
begin
  Result := '';
  if Style <> nil then
    Result := Style.Name;
end;

{ ---- TWordColor ---- }

function TWordColor.Node: TWordNode;
begin
  Result := ChildOf(Element.Find('w:rPr'), 'w:color');
end;

function TWordColor.Kind: TWordColorKind;
var
  N: TWordNode;
begin
  N := Node;
  if N = nil then
    Result := ckNone
  else if GetTheme <> thNone then
    Result := ckTheme
  else if Needed(N, 'w:val') = 'auto' then
    Result := ckAuto
  else
    Result := ckRgb;
end;

function TWordColor.GetRgb: Integer;
var
  N: TWordNode;
  S: string;
begin
  Result := WORD_NONE;
  N := Node;
  if N = nil then
    Exit;
  S := Needed(N, 'w:val');
  if S = 'auto' then
    Exit;
  if (Length(S) <> 6) or not TryStrToInt('$' + S, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid literal for int() with base 16: ' +
      '''' + System.Copy(S, 1, 2) + '''');
end;

procedure TWordColor.SetRgb(Value: Integer);
var
  N: TWordNode;
begin
  if (Value = WORD_NONE) and (Node = nil) then
    Exit;
  if (Value <> WORD_NONE) and ((Value < 0) or (Value > $FFFFFF)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'RGBColor() takes three integer values 0-255');
  N := LooksOf(Element, 'w:rPr');
  N.RemoveAll('w:color');
  if Value <> WORD_NONE then
    N.Add('w:color', ORDER_RUN).Put('w:val', IntToHex(Value, 6));
end;

function TWordColor.GetTheme: TWordThemeColor;
var
  N: TWordNode;
begin
  Result := thNone;
  N := Node;
  if (N <> nil) and N.Has('w:themeColor') then
    Result := TWordThemeColor(PlaceOf(N.Get('w:themeColor'), NAME_THEME, 1,
      'MSO_THEME_COLOR_INDEX'));
end;

procedure TWordColor.SetTheme(Value: TWordThemeColor);
var
  N: TWordNode;
begin
  N := Node;
  if Value = thNone then
  begin
    if N <> nil then
      N.Parent.RemoveAll('w:color');
    Exit;
  end;
  if N = nil then
  begin
    N := LooksOf(Element, 'w:rPr').Add('w:color', ORDER_RUN);
    N.Put('w:val', '000000');
  end;
  N.Put('w:themeColor', NAME_THEME[Value]);
end;

{ ---- TWordFont ---- }

function TWordFont.Looks: TWordNode;
begin
  Result := LooksOf(Element, 'w:rPr');
end;

function TWordFont.GetFlag(Index: Integer): TWordFlag;
begin
  Result := FlagOf(Element.Find('w:rPr'), NameAt(ORDER_RUN, Index));
end;

procedure TWordFont.SetFlag(Index: Integer; Value: TWordFlag);
begin
  SetFlagOf(Looks, NameAt(ORDER_RUN, Index), ORDER_RUN, Value);
end;

const
  RAISED: array[0..1] of string = ('subscript', 'superscript');

function TWordFont.GetRaised(Index: Integer): TWordFlag;
var
  S: string;
begin
  Result := wfInherit;
  S := ValueOf(Element.Find('w:rPr'), 'w:vertAlign');
  if S <> '' then
    Result := S = RAISED[Index];
end;

procedure TWordFont.SetRaised(Index: Integer; Value: TWordFlag);
var
  N: TWordNode;
begin
  N := Looks;
  if Value = wfOn then
    SetValueOf(N, 'w:vertAlign', ORDER_RUN, RAISED[Index])
  else if (Value = wfInherit) or
    (ValueOf(N, 'w:vertAlign') = RAISED[Index]) then
    N.RemoveAll('w:vertAlign');
end;

function TWordFont.GetName: string;
var
  N: TWordNode;
begin
  Result := '';
  N := ChildOf(Element.Find('w:rPr'), 'w:rFonts');
  if N <> nil then
    Result := N.Get('w:ascii');
end;

procedure TWordFont.SetName(const Value: string);
var
  N: TWordNode;
begin
  N := Looks;
  if Value = '' then
  begin
    N.RemoveAll('w:rFonts');
    Exit;
  end;
  N := N.GetOrAdd('w:rFonts', ORDER_RUN);
  N.Put('w:ascii', Value);
  N.Put('w:hAnsi', Value);
end;

function TWordFont.GetSize: Int64;
var
  S: string;
  V: Double;
begin
  S := ValueOf(Element.Find('w:rPr'), 'w:sz');
  if S = '' then
    Exit(WORD_NONE);
  if HasLetter(S, 'mnp') then
    Exit(MeasureWithUnit(S));
  V := NumberIn(S) / 2;
  Result := Pt(V);
end;

procedure TWordFont.SetSize(Value: Int64);
var
  N: TWordNode;
  V: Double;
begin
  N := Looks;
  if Value = WORD_NONE then
  begin
    N.RemoveAll('w:sz');
    Exit;
  end;
  NeedsPositive(Value);
  V := Value / 12700;
  V := V * 2;
  SetValueOf(N, 'w:sz', ORDER_RUN, IntToStr(Trunc(V)));
end;

function TWordFont.GetUnderline: TWordUnderline;
var
  N: TWordNode;
begin
  Result := ulInherit;
  N := ChildOf(Element.Find('w:rPr'), 'w:u');
  if (N <> nil) and N.Has('w:val') then
    Result := TWordUnderline(PlaceOf(N.Get('w:val'), NAME_UNDERLINE, 1,
      'WD_UNDERLINE'));
end;

procedure TWordFont.SetUnderline(Value: TWordUnderline);
var
  N: TWordNode;
begin
  N := Looks;
  N.RemoveAll('w:u');
  SetValueOf(N, 'w:u', ORDER_RUN, NAME_UNDERLINE[Value]);
end;

function TWordFont.GetHighlight: TWordHighlight;
var
  S: string;
begin
  Result := hiInherit;
  S := ValueOf(Element.Find('w:rPr'), 'w:highlight');
  if S <> '' then
    Result := TWordHighlight(PlaceOf(S, NAME_HIGHLIGHT, 1,
      'WD_COLOR_INDEX'));
end;

procedure TWordFont.SetHighlight(Value: TWordHighlight);
begin
  SetValueOf(Looks, 'w:highlight', ORDER_RUN, NAME_HIGHLIGHT[Value]);
end;

function TWordFont.GetColor: TWordColor;
begin
  Result := TWordColor(Element.Proxy(TWordColor));
end;

{ ---- tab stops ---- }

{ insert_tab_in_order }
function NewTab(Tabs: TWordNode; Position: Int64;
  Alignment: TWordTabAlignment; Leader: TWordTabLeader): TWordNode;
var
  N: TWordNode;
  Place: Int64;
begin
  Result := Tabs.Tree.NewNode('w:tab');
  Result.Put('w:pos', TwipsText(Position, True));
  Result.Put('w:val', NAME_TAB[Alignment]);
  if Leader <> tlSpaces then
    Result.Put('w:leader', NAME_LEADER[Leader]);
  Place := TwipsIn(Result.Get('w:pos'), True);
  N := Tabs.Find('w:tab');
  while N <> nil do
  begin
    if Place < TwipsIn(Needed(N, 'w:pos'), True) then
    begin
      N.AddBefore(Result);
      Exit;
    end;
    N := N.NextElement('w:tab');
  end;
  Tabs.Append(Result);
end;

function TWordTabStop.GetPosition: Int64;
begin
  Result := TwipsIn(Needed(Element, 'w:pos'), True);
end;

procedure TWordTabStop.SetPosition(Value: Int64);
var
  Old, Tabs, Fresh: TWordNode;
begin
  Old := Element;
  Tabs := Old.Parent;
  Fresh := NewTab(Tabs, Value, GetAlignment, GetLeader);
  Tabs.Remove(Old);
  StandFor(Fresh);
end;

function TWordTabStop.GetAlignment: TWordTabAlignment;
begin
  Result := TWordTabAlignment(PlaceOf(Needed(Element, 'w:val'), NAME_TAB,
    0, 'WD_TAB_ALIGNMENT'));
end;

procedure TWordTabStop.SetAlignment(Value: TWordTabAlignment);
begin
  Element.Put('w:val', NAME_TAB[Value]);
end;

function TWordTabStop.GetLeader: TWordTabLeader;
begin
  Result := TWordTabLeader(PlaceOf(Element.Get('w:leader', 'none'),
    NAME_LEADER, 0, 'WD_TAB_LEADER'));
end;

procedure TWordTabStop.SetLeader(Value: TWordTabLeader);
begin
  if Value = tlSpaces then
    Element.Drop('w:leader')
  else
    Element.Put('w:leader', NAME_LEADER[Value]);
end;

function TWordTabStops.Count: Integer;
var
  N: TWordNode;
begin
  Result := 0;
  N := Element.Find('w:tabs');
  if N <> nil then
    Result := Length(N.FindAll('w:tab'));
end;

function TWordTabStops.GetItem(Index: Integer): TWordTabStop;
begin
  if (Index < 0) or (Index >= Count) then
    WrongIndex;
  Result := TWordTabStop(Element.Find('w:tabs').FindAll('w:tab')[Index].
    Proxy(TWordTabStop));
end;

function TWordTabStops.Add(Position: Int64; Alignment: TWordTabAlignment;
  Leader: TWordTabLeader): TWordTabStop;
begin
  Result := TWordTabStop(NewTab(Element.GetOrAdd('w:tabs',
    ORDER_PARAGRAPH), Position, Alignment, Leader).Proxy(TWordTabStop));
end;

procedure TWordTabStops.Delete(Index: Integer);
var
  Tabs: TWordNode;
begin
  if (Index < 0) or (Index >= Count) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('tab index out of range');
  Tabs := Element.Find('w:tabs');
  Tabs.Remove(Tabs.FindAll('w:tab')[Index]);
  if Tabs.Count = 0 then
    Element.Remove(Tabs);
end;

procedure TWordTabStops.Clear;
begin
  Element.RemoveAll('w:tabs');
end;

{ ---- TWordParagraphFormat ---- }

const
  MEASURE_TAGS: array[0..3] of string = ('w:ind', 'w:ind', 'w:spacing',
    'w:spacing');
  MEASURE_NAMES: array[0..3] of string = ('w:left', 'w:right', 'w:before',
    'w:after');
  ONE_LINE = 152400;

function TWordParagraphFormat.Looks: TWordNode;
begin
  Result := LooksOf(Element, 'w:pPr');
end;

function AlignmentIn(Looks: TWordNode): TWordAlignment;
var
  S: string;
begin
  Result := waInherit;
  S := ValueOf(Looks, 'w:jc');
  if S <> '' then
    Result := TWordAlignment(PlaceOf(S, NAME_ALIGNMENT, 1,
      'WD_PARAGRAPH_ALIGNMENT'));
end;

function TWordParagraphFormat.GetAlignment: TWordAlignment;
begin
  Result := AlignmentIn(Element.Find('w:pPr'));
end;

procedure TWordParagraphFormat.SetAlignment(Value: TWordAlignment);
begin
  SetValueOf(Looks, 'w:jc', ORDER_PARAGRAPH, NAME_ALIGNMENT[Value]);
end;

function TWordParagraphFormat.GetFlag(Index: Integer): TWordFlag;
begin
  Result := FlagOf(Element.Find('w:pPr'), NameAt(ORDER_PARAGRAPH, Index));
end;

procedure TWordParagraphFormat.SetFlag(Index: Integer; Value: TWordFlag);
begin
  SetFlagOf(Looks, NameAt(ORDER_PARAGRAPH, Index), ORDER_PARAGRAPH, Value);
end;

function TWordParagraphFormat.GetMeasure(Index: Integer): Int64;
begin
  Result := MeasureOf(ChildOf(Element.Find('w:pPr'), MEASURE_TAGS[Index]),
    MEASURE_NAMES[Index], Index < 2);
end;

procedure TWordParagraphFormat.SetMeasure(Index: Integer; Value: Int64);
var
  N: TWordNode;
begin
  N := Looks;
  if (Value = WORD_NONE) and (N.Find(MEASURE_TAGS[Index]) = nil) then
    Exit;
  SetMeasureOf(N.GetOrAdd(MEASURE_TAGS[Index], ORDER_PARAGRAPH),
    MEASURE_NAMES[Index], Value, Index < 2);
end;

function TWordParagraphFormat.GetFirstLine: Int64;
var
  N: TWordNode;
begin
  N := ChildOf(Element.Find('w:pPr'), 'w:ind');
  Result := MeasureOf(N, 'w:hanging', False);
  if Result <> WORD_NONE then
    Result := -Result
  else
    Result := MeasureOf(N, 'w:firstLine', False);
end;

procedure TWordParagraphFormat.SetFirstLine(Value: Int64);
var
  N: TWordNode;
begin
  N := Looks;
  if (Value = WORD_NONE) and (N.Find('w:ind') = nil) then
    Exit;
  N := N.GetOrAdd('w:ind', ORDER_PARAGRAPH);
  N.Drop('w:firstLine');
  N.Drop('w:hanging');
  if Value = WORD_NONE then
    Exit;
  if Value < 0 then
    N.Put('w:hanging', TwipsText(-Value, False))
  else
    N.Put('w:firstLine', TwipsText(Value, False));
end;

{ spacing_lineRule }
function RuleOf(Spacing: TWordNode): TWordLineRule;
begin
  Result := lrInherit;
  if Spacing = nil then
    Exit;
  if Spacing.Has('w:lineRule') then
    Result := TWordLineRule(PlaceOf(Spacing.Get('w:lineRule'), NAME_LINE,
      Ord(lrAtLeast), 'WD_LINE_SPACING'))
  else if Spacing.Has('w:line') then
    Result := lrMultiple;
end;

function SpacingIn(Element: TWordNode): TWordNode;
begin
  Result := ChildOf(Element.Find('w:pPr'), 'w:spacing');
end;

function TWordParagraphFormat.GetSpacing: Double;
var
  N: TWordNode;
  V: Int64;
begin
  Result := 0;
  N := SpacingIn(Element);
  V := MeasureOf(N, 'w:line', True);
  if (V <> WORD_NONE) and (RuleOf(N) = lrMultiple) then
    Result := V / ONE_LINE;
end;

procedure TWordParagraphFormat.SetSpacing(Value: Double);
var
  N: TWordNode;
begin
  N := Looks.GetOrAdd('w:spacing', ORDER_PARAGRAPH);
  Value := Value * ONE_LINE;
  SetMeasureOf(N, 'w:line', Trunc(Value), True);
  N.Put('w:lineRule', 'auto');
end;

function TWordParagraphFormat.GetHeight: Int64;
var
  N: TWordNode;
begin
  N := SpacingIn(Element);
  Result := MeasureOf(N, 'w:line', True);
  if (Result <> WORD_NONE) and (RuleOf(N) = lrMultiple) then
    Result := WORD_NONE;
end;

procedure TWordParagraphFormat.SetHeight(Value: Int64);
var
  N: TWordNode;
begin
  N := Looks;
  if Value = WORD_NONE then
  begin
    N := N.Find('w:spacing');
    if N <> nil then
    begin
      N.Drop('w:line');
      N.Drop('w:lineRule');
    end;
    Exit;
  end;
  N := N.GetOrAdd('w:spacing', ORDER_PARAGRAPH);
  SetMeasureOf(N, 'w:line', Value, True);
  if RuleOf(N) <> lrAtLeast then
    N.Put('w:lineRule', 'exact');
end;

function TWordParagraphFormat.GetRule: TWordLineRule;
var
  N: TWordNode;
begin
  N := SpacingIn(Element);
  Result := RuleOf(N);
  if Result = lrMultiple then
    case MeasureOf(N, 'w:line', True) of
      ONE_LINE: Result := lrSingle;
      ONE_LINE * 3 div 2: Result := lrOnePointFive;
      ONE_LINE * 2: Result := lrDouble;
    end;
end;

procedure TWordParagraphFormat.SetRule(Value: TWordLineRule);
var
  N: TWordNode;
begin
  N := Looks;
  if (Value = lrInherit) and (N.Find('w:spacing') = nil) then
    Exit;
  N := N.GetOrAdd('w:spacing', ORDER_PARAGRAPH);
  case Value of
    lrInherit: N.Drop('w:lineRule');
    lrSingle: N.Put('w:line', '240');
    lrOnePointFive: N.Put('w:line', '360');
    lrDouble: N.Put('w:line', '480');
  end;
  if Value in [lrSingle, lrOnePointFive, lrDouble] then
    Value := lrMultiple;
  if Value <> lrInherit then
    N.Put('w:lineRule', NAME_LINE[Value]);
end;

function TWordParagraphFormat.GetTabStops: TWordTabStops;
begin
  Result := TWordTabStops(Looks.Proxy(TWordTabStops));
end;

{ ---- shapes ---- }

const
  SIZE_NAMES: array[0..1] of string = ('cx', 'cy');
  LARGEST = 27273042316900;

function TWordInlineShape.Data: TWordNode;
begin
  Result := NeededChild(NeededChild(Element, 'a:graphic'),
    'a:graphicData');
end;

function TWordInlineShape.Kind: TWordShapeKind;
var
  N: TWordNode;
  Uri: string;
begin
  N := Data;
  Uri := Needed(N, 'uri');
  Result := shOther;
  if Uri = WordXml.NamespaceOf('pic') then
  begin
    N := NeededChild(NeededChild(NeededChild(N, 'pic:pic'),
      'pic:blipFill'), 'a:blip');
    if N.Has('r:link') then
      Result := shLinkedPicture
    else
      Result := shPicture;
  end
  else if Uri = WordXml.NamespaceOf('c') then
    Result := shChart
  else if Uri = WordXml.NamespaceOf('dgm') then
    Result := shSmartArt;
end;

function TWordInlineShape.GetSize(Index: Integer): Int64;
begin
  Result := NumberIn(Needed(NeededChild(Element, 'wp:extent'),
    SIZE_NAMES[Index]));
end;

procedure TWordInlineShape.SetSize(Index: Integer; Value: Int64);
var
  N: TWordNode;
begin
  NeedsRange(Value, 0, LARGEST);
  NeededChild(Element, 'wp:extent').Put(SIZE_NAMES[Index],
    IntToStr(Value));
  N := NeededChild(NeededChild(Data, 'pic:pic'), 'pic:spPr');
  N := N.GetOrAdd('a:xfrm', 'a:xfrm a:custGeom a:prstGeom a:ln ' +
    'a:effectLst a:effectDag a:scene3d a:sp3d a:extLst');
  N.GetOrAdd('a:ext').Put(SIZE_NAMES[Index], IntToStr(Value));
end;

function TWordDrawing.HasPicture: Boolean;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := False;
  L := Element.FindAll(['wp:inline', 'wp:anchor']);
  for I := 0 to High(L) do
    if ChildOf(ChildOf(L[I].Find('a:graphic'), 'a:graphicData'),
      'pic:pic') <> nil then
      Result := True;
end;

function TWordDrawing.Image: TWordImage;
var
  L: TWordNodes;
  N: TWordNode;
  I: Integer;
begin
  L := Element.Descendants('pic:blipFill');
  for I := 0 to High(L) do
  begin
    N := L[I].Find('a:blip');
    if (N <> nil) and N.Has('r:embed') then
      Exit(Part.Relations.ById(N.Get('r:embed')).Part.Image);
  end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('drawing does not contain a picture');
end;

{ ---- page breaks ---- }

function IsContent(Node: TWordNode): Boolean;
begin
  case Node.Tag of
    'w:br', 'w:cr', 'w:drawing', 'w:noBreakHyphen', 'w:ptab', 'w:t',
    'w:tab':
      Result := True;
  else
    Result := False;
  end;
end;

procedure Gather(Run: TWordNode; var List: TWordNodes);
var
  L: TWordNodes;
  I: Integer;
begin
  L := Run.FindAll('w:lastRenderedPageBreak');
  for I := 0 to High(L) do
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := L[I];
  end;
end;

{ those of a paragraph }
function BreaksIn(Paragraph: TWordNode): TWordNodes;
var
  L, Inner: TWordNodes;
  I, J: Integer;
begin
  Result := nil;
  L := Paragraph.FindAll(['w:r', 'w:hyperlink']);
  for I := 0 to High(L) do
    if L[I].Tag = 'w:r' then
      Gather(L[I], Result)
    else
    begin
      Inner := L[I].FindAll('w:r');
      for J := 0 to High(Inner) do
        Gather(Inner[J], Result);
    end;
end;

function TWordPageBreak.InHyperlink: Boolean;
begin
  Result := (Element.Parent.Parent <> nil) and
    (Element.Parent.Parent.Tag = 'w:hyperlink');
end;

{ a copy of the paragraph, and the mark in it }
function TWordPageBreak.Copied(out Mark: TWordNode): TWordNode;
var
  P: TWordNode;
  L: TWordNodes;
begin
  P := Element.Ancestor('w:p');
  L := BreaksIn(P);
  if (L = nil) or (L[0] <> Element) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'only defined on first rendered page-break in paragraph');
  Result := P.Clone;
  Mark := BreaksIn(Result)[0];
end;

{ takes away all that stands before the node, except those with a name }
procedure DropBefore(Node: TWordNode; const Keep: string);
var
  N, Next: TWordNode;
begin
  N := Node.PreviousElement;
  while N <> nil do
  begin
    Next := N.PreviousElement;
    if N.Tag <> Keep then
      Node.Parent.Remove(N);
    N := Next;
  end;
end;

procedure DropAfter(Node: TWordNode);
begin
  while Node.NextElement <> nil do
    Node.Parent.Remove(Node.NextElement);
end;

{ is there a mark in the run with no content before it, or after it? }
function AtTheEdge(Run: TWordNode; Before: Boolean): Boolean;
var
  L: TWordNodes;
  N: TWordNode;
  I: Integer;
begin
  Result := False;
  if Run = nil then
    Exit;
  L := Run.FindAll('w:lastRenderedPageBreak');
  for I := 0 to High(L) do
  begin
    N := L[I];
    repeat
      if Before then
        N := N.PreviousElement
      else
        N := N.NextElement;
    until (N = nil) or IsContent(N);
    if N = nil then
      Exit(True);
  end;
end;

function TWordPageBreak.PrecedingFragment: TWordParagraph;
var
  P, Mark: TWordNode;
begin
  if not InHyperlink and AtTheEdge(Element.Ancestor('w:p').Find('w:r'),
    True) then
    Exit(nil);
  P := Copied(Mark);
  if InHyperlink then
    { the whole hyperlink belongs to the page before }
    DropAfter(Mark.Parent.Parent)
  else
  begin
    DropAfter(Mark.Parent);
    DropAfter(Mark);
  end;
  Mark.Parent.Remove(Mark);
  Result := ParagraphFor(P);
end;

function TWordPageBreak.FollowingFragment: TWordParagraph;
var
  P, Mark, Link: TWordNode;
  L: TWordNodes;
begin
  if not InHyperlink then
  begin
    L := Element.Ancestor('w:p').FindAll('w:r');
    if AtTheEdge(L[High(L)], False) then
      Exit(nil);
  end;
  P := Copied(Mark);
  if InHyperlink then
  begin
    Link := Mark.Parent.Parent;
    DropBefore(Link, 'w:pPr');
    Link.Parent.Remove(Link);
  end
  else
  begin
    DropBefore(Mark.Parent, 'w:pPr');
    DropBefore(Mark, 'w:rPr');
    Mark.Parent.Remove(Mark);
  end;
  Result := ParagraphFor(P);
end;

{ ---- runs ---- }

function TextOfItem(Node: TWordNode): string;
begin
  Result := '';
  case Node.Tag of
    'w:t': Result := Node.Text;
    'w:tab', 'w:ptab': Result := #9;
    'w:cr': Result := #10;
    'w:noBreakHyphen': Result := '-';
    'w:br':
      if Node.Get('w:type', 'textWrapping') = 'textWrapping' then
        Result := #10;
  end;
end;

function TextOfRun(Node: TWordNode): string;
var
  N: TWordNode;
begin
  Result := '';
  N := Node.FirstElement;
  while N <> nil do
  begin
    Result := Result + TextOfItem(N);
    N := N.NextElement;
  end;
end;

{ of the runs in a paragraph or hyperlink, and in hyperlinks in it }
function TextOfRuns(Node: TWordNode): string;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := '';
  L := Node.FindAll(['w:r', 'w:hyperlink']);
  for I := 0 to High(L) do
    if L[I].Tag = 'w:r' then
      Result := Result + TextOfRun(L[I])
    else if Node.Tag = 'w:p' then
      Result := Result + TextOfRuns(L[I]);
end;

procedure TWordRun.AddText(const S: string);
var
  N: TWordNode;
begin
  N := Element.Tree.NewNode('w:t');
  N.Text := S;
  Element.Append(N);
  if PyStr.Strip(S) <> S then
    N.Put('xml:space', 'preserve');
end;

function TWordRun.GetText: string;
begin
  Result := TextOfRun(Element);
end;

procedure TWordRun.SetText(const Value: string);
var
  I, Start: Integer;
begin
  Clear;
  Start := 1;
  for I := 1 to Length(Value) + 1 do
    if (I > Length(Value)) or (Value[I] in [#9, #10, #13]) then
    begin
      if I > Start then
        AddText(System.Copy(Value, Start, I - Start));
      Start := I + 1;
      if I > Length(Value) then
        Break;
      if Value[I] = #9 then
        AddTab
      else
        AddBreak;
    end;
end;

procedure TWordRun.AddTab;
begin
  Element.Add('w:tab');
end;

procedure TWordRun.AddBreak(Kind: TWordBreak);
var
  N: TWordNode;
begin
  N := Element.Add('w:br');
  case Kind of
    bkPage: N.Put('w:type', 'page');
    bkColumn: N.Put('w:type', 'column');
    bkLineClearLeft: N.Put('w:clear', 'left');
    bkLineClearRight: N.Put('w:clear', 'right');
    bkLineClearAll: N.Put('w:clear', 'all');
  end;
end;

procedure TWordRun.Clear;
begin
  Element.ClearExcept('w:rPr');
end;

function TWordRun.ContainsPageBreak: Boolean;
begin
  Result := Element.Find('w:lastRenderedPageBreak') <> nil;
end;

function TWordRun.Items: TWordRunItems;
var
  N: TWordNode;
  K: Integer;
  InText: Boolean;
begin
  Result := nil;
  InText := False;
  N := Element.FirstElement;
  while N <> nil do
  begin
    if IsContent(N) or (N.Tag = 'w:lastRenderedPageBreak') then
    begin
      K := Length(Result);
      if (N.Tag = 'w:drawing') or (N.Tag = 'w:lastRenderedPageBreak') then
      begin
        SetLength(Result, K + 1);
        if N.Tag = 'w:drawing' then
          Result[K].Drawing := TWordDrawing(N.Proxy(TWordDrawing))
        else
          Result[K].PageBreak := TWordPageBreak(N.Proxy(TWordPageBreak));
        InText := False;
      end
      else
      begin
        { texts that follow each other are one }
        if InText then
          Dec(K)
        else
          SetLength(Result, K + 1);
        Result[K].Text := Result[K].Text + TextOfItem(N);
        InText := True;
      end;
    end;
    N := N.NextElement;
  end;
end;

procedure TWordRun.MarkCommentRange(Last: TWordRun; CommentId: Integer);
var
  N, R: TWordNode;
begin
  N := Element.Tree.NewNode('w:commentRangeStart');
  N.Put('w:id', IntToStr(CommentId));
  Element.AddBefore(N);
  R := Element.Tree.NewNode('w:r');
  R.Add('w:rPr').Add('w:rStyle').Put('w:val', 'CommentReference');
  R.Add('w:commentReference').Put('w:id', IntToStr(CommentId));
  Last.Element.AddAfter(R);
  N := Element.Tree.NewNode('w:commentRangeEnd');
  N.Put('w:id', IntToStr(CommentId));
  Last.Element.AddAfter(N);
end;

function TWordRun.GetFont: TWordFont;
begin
  Result := TWordFont(Element.Proxy(TWordFont));
end;

function TWordRun.GetBold: TWordFlag;
begin
  Result := Font.Bold;
end;

procedure TWordRun.SetBold(Value: TWordFlag);
begin
  Font.Bold := Value;
end;

function TWordRun.GetItalic: TWordFlag;
begin
  Result := Font.Italic;
end;

procedure TWordRun.SetItalic(Value: TWordFlag);
begin
  Font.Italic := Value;
end;

function TWordRun.GetUnderline: TWordUnderline;
begin
  Result := Font.Underline;
end;

procedure TWordRun.SetUnderline(Value: TWordUnderline);
begin
  Font.Underline := Value;
end;

function TWordRun.GetStyle: TWordStyle;
begin
  Result := Document.Styles.ById(ValueOf(Element.Find('w:rPr'),
    'w:rStyle'), skCharacter);
end;

procedure TWordRun.SetStyle(Value: TWordStyle);
var
  Id: string;
begin
  Id := Document.Styles.IdOf(Value, skCharacter);
  SetValueOf(LooksOf(Element, 'w:rPr'), 'w:rStyle', ORDER_RUN, Id);
end;

function TWordRun.GetStyleName: string;
begin
  Result := NameOfStyle(Style);
end;

procedure TWordRun.SetStyleName(const Value: string);
begin
  SetStyle(StyleNamed(Document, Value));
end;

{ next_id: one more than the highest attribute id in the part }
function NextShapeId(Root: TWordNode): Integer;
var
  L: TWordNodes;
  I, V: Integer;
  S: string;
begin
  Result := 0;
  L := Root.Descendants('');
  for I := -1 to High(L) do
  begin
    if I < 0 then
      S := Root.Get('id')
    else
      S := L[I].Get('id');
    if S = '' then
      Continue;
    V := DigitsAt(S, 1, Length(S));
    if V > Result then
      Result := V;
  end;
  Inc(Result);
end;

function TWordRun.AddImage(const Image: TWordImage; Width, Height: Int64):
  TWordInlineShape;
var
  Id, Shape, Size, Content: string;
  W, H: Int64;
  Factor: Double;
  N: TWordNode;
begin
  Id := Part.Relations.RelateTo(REL_IMAGE,
    Part.Package.PartForImage(Image));
  W := WordImages.NaturalWidth(Image);
  H := WordImages.NaturalHeight(Image);
  if (Width <> 0) and (Height = 0) then
  begin
    Factor := Width / W;
    Factor := H * Factor;
    Height := Round(Factor);
  end
  else if (Height <> 0) and (Width = 0) then
  begin
    Factor := Height / H;
    Factor := W * Factor;
    Width := Round(Factor);
  end
  else if Width = 0 then
  begin
    Width := W;
    Height := H;
  end;
  NeedsRange(Width, 0, LARGEST);
  NeedsRange(Height, 0, LARGEST);
  Shape := IntToStr(NextShapeId(Element.Tree.Root));
  Size := ' cx="' + IntToStr(Width) + '" cy="' + IntToStr(Height) + '"/>';
  Content := '<wp:inline ' +
    WordXml.Declarations(['wp', 'a', 'pic', 'r']) + '><wp:extent' + Size +
    '<wp:docPr id="' + Shape + '" name="Picture ' + Shape + '"/>' +
    '<wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/>' +
    '</wp:cNvGraphicFramePr><a:graphic><a:graphicData uri="' +
    WordXml.NamespaceOf('pic') + '"><pic:pic><pic:nvPicPr>' +
    '<pic:cNvPr id="0" name="' + WordXml.EscapeAttribute(Image.FileName) +
    '"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="' +
    Id + '"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>' +
    '<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext' + Size +
    '</a:xfrm><a:prstGeom prst="rect"/></pic:spPr></pic:pic>' +
    '</a:graphicData></a:graphic></wp:inline>';
  N := Element.Tree.Parse(Content);
  Element.Add('w:drawing').Append(N);
  Result := TWordInlineShape(N.Proxy(TWordInlineShape));
end;

function TWordRun.AddPicture(const FileName: string; Width,
  Height: Int64): TWordInlineShape;
begin
  Result := AddImage(WordImages.LoadImage(FileName), Width, Height);
end;

function TWordRun.AddPictureData(const Data: RawByteString; Width,
  Height: Int64): TWordInlineShape;
begin
  Result := AddImage(WordImages.ReadImage(Data), Width, Height);
end;

{ ---- hyperlinks ---- }

function TWordHyperlink.Address: string;
var
  Id: string;
begin
  Result := '';
  Id := Element.Get('r:id');
  if Id <> '' then
  begin
    { which complains about one that is not there }
    Part.Relations.ById(Id);
    Result := Part.Relations.Target(Part.Relations.IndexOf(Id));
  end;
end;

function TWordHyperlink.Fragment: string;
begin
  Result := Element.Get('w:anchor');
end;

function TWordHyperlink.Url: string;
begin
  Result := Address;
  if (Result <> '') and (Fragment <> '') then
    Result := Result + '#' + Fragment;
end;

function TWordHyperlink.Text: string;
begin
  Result := TextOfRuns(Element);
end;

function TWordHyperlink.Runs: TWordRuns;
begin
  Result := RunsFor(Element);
end;

function TWordHyperlink.ContainsPageBreak: Boolean;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := False;
  L := Element.FindAll('w:r');
  for I := 0 to High(L) do
    if L[I].Find('w:lastRenderedPageBreak') <> nil then
      Result := True;
end;

{ ---- paragraphs ---- }

function TWordParagraph.AddRun(const AText, AStyle: string): TWordRun;
begin
  Result := RunFor(Element.Add('w:r'));
  if AText <> '' then
    Result.Text := AText;
  if AStyle <> '' then
    Result.StyleName := AStyle;
end;

function TWordParagraph.InsertParagraphBefore(const AText,
  AStyle: string): TWordParagraph;
var
  N: TWordNode;
begin
  N := Element.Tree.NewNode('w:p');
  Element.AddBefore(N);
  Result := ParagraphFor(N);
  if AText <> '' then
    Result.AddRun(AText);
  if AStyle <> '' then
    Result.StyleName := AStyle;
end;

procedure TWordParagraph.Clear;
begin
  Element.ClearExcept('w:pPr');
end;

function TWordParagraph.Runs: TWordRuns;
begin
  Result := RunsFor(Element);
end;

function TWordParagraph.Hyperlinks: TWordHyperlinks;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Element.FindAll('w:hyperlink');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TWordHyperlink(L[I].Proxy(TWordHyperlink));
end;

function TWordParagraph.Items: TWordObjects;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Element.FindAll(['w:r', 'w:hyperlink']);
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    if L[I].Tag = 'w:r' then
      Result[I] := RunFor(L[I])
    else
      Result[I] := TWordHyperlink(L[I].Proxy(TWordHyperlink));
end;

function TWordParagraph.ContainsPageBreak: Boolean;
begin
  Result := BreaksIn(Element) <> nil;
end;

function TWordParagraph.PageBreaks: TWordPageBreaks;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := BreaksIn(Element);
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TWordPageBreak(L[I].Proxy(TWordPageBreak));
end;

function TWordParagraph.GetText: string;
begin
  Result := TextOfRuns(Element);
end;

procedure TWordParagraph.SetText(const Value: string);
begin
  Clear;
  AddRun(Value);
end;

function TWordParagraph.GetFormat: TWordParagraphFormat;
begin
  Result := TWordParagraphFormat(Element.Proxy(TWordParagraphFormat));
end;

function TWordParagraph.GetAlignment: TWordAlignment;
begin
  Result := Format.Alignment;
end;

procedure TWordParagraph.SetAlignment(Value: TWordAlignment);
begin
  Format.Alignment := Value;
end;

function TWordParagraph.GetStyle: TWordStyle;
begin
  Result := Document.Styles.ById(ValueOf(Element.Find('w:pPr'),
    'w:pStyle'), skParagraph);
end;

procedure TWordParagraph.SetStyleId(const Id: string);
begin
  SetValueOf(LooksOf(Element, 'w:pPr'), 'w:pStyle', ORDER_PARAGRAPH, Id);
end;

procedure TWordParagraph.SetStyle(Value: TWordStyle);
begin
  SetStyleId(Document.Styles.IdOf(Value, skParagraph));
end;

function TWordParagraph.GetStyleName: string;
begin
  Result := NameOfStyle(Style);
end;

procedure TWordParagraph.SetStyleName(const Value: string);
begin
  SetStyle(StyleNamed(Document, Value));
end;

{ ---- containers ---- }

function TWordContainer.Box: TWordNode;
begin
  Result := Element;
end;

function TWordContainer.After: string;
begin
  Result := '';
end;

function TWordContainer.AddParagraph(const AText, AStyle: string):
  TWordParagraph;
begin
  Result := ParagraphFor(Box.Add('w:p', After));
  if AText <> '' then
    Result.AddRun(AText);
  if AStyle <> '' then
    Result.StyleName := AStyle;
end;

function TWordContainer.JoinedText: string;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := '';
  L := Box.FindAll('w:p');
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + TextOfRuns(L[I]);
  end;
end;

{ CT_TblWidth.width }
procedure SetCellWidth(Cell: TWordNode; Width: Int64);
var
  N: TWordNode;
begin
  N := LooksOf(Cell, 'w:tcPr').GetOrAdd('w:tcW', ORDER_CELL);
  N.Put('w:type', 'dxa');
  Width := InTwips(Width);
  NeedsRange(Width, Low(LongInt), High(LongInt));
  N.Put('w:w', IntToStr(Width));
end;

function NewCell(Row: TWordNode): TWordNode;
begin
  Result := Row.Add('w:tc');
  Result.Add('w:p');
end;

function TWordContainer.NewTable(RowCount, ColumnCount: Integer;
  TotalWidth: Int64): TWordTable;
var
  T, N, R: TWordNode;
  I, J: Integer;
  Each: Int64;
begin
  Each := 0;
  if ColumnCount > 0 then
  begin
    { rounded down, also below 0 }
    Each := TotalWidth div ColumnCount;
    if (TotalWidth < 0) and (TotalWidth mod ColumnCount <> 0) then
      Dec(Each);
  end;
  T := Box.Tree.NewNode('w:tbl');
  R := T.Add('w:tblPr');
  N := R.Add('w:tblW');
  N.Put('w:type', 'auto');
  N.Put('w:w', '0');
  N := R.Add('w:tblLook');
  N.Put('w:firstColumn', '1');
  N.Put('w:firstRow', '1');
  N.Put('w:lastColumn', '0');
  N.Put('w:lastRow', '0');
  N.Put('w:noHBand', '0');
  N.Put('w:noVBand', '1');
  N.Put('w:val', '04A0');
  N := T.Add('w:tblGrid');
  for J := 1 to ColumnCount do
    N.Add('w:gridCol').Put('w:w', IntToStr(InTwips(Each)));
  for I := 1 to RowCount do
  begin
    R := T.Add('w:tr');
    for J := 1 to ColumnCount do
    begin
      N := LooksOf(NewCell(R), 'w:tcPr').Add('w:tcW');
      N.Put('w:type', 'dxa');
      N.Put('w:w', IntToStr(InTwips(Each)));
    end;
  end;
  Box.InsertInOrder(T, After);
  Result := TableFor(T);
end;

function TWordContainer.Paragraphs: TWordParagraphs;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Box.FindAll('w:p');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := ParagraphFor(L[I]);
end;

function TWordContainer.Tables: TWordTables;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Box.FindAll('w:tbl');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TableFor(L[I]);
end;

function TWordContainer.Items: TWordObjects;
begin
  Result := BlocksFor(Box.FindAll(['w:p', 'w:tbl']));
end;

function TWordBody.After: string;
begin
  Result := 'w:sectPr';
end;

function TWordBody.AddTable(RowCount, ColumnCount: Integer;
  TotalWidth: Int64): TWordTable;
begin
  Result := NewTable(RowCount, ColumnCount, TotalWidth);
end;

procedure TWordBody.Clear;
begin
  Element.ClearExcept('w:sectPr');
end;

{ ---- the grid of a table ---- }

function NumberOf(Node: TWordNode; const Tag: string; Default: Integer):
  Integer;
var
  N: TWordNode;
begin
  Result := Default;
  N := ChildOf(Node, Tag);
  if N <> nil then
    Result := NumberIn(Needed(N, 'w:val'));
end;

function SpanOf(Cell: TWordNode): Integer;
begin
  Result := NumberOf(Cell.Find('w:tcPr'), 'w:gridSpan', 1);
end;

procedure SetSpan(Cell: TWordNode; Value: Integer);
var
  N: TWordNode;
begin
  N := LooksOf(Cell, 'w:tcPr');
  N.RemoveAll('w:gridSpan');
  if Value > 1 then
    N.Add('w:gridSpan', ORDER_CELL).Put('w:val', IntToStr(Value));
end;

{ '', restart or continue }
function MergeOf(Cell: TWordNode): string;
var
  N: TWordNode;
begin
  Result := '';
  N := ChildOf(Cell.Find('w:tcPr'), 'w:vMerge');
  if N <> nil then
    Result := N.Get('w:val', 'continue');
end;

procedure SetMerge(Cell: TWordNode; const Value: string);
var
  N: TWordNode;
begin
  N := LooksOf(Cell, 'w:tcPr');
  N.RemoveAll('w:vMerge');
  if Value = '' then
    Exit;
  N := N.Add('w:vMerge', ORDER_CELL);
  if Value <> 'continue' then
    N.Put('w:val', Value);
end;

{ the column in which it begins }
function OffsetOf(Cell: TWordNode): Integer;
var
  N: TWordNode;
begin
  Result := NumberOf(Cell.Ancestor('w:tr').Find('w:trPr'), 'w:gridBefore',
    0);
  N := Cell.PreviousElement('w:tc');
  while N <> nil do
  begin
    Inc(Result, SpanOf(N));
    N := N.PreviousElement('w:tc');
  end;
end;

{ tc_at_grid_offset }
function CellAt(Row: TWordNode; Offset: Integer): TWordNode;
var
  Left: Integer;
begin
  Left := Offset - NumberOf(Row.Find('w:trPr'), 'w:gridBefore', 0);
  Result := Row.Find('w:tc');
  while (Result <> nil) and (Left >= 0) do
  begin
    if Left = 0 then
      Exit;
    Dec(Left, SpanOf(Result));
    Result := Result.NextElement('w:tc');
  end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('no `tc` element at grid_offset=' +
    IntToStr(Offset));
end;

function CellAbove(Cell: TWordNode): TWordNode;
var
  R: TWordNode;
begin
  R := Cell.Ancestor('w:tr').PreviousElement('w:tr');
  if R = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('no tr above topmost tr in w:tbl');
  Result := CellAt(R, OffsetOf(Cell));
end;

{ nil in the last row }
function CellBelow(Cell: TWordNode): TWordNode;
begin
  Result := Cell.Ancestor('w:tr').NextElement('w:tr');
  if Result <> nil then
    Result := CellAt(Result, OffsetOf(Cell));
end;

{ the number among its sisters }
function IndexOf(Node: TWordNode): Integer;
var
  N: TWordNode;
begin
  Result := 0;
  N := Node.PreviousElement(Node.Tag);
  while N <> nil do
  begin
    Inc(Result);
    N := N.PreviousElement(Node.Tag);
  end;
end;

type
  TCellBox = record
    Top, Left, Bottom, Right: Integer;
  end;

function BoxOf(Cell: TWordNode): TCellBox;
var
  N, Next: TWordNode;
begin
  Result.Left := OffsetOf(Cell);
  Result.Right := Result.Left + SpanOf(Cell);
  N := Cell;
  while MergeOf(N) = 'continue' do
    N := CellAbove(N);
  Result.Top := IndexOf(N.Ancestor('w:tr'));
  N := Cell;
  while MergeOf(N) <> '' do
  begin
    Next := CellBelow(N);
    if (Next = nil) or (MergeOf(Next) <> 'continue') then
      Break;
    N := Next;
  end;
  Result.Bottom := IndexOf(N.Ancestor('w:tr')) + 1;
end;

function IsEmptyParagraph(Node: TWordNode): Boolean;
begin
  Result := (Node.Tag = 'w:p') and (Node.Find('w:r') = nil);
end;

procedure MoveContent(Cell, Target: TWordNode);
var
  L, Old: TWordNodes;
  I: Integer;
begin
  if Cell = Target then
    Exit;
  L := Cell.FindAll(['w:p', 'w:tbl', 'w:sdt']);
  if (Length(L) = 1) and IsEmptyParagraph(L[0]) then
    Exit;
  Old := Target.FindAll(['w:p', 'w:tbl', 'w:sdt']);
  if Old = nil then
    WrongIndex;
  if IsEmptyParagraph(Old[High(Old)]) then
    Target.Remove(Old[High(Old)]);
  for I := 0 to High(L) do
    Target.Append(L[I]);
  Cell.Add('w:p');
end;

function WidthOfCell(Cell: TWordNode): Int64;
var
  N: TWordNode;
begin
  Result := WORD_NONE;
  N := ChildOf(Cell.Find('w:tcPr'), 'w:tcW');
  if (N <> nil) and (Needed(N, 'w:type') = 'dxa') then
    Result := NumberIn(Needed(N, 'w:w')) * 635;
end;

procedure SwallowNext(Cell: TWordNode; ColumnCount: Integer;
  Target: TWordNode);
var
  Next: TWordNode;
  A, B: Int64;
begin
  Next := Cell.NextElement('w:tc');
  if Next = nil then
    { DOWNPORT: raise -> error code }
    raise EWordSpanError.Create('not enough grid columns');
  if SpanOf(Cell) + SpanOf(Next) > ColumnCount then
    { DOWNPORT: raise -> error code }
    raise EWordSpanError.Create('span is not rectangular');
  MoveContent(Next, Target);
  A := WidthOfCell(Cell);
  B := WidthOfCell(Next);
  if (A <> WORD_NONE) and (B <> WORD_NONE) and (A <> 0) and (B <> 0) then
    SetCellWidth(Cell, A + B);
  SetSpan(Cell, SpanOf(Cell) + SpanOf(Next));
  Next.Parent.Remove(Next);
end;

procedure GrowTo(Cell: TWordNode; ColumnCount, RowCount: Integer;
  Target: TWordNode);
var
  Value: string;
begin
  if Cell <> Target then
    Value := 'continue'
  else if RowCount = 1 then
    Value := ''
  else
    Value := 'restart';
  MoveContent(Cell, Target);
  while SpanOf(Cell) < ColumnCount do
    SwallowNext(Cell, ColumnCount, Target);
  SetMerge(Cell, Value);
  if RowCount > 1 then
    GrowTo(CellBelow(Cell), ColumnCount, RowCount - 1, Target);
end;

{ ---- cells ---- }

function TWordCell.AddTable(RowCount, ColumnCount: Integer): TWordTable;
var
  W: Int64;
begin
  W := Width;
  if W = WORD_NONE then
    W := Inches(1);
  Result := NewTable(RowCount, ColumnCount, W);
  AddParagraph;
end;

function TWordCell.GridSpan: Integer;
begin
  Result := SpanOf(Element);
end;

function Smaller(A, B: Integer): Integer;
begin
  Result := A;
  if B < A then
    Result := B;
end;

function Larger(A, B: Integer): Integer;
begin
  Result := A;
  if B > A then
    Result := B;
end;

function TWordCell.Merge(Other: TWordCell): TWordCell;
var
  A, B: TCellBox;
  N: TWordNode;
  Top, Left: Integer;
begin
  A := BoxOf(Element);
  B := BoxOf(Other.Element);
  { the shape of an L upside down, or of a T }
  if (A.Top = B.Top) and (A.Bottom <> B.Bottom) or
    (A.Left = B.Left) and (A.Right <> B.Right) or
    (A.Top < B.Top) and (A.Bottom > B.Bottom) or
    (B.Top < A.Top) and (B.Bottom > A.Bottom) or
    (A.Left < B.Left) and (A.Right > B.Right) or
    (B.Left < A.Left) and (B.Right > A.Right) then
    { DOWNPORT: raise -> error code }
    raise EWordSpanError.Create('requested span not rectangular');
  Top := Smaller(A.Top, B.Top);
  Left := Smaller(A.Left, B.Left);
  N := CellAt(Element.Ancestor('w:tbl').FindAll('w:tr')[Top], Left);
  GrowTo(N, Larger(A.Right, B.Right) - Left,
    Larger(A.Bottom, B.Bottom) - Top, N);
  Result := CellFor(N);
end;

function TWordCell.GetText: string;
begin
  Result := JoinedText;
end;

procedure TWordCell.SetText(const Value: string);
begin
  Element.ClearExcept('w:tcPr');
  RunFor(Element.Add('w:p').Add('w:r')).Text := Value;
end;

function TWordCell.GetAlignment: TWordCellAlignment;
var
  S: string;
begin
  Result := caInherit;
  S := ValueOf(Element.Find('w:tcPr'), 'w:vAlign');
  if S <> '' then
    Result := TWordCellAlignment(PlaceOf(S, NAME_CELL, 1,
      'WD_CELL_VERTICAL_ALIGNMENT'));
end;

procedure TWordCell.SetAlignment(Value: TWordCellAlignment);
begin
  SetValueOf(LooksOf(Element, 'w:tcPr'), 'w:vAlign', ORDER_CELL,
    NAME_CELL[Value]);
end;

function TWordCell.GetWidth: Int64;
begin
  Result := WidthOfCell(Element);
end;

procedure TWordCell.SetWidth(Value: Int64);
begin
  SetCellWidth(Element, Value);
end;

{ ---- rows ---- }

function TWordRow.Cells: TWordCells;
var
  L: TWordNodes;
  N: TWordNode;
  I, J, K: Integer;
begin
  Result := nil;
  L := Element.FindAll('w:tc');
  for I := 0 to High(L) do
  begin
    N := L[I];
    { a joined cell stands for the one where it begins }
    while MergeOf(N) = 'continue' do
      N := CellAbove(N);
    for J := 1 to SpanOf(N) do
    begin
      K := Length(Result);
      SetLength(Result, K + 1);
      Result[K] := CellFor(N);
    end;
  end;
end;

function TWordRow.Table: TWordTable;
begin
  Result := TableFor(Element.Ancestor('w:tbl'));
end;

function TWordRow.Index: Integer;
begin
  Result := IndexOf(Element);
end;

function TWordRow.GridColumnsBefore: Integer;
begin
  Result := NumberOf(Element.Find('w:trPr'), 'w:gridBefore', 0);
end;

function TWordRow.GridColumnsAfter: Integer;
begin
  Result := NumberOf(Element.Find('w:trPr'), 'w:gridAfter', 0);
end;

{ w:trHeight, and w:trPr if it is not there }
function HeightNode(Row: TWordNode; Make: Boolean): TWordNode;
var
  N, First: TWordNode;
begin
  N := Row.Find('w:trPr');
  if N = nil then
  begin
    N := Row.Tree.NewNode('w:trPr');
    First := Row.Find('w:tblPrEx');
    if First <> nil then
      First.AddAfter(N)
    else
      Row.InsertFirst(N);
  end;
  if Make then
    Result := N.GetOrAdd('w:trHeight', ORDER_ROW)
  else
    Result := N.Find('w:trHeight');
end;

function TWordRow.GetHeight: Int64;
begin
  Result := MeasureOf(ChildOf(Element.Find('w:trPr'), 'w:trHeight'),
    'w:val', False);
end;

procedure TWordRow.SetHeight(Value: Int64);
var
  N: TWordNode;
begin
  N := HeightNode(Element, Value <> WORD_NONE);
  if N <> nil then
    SetMeasureOf(N, 'w:val', Value, False);
end;

function TWordRow.GetRule: TWordHeightRule;
var
  N: TWordNode;
begin
  Result := hrInherit;
  N := ChildOf(Element.Find('w:trPr'), 'w:trHeight');
  if (N <> nil) and N.Has('w:hRule') then
    Result := TWordHeightRule(PlaceOf(N.Get('w:hRule'), NAME_HEIGHT, 1,
      'WD_ROW_HEIGHT_RULE'));
end;

procedure TWordRow.SetRule(Value: TWordHeightRule);
var
  N: TWordNode;
begin
  N := HeightNode(Element, Value <> hrInherit);
  if N = nil then
    Exit;
  if Value = hrInherit then
    N.Drop('w:hRule')
  else
    N.Put('w:hRule', NAME_HEIGHT[Value]);
end;

{ ---- columns ---- }

function TWordColumn.Table: TWordTable;
begin
  Result := TableFor(Element.Ancestor('w:tbl'));
end;

function TWordColumn.Index: Integer;
begin
  Result := IndexOf(Element);
end;

function TWordColumn.Cells: TWordCells;
begin
  Result := Table.ColumnCells(Index);
end;

function TWordColumn.GetWidth: Int64;
begin
  Result := MeasureOf(Element, 'w:w', False);
end;

procedure TWordColumn.SetWidth(Value: Int64);
begin
  SetMeasureOf(Element, 'w:w', Value, False);
end;

{ ---- tables ---- }

function TWordTable.Looks: TWordNode;
begin
  Result := NeededChild(Element, 'w:tblPr');
end;

function TWordTable.Grid: TWordNodes;
begin
  Result := NeededChild(Element, 'w:tblGrid').FindAll('w:gridCol');
end;

function TWordTable.AddRow: TWordRow;
var
  R, C: TWordNode;
  L: TWordNodes;
  I: Integer;
  W: Int64;
begin
  R := Element.Add('w:tr');
  L := Grid;
  for I := 0 to High(L) do
  begin
    C := NewCell(R);
    W := MeasureOf(L[I], 'w:w', False);
    if W <> WORD_NONE then
      SetCellWidth(C, W);
  end;
  Result := TWordRow(R.Proxy(TWordRow));
end;

function TWordTable.AddColumn(Width: Int64): TWordColumn;
var
  N: TWordNode;
  L: TWordNodes;
  I: Integer;
begin
  N := NeededChild(Element, 'w:tblGrid').Add('w:gridCol',
    'w:gridCol w:tblGridChange');
  SetMeasureOf(N, 'w:w', Width, False);
  L := Element.FindAll('w:tr');
  for I := 0 to High(L) do
    SetCellWidth(NewCell(L[I]), Width);
  Result := TWordColumn(N.Proxy(TWordColumn));
end;

{ for each place in the grid the cell that covers it }
function TWordTable.AllCells: TWordNodes;
var
  L: TWordNodes;
  I, J, N, Wide: Integer;
  IsContinued: Boolean;
begin
  Result := nil;
  Wide := Length(Grid);
  N := 0;
  L := Element.Descendants('w:tc');
  for I := 0 to High(L) do
  begin
    { not those of a table in a cell }
    if L[I].Ancestor('w:tbl') <> Element then
      Continue;
    IsContinued := MergeOf(L[I]) = 'continue';
    for J := 1 to SpanOf(L[I]) do
    begin
      if N = Length(Result) then
        SetLength(Result, 2 * N + 16);
      if not IsContinued then
        Result[N] := L[I]
      else
      begin
        if (N < Wide) or (Wide = 0) then
          WrongIndex;
        Result[N] := Result[N - Wide];
      end;
      Inc(N);
    end;
  end;
  SetLength(Result, N);
end;

function TWordTable.Cell(Row, Column: Integer): TWordCell;
var
  L: TWordNodes;
  At: Int64;
begin
  L := AllCells;
  At := Column + Int64(Row) * Length(Grid);
  if (Row < 0) or (Column < 0) or (At > High(L)) then
    WrongIndex;
  Result := CellFor(L[At]);
end;

function TWordTable.RowCells(Row: Integer): TWordCells;
var
  L: TWordNodes;
  I, Wide: Integer;
begin
  Result := nil;
  L := AllCells;
  Wide := Length(Grid);
  if Row < 0 then
    WrongIndex;
  for I := Row * Wide to (Row + 1) * Wide - 1 do
    if I <= High(L) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := CellFor(L[I]);
    end;
end;

function TWordTable.ColumnCells(Column: Integer): TWordCells;
var
  L: TWordNodes;
  I, Wide: Integer;
begin
  Result := nil;
  L := AllCells;
  Wide := Length(Grid);
  if (Wide = 0) or (Column < 0) then
    WrongIndex;
  I := Column;
  while I <= High(L) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := CellFor(L[I]);
    Inc(I, Wide);
  end;
end;

function TWordTable.Rows: TWordRows;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Element.FindAll('w:tr');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TWordRow(L[I].Proxy(TWordRow));
end;

function TWordTable.Columns: TWordColumns;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Grid;
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TWordColumn(L[I].Proxy(TWordColumn));
end;

function TWordTable.GetAlignment: TWordAlignment;
begin
  Result := AlignmentIn(Looks);
end;

procedure TWordTable.SetAlignment(Value: TWordAlignment);
var
  N: TWordNode;
begin
  N := Looks;
  N.RemoveAll('w:jc');
  SetValueOf(N, 'w:jc', ORDER_TABLE, NAME_ALIGNMENT[Value]);
end;

function TWordTable.GetAutoFit: Boolean;
var
  N: TWordNode;
begin
  N := Looks.Find('w:tblLayout');
  Result := (N = nil) or (N.Get('w:type') <> 'fixed');
end;

procedure TWordTable.SetAutoFit(Value: Boolean);
var
  N: TWordNode;
begin
  N := Looks.GetOrAdd('w:tblLayout', ORDER_TABLE);
  if Value then
    N.Put('w:type', 'autofit')
  else
    N.Put('w:type', 'fixed');
end;

function TWordTable.GetDirection: TWordDirection;
begin
  { they are in the same order }
  Result := TWordDirection(FlagOf(Looks, 'w:bidiVisual'));
end;

procedure TWordTable.SetDirection(Value: TWordDirection);
begin
  SetFlagOf(Looks, 'w:bidiVisual', ORDER_TABLE, TWordFlag(Value));
end;

function TWordTable.GetStyle: TWordStyle;
begin
  Result := Document.Styles.ById(ValueOf(Looks, 'w:tblStyle'), skTable);
end;

procedure TWordTable.SetStyle(Value: TWordStyle);
var
  N: TWordNode;
  Id: string;
begin
  Id := Document.Styles.IdOf(Value, skTable);
  N := Looks;
  N.RemoveAll('w:tblStyle');
  SetValueOf(N, 'w:tblStyle', ORDER_TABLE, Id);
end;

function TWordTable.GetStyleName: string;
begin
  Result := NameOfStyle(Style);
end;

procedure TWordTable.SetStyleName(const Value: string);
begin
  SetStyle(StyleNamed(Document, Value));
end;

{ ---- headers and footers ---- }

const
  REFERENCE_TAGS: array[Boolean] of string = ('w:headerReference',
    'w:footerReference');

constructor TWordHeaderFooter.CreateFor(ASection: TWordNode;
  AFooter: Boolean; AKind: TWordHeaderKind);
begin
  Create(ASection);
  FFooter := AFooter;
  FKind := AKind;
end;

function TWordHeaderFooter.Reference: TWordNode;
begin
  Result := Element.Find(REFERENCE_TAGS[FFooter]);
  while (Result <> nil) and
    (Result.Get('w:type') <> NAME_HEADER[FKind]) do
    Result := Result.NextElement(REFERENCE_TAGS[FFooter]);
end;

function TWordHeaderFooter.GetLinked: Boolean;
begin
  Result := Reference = nil;
end;

{ the one of the section before, or nil }
function TWordHeaderFooter.Prior: TWordHeaderFooter;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Element.Root.Descendants('w:sectPr');
  for I := 1 to High(L) do
    if L[I] = Element then
      Result := SectionFor(L[I - 1]).GetHeader(2 * Ord(FKind) +
        Ord(FFooter));
end;

function TWordHeaderFooter.AddDefinition: TWordPart;
var
  N: TWordNode;
  Id: string;
begin
  if FFooter then
  begin
    Result := Part.Package.AddPart('/word/footer', '.xml', TYPE_FOOTER,
      WordPackage.TemplateOf('footer'));
    Id := Part.Relations.RelateTo(REL_FOOTER, Result);
  end
  else
  begin
    Result := Part.Package.AddPart('/word/header', '.xml', TYPE_HEADER,
      WordPackage.TemplateOf('header'));
    Id := Part.Relations.RelateTo(REL_HEADER, Result);
  end;
  N := Element.Add(REFERENCE_TAGS[FFooter], ORDER_SECTION);
  N.Put('w:type', NAME_HEADER[FKind]);
  N.Put('r:id', Id);
end;

function TWordHeaderFooter.Definition: TWordPart;
var
  N: TWordNode;
  Before: TWordHeaderFooter;
begin
  N := Reference;
  if N <> nil then
    Exit(Part.Relations.ById(Needed(N, 'r:id')).Part);
  Before := Prior;
  if Before <> nil then
    Result := Before.Definition
  else
    Result := AddDefinition;
end;

procedure TWordHeaderFooter.SetLinked(Value: Boolean);
var
  N: TWordNode;
  Id: string;
begin
  if Value = GetLinked then
    Exit;
  if not Value then
  begin
    AddDefinition;
    Exit;
  end;
  N := Reference;
  Id := Needed(N, 'r:id');
  Element.Remove(N);
  Part.DropRelation(Id);
end;

function TWordHeaderFooter.Box: TWordNode;
begin
  Result := Definition.Xml.Root;
end;

function TWordHeaderFooter.AddTable(RowCount, ColumnCount: Integer;
  TotalWidth: Int64): TWordTable;
begin
  Result := NewTable(RowCount, ColumnCount, TotalWidth);
end;

{ ---- sections ---- }

const
  PAGE_NAMES: array[0..1] of string = ('w:w', 'w:h');
  MARGIN_NAMES: array[0..6] of string = ('w:top', 'w:right', 'w:bottom',
    'w:left', 'w:header', 'w:footer', 'w:gutter');

destructor TWordSection.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FHeaders) do
    FHeaders[I].Free;
  inherited Destroy;
end;

function TWordSection.GetHeader(Index: Integer): TWordHeaderFooter;
begin
  if FHeaders[Index] = nil then
    FHeaders[Index] := TWordHeaderFooter.CreateFor(Element, Odd(Index),
      TWordHeaderKind(Index div 2));
  Result := FHeaders[Index];
end;

function TWordSection.GetMargin(Index: Integer): Int64;
begin
  Result := MeasureOf(Element.Find('w:pgMar'), MARGIN_NAMES[Index],
    Index in [0, 2]);
end;

procedure TWordSection.SetMargin(Index: Integer; Value: Int64);
begin
  SetMeasureOf(Element.GetOrAdd('w:pgMar', ORDER_SECTION),
    MARGIN_NAMES[Index], Value, Index in [0, 2]);
end;

function TWordSection.GetPage(Index: Integer): Int64;
begin
  Result := MeasureOf(Element.Find('w:pgSz'), PAGE_NAMES[Index], False);
end;

procedure TWordSection.SetPage(Index: Integer; Value: Int64);
begin
  SetMeasureOf(Element.GetOrAdd('w:pgSz', ORDER_SECTION),
    PAGE_NAMES[Index], Value, False);
end;

function TWordSection.GetOrientation: TWordOrientation;
var
  N: TWordNode;
begin
  Result := woPortrait;
  N := Element.Find('w:pgSz');
  if N <> nil then
    Result := TWordOrientation(PlaceOf(N.Get('w:orient', 'portrait'),
      ['portrait', 'landscape'], 0, 'WD_ORIENTATION'));
end;

procedure TWordSection.SetOrientation(Value: TWordOrientation);
var
  N: TWordNode;
begin
  N := Element.GetOrAdd('w:pgSz', ORDER_SECTION);
  if Value = woPortrait then
    N.Drop('w:orient')
  else
    N.Put('w:orient', 'landscape');
end;

function TWordSection.GetStart: TWordSectionStart;
var
  N: TWordNode;
begin
  Result := ssNewPage;
  N := Element.Find('w:type');
  if (N <> nil) and N.Has('w:val') then
    Result := TWordSectionStart(PlaceOf(N.Get('w:val'), NAME_START, 0,
      'WD_SECTION_START'));
end;

procedure TWordSection.SetStart(Value: TWordSectionStart);
begin
  if Value = ssNewPage then
    Element.RemoveAll('w:type')
  else
    SetValueOf(Element, 'w:type', ORDER_SECTION, NAME_START[Value]);
end;

{ on, or not there }
procedure SetSwitch(Node: TWordNode; const Tag, Order: string;
  Value: Boolean);
begin
  if Value then
    SetFlagOf(Node, Tag, Order, wfOn)
  else
    Node.RemoveAll(Tag);
end;

function TWordSection.GetFirst: Boolean;
begin
  Result := FlagOf(Element, 'w:titlePg') = wfOn;
end;

procedure TWordSection.SetFirst(Value: Boolean);
begin
  SetSwitch(Element, 'w:titlePg', ORDER_SECTION, Value);
end;

{ the paragraph that ends the section, or the section itself at the end }
function EndOf(Section: TWordNode): TWordNode;
begin
  Result := Section;
  if (Section.Parent <> nil) and (Section.Parent.Tag = 'w:pPr') then
    Result := Section.Parent.Parent;
end;

function TWordSection.Items: TWordObjects;
var
  L, Found: TWordNodes;
  N, Stop: TWordNode;
  I: Integer;
begin
  L := Document.SectionNodes;
  I := High(L);
  while (I >= 0) and (L[I] <> Element) do
    Dec(I);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('the section is not in the document');
  Stop := EndOf(Element);
  if I > 0 then
    N := EndOf(L[I - 1]).NextElement
  else
    N := Stop.Parent.FirstElement;
  Found := nil;
  while N <> nil do
  begin
    if (N.Tag = 'w:p') or (N.Tag = 'w:tbl') then
    begin
      SetLength(Found, Length(Found) + 1);
      Found[High(Found)] := N;
    end;
    if N = Stop then
      Break;
    N := N.NextElement;
  end;
  Result := BlocksFor(Found);
end;

{ ---- styles ---- }

{ BabelFish: the names that Word shows, and those in the file }
function InnerName(const Name: string): string;
begin
  Result := Name;
  case Name of
    'Caption', 'Footer', 'Header', 'Heading 1', 'Heading 2', 'Heading 3',
    'Heading 4', 'Heading 5', 'Heading 6', 'Heading 7', 'Heading 8',
    'Heading 9':
      Result[1] := LowerCase(Result[1]);
  end;
end;

function ShownName(const Name: string): string;
begin
  Result := Name;
  case Name of
    'caption', 'footer', 'header', 'heading 1', 'heading 2', 'heading 3',
    'heading 4', 'heading 5', 'heading 6', 'heading 7', 'heading 8',
    'heading 9':
      Result[1] := UpCase(Result[1]);
  end;
end;

function KindOfStyle(Node: TWordNode): TWordStyleKind;
begin
  Result := TWordStyleKind(PlaceOf(Node.Get('w:type', 'paragraph'),
    NAME_STYLE, 0, 'WD_STYLE_TYPE'));
end;

function NodeById(Styles: TWordNode; const Id: string): TWordNode;
begin
  Result := Styles.Find('w:style');
  while (Result <> nil) and
    not (Result.Has('w:styleId') and (Result.Get('w:styleId') = Id)) do
    Result := Result.NextElement('w:style');
end;

function NodeByName(Styles: TWordNode; const Name: string): TWordNode;
var
  N: TWordNode;
begin
  Result := Styles.Find('w:style');
  while Result <> nil do
  begin
    N := Result.Find('w:name');
    if (N <> nil) and N.Has('w:val') and (N.Get('w:val') = Name) then
      Exit;
    Result := Result.NextElement('w:style');
  end;
end;

function TWordStyle.Kind: TWordStyleKind;
begin
  Result := KindOfStyle(Element);
end;

function TWordStyle.BuiltIn: Boolean;
begin
  Result := not (Element.Has('w:customStyle') and
    IsOn(Element.Get('w:customStyle')));
end;

procedure TWordStyle.Delete;
begin
  Element.Parent.Remove(Element);
end;

function TWordStyle.GetName: string;
begin
  Result := ShownName(ValueOf(Element, 'w:name'));
end;

procedure TWordStyle.SetName(const Value: string);
begin
  Element.RemoveAll('w:name');
  SetValueOf(Element, 'w:name', ORDER_STYLE, Value);
end;

function TWordStyle.GetId: string;
begin
  Result := Element.Get('w:styleId');
end;

procedure TWordStyle.SetId(const Value: string);
begin
  if Value = '' then
    Element.Drop('w:styleId')
  else
    Element.Put('w:styleId', Value);
end;

function TWordStyle.GetFlag(Index: Integer): Boolean;
begin
  Result := FlagOf(Element, NameAt(ORDER_STYLE, Index)) = wfOn;
end;

procedure TWordStyle.SetFlag(Index: Integer; Value: Boolean);
begin
  Element.RemoveAll(NameAt(ORDER_STYLE, Index));
  SetSwitch(Element, NameAt(ORDER_STYLE, Index), ORDER_STYLE, Value);
end;

function TWordStyle.GetPriority: Integer;
begin
  Result := NumberOf(Element, 'w:uiPriority', WORD_NONE);
end;

procedure TWordStyle.SetPriority(Value: Integer);
begin
  Element.RemoveAll('w:uiPriority');
  if Value <> WORD_NONE then
    SetValueOf(Element, 'w:uiPriority', ORDER_STYLE, IntToStr(Value));
end;

function TWordStyle.GetBase: TWordStyle;
begin
  Result := nil;
  if Element.Find('w:basedOn') <> nil then
    Result := StyleFor(NodeById(Element.Parent,
      ValueOf(Element, 'w:basedOn')));
end;

procedure TWordStyle.SetBase(Value: TWordStyle);
begin
  if Value = nil then
    Element.RemoveAll('w:basedOn')
  else
    SetValueOf(Element, 'w:basedOn', ORDER_STYLE, Value.StyleId);
end;

function TWordStyle.GetNext: TWordStyle;
var
  N: TWordNode;
begin
  Result := Self;
  if Element.Find('w:next') = nil then
    Exit;
  N := NodeById(Element.Parent, ValueOf(Element, 'w:next'));
  if (N <> nil) and (KindOfStyle(N) = skParagraph) then
    Result := StyleFor(N);
end;

procedure TWordStyle.SetNext(Value: TWordStyle);
begin
  if (Value = nil) or (Value.StyleId = StyleId) then
    Element.RemoveAll('w:next')
  else
    SetValueOf(Element, 'w:next', ORDER_STYLE, Value.StyleId);
end;

function TWordStyle.GetFont: TWordFont;
begin
  Result := TWordFont(Element.Proxy(TWordFont));
end;

function TWordStyle.GetFormat: TWordParagraphFormat;
begin
  Result := TWordParagraphFormat(Element.Proxy(TWordParagraphFormat));
end;

{ ---- latent styles ---- }

const
  LATENT_FLAGS: array[0..3] of string = ('w:semiHidden', 'w:locked',
    'w:qFormat', 'w:unhideWhenUsed');
  LATENT_DEFAULTS: array[0..3] of string = ('w:defSemiHidden',
    'w:defLockedState', 'w:defQFormat', 'w:defUnhideWhenUsed');
  LATENT_NUMBERS: array[0..1] of string = ('w:defUIPriority', 'w:count');

function NumberAt(Node: TWordNode; const Name: string): Integer;
begin
  Result := WORD_NONE;
  if Node.Has(Name) then
    Result := NumberIn(Node.Get(Name));
end;

procedure SetNumberAt(Node: TWordNode; const Name: string;
  Value: Integer);
begin
  if Value = WORD_NONE then
    Node.Drop(Name)
  else
    Node.Put(Name, IntToStr(Value));
end;

function TWordLatentStyle.Name: string;
begin
  Result := ShownName(Needed(Element, 'w:name'));
end;

procedure TWordLatentStyle.Delete;
begin
  Element.Parent.Remove(Element);
end;

function TWordLatentStyle.GetFlag(Index: Integer): TWordFlag;
begin
  Result := wfInherit;
  if Element.Has(LATENT_FLAGS[Index]) then
    Result := IsOn(Element.Get(LATENT_FLAGS[Index]));
end;

procedure TWordLatentStyle.SetFlag(Index: Integer; Value: TWordFlag);
begin
  if Value = wfInherit then
    Element.Drop(LATENT_FLAGS[Index])
  else
    Element.Put(LATENT_FLAGS[Index], IntToStr(Ord(Value = wfOn)));
end;

function TWordLatentStyle.GetPriority: Integer;
begin
  Result := NumberAt(Element, 'w:uiPriority');
end;

procedure TWordLatentStyle.SetPriority(Value: Integer);
begin
  SetNumberAt(Element, 'w:uiPriority', Value);
end;

function TWordLatentStyles.Items: TWordLatentStyleList;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Element.FindAll('w:lsdException');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TWordLatentStyle(L[I].Proxy(TWordLatentStyle));
end;

function TWordLatentStyles.Add(const Name: string): TWordLatentStyle;
var
  N: TWordNode;
begin
  N := Element.Add('w:lsdException');
  N.Put('w:name', InnerName(Name));
  Result := TWordLatentStyle(N.Proxy(TWordLatentStyle));
end;

function TWordLatentStyles.GetByName(const Name: string):
  TWordLatentStyle;
var
  N: TWordNode;
begin
  N := Element.Find('w:lsdException');
  while (N <> nil) and (N.Get('w:name') <> InnerName(Name)) do
    N := N.NextElement('w:lsdException');
  if N = nil then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('no latent style with name ''' + Name +
      '''');
  Result := TWordLatentStyle(N.Proxy(TWordLatentStyle));
end;

function TWordLatentStyles.GetFlag(Index: Integer): Boolean;
begin
  Result := Element.Has(LATENT_DEFAULTS[Index]) and
    IsOn(Element.Get(LATENT_DEFAULTS[Index]));
end;

procedure TWordLatentStyles.SetFlag(Index: Integer; Value: Boolean);
begin
  Element.Put(LATENT_DEFAULTS[Index], IntToStr(Ord(Value)));
end;

function TWordLatentStyles.GetNumber(Index: Integer): Integer;
begin
  Result := NumberAt(Element, LATENT_NUMBERS[Index]);
end;

procedure TWordLatentStyles.SetNumber(Index: Integer; Value: Integer);
begin
  SetNumberAt(Element, LATENT_NUMBERS[Index], Value);
end;

{ ---- the list of styles ---- }

function TWordStyles.Items: TWordStyleList;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Element.FindAll('w:style');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := StyleFor(L[I]);
end;

function TWordStyles.Has(const Name: string): Boolean;
begin
  Result := NodeByName(Element, InnerName(Name)) <> nil;
end;

function TWordStyles.GetByName(const Name: string): TWordStyle;
var
  N: TWordNode;
begin
  N := NodeByName(Element, InnerName(Name));
  if N = nil then
    N := NodeById(Element, InnerName(Name));
  if N = nil then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('no style with name ''' + Name + '''');
  Result := StyleFor(N);
end;

function TWordStyles.Add(const Name: string; Kind: TWordStyleKind;
  BuiltIn: Boolean): TWordStyle;
var
  N: TWordNode;
  Inner, Id: string;
begin
  Inner := InnerName(Name);
  if Has(Inner) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('document already contains style ''' +
      Name + '''');
  { styleId_from_name }
  Id := Inner;
  if PyStr.StartsWith(Inner, 'heading ') or (Inner = 'caption') then
    Id := ShownName(Inner);
  Id := PyStr.Replace(Id, ' ', '');
  N := Element.Add('w:style');
  N.Put('w:type', NAME_STYLE[Kind]);
  if not BuiltIn then
    N.Put('w:customStyle', '1');
  N.Put('w:styleId', Id);
  SetValueOf(N, 'w:name', ORDER_STYLE, Inner);
  Result := StyleFor(N);
end;

function TWordStyles.DefaultOf(Kind: TWordStyleKind): TWordStyle;
var
  N, Found: TWordNode;
begin
  Found := nil;
  N := Element.Find('w:style');
  while N <> nil do
  begin
    if N.Has('w:default') and N.Has('w:type') then
      if IsOn(N.Get('w:default')) and (KindOfStyle(N) = Kind) then
        Found := N;
    N := N.NextElement('w:style');
  end;
  Result := StyleFor(Found);
end;

function TWordStyles.ById(const Id: string; Kind: TWordStyleKind):
  TWordStyle;
var
  N: TWordNode;
begin
  N := nil;
  if Id <> '' then
    N := NodeById(Element, Id);
  if (N = nil) or (KindOfStyle(N) <> Kind) then
    Result := DefaultOf(Kind)
  else
    Result := StyleFor(N);
end;

function TWordStyles.IdOf(Style: TWordStyle; Kind: TWordStyleKind):
  string;
const
  { as python-docx shows them }
  KINDS: array[TWordStyleKind] of string = ('PARAGRAPH (1)',
    'CHARACTER (2)', 'TABLE (3)', 'LIST (4)');
begin
  Result := '';
  if Style = nil then
    Exit;
  if Style.Kind <> Kind then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('assigned style is type ' +
      KINDS[Style.Kind] + ', need type ' + KINDS[Kind]);
  if Style <> DefaultOf(Kind) then
    Result := Style.StyleId;
end;

function TWordStyles.GetLatent: TWordLatentStyles;
begin
  Result := TWordLatentStyles(Element.GetOrAdd('w:latentStyles',
    'w:latentStyles w:style').Proxy(TWordLatentStyles));
end;

{ ---- comments ---- }

function TWordComment.AddParagraph(const AText, AStyle: string):
  TWordParagraph;
begin
  Result := inherited AddParagraph(AText, AStyle);
  if AStyle = '' then
    Result.SetStyleId('CommentText');
end;

function TWordComment.AddTable(RowCount, ColumnCount: Integer;
  TotalWidth: Int64): TWordTable;
begin
  Result := NewTable(RowCount, ColumnCount, TotalWidth);
end;

function TWordComment.Id: Integer;
begin
  Result := NumberIn(Needed(Element, 'w:id'));
end;

function TWordComment.Text: string;
begin
  Result := JoinedText;
end;

function TWordComment.Time: TDateTime;
begin
  Result := 0;
  if Element.Has('w:date') then
    if not TimeOfText(Element.Get('w:date'), Result) then
      Result := EncodeDate(1970, 1, 1);
end;

function TWordComment.GetAuthor: string;
begin
  Result := Needed(Element, 'w:author');
end;

procedure TWordComment.SetAuthor(const Value: string);
begin
  Element.Put('w:author', Value);
end;

function TWordComment.GetInitials: string;
begin
  Result := Element.Get('w:initials');
end;

procedure TWordComment.SetInitials(const Value: string);
begin
  Element.Put('w:initials', Value);
end;

{ ---- TWordCoreProperties ---- }

const
  PROPERTY_TAGS: array[0..10] of string = ('dc:creator', 'cp:category',
    'dc:description', 'cp:contentStatus', 'dc:identifier', 'cp:keywords',
    'dc:language', 'cp:lastModifiedBy', 'dc:subject', 'dc:title',
    'cp:version');
  TIME_TAGS: array[0..2] of string = ('dcterms:created', 'cp:lastPrinted',
    'dcterms:modified');

function TWordCoreProperties.GetText(Index: Integer): string;
var
  N: TWordNode;
begin
  Result := '';
  N := Element.Find(PROPERTY_TAGS[Index]);
  if N <> nil then
    Result := N.Text;
end;

procedure TWordCoreProperties.SetText(Index: Integer; const Value: string);
begin
  if Length(PyStr.CodePoints(Value)) > 255 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('exceeded 255 char limit for property, ' +
      'got:'#10#10'''' + Value + '''');
  Element.GetOrAdd(PROPERTY_TAGS[Index]).Text := Value;
end;

function TWordCoreProperties.GetTime(Index: Integer): TDateTime;
var
  N: TWordNode;
begin
  Result := 0;
  N := Element.Find(TIME_TAGS[Index]);
  if N <> nil then
    if not TimeOfText(N.Text, Result) then
      Result := 0;
end;

procedure TWordCoreProperties.SetTime(Index: Integer; Value: TDateTime);
var
  N: TWordNode;
begin
  N := Element.GetOrAdd(TIME_TAGS[Index]);
  N.Text := TimeText(Value);
  if Index = 1 then
    Exit;
  { so that the namespace is declared at the root }
  Element.Put('xsi:foo', 'bar');
  N.Put('xsi:type', 'dcterms:W3CDTF');
  Element.Drop('xsi:foo');
end;

function TWordCoreProperties.GetRevision: Integer;
var
  N: TWordNode;
begin
  Result := 0;
  N := Element.Find('cp:revision');
  if N <> nil then
    Result := Larger(0, StrToIntDef(PyStr.Strip(N.Text), 0));
end;

procedure TWordCoreProperties.SetRevision(Value: Integer);
begin
  if Value < 1 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('revision property requires positive int, ' +
      'got ''' + IntToStr(Value) + '''');
  Element.GetOrAdd('cp:revision').Text := IntToStr(Value);
end;

{ ---- TWordDocument ---- }

procedure TWordDocument.Open(APackage: TWordPackage; const Source: string);
begin
  FPackage := APackage;
  FPackage.Owner := Self;
  FPart := FPackage.MainPart;
  if FPart.ContentType <> TYPE_DOCUMENT then
    { DOWNPORT: raise -> error code }
    raise EWordFileError.Create('file ''' + Source +
      ''' is not a Word file, content type is ''' + FPart.ContentType +
      '''');
end;

constructor TWordDocument.Create;
begin
  inherited Create;
  Open(TWordPackage.CreateDefault, '');
end;

constructor TWordDocument.Create(const FileName: string);
begin
  inherited Create;
  Open(TWordPackage.CreateFromFile(FileName), FileName);
end;

constructor TWordDocument.CreateFromData(const Data: RawByteString);
begin
  inherited Create;
  Open(TWordPackage.CreateFromData(Data), '');
end;

destructor TWordDocument.Destroy;
begin
  FPackage.Free;
  inherited Destroy;
end;

procedure TWordDocument.Save(const FileName: string);
begin
  FPackage.SaveToFile(FileName);
end;

procedure TWordDocument.SaveToStream(Stream: TStream);
begin
  FPackage.SaveToStream(Stream);
end;

function TWordDocument.SaveData: RawByteString;
var
  M: TMemoryStream;
begin
  Result := '';
  M := TMemoryStream.Create;
  try
    FPackage.SaveToStream(M);
    SetLength(Result, M.Size);
    if Result <> '' then
      System.Move(M.Memory^, Result[1], Length(Result));
  finally
    M.Free;
  end;
end;

{ the part of this kind, which is made if it is not there }
function TWordDocument.RelatedPart(const Kind, Name, ContentType,
  Template: string): TWordPart;
begin
  if FPart.Relations.HasKind(Kind) then
    Exit(FPart.Relations.PartOfKind(Kind));
  Result := TWordPart.Create(FPackage, Name, ContentType,
    WordPackage.TemplateOf(Template), True);
  FPart.Relations.RelateTo(Kind, Result);
end;

function TWordDocument.CommentsRoot: TWordNode;
begin
  Result := RelatedPart(REL_COMMENTS, '/word/comments.xml', TYPE_COMMENTS,
    'comments').Xml.Root;
end;

function TWordDocument.SettingsRoot: TWordNode;
begin
  Result := RelatedPart(REL_SETTINGS, '/word/settings.xml', TYPE_SETTINGS,
    'settings').Xml.Root;
end;

function TWordDocument.GetStyles: TWordStyles;
begin
  Result := TWordStyles(RelatedPart(REL_STYLES, '/word/styles.xml',
    TYPE_STYLES, 'styles').Xml.Root.Proxy(TWordStyles));
end;

function TWordDocument.GetProperties: TWordCoreProperties;
var
  P: TWordPart;
begin
  if FPackage.Relations.HasKind(REL_CORE_PROPERTIES) then
  begin
    P := FPackage.Relations.PartOfKind(REL_CORE_PROPERTIES);
    Exit(TWordCoreProperties(P.Xml.Root.Proxy(TWordCoreProperties)));
  end;
  P := TWordPart.Create(FPackage, '/docProps/core.xml',
    TYPE_CORE_PROPERTIES, '<cp:coreProperties ' +
    WordXml.Declarations(['cp', 'dc', 'dcterms']) + '/>', True);
  FPackage.Relations.RelateTo(REL_CORE_PROPERTIES, P);
  Result := TWordCoreProperties(P.Xml.Root.Proxy(TWordCoreProperties));
  Result.Title := 'Word Document';
  Result.LastModifiedBy := 'python-docx';
  Result.Revision := 1;
  Result.Modified := CurrentTime;
end;

function TWordDocument.GetOddAndEven: Boolean;
begin
  Result := FlagOf(SettingsRoot, 'w:evenAndOddHeaders') = wfOn;
end;

procedure TWordDocument.SetOddAndEven(Value: Boolean);
begin
  SetSwitch(SettingsRoot, 'w:evenAndOddHeaders', ORDER_SETTINGS, Value);
end;

function TWordDocument.GetBody: TWordBody;
begin
  Result := TWordBody(NeededChild(FPart.Xml.Root, 'w:body').
    Proxy(TWordBody));
end;

function TWordDocument.AddParagraph(const Text, StyleName: string):
  TWordParagraph;
begin
  Result := Body.AddParagraph(Text, StyleName);
end;

function TWordDocument.AddHeading(const Text: string; Level: Integer):
  TWordParagraph;
begin
  if (Level < 0) or (Level > 9) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('level must be in range 0-9, got ' +
      IntToStr(Level));
  if Level = 0 then
    Result := AddParagraph(Text, 'Title')
  else
    Result := AddParagraph(Text, 'Heading ' + IntToStr(Level));
end;

function TWordDocument.AddPageBreak: TWordParagraph;
begin
  Result := AddParagraph;
  Result.AddRun.AddBreak(bkPage);
end;

function TWordDocument.AddPicture(const FileName: string; Width,
  Height: Int64): TWordInlineShape;
begin
  Result := AddParagraph.AddRun.AddPicture(FileName, Width, Height);
end;

function TWordDocument.AddPictureData(const Data: RawByteString; Width,
  Height: Int64): TWordInlineShape;
begin
  Result := AddParagraph.AddRun.AddPictureData(Data, Width, Height);
end;

{ the usual value for a length that is not given }
function LengthOr(Value, Usual: Int64): Int64;
begin
  Result := Value;
  if (Value = WORD_NONE) or (Value = 0) then
    Result := Usual;
end;

{ between the margins of the last section }
function TWordDocument.BlockWidth: Int64;
var
  L: TWordNodes;
  S: TWordSection;
begin
  L := SectionNodes;
  if L = nil then
    WrongIndex;
  S := SectionFor(L[High(L)]);
  Result := LengthOr(S.PageWidth, Inches(8.5)) -
    LengthOr(S.LeftMargin, Inches(1)) - LengthOr(S.RightMargin, Inches(1));
end;

function TWordDocument.AddTable(RowCount, ColumnCount: Integer;
  const StyleName: string): TWordTable;
begin
  Result := Body.AddTable(RowCount, ColumnCount, BlockWidth);
  Result.StyleName := StyleName;
end;

function TWordDocument.AddSection(Start: TWordSectionStart): TWordSection;
var
  Last, Copied, P: TWordNode;
begin
  Last := Body.Element.GetOrAdd('w:sectPr');
  Copied := Last.Clone;
  Copied.ClearAttributes;
  P := LooksOf(Body.Element.Add('w:p', 'w:sectPr'), 'w:pPr');
  P.InsertInOrder(Copied, ORDER_PARAGRAPH);
  { the new section has the headers of the one before }
  Last.RemoveAll('w:headerReference');
  Last.RemoveAll('w:footerReference');
  Result := SectionFor(Last);
  Result.StartType := Start;
end;

function TWordDocument.AddComment(const Runs: array of TWordRun;
  const Text, Author, Initials: string): TWordComment;
var
  Root, N, P, R: TWordNode;
  L: TWordNodes;
  Lines: TStringArray;
  I, Id: Integer;
begin
  Root := CommentsRoot;
  Id := -1;
  L := Root.FindAll('w:comment');
  for I := 0 to High(L) do
    Id := Larger(Id, NumberIn(L[I].Get('w:id')));
  Inc(Id);
  N := Root.Add('w:comment');
  N.Put('w:id', IntToStr(Id));
  N.Put('w:author', Author);
  N.Put('w:initials', Initials);
  N.Put('w:date', TimeText(CurrentTime));
  P := N.Add('w:p');
  P.Add('w:pPr').Add('w:pStyle').Put('w:val', 'CommentText');
  R := P.Add('w:r');
  R.Add('w:rPr').Add('w:rStyle').Put('w:val', 'CommentReference');
  R.Add('w:annotationRef');
  Result := TWordComment(N.Proxy(TWordComment));
  if Text <> '' then
  begin
    Lines := PyStr.Split(Text, #10);
    ParagraphFor(P).AddRun(Lines[0]);
    for I := 1 to High(Lines) do
      Result.AddParagraph(Lines[I]);
  end;
  if Length(Runs) > 0 then
    Runs[0].MarkCommentRange(Runs[High(Runs)], Id);
end;

function TWordDocument.Paragraphs: TWordParagraphs;
begin
  Result := Body.Paragraphs;
end;

function TWordDocument.Tables: TWordTables;
begin
  Result := Body.Tables;
end;

function TWordDocument.Items: TWordObjects;
begin
  Result := Body.Items;
end;

function TWordDocument.SectionNodes: TWordNodes;
var
  N, S: TWordNode;
begin
  Result := nil;
  N := ChildOf(FPart.Xml.Root, 'w:body');
  if N <> nil then
    N := N.FirstElement;
  while N <> nil do
  begin
    S := nil;
    if N.Tag = 'w:sectPr' then
      S := N
    else if N.Tag = 'w:p' then
      S := ChildOf(N.Find('w:pPr'), 'w:sectPr');
    if S <> nil then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := S;
    end;
    N := N.NextElement;
  end;
end;

function TWordDocument.Sections: TWordSections;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := SectionNodes;
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := SectionFor(L[I]);
end;

function TWordDocument.InlineShapes: TWordInlineShapes;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := Body.Element.Descendants('wp:inline');
  for I := 0 to High(L) do
    { in a run of a paragraph }
    if (L[I].Parent.Tag = 'w:drawing') and
      (L[I].Parent.Parent.Tag = 'w:r') and
      (L[I].Parent.Parent.Parent.Tag = 'w:p') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] :=
        TWordInlineShape(L[I].Proxy(TWordInlineShape));
    end;
end;

function TWordDocument.Comments: TWordCommentList;
var
  L: TWordNodes;
  I: Integer;
begin
  Result := nil;
  L := CommentsRoot.FindAll('w:comment');
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := TWordComment(L[I].Proxy(TWordComment));
end;

function TWordDocument.CommentById(Id: Integer): TWordComment;
var
  L: TWordCommentList;
  I: Integer;
begin
  Result := nil;
  L := Comments;
  for I := 0 to High(L) do
    if L[I].Element.Get('w:id') = IntToStr(Id) then
      Exit(L[I]);
end;

end.
