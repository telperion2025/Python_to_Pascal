{ Steps of test_Tkinter, written by src/tkinter_goldens.py from CPython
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
    'set log {}'#10;

procedure TestCore;
var
  F: Tkinter.TFrame;
begin
  Open('Core');
  Root.Title('Test window');
  Step('root.title(''Test window'')', 'wm title . {Test window} => ''''');
  R(Root.Title);
  Step('root.title()', 'wm title . => Test window');
  Root.Geometry('400x300+10+20');
  Step('root.geometry(''400x300+10+20'')',
    'wm geometry . 400x300+10+20 => ''''');
  Root.Update;
  Step('root.update()', ' => None');
  R(Root.Geometry);
  Step('root.geometry()', 'wm geometry . => 400x300+10+20');
  R(Root.WinfoWidth);
  Step('root.winfo_width()', 'winfo width . => 400');
  R(Root.WinfoHeight);
  Step('root.winfo_height()', 'winfo height . => 300');
  R(Root.WinfoX);
  Step('root.winfo_x()', 'winfo x . => 10');
  R(Root.WinfoRootY);
  Step('root.winfo_rooty()', 'winfo rooty . => 20');
  R(Root.WinfoClass);
  Step('root.winfo_class()', 'winfo class . => Tk');
  R(Root.WinfoName);
  Step('root.winfo_name()', 'winfo name . => tk');
  R(Root.WinfoExists);
  Step('root.winfo_exists()', 'winfo exists . => 1');
  R(Root.WinfoIsMapped);
  Step('root.winfo_ismapped()', 'winfo ismapped . => 1');
  R(Root.WinfoViewable);
  Step('root.winfo_viewable()', 'winfo viewable . => 1');
  R(Root.WinfoManager);
  Step('root.winfo_manager()', 'winfo manager . => wm');
  R(Root.WinfoChildren);
  Step('root.winfo_children()', 'winfo children . => ()');
  R(Root.WinfoRgb('#102030'));
  Step('root.winfo_rgb(''#102030'')',
    'winfo rgb . #102030 => (4112, 8224, 12336)');
  R(Root.WinfoRgb('red'));
  Step('root.winfo_rgb(''red'')', 'winfo rgb . red => (65535, 0, 0)');
  R(Root.WinfoAtomName(Root.WinfoAtom('PRIMARY')));
  Step('root.winfo_atomname(root.winfo_atom(''PRIMARY''))',
    'winfo atom PRIMARY; winfo atomname 1 => PRIMARY');
  R(Root.WinfoPathName(Root.WinfoId));
  Step('root.winfo_pathname(root.winfo_id())',
    'winfo id .; winfo pathname 0x => .');
  Root.MinSize(100, 50);
  Step('root.minsize(100, 50)', 'wm minsize . 100 50 => None');
  R(Root.MinSize);
  Step('root.minsize()', 'wm minsize . => (100, 50)');
  Root.MaxSize(900, 800);
  Step('root.maxsize(900, 800)', 'wm maxsize . 900 800 => None');
  R(Root.MaxSize);
  Step('root.maxsize()', 'wm maxsize . => (900, 800)');
  Root.Resizable(False, True);
  Step('root.resizable(False, True)', 'wm resizable . 0 1 => ''''');
  R(Root.Resizable);
  Step('root.resizable()', 'wm resizable . => (0, 1)');
  Root.Aspect(1, 2, 3, 4);
  Step('root.aspect(1, 2, 3, 4)', 'wm aspect . 1 2 3 4 => None');
  R(Root.Aspect);
  Step('root.aspect()', 'wm aspect . => (1, 2, 3, 4)');
  Root.IconName('icon');
  Step('root.iconname(''icon'')', 'wm iconname . icon => ''''');
  R(Root.IconName);
  Step('root.iconname()', 'wm iconname . => icon');
  R(Root.PositionFrom('user'));
  Step('root.positionfrom(''user'')', 'wm positionfrom . user => ''''');
  R(Root.PositionFrom);
  Step('root.positionfrom()', 'wm positionfrom . => user');
  R(Root.SizeFrom('program'));
  Step('root.sizefrom(''program'')', 'wm sizefrom . program => ''''');
  R(Root.SizeFrom);
  Step('root.sizefrom()', 'wm sizefrom . => program');
  R(Root.FocusModel('active'));
  Step('root.focusmodel(''active'')', 'wm focusmodel . active => ''''');
  R(Root.FocusModel);
  Step('root.focusmodel()', 'wm focusmodel . => active');
  R(Root.FocusModel('passive'));
  Step('root.focusmodel(''passive'')', 'wm focusmodel . passive => ''''');
  Root.OverrideRedirect(True);
  Step('root.overrideredirect(True)', 'wm overrideredirect . 1 => None');
  R(Root.OverrideRedirect);
  Step('root.overrideredirect()', 'wm overrideredirect . => True');
  Root.OverrideRedirect(False);
  Step('root.overrideredirect(False)', 'wm overrideredirect . 0 => None');
  Root.Protocol('WM_DELETE_WINDOW', @Cb);
  Step('root.protocol(''WM_DELETE_WINDOW'', cb)',
    'wm protocol . WM_DELETE_WINDOW <cb> => ''''');
  Root.Protocol('WM_DELETE_WINDOW', TTkValue(''));
  Step('root.protocol(''WM_DELETE_WINDOW'', '''')',
    'wm protocol . WM_DELETE_WINDOW {} => ''''');
  R(Root.Group);
  Step('root.group()', 'wm group . => ''''');
  R(Root.WmGrid);
  Step('root.wm_grid()', 'wm grid . => None');
  Root.WmGrid(10, 10, 5, 5);
  Step('root.wm_grid(10, 10, 5, 5)', 'wm grid . 10 10 5 5 => None');
  R(Root.WmGrid);
  Step('root.wm_grid()', 'wm grid . => (10, 10, 5, 5)');
  R(Root.Attributes(['-topmost']));
  Step('root.attributes(''-topmost'')', 'wm attributes . -topmost => 0');
  R(Root.Attributes(['-topmost', 0]));
  Step('root.attributes(''-topmost'', 0)',
    'wm attributes . -topmost 0 => ''''');
  R(Root.State);
  Step('root.state()', 'wm state . => normal');
  R(Root.WinfoToplevel);
  Step('root.winfo_toplevel()', 'winfo toplevel . => .');
  Root.Configure(['background', '#dddddd']);
  Step('root.configure(background=''#dddddd'')',
    '. configure -background #dddddd => None');
  R(Root.CGet('background'));
  Step('root.cget(''background'')', '. cget -background => #dddddd');
  R(Root['background']);
  Step('root[''background'']', '. cget -background => #dddddd');
  Root['background'] := 'white';
  Step('root[''background''] = ''white''',
    '. configure -background white => None');
  R(Root.Configure('background'));
  Step('root.config(''background'')',
    '. configure -background => (background, background, Background, #d9d' +
      '9d9, white)');
  R(Root.GetInt('12'));
  Step('root.getint(''12'')', ' => 12');
  R(Root.GetInt('0x1f'));
  Step('root.getint(''0x1f'')', ' => 31');
  R(Root.GetDouble('1.5'));
  Step('root.getdouble(''1.5'')', ' => 1.5');
  R(Root.GetBoolean('yes'));
  Step('root.getboolean(''yes'')', ' => True');
  Root.SetVar('myvar', 'a b');
  Step('root.setvar(''myvar'', ''a b'')', ' => None');
  R(Root.GetVar('myvar'));
  Step('root.getvar(''myvar'')', ' => a b');
  Root.Bell;
  Step('root.bell()', 'bell => None');
  Root.OptionAdd('*Label.background', 'pink');
  Step('root.option_add(''*Label.background'', ''pink'')',
    'option add *Label.background pink => None');
  Root.OptionAdd('*Label.foreground', 'blue', 'interactive');
  Step('root.option_add(''*Label.foreground'', ''blue'', ''interactive'')',
    'option add *Label.foreground blue interactive => None');
  F := Tkinter.TFrame.Create(Root, ['name', 'opt']);
  Step('f = Frame(root, name=''opt'')', 'frame .opt => None');
  R(F.OptionGet('background', 'Label'));
  Step('f.option_get(''background'', ''Label'')',
    'option get .opt background Label => ''''');
  Root.OptionClear;
  Step('root.option_clear()', 'option clear => None');
  F.DestroyWidget;
  Step('f.destroy()', 'destroy .opt => None');
  R(F.WinfoExists);
  Step('f.winfo_exists()', 'winfo exists .opt => 0');
  Root.EventAdd('<<Mine>>', ['<Control-a>', '<Control-b>']);
  Step('root.event_add(''<<Mine>>'', ''<Control-a>'', ''<Control-b>'')',
    'event add <<Mine>> <Control-a> <Control-b> => None');
  R(Root.EventInfo('<<Mine>>'));
  Step('root.event_info(''<<Mine>>'')',
    'event info <<Mine>> => (<Control-Key-a>, <Control-Key-b>)');
  Root.EventDelete('<<Mine>>', ['<Control-a>']);
  Step('root.event_delete(''<<Mine>>'', ''<Control-a>'')',
    'event delete <<Mine>> <Control-a> => None');
  R(Root.EventInfo('<<Mine>>'));
  Step('root.event_info(''<<Mine>>'')',
    'event info <<Mine>> => (<Control-Key-b>)');
  R(Root.NameToWidget('.'));
  Step('root.nametowidget(''.'')', ' => .');
  Root.FocusSet;
  Step('root.focus_set()', 'focus . => None');
  R(Root.FocusGet);
  Step('root.focus_get()', 'focus => None');
  R(Root.FocusDisplayOf);
  Step('root.focus_displayof()', 'focus -displayof . => None');
  R(Root.FocusLastFor);
  Step('root.focus_lastfor()', 'focus -lastfor . => .');
  R(Root.GrabCurrent);
  Step('root.grab_current()', 'grab current . => None');
  Root.GrabSet;
  Step('root.grab_set()', 'grab set . => None');
  R(Root.GrabStatus);
  Step('root.grab_status()', 'grab status . => local');
  R(Root.GrabCurrent);
  Step('root.grab_current()', 'grab current . => .');
  Root.GrabRelease;
  Step('root.grab_release()', 'grab release . => None');
  R(Root.GrabStatus);
  Step('root.grab_status()', 'grab status . => None');
  Root.ClipboardClear;
  Step('root.clipboard_clear()', 'clipboard clear -displayof . => None');
  Root.ClipboardAppend('clip text');
  Step('root.clipboard_append(''clip text'')',
    'clipboard append -displayof . -- {clip text} => None');
  R(Root.ClipboardGet);
  Step('root.clipboard_get()',
    'tk windowingsystem; clipboard get -type UTF8_STRING => clip text');
  Root.ClipboardAppend(' more', ['type', 'STRING']);
  Step('root.clipboard_append('' more'', type=''STRING'')',
    'clipboard append -type STRING -displayof . -- { more} => None');
  R(Root.ClipboardGet);
  Step('root.clipboard_get()',
    'clipboard get -type UTF8_STRING => clip text more');
  Root.SelectionOwn;
  Step('root.selection_own()', 'selection own . => None');
  R(Root.SelectionOwnGet);
  Step('root.selection_own_get()', 'selection own -displayof . => .');
  Root.SelectionClear;
  Step('root.selection_clear()', 'selection clear -displayof . => None');
  R(Root.ImageTypes);
  Step('root.image_types()', 'image types => (photo, bitmap)');
  R(Root.TkStrictMotif(False));
  Step('root.tk_strictMotif(False)', ' => False');
  Root.TkSetPalette(['white']);
  Step('root.tk_setPalette(''white'')', 'tk_setPalette white => None');
end;

procedure TestBindings;
var
  F: Tkinter.TFrame;
begin
  Open('Bindings');
  F := Tkinter.TFrame.Create(Root, ['width', 80, 'height', 60, 'class_',
    'Mine']);
  Step('f = Frame(root, width=80, height=60, class_=''Mine'')',
    'frame .!frame -class Mine -width 80 -height 60 => None');
  F.Pack;
  Step('f.pack()', 'pack configure .!frame => None');
  R(F.WinfoClass);
  Step('f.winfo_class()', 'winfo class .!frame => Mine');
  Root.Update;
  Step('root.update()', ' => None');
  R(F.Bind('<Button-1>', @OnEvent));
  Step('f.bind(''<Button-1>'', ev)',
    'bind .!frame <Button-1> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A' +
      ' %E %K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  R(F.Bind);
  Step('f.bind()', 'bind .!frame => (<Button-1>)');
  F.EventGenerate('<Button-1>', ['x', 5, 'y', 6]);
  Step('f.event_generate(''<Button-1>'', x=5, y=6)',
    'ev <ButtonPress event num=1 x=5 y=6> .!frame; event generate .!frame' +
      ' <Button-1> -x 5 -y 6 => None');
  F.EventGenerate('<Button-1>', ['x', 5, 'y', 6, 'state', 4]);
  Step('f.event_generate(''<Button-1>'', x=5, y=6, state=4)',
    'ev <ButtonPress event state=Control num=1 x=5 y=6> .!frame; event ge' +
      'nerate .!frame <Button-1> -x 5 -y 6 -state 4 => None');
  F.Unbind('<Button-1>');
  Step('f.unbind(''<Button-1>'')', 'bind .!frame <Button-1> {} => None');
  F.EventGenerate('<Button-1>', ['x', 5, 'y', 6]);
  Step('f.event_generate(''<Button-1>'', x=5, y=6)',
    'event generate .!frame <Button-1> -x 5 -y 6 => None');
  R(F.Bind('<Key>', @OnEvent));
  Step('f.bind(''<Key>'', ev)',
    'bind .!frame <Key> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A %E %' +
      'K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  F.FocusForce;
  Step('f.focus_force()', 'focus -force .!frame => None');
  Root.Update;
  Step('root.update()', ' => None');
  F.EventGenerate('<Key>', ['keysym', 'a']);
  Step('f.event_generate(''<Key>'', keysym=''a'')',
    'ev <KeyPress event keysym=a keycode=38 char=''a'' x=-1 y=-1> .!frame;' +
      ' event generate .!frame <Key> -keysym a => None');
  F.EventGenerate('<Key-Return>');
  Step('f.event_generate(''<Key-Return>'')',
    'ev <KeyPress event keysym=Return keycode=36 char=''\\r'' x=-1 y=-1> .' +
      '!frame; event generate .!frame <Key-Return> => None');
  F.EventGenerate('<<Virtual>>');
  Step('f.event_generate(''<<Virtual>>'')',
    'event generate .!frame <<Virtual>> => None');
  R(F.Bind('<<Virtual>>', @OnEvent));
  Step('f.bind(''<<Virtual>>'', ev)',
    'bind .!frame <<Virtual>> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %' +
      'A %E %K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  F.EventGenerate('<<Virtual>>', ['x', 1]);
  Step('f.event_generate(''<<Virtual>>'', x=1)',
    'ev <VirtualEvent event x=1 y=0> .!frame; event generate .!frame <<Vi' +
      'rtual>> -x 1 => None');
  R(F.Bind('<Configure>', @OnEvent));
  Step('f.bind(''<Configure>'', ev)',
    'bind .!frame <Configure> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %' +
      'A %E %K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  F.EventGenerate('<Configure>', ['width', 33, 'height', 44]);
  Step('f.event_generate(''<Configure>'', width=33, height=44)',
    'ev <Configure event x=0 y=0 width=33 height=44> .!frame; event gener' +
      'ate .!frame <Configure> -width 33 -height 44 => None');
  F.Unbind('<Configure>');
  Step('f.unbind(''<Configure>'')', 'bind .!frame <Configure> {} => None');
  R(F.BindClass('Mine', '<Motion>', @OnEvent));
  Step('f.bind_class(''Mine'', ''<Motion>'', ev)',
    'bind Mine <Motion> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A %E %' +
      'K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  F.EventGenerate('<Motion>', ['x', 3, 'y', 4]);
  Step('f.event_generate(''<Motion>'', x=3, y=4)',
    'ev <Motion event x=3 y=4> .!frame; event generate .!frame <Motion> -' +
      'x 3 -y 4 => None');
  F.UnbindClass('Mine', '<Motion>');
  Step('f.unbind_class(''Mine'', ''<Motion>'')',
    'bind Mine <Motion> {} => None');
  R(F.BindAll('<MouseWheel>', @OnEvent));
  Step('f.bind_all(''<MouseWheel>'', ev)',
    'bind all <MouseWheel> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A %' +
      'E %K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  F.EventGenerate('<MouseWheel>', ['delta', 120]);
  Step('f.event_generate(''<MouseWheel>'', delta=120)',
    'ev <MouseWheel event delta=120 x=0 y=0> .!frame; event generate .!fr' +
      'ame <MouseWheel> -delta 120 => None');
  F.UnbindAll('<MouseWheel>');
  Step('f.unbind_all(''<MouseWheel>'')', 'bind all <MouseWheel> {} => None');
  R(F.BindTags);
  Step('f.bindtags()', 'bindtags .!frame => (.!frame, Mine, ., all)');
  F.BindTags(['all', 'Mine']);
  Step('f.bindtags((''all'', ''Mine''))',
    'bindtags .!frame {all Mine} => None');
  R(F.BindTags);
  Step('f.bindtags()', 'bindtags .!frame => (all, Mine)');
  R(F.After(1, @Cb));
  Step('f.after(1, cb)', ' => after#');
  R(F.After(1, @CbArgs, ['x', 2]));
  Step('f.after(1, cbargs, ''x'', 2)', ' => after#');
  Root.After(30);
  Step('root.after(30)', ' => None');
  Root.Update;
  Step('root.update()', 'cb; cbargs (x, 2) => None');
  R(F.AfterIdle(@Cb));
  Step('f.after_idle(cb)', ' => after#');
  Root.Update;
  Step('root.update()', 'cb => None');
  F.AfterCancel(F.After(100000, @Cb));
  Step('f.after_cancel(f.after(100000, cb))', ' => None');
  F.DestroyWidget;
  Step('f.destroy()', 'destroy .!frame => None');
end;

procedure TestLayout;
var
  F: Tkinter.TFrame;
  B, B2: Tkinter.TButton;
begin
  Open('Layout');
  F := Tkinter.TFrame.Create(Root);
  Step('f = Frame(root)', 'frame .!frame => None');
  F.Pack(['side', 'left', 'fill', 'both', 'expand', True, 'padx', 3, 'pady',
    TkTuple([1, 2])]);
  Step('f.pack(side=''left'', fill=''both'', expand=True, padx=3, pady=(1, 2))',
    'pack configure .!frame -side left -fill both -expand 1 -padx 3 -pady' +
      ' {1 2} => None');
  R(F.PackInfo);
  Step('f.pack_info()',
    'pack info .!frame => {in: ., anchor: center, expand: 1, fill: both, ' +
      'ipadx: 0, ipady: 0, padx: 3, pady: (1, 2), side: left}');
  F.PackConfigure(['anchor', 'n', 'ipadx', 2]);
  Step('f.pack_configure(anchor=''n'', ipadx=2)',
    'pack configure .!frame -anchor n -ipadx 2 => None');
  R(F.PackInfo);
  Step('f.pack_info()',
    'pack info .!frame => {in: ., anchor: n, expand: 1, fill: both, ipadx' +
      ': 2, ipady: 0, padx: 3, pady: (1, 2), side: left}');
  B := Tkinter.TButton.Create(F, ['text', 'b']);
  Step('b = Button(f, text=''b'')', 'button .!frame.!button -text b => None');
  B2 := Tkinter.TButton.Create(F, ['text', 'b2']);
  Step('b2 = Button(f, text=''b2'')',
    'button .!frame.!button2 -text b2 => None');
  B.Pack;
  Step('b.pack()', 'pack configure .!frame.!button => None');
  B2.Pack(['before', B]);
  Step('b2.pack(before=b)',
    'pack configure .!frame.!button2 -before .!frame.!button => None');
  R(F.PackSlaves);
  Step('f.pack_slaves()',
    'pack slaves .!frame => (.!frame.!button2, .!frame.!button)');
  R(F.PackPropagate);
  Step('f.pack_propagate()', 'pack propagate .!frame => True');
  F.PackPropagate(False);
  Step('f.pack_propagate(False)', 'pack propagate .!frame 0 => None');
  R(F.PackPropagate);
  Step('f.pack_propagate()', 'pack propagate .!frame => None');
  B.PackForget;
  Step('b.pack_forget()', 'pack forget .!frame.!button => None');
  B2.PackForget;
  Step('b2.pack_forget()', 'pack forget .!frame.!button2 => None');
  B.Grid(['row', 0, 'column', 1, 'sticky', 'nsew']);
  Step('b.grid(row=0, column=1, sticky=''nsew'')',
    'grid configure .!frame.!button -row 0 -column 1 -sticky nsew => None');
  B2.Grid(['row', 1, 'column', 0, 'columnspan', 2, 'padx', TkTuple([1, 4])]);
  Step('b2.grid(row=1, column=0, columnspan=2, padx=(1, 4))',
    'grid configure .!frame.!button2 -row 1 -column 0 -columnspan 2 -padx' +
      ' {1 4} => None');
  R(B.GridInfo);
  Step('b.grid_info()',
    'grid info .!frame.!button => {in: .!frame, column: 1, row: 0, column' +
      'span: 1, rowspan: 1, ipadx: 0, ipady: 0, padx: 0, pady: 0, sticky: n' +
      'esw}');
  R(B2.GridInfo);
  Step('b2.grid_info()',
    'grid info .!frame.!button2 => {in: .!frame, column: 0, row: 1, colum' +
      'nspan: 2, rowspan: 1, ipadx: 0, ipady: 0, padx: (1, 4), pady: 0, sti' +
      'cky: ''''}');
  R(F.GridSize);
  Step('f.grid_size()', 'grid size .!frame => (2, 2)');
  R(F.GridSlaves);
  Step('f.grid_slaves()',
    'grid slaves .!frame => (.!frame.!button2, .!frame.!button)');
  R(F.GridSlaves(1));
  Step('f.grid_slaves(row=1)',
    'grid slaves .!frame -row 1 => (.!frame.!button2)');
  R(F.GridSlaves(-1, 1));
  Step('f.grid_slaves(column=1)',
    'grid slaves .!frame -column 1 => (.!frame.!button2, .!frame.!button)');
  F.ColumnConfigure(0, ['weight', 1, 'minsize', 20]);
  Step('f.columnconfigure(0, weight=1, minsize=20)',
    'grid columnconfigure .!frame 0 -weight 1 -minsize 20 => None');
  R(F.GridColumnConfigure(0, []));
  Step('f.columnconfigure(0)',
    'grid columnconfigure .!frame 0 => {minsize: 20, pad: 0, uniform: Non' +
      'e, weight: 1}');
  R(F.GridColumnConfigure(0, ['weight']));
  Step('f.columnconfigure(0, ''weight'')',
    'grid columnconfigure .!frame 0 -weight => 1');
  F.RowConfigure(TkTuple([0, 1]), ['pad', 3, 'uniform', 'u']);
  Step('f.rowconfigure((0, 1), pad=3, uniform=''u'')',
    'grid rowconfigure .!frame {0 1} -pad 3 -uniform u => None');
  R(F.GridRowConfigure(1, []));
  Step('f.rowconfigure(1)',
    'grid rowconfigure .!frame 1 => {minsize: 0, pad: 3, uniform: u, weig' +
      'ht: 0}');
  R(F.GridPropagate);
  Step('f.grid_propagate()', 'grid propagate .!frame => True');
  F.GridPropagate(True);
  Step('f.grid_propagate(True)', 'grid propagate .!frame 1 => None');
  F.GridAnchor('center');
  Step('f.grid_anchor(''center'')', 'grid anchor .!frame center => None');
  B.GridRemove;
  Step('b.grid_remove()', 'grid remove .!frame.!button => None');
  B.Grid;
  Step('b.grid()', 'grid configure .!frame.!button => None');
  R(B.GridInfo);
  Step('b.grid_info()',
    'grid info .!frame.!button => {in: .!frame, column: 1, row: 0, column' +
      'span: 1, rowspan: 1, ipadx: 0, ipady: 0, padx: 0, pady: 0, sticky: n' +
      'esw}');
  B.GridForget;
  Step('b.grid_forget()', 'grid forget .!frame.!button => None');
  R(B.GridInfo);
  Step('b.grid_info()', 'grid info .!frame.!button => {}');
  B.Place(['x', 5, 'y', 6, 'relwidth', 0.5, 'anchor', 'nw']);
  Step('b.place(x=5, y=6, relwidth=0.5, anchor=''nw'')',
    'place configure .!frame.!button -x 5 -y 6 -relwidth 0.5 -anchor nw =' +
      '> None');
  R(B.PlaceInfo);
  Step('b.place_info()',
    'place info .!frame.!button => {in: .!frame, x: 5, relx: 0, y: 6, rel' +
      'y: 0, width: '''', relwidth: 0.5, height: '''', relheight: '''', anch' +
      'or: nw, bordermode: inside}');
  B.PlaceConfigure(['bordermode', 'outside']);
  Step('b.place_configure(bordermode=''outside'')',
    'place configure .!frame.!button -bordermode outside => None');
  R(F.PlaceSlaves);
  Step('f.place_slaves()', 'place slaves .!frame => (.!frame.!button)');
  B.PlaceForget;
  Step('b.place_forget()', 'place forget .!frame.!button => None');
  B.Lower;
  Step('b.lower()', 'lower .!frame.!button => None');
  B.Lift(B2);
  Step('b.lift(b2)', 'raise .!frame.!button .!frame.!button2 => None');
  B.TkRaise;
  Step('b.tkraise()', 'raise .!frame.!button => None');
  R(B.Master);
  Step('b.master', ' => .!frame');
  R(F.WinfoChildren);
  Step('f.winfo_children()',
    'winfo children .!frame => (.!frame.!button2, .!frame.!button)');
  F.DestroyWidget;
  Step('f.destroy()',
    'destroy .!frame.!button; destroy .!frame.!button2; destroy .!frame =' +
      '> None');
  R(Root.WinfoChildren);
  Step('root.winfo_children()', 'winfo children . => ()');
end;

procedure TestVariables;
var
  V, V2: Tkinter.TStringVar;
  I: Tkinter.TIntVar;
  D: Tkinter.TDoubleVar;
  Bo: Tkinter.TBooleanVar;
  T: string;
begin
  Open('Variables');
  V := Tkinter.TStringVar.Create(Root);
  Step('v = StringVar(root)', ' => None');
  R(V);
  Step('v', ' => PY_VAR0');
  R(V.Get);
  Step('v.get()', ' => ''''');
  V.SetValue('text');
  Step('v.set(''text'')', ' => None');
  R(V.Get);
  Step('v.get()', ' => text');
  V2 := Tkinter.TStringVar.Create(Root, 'start', 'named');
  Step('v2 = StringVar(root, ''start'', ''named'')', ' => None');
  R(V2);
  Step('v2', ' => named');
  R(V2.Get);
  Step('v2.get()', ' => start');
  I := Tkinter.TIntVar.Create(Root, 5);
  Step('i = IntVar(root, 5)', ' => None');
  R(I.Get);
  Step('i.get()', ' => 5');
  I.SetValue('7');
  Step('i.set(''7'')', ' => None');
  R(I.Get);
  Step('i.get()', ' => 7');
  I.SetValue('7.9');
  Step('i.set(''7.9'')', ' => None');
  R(I.Get);
  Step('i.get()', ' => 7');
  D := Tkinter.TDoubleVar.Create(Root);
  Step('d = DoubleVar(root)', ' => None');
  R(D.Get);
  Step('d.get()', ' => 0.0');
  D.SetValue(0.1);
  Step('d.set(0.1)', ' => None');
  R(D.Get);
  Step('d.get()', ' => 0.1');
  D.SetValue('1e3');
  Step('d.set(''1e3'')', ' => None');
  R(D.Get);
  Step('d.get()', ' => 1000.0');
  Bo := Tkinter.TBooleanVar.Create(Root, True);
  Step('bo = BooleanVar(root, True)', ' => None');
  R(Bo.Get);
  Step('bo.get()', ' => True');
  Bo.SetValue('off');
  Step('bo.set(''off'')', ' => None');
  R(Bo.Get);
  Step('bo.get()', ' => False');
  Bo.SetValue(1);
  Step('bo.set(1)', ' => None');
  R(Bo.Get);
  Step('bo.get()', ' => True');
  T := V.TraceAdd('write', @CbArgs);
  Step('t = v.trace_add(''write'', cbargs)',
    'trace add variable PY_VAR0 write <cb> => None');
  V.SetValue('again');
  Step('v.set(''again'')', 'cbargs (PY_VAR0, '''', write) => None');
  V.TraceRemove('write', T);
  Step('v.trace_remove(''write'', t)',
    'trace remove variable PY_VAR0 write <cb>; trace info variable PY_VAR' +
      '0 => None');
  V.SetValue('more');
  Step('v.set(''more'')', ' => None');
  T := V.TraceVariable('r', @CbArgs);
  Step('t = v.trace_variable(''r'', cbargs)',
    'trace variable PY_VAR0 r <cb> => None');
  R(V.Get);
  Step('v.get()', 'cbargs (PY_VAR0, '''', r) => more');
  V.TraceVDelete('r', T);
  Step('v.trace_vdelete(''r'', t)',
    'trace vdelete PY_VAR0 r <cb>; trace info variable PY_VAR0 => None');
  I.SetValue('no');
  Step('i.set(''no'')', ' => None');
  try
    R(I.Get);
  except
    on E: Exception do Err(E);
  end;
  Step('i.get()',
    ' => !_tkinter.TclError: expected floating-point number but got "no"');
  V.SetValue(TkTuple(['a', 'b c']));
  Step('v.set((''a'', ''b c''))', ' => None');
  R(V.Get);
  Step('v.get()', ' => (''a'', ''b c'')');
  V.SetValue(TkTuple(['a']));
  Step('v.set((''a'',))', ' => None');
  R(V.Get);
  Step('v.get()', ' => (''a'',)');
  V.SetValue(TkTuple([1, 2.5, TkTuple(['x', 'it''s']), True, #$C3#$A9#10]));
  Step('v.set((1, 2.5, (''x'', "it''s"), True, ''\u00e9\n''))', ' => None');
  R(V.Get);
  Step('v.get()', ' => (1, 2.5, (''x'', "it''s"), 1, '''#$C3#$A9'\\n'')');
  V.SetValue(TkTuple([]));
  Step('v.set(())', ' => None');
  R(V.Get);
  Step('v.get()', ' => ''''');
  V.SetValue(12);
  Step('v.set(12)', ' => None');
  R(V.Get);
  Step('v.get()', ' => 12');
  V.SetValue(1.5);
  Step('v.set(1.5)', ' => None');
  R(V.Get);
  Step('v.get()', ' => 1.5');
end;

procedure TestTracing;
begin
  Open('Tracing');
  R(Root.Tk.GetTrace);
  Step('root.tk.gettrace()', ' => None');
  Root.Tk.SetTrace(@CbArgs);
  Step('root.tk.settrace(cbargs)',
    'cbargs ((eval, set quiet 1; set x $log; set log {}; set quiet 0; set' +
      ' x)) => None');
  Root.Title('A title');
  Step('root.title(''A title'')',
    'cbargs ((wm, title, ., A title)); cbargs ((eval, set quiet 1; set x ' +
      '$log; set log {}; set quiet 0; set x)); wm title . {A title} => ''''');
  R(Root.Tk.Eval('set a {b c}'));
  Step('root.tk.eval(''set a {b c}'')',
    'cbargs ((eval, set a {b c})); cbargs ((eval, set quiet 1; set x $log' +
      '; set log {}; set quiet 0; set x)) => b c');
  R(Root.Tk.RecordScript('set a 5'));
  Step('root.tk.record(''set a 5'')',
    'cbargs ((history, add, set a 5, exec)); cbargs ((eval, set quiet 1; ' +
      'set x $log; set log {}; set quiet 0; set x)) => ''''');
  R(Root.Tk.ExprString('1 + 2'));
  Step('root.tk.exprstring(''1 + 2'')',
    'cbargs ((expr, 1 + 2)); cbargs ((eval, set quiet 1; set x $log; set ' +
      'log {}; set quiet 0; set x)) => 3');
  R(Root.Tk.ExprLong('1 + 2'));
  Step('root.tk.exprlong(''1 + 2'')',
    'cbargs ((expr, 1 + 2)); cbargs ((eval, set quiet 1; set x $log; set ' +
      'log {}; set quiet 0; set x)) => 3');
  R(Root.Tk.ExprDouble('1 + 2'));
  Step('root.tk.exprdouble(''1 + 2'')',
    'cbargs ((expr, 1 + 2)); cbargs ((eval, set quiet 1; set x $log; set ' +
      'log {}; set quiet 0; set x)) => 3.0');
  R(Root.Tk.ExprBoolean('1 + 2'));
  Step('root.tk.exprboolean(''1 + 2'')',
    'cbargs ((expr, 1 + 2)); cbargs ((eval, set quiet 1; set x $log; set ' +
      'log {}; set quiet 0; set x)) => 1');
  Root.Tk.SetVar('b', 'x y');
  Step('root.tk.setvar(''b'', ''x y'')',
    'cbargs ((set, b, x y)); cbargs ((eval, set quiet 1; set x $log; set ' +
      'log {}; set quiet 0; set x)) => None');
  Root.Tk.SetVar('arr', 'k', TkTuple([1, 'z']));
  Step('root.tk.setvar(''arr'', ''k'', (1, ''z''))',
    'cbargs ((set, arr(k), (1, z))); cbargs ((eval, set quiet 1; set x $l' +
      'og; set log {}; set quiet 0; set x)) => None');
  R(Root.Tk.GetVar('arr', 'k'));
  Step('root.tk.getvar(''arr'', ''k'')',
    'cbargs ((eval, set quiet 1; set x $log; set log {}; set quiet 0; set' +
      ' x)) => (1, z)');
  Root.Tk.UnsetVar('arr', 'k');
  Step('root.tk.unsetvar(''arr'', ''k'')',
    'cbargs ((unset, arr(k))); cbargs ((eval, set quiet 1; set x $log; se' +
      't log {}; set quiet 0; set x)) => None');
  Root.Tk.UnsetVar('b');
  Step('root.tk.unsetvar(''b'')',
    'cbargs ((unset, b)); cbargs ((eval, set quiet 1; set x $log; set log' +
      ' {}; set quiet 0; set x)) => None');
  Root.Tk.GlobalSetVar('b', 3);
  Step('root.tk.globalsetvar(''b'', 3)',
    'cbargs ((uplevel, #0, set, b, 3)); cbargs ((eval, set quiet 1; set x' +
      ' $log; set log {}; set quiet 0; set x)) => None');
  Root.Tk.GlobalSetVar('arr', 'k', 2.5);
  Step('root.tk.globalsetvar(''arr'', ''k'', 2.5)',
    'cbargs ((uplevel, #0, set, arr(k), 2.5)); cbargs ((eval, set quiet 1' +
      '; set x $log; set log {}; set quiet 0; set x)) => None');
  Root.Tk.GlobalUnsetVar('arr', 'k');
  Step('root.tk.globalunsetvar(''arr'', ''k'')',
    'cbargs ((uplevel, #0, unset, arr(k))); cbargs ((eval, set quiet 1; s' +
      'et x $log; set log {}; set quiet 0; set x)) => None');
  Root.Tk.GlobalUnsetVar('b');
  Step('root.tk.globalunsetvar(''b'')',
    'cbargs ((uplevel, #0, unset, b)); cbargs ((eval, set quiet 1; set x ' +
      '$log; set log {}; set quiet 0; set x)) => None');
  try
    Root.Tk.UnsetVar('b');
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.unsetvar(''b'')',
    'cbargs ((unset, b)); cbargs ((eval, set quiet 1; set x $log; set log' +
      ' {}; set quiet 0; set x)) => !_tkinter.TclError: can''t unset "b": no' +
      ' such variable');
  try
    Root.Tk.DeleteCommand('nosuch');
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.deletecommand(''nosuch'')',
    'cbargs ((rename, nosuch, '''')); cbargs ((eval, set quiet 1; set x $l' +
      'og; set log {}; set quiet 0; set x)) => !_tkinter.TclError: can''t de' +
      'lete Tcl command');
  try
    R(Root.Tk.EvalFile('/nosuch'));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.evalfile(''/nosuch'')',
    'cbargs ((source, /nosuch)); cbargs ((eval, set quiet 1; set x $log; ' +
      'set log {}; set quiet 0; set x)) => !_tkinter.TclError: couldn''t rea' +
      'd file "/nosuch": no such file or directory');
  Root.Tk.SetTrace(TkNone);
  Step('root.tk.settrace(None)', ' => None');
  Root.Title('B');
  Step('root.title(''B'')', 'wm title . B => ''''');
  R(Root.Title);
  Step('root.title()', 'wm title . => B');
end;

procedure TestNullCharacters;
begin
  Open('Null characters');
  try
    R(Root.Tk.Eval('string length "a'#0'b"'));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.eval(''string length "a\0b"'')',
    ' => !ValueError: embedded null character');
  R(Root.Tk.Call(['string', 'length', 'a'#0'b']));
  Step('root.tk.call(''string'', ''length'', ''a\0b'')', ' => 3');
  Root.Tk.SetVar('n', 'x'#0'y');
  Step('root.tk.setvar(''n'', ''x\0y'')', ' => None');
  R(Root.Tk.Eval('string length $n'));
  Step('root.tk.eval(''string length $n'')', ' => 3');
  try
    Root.Tk.SetVar('n'#0, 1);
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.setvar(''n\0'', 1)',
    ' => !ValueError: embedded null character');
  try
    R(Root.Tk.ExprLong('1'#0));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.exprlong(''1\0'')',
    ' => !ValueError: embedded null character');
  try
    Root.Tk.DeleteCommand('a'#0);
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.deletecommand(''a\0'')',
    ' => !ValueError: embedded null character');
  R(Root.Tk.Call(['string', 'index', 'a'#0'b', 2]));
  Step('root.tk.call(''string'', ''index'', ''a\0b'', 2)', ' => b');
end;

procedure TestClassesAsOptions;
var
  A: Tkinter.TLabel;
  B: Tkinter.TButton;
  C: Tkinter.TFrame;
  D: Tkinter.TEntry;
begin
  Open('Classes as options');
  A := Tkinter.TLabel.Create(Root, ['text', 'A', 'Pack', TkDict(['side',
    'left', 'padx', 3])]);
  Step('a = Label(root, {''text'': ''A'', Pack: {''side'': ''left'', ''padx'': ' +
    '3}})',
    'label .!label -text A; pack configure .!label -side left -padx 3 => ' +
      'None');
  R(A.PackInfo);
  Step('a.pack_info()',
    'pack info .!label => {in: ., anchor: center, expand: 0, fill: none, ' +
      'ipadx: 0, ipady: 0, padx: 3, pady: 0, side: left}');
  B := Tkinter.TButton.Create(Root, ['Place', TkDict(['x', 5, 'y', 6])]);
  Step('b = Button(root, {Place: {''x'': 5, ''y'': 6}})',
    'button .!button; place configure .!button -x 5 -y 6 => None');
  R(B.PlaceInfo);
  Step('b.place_info()',
    'place info .!button => {in: ., x: 5, relx: 0, y: 6, rely: 0, width: ' +
      ''''', relwidth: '''', height: '''', relheight: '''', anchor: nw, bord' +
      'ermode: inside}');
  C := Tkinter.TFrame.Create(Root);
  Step('c = Frame(root)', 'frame .!frame => None');
  D := Tkinter.TEntry.Create(C, ['Grid', TkDict(['row', 2, 'column', 1]),
    'width', 4]);
  Step('d = Entry(c, {Grid: {''row'': 2, ''column'': 1}, ''width'': 4})',
    'entry .!frame.!entry -width 4; grid configure .!frame.!entry -row 2 ' +
      '-column 1 => None');
  R(D.GridInfo);
  Step('d.grid_info()',
    'grid info .!frame.!entry => {in: .!frame, column: 1, row: 2, columns' +
      'pan: 1, rowspan: 1, ipadx: 0, ipady: 0, padx: 0, pady: 0, sticky: ''' +
      '''}');
end;

procedure TestSimpleWidgets;
var
  L: Tkinter.TLabel;
  V: Tkinter.TStringVar;
  B: Tkinter.TButton;
  I: Tkinter.TIntVar;
  C: Tkinter.TCheckbutton;
  R1, R2: Tkinter.TRadiobutton;
  M: Tkinter.TMessage;
  Lf: Tkinter.TLabelFrame;
  Mb: Tkinter.TMenubutton;
  S: Tkinter.TScale;
  Om: Tkinter.TOptionMenu;
  Tl: Tkinter.TToplevel;
begin
  Open('Simple widgets');
  L := Tkinter.TLabel.Create(Root, ['text', 'Label', 'bd', 2, 'relief',
    'sunken']);
  Step('l = Label(root, text=''Label'', bd=2, relief=''sunken'')',
    'label .!label -text Label -bd 2 -relief sunken => None');
  R(L['text']);
  Step('l[''text'']', '.!label cget -text => Label');
  R(L['relief']);
  Step('l[''relief'']', '.!label cget -relief => sunken');
  R(L.CGet('bd'));
  Step('l.cget(''bd'')', '.!label cget -bd => 2');
  R(L.Configure('text'));
  Step('l.configure(''text'')',
    '.!label configure -text => (text, text, Text, '''', Label)');
  L.Configure(['text', 'New', 'fg', 'red']);
  Step('l.configure(text=''New'', fg=''red'')',
    '.!label configure -text New -fg red => None');
  R(L['text']);
  Step('l[''text'']', '.!label cget -text => New');
  R(L.Keys);
  Step('l.keys()',
    '.!label configure => (activebackground, activeforeground, anchor, ba' +
      'ckground, bd, bg, bitmap, borderwidth, compound, cursor, disabledfor' +
      'eground, fg, font, foreground, height, highlightbackground, highligh' +
      'tcolor, highlightthickness, image, justify, padx, pady, relief, stat' +
      'e, takefocus, text, textvariable, underline, width, wraplength)');
  L.Pack;
  Step('l.pack()', 'pack configure .!label => None');
  try
    R(L.CGet('nosuch'));
  except
    on E: Exception do Err(E);
  end;
  Step('l.cget(''nosuch'')',
    '.!label cget -nosuch => !_tkinter.TclError: unknown option "-nosuch"');
  try
    L.Configure(['nosuch', 1]);
  except
    on E: Exception do Err(E);
  end;
  Step('l.configure(nosuch=1)',
    '.!label configure -nosuch 1 => !_tkinter.TclError: unknown option "-' +
      'nosuch"');
  V := Tkinter.TStringVar.Create(Root, 'var');
  Step('v = StringVar(root, ''var'')', ' => None');
  L.Config(['textvariable', V]);
  Step('l.config(textvariable=v)',
    '.!label configure -textvariable PY_VAR4 => None');
  R(L['text']);
  Step('l[''text'']', '.!label cget -text => var');
  V.SetValue('changed');
  Step('v.set(''changed'')', ' => None');
  R(L['text']);
  Step('l[''text'']', '.!label cget -text => changed');
  B := Tkinter.TButton.Create(Root, ['text', 'Push', 'command', @Cb, 'padx',
    3]);
  Step('b = Button(root, text=''Push'', command=cb, padx=3)',
    'button .!button -text Push -command <cb> -padx 3 => None');
  R(B.Invoke);
  Step('b.invoke()', 'cb; .!button invoke => None');
  B['command'] := @CbArgs;
  Step('b[''command''] = cbargs', '.!button configure -command <cb> => None');
  R(B.Invoke);
  Step('b.invoke()', 'cbargs (); .!button invoke => None');
  B.Config(['command', @Ret]);
  Step('b.config(command=ret)', '.!button configure -command <cb> => None');
  R(B.Invoke);
  Step('b.invoke()', '.!button invoke => returned');
  B.Flash;
  Step('b.flash()', '.!button flash => None');
  B.Config(['state', 'disabled']);
  Step('b.config(state=''disabled'')',
    '.!button configure -state disabled => None');
  R(B['state']);
  Step('b[''state'']', '.!button cget -state => disabled');
  I := Tkinter.TIntVar.Create(Root);
  Step('i = IntVar(root)', ' => None');
  C := Tkinter.TCheckbutton.Create(Root, ['text', 'Check', 'variable', I,
    'command', @Cb]);
  Step('c = Checkbutton(root, text=''Check'', variable=i, command=cb)',
    'checkbutton .!checkbutton-1 -text Check -variable PY_VAR5 -command <' +
      'cb> => None');
  R(C.Invoke);
  Step('c.invoke()', 'cb; .!checkbutton-1 invoke => None');
  R(I.Get);
  Step('i.get()', ' => 1');
  C.Toggle;
  Step('c.toggle()', '.!checkbutton-1 toggle => None');
  R(I.Get);
  Step('i.get()', ' => 0');
  C.Select;
  Step('c.select()', '.!checkbutton-1 select => None');
  R(I.Get);
  Step('i.get()', ' => 1');
  C.Deselect;
  Step('c.deselect()', '.!checkbutton-1 deselect => None');
  R(I.Get);
  Step('i.get()', ' => 0');
  R1 := Tkinter.TRadiobutton.Create(Root, ['text', 'R1', 'variable', I,
    'value', 1]);
  Step('r1 = Radiobutton(root, text=''R1'', variable=i, value=1)',
    'radiobutton .!radiobutton -text R1 -variable PY_VAR5 -value 1 => Non' +
      'e');
  R2 := Tkinter.TRadiobutton.Create(Root, ['text', 'R2', 'variable', I,
    'value', 2, 'command', @Cb]);
  Step('r2 = Radiobutton(root, text=''R2'', variable=i, value=2, command=cb)',
    'radiobutton .!radiobutton2 -text R2 -variable PY_VAR5 -value 2 -comm' +
      'and <cb> => None');
  R1.Select;
  Step('r1.select()', '.!radiobutton select => None');
  R(I.Get);
  Step('i.get()', ' => 1');
  R(R2.Invoke);
  Step('r2.invoke()', 'cb; .!radiobutton2 invoke => None');
  R(I.Get);
  Step('i.get()', ' => 2');
  R2.Deselect;
  Step('r2.deselect()', '.!radiobutton2 deselect => None');
  M := Tkinter.TMessage.Create(Root, ['text', 'A long message', 'width',
    60]);
  Step('m = Message(root, text=''A long message'', width=60)',
    'message .!message -text {A long message} -width 60 => None');
  R(M.CGet('width'));
  Step('m.cget(''width'')', '.!message cget -width => 60');
  Lf := Tkinter.TLabelFrame.Create(Root, ['text', 'Group', 'labelanchor',
    'n']);
  Step('lf = LabelFrame(root, text=''Group'', labelanchor=''n'')',
    'labelframe .!labelframe -text Group -labelanchor n => None');
  R(Lf.CGet('labelanchor'));
  Step('lf.cget(''labelanchor'')', '.!labelframe cget -labelanchor => n');
  Mb := Tkinter.TMenubutton.Create(Root, ['text', 'Menu']);
  Step('mb = Menubutton(root, text=''Menu'')',
    'menubutton .!menubutton -text Menu => None');
  R(Mb['direction']);
  Step('mb[''direction'']', '.!menubutton cget -direction => below');
  S := Tkinter.TScale.Create(Root, ['from_', 0, 'to', 10, 'orient',
    'horizontal', 'command', @CbArgs]);
  Step('s = Scale(root, from_=0, to=10, orient=''horizontal'', command=cbargs)',
    'scale .!scale -from 0 -to 10 -orient horizontal -command <cb> => Non' +
      'e');
  S.SetValue(4);
  Step('s.set(4)', '.!scale set 4 => None');
  R(S.Get);
  Step('s.get()', '.!scale get => 4');
  S.Config(['resolution', 0.5]);
  Step('s.config(resolution=0.5)',
    '.!scale configure -resolution 0.5 => None');
  S.SetValue(4.5);
  Step('s.set(4.5)', '.!scale set 4.5 => None');
  R(S.Get);
  Step('s.get()', '.!scale get => 4.5');
  R(S['from']);
  Step('s[''from'']', '.!scale cget -from => 0.0');
  R(S['to']);
  Step('s[''to'']', '.!scale cget -to => 10.0');
  Root.Update;
  Step('root.update()', ' => None');
  R(S.Identify(-5, -5));
  Step('s.identify(-5, -5)', '.!scale identify -5 -5 => ''''');
  Om := Tkinter.TOptionMenu.Create(Root, V, 'one', ['two', 'three']);
  Step('om = OptionMenu(root, v, ''one'', ''two'', ''three'')',
    'menubutton .!optionmenu -borderwidth 2 -textvariable PY_VAR4 -indica' +
      'toron 1 -relief raised -anchor c -highlightthickness 2; menu .!optio' +
      'nmenu.menu -tearoff 0; .!optionmenu.menu add command -label one -com' +
      'mand <cb>; .!optionmenu.menu add command -label two -command <cb>; .' +
      '!optionmenu.menu add command -label three -command <cb>; .!optionmen' +
      'u configure -menu .!optionmenu.menu => None');
  R(V.Get);
  Step('v.get()', ' => changed');
  R(Om.Menu.EntryCGet(1, 'label'));
  Step('om[''menu''].entrycget(1, ''label'')',
    '.!optionmenu.menu entrycget 1 -label => two');
  R(Om.Menu.Invoke(2));
  Step('om[''menu''].invoke(2)', '.!optionmenu.menu invoke 2 => None');
  R(V.Get);
  Step('v.get()', ' => three');
  Om.DestroyWidget;
  Step('om.destroy()',
    'destroy .!optionmenu.menu; destroy .!optionmenu => None');
  Tl := Tkinter.TToplevel.Create(Root, ['width', 100, 'height', 80]);
  Step('tl = Toplevel(root, width=100, height=80)',
    'toplevel .!toplevel -width 100 -height 80; wm iconname .; wm iconnam' +
      'e .!toplevel {}; wm title .; wm title .!toplevel tk; wm protocol .!t' +
      'oplevel WM_DELETE_WINDOW <cb> => None');
  Tl.Transient(Root);
  Step('tl.transient(root)', 'wm transient .!toplevel . => ''''');
  R(Tl.Transient);
  Step('tl.transient()', 'wm transient .!toplevel => .');
  Tl.Withdraw;
  Step('tl.withdraw()', 'wm withdraw .!toplevel => ''''');
  R(Tl.State);
  Step('tl.state()', 'wm state .!toplevel => withdrawn');
  Tl.Deiconify;
  Step('tl.deiconify()', 'wm deiconify .!toplevel => ''''');
  Tl.Title('Top');
  Step('tl.title(''Top'')', 'wm title .!toplevel Top => ''''');
  R(Tl.Title);
  Step('tl.title()', 'wm title .!toplevel => Top');
  Tl.DestroyWidget;
  Step('tl.destroy()', 'destroy .!toplevel => None');
end;

procedure TestEntrySpinboxListbox;
var
  E: Tkinter.TEntry;
  Vc: string;
  Sb: Tkinter.TSpinbox;
  Lb: Tkinter.TListbox;
  V: Tkinter.TStringVar;
  Bar: Tkinter.TScrollbar;
begin
  Open('Entry, Spinbox, Listbox');
  E := Tkinter.TEntry.Create(Root, ['width', 20]);
  Step('e = Entry(root, width=20)', 'entry .!entry -width 20 => None');
  E.Pack;
  Step('e.pack()', 'pack configure .!entry => None');
  E.Insert(0, 'hello world');
  Step('e.insert(0, ''hello world'')',
    '.!entry insert 0 {hello world} => None');
  R(E.Get);
  Step('e.get()', '.!entry get => hello world');
  E.Delete(0, 6);
  Step('e.delete(0, 6)', '.!entry delete 0 6 => None');
  R(E.Get);
  Step('e.get()', '.!entry get => world');
  E.Insert('end', '!');
  Step('e.insert(''end'', ''!'')', '.!entry insert end ! => None');
  R(E.Index('end'));
  Step('e.index(''end'')', '.!entry index end => 6');
  E.ICursor(2);
  Step('e.icursor(2)', '.!entry icursor 2 => None');
  R(E.Index('insert'));
  Step('e.index(''insert'')', '.!entry index insert => 2');
  E.SelectionRange(1, 3);
  Step('e.selection_range(1, 3)', '.!entry selection range 1 3 => None');
  R(E.SelectionPresent);
  Step('e.selection_present()', '.!entry selection present => True');
  R(E.Index('sel.first'));
  Step('e.index(''sel.first'')', '.!entry index sel.first => 1');
  R(E.SelectionGet);
  Step('e.selection_get()',
    'tk windowingsystem; selection get -displayof .!entry -type UTF8_STRI' +
      'NG => or');
  E.SelectClear;
  Step('e.select_clear()', '.!entry selection clear => None');
  R(E.SelectPresent);
  Step('e.select_present()', '.!entry selection present => False');
  E.SelectionFrom(1);
  Step('e.selection_from(1)', '.!entry selection from 1 => None');
  E.SelectionTo(4);
  Step('e.selection_to(4)', '.!entry selection to 4 => None');
  E.SelectionAdjust(5);
  Step('e.selection_adjust(5)', '.!entry selection adjust 5 => None');
  E.SelectRange(0, 'end');
  Step('e.select_range(0, ''end'')', '.!entry selection range 0 end => None');
  E.Delete(0, 'end');
  Step('e.delete(0, ''end'')', '.!entry delete 0 end => None');
  R(E.Get);
  Step('e.get()', '.!entry get => ''''');
  Root.Update;
  Step('root.update()', ' => None');
  R(E.XView);
  Step('e.xview()', '.!entry xview => (0.0, 1.0)');
  E.XViewMoveTo(0.5);
  Step('e.xview_moveto(0.5)', '.!entry xview moveto 0.5 => None');
  E.XViewScroll(1, 'units');
  Step('e.xview_scroll(1, ''units'')',
    '.!entry xview scroll 1 units => None');
  E.Config(['show', '*', 'state', 'readonly']);
  Step('e.config(show=''*'', state=''readonly'')',
    '.!entry configure -show * -state readonly => None');
  R(E['show']);
  Step('e[''show'']', '.!entry cget -show => *');
  Vc := Root.RegisterFunc(@CheckText);
  Step('vc = root.register(check)', ' => None');
  E.Config(['state', 'normal', 'validate', 'key', 'validatecommand',
    TkTuple([Vc, '%P', '%d'])]);
  Step('e.config(state=''normal'', validate=''key'', validatecommand=(vc, ''%P' +
    ''', ''%d''))',
    '.!entry configure -state normal -validate key -validatecommand {<cb>' +
      ' %P %d} => None');
  E.Insert(0, 'abc');
  Step('e.insert(0, ''abc'')', 'check abc 1; .!entry insert 0 abc => None');
  R(E.Get);
  Step('e.get()', '.!entry get => abc');
  E.Insert(0, 'xyz');
  Step('e.insert(0, ''xyz'')',
    'check xyzabc 1; .!entry insert 0 xyz => None');
  R(E.Get);
  Step('e.get()', '.!entry get => abc');
  E.ScanMark(3);
  Step('e.scan_mark(3)', '.!entry scan mark 3 => None');
  E.ScanDragTo(5);
  Step('e.scan_dragto(5)', '.!entry scan dragto 5 => None');
  Sb := Tkinter.TSpinbox.Create(Root, ['from_', 0, 'to', 5, 'increment', 0.5,
    'command', @Cb]);
  Step('sb = Spinbox(root, from_=0, to=5, increment=0.5, command=cb)',
    'spinbox .!spinbox -from 0 -to 5 -increment 0.5 -command <cb> => None');
  R(Sb.Get);
  Step('sb.get()', '.!spinbox get => 0.0');
  Sb.Invoke('buttonup');
  Step('sb.invoke(''buttonup'')', 'cb; .!spinbox invoke buttonup => ''''');
  R(Sb.Get);
  Step('sb.get()', '.!spinbox get => 0.5');
  Sb.Delete(0, 'end');
  Step('sb.delete(0, ''end'')', '.!spinbox delete 0 end => ''''');
  Sb.Insert(0, '3');
  Step('sb.insert(0, ''3'')', '.!spinbox insert 0 3 => ''''');
  R(Sb.Index('end'));
  Step('sb.index(''end'')', '.!spinbox index end => 1');
  Sb.Invoke('buttondown');
  Step('sb.invoke(''buttondown'')',
    'cb; .!spinbox invoke buttondown => ''''');
  R(Sb.Get);
  Step('sb.get()', '.!spinbox get => 2.5');
  Sb.SelectionRange(0, 1);
  Step('sb.selection_range(0, 1)', '.!spinbox selection range 0 1 => None');
  R(Sb.SelectionGet);
  Step('sb.selection_get()',
    'selection get -displayof .!spinbox -type UTF8_STRING => 2');
  Sb.Config(['values', TkTuple(['a', 'b c', 'd'])]);
  Step('sb.config(values=(''a'', ''b c'', ''d''))',
    '.!spinbox configure -values {a {b c} d} => None');
  R(Sb['values']);
  Step('sb[''values'']', '.!spinbox cget -values => a {b c} d');
  Sb.Invoke('buttonup');
  Step('sb.invoke(''buttonup'')', 'cb; .!spinbox invoke buttonup => ''''');
  R(Sb.Get);
  Step('sb.get()', '.!spinbox get => b c');
  Lb := Tkinter.TListbox.Create(Root, ['height', 5, 'selectmode',
    'extended']);
  Step('lb = Listbox(root, height=5, selectmode=''extended'')',
    'listbox .!listbox -height 5 -selectmode extended => None');
  Lb.Pack;
  Step('lb.pack()', 'pack configure .!listbox => None');
  Lb.Insert('end', ['a', 'b c', 'd']);
  Step('lb.insert(''end'', ''a'', ''b c'', ''d'')',
    '.!listbox insert end a {b c} d => None');
  Lb.Insert(1, ['new']);
  Step('lb.insert(1, ''new'')', '.!listbox insert 1 new => None');
  R(Lb.Size);
  Step('lb.size()', '.!listbox size => 4');
  R(Lb.Get(0));
  Step('lb.get(0)', '.!listbox get 0 => a');
  R(Lb.Get(0, 'end'));
  Step('lb.get(0, ''end'')', '.!listbox get 0 end => (a, new, b c, d)');
  R(Lb.Get(9));
  Step('lb.get(9)', '.!listbox get 9 => ''''');
  R(Lb.Get(1));
  Step('lb.get(1)', '.!listbox get 1 => new');
  R(Lb.Index('end'));
  Step('lb.index(''end'')', '.!listbox index end => 4');
  Lb.SelectionSet(1, 2);
  Step('lb.selection_set(1, 2)', '.!listbox selection set 1 2 => None');
  R(Lb.CurSelection);
  Step('lb.curselection()', '.!listbox curselection => (1, 2)');
  R(Lb.SelectionIncludes(1));
  Step('lb.selection_includes(1)', '.!listbox selection includes 1 => True');
  R(Lb.SelectionIncludes(3));
  Step('lb.selection_includes(3)', '.!listbox selection includes 3 => False');
  Lb.SelectionClear(1);
  Step('lb.selection_clear(1)', '.!listbox selection clear 1 => None');
  R(Lb.CurSelection);
  Step('lb.curselection()', '.!listbox curselection => (2)');
  Lb.SelectionSet(0);
  Step('lb.select_set(0)', '.!listbox selection set 0 => None');
  Lb.SelectionAnchor(0);
  Step('lb.selection_anchor(0)', '.!listbox selection anchor 0 => None');
  Lb.Activate(2);
  Step('lb.activate(2)', '.!listbox activate 2 => None');
  R(Lb.Index('active'));
  Step('lb.index(''active'')', '.!listbox index active => 2');
  Lb.See(3);
  Step('lb.see(3)', '.!listbox see 3 => None');
  R(Lb.ItemConfigure(1, ['background', 'red']));
  Step('lb.itemconfigure(1, background=''red'')',
    '.!listbox itemconfigure 1 -background red => None');
  R(Lb.ItemCGet(1, 'background'));
  Step('lb.itemcget(1, ''background'')',
    '.!listbox itemcget 1 -background => red');
  Lb.Delete(0);
  Step('lb.delete(0)', '.!listbox delete 0 => None');
  R(Lb.Get(0, 'end'));
  Step('lb.get(0, ''end'')', '.!listbox get 0 end => (new, b c, d)');
  Lb.Delete(0, 'end');
  Step('lb.delete(0, ''end'')', '.!listbox delete 0 end => None');
  R(Lb.Size);
  Step('lb.size()', '.!listbox size => 0');
  R(Lb.CurSelection);
  Step('lb.curselection()', '.!listbox curselection => ()');
  Root.Update;
  Step('root.update()', ' => None');
  R(Lb.YView);
  Step('lb.yview()', '.!listbox yview => (0.0, 1.0)');
  R(Lb.XView);
  Step('lb.xview()', '.!listbox xview => (0.0, 1.0)');
  Lb.YViewScroll(1, 'pages');
  Step('lb.yview_scroll(1, ''pages'')',
    '.!listbox yview scroll 1 pages => None');
  Lb.XViewMoveTo(0.0);
  Step('lb.xview_moveto(0.0)', '.!listbox xview moveto 0.0 => None');
  V := Tkinter.TStringVar.Create(Root);
  Step('v = StringVar(root)', ' => None');
  Lb.Config(['listvariable', V]);
  Step('lb.config(listvariable=v)',
    '.!listbox configure -listvariable PY_VAR6 => None');
  V.SetValue(TkTuple(['x', 'y z']));
  Step('v.set((''x'', ''y z''))', ' => None');
  R(Lb.Get(0, 'end'));
  Step('lb.get(0, ''end'')', '.!listbox get 0 end => (x, y z)');
  Bar := Tkinter.TScrollbar.Create(Root, ['command', @Lb.YViewArgs]);
  Step('bar = Scrollbar(root, command=lb.yview)',
    'scrollbar .!scrollbar -command <cb> => None');
  Bar.SetValue(0.25, 0.5);
  Step('bar.set(0.25, 0.5)', '.!scrollbar set 0.25 0.5 => None');
  R(Bar.Get);
  Step('bar.get()', '.!scrollbar get => (0.25, 0.5)');
  Bar.Activate('slider');
  Step('bar.activate(''slider'')', '.!scrollbar activate slider => None');
  R(Bar.Activate);
  Step('bar.activate()', '.!scrollbar activate => slider');
  R(Bar['orient']);
  Step('bar[''orient'']', '.!scrollbar cget -orient => vertical');
  Lb.Config(['yscrollcommand', @Bar.SetArgs]);
  Step('lb.config(yscrollcommand=bar.set)',
    '.!listbox configure -yscrollcommand <cb> => None');
  Lb.Insert('end',
    [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29]);
  Step('lb.insert(''end'', *range(30))',
    '.!listbox insert end 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 ' +
      '19 20 21 22 23 24 25 26 27 28 29 => None');
  Root.Update;
  Step('root.update()', '.!scrollbar set 0.0 0.15625 => None');
  Lb.YViewArgs(['moveto', '0.5']);
  Step('lb.yview(''moveto'', ''0.5'')', '.!listbox yview moveto 0.5 => None');
end;

procedure TestText;
var
  T: Tkinter.TText;
  I: Tkinter.TIntVar;
  Im: TPhotoImage;
begin
  Open('Text');
  T := Tkinter.TText.Create(Root, ['width', 20, 'height', 5, 'undo', True]);
  Step('t = Text(root, width=20, height=5, undo=True)',
    'text .!text -width 20 -height 5 -undo 1 => None');
  T.Pack;
  Step('t.pack()', 'pack configure .!text => None');
  T.Insert('1.0', 'first line'#10'second line'#10'third');
  Step('t.insert(''1.0'', ''first line\nsecond line\nthird'')',
    '.!text insert 1.0 {first line\nsecond line\nthird} => None');
  R(T.Get('1.0', 'end'));
  Step('t.get(''1.0'', ''end'')',
    '.!text get 1.0 end => first line\nsecond line\nthird\n');
  R(T.Get('1.0'));
  Step('t.get(''1.0'')', '.!text get 1.0 => f');
  R(T.Get('2.0', '2.end'));
  Step('t.get(''2.0'', ''2.end'')', '.!text get 2.0 2.end => second line');
  R(T.Index('end'));
  Step('t.index(''end'')', '.!text index end => 4.0');
  R(T.Index('2.0 lineend'));
  Step('t.index(''2.0 lineend'')', '.!text index {2.0 lineend} => 2.11');
  R(T.Compare('1.0', '<', '2.0'));
  Step('t.compare(''1.0'', ''<'', ''2.0'')',
    '.!text compare 1.0 < 2.0 => True');
  R(T.Count('1.0', '2.0', []));
  Step('t.count(''1.0'', ''2.0'')', '.!text count 1.0 2.0 => (11)');
  R(T.Count('1.0', '2.0', ['chars', 'lines']));
  Step('t.count(''1.0'', ''2.0'', ''chars'', ''lines'')',
    '.!text count -chars -lines 1.0 2.0 => (11, 1)');
  R(T.Count('1.0', '1.0', ['chars']));
  Step('t.count(''1.0'', ''1.0'', ''chars'')',
    '.!text count -chars 1.0 1.0 => None');
  T.Delete('1.0', '1.6');
  Step('t.delete(''1.0'', ''1.6'')', '.!text delete 1.0 1.6 => None');
  R(T.Get('1.0', '1.end'));
  Step('t.get(''1.0'', ''1.end'')', '.!text get 1.0 1.end => line');
  T.Delete('1.0');
  Step('t.delete(''1.0'')', '.!text delete 1.0 => None');
  T.Insert('end', ' bold', ['b']);
  Step('t.insert(''end'', '' bold'', ''b'')',
    '.!text insert end { bold} b => None');
  T.Insert('end', ' x', [TkTuple(['b', 'i']), ' y', 'j']);
  Step('t.insert(''end'', '' x'', (''b'', ''i''), '' y'', ''j'')',
    '.!text insert end { x} {b i} { y} j => None');
  R(T.TagNames);
  Step('t.tag_names()', '.!text tag names => (sel, b, i, j)');
  R(T.TagNames('3.7'));
  Step('t.tag_names(''3.7'')', '.!text tag names 3.7 => (b)');
  R(T.TagRanges('b'));
  Step('t.tag_ranges(''b'')', '.!text tag ranges b => (3.5, 3.12)');
  R(T.TagConfigure('b', ['foreground', 'red', 'underline', True]));
  Step('t.tag_configure(''b'', foreground=''red'', underline=True)',
    '.!text tag configure b -foreground red -underline 1 => None');
  R(T.TagCGet('b', 'underline'));
  Step('t.tag_cget(''b'', ''underline'')',
    '.!text tag cget b -underline => 1');
  T.TagAdd('k', '1.0', '1.2', ['2.0', '2.3']);
  Step('t.tag_add(''k'', ''1.0'', ''1.2'', ''2.0'', ''2.3'')',
    '.!text tag add k 1.0 1.2 2.0 2.3 => None');
  R(T.TagNextRange('k', '1.1'));
  Step('t.tag_nextrange(''k'', ''1.1'')',
    '.!text tag nextrange k 1.1 => (2.0, 2.3)');
  R(T.TagNextRange('k', '1.0', 'end'));
  Step('t.tag_nextrange(''k'', ''1.0'', ''end'')',
    '.!text tag nextrange k 1.0 end => (1.0, 1.2)');
  R(T.TagPrevRange('k', 'end'));
  Step('t.tag_prevrange(''k'', ''end'')',
    '.!text tag prevrange k end => (2.0, 2.3)');
  R(T.TagNextRange('k', '2.4'));
  Step('t.tag_nextrange(''k'', ''2.4'')', '.!text tag nextrange k 2.4 => ()');
  T.TagRemove('k', '1.0', 'end');
  Step('t.tag_remove(''k'', ''1.0'', ''end'')',
    '.!text tag remove k 1.0 end => None');
  R(T.TagRanges('k'));
  Step('t.tag_ranges(''k'')', '.!text tag ranges k => ()');
  T.TagRaise('b');
  Step('t.tag_raise(''b'')', '.!text tag raise b => None');
  T.TagLower('b', 'i');
  Step('t.tag_lower(''b'', ''i'')', '.!text tag lower b i => None');
  R(T.TagNames);
  Step('t.tag_names()', '.!text tag names => (sel, b, i, j, k)');
  R(T.TagBind('b', '<Enter>', @Cb));
  Step('t.tag_bind(''b'', ''<Enter>'', cb)',
    '.!text tag bind b <Enter> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y ' +
      '%A %E %K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  T.TagUnbind('b', '<Enter>');
  Step('t.tag_unbind(''b'', ''<Enter>'')',
    '.!text tag bind b <Enter> {} => None');
  T.TagDelete(['b', 'i']);
  Step('t.tag_delete(''b'', ''i'')', '.!text tag delete b i => None');
  R(T.TagNames);
  Step('t.tag_names()', '.!text tag names => (sel, j, k)');
  T.MarkSet('m', '2.2');
  Step('t.mark_set(''m'', ''2.2'')', '.!text mark set m 2.2 => None');
  R(T.Index('m'));
  Step('t.index(''m'')', '.!text index m => 2.2');
  R(T.MarkGravity('m'));
  Step('t.mark_gravity(''m'')', '.!text mark gravity m => right');
  T.MarkGravity('m', 'left');
  Step('t.mark_gravity(''m'', ''left'')',
    '.!text mark gravity m left => ''''');
  R(T.MarkGravity('m'));
  Step('t.mark_gravity(''m'')', '.!text mark gravity m => left');
  R(T.MarkNext('1.0'));
  Step('t.mark_next(''1.0'')', '.!text mark next 1.0 => m');
  R(T.MarkPrevious('2.0'));
  Step('t.mark_previous(''2.0'')', '.!text mark previous 2.0 => None');
  T.MarkUnset(['m']);
  Step('t.mark_unset(''m'')', '.!text mark unset m => None');
  R(T.Search('second', '1.0'));
  Step('t.search(''second'', ''1.0'')', '.!text search second 1.0 => 2.0');
  R(T.Search('zzz', '1.0'));
  Step('t.search(''zzz'', ''1.0'')', '.!text search zzz 1.0 => ''''');
  I := Tkinter.TIntVar.Create(Root);
  Step('i = IntVar(root)', ' => None');
  R(T.Search('S[a-z]+', '1.0', 'end', ['regexp', 'nocase'], I));
  Step('t.search(''S[a-z]+'', ''1.0'', ''end'', regexp=True, nocase=True, count' +
    '=i)',
    '.!text search -regexp -nocase -count PY_VAR7 {S[a-z]+} 1.0 end => 2.' +
      '0');
  R(I.Get);
  Step('i.get()', ' => 6');
  R(T.Search('line', 'end', TkNone, ['backwards']));
  Step('t.search(''line'', ''end'', backwards=True)',
    '.!text search -backwards line end => 2.7');
  T.Replace('1.0', '1.2', 'XY');
  Step('t.replace(''1.0'', ''1.2'', ''XY'')',
    '.!text replace 1.0 1.2 XY => None');
  T.Replace('1.0', '1.1', 'Q', ['tag']);
  Step('t.replace(''1.0'', ''1.1'', ''Q'', ''tag'')',
    '.!text replace 1.0 1.1 Q tag => None');
  R(T.Get('1.0', '1.end'));
  Step('t.get(''1.0'', ''1.end'')', '.!text get 1.0 1.end => QYe');
  R(T.EditModified);
  Step('t.edit_modified()', '.!text edit modified => 1');
  T.EditModified(False);
  Step('t.edit_modified(False)', '.!text edit modified 0 => ''''');
  R(T.EditModified);
  Step('t.edit_modified()', '.!text edit modified => 0');
  T.EditSeparator;
  Step('t.edit_separator()', '.!text edit separator => ''''');
  T.Insert('end', 'undo me');
  Step('t.insert(''end'', ''undo me'')',
    '.!text insert end {undo me} => None');
  T.EditUndo;
  Step('t.edit_undo()',
    '.!text edit undo; .!text delete 3.14 3.21; .!text mark set insert 3.' +
      '14; .!text see insert => ''''');
  T.EditRedo;
  Step('t.edit_redo()',
    '.!text edit redo; .!text insert 3.14 {undo me}; .!text mark set inse' +
      'rt 3.21; .!text see insert => ''''');
  T.EditReset;
  Step('t.edit_reset()', '.!text edit reset => ''''');
  try
    T.EditUndo;
  except
    on E: Exception do Err(E);
  end;
  Step('t.edit_undo()',
    '.!text edit undo => !_tkinter.TclError: nothing to undo');
  T.WindowCreate('1.0', ['window', Tkinter.TLabel.Create(Root, ['text',
    'in'])]);
  Step('t.window_create(''1.0'', window=Label(root, text=''in''))',
    'label .!label -text in; .!text window create 1.0 -window .!label => ' +
      'None');
  R(T.WindowNames);
  Step('t.window_names()', '.!text window names => (.!label)');
  R(T.WindowCGet('1.0', 'align'));
  Step('t.window_cget(''1.0'', ''align'')',
    '.!text window cget 1.0 -align => center');
  R(T.WindowConfigure('1.0', ['align', 'top']));
  Step('t.window_configure(''1.0'', align=''top'')',
    '.!text window configure 1.0 -align top => None');
  Im := TPhotoImage.Create(Root, ['width', 4, 'height', 4]);
  Step('im = PhotoImage(master=root, width=4, height=4)',
    'image create photo pyimage1 -width 4 -height 4 => None');
  R(T.ImageCreate('2.0', ['image', Im, 'name', 'pic']));
  Step('t.image_create(''2.0'', image=im, name=''pic'')',
    '.!text image create 2.0 -image pyimage1 -name pic => pic');
  R(T.EmbeddedImageNames);
  Step('t.image_names()', '.!text image names => (pic)');
  R(T.ImageCGet('2.0', 'name'));
  Step('t.image_cget(''2.0'', ''name'')',
    '.!text image cget 2.0 -name => pic');
  R(T.Debug);
  Step('t.debug()', '.!text debug => False');
  T.See('end');
  Step('t.see(''end'')', '.!text see end => None');
  T.Config(['wrap', 'word', 'state', 'disabled']);
  Step('t.config(wrap=''word'', state=''disabled'')',
    '.!text configure -wrap word -state disabled => None');
  R(T['wrap']);
  Step('t[''wrap'']', '.!text cget -wrap => word');
  R(T.BBox('9.9'));
  Step('t.bbox(''9.9'')', '.!text bbox 9.9 => None');
  R(T.PeerNames);
  Step('t.peer_names()', '.!text peer names => ()');
  Root.Update;
  Step('root.update()', ' => None');
  R(T.YView);
  Step('t.yview()', '.!text yview => (0.0, 1.0)');
  T.YViewMoveTo(0.0);
  Step('t.yview_moveto(0.0)', '.!text yview moveto 0.0 => None');
  T.XViewScroll(2, 'units');
  Step('t.xview_scroll(2, ''units'')', '.!text xview scroll 2 units => None');
end;

procedure TestCanvas;
var
  C: Tkinter.TCanvas;
  Ln: Integer;
  Im: TPhotoImage;
  B: Tkinter.TButton;
begin
  Open('Canvas');
  C := Tkinter.TCanvas.Create(Root, ['width', 200, 'height', 100, 'bg',
    'white']);
  Step('c = Canvas(root, width=200, height=100, bg=''white'')',
    'canvas .!canvas -width 200 -height 100 -bg white => None');
  C.Pack;
  Step('c.pack()', 'pack configure .!canvas => None');
  Ln := C.CreateLine([1, 2, 30, 40], ['fill', 'red']);
  Step('ln = c.create_line(1, 2, 30, 40, fill=''red'')',
    '.!canvas create line 1 2 30 40 -fill red => None');
  R(Ln);
  Step('ln', ' => 1');
  R(C.CreateLine([TkTuple([1, 2]), TkTuple([3, 4])]));
  Step('c.create_line((1, 2), (3, 4))', '.!canvas create line 1 2 3 4 => 2');
  R(C.CreateRectangle([10, 10, 50, 60], ['tags', 'box']));
  Step('c.create_rectangle(10, 10, 50, 60, tags=''box'')',
    '.!canvas create rectangle 10 10 50 60 -tags box => 3');
  R(C.CreateOval([TkTuple([20, 20, 40, 50])], ['tags', TkTuple(['box',
    'round'])]));
  Step('c.create_oval([20, 20, 40, 50], tags=(''box'', ''round''))',
    '.!canvas create oval 20 20 40 50 -tags {box round} => 4');
  R(C.CreatePolygon([0, 0, 9, 9, 0, 9]));
  Step('c.create_polygon(0, 0, 9, 9, 0, 9)',
    '.!canvas create polygon 0 0 9 9 0 9 => 5');
  R(C.CreateText([5, 5], ['text', 'hello', 'anchor', 'nw']));
  Step('c.create_text(5, 5, text=''hello'', anchor=''nw'')',
    '.!canvas create text 5 5 -text hello -anchor nw => 6');
  R(C.CreateArc([1, 1, 20, 20], ['start', 10, 'extent', 60]));
  Step('c.create_arc(1, 1, 20, 20, start=10, extent=60)',
    '.!canvas create arc 1 1 20 20 -start 10 -extent 60 => 7');
  Im := TPhotoImage.Create(Root, ['width', 4, 'height', 4]);
  Step('im = PhotoImage(master=root, width=4, height=4)',
    'image create photo pyimage2 -width 4 -height 4 => None');
  R(C.CreateImage([7, 8], ['image', Im]));
  Step('c.create_image(7, 8, image=im)',
    '.!canvas create image 7 8 -image pyimage2 => 8');
  R(C.CreateBitmap([7, 8], ['bitmap', 'error']));
  Step('c.create_bitmap(7, 8, bitmap=''error'')',
    '.!canvas create bitmap 7 8 -bitmap error => 9');
  B := Tkinter.TButton.Create(C, ['text', 'in canvas']);
  Step('b = Button(c, text=''in canvas'')',
    'button .!canvas.!button -text {in canvas} => None');
  R(C.CreateWindow([60, 30], ['window', B]));
  Step('c.create_window(60, 30, window=b)',
    '.!canvas create window 60 30 -window .!canvas.!button => 10');
  R(C.ItemType(1));
  Step('c.type(1)', '.!canvas type 1 => line');
  R(C.ItemType('nosuch'));
  Step('c.type(''nosuch'')', '.!canvas type nosuch => None');
  R(C.Coords([1]));
  Step('c.coords(1)', '.!canvas coords 1 => (1.0, 2.0, 30.0, 40.0)');
  R(C.Coords([1, 5, 6, 7, 8]));
  Step('c.coords(1, 5, 6, 7, 8)', '.!canvas coords 1 5 6 7 8 => ()');
  R(C.Coords([1]));
  Step('c.coords(1)', '.!canvas coords 1 => (5.0, 6.0, 7.0, 8.0)');
  C.Move(1, 1, -1);
  Step('c.move(1, 1, -1)', '.!canvas move 1 1 -1 => None');
  C.MoveTo(1, 50, '');
  Step('c.moveto(1, 50, '''')', '.!canvas moveto 1 50 {} => None');
  R(C.Coords([1]));
  Step('c.coords(1)', '.!canvas coords 1 => (52.0, 5.0, 54.0, 7.0)');
  C.Scale('box', 0, 0, 2, 0.5);
  Step('c.scale(''box'', 0, 0, 2, 0.5)',
    '.!canvas scale box 0 0 2 0.5 => None');
  R(C.Coords(['box']));
  Step('c.coords(''box'')',
    '.!canvas coords box => (20.0, 5.0, 100.0, 30.0)');
  R(C.ItemCGet(1, 'fill'));
  Step('c.itemcget(1, ''fill'')', '.!canvas itemcget 1 -fill => red');
  R(C.ItemConfigure(1, ['fill', 'blue', 'width', 2]));
  Step('c.itemconfigure(1, fill=''blue'', width=2)',
    '.!canvas itemconfigure 1 -fill blue -width 2 => None');
  R(C.ItemCGet(1, 'width'));
  Step('c.itemcget(1, ''width'')', '.!canvas itemcget 1 -width => 2.0');
  R(C.ItemConfigure(1, ['fill']));
  Step('c.itemconfigure(1, ''fill'')',
    '.!canvas itemconfigure 1 -fill => (fill, '''', '''', #000000, blue)');
  R(C.GetTags(4));
  Step('c.gettags(4)', '.!canvas gettags 4 => (box, round)');
  R(C.GetTags(1));
  Step('c.gettags(1)', '.!canvas gettags 1 => ()');
  C.AddTagWithTag('new', 1);
  Step('c.addtag_withtag(''new'', 1)',
    '.!canvas addtag new withtag 1 => None');
  C.AddTagAbove('up', 1);
  Step('c.addtag_above(''up'', 1)', '.!canvas addtag up above 1 => None');
  C.AddTagAll('every');
  Step('c.addtag_all(''every'')', '.!canvas addtag every all => None');
  C.AddTagEnclosed('in', 0, 0, 60, 60);
  Step('c.addtag_enclosed(''in'', 0, 0, 60, 60)',
    '.!canvas addtag in enclosed 0 0 60 60 => None');
  C.AddTagOverlapping('over', 0, 0, 5, 5);
  Step('c.addtag_overlapping(''over'', 0, 0, 5, 5)',
    '.!canvas addtag over overlapping 0 0 5 5 => None');
  C.AddTagClosest('near', 1, 1);
  Step('c.addtag_closest(''near'', 1, 1)',
    '.!canvas addtag near closest 1 1 => None');
  R(C.GetTags(1));
  Step('c.gettags(1)', '.!canvas gettags 1 => (new, every, in)');
  R(C.FindWithTag('box'));
  Step('c.find_withtag(''box'')', '.!canvas find withtag box => (3, 4)');
  R(C.FindWithTag('nosuch'));
  Step('c.find_withtag(''nosuch'')', '.!canvas find withtag nosuch => ()');
  R(C.FindAll);
  Step('c.find_all()',
    '.!canvas find all => (1, 2, 3, 4, 5, 6, 7, 8, 9, 10)');
  R(C.FindAbove(1));
  Step('c.find_above(1)', '.!canvas find above 1 => (2)');
  R(C.FindBelow(3));
  Step('c.find_below(3)', '.!canvas find below 3 => (2)');
  R(C.FindClosest(0, 0));
  Step('c.find_closest(0, 0)', '.!canvas find closest 0 0 => (9)');
  R(C.FindEnclosed(0, 0, 90, 90));
  Step('c.find_enclosed(0, 0, 90, 90)',
    '.!canvas find enclosed 0 0 90 90 => (1, 2, 4, 5, 6, 7, 8)');
  R(C.FindOverlapping(0, 0, 4, 4));
  Step('c.find_overlapping(0, 0, 4, 4)',
    '.!canvas find overlapping 0 0 4 4 => (2, 5, 9)');
  C.DTag([1, 'new']);
  Step('c.dtag(1, ''new'')', '.!canvas dtag 1 new => None');
  R(C.GetTags(1));
  Step('c.gettags(1)', '.!canvas gettags 1 => (every, in)');
  C.TagRaise(1);
  Step('c.tag_raise(1)', '.!canvas raise 1 => None');
  C.TagLower(1, 3);
  Step('c.tag_lower(1, 3)', '.!canvas lower 1 3 => None');
  R(C.FindAll);
  Step('c.find_all()',
    '.!canvas find all => (2, 1, 3, 4, 5, 6, 7, 8, 9, 10)');
  C.Insert(6, 'end', ' there');
  Step('c.insert(6, ''end'', '' there'')',
    '.!canvas insert 6 end { there} => None');
  C.DChars([6, 0, 1]);
  Step('c.dchars(6, 0, 1)', '.!canvas dchars 6 0 1 => None');
  R(C.ItemCGet(6, 'text'));
  Step('c.itemcget(6, ''text'')', '.!canvas itemcget 6 -text => llo there');
  C.ICursor(6, 3);
  Step('c.icursor(6, 3)', '.!canvas icursor 6 3 => None');
  R(C.Index(6, 'insert'));
  Step('c.index(6, ''insert'')', '.!canvas index 6 insert => 3');
  C.ItemFocus(6);
  Step('c.focus(6)', '.!canvas focus 6 => ''''');
  R(C.ItemFocus);
  Step('c.focus()', '.!canvas focus => 6');
  C.SelectFrom(6, 1);
  Step('c.select_from(6, 1)', '.!canvas select from 6 1 => None');
  C.SelectTo(6, 3);
  Step('c.select_to(6, 3)', '.!canvas select to 6 3 => None');
  R(C.SelectItem);
  Step('c.select_item()', '.!canvas select item => 6');
  C.SelectClear;
  Step('c.select_clear()', '.!canvas select clear => None');
  R(C.SelectItem);
  Step('c.select_item()', '.!canvas select item => None');
  R(C.BBox(['nosuch']));
  Step('c.bbox(''nosuch'')', '.!canvas bbox nosuch => None');
  R(C.BBox([3]));
  Step('c.bbox(3)', '.!canvas bbox 3 => (19, 4, 101, 31)');
  R(C.CanvasX(5));
  Step('c.canvasx(5)', '.!canvas canvasx 5 => 5.0');
  R(C.CanvasY(7, 10));
  Step('c.canvasy(7, 10)', '.!canvas canvasy 7 10 => 10.0');
  R(C.TagBind(1, '<Button-1>', @OnEvent));
  Step('c.tag_bind(1, ''<Button-1>'', ev)',
    '.!canvas bind 1 <Button-1> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y' +
      ' %A %E %K %N %W %T %X %Y %D]" == "break"} break\n} => <cb>');
  C.TagUnbind(1, '<Button-1>');
  Step('c.tag_unbind(1, ''<Button-1>'')',
    '.!canvas bind 1 <Button-1> {} => None');
  C.Delete(['box']);
  Step('c.delete(''box'')', '.!canvas delete box => None');
  C.Delete([1, 2]);
  Step('c.delete(1, 2)', '.!canvas delete 1 2 => None');
  R(C.FindAll);
  Step('c.find_all()', '.!canvas find all => (5, 6, 7, 8, 9, 10)');
  C.Config(['scrollregion', TkTuple([0, 0, 500, 500])]);
  Step('c.config(scrollregion=(0, 0, 500, 500))',
    '.!canvas configure -scrollregion {0 0 500 500} => None');
  R(C['scrollregion']);
  Step('c[''scrollregion'']', '.!canvas cget -scrollregion => 0 0 500 500');
  C.ScanMark(1, 2);
  Step('c.scan_mark(1, 2)', '.!canvas scan mark 1 2 => None');
  C.ScanDragTo(3, 4);
  Step('c.scan_dragto(3, 4)', '.!canvas scan dragto 3 4 10 => None');
  try
    R(C.CreateLine([1]));
  except
    on E: Exception do Err(E);
  end;
  Step('c.create_line(1)',
    '.!canvas create line 1 => !_tkinter.TclError: wrong # coordinates: e' +
      'xpected an even number, got 1');
end;

procedure TestMenuPanedwindowImages;
var
  M, M2: Tkinter.TMenu;
  I: Tkinter.TIntVar;
  P: Tkinter.TPanedWindow;
  L, L2: Tkinter.TLabel;
  Im, Im2, Im3, Im4: TPhotoImage;
  Bi: TBitmapImage;
begin
  Open('Menu, PanedWindow, images');
  M := Tkinter.TMenu.Create(Root, ['tearoff', 0]);
  Step('m = Menu(root, tearoff=0)', 'menu .!menu -tearoff 0 => None');
  M.AddCommand(['label', 'Open', 'command', @Cb, 'accelerator', 'Ctrl+O']);
  Step('m.add_command(label=''Open'', command=cb, accelerator=''Ctrl+O'')',
    '.!menu add command -label Open -command <cb> -accelerator Ctrl+O => ' +
      'None');
  M.AddSeparator;
  Step('m.add_separator()', '.!menu add separator => None');
  I := Tkinter.TIntVar.Create(Root);
  Step('i = IntVar(root)', ' => None');
  M.AddCheckbutton(['label', 'Check', 'variable', I]);
  Step('m.add_checkbutton(label=''Check'', variable=i)',
    '.!menu add checkbutton -label Check -variable PY_VAR8 => None');
  M.AddRadiobutton(['label', 'Radio', 'variable', I, 'value', 7]);
  Step('m.add_radiobutton(label=''Radio'', variable=i, value=7)',
    '.!menu add radiobutton -label Radio -variable PY_VAR8 -value 7 => No' +
      'ne');
  M2 := Tkinter.TMenu.Create(M);
  Step('m2 = Menu(m)', 'menu .!menu.!menu => None');
  M.AddCascade(['label', 'More', 'menu', M2]);
  Step('m.add_cascade(label=''More'', menu=m2)',
    '.!menu add cascade -label More -menu .!menu.!menu => None');
  M.InsertCommand(0, ['label', 'First']);
  Step('m.insert_command(0, label=''First'')',
    '.!menu insert 0 command -label First => None');
  M.InsertSeparator(1);
  Step('m.insert_separator(1)', '.!menu insert 1 separator => None');
  R(M.Index('end'));
  Step('m.index(''end'')', '.!menu index end => 6');
  R(M.Index('none'));
  Step('m.index(''none'')', '.!menu index none => None');
  R(M.ItemType(0));
  Step('m.type(0)', '.!menu type 0 => command');
  R(M.ItemType(5));
  Step('m.type(5)', '.!menu type 5 => radiobutton');
  R(M.EntryCGet(2, 'label'));
  Step('m.entrycget(2, ''label'')', '.!menu entrycget 2 -label => Open');
  R(M.EntryConfigure(2, ['label', 'Other', 'state', 'active']));
  Step('m.entryconfigure(2, label=''Other'', state=''active'')',
    '.!menu entryconfigure 2 -label Other -state active => None');
  R(M.EntryCGet(2, 'label'));
  Step('m.entrycget(2, ''label'')', '.!menu entrycget 2 -label => Other');
  R(M.Invoke(2));
  Step('m.invoke(2)', 'cb; .!menu invoke 2 => None');
  R(M.Invoke('Radio'));
  Step('m.invoke(''Radio'')', '.!menu invoke Radio => ''''');
  R(I.Get);
  Step('i.get()', ' => 7');
  M.Delete(0, 1);
  Step('m.delete(0, 1)',
    '.!menu index 0; .!menu index 1; .!menu entryconfigure 0; .!menu entr' +
      'ycget 0 -command; .!menu entryconfigure 1; .!menu delete 0 1 => None');
  R(M.Index('Radio'));
  Step('m.index(''Radio'')', '.!menu index Radio => 3');
  M.Activate(1);
  Step('m.activate(1)', '.!menu activate 1 => None');
  M.Delete('end');
  Step('m.delete(''end'')',
    '.!menu index end; .!menu index end; .!menu entryconfigure 4; .!menu ' +
      'entrycget 4 -command; .!menu delete end end => None');
  R(M.Index('end'));
  Step('m.index(''end'')', '.!menu index end => 3');
  Root.Config(['menu', M]);
  Step('root.config(menu=m)', '. configure -menu .!menu => None');
  R(Root['menu']);
  Step('root[''menu'']', '. cget -menu => .!menu');
  Root['menu'] := '';
  Step('root[''menu''] = ''''', '. configure -menu {} => None');
  P := Tkinter.TPanedWindow.Create(Root, ['orient', 'vertical']);
  Step('p = PanedWindow(root, orient=''vertical'')',
    'panedwindow .!panedwindow -orient vertical => None');
  L := Tkinter.TLabel.Create(P, ['text', 'one']);
  Step('l = Label(p, text=''one'')',
    'label .!panedwindow.!label -text one => None');
  L2 := Tkinter.TLabel.Create(P, ['text', 'two']);
  Step('l2 = Label(p, text=''two'')',
    'label .!panedwindow.!label2 -text two => None');
  P.Add(L);
  Step('p.add(l)', '.!panedwindow add .!panedwindow.!label => None');
  P.Add(L2, ['minsize', 30]);
  Step('p.add(l2, minsize=30)',
    '.!panedwindow add .!panedwindow.!label2 -minsize 30 => None');
  R(P.Panes);
  Step('p.panes()',
    '.!panedwindow panes => (.!panedwindow.!label, .!panedwindow.!label2)');
  R(P.PaneCGet(L2, 'minsize'));
  Step('p.panecget(l2, ''minsize'')',
    '.!panedwindow panecget .!panedwindow.!label2 -minsize => 30');
  R(P.PaneConfigure(L, ['sticky', 'n']));
  Step('p.paneconfigure(l, sticky=''n'')',
    '.!panedwindow paneconfigure .!panedwindow.!label -sticky n => None');
  P.Remove(L);
  Step('p.remove(l)', '.!panedwindow forget .!panedwindow.!label => None');
  R(P.Panes);
  Step('p.panes()', '.!panedwindow panes => (.!panedwindow.!label2)');
  Im := TPhotoImage.Create(Root, ['width', 6, 'height', 5]);
  Step('im = PhotoImage(master=root, width=6, height=5)',
    'image create photo pyimage3 -width 6 -height 5 => None');
  R(Im.Width);
  Step('im.width()', 'image width pyimage3 => 6');
  R(Im.Height);
  Step('im.height()', 'image height pyimage3 => 5');
  R(Im.ImageType);
  Step('im.type()', 'image type pyimage3 => photo');
  Im.Put('red', [1, 1]);
  Step('im.put(''red'', to=(1, 1))', ' => None');
  Im.Put('{#010203 #040506} {blue white}', [2, 2]);
  Step('im.put(''{#010203 #040506} {blue white}'', (2, 2))', ' => None');
  Im.Put(TkTuple([TkTuple(['red', 'green']), TkTuple(['blue', 'black'])]));
  Step('im.put(((''red'', ''green''), (''blue'', ''black'')))', ' => None');
  R(Im.Get(1, 1));
  Step('im.get(1, 1)', ' => (0, 0, 0)');
  R(Im.Get(3, 2));
  Step('im.get(3, 2)', ' => (4, 5, 6)');
  R(Im.Get(2, 3));
  Step('im.get(2, 3)', ' => (0, 0, 255)');
  R(Im.Get(0, 0));
  Step('im.get(0, 0)', ' => (255, 0, 0)');
  R(Im.TransparencyGet(5, 4));
  Step('im.transparency_get(5, 4)', ' => True');
  R(Im.TransparencyGet(2, 2));
  Step('im.transparency_get(2, 2)', ' => False');
  Im.TransparencySet(2, 2, True);
  Step('im.transparency_set(2, 2, True)', ' => None');
  R(Im.TransparencyGet(2, 2));
  Step('im.transparency_get(2, 2)', ' => True');
  Im2 := Im.Zoom(2);
  Step('im2 = im.zoom(2)', 'image create photo pyimage4 => None');
  R(Im2.Width);
  Step('im2.width()', 'image width pyimage4 => 12');
  Im3 := Im2.Subsample(2, 1);
  Step('im3 = im2.subsample(2, 1)', 'image create photo pyimage5 => None');
  R(Im3.Width);
  Step('im3.width()', 'image width pyimage5 => 6');
  R(Im3.Height);
  Step('im3.height()', 'image height pyimage5 => 10');
  Im4 := Im.Copy;
  Step('im4 = im.copy()', 'image create photo pyimage6 => None');
  R(Im4.Width);
  Step('im4.width()', 'image width pyimage6 => 6');
  R(Im['width']);
  Step('im[''width'']', ' => 6');
  Im['width'] := 9;
  Step('im[''width''] = 9', ' => None');
  R(Im.Width);
  Step('im.width()', 'image width pyimage3 => 9');
  Im.Blank;
  Step('im.blank()', ' => None');
  R(Im.CGet('height'));
  Step('im.cget(''height'')', ' => 5');
  L.Config(['image', Im]);
  Step('l.config(image=im)',
    '.!panedwindow.!label configure -image pyimage3 => None');
  R(L['image']);
  Step('l[''image'']', '.!panedwindow.!label cget -image => pyimage3');
  Bi := TBitmapImage.Create(Root, ['data',
    '#define a_width 8'#10'#define a_height 2'#10'static char a_bits[] = { 0x01, 0x02 };']);
  Step('bi = BitmapImage(master=root, data=''#define a_width 8\n#define a_heigh' +
    't 2\nstatic char a_bits[] = { 0x01, 0x02 };'')',
    'image create bitmap pyimage7 -data {#define a_width 8\n#define a_hei' +
      'ght 2\nstatic char a_bits[] = { 0x, 0x };} => None');
  R(Bi.Width);
  Step('bi.width()', 'image width pyimage7 => 8');
  R(Bi.ImageType);
  Step('bi.type()', 'image type pyimage7 => bitmap');
end;

procedure TestThemed;
var
  St: TStyle;
  Im: TPhotoImage;
  Qb: TkTtk.TButton;
  Qe: TkTtk.TEntry;
  Cbx: TkTtk.TCombobox;
  I: Tkinter.TIntVar;
  Qc: TkTtk.TCheckbutton;
  Qr: TkTtk.TRadiobutton;
  Qs: TkTtk.TScale;
  Qsb: TkTtk.TScrollbar;
  Qp: TkTtk.TProgressbar;
  Qsp: TkTtk.TSpinbox;
  Qsz: TkTtk.TSizegrip;
  Qse: TkTtk.TSeparator;
  Qm: TkTtk.TMenubutton;
  Ql: TkTtk.TLabel;
  Qlf: TkTtk.TLabelFrame;
begin
  Open('Themed');
  St := TStyle.Create(Root);
  Step('st = Style(root)', ' => None');
  St.ThemeUse('default');
  Step('st.theme_use(''default'')', 'ttk::setTheme default => None');
  R(St.ThemeUse);
  Step('st.theme_use()', ' => default');
  R(St.ThemeNames);
  Step('st.theme_names()',
    'ttk::style theme names => (clam, alt, default, classic)');
  R(St.Configure('My.TButton', ['foreground', 'red', 'padding', TkTuple([3,
    4])]));
  Step('st.configure(''My.TButton'', foreground=''red'', padding=(3, 4))',
    'ttk::style configure My.TButton -foreground red -padding {3 4} => No' +
      'ne');
  R(St.Configure('My.TButton', ['foreground']));
  Step('st.configure(''My.TButton'', ''foreground'')',
    'ttk::style configure My.TButton -foreground => red');
  R(St.Configure('My.TButton', []));
  Step('st.configure(''My.TButton'')',
    'ttk::style configure My.TButton => {padding: 3 4, foreground: red}');
  R(St.Configure('None.TButton', []));
  Step('st.configure(''None.TButton'')',
    'ttk::style configure None.TButton => None');
  R(St.Map('My.TButton', ['foreground', TkTuple([TkTuple(['pressed',
    '!disabled', 'blue']), TkTuple(['active', 'green'])])]));
  Step('st.map(''My.TButton'', foreground=[(''pressed'', ''!disabled'', ''blue' +
    '''), (''active'', ''green'')])',
    'ttk::style map My.TButton -foreground {{pressed !disabled} blue acti' +
      've green} => {}');
  R(St.Map('My.TButton', ['foreground']));
  Step('st.map(''My.TButton'', ''foreground'')',
    'ttk::style map My.TButton -foreground => ((pressed, !disabled, blue)' +
      ', (active, green))');
  R(St.Map('My.TButton', []));
  Step('st.map(''My.TButton'')',
    'ttk::style map My.TButton => {foreground: ((pressed, !disabled, blue' +
      '), (active, green))}');
  R(St.Lookup('My.TButton', 'foreground'));
  Step('st.lookup(''My.TButton'', ''foreground'')',
    'ttk::style lookup My.TButton -foreground {} => red');
  R(St.Lookup('My.TButton', 'foreground', TkTuple(['active']), 'x'));
  Step('st.lookup(''My.TButton'', ''foreground'', (''active'',), ''x'')',
    'ttk::style lookup My.TButton -foreground active x => green');
  R(St.Lookup('My.TButton', 'nosuch', TkNone, 'dflt'));
  Step('st.lookup(''My.TButton'', ''nosuch'', None, ''dflt'')',
    'ttk::style lookup My.TButton -nosuch {} dflt => dflt');
  R(St.Layout('TButton'));
  Step('st.layout(''TButton'')',
    'ttk::style layout TButton => ((Button.border, {sticky: nswe, border:' +
      ' 1, children: ((Button.focus, {sticky: nswe, children: ((Button.padd' +
      'ing, {sticky: nswe, children: ((Button.label, {sticky: nswe}))}))}))' +
      '}))');
  St.Layout('My.TLabel', TkTuple([TkTuple(['Label.border', TkDict(['sticky',
    'nswe', 'border', '1', 'children', TkTuple([TkTuple(['Label.label',
    TkDict(['side', 'left'])])])])]), TkTuple(['Extra', TkNone])]));
  Step('st.layout(''My.TLabel'', [(''Label.border'', {''sticky'': ''nswe'', ''b' +
    'order'': ''1'', ''children'': [(''Label.label'', {''side'': ''left''})]' +
    '}), (''Extra'', None)])',
    'ttk::style layout My.TLabel {Label.border -sticky nswe -border 1 -ch' +
      'ildren {\n  Label.label -side left\n}\nExtra} => ()');
  R(St.Layout('My.TLabel'));
  Step('st.layout(''My.TLabel'')',
    'ttk::style layout My.TLabel => ((Label.border, {sticky: nswe, border' +
      ': 1, children: ((Label.label, {side: left, sticky: nswe}))}), (Extra' +
      ', {sticky: nswe}))');
  St.Layout('Empty', TkTuple([]));
  Step('st.layout(''Empty'', [])', 'ttk::style layout Empty null => ()');
  R(St.Layout('Empty'));
  Step('st.layout(''Empty'')',
    'ttk::style layout Empty => ((null, {sticky: nswe}))');
  Im := TPhotoImage.Create(Root, ['width', 6, 'height', 5]);
  Step('im = PhotoImage(master=root, width=6, height=5)',
    'image create photo pyimage8 -width 6 -height 5 => None');
  St.ElementCreate('My.pic', 'image', [Im, TkTuple(['pressed', Im]),
    TkTuple(['active', '!disabled', Im])], ['border', TkTuple([1, 2]),
    'sticky', 'ew']);
  Step('st.element_create(''My.pic'', ''image'', im, (''pressed'', im), (''acti' +
    've'', ''!disabled'', im), border=(1, 2), sticky=''ew'')',
    'ttk::style element create My.pic image {pyimage8 pressed pyimage8 {a' +
      'ctive !disabled} pyimage8} -border {1 2} -sticky ew => None');
  St.ElementCreate('My.from', 'from', ['clam', 'Button.border'], []);
  Step('st.element_create(''My.from'', ''from'', ''clam'', ''Button.border'')',
    'ttk::style element create My.from from clam Button.border => None');
  R(St.ElementNames);
  Step('st.element_names()',
    'ttk::style element names => (My.pic, label, '''', focus, treearea, se' +
      'parator, image, arrow, downarrow, Menubutton.indicator, Treeitem.row' +
      ', vsash, text, sizegrip, indicator, Treeheading.cell, leftarrow, bor' +
      'der, Radiobutton.indicator, hsash, vseparator, fill, My.from, thumb,' +
      ' background, uparrow, hseparator, trough, rightarrow, Treeitem.indic' +
      'ator, slider, field, pbar, Checkbutton.indicator, textarea, client, ' +
      'tab, padding)');
  R(St.ElementOptions('Button.label'));
  Step('st.element_options(''Button.label'')',
    'ttk::style element options Button.label => (compound, space, text, f' +
      'ont, foreground, underline, width, anchor, justify, wraplength, embo' +
      'ssed, image, stipple, background)');
  St.ThemeCreate('mine', 'alt', TkDict(['TLabel', TkDict(['configure',
    TkDict(['padding', 3, 'foreground', 'red']), 'map', TkDict(['background',
    TkTuple([TkTuple(['active', 'blue'])])]), 'layout',
    TkTuple([TkTuple(['Label.label', TkDict(['sticky', 'w'])])])]), 'X.y',
    TkDict(['element create', TkTuple(['from', 'clam', 'Button.focus'])])]));
  Step('st.theme_create(''mine'', ''alt'', {''TLabel'': {''configure'': {''padd' +
    'ing'': 3, ''foreground'': ''red''}, ''map'': {''background'': [(''activ' +
    'e'', ''blue'')]}, ''layout'': [(''Label.label'', {''sticky'': ''w''})]}' +
    ', ''X.y'': {''element create'': [''from'', ''clam'', ''Button.focus'']}' +
    '})',
    'ttk::style theme create mine -parent alt -settings {ttk::style confi' +
      'gure TLabel -padding 3 -foreground red;\nttk::style map TLabel -back' +
      'ground {active blue};\nttk::style layout TLabel {\nLabel.label -stic' +
      'ky w\n}\nttk::style element create X.y from {clam} Button.focus}; tt' +
      'k::style configure TLabel -padding 3 -foreground red; ttk::style map' +
      ' TLabel -background {active blue}; ttk::style layout TLabel {\nLabel' +
      '.label -sticky w\n}; ttk::style element create X.y from clam Button.' +
      'focus => None');
  St.ThemeSettings('mine', TkDict(['TEntry', TkDict(['configure',
    TkDict(['padding', 9])])]));
  Step('st.theme_settings(''mine'', {''TEntry'': {''configure'': {''padding'': ' +
    '9}}})',
    'ttk::style theme settings mine {ttk::style configure TEntry -padding' +
      ' 9;}; ttk::style configure TEntry -padding 9 => None');
  St.ThemeUse('mine');
  Step('st.theme_use(''mine'')', 'ttk::setTheme mine => None');
  R(St.Lookup('TEntry', 'padding'));
  Step('st.lookup(''TEntry'', ''padding'')',
    'ttk::style lookup TEntry -padding {} => 9');
  R(St.Lookup('TLabel', 'background', TkTuple(['active']), TkNone));
  Step('st.lookup(''TLabel'', ''background'', (''active'',))',
    'ttk::style lookup TLabel -background active => blue');
  St.ThemeUse('default');
  Step('st.theme_use(''default'')', 'ttk::setTheme default => None');
  Qb := TkTtk.TButton.Create(Root, ['text', 'T', 'command', @Cb]);
  Step('qb = ttk.Button(root, text=''T'', command=cb)',
    'ttk::button .!button -text T -command <cb> => None');
  R(Qb.Invoke);
  Step('qb.invoke()', 'cb; .!button invoke => None');
  R(Qb.State);
  Step('qb.state()', '.!button state => ()');
  R(Qb.State(['pressed', '!active']));
  Step('qb.state([''pressed'', ''!active''])',
    '.!button state {pressed !active} => (!pressed)');
  R(Qb.State);
  Step('qb.state()', '.!button state => (pressed)');
  R(Qb.Instate(['pressed']));
  Step('qb.instate([''pressed''])', '.!button instate pressed => True');
  R(Qb.Instate(['!pressed']));
  Step('qb.instate([''!pressed''])', '.!button instate !pressed => False');
  R(Qb['style']);
  Step('qb[''style'']', '.!button cget -style => ''''');
  R(Qb.Identify(1, 1));
  Step('qb.identify(1, 1)', '.!button identify 1 1 => ''''');
  Qe := TkTtk.TEntry.Create(Root);
  Step('qe = ttk.Entry(root)', 'ttk::entry .!entry => None');
  Qe.Insert(0, 'abc');
  Step('qe.insert(0, ''abc'')', '.!entry insert 0 abc => None');
  R(Qe.Get);
  Step('qe.get()', '.!entry get => abc');
  R(Qe.Validate);
  Step('qe.validate()', '.!entry validate => True');
  R(Qe.Instate(['disabled']));
  Step('qe.instate([''disabled''])', '.!entry instate disabled => False');
  Cbx := TkTtk.TCombobox.Create(Root, ['values', TkTuple(['a', 'b c',
    'd'])]);
  Step('cbx = ttk.Combobox(root, values=(''a'', ''b c'', ''d''))',
    'ttk::combobox .!combobox -values {a {b c} d} => None');
  R(Cbx.Current);
  Step('cbx.current()', '.!combobox current => -1');
  Cbx.Current(1);
  Step('cbx.current(1)', '.!combobox current 1 => ''''');
  R(Cbx.Get);
  Step('cbx.get()', '.!combobox get => b c');
  Cbx.SetValue('d');
  Step('cbx.set(''d'')', '.!combobox set d => None');
  R(Cbx.Current);
  Step('cbx.current()', '.!combobox current => 2');
  try
    Cbx.Current(8);
  except
    on E: Exception do Err(E);
  end;
  Step('cbx.current(8)',
    '.!combobox current 8 => !_tkinter.TclError: Index 8 out of range');
  R(Cbx['values']);
  Step('cbx[''values'']', '.!combobox cget -values => (a, b c, d)');
  I := Tkinter.TIntVar.Create(Root);
  Step('i = IntVar(root)', ' => None');
  Qc := TkTtk.TCheckbutton.Create(Root, ['variable', I, 'command', @Cb]);
  Step('qc = ttk.Checkbutton(root, variable=i, command=cb)',
    'ttk::checkbutton .!checkbutton -variable PY_VAR9 -command <cb> => No' +
      'ne');
  R(Qc.Invoke);
  Step('qc.invoke()', 'cb; .!checkbutton invoke => None');
  R(I.Get);
  Step('i.get()', ' => 1');
  Qr := TkTtk.TRadiobutton.Create(Root, ['variable', I, 'value', 5]);
  Step('qr = ttk.Radiobutton(root, variable=i, value=5)',
    'ttk::radiobutton .!radiobutton -variable PY_VAR9 -value 5 => None');
  R(Qr.Invoke);
  Step('qr.invoke()', '.!radiobutton invoke => ''''');
  R(I.Get);
  Step('i.get()', ' => 5');
  Qs := TkTtk.TScale.Create(Root, ['from_', 0, 'to', 10, 'command',
    @CbArgs]);
  Step('qs = ttk.Scale(root, from_=0, to=10, command=cbargs)',
    'ttk::scale .!scale -from 0 -to 10 -command <cb> => None');
  Qs.SetValue(3);
  Step('qs.set(3)', 'cbargs (3.0); .!scale set 3 => None');
  R(Qs.Get);
  Step('qs.get()', '.!scale get => 3.0');
  Qs.Configure(['from_', 1]);
  Step('qs.configure(from_=1)',
    '.!scale configure -from 1; event generate .!scale <<RangeChanged>> =' +
      '> None');
  Qs.Configure(['to', 9.5]);
  Step('qs.configure(to=9.5)',
    '.!scale configure -to 9.5; event generate .!scale <<RangeChanged>> =' +
      '> None');
  R(Qs['to']);
  Step('qs[''to'']', '.!scale cget -to => 9.5');
  Qsb := TkTtk.TScrollbar.Create(Root, ['orient', 'horizontal']);
  Step('qsb = ttk.Scrollbar(root, orient=''horizontal'')',
    'ttk::scrollbar .!scrollbar -orient horizontal => None');
  Qsb.SetValue(0.1, 0.2);
  Step('qsb.set(0.1, 0.2)', '.!scrollbar set 0.1 0.2 => None');
  R(Qsb.Get);
  Step('qsb.get()', '.!scrollbar get => (0.1, 0.2)');
  R(Qsb.State);
  Step('qsb.state()', '.!scrollbar state => ()');
  Qp := TkTtk.TProgressbar.Create(Root, ['maximum', 50, 'mode',
    'determinate']);
  Step('qp = ttk.Progressbar(root, maximum=50, mode=''determinate'')',
    'ttk::progressbar .!progressbar -maximum 50 -mode determinate => None');
  Qp.Step(5.0);
  Step('qp.step(5.0)', '.!progressbar step 5.0 => None');
  R(Qp['value']);
  Step('qp[''value'']', '.!progressbar cget -value => 5.0');
  Qp.Step;
  Step('qp.step()', '.!progressbar step => None');
  R(Qp['value']);
  Step('qp[''value'']', '.!progressbar cget -value => 6.0');
  Qp.Start(10);
  Step('qp.start(10)', '.!progressbar start 10 => None');
  Qp.Stop;
  Step('qp.stop()', '.!progressbar stop => None');
  Qsp := TkTtk.TSpinbox.Create(Root, ['from_', 0, 'to', 9]);
  Step('qsp = ttk.Spinbox(root, from_=0, to=9)',
    'ttk::spinbox .!spinbox -from 0 -to 9 => None');
  Qsp.SetValue(4);
  Step('qsp.set(4)', '.!spinbox set 4 => None');
  R(Qsp.Get);
  Step('qsp.get()', '.!spinbox get => 4');
  Qsz := TkTtk.TSizegrip.Create(Root);
  Step('qsz = ttk.Sizegrip(root)', 'ttk::sizegrip .!sizegrip => None');
  R(Qsz.WinfoClass);
  Step('qsz.winfo_class()', 'winfo class .!sizegrip => TSizegrip');
  Qse := TkTtk.TSeparator.Create(Root, ['orient', 'vertical']);
  Step('qse = ttk.Separator(root, orient=''vertical'')',
    'ttk::separator .!separator -orient vertical => None');
  R(Qse['orient']);
  Step('qse[''orient'']', '.!separator cget -orient => vertical');
  Qm := TkTtk.TMenubutton.Create(Root, ['text', 'mb']);
  Step('qm = ttk.Menubutton(root, text=''mb'')',
    'ttk::menubutton .!menubutton -text mb => None');
  R(Qm['text']);
  Step('qm[''text'']', '.!menubutton cget -text => mb');
  Ql := TkTtk.TLabel.Create(Root, ['text', 'lab', 'width', 8]);
  Step('ql = ttk.Label(root, text=''lab'', width=8)',
    'ttk::label .!label -text lab -width 8 => None');
  R(Ql['width']);
  Step('ql[''width'']', '.!label cget -width => 8');
  Qlf := TkTtk.TLabelFrame.Create(Root, ['text', 'lf']);
  Step('qlf = ttk.Labelframe(root, text=''lf'')',
    'ttk::labelframe .!labelframe -text lf => None');
  R(Qlf['text']);
  Step('qlf[''text'']', '.!labelframe cget -text => lf');
end;

procedure TestNotebookPanedwindowTreeview;
var
  Nb: TkTtk.TNotebook;
  F1, F2, F3, G1, G2: TkTtk.TFrame;
  Pw: TkTtk.TPanedWindow;
  Tv: TkTtk.TTreeview;
  It: string;
  Ls: TLabeledScale;
  V: Tkinter.TStringVar;
  Qom: TkTtk.TOptionMenu;
begin
  Open('Notebook, Panedwindow, Treeview');
  Nb := TkTtk.TNotebook.Create(Root);
  Step('nb = ttk.Notebook(root)', 'ttk::notebook .!notebook => None');
  F1 := TkTtk.TFrame.Create(Nb);
  Step('f1 = ttk.Frame(nb)', 'ttk::frame .!notebook.!frame => None');
  F2 := TkTtk.TFrame.Create(Nb);
  Step('f2 = ttk.Frame(nb)', 'ttk::frame .!notebook.!frame2 => None');
  F3 := TkTtk.TFrame.Create(Nb);
  Step('f3 = ttk.Frame(nb)', 'ttk::frame .!notebook.!frame3 => None');
  Nb.Add(F1, ['text', 'One']);
  Step('nb.add(f1, text=''One'')',
    '.!notebook add .!notebook.!frame -text One => None');
  Nb.Add(F2, ['text', 'Two', 'state', 'disabled']);
  Step('nb.add(f2, text=''Two'', state=''disabled'')',
    '.!notebook add .!notebook.!frame2 -text Two -state disabled => None');
  Nb.Insert(0, F3, ['text', 'Zero']);
  Step('nb.insert(0, f3, text=''Zero'')',
    '.!notebook insert 0 .!notebook.!frame3 -text Zero => None');
  R(Nb.Tabs);
  Step('nb.tabs()',
    '.!notebook tabs => (.!notebook.!frame3, .!notebook.!frame, .!noteboo' +
      'k.!frame2)');
  R(Nb.Index('end'));
  Step('nb.index(''end'')', '.!notebook index end => 3');
  R(Nb.Index(F1));
  Step('nb.index(f1)', '.!notebook index .!notebook.!frame => 1');
  R(Nb.Select);
  Step('nb.select()', '.!notebook select => .!notebook.!frame');
  Nb.Select(F1);
  Step('nb.select(f1)', '.!notebook select .!notebook.!frame => ''''');
  R(Nb.Select);
  Step('nb.select()', '.!notebook select => .!notebook.!frame');
  R(Nb.Tab(F1, ['text']));
  Step('nb.tab(f1, ''text'')',
    '.!notebook tab .!notebook.!frame -text => One');
  R(Nb.Tab(F1, ['text', 'Uno']));
  Step('nb.tab(f1, text=''Uno'')',
    '.!notebook tab .!notebook.!frame -text Uno => {}');
  R(Nb.Tab(1, []));
  Step('nb.tab(1)',
    '.!notebook tab 1 => {padding: (0), sticky: nsew, state: normal, text' +
      ': Uno, image: '''', compound: '''', underline: -1}');
  Nb.Hide(F1);
  Step('nb.hide(f1)', '.!notebook hide .!notebook.!frame => None');
  Nb.Forget(F3);
  Step('nb.forget(f3)', '.!notebook forget .!notebook.!frame3 => None');
  R(Nb.Tabs);
  Step('nb.tabs()',
    '.!notebook tabs => (.!notebook.!frame, .!notebook.!frame2)');
  Nb.EnableTraversal;
  Step('nb.enable_traversal()',
    'ttk::notebook::enableTraversal .!notebook => None');
  try
    R(Nb.Tab('nosuch', []));
  except
    on E: Exception do Err(E);
  end;
  Step('nb.tab(''nosuch'')',
    '.!notebook tab nosuch => !_tkinter.TclError: Invalid slave specifica' +
      'tion nosuch');
  Pw := TkTtk.TPanedWindow.Create(Root, ['orient', 'horizontal']);
  Step('pw = ttk.Panedwindow(root, orient=''horizontal'')',
    'ttk::panedwindow .!panedwindow -orient horizontal => None');
  G1 := TkTtk.TFrame.Create(Pw);
  Step('g1 = ttk.Frame(pw)', 'ttk::frame .!panedwindow.!frame => None');
  G2 := TkTtk.TFrame.Create(Pw);
  Step('g2 = ttk.Frame(pw)', 'ttk::frame .!panedwindow.!frame2 => None');
  Pw.Add(G1, ['weight', 1]);
  Step('pw.add(g1, weight=1)',
    '.!panedwindow add .!panedwindow.!frame -weight 1 => None');
  Pw.Insert(0, G2, []);
  Step('pw.insert(0, g2)',
    '.!panedwindow insert 0 .!panedwindow.!frame2 => None');
  R(Pw.Panes);
  Step('pw.panes()',
    '.!panedwindow panes => (.!panedwindow.!frame2, .!panedwindow.!frame)');
  R(Pw.Pane(G1, []));
  Step('pw.pane(g1)',
    '.!panedwindow pane .!panedwindow.!frame => {weight: 1}');
  R(Pw.Pane(G1, ['weight']));
  Step('pw.pane(g1, ''weight'')',
    '.!panedwindow pane .!panedwindow.!frame -weight => 1');
  R(Pw.Pane(G1, ['weight', 2]));
  Step('pw.pane(g1, weight=2)',
    '.!panedwindow pane .!panedwindow.!frame -weight 2 => {}');
  Tv := TkTtk.TTreeview.Create(Root, ['columns', TkTuple(['a', 'b']),
    'height', 4]);
  Step('tv = ttk.Treeview(root, columns=(''a'', ''b''), height=4)',
    'ttk::treeview .!treeview -columns {a b} -height 4 => None');
  R(Tv.Heading('a', ['text', 'Alpha', 'command', @Cb]));
  Step('tv.heading(''a'', text=''Alpha'', command=cb)',
    '.!treeview heading a -text Alpha -command <cb> => {}');
  R(Tv.Heading('a', ['text']));
  Step('tv.heading(''a'', ''text'')', '.!treeview heading a -text => Alpha');
  R(Tv.Heading('b', []));
  Step('tv.heading(''b'')',
    '.!treeview heading b => {text: '''', image: '''', anchor: center, com' +
      'mand: '''', state: ''''}');
  R(Tv.Column('a', ['width', 50, 'anchor', 'e']));
  Step('tv.column(''a'', width=50, anchor=''e'')',
    '.!treeview column a -width 50 -anchor e => {}');
  R(Tv.Column('a', []));
  Step('tv.column(''a'')',
    '.!treeview column a => {width: 50, minwidth: 20, stretch: 1, anchor:' +
      ' e, id: a}');
  R(Tv.Column('a', ['width']));
  Step('tv.column(''a'', ''width'')', '.!treeview column a -width => 50');
  It := Tv.Insert('', 'end', ['text', 'row', 'values', TkTuple(['1',
    'two words'])]);
  Step('it = tv.insert('''', ''end'', text=''row'', values=(''1'', ''two words' +
    '''))',
    '.!treeview insert {} end -text row -values {1 {two words}} => None');
  R(It);
  Step('it', ' => I001');
  R(Tv.Insert('', 0, 'myid', ['text', 'first', 'open', True]));
  Step('tv.insert('''', 0, ''myid'', text=''first'', open=True)',
    '.!treeview insert {} 0 -id myid -text first -open 1 => myid');
  R(Tv.Insert('myid', 'end', 'kid', ['tags', TkTuple(['t1', 't2'])]));
  Step('tv.insert(''myid'', ''end'', ''kid'', tags=(''t1'', ''t2''))',
    '.!treeview insert myid end -id kid -tags {t1 t2} => kid');
  try
    R(Tv.Insert('myid', 'end', 'kid', []));
  except
    on E: Exception do Err(E);
  end;
  Step('tv.insert(''myid'', ''end'', ''kid'')',
    '.!treeview insert myid end -id kid => !_tkinter.TclError: Item kid a' +
      'lready exists');
  R(Tv.GetChildren);
  Step('tv.get_children()', '.!treeview children {} => (myid, I001)');
  R(Tv.GetChildren('myid'));
  Step('tv.get_children(''myid'')', '.!treeview children myid => (kid)');
  R(Tv.Exists('kid'));
  Step('tv.exists(''kid'')', '.!treeview exists kid => True');
  R(Tv.Exists('nokid'));
  Step('tv.exists(''nokid'')', '.!treeview exists nokid => False');
  R(Tv.Item(It, []));
  Step('tv.item(it)',
    '.!treeview item I001 => {text: row, image: '''', values: (1, two word' +
      's), open: 0, tags: ''''}');
  R(Tv.Item(It, ['values']));
  Step('tv.item(it, ''values'')',
    '.!treeview item I001 -values => (1, two words)');
  R(Tv.Item('kid', ['tags']));
  Step('tv.item(''kid'', ''tags'')', '.!treeview item kid -tags => (t1, t2)');
  R(Tv.Item(It, ['text', 'changed', 'values', TkTuple(['x', ''])]));
  Step('tv.item(it, text=''changed'', values=(''x'', ''''))',
    '.!treeview item I001 -text changed -values {x {}} => {}');
  R(Tv.Item(It, ['text']));
  Step('tv.item(it, ''text'')', '.!treeview item I001 -text => changed');
  R(Tv.RowValues(It));
  Step('tv.set(it)', '.!treeview set I001 => {a: x, b: ''''}');
  R(Tv.Cell(It, 'a'));
  Step('tv.set(it, ''a'')', '.!treeview set I001 a => x');
  Tv.SetCell(It, 'b', 'new value');
  Step('tv.set(it, ''b'', ''new value'')',
    '.!treeview set I001 b {new value} => ''''');
  R(Tv.Cell(It, 'b'));
  Step('tv.set(it, ''b'')', '.!treeview set I001 b => new value');
  R(Tv.Index(It));
  Step('tv.index(it)', '.!treeview index I001 => 1');
  R(Tv.NextItem('myid'));
  Step('tv.next(''myid'')', '.!treeview next myid => I001');
  R(Tv.PrevItem(It));
  Step('tv.prev(it)', '.!treeview prev I001 => myid');
  R(Tv.Parent('kid'));
  Step('tv.parent(''kid'')', '.!treeview parent kid => myid');
  Tv.SelectionSet([It]);
  Step('tv.selection_set(it)', '.!treeview selection set I001 => None');
  R(Tv.Selection);
  Step('tv.selection()', '.!treeview selection => (I001)');
  Tv.SelectionAdd(['kid', 'myid']);
  Step('tv.selection_add(''kid'', ''myid'')',
    '.!treeview selection add {kid myid} => None');
  R(Tv.Selection);
  Step('tv.selection()', '.!treeview selection => (myid, kid, I001)');
  Tv.SelectionToggle([TkTuple(['kid', It])]);
  Step('tv.selection_toggle((''kid'', it))',
    '.!treeview selection toggle {kid I001} => None');
  Tv.SelectionRemove(['myid']);
  Step('tv.selection_remove(''myid'')',
    '.!treeview selection remove myid => None');
  R(Tv.Selection);
  Step('tv.selection()', '.!treeview selection => ()');
  Tv.FocusItem('kid');
  Step('tv.focus(''kid'')', '.!treeview focus kid => ''''');
  R(Tv.FocusItem);
  Step('tv.focus()', '.!treeview focus => kid');
  Tv.See('kid');
  Step('tv.see(''kid'')', '.!treeview see kid => None');
  R(Tv.TagHas('t1'));
  Step('tv.tag_has(''t1'')', '.!treeview tag has t1 => (kid)');
  R(Tv.TagHas('t1', It));
  Step('tv.tag_has(''t1'', it)', '.!treeview tag has t1 I001 => False');
  R(Tv.TagConfigure('t1', ['background', 'red']));
  Step('tv.tag_configure(''t1'', background=''red'')',
    '.!treeview tag configure t1 -background red => {}');
  R(Tv.TagConfigure('t1', ['background']));
  Step('tv.tag_configure(''t1'', ''background'')',
    '.!treeview tag configure t1 -background => red');
  Tv.TagBind('t1', '<Button-1>', @Cb);
  Step('tv.tag_bind(''t1'', ''<Button-1>'', cb)',
    '.!treeview tag bind t1 <Button-1> {if {"[<cb> %# %b %f %h %k %s %t %' +
      'w %x %y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n} => None');
  Tv.Move('kid', '', 'end');
  Step('tv.move(''kid'', '''', ''end'')',
    '.!treeview move kid {} end => None');
  R(Tv.GetChildren);
  Step('tv.get_children()', '.!treeview children {} => (myid, I001, kid)');
  Tv.Reattach('kid', 'myid', 0);
  Step('tv.reattach(''kid'', ''myid'', 0)',
    '.!treeview move kid myid 0 => None');
  Tv.SetChildren('', ['kid', It]);
  Step('tv.set_children('''', ''kid'', it)',
    '.!treeview children {} {kid I001} => None');
  R(Tv.GetChildren);
  Step('tv.get_children()', '.!treeview children {} => (kid, I001)');
  Tv.Detach(['kid']);
  Step('tv.detach(''kid'')', '.!treeview detach kid => None');
  Tv.Delete([It, 'myid']);
  Step('tv.delete(it, ''myid'')', '.!treeview delete {I001 myid} => None');
  R(Tv.GetChildren);
  Step('tv.get_children()', '.!treeview children {} => ()');
  R(Tv.IdentifyRegion(500, 500));
  Step('tv.identify_region(500, 500)',
    '.!treeview identify region 500 500 => nothing');
  R(Tv.BBox('kid'));
  Step('tv.bbox(''kid'')', '.!treeview bbox kid => ''''');
  Ls := TLabeledScale.Create(Root, nil, 0, 10, []);
  Step('ls = ttk.LabeledScale(root, from_=0, to=10)',
    'ttk::frame .!labeledscale; ttk::label .!labeledscale.!label; ttk::sc' +
      'ale .!labeledscale.!scale -variable PY_VAR10 -from 0 -to 10; bind .!' +
      'labeledscale.!scale <<RangeChanged>> {if {"[<cb> %# %b %f %h %k %s %' +
      't %w %x %y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n}; pack c' +
      'onfigure .!labeledscale.!scale -side bottom -fill x; ttk::label .!la' +
      'beledscale.!label2; pack configure .!labeledscale.!label2 -side top;' +
      ' lower .!labeledscale.!label2; place configure .!labeledscale.!label' +
      ' -anchor n; trace add variable PY_VAR10 write <cb>; bind .!labeledsc' +
      'ale <Configure> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A %E %K %' +
      'N %W %T %X %Y %D]" == "break"} break\n}; bind .!labeledscale <Map> {' +
      'if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A %E %K %N %W %T %X %Y %D]' +
      '" == "break"} break\n} => None');
  Ls.Pack;
  Step('ls.pack()', 'pack configure .!labeledscale => None');
  Root.Update;
  Step('root.update()',
    '.!labeledscale.!scale cget -from; .!labeledscale.!scale cget -to; .!' +
      'labeledscale.!label configure -text 0; .!labeledscale.!scale cget -f' +
      'rom; .!labeledscale.!scale cget -to; .!labeledscale.!label configure' +
      ' -text 0; .!labeledscale.!scale coords; winfo y .!labeledscale.!scal' +
      'e; winfo reqheight .!labeledscale.!label; place configure .!labeleds' +
      'cale.!label -x 16 -y 0; .!labeledscale.!scale coords; winfo y .!labe' +
      'ledscale.!scale; winfo reqheight .!labeledscale.!label; place config' +
      'ure .!labeledscale.!label -x 16 -y 0 => None');
  Ls.Value := 4;
  Step('ls.value = 4',
    '.!labeledscale.!scale cget -from; .!labeledscale.!scale cget -to; .!' +
      'labeledscale.!label configure -text 4 => None');
  Root.Update;
  Step('root.update()',
    '.!labeledscale.!scale coords; winfo y .!labeledscale.!scale; winfo r' +
      'eqheight .!labeledscale.!label; place configure .!labeledscale.!labe' +
      'l -x 43 -y 0 => None');
  R(Round(Ls.Value));
  Step('ls.value', ' => 4');
  R(Ls.LabelWidget['text']);
  Step('ls.label[''text'']', '.!labeledscale.!label cget -text => 4');
  Ls.Value := 44;
  Step('ls.value = 44',
    '.!labeledscale.!scale cget -from; .!labeledscale.!scale cget -to => ' +
      'None');
  R(Round(Ls.Value));
  Step('ls.value', ' => 4');
  Ls.DestroyWidget;
  Step('ls.destroy()',
    'trace remove variable PY_VAR10 write <cb>; trace info variable PY_VA' +
      'R10; destroy .!labeledscale.!label; destroy .!labeledscale.!scale; d' +
      'estroy .!labeledscale.!label2; destroy .!labeledscale => None');
  V := Tkinter.TStringVar.Create(Root);
  Step('v = StringVar(root)', ' => None');
  Qom := TkTtk.TOptionMenu.Create(Root, V, 'b', ['a', 'b'], ['command',
    @CbArgs]);
  Step('qom = ttk.OptionMenu(root, v, ''b'', ''a'', ''b'', command=cbargs)',
    'ttk::menubutton .!optionmenu -textvariable PY_VAR11; menu .!optionme' +
      'nu.!menu -tearoff 0; .!optionmenu configure -menu .!optionmenu.!menu' +
      '; .!optionmenu.!menu index 0; .!optionmenu.!menu index end; .!option' +
      'menu.!menu delete 0 end; .!optionmenu.!menu add radiobutton -label a' +
      ' -command <cb> -variable PY_VAR11; .!optionmenu.!menu add radiobutto' +
      'n -label b -command <cb> -variable PY_VAR11 => None');
  R(V.Get);
  Step('v.get()', ' => b');
  R(Qom.Menu.Invoke(0));
  Step('qom[''menu''].invoke(0)',
    'cbargs (a); .!optionmenu.!menu invoke 0 => None');
  R(V.Get);
  Step('v.get()', ' => a');
  Qom.SetMenu('z', ['y', 'z']);
  Step('qom.set_menu(''z'', ''y'', ''z'')',
    '.!optionmenu.!menu index 0; .!optionmenu.!menu index end; .!optionme' +
      'nu.!menu entryconfigure 0; .!optionmenu.!menu entrycget 0 -command; ' +
      '.!optionmenu.!menu entryconfigure 1; .!optionmenu.!menu entrycget 1 ' +
      '-command; .!optionmenu.!menu delete 0 end; .!optionmenu.!menu add ra' +
      'diobutton -label y -command <cb> -variable PY_VAR11; .!optionmenu.!m' +
      'enu add radiobutton -label z -command <cb> -variable PY_VAR11 => Non' +
      'e');
  R(V.Get);
  Step('v.get()', ' => z');
end;

procedure TestFontsAndDialogs;
var
  Fo, Fo2: TFont;
  L: Tkinter.TLabel;
  Sd: TSimpleDialog;
  Ts: TScrolledText;
begin
  Open('Fonts and dialogs');
  Fo := TFont.Create(Root, ['family', 'courier', 'size', 12, 'weight',
    'bold']);
  Step('fo = Font(root=root, family=''courier'', size=12, weight=''bold'')',
    'font create font1 -family courier -size 12 -weight bold => None');
  R(Fo);
  Step('fo', ' => font1');
  R(Fo.CGet('size'));
  Step('fo.cget(''size'')', 'font config font1 -size => 12');
  R(Fo['weight']);
  Step('fo[''weight'']', 'font config font1 -weight => bold');
  Fo.Configure(['size', 14, 'slant', 'italic']);
  Step('fo.configure(size=14, slant=''italic'')',
    'font config font1 -size 14 -slant italic => None');
  Fo['underline'] := 1;
  Step('fo[''underline''] = 1', 'font config font1 -underline 1 => None');
  R(Fo.Configure);
  Step('fo.configure()',
    'font config font1 => {family: courier, size: 14, weight: bold, slant' +
      ': italic, underline: 1, overstrike: 0}');
  R(Fo.Measure(''));
  Step('fo.measure('''')', 'font measure font1 {} => 0');
  Fo2 := TFont.Create(Root, ['size', 9], 'mine');
  Step('fo2 = Font(root=root, name=''mine'', exists=False, size=9)',
    'font create mine -size 9 => None');
  R(NameToFont('mine', Root).CGet('size'));
  Step('nametofont(''mine'', root).cget(''size'')',
    'font names; font config mine -size => 9');
  try
    R(NameToFont('nosuchfont', Root));
  except
    on E: Exception do Err(E);
  end;
  Step('nametofont(''nosuchfont'', root)',
    'font names => !_tkinter.TclError: named font nosuchfont does not alr' +
      'eady exist');
  L := Tkinter.TLabel.Create(Root, ['text', 'x', 'font', Fo2]);
  Step('l = Label(root, text=''x'', font=fo2)',
    'label .!label -text x -font mine => None');
  R(L['font']);
  Step('l[''font'']', '.!label cget -font => mine');
  R(ShowInfo('T', 'M'));
  Step('messagebox.showinfo(''T'', ''M'')',
    'tk_messageBox -icon info -type ok -title T -message M => yes');
  R(ShowWarning('T', 'M', ['parent', Root]));
  Step('messagebox.showwarning(''T'', ''M'', parent=root)',
    'tk_messageBox -parent . -icon warning -type ok -title T -message M =' +
      '> yes');
  R(ShowError('', 'only'));
  Step('messagebox.showerror(message=''only'')',
    'tk_messageBox -icon error -type ok -message only => yes');
  R(AskQuestion('T', 'M', ['icon', 'info', 'default', 'no']));
  Step('messagebox.askquestion(''T'', ''M'', icon=''info'', default=''no'')',
    'tk_messageBox -icon info -default no -type yesno -title T -message M' +
      ' => yes');
  R(AskOkCancel('T', 'M'));
  Step('messagebox.askokcancel(''T'', ''M'')',
    'tk_messageBox -icon question -type okcancel -title T -message M => F' +
      'alse');
  R(AskYesNo('T', 'M'));
  Step('messagebox.askyesno(''T'', ''M'')',
    'tk_messageBox -icon question -type yesno -title T -message M => True');
  R(AskRetryCancel('T', 'M'));
  Step('messagebox.askretrycancel(''T'', ''M'')',
    'tk_messageBox -icon warning -type retrycancel -title T -message M =>' +
      ' False');
  R(AskYesNoCancel('T', 'M'));
  Step('messagebox.askyesnocancel(''T'', ''M'')',
    'tk_messageBox -icon question -type yesnocancel -title T -message M =' +
      '> True');
  Root.SetVar('answer', 'cancel');
  Step('root.setvar(''answer'', ''cancel'')', ' => None');
  R(AskYesNoCancel('T', 'M'));
  Step('messagebox.askyesnocancel(''T'', ''M'')',
    'tk_messageBox -icon question -type yesnocancel -title T -message M =' +
      '> None');
  Root.SetVar('answer', '#ff8001');
  Step('root.setvar(''answer'', ''#ff8001'')', ' => None');
  R(AskColor(TkTuple([1, 2, 255]), ['title', 'C']));
  Step('colorchooser.askcolor((1, 2, 255), title=''C'')',
    'tk_chooseColor -title C -initialcolor #0102ff; winfo rgb . #ff8001 =' +
      '> ((255, 128, 1), #ff8001)');
  R(AskColor('red', []));
  Step('colorchooser.askcolor(''red'')',
    'tk_chooseColor -initialcolor red; winfo rgb . #ff8001 => ((255, 128,' +
      ' 1), #ff8001)');
  Root.SetVar('answer', '');
  Step('root.setvar(''answer'', '''')', ' => None');
  R(AskColor);
  Step('colorchooser.askcolor()', 'tk_chooseColor => (None, None)');
  R(AskOpenFileName([]));
  Step('filedialog.askopenfilename()', 'tk_getOpenFile => ''''');
  Root.SetVar('answer', '/tmp/dir/a file.txt');
  Step('root.setvar(''answer'', ''/tmp/dir/a file.txt'')', ' => None');
  R(AskOpenFileName(['filetypes', TkTuple([TkTuple(['Text', '*.txt']),
    TkTuple(['Two', TkTuple(['*.a', '*.b'])])]), 'parent', Root]));
  Step('filedialog.askopenfilename(filetypes=[(''Text'', ''*.txt''), (''Two'', ' +
    '(''*.a'', ''*.b''))], parent=root)',
    'tk_getOpenFile -filetypes {{Text *.txt} {Two {*.a *.b}}} -parent . =' +
      '> /tmp/dir/a file.txt');
  R(AskSaveAsFileName(['defaultextension', '.txt']));
  Step('filedialog.asksaveasfilename(defaultextension=''.txt'')',
    'tk_getSaveFile -defaultextension .txt => /tmp/dir/a file.txt');
  R(AskDirectory(['mustexist', True]));
  Step('filedialog.askdirectory(mustexist=True)',
    'tk_chooseDirectory -mustexist 1 => /tmp/dir/a file.txt');
  Root.SetVar('answer', TkTuple(['/a/b', '/c d/e']));
  Step('root.setvar(''answer'', (''/a/b'', ''/c d/e''))', ' => None');
  R(AskOpenFileNames([]));
  Step('filedialog.askopenfilenames()',
    'tk_getOpenFile -multiple 1 => (/a/b, /c d/e)');
  R(Root.After(100, @Press));
  Step('root.after(100, press)', ' => after#');
  R(AskInteger('Title', 'Prompt', ['parent', Root, 'initialvalue', 3,
    'maxvalue', 50]));
  Step('simpledialog.askinteger(''Title'', ''Prompt'', parent=root, initialvalu' +
    'e=3, maxvalue=50)',
    'toplevel .!querydialog; wm iconname .; wm iconname .!querydialog {};' +
      ' wm title .; wm title .!querydialog tk; wm protocol .!querydialog WM' +
      '_DELETE_WINDOW <cb>; wm withdraw .!querydialog; winfo viewable .; wm' +
      ' title .!querydialog Title; tk windowingsystem; wm attributes .!quer' +
      'ydialog -type dialog; frame .!querydialog.!frame; label .!querydialo' +
      'g.!frame.!label -text Prompt -justify left; grid configure .!querydi' +
      'alog.!frame.!label -row 0 -padx 5 -sticky w; entry .!querydialog.!fr' +
      'ame.entry; grid configure .!querydialog.!frame.entry -row 1 -padx 5 ' +
      '-sticky we; .!querydialog.!frame.entry insert 0 3; .!querydialog.!fr' +
      'ame.entry selection range 0 end; pack configure .!querydialog.!frame' +
      ' -padx 5 -pady 5; frame .!querydialog.!frame2; button .!querydialog.' +
      '!frame2.!button -text OK -width 10 -command <cb> -default active; pa' +
      'ck configure .!querydialog.!frame2.!button -side left -padx 5 -pady ' +
      '5; button .!querydialog.!frame2.!button2 -text Cancel -width 10 -com' +
      'mand <cb>; pack configure .!querydialog.!frame2.!button2 -side left ' +
      '-padx 5 -pady 5; bind .!querydialog <Return> {if {"[<cb> %# %b %f %h' +
      ' %k %s %t %w %x %y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n}' +
      '; bind .!querydialog <Escape> {if {"[<cb> %# %b %f %h %k %s %t %w %x' +
      ' %y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n}; pack configur' +
      'e .!querydialog.!frame2; wm protocol .!querydialog WM_DELETE_WINDOW ' +
      '<cb>; wm withdraw .!querydialog; winfo reqwidth .!querydialog; winfo' +
      ' reqheight .!querydialog; winfo vrootwidth .!querydialog; winfo vroo' +
      'theight .!querydialog; winfo ismapped .; winfo rootx .; winfo width ' +
      '.; winfo rooty .; winfo height .; winfo vrootx .!querydialog; winfo ' +
      'vrooty .!querydialog; wm maxsize .!querydialog 1280 1024; wm geometr' +
      'y .!querydialog +#; wm deiconify .!querydialog; focus .!querydialog.' +
      '!frame.entry; tkwait visibility .!querydialog; grab set .!querydialo' +
      'g; tkwait window .!querydialog => 42');
  R(Root.After(100, @Press));
  Step('root.after(100, press)', ' => after#');
  R(AskString('Title', 'Prompt', ['parent', Root, 'show', '*']));
  Step('simpledialog.askstring(''Title'', ''Prompt'', parent=root, show=''*'')',
    'toplevel .!querydialog2; wm iconname .; wm iconname .!querydialog2 {' +
      '}; wm title .; wm title .!querydialog2 tk; wm protocol .!querydialog' +
      '2 WM_DELETE_WINDOW <cb>; wm withdraw .!querydialog2; winfo viewable ' +
      '.; wm transient .!querydialog2 .; wm title .!querydialog2 Title; wm ' +
      'attributes .!querydialog2 -type dialog; frame .!querydialog2.!frame;' +
      ' label .!querydialog2.!frame.!label -text Prompt -justify left; grid' +
      ' configure .!querydialog2.!frame.!label -row 0 -padx 5 -sticky w; en' +
      'try .!querydialog2.!frame.entry; grid configure .!querydialog2.!fram' +
      'e.entry -row 1 -padx 5 -sticky we; .!querydialog2.!frame.entry confi' +
      'gure -show *; pack configure .!querydialog2.!frame -padx 5 -pady 5; ' +
      'frame .!querydialog2.!frame2; button .!querydialog2.!frame2.!button ' +
      '-text OK -width 10 -command <cb> -default active; pack configure .!q' +
      'uerydialog2.!frame2.!button -side left -padx 5 -pady 5; button .!que' +
      'rydialog2.!frame2.!button2 -text Cancel -width 10 -command <cb>; pac' +
      'k configure .!querydialog2.!frame2.!button2 -side left -padx 5 -pady' +
      ' 5; bind .!querydialog2 <Return> {if {"[<cb> %# %b %f %h %k %s %t %w' +
      ' %x %y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n}; bind .!que' +
      'rydialog2 <Escape> {if {"[<cb> %# %b %f %h %k %s %t %w %x %y %A %E %' +
      'K %N %W %T %X %Y %D]" == "break"} break\n}; pack configure .!querydi' +
      'alog2.!frame2; wm protocol .!querydialog2 WM_DELETE_WINDOW <cb>; wm ' +
      'withdraw .!querydialog2; winfo reqwidth .!querydialog2; winfo reqhei' +
      'ght .!querydialog2; winfo vrootwidth .!querydialog2; winfo vrootheig' +
      'ht .!querydialog2; winfo ismapped .; winfo rootx .; winfo width .; w' +
      'info rooty .; winfo height .; winfo vrootx .!querydialog2; winfo vro' +
      'oty .!querydialog2; wm maxsize .!querydialog2 1280 1024; wm geometry' +
      ' .!querydialog2 +#; wm deiconify .!querydialog2; focus .!querydialog' +
      '2.!frame.entry; tkwait visibility .!querydialog2; grab set .!querydi' +
      'alog2; tkwait window .!querydialog2 => 42');
  R(Root.After(100, @Escape));
  Step('root.after(100, escape)', ' => after#');
  R(AskFloat('Title', 'Prompt', ['parent', Root]));
  Step('simpledialog.askfloat(''Title'', ''Prompt'', parent=root)',
    'toplevel .!querydialog3; wm iconname .; wm iconname .!querydialog3 {' +
      '}; wm title .; wm title .!querydialog3 tk; wm protocol .!querydialog' +
      '3 WM_DELETE_WINDOW <cb>; wm withdraw .!querydialog3; winfo viewable ' +
      '.; wm transient .!querydialog3 .; wm title .!querydialog3 Title; wm ' +
      'attributes .!querydialog3 -type dialog; frame .!querydialog3.!frame;' +
      ' label .!querydialog3.!frame.!label -text Prompt -justify left; grid' +
      ' configure .!querydialog3.!frame.!label -row 0 -padx 5 -sticky w; en' +
      'try .!querydialog3.!frame.entry; grid configure .!querydialog3.!fram' +
      'e.entry -row 1 -padx 5 -sticky we; pack configure .!querydialog3.!fr' +
      'ame -padx 5 -pady 5; frame .!querydialog3.!frame2; button .!querydia' +
      'log3.!frame2.!button -text OK -width 10 -command <cb> -default activ' +
      'e; pack configure .!querydialog3.!frame2.!button -side left -padx 5 ' +
      '-pady 5; button .!querydialog3.!frame2.!button2 -text Cancel -width ' +
      '10 -command <cb>; pack configure .!querydialog3.!frame2.!button2 -si' +
      'de left -padx 5 -pady 5; bind .!querydialog3 <Return> {if {"[<cb> %#' +
      ' %b %f %h %k %s %t %w %x %y %A %E %K %N %W %T %X %Y %D]" == "break"}' +
      ' break\n}; bind .!querydialog3 <Escape> {if {"[<cb> %# %b %f %h %k %' +
      's %t %w %x %y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n}; pac' +
      'k configure .!querydialog3.!frame2; wm protocol .!querydialog3 WM_DE' +
      'LETE_WINDOW <cb>; wm withdraw .!querydialog3; winfo reqwidth .!query' +
      'dialog3; winfo reqheight .!querydialog3; winfo vrootwidth .!querydia' +
      'log3; winfo vrootheight .!querydialog3; winfo ismapped .; winfo root' +
      'x .; winfo width .; winfo rooty .; winfo height .; winfo vrootx .!qu' +
      'erydialog3; winfo vrooty .!querydialog3; wm maxsize .!querydialog3 1' +
      '280 1024; wm geometry .!querydialog3 +#; wm deiconify .!querydialog3' +
      '; focus .!querydialog3.!frame.entry; tkwait visibility .!querydialog' +
      '3; grab set .!querydialog3; tkwait window .!querydialog3 => None');
  Sd := TSimpleDialog.Create(Root, 'Text', ['Yes', 'No'], 0, 1, 'Simple');
  Step('sd = simpledialog.SimpleDialog(root, text=''Text'', buttons=[''Yes'', ' +
    '''No''], default=0, cancel=1, title=''Simple'')',
    'toplevel .!toplevel; wm iconname .; wm iconname .!toplevel {}; wm ti' +
      'tle .; wm title .!toplevel tk; wm protocol .!toplevel WM_DELETE_WIND' +
      'OW <cb>; wm title .!toplevel Simple; wm iconname .!toplevel Simple; ' +
      'wm attributes .!toplevel -type dialog; message .!toplevel.!message -' +
      'text Text -aspect 400; pack configure .!toplevel.!message -expand 1 ' +
      '-fill both; frame .!toplevel.!frame; pack configure .!toplevel.!fram' +
      'e; bind .!toplevel <Return> {if {"[<cb> %# %b %f %h %k %s %t %w %x %' +
      'y %A %E %K %N %W %T %X %Y %D]" == "break"} break\n}; button .!toplev' +
      'el.!frame.!button -text Yes -command <cb>; .!toplevel.!frame.!button' +
      ' configure -relief ridge -borderwidth 8; pack configure .!toplevel.!' +
      'frame.!button -side left -fill both -expand 1; button .!toplevel.!fr' +
      'ame.!button2 -text No -command <cb>; pack configure .!toplevel.!fram' +
      'e.!button2 -side left -fill both -expand 1; wm protocol .!toplevel W' +
      'M_DELETE_WINDOW <cb>; wm transient .!toplevel .; wm withdraw .!tople' +
      'vel; winfo reqwidth .!toplevel; winfo reqheight .!toplevel; winfo vr' +
      'ootwidth .!toplevel; winfo vrootheight .!toplevel; winfo ismapped .;' +
      ' winfo rootx .; winfo width .; winfo rooty .; winfo height .; winfo ' +
      'vrootx .!toplevel; winfo vrooty .!toplevel; wm maxsize .!toplevel 12' +
      '80 1024; wm geometry .!toplevel +#; wm deiconify .!toplevel => None');
  R(Sd.Root);
  Step('sd.root', ' => .!toplevel');
  R(Root.After(100, @CloseSimple));
  Step('root.after(100, closesimple)', ' => after#');
  R(Sd.Go);
  Step('sd.go()',
    'tkwait visibility .!toplevel; grab set .!toplevel; destroy .!topleve' +
      'l.!message; destroy .!toplevel.!frame.!button; destroy .!toplevel.!f' +
      'rame.!button2; destroy .!toplevel.!frame; destroy .!toplevel => 1');
  Ts := TScrolledText.Create(Root, ['width', 10, 'height', 3]);
  Step('ts = ScrolledText(root, width=10, height=3)',
    'frame .!frame; scrollbar .!frame.!scrollbar; pack configure .!frame.' +
      '!scrollbar -side right -fill y; text .!frame.!scrolledtext -width 10' +
      ' -height 3 -yscrollcommand <cb>; pack configure .!frame.!scrolledtex' +
      't -side left -fill both -expand 1; .!frame.!scrollbar configure -com' +
      'mand <cb> => None');
  Ts.Pack(['fill', 'x']);
  Step('ts.pack(fill=''x'')', 'pack configure .!frame -fill x => None');
  R(Ts.PackInfo);
  Step('ts.pack_info()',
    'pack info .!frame => {in: ., anchor: center, expand: 0, fill: x, ipa' +
      'dx: 0, ipady: 0, padx: 0, pady: 0, side: top}');
  Ts.Insert('end', 'scrolled');
  Step('ts.insert(''end'', ''scrolled'')',
    '.!frame.!scrolledtext insert end scrolled => None');
  R(Ts.Get('1.0', 'end'));
  Step('ts.get(''1.0'', ''end'')',
    '.!frame.!scrolledtext get 1.0 end => scrolled\n');
  R(Ts.WinfoClass);
  Step('ts.winfo_class()', 'winfo class .!frame.!scrolledtext => Text');
  R(Ts.VBar);
  Step('ts.vbar', ' => .!frame.!scrollbar');
  Ts.PackForget;
  Step('ts.pack_forget()', 'pack forget .!frame => None');
end;

procedure TestTclValues;
begin
  Open('Tcl values');
  R(Root.Tk.Eval('expr 6*7'));
  Step('root.tk.eval(''expr 6*7'')', ' => 42');
  R(Root.Tk.Call(['expr', '6*7']));
  Step('root.tk.call(''expr'', ''6*7'')', ' => 42');
  R(Root.Tk.Call(['expr', '1.5*2']));
  Step('root.tk.call(''expr'', ''1.5*2'')', ' => 3.0');
  R(Root.Tk.Call(['expr', '2**70']));
  Step('root.tk.call(''expr'', ''2**70'')', ' => 1180591620717411303424');
  R(Root.Tk.Call(['expr', '-2**63']));
  Step('root.tk.call(''expr'', ''-2**63'')', ' => -9223372036854775808');
  R(Root.Tk.Call(['expr', '1 == 1']));
  Step('root.tk.call(''expr'', ''1 == 1'')', ' => 1');
  R(Root.Tk.Call(['list', 1, 'a b', 2.5, True, TkTuple(['x', TkTuple(['y',
    'z w'])])]));
  Step('root.tk.call(''list'', 1, ''a b'', 2.5, True, (''x'', (''y'', ''z w''))' +
    ')',
    ' => (1, a b, 2.5, 1, (x, (y, z w)))');
  R(Root.Tk.Call(['list', '', '{', 'a}b', '$x', '[y]', '"q"', '\']));
  Step('root.tk.call(''list'', '''', ''{'', ''a}b'', ''$x'', ''[y]'', ''"q"'', ' +
    '''\\'')',
    ' => ('''', {, a}b, $x, [y], "q", \\)');
  R(Root.Tk.Call(['set', 'uni', 'h'#$C3#$A9' '#$E2#$82#$AC]));
  Step('root.tk.call(''set'', ''uni'', ''h\u00e9 \u20ac'')',
    ' => h'#$C3#$A9' '#$E2#$82#$AC);
  R(Root.Tk.SplitList('a {b c} d\ e'));
  Step('root.tk.splitlist(''a {b c} d\\ e'')', ' => (a, b c, d e)');
  R(Root.Tk.SplitList(TkTuple([1, 'x'])));
  Step('root.tk.splitlist((1, ''x''))', ' => (1, x)');
  R(Root.Tk.GetBoolean('off'));
  Step('root.tk.getboolean(''off'')', ' => False');
  try
    R(Root.Tk.GetInt('no'));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.getint(''no'')',
    ' => !_tkinter.TclError: expected integer but got "no"');
  R(Root.Tk.GetDouble('1e2'));
  Step('root.tk.getdouble(''1e2'')', ' => 100.0');
  try
    R(Root.Tk.Call(['nosuchcommand', 1]));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.call(''nosuchcommand'', 1)',
    ' => !_tkinter.TclError: invalid command name "nosuchcommand"');
  try
    R(Root.Tk.Call(['error', 'my message']));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.call(''error'', ''my message'')',
    ' => !_tkinter.TclError: my message');
  R(Root.Tk.ExprString('1+2'));
  Step('root.tk.exprstring(''1+2'')', ' => 3');
  R(Root.Tk.ExprLong('7/2'));
  Step('root.tk.exprlong(''7/2'')', ' => 3');
  R(Root.Tk.ExprDouble('7/2.0'));
  Step('root.tk.exprdouble(''7/2.0'')', ' => 3.5');
  R(Root.Tk.ExprBoolean('3 > 2'));
  Step('root.tk.exprboolean(''3 > 2'')', ' => 1');
  Root.Tk.SetVar('arr', 'key', 'val');
  Step('root.tk.setvar(''arr'', ''key'', ''val'')', ' => None');
  R(Root.Tk.GetVar('arr(key)'));
  Step('root.tk.getvar(''arr(key)'')', ' => val');
  R(Root.Tk.GetVar('arr', 'key'));
  Step('root.tk.getvar(''arr'', ''key'')', ' => val');
  Root.Tk.UnsetVar('arr', 'key');
  Step('root.tk.unsetvar(''arr'', ''key'')', ' => None');
  try
    R(Root.Tk.GetVar('arr', 'key'));
  except
    on E: Exception do Err(E);
  end;
  Step('root.tk.getvar(''arr'', ''key'')',
    ' => !_tkinter.TclError: can''t read "arr(key)": no such element in ar' +
      'ray');
  R(TkJoin(TkTuple(['a b', 'c', '', '{', 1.5, TkTuple(['x', 'y z'])])));
  Step('tkinter._join((''a b'', ''c'', '''', ''{'', 1.5, (''x'', ''y z'')))',
    ' => {a b} c {} \\{ 1.5 {x {y z}}');
  R(TkStringify('a'#10'b'));
  Step('tkinter._stringify(''a\nb'')', ' => {a\nb}');
  R(TkStringify(TkTuple(['one'])));
  Step('tkinter._stringify((''one'',))', ' => one');
  R(TkStringify('{x'));
  Step('tkinter._stringify(''{x'')', ' => \\{x');
  R(TkStringify('"q r'));
  Step('tkinter._stringify(''"q r'')', ' => {"q r}');
  R(TkStringify('$a'));
  Step('tkinter._stringify(''$a'')', ' => $a');
  R(TkFlatten(TkTuple([1, TkTuple([2, TkNone, TkTuple([3, 'a'])]),
    TkTuple([4])])));
  Step('tkinter._flatten((1, (2, None, (3, ''a'')), [4]))',
    ' => (1, 2, 3, a, 4)');
  R(ParsePatchLevel('8.6.14').AsStr);
  Step('tkinter._parse_version(''8.6.14'')', ' => 8.6.14');
end;

const
  StepProcs: array[0..15] of TStepProc = (
    @TestCore, @TestBindings, @TestLayout, @TestVariables, @TestTracing,
      @TestNullCharacters, @TestClassesAsOptions, @TestSimpleWidgets,
      @TestEntrySpinboxListbox, @TestText, @TestCanvas,
      @TestMenuPanedwindowImages, @TestThemed,
      @TestNotebookPanedwindowTreeview, @TestFontsAndDialogs, @TestTclValues);
