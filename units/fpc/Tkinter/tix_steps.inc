{ Steps of test_TkTix, written by src/tix_goldens.py from CPython
  3.12.13 and Tk 8.6.14. Do not edit. }

const
  { writes down the commands that come from outside of Tcl }
  Recorder =
    'set log {}'#10 +
    'set quiet 0'#10 +
    'set answer yes'#10 +
    'proc rec {cmd op} {'#10 +
    '  if {!$::quiet && [info level] == 1'#10 +
    '      && ![regexp {^(font|image) delete} $cmd]} {lappend ::l' +
    'og $cmd}'#10 +
    '}'#10 +
    'proc recw {cmd code result op} {'#10 +
    '  if {$code == 0 && [string match .* $result]'#10 +
    '      && [llength [info commands $result]]} {'#10 +
    '    set ::quiet 1'#10 +
    '    trace add execution $result enter rec'#10 +
    '    set ::quiet 0'#10 +
    '  }'#10 +
    '}'#10 +
    'set dialogs {tk_messageBox tk_chooseColor tk_getOpenFile tk_' +
    'getSaveFile'#10 +
    '  tk_chooseDirectory}'#10 +
    'foreach c $dialogs {proc $c args {return $::answer}}'#10 +
    'foreach c [concat $dialogs {bell bind bindtags clipboard des' +
    'troy event'#10 +
    '    focus font grab grid image lower option pack place raise' +
    ' selection'#10 +
    '    send tk tkwait winfo wm ttk::style ttk::setTheme'#10 +
    '    ttk::notebook::enableTraversal tk_setPalette tk_popup tr' +
    'ace .}] {'#10 +
    '  catch {auto_load $c}'#10 +
    '  if {[info commands $c] ne ""} {trace add execution $c ente' +
    'r rec}'#10 +
    '}'#10 +
    'foreach c {button canvas checkbutton entry frame label label' +
    'frame listbox'#10 +
    '    menu menubutton message panedwindow radiobutton scale sc' +
    'rollbar'#10 +
    '    spinbox text toplevel ttk::button ttk::checkbutton ttk::' +
    'combobox'#10 +
    '    ttk::entry ttk::frame ttk::label ttk::labelframe ttk::me' +
    'nubutton'#10 +
    '    ttk::notebook ttk::panedwindow ttk::progressbar ttk::rad' +
    'iobutton'#10 +
    '    ttk::scale ttk::scrollbar ttk::separator ttk::sizegrip t' +
    'tk::spinbox'#10 +
    '    ttk::treeview} {'#10 +
    '  trace add execution $c enter rec'#10 +
    '  trace add execution $c leave recw'#10 +
    '}'#10 +
    'set log {}'#10#10 +
    'foreach c {tix tixForm tixDisplayStyle tixOptionName tixSetS' +
    'ilent} {'#10 +
    '  trace add execution $c enter rec'#10 +
    '}'#10 +
    'foreach c {tixBalloon tixButtonBox tixCheckList tixComboBox ' +
    'tixControl tixDialogShell tixDirList tixDirSelectBox tixDirS' +
    'electDialog tixDirTree tixExFileSelectBox tixExFileSelectDia' +
    'log tixFileEntry tixFileSelectBox tixFileSelectDialog tixGri' +
    'd tixHList tixInputOnly tixLabelEntry tixLabelFrame tixListN' +
    'oteBook tixMeter tixNoteBook tixOption tixOptionMenu tixPane' +
    'dWindow tixPopupMenu tixResizeHandle tixScrolledGrid tixScro' +
    'lledHList tixScrolledListBox tixScrolledTList tixScrolledTex' +
    't tixScrolledWindow tixSelect tixShell tixStdButtonBox tixTL' +
    'ist tixTree} {'#10 +
    '  if {[info commands $c] eq ""} continue'#10 +
    '  trace add execution $c enter rec'#10 +
    '  trace add execution $c leave recw'#10 +
    '}'#10 +
    'set log {}'#10;

procedure TestCommands;
begin
  Open('Commands');
  R(Root.TixCGet('-binding'));
  Step('root.tix_cget(''-binding'')', 'tix cget -binding => TK');
  R(Root.TixConfigure('scheme'));
  Step('root.tix_configure(''scheme'')',
    'tix configure -scheme => (scheme, '''', '''', WmDefault, WmDefault)');
  Root.TixConfigure(['debug', 0]);
  Step('root.tix_configure(debug=0)', 'tix configure -debug 0 => ''''');
  R(Root.TixCGet('-debug'));
  Step('root.tix_cget(''-debug'')', 'tix cget -debug => 0');
  try
    R(Root.TixCGet('-nothing'));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tix_cget(''-nothing'')',
    'tix cget -nothing => !_tkinter.TclError: unknown option "-nothing"');
  R(Root.TixGetBitmap('nobitmap'));
  Step('root.tix_getbitmap(''nobitmap'')',
    'tix getbitmap nobitmap => nobitmap');
  R(Root.TixGetImage('folder') <> '');
  Step('root.tix_getimage(''folder'') != ''''',
    'tix getimage folder => True');
  R(Root.TixOptionGet('fixed_font'));
  Step('root.tix_option_get(''fixed_font'')',
    'tix option get fixed_font => Courier');
  try
    R(Root.TixOptionGet('bg'));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tix_option_get(''bg'')',
    'tix option get bg => !_tkinter.TclError: can''t read "tixOption(bg)":' +
      ' no such element in array');
  Root.TixAddBitmapDir('/tmp');
  Step('bool(root.tix_addbitmapdir(''/tmp'')) and None',
    'tix addbitmapdir /tmp => None');
  R(Root.TixFileDialog);
  Step('root.tix_filedialog()',
    'tix filedialog => .tixapp_filedialog_tixFileSelectDialog');
  R(Root.TixFileDialog('tixFileSelectDialog'));
  Step('root.tix_filedialog(''tixFileSelectDialog'')',
    'tix filedialog tixFileSelectDialog => .tixapp_filedialog_tixFileSele' +
      'ctDialog');
  Root.TixResetOptions('TixGray', 'TK');
  Step('root.tix_resetoptions(''TixGray'', ''TK'')',
    'tix resetoptions TixGray TK => ''''');
  Root.TixResetOptions('TixGray', 'TK', '70');
  Step('root.tix_resetoptions(''TixGray'', ''TK'', ''70'')',
    'tix resetoptions TixGray TK 70 => ''''');
  R(OptionName(Root));
  Step('tix.OptionName(root)', 'tixOptionName . => ''''');
  try
    R(Root.Tk.Call(['tix', 'nosuch']));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.call(''tix'', ''nosuch'')',
    'tix nosuch => !_tkinter.TclError: unknown option "nosuch": must be c' +
      'get, configure, addbitmapdir, filedialog, getbitmap, getimage, optio' +
      'n, platform, resetoptions, setbitmap or initstyle');
end;

procedure TestForm;
var
  F: Tkinter.TFrame;
  A, B: Tkinter.TButton;
begin
  Open('Form');
  F := Tkinter.TFrame.Create(Root, ['width', 300, 'height', 200]);
  Step('f = Frame(root, width=300, height=200)',
    'frame .!frame -width 300 -height 200 => None');
  F.Pack;
  Step('f.pack()', 'pack configure .!frame => None');
  A := Tkinter.TButton.Create(F, ['text', 'a']);
  Step('a = Button(f, text=''a'')', 'button .!frame.!button -text a => None');
  B := Tkinter.TButton.Create(F, ['text', 'b']);
  Step('b = Button(f, text=''b'')',
    'button .!frame.!button2 -text b => None');
  A.Form(['top', 0, 'left', 0]);
  Step('a.form(top=0, left=0)',
    'tixForm .!frame.!button -top 0 -left 0 => None');
  B.Form(['top', A, 'left', '%50', 'right', '%100', 'bottom', -5]);
  Step('b.form(top=a, left=''%50'', right=''%100'', bottom=-5)',
    'tixForm .!frame.!button2 -top .!frame.!button -left %50 -right %100 ' +
      '-bottom -5 => None');
  R(B.WinfoManager);
  Step('b.winfo_manager()', 'winfo manager .!frame.!button2 => tixForm');
  R(B.FormInfo);
  Step('tix.Form.info(b)',
    'tixForm info .!frame.!button2 => -left {%50 0} -padleft 0 -right {%1' +
      '00 0} -padright 0 -top {.!frame.!button 0} -padtop 0 -bottom {%100 -' +
      '5} -padbottom 0 ');
  R(B.FormInfo('left'));
  Step('tix.Form.info(b, ''left'')',
    'tixForm info .!frame.!button2 -left => {%50 0} ');
  R(B.FormInfo('-top'));
  Step('tix.Form.info(b, ''-top'')',
    'tixForm info .!frame.!button2 -top => {.!frame.!button 0} ');
  R(F.FormSlaves);
  Step('tix.Form.slaves(f)',
    'tixForm slaves .!frame => (.!frame.!button, .!frame.!button2)');
  R(F.FormGrid);
  Step('tix.Form.grid(f)', 'tixForm grid .!frame => (100, 100)');
  F.FormGrid(10, 20);
  Step('tix.Form.grid(f, 10, 20)', 'tixForm grid .!frame 10 20 => ''''');
  R(F.FormGrid);
  Step('tix.Form.grid(f)', 'tixForm grid .!frame => (10, 20)');
  R(F.FormCheck);
  Step('not int(tix.Form.check(f))', 'tixForm check .!frame => True');
  A.Form(['left', B]);
  Step('a.form(left=b)',
    'tixForm .!frame.!button -left .!frame.!button2 => None');
  B.Form(['left', A]);
  Step('b.form(left=a)',
    'tixForm .!frame.!button2 -left .!frame.!button => None');
  R(F.FormCheck);
  Step('not int(tix.Form.check(f))', 'tixForm check .!frame => True');
  B.FormForget;
  Step('tix.Form.forget(b)', 'tixForm forget .!frame.!button2 => None');
  R(B.WinfoManager);
  Step('b.winfo_manager()', 'winfo manager .!frame.!button2 => ''''');
  R(F.FormSlaves);
  Step('tix.Form.slaves(f)', 'tixForm slaves .!frame => (.!frame.!button)');
  try
    A.Form(['nothing', 1]);
  except
    on E: Exception do Err(E);
  end;
  Step('a.form(nothing=1)',
    'tixForm .!frame.!button -nothing 1 => !_tkinter.TclError: Wrong opti' +
      'on "-nothing".');
end;

procedure TestBalloon;
var
  S: Tkinter.TLabel;
  W: TkTix.TBalloon;
begin
  Open('Balloon');
  S := Tkinter.TLabel.Create(Root, ['text', 'status']);
  Step('s = Label(root, text=''status'')',
    'label .!label -text status => None');
  S.Pack;
  Step('s.pack()', 'pack configure .!label => None');
  W := TkTix.TBalloon.Create(Root, ['statusbar', S, 'initwait', 10]);
  Step('w = tix.Balloon(root, statusbar=s, initwait=10)',
    'tixBalloon .!balloon -statusbar .!label -initwait 10; .!balloon subw' +
      'idget label; .!balloon subwidget message => None');
  R(W);
  Step('str(w)', ' => .!balloon');
  R(W['state']);
  Step('w[''state'']', '.!balloon cget -state => both');
  W['state'] := 'status';
  Step('w[''state''] = ''status''',
    '.!balloon configure -state status => None');
  W.BindWidget(S, ['balloonmsg', 'balloon', 'statusmsg', 'status']);
  Step('w.bind_widget(s, balloonmsg=''balloon'', statusmsg=''status'')',
    '.!balloon bind .!label -balloonmsg balloon -statusmsg status => None');
  R(W.Subwidget('message'));
  Step('w.subwidget(''message'')',
    '.!balloon subwidget message => .!balloon.f2.message');
  R(W.Subs['message']);
  Step('str(w.message)', ' => .!balloon.f2.message');
  R(W.Subs['label']);
  Step('str(w.label)', ' => .!balloon.f1.lab');
  try
    R(W.Subs['nothing']);
  except
    on E: Exception do Err(E);
  end;
  Step('w.nothing', ' => !AttributeError: nothing');
  R(W.SubwidgetsAll);
  Step('w.subwidgets_all()',
    '.!balloon subwidgets -all => (., .!balloon.f1, .!balloon.f1.lab, .!b' +
      'alloon.f2, .!balloon.f2.message)');
  try
    R(W.Subwidget('nothing'));
  except
    on E: Exception do Err(E);
  end;
  Step('w.subwidget(''nothing'')',
    '.!balloon subwidget nothing => !_tkinter.TclError: Subwidget nothing' +
      ' not child of !balloon');
  W.UnbindWidget(S);
  Step('w.unbind_widget(s)', '.!balloon unbind .!label => None');
  W.DestroyWidget;
  Step('w.destroy()', 'destroy .!balloon => None');
end;

procedure TestButtonBoxes;
var
  W: TkTix.TButtonBox;
  S: TkTix.TStdButtonBox;
begin
  Open('Button boxes');
  W := TkTix.TButtonBox.Create(Root, ['orientation', 'horizontal', 'padx',
    3]);
  Step('w = tix.ButtonBox(root, orientation=''horizontal'', padx=3)',
    'tixButtonBox .!buttonbox -orientation horizontal; .!buttonbox config' +
      'ure -padx 3 => None');
  W.Pack;
  Step('w.pack()', 'pack configure .!buttonbox => None');
  R(W.Add('one', ['text', 'One', 'command', @Cb]));
  Step('w.add(''one'', text=''One'', command=cb)',
    '.!buttonbox add one -text One -command <cb>; .!buttonbox subwidget o' +
      'ne => .!buttonbox.one');
  R(W.Add('two', ['text', 'Two', 'underline', 0, 'width', 8]));
  Step('w.add(''two'', text=''Two'', underline=0, width=8)',
    '.!buttonbox add two -text Two -underline 0 -width 8; .!buttonbox sub' +
      'widget two => .!buttonbox.two');
  W.Invoke('one');
  Step('w.invoke(''one'')', 'cb; .!buttonbox invoke one => None');
  W.Invoke('three');
  Step('w.invoke(''three'')', ' => None');
  R(W.Subs['one']);
  Step('str(w.one)', ' => .!buttonbox.one');
  R(W.Subs['one']['text']);
  Step('w.one[''text'']', '.!buttonbox.one cget -text => One');
  R(W.Subwidget('two'));
  Step('w.subwidget(''two'')',
    '.!buttonbox subwidget two => .!buttonbox.two');
  R(W.SubwidgetsAll);
  Step('w.subwidgets_all()',
    '.!buttonbox subwidgets -all => (., .!buttonbox.one, .!buttonbox.two)');
  W.ConfigAll('width', 9);
  Step('w.config_all(''width'', 9)',
    '.!buttonbox subwidgets -all; .!buttonbox configure -width 9; .!butto' +
      'nbox.one configure -width 9; .!buttonbox.two configure -width 9 => N' +
      'one');
  try
    W.ConfigAll('fg', 'red');
  except
    on E: Exception do Err(E);
  end;
  Step('w.config_all(''fg'', ''red'')',
    '.!buttonbox subwidgets -all; .!buttonbox configure -fg red => !_tkin' +
      'ter.TclError: unknown option "-fg"');
  W.ConfigAll('', 'red');
  Step('w.config_all('''', ''red'')', ' => None');
  R(W.Subs['two'].CGet('width'));
  Step('w.two.cget(''width'')', '.!buttonbox.two cget -width => 9');
  try
    R(W.Add('one', []));
  except
    on E: Exception do Err(E);
  end;
  Step('w.add(''one'')',
    '.!buttonbox add one => !_tkinter.TclError: window name "one" already' +
      ' exists in parent');
  S := TkTix.TStdButtonBox.Create(Root);
  Step('s = tix.StdButtonBox(root)',
    'tixStdButtonBox .!stdbuttonbox; .!stdbuttonbox subwidget ok; .!stdbu' +
      'ttonbox subwidget apply; .!stdbuttonbox subwidget cancel; .!stdbutto' +
      'nbox subwidget help => None');
  S.Pack;
  Step('s.pack()', 'pack configure .!stdbuttonbox => None');
  R(S.Subs['ok']['text']);
  Step('s.ok[''text'']', '.!stdbuttonbox.ok cget -text => OK');
  S.Subs['ok']['command'] := @Cb;
  Step('s.ok[''command''] = cb',
    '.!stdbuttonbox.ok configure -command <cb> => None');
  S.Invoke('ok');
  Step('s.invoke(''ok'')', 'cb; .!stdbuttonbox invoke ok => None');
  S.Invoke('nothing');
  Step('s.invoke(''nothing'')', ' => None');
  R(S.SubwidgetsAll);
  Step('s.subwidgets_all()',
    '.!stdbuttonbox subwidgets -all => (., .!stdbuttonbox.ok, .!stdbutton' +
      'box.apply, .!stdbuttonbox.cancel, .!stdbuttonbox.help)');
  try
    S.SetSilent(1);
  except
    on E: Exception do Err(E);
  end;
  Step('s.set_silent(1)',
    'tixSetSilent .!stdbuttonbox 1 => !_tkinter.TclError: unknown option ' +
      '"-disablecallback"');
  S.DestroyWidget;
  Step('s.destroy()',
    'destroy .!stdbuttonbox.ok; destroy .!stdbuttonbox.apply; destroy .!s' +
      'tdbuttonbox.cancel; destroy .!stdbuttonbox.help; destroy .!stdbutton' +
      'box => None');
  W.DestroyWidget;
  Step('w.destroy()',
    'destroy .!buttonbox.one; destroy .!buttonbox.two; destroy .!buttonbo' +
      'x => None');
end;

procedure TestCombobox;
var
  V: Tkinter.TStringVar;
  C, F: TkTix.TComboBox;
begin
  Open('Combobox');
  V := Tkinter.TStringVar.Create(Root, 'b');
  Step('v = StringVar(root, ''b'')', ' => None');
  C := TkTix.TComboBox.Create(Root, ['label', 'Month:', 'dropdown', 1,
    'editable', 1, 'options', 'entry.width 7 label.width 9', 'command',
    @CbArgs, 'variable', V]);
  Step('c = tix.ComboBox(root, label=''Month:'', dropdown=1, editable=1, option' +
    's=''entry.width 7 label.width 9'', command=cbargs, variable=v)',
    'cbargs (b); tixComboBox .!combobox -dropdown 1 -editable 1 -options ' +
      '{entry.width 7 label.width 9}; .!combobox configure -label Month: -c' +
      'ommand <cb> -variable PY_VAR0; trace variable PY_VAR0 w {tixVariable' +
      ':TraceProc .!combobox}; .!combobox subwidget label; .!combobox subwi' +
      'dget entry; .!combobox subwidget arrow; .!combobox subwidget slistbo' +
      'x; .!combobox.shell.slistbox subwidget listbox; .!combobox.shell.sli' +
      'stbox subwidget vsb; .!combobox.shell.slistbox subwidget hsb; .!comb' +
      'obox subwidget tick; .!combobox subwidget cross => None');
  C.Pack;
  Step('c.pack()', 'pack configure .!combobox => None');
  C.Insert('end', 'January');
  Step('c.insert(''end'', ''January'')',
    '.!combobox insert end January => None');
  C.Insert(0, 'December');
  Step('c.insert(0, ''December'')', '.!combobox insert 0 December => None');
  C.AddHistory('May');
  Step('c.add_history(''May'')', '.!combobox addhistory May => None');
  C.AppendHistory('June');
  Step('c.append_history(''June'')', '.!combobox appendhistory June => None');
  C.Pick(1);
  Step('c.pick(1)',
    'cbargs (December); .!combobox pick 1; trace vdelete PY_VAR0 w {tixVa' +
      'riable:TraceProc .!combobox}; trace variable PY_VAR0 w {tixVariable:' +
      'TraceProc .!combobox} => None');
  R(V.Get);
  Step('v.get()', ' => December');
  R(C['value']);
  Step('c[''value'']', '.!combobox cget -value => December');
  C['value'] := 'March';
  Step('c[''value''] = ''March''',
    'cbargs (March); .!combobox configure -value March; trace vdelete PY_' +
      'VAR0 w {tixVariable:TraceProc .!combobox}; trace variable PY_VAR0 w ' +
      '{tixVariable:TraceProc .!combobox} => None');
  R(C.CGet('label'));
  Step('c.cget(''label'')', '.!combobox cget -label => Month:');
  R(C.Subwidget('entry'));
  Step('c.subwidget(''entry'')',
    '.!combobox subwidget entry => .!combobox.frame.entry');
  R((C.Subs['entry'] as Tkinter.TEntry).Get);
  Step('c.entry.get()', '.!combobox.frame.entry get => March');
  R(C.Subs['entry']['width']);
  Step('c.entry[''width'']', '.!combobox.frame.entry cget -width => 7');
  R(C.Subs['slistbox']);
  Step('str(c.slistbox)', ' => .!combobox.shell.slistbox');
  R(((C.Subs['slistbox'] as TScrolledListBox).Subs['listbox'] as
    Tkinter.TListbox).Get(0, 'end'));
  Step('c.slistbox.listbox.get(0, ''end'')',
    '.!combobox.shell.slistbox.listbox get 0 end => (May, December, Janua' +
      'ry, June)');
  R(C.SubwidgetsAll);
  Step('c.subwidgets_all()',
    '.!combobox subwidgets -all => (., .!combobox.frame, .!combobox.frame' +
      '.entry, .!combobox.frame.arrow, .!combobox.label, .!combobox.shell, ' +
      '.!combobox.shell.slistbox, .!combobox.shell.slistbox.listbox, .!comb' +
      'obox.shell.slistbox.hsb, .!combobox.shell.slistbox.vsb)');
  R(C.WinfoChildren);
  Step('c.winfo_children()',
    'winfo children .!combobox => (.!combobox.frame, .!combobox.label, .!' +
      'combobox.shell)');
  R(C.Subs['tick']);
  Step('str(c.tick)', ' => .!combobox.tick');
  F := TkTix.TComboBox.Create(Root, ['name', 'fancy', 'fancy', 1, 'dropdown',
    0, 'history', 1]);
  Step('f = tix.ComboBox(root, name=''fancy'', fancy=1, dropdown=0, history=1)',
    'tixComboBox .fancy -fancy 1 -dropdown 0; .fancy configure -history 1' +
      '; .fancy subwidget label; .fancy subwidget entry; .fancy subwidget a' +
      'rrow; .fancy subwidget slistbox; .fancy.frame.f2.slistbox subwidget ' +
      'listbox; .fancy.frame.f2.slistbox subwidget vsb; .fancy.frame.f2.sli' +
      'stbox subwidget hsb; .fancy subwidget tick; .fancy subwidget cross =' +
      '> None');
  F.Pack;
  Step('f.pack()', 'pack configure .fancy => None');
  R(F.Subs['cross']);
  Step('str(f.cross)', ' => .fancy.cross');
  try
    R(F.Subwidget('cross'));
  except
    on E: Exception do Err(E);
  end;
  Step('f.subwidget(''cross'')',
    '.fancy subwidget cross => !_tkinter.TclError: Subwidget cross not ch' +
      'ild of fancy');
  R(F.SubwidgetsAll);
  Step('f.subwidgets_all()',
    '.fancy subwidgets -all => (., .fancy.frame, .fancy.frame.f1, .fancy.' +
      'frame.f1.entry, .fancy.frame.f1.arrow, .fancy.frame.f1.tick, .fancy.' +
      'frame.f2, .fancy.frame.f2.slistbox, .fancy.frame.f2.slistbox.listbox' +
      ', .fancy.frame.f2.slistbox.hsb, .fancy.frame.f2.slistbox.vsb, .fancy' +
      '.label)');
  F.DestroyWidget;
  Step('f.destroy()',
    'destroy .fancy.label; destroy .fancy.frame.f1.entry; destroy .fancy.' +
      'frame.f1.arrow; destroy .fancy.frame.f1.tick; destroy .fancy.frame.f' +
      '2.slistbox.listbox; destroy .fancy.frame.f2.slistbox.vsb; destroy .f' +
      'ancy.frame.f2.slistbox.hsb; destroy .fancy.frame.f2.slistbox; destro' +
      'y .fancy.cross; destroy .fancy => None');
  try
    C.Configure(['nothing', 1]);
  except
    on E: Exception do Err(E);
  end;
  Step('c.configure(nothing=1)',
    '.!combobox configure -nothing 1 => !_tkinter.TclError: unknown optio' +
      'n "-nothing"');
  C.DestroyWidget;
  Step('c.destroy()',
    'destroy .!combobox.label; destroy .!combobox.frame.entry; destroy .!' +
      'combobox.frame.arrow; destroy .!combobox.shell.slistbox.listbox; des' +
      'troy .!combobox.shell.slistbox.vsb; destroy .!combobox.shell.slistbo' +
      'x.hsb; destroy .!combobox.shell.slistbox; destroy .!combobox.tick; d' +
      'estroy .!combobox.cross; destroy .!combobox; trace vdelete PY_VAR0 w' +
      ' {tixVariable:TraceProc .!combobox} => None');
end;

procedure TestControl;
var
  C: TkTix.TControl;
begin
  Open('Control');
  C := TkTix.TControl.Create(Root, ['label', 'Number', 'integer', 1, 'max',
    5, 'min', 0, 'value', 3]);
  Step('c = tix.Control(root, label=''Number'', integer=1, max=5, min=0, value=' +
    '3)',
    'tixControl .!control; .!control configure -label Number -integer 1 -' +
      'max 5 -min 0 -value 3; .!control subwidget incr; .!control subwidget' +
      ' decr; .!control subwidget label; .!control subwidget entry => None');
  C.Pack;
  Step('c.pack()', 'pack configure .!control => None');
  C.Increment;
  Step('c.increment()', '.!control incr => None');
  R(C['value']);
  Step('c[''value'']', '.!control cget -value => 4');
  C.Increment;
  Step('c.increment()', '.!control incr => None');
  C.Increment;
  Step('c.increment()', '.!control incr => None');
  R(C['value']);
  Step('c[''value'']', '.!control cget -value => 5');
  C.Decrement;
  Step('c.decrement()', '.!control decr => None');
  R(C['value']);
  Step('c[''value'']', '.!control cget -value => 4');
  (C.Subs['entry'] as Tkinter.TEntry).Insert(0, '1');
  Step('c.entry.insert(0, ''1'')',
    '.!control.frame.entry insert 0 1 => None');
  C.Update;
  Step('c.update()', '.!control update => None');
  C.Invoke;
  Step('c.invoke()', '.!control invoke => None');
  R(C['value']);
  Step('c[''value'']', '.!control cget -value => 5');
  R(C.SubwidgetsAll);
  Step('c.subwidgets_all()',
    '.!control subwidgets -all => (., .!control.frame, .!control.frame.en' +
      'try, .!control.frame.incr, .!control.frame.decr, .!control.label)');
  R(C.Subs['label']['text']);
  Step('c.label[''text'']', '.!control.label cget -text => Number');
end;

procedure TestListsOfFiles;
var
  D: TkTix.TDirList;
  T: TkTix.TDirTree;
  B: TkTix.TDirSelectBox;
  G: TkTix.TDirSelectDialog;
begin
  Open('Lists of files');
  D := TkTix.TDirList.Create(Root, ['value', '/usr/share']);
  Step('d = tix.DirList(root, value=''/usr/share'')',
    'tixDirList .!dirlist; .!dirlist configure -value /usr/share; .!dirli' +
      'st subwidget hlist; .!dirlist subwidget vsb; .!dirlist subwidget hsb' +
      ' => None');
  D.Pack;
  Step('d.pack()', 'pack configure .!dirlist => None');
  D.ChDir('/usr');
  Step('d.chdir(''/usr'')', '.!dirlist chdir /usr => None');
  R(D['value']);
  Step('d[''value'']', '.!dirlist cget -value => /usr');
  R(D.Subs['hlist']);
  Step('str(d.hlist)', ' => .!dirlist.f1.hlist');
  R((D.Subs['hlist'] as THList).InfoExists('/usr'));
  Step('d.hlist.info_exists(''/usr'')',
    '.!dirlist.f1.hlist info exists /usr => 1');
  R(D.SubwidgetsAll);
  Step('d.subwidgets_all()',
    '.!dirlist subwidgets -all => (., .!dirlist.f1, .!dirlist.f1.hlist, .' +
      '!dirlist.hsb, .!dirlist.vsb)');
  T := TkTix.TDirTree.Create(Root, ['value', '/']);
  Step('t = tix.DirTree(root, value=''/'')',
    'tixDirTree .!dirtree; .!dirtree configure -value /; .!dirtree subwid' +
      'get hlist; .!dirtree subwidget vsb; .!dirtree subwidget hsb => None');
  T.ChDir('/usr');
  Step('t.chdir(''/usr'')', '.!dirtree chdir /usr => None');
  R(T['value']);
  Step('t[''value'']', '.!dirtree cget -value => /usr');
  R(T.SubwidgetsAll);
  Step('t.subwidgets_all()',
    '.!dirtree subwidgets -all => (., .!dirtree.f1, .!dirtree.f1.hlist, .' +
      '!dirtree.hsb, .!dirtree.vsb)');
  B := TkTix.TDirSelectBox.Create(Root);
  Step('b = tix.DirSelectBox(root)',
    'tixDirSelectBox .!dirselectbox; .!dirselectbox subwidget dirlist; .!' +
      'dirselectbox.dirlist subwidget hlist; .!dirselectbox.dirlist subwidg' +
      'et vsb; .!dirselectbox.dirlist subwidget hsb; .!dirselectbox subwidg' +
      'et dircbx => None');
  R(B.SubwidgetsAll);
  Step('b.subwidgets_all()',
    '.!dirselectbox subwidgets -all => (., .!dirselectbox.dircbx, .!dirse' +
      'lectbox.dirlist, .!dirselectbox.dirlist.f1, .!dirselectbox.dirlist.f' +
      '1.hlist, .!dirselectbox.dirlist.hsb, .!dirselectbox.dirlist.vsb)');
  R(B.Subs['dircbx']);
  Step('str(b.dircbx)', ' => .!dirselectbox.dircbx');
  R((B.Subs['dirlist'] as TDirList).Subs['hlist']);
  Step('str(b.dirlist.hlist)', ' => .!dirselectbox.dirlist.f1.hlist');
  G := TkTix.TDirSelectDialog.Create(Root);
  Step('g = tix.DirSelectDialog(root)',
    'tixDirSelectDialog .!dirselectdialog; .!dirselectdialog subwidget di' +
      'rbox; .!dirselectdialog.dirbox subwidget dirlist; .!dirselectdialog.' +
      'dirbox.dirlist subwidget hlist; .!dirselectdialog.dirbox.dirlist sub' +
      'widget vsb; .!dirselectdialog.dirbox.dirlist subwidget hsb; .!dirsel' +
      'ectdialog.dirbox subwidget dircbx => None');
  G.PopUp;
  Step('g.popup()', '.!dirselectdialog popup => None');
  G.PopDown;
  Step('g.popdown()', '.!dirselectdialog popdown => None');
  R(G.Subs['dirbox']['disablecallback']);
  Step('g.dirbox[''disablecallback'']',
    '.!dirselectdialog.dirbox cget -disablecallback => 0');
  R(G.SubwidgetsAll);
  Step('g.subwidgets_all()',
    '.!dirselectdialog subwidgets -all => (., .!dirselectdialog.dirbox, .' +
      '!dirselectdialog.dirbox.dircbx, .!dirselectdialog.dirbox.dirlist, .!' +
      'dirselectdialog.dirbox.dirlist.f1, .!dirselectdialog.dirbox.dirlist.' +
      'f1.hlist, .!dirselectdialog.dirbox.dirlist.hsb, .!dirselectdialog.di' +
      'rbox.dirlist.vsb)');
  G.DestroyWidget;
  Step('g.destroy()',
    'destroy .!dirselectdialog.dirbox.dirlist.f1.hlist; destroy .!dirsele' +
      'ctdialog.dirbox.dirlist.vsb; destroy .!dirselectdialog.dirbox.dirlis' +
      't.hsb; destroy .!dirselectdialog.dirbox.dirlist; destroy .!dirselect' +
      'dialog.dirbox.dircbx.dircbx.label; destroy .!dirselectdialog.dirbox.' +
      'dircbx.dircbx.entry; destroy .!dirselectdialog.dirbox.dircbx.dircbx.' +
      'arrow; destroy .!dirselectdialog.dirbox.dircbx.dircbx.slistbox.listb' +
      'ox; destroy .!dirselectdialog.dirbox.dircbx.dircbx.slistbox.vsb; des' +
      'troy .!dirselectdialog.dirbox.dircbx.dircbx.slistbox.hsb; destroy .!' +
      'dirselectdialog.dirbox.dircbx.dircbx.slistbox; destroy .!dirselectdi' +
      'alog.dirbox.dircbx.dircbx.tick; destroy .!dirselectdialog.dirbox.dir' +
      'cbx.dircbx.cross; destroy .!dirselectdialog.dirbox.dircbx.dircbx; de' +
      'stroy .!dirselectdialog.dirbox.dircbx; destroy .!dirselectdialog.dir' +
      'box; destroy .!dirselectdialog => None');
end;

procedure TestFileBoxes;
var
  B: TkTix.TFileSelectBox;
  D: TkTix.TFileSelectDialog;
  X: TkTix.TExFileSelectBox;
  E: TkTix.TExFileSelectDialog;
  F: TkTix.TFileEntry;
begin
  Open('File boxes');
  B := TkTix.TFileSelectBox.Create(Root, ['directory', '/usr', 'pattern',
    '*.none']);
  Step('b = tix.FileSelectBox(root, directory=''/usr'', pattern=''*.none'')',
    'tixFileSelectBox .!fileselectbox; .!fileselectbox configure -directo' +
      'ry /usr -pattern *.none; .!fileselectbox subwidget dirlist; .!filese' +
      'lectbox.f2.directory.dirlist subwidget listbox; .!fileselectbox.f2.d' +
      'irectory.dirlist subwidget vsb; .!fileselectbox.f2.directory.dirlist' +
      ' subwidget hsb; .!fileselectbox subwidget filelist; .!fileselectbox.' +
      'f2.file.filelist subwidget listbox; .!fileselectbox.f2.file.filelist' +
      ' subwidget vsb; .!fileselectbox.f2.file.filelist subwidget hsb; .!fi' +
      'leselectbox subwidget filter; .!fileselectbox.f1.filter subwidget la' +
      'bel; .!fileselectbox.f1.filter subwidget entry; .!fileselectbox.f1.f' +
      'ilter subwidget arrow; .!fileselectbox.f1.filter subwidget slistbox;' +
      ' .!fileselectbox.f1.filter.shell.slistbox subwidget listbox; .!files' +
      'electbox.f1.filter.shell.slistbox subwidget vsb; .!fileselectbox.f1.' +
      'filter.shell.slistbox subwidget hsb; .!fileselectbox.f1.filter subwi' +
      'dget tick; .!fileselectbox.f1.filter subwidget cross; .!fileselectbo' +
      'x subwidget selection; .!fileselectbox.f3.selection subwidget label;' +
      ' .!fileselectbox.f3.selection subwidget entry; .!fileselectbox.f3.se' +
      'lection subwidget arrow; .!fileselectbox.f3.selection subwidget slis' +
      'tbox; .!fileselectbox.f3.selection.shell.slistbox subwidget listbox;' +
      ' .!fileselectbox.f3.selection.shell.slistbox subwidget vsb; .!filese' +
      'lectbox.f3.selection.shell.slistbox subwidget hsb; .!fileselectbox.f' +
      '3.selection subwidget tick; .!fileselectbox.f3.selection subwidget c' +
      'ross => None');
  B.Pack;
  Step('b.pack()', 'pack configure .!fileselectbox => None');
  R(B['directory']);
  Step('b[''directory'']', '.!fileselectbox cget -directory => /usr');
  B.ApplyFilter;
  Step('b.apply_filter()', '.!fileselectbox filter => None');
  R(B['pattern']);
  Step('b[''pattern'']', '.!fileselectbox cget -pattern => *.none');
  R(B.SubwidgetsAll);
  Step('b.subwidgets_all()',
    '.!fileselectbox subwidgets -all => (., .!fileselectbox.f1, .!filesel' +
      'ectbox.f1.filter, .!fileselectbox.f1.filter.frame, .!fileselectbox.f' +
      '1.filter.frame.entry, .!fileselectbox.f1.filter.frame.arrow, .!files' +
      'electbox.f1.filter.label, .!fileselectbox.f1.filter.shell, .!filesel' +
      'ectbox.f1.filter.shell.slistbox, .!fileselectbox.f1.filter.shell.sli' +
      'stbox.listbox, .!fileselectbox.f1.filter.shell.slistbox.hsb, .!files' +
      'electbox.f1.filter.shell.slistbox.vsb, .!fileselectbox.f2, .!filesel' +
      'ectbox.f2.directory, .!fileselectbox.f2.directory.dirlist, .!filesel' +
      'ectbox.f2.directory.dirlist.listbox, .!fileselectbox.f2.directory.di' +
      'rlist.hsb, .!fileselectbox.f2.directory.dirlist.vsb, .!fileselectbox' +
      '.f2.file, .!fileselectbox.f2.file.filelist, .!fileselectbox.f2.file.' +
      'filelist.listbox, .!fileselectbox.f2.file.filelist.hsb, .!fileselect' +
      'box.f2.file.filelist.vsb, .!fileselectbox.f3, .!fileselectbox.f3.sel' +
      'ection, .!fileselectbox.f3.selection.frame, .!fileselectbox.f3.selec' +
      'tion.frame.entry, .!fileselectbox.f3.selection.frame.arrow, .!filese' +
      'lectbox.f3.selection.label, .!fileselectbox.f3.selection.shell, .!fi' +
      'leselectbox.f3.selection.shell.slistbox, .!fileselectbox.f3.selectio' +
      'n.shell.slistbox.listbox, .!fileselectbox.f3.selection.shell.slistbo' +
      'x.hsb, .!fileselectbox.f3.selection.shell.slistbox.vsb)');
  R((B.Subs['filelist'] as TScrolledListBox).Subs['listbox']);
  Step('str(b.filelist.listbox)',
    ' => .!fileselectbox.f2.file.filelist.listbox');
  D := TkTix.TFileSelectDialog.Create(Root);
  Step('d = tix.FileSelectDialog(root)',
    'tixFileSelectDialog .!fileselectdialog; .!fileselectdialog subwidget' +
      ' btns; .!fileselectdialog.btns subwidget ok; .!fileselectdialog.btns' +
      ' subwidget apply; .!fileselectdialog.btns subwidget cancel; .!filese' +
      'lectdialog.btns subwidget help; .!fileselectdialog subwidget fsbox; ' +
      '.!fileselectdialog.tframe.fsbox subwidget dirlist; .!fileselectdialo' +
      'g.tframe.fsbox.f2.directory.dirlist subwidget listbox; .!fileselectd' +
      'ialog.tframe.fsbox.f2.directory.dirlist subwidget vsb; .!fileselectd' +
      'ialog.tframe.fsbox.f2.directory.dirlist subwidget hsb; .!fileselectd' +
      'ialog.tframe.fsbox subwidget filelist; .!fileselectdialog.tframe.fsb' +
      'ox.f2.file.filelist subwidget listbox; .!fileselectdialog.tframe.fsb' +
      'ox.f2.file.filelist subwidget vsb; .!fileselectdialog.tframe.fsbox.f' +
      '2.file.filelist subwidget hsb; .!fileselectdialog.tframe.fsbox subwi' +
      'dget filter; .!fileselectdialog.tframe.fsbox.f1.filter subwidget lab' +
      'el; .!fileselectdialog.tframe.fsbox.f1.filter subwidget entry; .!fil' +
      'eselectdialog.tframe.fsbox.f1.filter subwidget arrow; .!fileselectdi' +
      'alog.tframe.fsbox.f1.filter subwidget slistbox; .!fileselectdialog.t' +
      'frame.fsbox.f1.filter.shell.slistbox subwidget listbox; .!fileselect' +
      'dialog.tframe.fsbox.f1.filter.shell.slistbox subwidget vsb; .!filese' +
      'lectdialog.tframe.fsbox.f1.filter.shell.slistbox subwidget hsb; .!fi' +
      'leselectdialog.tframe.fsbox.f1.filter subwidget tick; .!fileselectdi' +
      'alog.tframe.fsbox.f1.filter subwidget cross; .!fileselectdialog.tfra' +
      'me.fsbox subwidget selection; .!fileselectdialog.tframe.fsbox.f3.sel' +
      'ection subwidget label; .!fileselectdialog.tframe.fsbox.f3.selection' +
      ' subwidget entry; .!fileselectdialog.tframe.fsbox.f3.selection subwi' +
      'dget arrow; .!fileselectdialog.tframe.fsbox.f3.selection subwidget s' +
      'listbox; .!fileselectdialog.tframe.fsbox.f3.selection.shell.slistbox' +
      ' subwidget listbox; .!fileselectdialog.tframe.fsbox.f3.selection.she' +
      'll.slistbox subwidget vsb; .!fileselectdialog.tframe.fsbox.f3.select' +
      'ion.shell.slistbox subwidget hsb; .!fileselectdialog.tframe.fsbox.f3' +
      '.selection subwidget tick; .!fileselectdialog.tframe.fsbox.f3.select' +
      'ion subwidget cross => None');
  D.PopUp;
  Step('d.popup()', '.!fileselectdialog popup => None');
  D.PopDown;
  Step('d.popdown()', '.!fileselectdialog popdown => None');
  R(D.SubwidgetsAll);
  Step('d.subwidgets_all()',
    '.!fileselectdialog subwidgets -all => (., .!fileselectdialog.btns, .' +
      '!fileselectdialog.btns.ok, .!fileselectdialog.btns.apply, .!filesele' +
      'ctdialog.btns.cancel, .!fileselectdialog.btns.help, .!fileselectdial' +
      'og.tframe, .!fileselectdialog.tframe.fsbox, .!fileselectdialog.tfram' +
      'e.fsbox.f1, .!fileselectdialog.tframe.fsbox.f1.filter, .!fileselectd' +
      'ialog.tframe.fsbox.f1.filter.frame, .!fileselectdialog.tframe.fsbox.' +
      'f1.filter.frame.entry, .!fileselectdialog.tframe.fsbox.f1.filter.fra' +
      'me.arrow, .!fileselectdialog.tframe.fsbox.f1.filter.label, .!filesel' +
      'ectdialog.tframe.fsbox.f1.filter.shell, .!fileselectdialog.tframe.fs' +
      'box.f1.filter.shell.slistbox, .!fileselectdialog.tframe.fsbox.f1.fil' +
      'ter.shell.slistbox.listbox, .!fileselectdialog.tframe.fsbox.f1.filte' +
      'r.shell.slistbox.hsb, .!fileselectdialog.tframe.fsbox.f1.filter.shel' +
      'l.slistbox.vsb, .!fileselectdialog.tframe.fsbox.f2, .!fileselectdial' +
      'og.tframe.fsbox.f2.directory, .!fileselectdialog.tframe.fsbox.f2.dir' +
      'ectory.dirlist, .!fileselectdialog.tframe.fsbox.f2.directory.dirlist' +
      '.listbox, .!fileselectdialog.tframe.fsbox.f2.directory.dirlist.hsb, ' +
      '.!fileselectdialog.tframe.fsbox.f2.directory.dirlist.vsb, .!filesele' +
      'ctdialog.tframe.fsbox.f2.file, .!fileselectdialog.tframe.fsbox.f2.fi' +
      'le.filelist, .!fileselectdialog.tframe.fsbox.f2.file.filelist.listbo' +
      'x, .!fileselectdialog.tframe.fsbox.f2.file.filelist.hsb, .!fileselec' +
      'tdialog.tframe.fsbox.f2.file.filelist.vsb, .!fileselectdialog.tframe' +
      '.fsbox.f3, .!fileselectdialog.tframe.fsbox.f3.selection, .!fileselec' +
      'tdialog.tframe.fsbox.f3.selection.frame, .!fileselectdialog.tframe.f' +
      'sbox.f3.selection.frame.entry, .!fileselectdialog.tframe.fsbox.f3.se' +
      'lection.frame.arrow, .!fileselectdialog.tframe.fsbox.f3.selection.la' +
      'bel, .!fileselectdialog.tframe.fsbox.f3.selection.shell, .!fileselec' +
      'tdialog.tframe.fsbox.f3.selection.shell.slistbox, .!fileselectdialog' +
      '.tframe.fsbox.f3.selection.shell.slistbox.listbox, .!fileselectdialo' +
      'g.tframe.fsbox.f3.selection.shell.slistbox.hsb, .!fileselectdialog.t' +
      'frame.fsbox.f3.selection.shell.slistbox.vsb)');
  R((D.Subs['btns'] as TStdButtonBox).Subs['apply']);
  Step('str(d.btns.apply)', ' => .!fileselectdialog.btns.apply');
  R(D.Subs['fsbox']['pattern']);
  Step('d.fsbox[''pattern'']',
    '.!fileselectdialog.tframe.fsbox cget -pattern => *');
  X := TkTix.TExFileSelectBox.Create(Root, ['directory', '/usr']);
  Step('x = tix.ExFileSelectBox(root, directory=''/usr'')',
    'tixExFileSelectBox .!exfileselectbox; .!exfileselectbox configure -d' +
      'irectory /usr; .!exfileselectbox subwidget cancel; .!exfileselectbox' +
      ' subwidget ok; .!exfileselectbox subwidget hidden; .!exfileselectbox' +
      ' subwidget types; .!exfileselectbox.lf.types subwidget label; .!exfi' +
      'leselectbox.lf.types subwidget entry; .!exfileselectbox.lf.types sub' +
      'widget arrow; .!exfileselectbox.lf.types subwidget slistbox; .!exfil' +
      'eselectbox.lf.types.shell.slistbox subwidget listbox; .!exfileselect' +
      'box.lf.types.shell.slistbox subwidget vsb; .!exfileselectbox.lf.type' +
      's.shell.slistbox subwidget hsb; .!exfileselectbox.lf.types subwidget' +
      ' tick; .!exfileselectbox.lf.types subwidget cross; .!exfileselectbox' +
      ' subwidget dir; .!exfileselectbox.lf.pane.1.dir subwidget label; .!e' +
      'xfileselectbox.lf.pane.1.dir subwidget entry; .!exfileselectbox.lf.p' +
      'ane.1.dir subwidget arrow; .!exfileselectbox.lf.pane.1.dir subwidget' +
      ' slistbox; .!exfileselectbox.lf.pane.1.dir.shell.slistbox subwidget ' +
      'listbox; .!exfileselectbox.lf.pane.1.dir.shell.slistbox subwidget vs' +
      'b; .!exfileselectbox.lf.pane.1.dir.shell.slistbox subwidget hsb; .!e' +
      'xfileselectbox.lf.pane.1.dir subwidget tick; .!exfileselectbox.lf.pa' +
      'ne.1.dir subwidget cross; .!exfileselectbox subwidget dirlist; .!exf' +
      'ileselectbox.lf.pane.1.dirlist subwidget hlist; .!exfileselectbox.lf' +
      '.pane.1.dirlist subwidget vsb; .!exfileselectbox.lf.pane.1.dirlist s' +
      'ubwidget hsb; .!exfileselectbox subwidget file; .!exfileselectbox.lf' +
      '.pane.2.file subwidget label; .!exfileselectbox.lf.pane.2.file subwi' +
      'dget entry; .!exfileselectbox.lf.pane.2.file subwidget arrow; .!exfi' +
      'leselectbox.lf.pane.2.file subwidget slistbox; .!exfileselectbox.lf.' +
      'pane.2.file.shell.slistbox subwidget listbox; .!exfileselectbox.lf.p' +
      'ane.2.file.shell.slistbox subwidget vsb; .!exfileselectbox.lf.pane.2' +
      '.file.shell.slistbox subwidget hsb; .!exfileselectbox.lf.pane.2.file' +
      ' subwidget tick; .!exfileselectbox.lf.pane.2.file subwidget cross; .' +
      '!exfileselectbox subwidget filelist; .!exfileselectbox.lf.pane.2.fil' +
      'elist subwidget listbox; .!exfileselectbox.lf.pane.2.filelist subwid' +
      'get vsb; .!exfileselectbox.lf.pane.2.filelist subwidget hsb => None');
  X.Filter;
  Step('x.filter()', '.!exfileselectbox filter => None');
  R(X['directory']);
  Step('x[''directory'']', '.!exfileselectbox cget -directory => /usr');
  R(X.SubwidgetsAll);
  Step('x.subwidgets_all()',
    '.!exfileselectbox subwidgets -all => (., .!exfileselectbox.lf, .!exf' +
      'ileselectbox.lf.pane, .!exfileselectbox.lf.pane.1, .!exfileselectbox' +
      '.lf.pane.1.dir, .!exfileselectbox.lf.pane.1.dir.frame, .!exfileselec' +
      'tbox.lf.pane.1.dir.frame.entry, .!exfileselectbox.lf.pane.1.dir.fram' +
      'e.arrow, .!exfileselectbox.lf.pane.1.dir.label, .!exfileselectbox.lf' +
      '.pane.1.dir.shell, .!exfileselectbox.lf.pane.1.dir.shell.slistbox, .' +
      '!exfileselectbox.lf.pane.1.dir.shell.slistbox.listbox, .!exfileselec' +
      'tbox.lf.pane.1.dir.shell.slistbox.hsb, .!exfileselectbox.lf.pane.1.d' +
      'ir.shell.slistbox.vsb, .!exfileselectbox.lf.pane.1.dirlist, .!exfile' +
      'selectbox.lf.pane.1.dirlist.f1, .!exfileselectbox.lf.pane.1.dirlist.' +
      'f1.hlist, .!exfileselectbox.lf.pane.1.dirlist.hsb, .!exfileselectbox' +
      '.lf.pane.1.dirlist.vsb, .!exfileselectbox.lf.pane.2, .!exfileselectb' +
      'ox.lf.pane.2.file, .!exfileselectbox.lf.pane.2.file.frame, .!exfiles' +
      'electbox.lf.pane.2.file.frame.entry, .!exfileselectbox.lf.pane.2.fil' +
      'e.frame.arrow, .!exfileselectbox.lf.pane.2.file.label, .!exfileselec' +
      'tbox.lf.pane.2.file.shell, .!exfileselectbox.lf.pane.2.file.shell.sl' +
      'istbox, .!exfileselectbox.lf.pane.2.file.shell.slistbox.listbox, .!e' +
      'xfileselectbox.lf.pane.2.file.shell.slistbox.hsb, .!exfileselectbox.' +
      'lf.pane.2.file.shell.slistbox.vsb, .!exfileselectbox.lf.pane.2.filel' +
      'ist, .!exfileselectbox.lf.pane.2.filelist.listbox, .!exfileselectbox' +
      '.lf.pane.2.filelist.hsb, .!exfileselectbox.lf.pane.2.filelist.vsb, .' +
      '!exfileselectbox.lf.types, .!exfileselectbox.lf.types.frame, .!exfil' +
      'eselectbox.lf.types.frame.entry, .!exfileselectbox.lf.types.frame.ar' +
      'row, .!exfileselectbox.lf.types.label, .!exfileselectbox.lf.types.sh' +
      'ell, .!exfileselectbox.lf.types.shell.slistbox, .!exfileselectbox.lf' +
      '.types.shell.slistbox.listbox, .!exfileselectbox.lf.types.shell.slis' +
      'tbox.hsb, .!exfileselectbox.lf.types.shell.slistbox.vsb, .!exfilesel' +
      'ectbox.bf, .!exfileselectbox.bf.ok, .!exfileselectbox.bf.cancel, .!e' +
      'xfileselectbox.bf.hidden)');
  (X.Subs['hidden'] as Tkinter.TCheckbutton).Select;
  Step('x.hidden.select()', '.!exfileselectbox.bf.hidden select => None');
  E := TkTix.TExFileSelectDialog.Create(Root);
  Step('e = tix.ExFileSelectDialog(root)',
    'tixExFileSelectDialog .!exfileselectdialog; .!exfileselectdialog sub' +
      'widget fsbox; .!exfileselectdialog.fsbox subwidget cancel; .!exfiles' +
      'electdialog.fsbox subwidget ok; .!exfileselectdialog.fsbox subwidget' +
      ' hidden; .!exfileselectdialog.fsbox subwidget types; .!exfileselectd' +
      'ialog.fsbox.lf.types subwidget label; .!exfileselectdialog.fsbox.lf.' +
      'types subwidget entry; .!exfileselectdialog.fsbox.lf.types subwidget' +
      ' arrow; .!exfileselectdialog.fsbox.lf.types subwidget slistbox; .!ex' +
      'fileselectdialog.fsbox.lf.types.shell.slistbox subwidget listbox; .!' +
      'exfileselectdialog.fsbox.lf.types.shell.slistbox subwidget vsb; .!ex' +
      'fileselectdialog.fsbox.lf.types.shell.slistbox subwidget hsb; .!exfi' +
      'leselectdialog.fsbox.lf.types subwidget tick; .!exfileselectdialog.f' +
      'sbox.lf.types subwidget cross; .!exfileselectdialog.fsbox subwidget ' +
      'dir; .!exfileselectdialog.fsbox.lf.pane.1.dir subwidget label; .!exf' +
      'ileselectdialog.fsbox.lf.pane.1.dir subwidget entry; .!exfileselectd' +
      'ialog.fsbox.lf.pane.1.dir subwidget arrow; .!exfileselectdialog.fsbo' +
      'x.lf.pane.1.dir subwidget slistbox; .!exfileselectdialog.fsbox.lf.pa' +
      'ne.1.dir.shell.slistbox subwidget listbox; .!exfileselectdialog.fsbo' +
      'x.lf.pane.1.dir.shell.slistbox subwidget vsb; .!exfileselectdialog.f' +
      'sbox.lf.pane.1.dir.shell.slistbox subwidget hsb; .!exfileselectdialo' +
      'g.fsbox.lf.pane.1.dir subwidget tick; .!exfileselectdialog.fsbox.lf.' +
      'pane.1.dir subwidget cross; .!exfileselectdialog.fsbox subwidget dir' +
      'list; .!exfileselectdialog.fsbox.lf.pane.1.dirlist subwidget listbox' +
      '; .!exfileselectdialog.fsbox.lf.pane.1.dirlist subwidget vsb; .!exfi' +
      'leselectdialog.fsbox.lf.pane.1.dirlist subwidget hsb; .!exfileselect' +
      'dialog.fsbox subwidget file; .!exfileselectdialog.fsbox.lf.pane.2.fi' +
      'le subwidget label; .!exfileselectdialog.fsbox.lf.pane.2.file subwid' +
      'get entry; .!exfileselectdialog.fsbox.lf.pane.2.file subwidget arrow' +
      '; .!exfileselectdialog.fsbox.lf.pane.2.file subwidget slistbox; .!ex' +
      'fileselectdialog.fsbox.lf.pane.2.file.shell.slistbox subwidget listb' +
      'ox; .!exfileselectdialog.fsbox.lf.pane.2.file.shell.slistbox subwidg' +
      'et vsb; .!exfileselectdialog.fsbox.lf.pane.2.file.shell.slistbox sub' +
      'widget hsb; .!exfileselectdialog.fsbox.lf.pane.2.file subwidget tick' +
      '; .!exfileselectdialog.fsbox.lf.pane.2.file subwidget cross; .!exfil' +
      'eselectdialog.fsbox subwidget filelist; .!exfileselectdialog.fsbox.l' +
      'f.pane.2.filelist subwidget listbox; .!exfileselectdialog.fsbox.lf.p' +
      'ane.2.filelist subwidget vsb; .!exfileselectdialog.fsbox.lf.pane.2.f' +
      'ilelist subwidget hsb => None');
  E.PopUp;
  Step('e.popup()',
    '.!exfileselectdialog popup; raise .!fileselectdialog => None');
  E.PopDown;
  Step('e.popdown()', '.!exfileselectdialog popdown => None');
  R((E.Subs['fsbox'] as TExFileSelectBox).Subs['dirlist']);
  Step('str(e.fsbox.dirlist)',
    ' => .!exfileselectdialog.fsbox.lf.pane.1.dirlist');
  R(E.SubwidgetsAll);
  Step('e.subwidgets_all()',
    '.!exfileselectdialog subwidgets -all => (., .!exfileselectdialog.fsb' +
      'ox, .!exfileselectdialog.fsbox.lf, .!exfileselectdialog.fsbox.lf.pan' +
      'e, .!exfileselectdialog.fsbox.lf.pane.1, .!exfileselectdialog.fsbox.' +
      'lf.pane.1.dir, .!exfileselectdialog.fsbox.lf.pane.1.dir.frame, .!exf' +
      'ileselectdialog.fsbox.lf.pane.1.dir.frame.entry, .!exfileselectdialo' +
      'g.fsbox.lf.pane.1.dir.frame.arrow, .!exfileselectdialog.fsbox.lf.pan' +
      'e.1.dir.label, .!exfileselectdialog.fsbox.lf.pane.1.dir.shell, .!exf' +
      'ileselectdialog.fsbox.lf.pane.1.dir.shell.slistbox, .!exfileselectdi' +
      'alog.fsbox.lf.pane.1.dir.shell.slistbox.listbox, .!exfileselectdialo' +
      'g.fsbox.lf.pane.1.dir.shell.slistbox.hsb, .!exfileselectdialog.fsbox' +
      '.lf.pane.1.dir.shell.slistbox.vsb, .!exfileselectdialog.fsbox.lf.pan' +
      'e.1.dirlist, .!exfileselectdialog.fsbox.lf.pane.1.dirlist.hsb, .!exf' +
      'ileselectdialog.fsbox.lf.pane.1.dirlist.vsb, .!exfileselectdialog.fs' +
      'box.lf.pane.2, .!exfileselectdialog.fsbox.lf.pane.2.file, .!exfilese' +
      'lectdialog.fsbox.lf.pane.2.file.frame, .!exfileselectdialog.fsbox.lf' +
      '.pane.2.file.frame.entry, .!exfileselectdialog.fsbox.lf.pane.2.file.' +
      'frame.arrow, .!exfileselectdialog.fsbox.lf.pane.2.file.label, .!exfi' +
      'leselectdialog.fsbox.lf.pane.2.file.shell, .!exfileselectdialog.fsbo' +
      'x.lf.pane.2.file.shell.slistbox, .!exfileselectdialog.fsbox.lf.pane.' +
      '2.file.shell.slistbox.listbox, .!exfileselectdialog.fsbox.lf.pane.2.' +
      'file.shell.slistbox.hsb, .!exfileselectdialog.fsbox.lf.pane.2.file.s' +
      'hell.slistbox.vsb, .!exfileselectdialog.fsbox.lf.pane.2.filelist, .!' +
      'exfileselectdialog.fsbox.lf.pane.2.filelist.listbox, .!exfileselectd' +
      'ialog.fsbox.lf.pane.2.filelist.hsb, .!exfileselectdialog.fsbox.lf.pa' +
      'ne.2.filelist.vsb, .!exfileselectdialog.fsbox.lf.types, .!exfilesele' +
      'ctdialog.fsbox.lf.types.frame, .!exfileselectdialog.fsbox.lf.types.f' +
      'rame.entry, .!exfileselectdialog.fsbox.lf.types.frame.arrow, .!exfil' +
      'eselectdialog.fsbox.lf.types.label, .!exfileselectdialog.fsbox.lf.ty' +
      'pes.shell, .!exfileselectdialog.fsbox.lf.types.shell.slistbox, .!exf' +
      'ileselectdialog.fsbox.lf.types.shell.slistbox.listbox, .!exfileselec' +
      'tdialog.fsbox.lf.types.shell.slistbox.hsb, .!exfileselectdialog.fsbo' +
      'x.lf.types.shell.slistbox.vsb, .!exfileselectdialog.fsbox.bf, .!exfi' +
      'leselectdialog.fsbox.bf.ok, .!exfileselectdialog.fsbox.bf.cancel, .!' +
      'exfileselectdialog.fsbox.bf.hidden)');
  F := TkTix.TFileEntry.Create(Root, ['label', 'File:', 'dialogtype',
    'tixFileSelectDialog', 'variable', 'name']);
  Step('f = tix.FileEntry(root, label=''File:'', dialogtype=''tixFileSelectDial' +
    'og'', variable=''name'')',
    'tixFileEntry .!fileentry -dialogtype tixFileSelectDialog; .!fileentr' +
      'y configure -label File: -variable name; trace variable name w {tixV' +
      'ariable:TraceProc .!fileentry}; .!fileentry subwidget button; .!file' +
      'entry subwidget entry => None');
  F.Pack;
  Step('f.pack()', 'pack configure .!fileentry => None');
  (F.Subs['entry'] as Tkinter.TEntry).Insert(0, '/tmp/x');
  Step('f.entry.insert(0, ''/tmp/x'')',
    '.!fileentry.frame.entry insert 0 /tmp/x => None');
  F.Invoke;
  Step('f.invoke()',
    '.!fileentry invoke; trace vdelete name w {tixVariable:TraceProc .!fi' +
      'leentry}; trace variable name w {tixVariable:TraceProc .!fileentry} ' +
      '=> None');
  R(Root.GetVar('name'));
  Step('root.getvar(''name'')', ' => /tmp/x');
  R(F.SubwidgetsAll);
  Step('f.subwidgets_all()',
    '.!fileentry subwidgets -all => (., .!fileentry.frame, .!fileentry.fr' +
      'ame.entry, .!fileentry.frame.button)');
end;

procedure TestHlist;
var
  H: TkTix.THList;
begin
  Open('Hlist');
  H := TkTix.THList.Create(Root, ['columns', 3, 'header', 1, 'separator',
    '.', 'width', 40, 'height', 10, 'browsecmd', @CbArgs]);
  Step('h = tix.HList(root, columns=3, header=1, separator=''.'', width=40, hei' +
    'ght=10, browsecmd=cbargs)',
    'tixHList .!hlist -columns 3; .!hlist configure -header 1 -separator ' +
      '. -width 40 -height 10 -browsecmd <cb> => None');
  H.Pack;
  Step('h.pack()', 'pack configure .!hlist => None');
  R(H.Add('a', ['text', 'first']));
  Step('h.add(''a'', text=''first'')', '.!hlist add a -text first => a');
  R(H.Add('a.b', ['itemtype', 'text', 'text', 'second', 'data', 'my data']));
  Step('h.add(''a.b'', itemtype=''text'', text=''second'', data=''my data'')',
    '.!hlist add a.b -itemtype text -text second -data {my data} => a.b');
  R(H.Add('a.c'));
  Step('h.add(''a.c'')', '.!hlist add a.c => a.c');
  try
    R(H.Add('a'));
  except
    on E: Exception do Err(E);
  end;
  Step('h.add(''a'')',
    '.!hlist add a => !_tkinter.TclError: element "a" already exists');
  R(H.AddChild('a', ['text', 'child']));
  Step('h.add_child(''a'', text=''child'')',
    '.!hlist addchild a -text child => a.2');
  R(H.AddChild('', ['text', 'top']));
  Step('h.add_child(text=''top'')', '.!hlist addchild {} -text top => 1');
  try
    R(H.Add('x.y.z'));
  except
    on E: Exception do Err(E);
  end;
  Step('h.add(''x.y.z'')',
    '.!hlist add x.y.z => !_tkinter.TclError: parent element "x.y" does n' +
      'ot exist');
  R(H.InfoChildren);
  Step('h.info_children()', '.!hlist info children => (a, 1)');
  R(H.InfoChildren('a'));
  Step('h.info_children(''a'')',
    '.!hlist info children a => (a.b, a.c, a.2)');
  R(H.InfoData('a.b'));
  Step('h.info_data(''a.b'')', '.!hlist info data a.b => my data');
  R(H.InfoExists('a.b'));
  Step('h.info_exists(''a.b'')', '.!hlist info exists a.b => 1');
  R(H.InfoExists('q'));
  Step('h.info_exists(''q'')', '.!hlist info exists q => 0');
  R(H.InfoParent('a.b'));
  Step('h.info_parent(''a.b'')', '.!hlist info parent a.b => a');
  R(H.InfoNext('a'));
  Step('h.info_next(''a'')', '.!hlist info next a => a.b');
  R(H.InfoPrev('a.b'));
  Step('h.info_prev(''a.b'')', '.!hlist info prev a.b => a');
  R(H.InfoPrev('a'));
  Step('h.info_prev(''a'')', '.!hlist info prev a => ''''');
  R(H.InfoHidden('a.b'));
  Step('h.info_hidden(''a.b'')', '.!hlist info hidden a.b => 0');
  H.HideEntry('a.b');
  Step('h.hide_entry(''a.b'')', '.!hlist hide entry a.b => None');
  R(H.InfoHidden('a.b'));
  Step('h.info_hidden(''a.b'')', '.!hlist info hidden a.b => 1');
  H.ShowEntry('a.b');
  Step('h.show_entry(''a.b'')', '.!hlist show entry a.b => ''''');
  R(H.EntryCGet('a', '-text'));
  Step('h.entrycget(''a'', ''-text'')', '.!hlist entrycget a -text => first');
  H.EntryConfigure('a', ['text', 'changed']);
  Step('h.entryconfigure(''a'', text=''changed'')',
    '.!hlist entryconfigure a -text changed => None');
  R(H.EntryConfigure('a')['text']);
  Step('h.entryconfigure(''a'', None)[''text'']',
    '.!hlist entryconfigure a => (text, text, Text, '''', changed)');
  H.ItemCreate('a', 1, ['text', 'second column']);
  Step('h.item_create(''a'', 1, text=''second column'')',
    '.!hlist item create a 1 -text {second column} => None');
  R(H.ItemExists('a', 1));
  Step('h.item_exists(''a'', 1)', '.!hlist item exists a 1 => 1');
  R(H.ItemExists('a', 2));
  Step('h.item_exists(''a'', 2)', '.!hlist item exists a 2 => 0');
  R(H.ItemCGet('a', 1, '-text'));
  Step('h.item_cget(''a'', 1, ''-text'')',
    '.!hlist item cget a 1 -text => second column');
  H.ItemConfigure('a', 1, ['text', 'other']);
  Step('h.item_configure(''a'', 1, text=''other'')',
    '.!hlist item configure a 1 -text other => None');
  R(H.ItemConfigure('a', 1)['text']);
  Step('h.item_configure(''a'', 1, None)[''text'']',
    '.!hlist item configure a 1 => (text, text, Text, '''', other)');
  H.ItemDelete('a', 1);
  Step('h.item_delete(''a'', 1)', '.!hlist item delete a 1 => None');
  R(H.ItemExists('a', 1));
  Step('h.item_exists(''a'', 1)', '.!hlist item exists a 1 => 0');
  H.HeaderCreate(0, ['text', 'Name']);
  Step('h.header_create(0, text=''Name'')',
    '.!hlist header create 0 -text Name => None');
  R(H.HeaderExists(0));
  Step('h.header_exists(0)', '.!hlist header exist 0 => True');
  R(H.HeaderExist(1));
  Step('h.header_exist(1)', '.!hlist header exist 1 => False');
  H.HeaderConfigure(0, ['text', 'Names']);
  Step('h.header_configure(0, text=''Names'')',
    '.!hlist header configure 0 -text Names => None');
  R(H.HeaderConfigure(0)['text']);
  Step('h.header_configure(0, None)[''text'']',
    '.!hlist header configure 0 => (text, text, Text, '''', Names)');
  R(H.HeaderCGet(0, '-text'));
  Step('h.header_cget(0, ''-text'')', '.!hlist header cget 0 -text => Names');
  H.HeaderDelete(0);
  Step('h.header_delete(0)', '.!hlist header delete 0 => None');
  try
    R(H.HeaderCGet(0, '-text'));
  except
    on E: Exception do Err(E);
  end;
  Step('h.header_cget(0, ''-text'')',
    '.!hlist header cget 0 -text => !_tkinter.TclError: Column "0" does n' +
      'ot have a header');
  H.IndicatorCreate('a', ['itemtype', 'text', 'text', '+']);
  Step('h.indicator_create(''a'', itemtype=''text'', text=''+'')',
    '.!hlist indicator create a -itemtype text -text + => None');
  R(H.IndicatorExists('a'));
  Step('h.indicator_exists(''a'')', '.!hlist indicator exists a => 1');
  R(H.IndicatorExists('a.b'));
  Step('h.indicator_exists(''a.b'')', '.!hlist indicator exists a.b => 0');
  H.IndicatorConfigure('a', ['text', '-']);
  Step('h.indicator_configure(''a'', text=''-'')',
    '.!hlist indicator configure a -text - => None');
  R(H.IndicatorConfigure('a')['text']);
  Step('h.indicator_configure(''a'', None)[''text'']',
    '.!hlist indicator configure a => (text, text, Text, '''', -)');
  R(H.IndicatorCGet('a', '-text'));
  Step('h.indicator_cget(''a'', ''-text'')',
    '.!hlist indicator cget a -text => -');
  H.IndicatorDelete('a');
  Step('h.indicator_delete(''a'')', '.!hlist indicator delete a => None');
  H.ColumnWidth(0, 100);
  Step('h.column_width(0, 100)', '.!hlist column width 0 100 => ''''');
  R(H.ColumnWidth(0));
  Step('h.column_width(0)', '.!hlist column width 0 => 100');
  H.ColumnWidthChars(0, 5);
  Step('h.column_width(0, chars=5)',
    '.!hlist column width 0 -char 5 => ''''');
  H.ColumnWidth(0, '');
  Step('h.column_width(0, '''')', '.!hlist column width 0 {} => ''''');
  H.AnchorSet('a');
  Step('h.anchor_set(''a'')', '.!hlist anchor set a => None');
  R(H.InfoAnchor);
  Step('h.info_anchor()', '.!hlist info anchor => a');
  H.AnchorClear;
  Step('h.anchor_clear()', '.!hlist anchor clear => None');
  R(H.InfoAnchor);
  Step('h.info_anchor()', '.!hlist info anchor => ''''');
  H.DragSiteSet('a');
  Step('h.dragsite_set(''a'')', '.!hlist dragsite set a => None');
  R(H.InfoDragSite);
  Step('h.info_dragsite()', '.!hlist info dragsite => a');
  H.DragSiteClear;
  Step('h.dragsite_clear()', '.!hlist dragsite clear => None');
  H.DropSiteSet('a.b');
  Step('h.dropsite_set(''a.b'')', '.!hlist dropsite set a.b => None');
  R(H.InfoDropSite);
  Step('h.info_dropsite()', '.!hlist info dropsite => a.b');
  H.DropSiteClear;
  Step('h.dropsite_clear()', '.!hlist dropsite clear => None');
  R(H.InfoDropSite);
  Step('h.info_dropsite()', '.!hlist info dropsite => ''''');
  H.SelectionSet('a');
  Step('h.selection_set(''a'')', '.!hlist selection set a => None');
  R(H.InfoSelection);
  Step('h.info_selection()', '.!hlist info selection => (a)');
  H.SelectionSet('a', 'a.c');
  Step('h.selection_set(''a'', ''a.c'')',
    '.!hlist selection set a a.c => None');
  R(H.InfoSelection);
  Step('h.info_selection()', '.!hlist info selection => (a, a.b, a.c)');
  R(H.SelectionIncludes('a.b'));
  Step('h.selection_includes(''a.b'')',
    '.!hlist selection includes a.b => 1');
  H.SelectionClear('a');
  Step('h.tk.call(h, ''selection'', ''clear'', ''a'')',
    '.!hlist selection clear a => ''''');
  R(H.InfoSelection);
  Step('h.info_selection()', '.!hlist info selection => (a.b, a.c)');
  H.SelectionClear;
  Step('h.selection_clear()', '.!hlist selection clear => None');
  R(H.InfoSelection);
  Step('h.info_selection()', '.!hlist info selection => (a.b, a.c)');
  Root.Update;
  Step('root.update()', ' => None');
  R(Length(H.InfoBBox('a')) = 4);
  Step('h.info_bbox(''a'') is not None', '.!hlist info bbox a => True');
  R(H.Nearest(30));
  Step('h.nearest(30)', '.!hlist nearest 30 => a.b');
  H.See('a.c');
  Step('h.see(''a.c'')', '.!hlist see a.c => None');
  H.YViewMoveTo(0.5);
  Step('h.yview_moveto(0.5)', '.!hlist yview moveto 0.5 => None');
  H.DeleteEntry('a.b');
  Step('h.delete_entry(''a.b'')', '.!hlist delete entry a.b => None');
  H.DeleteSiblings('a.c');
  Step('h.delete_siblings(''a.c'')', '.!hlist delete siblings a.c => None');
  R(H.InfoChildren('a'));
  Step('h.info_children(''a'')', '.!hlist info children a => (a.c)');
  H.DeleteOffsprings('a');
  Step('h.delete_offsprings(''a'')', '.!hlist delete offsprings a => None');
  R(H.InfoChildren('a'));
  Step('h.info_children(''a'')', '.!hlist info children a => ()');
  H.DeleteAll;
  Step('h.delete_all()', '.!hlist delete all => None');
  R(H.InfoChildren);
  Step('h.info_children()', '.!hlist info children => ()');
  try
    H.DeleteEntry('a');
  except
    on E: Exception do Err(E);
  end;
  Step('h.delete_entry(''a'')',
    '.!hlist delete entry a => !_tkinter.TclError: Entry "a" not found');
end;

procedure TestTlist;
var
  T: TkTix.TTList;
begin
  Open('Tlist');
  T := TkTix.TTList.Create(Root, ['height', 5, 'orient', 'vertical',
    'selectmode', 'extended']);
  Step('t = tix.TList(root, height=5, orient=''vertical'', selectmode=''extende' +
    'd'')',
    'tixTList .!tlist; .!tlist configure -height 5 -orient vertical -sele' +
      'ctmode extended => None');
  T.Pack;
  Step('t.pack()', 'pack configure .!tlist => None');
  T.Insert('end', ['text', 'zero']);
  Step('t.insert(''end'', text=''zero'')',
    '.!tlist insert end -text zero => None');
  T.Insert('end', ['itemtype', 'text', 'text', 'one']);
  Step('t.insert(''end'', itemtype=''text'', text=''one'')',
    '.!tlist insert end -itemtype text -text one => None');
  T.Insert(0, ['text', 'first']);
  Step('t.insert(0, text=''first'')', '.!tlist insert 0 -text first => None');
  T.Insert('end', ['text', 'last']);
  Step('t.insert(''end'', text=''last'')',
    '.!tlist insert end -text last => None');
  R(T.InfoSize);
  Step('t.info_size()', '.!tlist info size => 4');
  R(T.InfoActive);
  Step('t.info_active() or -1', '.!tlist info active => -1');
  T.ActiveSet(1);
  Step('t.active_set(1)', '.!tlist active set 1 => None');
  R(T.InfoActive);
  Step('t.info_active()', '.!tlist info active => 1');
  T.ActiveClear;
  Step('t.active_clear()', '.!tlist active clear => None');
  T.AnchorSet(2);
  Step('t.anchor_set(2)', '.!tlist anchor set 2 => None');
  R(T.InfoAnchor);
  Step('t.info_anchor()', '.!tlist info anchor => 2');
  T.AnchorClear;
  Step('t.anchor_clear()', '.!tlist anchor clear => None');
  R(T.InfoDown(0));
  Step('t.info_down(0)', '.!tlist info down 0 => 1');
  R(T.InfoUp(1));
  Step('t.info_up(1)', '.!tlist info up 1 => 0');
  R(T.InfoLeft(1));
  Step('t.info_left(1)', '.!tlist info left 1 => 1');
  R(T.InfoRight(1));
  Step('t.info_right(1)', '.!tlist info right 1 => 1');
  T.DragSiteSet(0);
  Step('t.dragsite_set(0)', '.!tlist dragsite set 0 => None');
  T.DragSiteClear;
  Step('t.dragsite_clear()', '.!tlist dragsite clear => None');
  T.DropSiteSet(0);
  Step('t.dropsite_set(0)', '.!tlist dropsite set 0 => None');
  T.DropSiteClear;
  Step('t.dropsite_clear()', '.!tlist dropsite clear => None');
  T.SelectionSet(0);
  Step('t.selection_set(0)', '.!tlist selection set 0 => None');
  T.SelectionSet(1, 2);
  Step('t.selection_set(1, 2)', '.!tlist selection set 1 2 => None');
  R(T.InfoSelection);
  Step('t.info_selection()', '.!tlist info selection => (0, 1, 2)');
  R(T.SelectionIncludes(1));
  Step('t.selection_includes(1)', '.!tlist selection includes 1 => 1');
  T.SelectionClear;
  Step('t.selection_clear()', '.!tlist selection clear => None');
  R(T.InfoSelection);
  Step('t.info_selection()', '.!tlist info selection => ()');
  Root.Update;
  Step('root.update()', ' => None');
  R(T.Nearest(5, 5));
  Step('t.nearest(5, 5)', '.!tlist nearest 5 5 => 0');
  T.See(3);
  Step('t.see(3)', '.!tlist see 3 => None');
  T.Delete(0);
  Step('t.delete(0)', '.!tlist delete 0 => None');
  T.Delete(1, 2);
  Step('t.delete(1, 2)', '.!tlist delete 1 2 => None');
  R(T.InfoSize);
  Step('t.info_size()', '.!tlist info size => 1');
  try
    T.Insert('nowhere', ['text', 'x']);
  except
    on E: Exception do Err(E);
  end;
  Step('t.insert(''nowhere'', text=''x'')',
    '.!tlist insert nowhere -text x => !_tkinter.TclError: expected integ' +
      'er but got "nowhere"');
end;

procedure TestDisplayStyles;
var
  H: TkTix.THList;
  D: TkTix.TDisplayStyle;
begin
  Open('Display styles');
  H := TkTix.THList.Create(Root);
  Step('h = tix.HList(root)', 'tixHList .!hlist => None');
  D := TkTix.TDisplayStyle.Create('text', ['refwindow', H, 'bg', 'red',
    'padx', 3]);
  Step('d = tix.DisplayStyle(''text'', refwindow=h, bg=''red'', padx=3)',
    'tixDisplayStyle text -refwindow .!hlist -bg red -padx 3 => None');
  R(D['padx']);
  Step('d[''padx'']', ' => 3');
  D['padx'] := 4;
  Step('d[''padx''] = 4', ' => None');
  R(D['padx']);
  Step('d[''padx'']', ' => 4');
  R(H.Add('a', ['text', 'styled', 'style', D]));
  Step('h.add(''a'', text=''styled'', style=d)',
    '.!hlist add a -text styled -style tixStyle1 => a');
  R(H.EntryCGet('a', '-style').AsStr = D.TclName);
  Step('h.entrycget(''a'', ''-style'') == str(d)',
    '.!hlist entrycget a -style => True');
  try
    R(D['nothing']);
  except
    on E: Exception do Err(E);
  end;
  Step('d[''nothing'']', ' => !_tkinter.TclError: unknown option "-nothing"');
  try
    R(TkTix.TDisplayStyle.Create('text', ['refwindow', H, 'nothing', 1]));
  except
    on E: Exception do Err(E);
  end;
  Step('tix.DisplayStyle(''text'', refwindow=h, nothing=1)',
    'tixDisplayStyle text -refwindow .!hlist -nothing 1 => !_tkinter.TclE' +
      'rror: unknown option "-nothing"');
  try
    R(TDisplayStyle.Create('nokind', [], H));
  except
    on E: Exception do Err(E);
  end;
  Step('tix.DisplayStyle(''nokind'', master=h)',
    'tixDisplayStyle nokind => !_tkinter.TclError: unknown display type "' +
      'nokind"');
  D.Delete;
  Step('d.delete()', ' => None');
  R(H.EntryCGet('a', '-style'));
  Step('h.entrycget(''a'', ''-style'')',
    '.!hlist entrycget a -style => style.!hlist:text');
end;

procedure TestNotebooks;
var
  N: TkTix.TNoteBook;
  Pg: TTixSubWidget;
  B: Tkinter.TButton;
  L: TkTix.TListNoteBook;
begin
  Open('Notebooks');
  N := TkTix.TNoteBook.Create(Root, ['name', 'nb', 'options', 'tagPadX 6',
    'ipadx', 2]);
  Step('n = tix.NoteBook(root, name=''nb'', options=''tagPadX 6'', ipadx=2)',
    'tixNoteBook .nb -options {tagPadX 6}; .nb configure -ipadx 2; .nb su' +
      'bwidget nbframe => None');
  N.Pack;
  Step('n.pack()', 'pack configure .nb => None');
  Pg := N.Add('one', ['label', 'One', 'createcmd', @Cb]);
  Step('pg = n.add(''one'', label=''One'', createcmd=cb)',
    '.nb add one -label One -createcmd <cb>; .nb subwidget one => None');
  R(Pg);
  Step('str(pg)', ' => .nb.nbframe.one');
  B := Tkinter.TButton.Create(Pg, ['text', 'in the page']);
  Step('b = Button(pg, text=''in the page'')',
    'button .nb.nbframe.one.!button -text {in the page} => None');
  R(B);
  Step('str(b)', ' => .nb.nbframe.one.!button');
  R(N.Add('two', ['label', 'Two', 'underline', 0]));
  Step('n.add(''two'', label=''Two'', underline=0)',
    '.nb add two -label Two -underline 0; .nb subwidget two => .nb.nbfram' +
      'e.two');
  R(N.Add('three', []));
  Step('n.add(''three'')',
    '.nb add three; .nb subwidget three => .nb.nbframe.three');
  R(N.Pages);
  Step('n.pages()',
    '.nb pages; .nb subwidget one; .nb subwidget two; .nb subwidget three' +
      ' => (.nb.nbframe.one, .nb.nbframe.two, .nb.nbframe.three)');
  R(N.Page('two'));
  Step('n.page(''two'')', '.nb subwidget two => .nb.nbframe.two');
  try
    R(N.Page('four'));
  except
    on E: Exception do Err(E);
  end;
  Step('n.page(''four'')',
    '.nb subwidget four => !_tkinter.TclError: Subwidget four not child o' +
      'f nb');
  R(N.Raised);
  Step('n.raised()', '.nb raised => ''''');
  N.RaisePage('two');
  Step('n.raise_page(''two'')', '.nb raise two => None');
  R(N.Raised);
  Step('n.raised()', '.nb raised => two');
  R(N.Subs['nbframe']);
  Step('str(n.nbframe)', ' => .nb.nbframe');
  R(N.Subs['one']);
  Step('str(n.one)', ' => .nb.nbframe.one');
  N.Delete('two');
  Step('n.delete(''two'')',
    'cb; .nb delete two; destroy .nb.nbframe.two => None');
  R(N.Pages);
  Step('n.pages()',
    '.nb pages; .nb subwidget one; .nb subwidget three => (.nb.nbframe.on' +
      'e, .nb.nbframe.three)');
  R(N.Raised);
  Step('n.raised()', '.nb raised => one');
  try
    N.RaisePage('two');
  except
    on E: Exception do Err(E);
  end;
  Step('n.raise_page(''two'')',
    '.nb raise two => !_tkinter.TclError: page two does not exist');
  R(N.SubwidgetsAll);
  Step('n.subwidgets_all()',
    '.nb subwidgets -all => (., .nb.nbframe, .nb.nbframe.one, .nb.nbframe' +
      '.one.!button, .nb.nbframe.three)');
  L := TkTix.TListNoteBook.Create(Root);
  Step('l = tix.ListNoteBook(root)',
    'tixListNoteBook .!listnotebook; .!listnotebook subwidget pane; .!lis' +
      'tnotebook subwidget hlist; .!listnotebook subwidget shlist; destroy ' +
      '.!listnotebook.pane.p1.shlist.f1.hlist; .!listnotebook.pane.p1.shlis' +
      't subwidget hlist; .!listnotebook.pane.p1.shlist subwidget vsb; .!li' +
      'stnotebook.pane.p1.shlist subwidget hsb => None');
  R(L.Add('x', []));
  Step('l.add(''x'')',
    '.!listnotebook add x; .!listnotebook subwidget x => .!listnotebook.p' +
      'ane.p2.x');
  try
    R((L.Subs['hlist'] as THList).Add('x', ['text', 'X']));
  except
    on E: Exception do Err(E);
  end;
  Step('l.hlist.add(''x'', text=''X'')',
    ' => !_tkinter.TclError: invalid command name ".!listnotebook.pane.p1' +
      '.shlist.f1.hlist"');
  try
    L.RaisePage('x');
  except
    on E: Exception do Err(E);
  end;
  Step('l.raise_page(''x'')',
    '.!listnotebook raise x => !_tkinter.TclError: invalid command name "' +
      '.!listnotebook.pane.p1.shlist.f1.hlist"');
  R(L.Pages);
  Step('l.pages()',
    '.!listnotebook pages; .!listnotebook subwidget x => (.!listnotebook.' +
      'pane.p2.x)');
  R(L.Page('x'));
  Step('l.page(''x'')',
    '.!listnotebook subwidget x => .!listnotebook.pane.p2.x');
  R(L.SubwidgetsAll);
  Step('l.subwidgets_all()',
    '.!listnotebook subwidgets -all => (., .!listnotebook.pane, .!listnot' +
      'ebook.pane.p1, .!listnotebook.pane.p1.shlist, .!listnotebook.pane.p1' +
      '.shlist.f1, .!listnotebook.pane.p1.shlist.hsb, .!listnotebook.pane.p' +
      '1.shlist.vsb, .!listnotebook.pane.p2, .!listnotebook.pane.p2.x)');
  N.DestroyWidget;
  Step('n.destroy()',
    'destroy .nb.nbframe.one.!button; destroy .nb.nbframe.one; .nb delete' +
      ' one; destroy .nb.nbframe.three; .nb delete three; destroy .nb => No' +
      'ne');
end;

procedure TestPanedWindows;
var
  W: TkTix.TPanedWindow;
  Pg: TTixSubWidget;
begin
  Open('Paned windows');
  W := TkTix.TPanedWindow.Create(Root, ['orientation', 'horizontal', 'width',
    300]);
  Step('w = tix.PanedWindow(root, orientation=''horizontal'', width=300)',
    'tixPanedWindow .!panedwindow -orientation horizontal; .!panedwindow ' +
      'configure -width 300 => None');
  W.Pack;
  Step('w.pack()', 'pack configure .!panedwindow => None');
  Pg := W.Add('left', ['size', 70, 'min', 20]);
  Step('pg = w.add(''left'', size=70, min=20)',
    '.!panedwindow add left -size 70 -min 20 => None');
  R(Pg);
  Step('str(pg)', ' => .!panedwindow.left');
  R(W.Add('right', ['expand', 0.5]));
  Step('w.add(''right'', expand=0.5)',
    '.!panedwindow add right -expand 0.5 => .!panedwindow.right');
  R(W.Panes);
  Step('w.panes()',
    '.!panedwindow panes; .!panedwindow subwidget left; .!panedwindow sub' +
      'widget right => (.!panedwindow.left, .!panedwindow.right)');
  R(W.PaneCGet('left', '-size'));
  Step('w.panecget(''left'', ''-size'')',
    '.!panedwindow panecget left -size => 70');
  W.PaneConfigure('left', ['size', 80]);
  Step('w.paneconfigure(''left'', size=80)',
    '.!panedwindow paneconfigure left -size 80 => None');
  R(W.PaneConfigure('left')['size']);
  Step('w.paneconfigure(''left'', None)[''size'']',
    '.!panedwindow paneconfigure left => (size, '''', '''', '''', 80)');
  W.Forget('right');
  Step('w.forget(''right'')', '.!panedwindow forget right => None');
  R(W.Panes);
  Step('w.panes()',
    '.!panedwindow panes; .!panedwindow subwidget left => (.!panedwindow.' +
      'left)');
end;

procedure TestMenus;
var
  M: TkTix.TOptionMenu;
  P: TkTix.TPopupMenu;
begin
  Open('Menus');
  M := TkTix.TOptionMenu.Create(Root, ['label', 'Choose:', 'command',
    @CbArgs]);
  Step('m = tix.OptionMenu(root, label=''Choose:'', command=cbargs)',
    'tixOptionMenu .!optionmenu; .!optionmenu configure -label Choose: -c' +
      'ommand <cb>; .!optionmenu subwidget menubutton; .!optionmenu subwidg' +
      'et menu => None');
  M.Pack;
  Step('m.pack()', 'pack configure .!optionmenu => None');
  M.AddCommand('open', ['label', 'Open']);
  Step('m.add_command(''open'', label=''Open'')',
    'cbargs (open); .!optionmenu add command open -label Open => None');
  M.AddSeparator('line', []);
  Step('m.add_separator(''line'')',
    '.!optionmenu add separator line => None');
  M.AddCommand('close', ['label', 'Close']);
  Step('m.add_command(''close'', label=''Close'')',
    '.!optionmenu add command close -label Close => None');
  R(M['value']);
  Step('m[''value'']', '.!optionmenu cget -value => open');
  M['value'] := 'close';
  Step('m[''value''] = ''close''',
    'cbargs (close); .!optionmenu configure -value close => None');
  M.Disable('open');
  Step('m.disable(''open'')', '.!optionmenu disable open => None');
  M.Enable('open');
  Step('m.enable(''open'')', '.!optionmenu enable open => None');
  M.Delete('line');
  Step('m.delete(''line'')', '.!optionmenu delete line => None');
  R(M.SubwidgetsAll);
  Step('m.subwidgets_all()',
    '.!optionmenu subwidgets -all => (., .!optionmenu.frame, .!optionmenu' +
      '.frame.menubutton, .!optionmenu.frame.menubutton.menu)');
  R(M.Subs['menu']);
  Step('str(m.menu)', ' => .!optionmenu.frame.menubutton.menu');
  R((M.Subs['menu'] as Tkinter.TMenu).Index('end'));
  Step('m.menu.index(''end'')',
    '.!optionmenu.frame.menubutton.menu index end => 1');
  P := TkTix.TPopupMenu.Create(Root, ['title', 'Popup']);
  Step('p = tix.PopupMenu(root, title=''Popup'')',
    'tixPopupMenu .!popupmenu; .!popupmenu configure -title Popup; .!popu' +
      'pmenu subwidget menubutton; .!popupmenu subwidget menu => None');
  (P.Subs['menu'] as Tkinter.TMenu).AddCommand(['label', 'one']);
  Step('p.menu.add_command(label=''one'')',
    '.!popupmenu.menubutton.menu add command -label one => None');
  P.BindWidget(M);
  Step('p.bind_widget(m)', '.!popupmenu bind .!optionmenu => None');
  P.UnbindWidget(M);
  Step('p.unbind_widget(m)', '.!popupmenu unbind .!optionmenu => None');
  P.PostWidget(M, 5, 5);
  Step('p.post_widget(m, 5, 5)', '.!popupmenu post .!optionmenu 5 5 => None');
  (P.Subs['menu'] as Tkinter.TMenu).Unpost;
  Step('p.menu.unpost()', '.!popupmenu.menubutton.menu unpost => None');
  R(P.SubwidgetsAll);
  Step('p.subwidgets_all()',
    '.!popupmenu subwidgets -all => (., .!popupmenu.menubutton, .!popupme' +
      'nu.menubutton.menu)');
end;

procedure TestSimpleWidgets;
var
  I: TkTix.TInputOnly;
  E: TkTix.TLabelEntry;
  F: TkTix.TLabelFrame;
  B: Tkinter.TButton;
  M: TkTix.TMeter;
  C: Tkinter.TCanvas;
  Rh: TkTix.TResizeHandle;
  S: TkTix.TSelect;
  X: TkTix.TShell;
  D: TkTix.TDialogShell;
begin
  Open('Simple widgets');
  I := TkTix.TInputOnly.Create(Root, ['width', 20, 'height', 10, 'cursor',
    'hand2']);
  Step('i = tix.InputOnly(root, width=20, height=10, cursor=''hand2'')',
    'tixInputOnly .!inputonly; .!inputonly configure -width 20 -height 10' +
      ' -cursor hand2 => None');
  R(I['width']);
  Step('i[''width'']', '.!inputonly cget -width => 20');
  E := TkTix.TLabelEntry.Create(Root, ['label', 'Name', 'labelside', 'top',
    'options', 'entry.width 20']);
  Step('e = tix.LabelEntry(root, label=''Name'', labelside=''top'', options=''e' +
    'ntry.width 20'')',
    'tixLabelEntry .!labelentry -labelside top -options {entry.width 20};' +
      ' .!labelentry configure -label Name; .!labelentry subwidget label; .' +
      '!labelentry subwidget entry => None');
  R(E.Subs['entry']['width']);
  Step('e.entry[''width'']', '.!labelentry.frame.entry cget -width => 20');
  R(E.SubwidgetsAll);
  Step('e.subwidgets_all()',
    '.!labelentry subwidgets -all => (., .!labelentry.frame, .!labelentry' +
      '.frame.entry, .!labelentry.label)');
  F := TkTix.TLabelFrame.Create(Root, ['label', 'Group']);
  Step('f = tix.LabelFrame(root, label=''Group'')',
    'tixLabelFrame .!labelframe; .!labelframe configure -label Group; .!l' +
      'abelframe subwidget label; .!labelframe subwidget frame => None');
  R(F.Subs['frame']);
  Step('str(f.frame)', ' => .!labelframe.border.frame');
  B := Tkinter.TButton.Create(F.Subs['frame'], ['text', 'inside']);
  Step('b = Button(f.frame, text=''inside'')',
    'button .!labelframe.border.frame.!button -text inside => None');
  R(B);
  Step('str(b)', ' => .!labelframe.border.frame.!button');
  M := TkTix.TMeter.Create(Root, ['value', 0.5, 'width', 100]);
  Step('m = tix.Meter(root, value=0.5, width=100)',
    'tixMeter .!meter; .!meter configure -value 0.5 -width 100 => None');
  R(M['value']);
  Step('m[''value'']', '.!meter cget -value => 0.5');
  R(M['text']);
  Step('m[''text'']', '.!meter cget -text => ''''');
  M['value'] := 0.25;
  Step('m[''value''] = 0.25', '.!meter configure -value 0.25 => None');
  C := Tkinter.TCanvas.Create(Root, ['width', 50]);
  Step('c = tix.Canvas(root, width=50)', 'canvas .!canvas -width 50 => None');
  Rh := TkTix.TResizeHandle.Create(Root, ['handlesize', 5]);
  Step('r = tix.ResizeHandle(root, handlesize=5)',
    'tixResizeHandle .!resizehandle -handlesize 5 => None');
  Rh.AttachWidget(C);
  Step('r.attach_widget(c)', '.!resizehandle attachwidget .!canvas => None');
  try
    Rh.Hide(C);
  except
    on E: Exception do Err(E);
  end;
  Step('r.hide(c)',
    '.!resizehandle hide .!canvas => !_tkinter.TclError: wrong # args: sh' +
      'ould be "tixResizeHandle:hide w"');
  try
    Rh.Show(C);
  except
    on E: Exception do Err(E);
  end;
  Step('r.show(c)',
    '.!resizehandle show .!canvas => !_tkinter.TclError: wrong # args: sh' +
      'ould be "tixResizeHandle:show w"');
  try
    Rh.DetachWidget(C);
  except
    on E: Exception do Err(E);
  end;
  Step('r.detach_widget(c)',
    '.!resizehandle detachwidget .!canvas => !_tkinter.TclError: wrong # ' +
      'args: should be "tixResizeHandle:detachwidget w"');
  S := TkTix.TSelect.Create(Root, ['label', 'Style:', 'allowzero', 1,
    'radio', 0, 'orientation', 'horizontal', 'command', @CbArgs]);
  Step('s = tix.Select(root, label=''Style:'', allowzero=1, radio=0, orientatio' +
    'n=''horizontal'', command=cbargs)',
    'tixSelect .!select -allowzero 1 -radio 0 -orientation horizontal; .!' +
      'select configure -label Style: -command <cb>; .!select subwidget lab' +
      'el => None');
  R(S.Add('bold', ['text', 'B']));
  Step('s.add(''bold'', text=''B'')',
    '.!select add bold -text B; .!select subwidget bold => .!select.frame' +
      '.bold');
  R(S.Add('italic', ['text', 'I']));
  Step('s.add(''italic'', text=''I'')',
    '.!select add italic -text I; .!select subwidget italic => .!select.f' +
      'rame.italic');
  S.Invoke('bold');
  Step('s.invoke(''bold'')',
    'cbargs (bold, 1); .!select invoke bold => None');
  S.Invoke('italic');
  Step('s.invoke(''italic'')',
    'cbargs (italic, 1); .!select invoke italic => None');
  R(S['value']);
  Step('s[''value'']', '.!select cget -value => bold italic');
  R(S.SubwidgetsAll);
  Step('s.subwidgets_all()',
    '.!select subwidgets -all => (., .!select.frame, .!select.frame.bold,' +
      ' .!select.frame.italic, .!select.label)');
  R(S.Subs['bold']['text']);
  Step('s.bold[''text'']', '.!select.frame.bold cget -text => B');
  X := TkTix.TShell.Create(Root, ['title', 'A shell']);
  Step('x = tix.Shell(root, title=''A shell'')',
    'tixShell .!shell -title {A shell} => None');
  R(X['title']);
  Step('x[''title'']', '.!shell cget -title => A shell');
  D := TkTix.TDialogShell.Create(Root, ['title', 'A dialog', 'minwidth', 50,
    'transient', 0]);
  Step('d = tix.DialogShell(root, title=''A dialog'', minwidth=50, transient=0)',
    'tixDialogShell .!dialogshell -title {A dialog} -minwidth 50 -transie' +
      'nt 0 => None');
  D.PopUp;
  Step('d.popup()', '.!dialogshell popup => None');
  D.Center;
  Step('d.center()', '.!dialogshell center => None');
  D.PopDown;
  Step('d.popdown()', '.!dialogshell popdown => None');
  R(D['title']);
  Step('d[''title'']', '.!dialogshell cget -title => A dialog');
end;

procedure TestScrolledWidgets;
var
  A: TkTix.TScrolledHList;
  B: TkTix.TScrolledListBox;
  C: TkTix.TScrolledText;
  D: TkTix.TScrolledTList;
  E: TkTix.TScrolledWindow;
  F: Tkinter.TLabel;
begin
  Open('Scrolled widgets');
  A := TkTix.TScrolledHList.Create(Root, ['scrollbar', 'both']);
  Step('a = tix.ScrolledHList(root, scrollbar=''both'')',
    'tixScrolledHList .!scrolledhlist; .!scrolledhlist configure -scrollb' +
      'ar both; .!scrolledhlist subwidget hlist; .!scrolledhlist subwidget ' +
      'vsb; .!scrolledhlist subwidget hsb => None');
  A.Pack;
  Step('a.pack()', 'pack configure .!scrolledhlist => None');
  R(A['scrollbar']);
  Step('a[''scrollbar'']', '.!scrolledhlist cget -scrollbar => both');
  R((A.Subs['hlist'] as THList).Add('x', ['text', 'x']));
  Step('a.hlist.add(''x'', text=''x'')',
    '.!scrolledhlist.f1.hlist add x -text x => x');
  R(A.SubwidgetsAll);
  Step('a.subwidgets_all()',
    '.!scrolledhlist subwidgets -all => (., .!scrolledhlist.f1, .!scrolle' +
      'dhlist.f1.hlist, .!scrolledhlist.hsb, .!scrolledhlist.vsb)');
  B := TkTix.TScrolledListBox.Create(Root, ['scrollbar', 'auto +y']);
  Step('b = tix.ScrolledListBox(root, scrollbar=''auto +y'')',
    'tixScrolledListBox .!scrolledlistbox; .!scrolledlistbox configure -s' +
      'crollbar {auto +y}; .!scrolledlistbox subwidget listbox; .!scrolledl' +
      'istbox subwidget vsb; .!scrolledlistbox subwidget hsb => None');
  (B.Subs['listbox'] as Tkinter.TListbox).Insert(0, ['one', 'two']);
  Step('b.listbox.insert(0, ''one'', ''two'')',
    '.!scrolledlistbox.listbox insert 0 one two => None');
  R((B.Subs['listbox'] as Tkinter.TListbox).Size);
  Step('b.listbox.size()', '.!scrolledlistbox.listbox size => 2');
  R(B.SubwidgetsAll);
  Step('b.subwidgets_all()',
    '.!scrolledlistbox subwidgets -all => (., .!scrolledlistbox.listbox, ' +
      '.!scrolledlistbox.hsb, .!scrolledlistbox.vsb)');
  C := TkTix.TScrolledText.Create(Root);
  Step('c = tix.ScrolledText(root)',
    'tixScrolledText .!scrolledtext; .!scrolledtext subwidget text; .!scr' +
      'olledtext subwidget vsb; .!scrolledtext subwidget hsb => None');
  (C.Subs['text'] as Tkinter.TText).Insert('end', 'text');
  Step('c.text.insert(''end'', ''text'')',
    '.!scrolledtext.text insert end text => None');
  R((C.Subs['text'] as Tkinter.TText).Get('1.0', 'end'));
  Step('c.text.get(''1.0'', ''end'')',
    '.!scrolledtext.text get 1.0 end => text\n');
  R(C.SubwidgetsAll);
  Step('c.subwidgets_all()',
    '.!scrolledtext subwidgets -all => (., .!scrolledtext.text, .!scrolle' +
      'dtext.hsb, .!scrolledtext.vsb)');
  D := TkTix.TScrolledTList.Create(Root, ['name', 'tl']);
  Step('d = tix.ScrolledTList(root, name=''tl'')',
    'tixScrolledTList .tl; .tl subwidget tlist; .tl subwidget vsb; .tl su' +
      'bwidget hsb => None');
  (D.Subs['tlist'] as TTList).Insert(0, ['text', 'x']);
  Step('d.tlist.insert(0, text=''x'')', '.tl.tlist insert 0 -text x => None');
  R(D.SubwidgetsAll);
  Step('d.subwidgets_all()',
    '.tl subwidgets -all => (., .tl.tlist, .tl.hsb, .tl.vsb)');
  E := TkTix.TScrolledWindow.Create(Root, ['scrollbar', 'y']);
  Step('e = tix.ScrolledWindow(root, scrollbar=''y'')',
    'tixScrolledWindow .!scrolledwindow; .!scrolledwindow configure -scro' +
      'llbar y; .!scrolledwindow subwidget window; .!scrolledwindow subwidg' +
      'et vsb; .!scrolledwindow subwidget hsb => None');
  F := Tkinter.TLabel.Create(E.Subs['window'], ['text', 'x']);
  Step('f = Label(e.window, text=''x'')',
    'label .!scrolledwindow.f2.window.!label -text x => None');
  R(F);
  Step('str(f)', ' => .!scrolledwindow.f2.window.!label');
  R(E.SubwidgetsAll);
  Step('e.subwidgets_all()',
    '.!scrolledwindow subwidgets -all => (., .!scrolledwindow.f2, .!scrol' +
      'ledwindow.f2.window, .!scrolledwindow.f2.window.!label, .!scrolledwi' +
      'ndow.hsb, .!scrolledwindow.vsb)');
end;

procedure TestTrees;
var
  T: TkTix.TTree;
  C: TkTix.TCheckList;
begin
  Open('Trees');
  T := TkTix.TTree.Create(Root, ['options', 'separator "/"', 'opencmd',
    @CbArgs, 'closecmd', @CbArgs]);
  Step('t = tix.Tree(root, options=''separator "/"'', opencmd=cbargs, closecmd=' +
    'cbargs)',
    'tixTree .!tree -options {separator "/"}; .!tree configure -opencmd <' +
      'cb> -closecmd <cb>; .!tree subwidget hlist; .!tree subwidget vsb; .!' +
      'tree subwidget hsb => None');
  T.Pack;
  Step('t.pack()', 'pack configure .!tree => None');
  R((T.Subs['hlist'] as THList).Add('a', ['text', 'a']));
  Step('t.hlist.add(''a'', text=''a'')',
    '.!tree.f1.hlist add a -text a => a');
  R((T.Subs['hlist'] as THList).Add('a.b', ['text', 'b']));
  Step('t.hlist.add(''a.b'', text=''b'')',
    '.!tree.f1.hlist add a.b -text b => a.b');
  R((T.Subs['hlist'] as THList).Add('a.b.c', ['text', 'c']));
  Step('t.hlist.add(''a.b.c'', text=''c'')',
    '.!tree.f1.hlist add a.b.c -text c => a.b.c');
  T.AutoSetMode;
  Step('t.autosetmode()', '.!tree autosetmode => None');
  R(T.GetMode('a'));
  Step('t.getmode(''a'')', '.!tree getmode a => none');
  R(T.GetMode('a.b.c'));
  Step('t.getmode(''a.b.c'')', '.!tree getmode a.b.c => none');
  T.Close('a');
  Step('t.close(''a'')', '.!tree close a => None');
  R(T.GetMode('a'));
  Step('t.getmode(''a'')', '.!tree getmode a => none');
  T.Open('a');
  Step('t.open(''a'')', '.!tree open a => None');
  T.SetMode('a.b', 'none');
  Step('t.setmode(''a.b'', ''none'')', '.!tree setmode a.b none => None');
  R(T.GetMode('a.b'));
  Step('t.getmode(''a.b'')', '.!tree getmode a.b => none');
  T.SetMode('a.b');
  Step('t.setmode(''a.b'')', '.!tree setmode a.b none => None');
  T.SetMode('a.b', 'wrong');
  Step('t.setmode(''a.b'', ''wrong'')', '.!tree setmode a.b wrong => None');
  R(T.SubwidgetsAll);
  Step('t.subwidgets_all()',
    '.!tree subwidgets -all => (., .!tree.f1, .!tree.f1.hlist, .!tree.hsb' +
      ', .!tree.vsb)');
  C := TkTix.TCheckList.Create(Root, ['radio', 0, 'command', @CbArgs]);
  Step('c = tix.CheckList(root, radio=0, command=cbargs)',
    'tixCheckList .!checklist -radio 0; .!checklist configure -command <c' +
      'b>; .!checklist subwidget hlist; .!checklist subwidget vsb; .!checkl' +
      'ist subwidget hsb => None');
  C.Pack;
  Step('c.pack()', 'pack configure .!checklist => None');
  R((C.Subs['hlist'] as THList).Add('x', ['itemtype', 'imagetext', 'text',
    'x']));
  Step('c.hlist.add(''x'', itemtype=''imagetext'', text=''x'')',
    '.!checklist.f1.hlist add x -itemtype imagetext -text x => x');
  R((C.Subs['hlist'] as THList).Add('y', ['itemtype', 'imagetext', 'text',
    'y']));
  Step('c.hlist.add(''y'', itemtype=''imagetext'', text=''y'')',
    '.!checklist.f1.hlist add y -itemtype imagetext -text y => y');
  C.SetStatus('x', 'on');
  Step('c.setstatus(''x'', ''on'')', '.!checklist setstatus x on => None');
  C.SetStatus('y', 'off');
  Step('c.setstatus(''y'', ''off'')', '.!checklist setstatus y off => None');
  R(C.GetStatus('x'));
  Step('c.getstatus(''x'')', '.!checklist getstatus x => on');
  R(C.GetStatus('y'));
  Step('c.getstatus(''y'')', '.!checklist getstatus y => off');
  R(C.GetSelection);
  Step('c.getselection()', '.!checklist getselection on => (x)');
  R(C.GetSelection('off'));
  Step('c.getselection(''off'')', '.!checklist getselection off => (y)');
  C.SetStatus('y');
  Step('c.setstatus(''y'')', '.!checklist setstatus y on => None');
  R(C.GetSelection);
  Step('c.getselection()', '.!checklist getselection on => (x, y)');
  C.AutoSetMode;
  Step('c.autosetmode()', '.!checklist autosetmode => None');
  R(C.GetMode('x'));
  Step('c.getmode(''x'')', '.!checklist getmode x => none');
  C.Open('x');
  Step('c.open(''x'')', '.!checklist open x => None');
  C.Close('x');
  Step('c.close(''x'')', '.!checklist close x => None');
end;

procedure TestGrids;
var
  G: TkTix.TGrid;
  S: TkTix.TScrolledGrid;
begin
  Open('Grids');
  G := TkTix.TGrid.Create(Root, ['name', 'g', 'width', 5, 'height', 5,
    'selectunit', 'cell']);
  Step('g = tix.Grid(root, name=''g'', width=5, height=5, selectunit=''cell'')',
    'tixGrid .g; .g configure -width 5 -height 5 -selectunit cell => None');
  G.Pack;
  Step('g.pack()', 'pack configure .g => None');
  G.SetValue(0, 0, '', ['text', 'corner']);
  Step('g.set(0, 0, text=''corner'')', '.g set 0 0 -text corner => None');
  G.SetValue(1, 2, 'text', ['text', 'cell']);
  Step('g.set(1, 2, itemtype=''text'', text=''cell'')',
    '.g set 1 2 -itemtype text -text cell => None');
  try
    G.SetValue(1, 2, 'nothing', []);
  except
    on E: Exception do Err(E);
  end;
  Step('g.set(1, 2, itemtype=''nothing'')',
    '.g set 1 2 -itemtype nothing => !_tkinter.TclError: unknown display ' +
      'type "nothing"');
  R(G.InfoExists(1, 2));
  Step('g.info_exists(1, 2)', '.g info exists 1 2 => True');
  R(G.InfoExists(2, 2));
  Step('g.info_exists(2, 2)', '.g info exists 2 2 => False');
  R(G.EntryCGet(1, 2, 'text'));
  Step('g.entrycget(1, 2, ''text'')', '.g entrycget 1 2 -text => cell');
  R(G.EntryCGet(1, 2, '-text'));
  Step('g.entrycget(1, 2, ''-text'')', '.g entrycget 1 2 -text => cell');
  G.EntryConfigure(1, 2, ['text', 'other']);
  Step('g.entryconfigure(1, 2, text=''other'')',
    '.g entryconfigure 1 2 -text other => None');
  R(G.EntryConfigure(1, 2, [])['text']);
  Step('g.entryconfigure(1, 2)[''text'']',
    '.g entryconfigure 1 2 => (text, text, Text, '''', other)');
  R(G.EntryConfigure(1, 2, ['text']));
  Step('g.entryconfigure(1, 2, ''text'')',
    '.g entryconfigure 1 2 -text => (text, text, Text, '''', other)');
  G.AnchorSet(1, 1);
  Step('g.anchor_set(1, 1)', '.g anchor set 1 1 => None');
  R(G.AnchorGet);
  Step('g.anchor_get()', '.g anchor get => (1, 1)');
  G.AnchorClear;
  Step('g.anchor_clear()', '.g anchor clear => None');
  R(G.AnchorGet);
  Step('g.anchor_get()', '.g anchor get => (-1, -1)');
  R(G.SizeColumn(0, ['size', 50]));
  Step('g.size_column(0, size=50)', '.g size column 0 -size 50 => ()');
  R(G.SizeColumn(0, []));
  Step('g.size_column(0)',
    '.g size column 0 => (-size, 50, -pad0, 2, -pad1, 2)');
  R(G.SizeRow('default', ['size', 'auto', 'pad0', 3]));
  Step('g.size_row(''default'', size=''auto'', pad0=3)',
    '.g size row default -size auto -pad0 3 => ()');
  R(G.SizeRow('default', []));
  Step('g.size_row(''default'')',
    '.g size row default => (-size, auto, -pad0, 3, -pad1, 2)');
  G.MoveRow(2, 2, 1);
  Step('g.move_row(2, 2, 1)', '.g move row 2 2 1 => None');
  R(G.InfoExists(1, 3));
  Step('g.info_exists(1, 3)', '.g info exists 1 3 => True');
  G.MoveColumn(1, 1, 1);
  Step('g.move_column(1, 1, 1)', '.g move column 1 1 1 => None');
  R(G.InfoExists(2, 3));
  Step('g.info_exists(2, 3)', '.g info exists 2 3 => True');
  Root.Update;
  Step('root.update()', ' => None');
  R(G.Nearest(3, 3));
  Step('g.nearest(3, 3)', '.g nearest 3 3 => (0, 0)');
  G.EditSet(0, 0);
  Step('g.edit_set(0, 0)', '.g edit set 0 0 => None');
  G.EditApply;
  Step('g.edit_apply()', '.g edit apply => None');
  G.Unset(0, 0);
  Step('g.unset(0, 0)', '.g unset 0 0 => None');
  R(G.InfoExists(0, 0));
  Step('g.info_exists(0, 0)', '.g info exists 0 0 => False');
  G.DeleteRow(3);
  Step('g.delete_row(3)', '.g delete row 3 => None');
  R(G.InfoExists(2, 3));
  Step('g.info_exists(2, 3)', '.g info exists 2 3 => False');
  G.SetValue(4, 4, '', ['text', 'x']);
  Step('g.set(4, 4, text=''x'')', '.g set 4 4 -text x => None');
  G.DeleteColumn(3, 4);
  Step('g.delete_column(3, 4)', '.g delete column 3 4 => None');
  G.DeleteRow(0, 9);
  Step('g.delete_row(0, 9)', '.g delete row 0 9 => None');
  S := TkTix.TScrolledGrid.Create(Root, ['scrollbar', 'both', 'name', 'sg']);
  Step('s = tix.ScrolledGrid(root, scrollbar=''both'', name=''sg'')',
    'tixScrolledGrid .sg; .sg configure -scrollbar both => None');
  R(S['scrollbar']);
  Step('s[''scrollbar'']', '.sg cget -scrollbar => both');
  try
    R(S.Subwidget('grid'));
  except
    on E: Exception do Err(E);
  end;
  Step('s.subwidget(''grid'')', '.sg subwidget grid => !KeyError: ''grid''');
end;

procedure TestImages;
var
  W: TkTix.TButtonBox;
  It: string;
begin
  Open('Images');
  W := TkTix.TButtonBox.Create(Root);
  Step('w = tix.ButtonBox(root)', 'tixButtonBox .!buttonbox => None');
  try
    R(W.ImageCreate('compound', ['window', W, 'name', 'x']));
  except
    on E: Exception do Err(E);
  end;
  Step('w.image_create(''compound'', window=w, name=''x'')',
    'image create compound -window .!buttonbox -name x => !_tkinter.TclEr' +
      'ror: unknown option "-name"');
  It := W.ImageCreate('photo', ['width', 3]);
  Step('i = w.image_create(''photo'', width=3)',
    'image create photo -width 3 => None');
  R(Root.Tk.Call(['image', 'width', It]));
  Step('root.tk.call(''image'', ''width'', i)', 'image width image3 => 0');
  W.ImageDelete(It);
  Step('w.image_delete(i)', ' => None');
  W.ImageDelete(It);
  Step('w.image_delete(i)', ' => None');
end;

const
  StepProcs: array[0..18] of TStepProc = (
    @TestCommands, @TestForm, @TestBalloon, @TestButtonBoxes, @TestCombobox,
      @TestControl, @TestListsOfFiles, @TestFileBoxes, @TestHlist,
      @TestTlist, @TestDisplayStyles, @TestNotebooks, @TestPanedWindows,
      @TestMenus, @TestSimpleWidgets, @TestScrolledWidgets, @TestTrees,
      @TestGrids, @TestImages);
