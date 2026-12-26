unit TkMessageBox;

{ TkMessageBox - Free Pascal port of Python's tkinter.messagebox: messages
  and questions with standard buttons.

  Translated from CPython 3.12, Lib/tkinter/messagebox.py.

  Adaptations:
  - Title and Message are parameters, other options (parent, detail, icon,
    default, type) pairs in a third one.
  - The constants of the module have MB_ in front.
  - AskYesNoCancel returns None as TkNone, else a Boolean:
      Answer := AskYesNoCancel('Quit', 'Save first?');
      if Answer.IsNone then ... else if Answer.AsBool then ... }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  Tkinter, TkCommonDialog;

const
  { icons }
  MB_ERROR = 'error';
  MB_INFO = 'info';
  MB_QUESTION = 'question';
  MB_WARNING = 'warning';
  { types }
  MB_ABORTRETRYIGNORE = 'abortretryignore';
  MB_OK = 'ok';
  MB_OKCANCEL = 'okcancel';
  MB_RETRYCANCEL = 'retrycancel';
  MB_YESNO = 'yesno';
  MB_YESNOCANCEL = 'yesnocancel';
  { replies; also MB_OK }
  MB_ABORT = 'abort';
  MB_RETRY = 'retry';
  MB_IGNORE = 'ignore';
  MB_CANCEL = 'cancel';
  MB_YES = 'yes';
  MB_NO = 'no';

type
  { tkinter.messagebox.Message }
  TMessageBox = class(TCommonDialog)
  protected
    function Command: string; override;
  end;

{ These return the button's name. }
function ShowInfo(const Title: string = ''; const Message: string = ''
  ): string;
function ShowInfo(const Title, Message: string;
  const Pairs: array of TTkValue): string;
function ShowWarning(const Title: string = ''; const Message: string = ''
  ): string;
function ShowWarning(const Title, Message: string;
  const Pairs: array of TTkValue): string;
function ShowError(const Title: string = ''; const Message: string = ''
  ): string;
function ShowError(const Title, Message: string;
  const Pairs: array of TTkValue): string;
function AskQuestion(const Title: string = ''; const Message: string = ''
  ): string;
function AskQuestion(const Title, Message: string;
  const Pairs: array of TTkValue): string;
{ These return True for OK, Yes and Retry. }
function AskOkCancel(const Title: string = ''; const Message: string = ''
  ): Boolean;
function AskOkCancel(const Title, Message: string;
  const Pairs: array of TTkValue): Boolean;
function AskYesNo(const Title: string = ''; const Message: string = ''
  ): Boolean;
function AskYesNo(const Title, Message: string;
  const Pairs: array of TTkValue): Boolean;
function AskRetryCancel(const Title: string = ''; const Message: string = ''
  ): Boolean;
function AskRetryCancel(const Title, Message: string;
  const Pairs: array of TTkValue): Boolean;
function AskYesNoCancel(const Title: string = ''; const Message: string = ''
  ): TTkValue;
function AskYesNoCancel(const Title, Message: string;
  const Pairs: array of TTkValue): TTkValue;

implementation

function TMessageBox.Command: string;
begin
  Result := 'tk_messageBox';
end;

{ _show }
function ShowBox(const Title, Message, Icon, BoxType: string;
  const Pairs: array of TTkValue): string;
var
  Options, Res: TTkValue;
  Box: TMessageBox;
begin
  { options given by the program win over the usual ones }
  Options := TkCnfMerge(Pairs);
  if not Options.HasKey('icon') then
    Options.Put('icon', Icon);
  if not Options.HasKey('type') then
    Options.Put('type', BoxType);
  if Title <> '' then
    Options.Put('title', Title);
  if Message <> '' then
    Options.Put('message', Message);
  Box := TMessageBox.Create([Options]);
  try
    Res := Box.Show;
  finally
    Box.Free;
  end;
  { the answer is the name of the button }
  { In some Tcl installations, yes/no is converted into a boolean. }
  if Res.Kind = tvBool then
  begin
    if Res.AsBool then
      Exit(MB_YES);
    Exit(MB_NO);
  end;
  { In others we get a Tcl_Obj. }
  Result := Res.AsStr;
end;

function ShowInfo(const Title, Message: string): string;
begin
  Result := ShowInfo(Title, Message, []);
end;

function ShowInfo(const Title, Message: string;
  const Pairs: array of TTkValue): string;
begin
  Result := ShowBox(Title, Message, MB_INFO, MB_OK, Pairs);
end;

function ShowWarning(const Title, Message: string): string;
begin
  Result := ShowWarning(Title, Message, []);
end;

function ShowWarning(const Title, Message: string;
  const Pairs: array of TTkValue): string;
begin
  Result := ShowBox(Title, Message, MB_WARNING, MB_OK, Pairs);
end;

function ShowError(const Title, Message: string): string;
begin
  Result := ShowError(Title, Message, []);
end;

function ShowError(const Title, Message: string;
  const Pairs: array of TTkValue): string;
begin
  Result := ShowBox(Title, Message, MB_ERROR, MB_OK, Pairs);
end;

function AskQuestion(const Title, Message: string): string;
begin
  Result := AskQuestion(Title, Message, []);
end;

function AskQuestion(const Title, Message: string;
  const Pairs: array of TTkValue): string;
begin
  Result := ShowBox(Title, Message, MB_QUESTION, MB_YESNO, Pairs);
end;

function AskOkCancel(const Title, Message: string): Boolean;
begin
  Result := AskOkCancel(Title, Message, []);
end;

function AskOkCancel(const Title, Message: string;
  const Pairs: array of TTkValue): Boolean;
begin
  Result := ShowBox(Title, Message, MB_QUESTION, MB_OKCANCEL, Pairs) = MB_OK;
end;

function AskYesNo(const Title, Message: string): Boolean;
begin
  Result := AskYesNo(Title, Message, []);
end;

function AskYesNo(const Title, Message: string;
  const Pairs: array of TTkValue): Boolean;
begin
  Result := ShowBox(Title, Message, MB_QUESTION, MB_YESNO, Pairs) = MB_YES;
end;

function AskRetryCancel(const Title, Message: string): Boolean;
begin
  Result := AskRetryCancel(Title, Message, []);
end;

function AskRetryCancel(const Title, Message: string;
  const Pairs: array of TTkValue): Boolean;
begin
  Result := ShowBox(Title, Message, MB_WARNING, MB_RETRYCANCEL, Pairs) = MB_RETRY;
end;

function AskYesNoCancel(const Title, Message: string): TTkValue;
begin
  Result := AskYesNoCancel(Title, Message, []);
end;

function AskYesNoCancel(const Title, Message: string;
  const Pairs: array of TTkValue): TTkValue;
var
  S: string;
begin
  S := ShowBox(Title, Message, MB_QUESTION, MB_YESNOCANCEL, Pairs);
  if S = MB_CANCEL then
    Result := TkNone
  { Cancel is neither yes nor no }
  else
    Result := S = MB_YES;
end;

end.
