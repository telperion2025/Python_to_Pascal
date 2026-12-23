unit TkConstants;

{ TkConstants - Free Pascal port of Python's tkinter.constants.

  Translated from CPython 3.12, Lib/tkinter/constants.py, in that order.

  Adaptation: each name has TK_ in front, because END, SET and REPEAT are
  Pascal words, and N, S, X and Y are too short to give to a program that
  has the unit in its uses clause. A text does as well: ['side', 'left'].
  The constants of the module tkinter itself (READABLE, EXCEPTION) are in
  the unit Tkinter. }

{$mode objfpc}{$H+}

interface

const
  TK_NO = 0;
  TK_FALSE = 0;
  TK_OFF = 0;
  TK_YES = 1;
  TK_TRUE = 1;
  TK_ON = 1;
  TK_N = 'n';
  TK_S = 's';
  TK_W = 'w';
  TK_E = 'e';
  TK_NW = 'nw';
  TK_SW = 'sw';
  TK_NE = 'ne';
  TK_SE = 'se';
  TK_NS = 'ns';
  TK_EW = 'ew';
  TK_NSEW = 'nsew';
  TK_CENTER = 'center';
  TK_NONE = 'none';
  TK_X = 'x';
  TK_Y = 'y';
  TK_BOTH = 'both';
  TK_LEFT = 'left';
  TK_TOP = 'top';
  TK_RIGHT = 'right';
  TK_BOTTOM = 'bottom';
  TK_RAISED = 'raised';
  TK_SUNKEN = 'sunken';
  TK_FLAT = 'flat';
  TK_RIDGE = 'ridge';
  TK_GROOVE = 'groove';
  TK_SOLID = 'solid';
  TK_HORIZONTAL = 'horizontal';
  TK_VERTICAL = 'vertical';
  TK_NUMERIC = 'numeric';
  TK_CHAR = 'char';
  TK_WORD = 'word';
  TK_BASELINE = 'baseline';
  TK_INSIDE = 'inside';
  TK_OUTSIDE = 'outside';
  TK_SEL = 'sel';
  TK_SEL_FIRST = 'sel.first';
  TK_SEL_LAST = 'sel.last';
  TK_END = 'end';
  TK_INSERT = 'insert';
  TK_CURRENT = 'current';
  TK_ANCHOR = 'anchor';
  TK_ALL = 'all';
  TK_NORMAL = 'normal';
  TK_DISABLED = 'disabled';
  TK_ACTIVE = 'active';
  TK_HIDDEN = 'hidden';
  TK_CASCADE = 'cascade';
  TK_CHECKBUTTON = 'checkbutton';
  TK_COMMAND = 'command';
  TK_RADIOBUTTON = 'radiobutton';
  TK_SEPARATOR = 'separator';
  TK_SINGLE = 'single';
  TK_BROWSE = 'browse';
  TK_MULTIPLE = 'multiple';
  TK_EXTENDED = 'extended';
  TK_DOTBOX = 'dotbox';
  TK_UNDERLINE = 'underline';
  TK_PIESLICE = 'pieslice';
  TK_CHORD = 'chord';
  TK_ARC = 'arc';
  TK_FIRST = 'first';
  TK_LAST = 'last';
  TK_BUTT = 'butt';
  TK_PROJECTING = 'projecting';
  TK_ROUND = 'round';
  TK_BEVEL = 'bevel';
  TK_MITER = 'miter';
  TK_MOVETO = 'moveto';
  TK_SCROLL = 'scroll';
  TK_UNITS = 'units';
  TK_PAGES = 'pages';

implementation

end.
