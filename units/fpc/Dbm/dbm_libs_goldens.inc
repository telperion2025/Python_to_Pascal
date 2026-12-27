{ made by src/dbm_libs_goldens.py; do not edit }
const
  LIB_CASES: array[0..197, 0..1] of string = (
    ('missing gnu r;missing gnu c;missing ndbm r;missing ndbm c;missing ' +
    'any r;missing any c',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''no/such/gdb''' +
    '|_gdbm.error 2: [Errno 2] No such file or directory: ''no/such/gdb' +
    '''|_dbm.error 2: [Errno 2] No such file or directory: ''no/such/gd' +
    'b''|_dbm.error 2: [Errno 2] No such file or directory: ''no/such/g' +
    'db''|dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag ' +
    'to create a new db|_gdbm.error 2: [Errno 2] No such file or direct' +
    'ory: ''no/such/gdb'''),
    ('open gnu x;open gnu rx;open gnu;open gnu rwcnfsu;open ndbm x;open ' +
    'ndbm;open ndbm rw;open ndbm cf;files',
     '_gdbm.error 0: First flag must be one of ''r'', ''w'', ''c'' or ''' +
    'n''|_gdbm.error 0: Flag ''x'' is not supported.|_gdbm.error 0: Fir' +
    'st flag must be one of ''r'', ''w'', ''c'' or ''n''|_gdbm.error 0:' +
    ' Flag ''w'' is not supported.|_dbm.error 0: arg 2 to open should b' +
    'e ''r'', ''w'', ''c'', or ''n''|_dbm.error 0: arg 2 to open should' +
    ' be ''r'', ''w'', ''c'', or ''n''|_dbm|_dbm.error 0: arg 2 to open' +
    ' should be ''r'', ''w'', ''c'', or ''n''|gdb.db'),
    ('open gnu r;open gnu w;open ndbm r;open ndbm w;open any r;open any ' +
    'w;files;which',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|_gdbm.' +
    'error 2: [Errno 2] No such file or directory: ''gdb''|_dbm.error 2' +
    ': [Errno 2] No such file or directory: ''gdb''|_dbm.error 2: [Errn' +
    'o 2] No such file or directory: ''gdb''|dbm.error 0: db file doesn' +
    '''t exist; use ''c'' or ''n'' flag to create a new db|dbm.error 0:' +
    ' db file doesn''t exist; use ''c'' or ''n'' flag to create a new d' +
    'b||None'),
    ('open any c;which;files;set 61 62;open any r;get 61;set 61 63;del 6' +
    '1;del 62;default 61 64;default 62 64;reorganize;sync',
     '_gdbm|dbm.gnu|gdb|ok|_gdbm|x62|_gdbm.error 0: Reader can''t store|' +
    '_gdbm.error 0: Reader can''t delete|_gdbm.error 0: Reader can''t d' +
    'elete|x62|_gdbm.error 0: Reader can''t store|_gdbm.error 0: Reader' +
    ' can''t reorganize|ok'),
    ('open ndbm n;set 61 62;which;files;open any r;get 61;set 61 63;del ' +
    '61;del 62;default 61 64;default 62 64',
     '_dbm|ok|dbm.ndbm|gdb.db|_dbm|x62|_dbm.error 0: cannot add item to ' +
    'database|_dbm.error 0: cannot delete item from database|_dbm.error' +
    ' 0: cannot delete item from database|x62|_dbm.error 0: cannot add ' +
    'item to database'),
    ('open dumb n;set 61 62;which;files;open any w;get 61;keys',
     'dbm.dumb|ok|dbm.dumb|gdb.dat,gdb.dir|dbm.dumb|x62|x61'),
    ('open any n;set 61 62;first;next 61;next 62;first',
     '_gdbm|ok|x61|None|None|x61'),
    ('shelf c;shelf c;shelf w;shelf n;which;files',
     '1 1|2 1|3 1|1 1|dbm.gnu|gdb'),
    ('open ndbm c;close;shelf c;shelf c;which;files',
     '_dbm|ok|1 1|2 1|dbm.ndbm|gdb.db'),
    ('junk .db 6162636465;which;open any r;open any c;open ndbm r;files',
     'ok|None|dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' fl' +
    'ag to create a new db|_gdbm|_dbm.error 22: [Errno 22] Invalid argu' +
    'ment: ''gdb''|gdb,gdb.db'),
    ('junk .db ;which;open ndbm r;open ndbm c;files;which',
     'ok|None|_dbm.error 22: [Errno 22] Invalid argument: ''gdb''|_dbm|g' +
    'db.db|dbm.ndbm'),
    ('junk  6162636465;which;open any r;open gnu r;open gnu c;open gnu n' +
    ';which',
     'ok||dbm.error 0: db type could not be determined|_gdbm.error 0: Un' +
    'expected end of file|_gdbm.error 0: Unexpected end of file|_gdbm|d' +
    'bm.gnu'),
    ('junk  ;which;open any c;open gnu r;open gnu w;open gnu c;which',
     'ok||dbm.error 0: db type could not be determined|_gdbm.error 0: Em' +
    'pty database|_gdbm|_gdbm|dbm.gnu'),
    ('junk  ce9a5713;which;open any r;open gnu w',
     'ok|dbm.gnu|_gdbm.error 0: Unexpected end of file|_gdbm.error 0: Un' +
    'expected end of file'),
    ('junk .pag ;junk .dir ;which;open any r;open any n;which;files',
     'ok|ok|dbm.ndbm|_dbm.error 2: [Errno 2] No such file or directory: ' +
    '''gdb''|_gdbm|dbm.ndbm|gdb,gdb.dir,gdb.pag'),
    ('open gnu c;second gnu r;second gnu w;second gnu ru;open gnu r;seco' +
    'nd gnu r;second gnu w',
     '_gdbm|_gdbm.error 11: [Errno 11] Resource temporarily unavailable:' +
    ' ''gdb''|_gdbm.error 11: [Errno 11] Resource temporarily unavailab' +
    'le: ''gdb''|ok|_gdbm|ok|_gdbm.error 11: [Errno 11] Resource tempor' +
    'arily unavailable: ''gdb'''),
    ('open gnu n;set 61 62;set 62 63;len;del 61;len;bool;del 62;bool;len' +
    ';bool;first;keys',
     '_gdbm|ok|ok|2|ok|1|True|ok|False|0|False|None|'),
    ('open ndbm n;set 61 62;set 62 63;len;del 61;len;bool;del 62;bool;le' +
    'n;bool;keys',
     '_dbm|ok|ok|2|ok|1|True|ok|False|0|False|'),
    ('open gnu c;sync;has 62;getor 6b0a;len;del 62;next ;first;len;keys;' +
    'bool',
     '_gdbm|ok|False|None|0|KeyError x62|None|None|0||False'),
    ('open gnu c;getor 22;files;keys;set 6b0a 62ff00ffff*200;set 62 0a61' +
    'ff000a*6;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e 00;files;len;files;set  00620a0aff;default 6c6' +
    'f6e6765722d6b65792d37 ;which;get 61;open gnu r;del 6b0a;keys;keys;' +
    'len;keys;bool',
     '_gdbm|None|gdb||ok|ok|ok|gdb|3|gdb|ok|x|dbm.gnu|KeyError x61|_gdbm' +
    '|_gdbm.error 0: Reader can''t delete|x6c6f6e6765722d6b65792d37,x6b' +
    '0a,x62,x,L300:28af73996b9b4545b2102e4f1025222d|x6c6f6e6765722d6b65' +
    '792d37,x6b0a,x62,x,L300:28af73996b9b4545b2102e4f1025222d|5|x6c6f6e' +
    '6765722d6b65792d37,x6b0a,x62,x,L300:28af73996b9b4545b2102e4f102522' +
    '2d|True'),
    ('open gnu n;bool;del 636166c3a9;close;set 61 62;set 6b6579 62610a61' +
    'ff*6;set 6b6579 62ff0062ff*200;first;del 6b0a;default 6b6579 0062f' +
    'f6100*6;sync;next 62;getor ;set 5c 61;keys;has 6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 6c6f6e67' +
    '65722d6b65792d37 ff62ff6200*40;next ;len;keys;bool',
     '_gdbm|False|KeyError x636166c3a9|ok|_gdbm.error 0: GDBM object has' +
    ' already been closed|_gdbm.error 0: GDBM object has already been c' +
    'losed|_gdbm.error 0: GDBM object has already been closed|_gdbm.err' +
    'or 0: GDBM object has already been closed|_gdbm.error 0: GDBM obje' +
    'ct has already been closed|_gdbm.error 0: GDBM object has already ' +
    'been closed|_gdbm.error 0: GDBM object has already been closed|_gd' +
    'bm.error 0: GDBM object has already been closed|_gdbm.error 0: GDB' +
    'M object has already been closed|_gdbm.error 0: GDBM object has al' +
    'ready been closed|_gdbm.error 0: GDBM object has already been clos' +
    'ed|_gdbm.error 0: GDBM object has already been closed|_gdbm.error ' +
    '0: GDBM object has already been closed|_gdbm.error 0: GDBM object ' +
    'has already been closed|_gdbm.error 0: GDBM object has already bee' +
    'n closed|_gdbm.error 0: GDBM object has already been closed|_gdbm.' +
    'error 0: GDBM object has already been closed'),
    ('open gnu c;del 6c6f6e6765722d6b65792d37;set 6c6f6e6765722d6b65792d' +
    '37 00;default 636166c3a9 616162ff62*200;set 6b0a ;del 712778;del 7' +
    '12778;open gnu c;next 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 62 ff0a0a610a*6;set 636166c3a9 ff' +
    '000a0a00;getor 5c;has 6c6f6e6765722d6b65792d37;default 22 00620062' +
    '00*200;set 22 00ffff610a*6;len;keys;bool',
     '_gdbm|KeyError x6c6f6e6765722d6b65792d37|ok|L1000:aacd217a847e8d37' +
    '8506b6245919ff9d|ok|KeyError x712778|KeyError x712778|_gdbm|None|o' +
    'k|ok|None|True|L1000:36724a237d62707a9779dac03c827daf|ok|5|x6c6f6e' +
    '6765722d6b65792d37,x6b0a,x22,x62,x636166c3a9|True'),
    ('open gnu r;reorganize;set 62 00;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 620a626200;set 6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e f' +
    'fff610aff;set 712778 ffff0affff*1000;set 22 ff62610aff*1000;getor ' +
    'ff00;which;del 636166c3a9;set 6b6579 ;files;sync;getor 62;files;ge' +
    'tor 712778;has 636166c3a9;set 6c6f6e6765722d6b65792d37 626162ff61*' +
    '40;del 6b0a;set 712778 0a;len;set 6b0a 6262626100*1000;has 6b0a;le' +
    'n;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|None|noopen|noopen||noo' +
    'pen|noopen||noopen|noopen|noopen|noopen|noopen|noopen|noopen|noope' +
    'n|noopen|noopen|noopen'),
    ('open gnu c;del ff00;next 712778;first;set 61 0a0a0a620a*1000;del 6' +
    'b0a;set 62 0a61006161*6;set 22 0a000a6200*6;files;len;keys;bool',
     '_gdbm|KeyError xff00|None|None|ok|KeyError x6b0a|ok|ok|gdb|3|x61,x' +
    '22,x62|True'),
    ('open gnu r;has 636166c3a9;set  61;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 00;next 6c6f6e6765722' +
    'd6b65792d37;has ;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|noopen'),
    ('open gnu n;set 6b6579 0a;get 22;reorganize;set 22 0a;which;which;k' +
    'eys;next 5c;sync;default 22 0061ff6262*6;len;len;keys;bool',
     '_gdbm|ok|KeyError x22|ok|ok|dbm.gnu|dbm.gnu|x22,x6b6579|None|ok|x0' +
    'a|2|2|x22,x6b6579|True'),
    ('open gnu c;next 62;getor 61;set 6b0a 0061610a61*200;set  626200000' +
    'a*1000;set 6b6579 61ff610a00*6;del 22;set ff00 00ff620a62*40;set 6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e ;which;next ff00;sync;files;has 5c;set 6b6579 6161ff62ff*200' +
    ';which;getor 6c6f6e6765722d6b65792d37;which;set  0a;del 6b0a;set 5' +
    'c 6161ff6100;sync;len;keys;bool',
     '_gdbm|None|None|ok|ok|ok|KeyError x22|ok|ok|dbm.gnu|x|ok|gdb|False' +
    '|ok|dbm.gnu|None|dbm.gnu|ok|ok|ok|ok|5|xff00,x,x6b6579,x5c,L300:28' +
    'af73996b9b4545b2102e4f1025222d|True'),
    ('open gnu n;sync;first;del 712778;del 22;set 62 0a;files;files;geto' +
    'r 712778;del 6b0a;set 61 ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 000a620061*1000;set ff00 6162' +
    '62000a*40;next 712778;len;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;next 6b6579;set 61 ;default' +
    ' 6b6579 ;set 6c6f6e6765722d6b65792d37 61000062ff*1000;first;first;' +
    'len;keys;bool',
     '_gdbm|ok|None|KeyError x712778|KeyError x22|ok|gdb|gdb|None|KeyErr' +
    'or x6b0a|ok|ok|ok|None|4|L5000:edd9678a261d2c9ec5fcedfb6963b266|No' +
    'ne|ok|x|ok|x6c6f6e6765722d6b65792d37|x6c6f6e6765722d6b65792d37|6|x' +
    '6c6f6e6765722d6b65792d37,x61,xff00,x62,x6b6579,L300:28af73996b9b45' +
    '45b2102e4f1025222d|True'),
    ('open gnu r;len;reorganize;first;has 22;has 5c;default 5c 0a620a0a6' +
    '1*1000;set 22 0a0a0a00ff*1000;set 5c ;del ;bool;len;sync;set 6b657' +
    '9 62ffff6262*6;set 636166c3a9 0a;set 6b6579 6162620062*200;set ff0' +
    '0 0a0061ff62*6;next 712778;files;getor ;next 61;next 636166c3a9;wh' +
    'ich;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|no' +
    'open|noopen|noopen|noopen|noopen|noopen|noopen||noopen|noopen|noop' +
    'en|None|noopen|noopen|noopen'),
    ('open gnu c;which;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e 00ff000a62;sync;del 712778;del 6b0a;ha' +
    's 6b0a;get 712778;get 6b0a;sync;set 61 62;del 636166c3a9;default 5' +
    'c ff0a626162*1000;len;keys;bool',
     '_gdbm|dbm.gnu|ok|ok|KeyError x712778|KeyError x6b0a|False|KeyError' +
    ' x712778|KeyError x6b0a|ok|ok|KeyError x636166c3a9|L5000:c9d502a35' +
    '27fe2a8d4ef96f5497942fb|3|x61,x5c,L300:28af73996b9b4545b2102e4f102' +
    '5222d|True'),
    ('open gnu r;set 61 0a00000a62*40;open gnu rf;which;reorganize;which' +
    ';which;open gnu r;reorganize;set 61 0a00620061*40;has 712778;next ' +
    '712778;which;sync;len;get 6c6f6e6765722d6b65792d37;set 636166c3a9 ' +
    '0aff0a00ff*40;files;next 61;keys;set ff00 0061ff000a*6;bool;get 62' +
    ';getor 62;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|None|' +
    'noopen|None|None|_gdbm.error 2: [Errno 2] No such file or director' +
    'y: ''gdb''|noopen|noopen|noopen|noopen|None|noopen|noopen|noopen|n' +
    'oopen||noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noo' +
    'pen'),
    ('open gnu n;files;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e;default 6b6579 6200ff61ff*40;next 7127' +
    '78;files;close;close;len;get 62;first;set 5c ;set  00006162ff*6;bo' +
    'ol;has ff00;bool;set 636166c3a9 61ffff000a*40;getor 22;keys;has ;s' +
    'et 712778 6262626262*1000;getor 6b6579;len;keys;bool',
     '_gdbm|gdb|KeyError L300:28af73996b9b4545b2102e4f1025222d|L200:1e90' +
    '6830c07cb1c9dd373b443fbc8fff|None|gdb|ok|ok|_gdbm.error 0: GDBM ob' +
    'ject has already been closed|_gdbm.error 0: GDBM object has alread' +
    'y been closed|_gdbm.error 0: GDBM object has already been closed|_' +
    'gdbm.error 0: GDBM object has already been closed|_gdbm.error 0: G' +
    'DBM object has already been closed|_gdbm.error 0: GDBM object has ' +
    'already been closed|_gdbm.error 0: GDBM object has already been cl' +
    'osed|_gdbm.error 0: GDBM object has already been closed|_gdbm.erro' +
    'r 0: GDBM object has already been closed|_gdbm.error 0: GDBM objec' +
    't has already been closed|_gdbm.error 0: GDBM object has already b' +
    'een closed|_gdbm.error 0: GDBM object has already been closed|_gdb' +
    'm.error 0: GDBM object has already been closed|_gdbm.error 0: GDBM' +
    ' object has already been closed|_gdbm.error 0: GDBM object has alr' +
    'eady been closed|_gdbm.error 0: GDBM object has already been close' +
    'd|_gdbm.error 0: GDBM object has already been closed'),
    ('open gnu n;sync;reorganize;del 61;get 712778;next ;next 6b0a;len;s' +
    'et 712778 ff0061620a*40;first;has 22;len;keys;bool',
     '_gdbm|ok|ok|KeyError x61|KeyError x712778|None|None|0|ok|x712778|F' +
    'alse|1|x712778|True'),
    ('open gnu r;del ;len;sync;files;open gnu cs;set 62 ff00ff0a61*200;f' +
    'iles;next 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e;next 5c;open gnu w;del 22;len;set 712778 ;next ;r' +
    'eorganize;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen||_gdbm|ok|gdb|None|None|_gdbm|KeyError x22|1|ok|Non' +
    'e|ok|2|x62,x712778|True'),
    ('open gnu r;del 712778;files;first;get 61;first;set 712778 61;del 2' +
    '2;which;next 6b6579;has 62;which;len;has ;del 6b0a;next 712778;nex' +
    't 61;has 61;reorganize;reorganize;has 22;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '||noopen|noopen|noopen|noopen|noopen|None|noopen|noopen|None|noope' +
    'n|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|n' +
    'oopen|noopen'),
    ('open gnu n;set 6b0a 006262610a*6;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 61ff626262*200;set 636' +
    '166c3a9 ff6162ff0a*1000;set 22 0a0000ff0a*1000;del 712778;set 7127' +
    '78 0a61000a62*200;which;len;keys;bool',
     '_gdbm|ok|ok|ok|ok|KeyError x712778|ok|dbm.gnu|5|x6b0a,x22,x712778,' +
    'x636166c3a9,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open gnu c;sync;open gnu n;set 22 620a61ff61*200;files;next ;files' +
    ';set 61 00;set 6b6579 ;len;default 6c6f6e6765722d6b65792d37 ;which' +
    ';del 5c;len;keys;bool',
     '_gdbm|ok|_gdbm|ok|gdb|None|gdb|ok|ok|3|x|dbm.gnu|KeyError x5c|4|x6' +
    'c6f6e6765722d6b65792d37,x61,x22,x6b6579|True'),
    ('open gnu n;set 62 6100006161;has 6b6579;set 636166c3a9 ff62626200;' +
    'first;set 712778 6261ff0a00*1000;next 636166c3a9;keys;has 712778;l' +
    'en;set 22 0000616200*6;set 6b6579 0062ff6162*40;set 62 61006100ff*' +
    '200;keys;set 712778 ff;get ;del 636166c3a9;files;sync;reorganize;l' +
    'en;keys;bool',
     '_gdbm|ok|False|ok|x62|ok|None|x62,x712778,x636166c3a9|True|3|ok|ok' +
    '|ok|x22,x62,x712778,x6b6579,x636166c3a9|ok|KeyError x|ok|gdb|ok|ok' +
    '|4|x22,x62,x712778,x6b6579|True'),
    ('open gnu n;del 62;sync;set 22 62610a610a;bool;files;get 636166c3a9' +
    ';reorganize;get 636166c3a9;set 5c 62;has 6b0a;set  62ffff6162*200;' +
    'set 6c6f6e6765722d6b65792d37 6161006161;sync;next ;set 6b6579 ffff' +
    'ff6261;set ff00 ;set 62 6100ff0061*40;default  6261ff0aff;default ' +
    '61 0062616261;del 5c;set  0a62ff6100*200;files;keys;bool;len;keys;' +
    'bool',
     '_gdbm|KeyError x62|ok|ok|True|gdb|KeyError x636166c3a9|ok|KeyError' +
    ' x636166c3a9|ok|False|ok|ok|ok|x5c|ok|ok|ok|L1000:644ce3490526a997' +
    '5aa8bfaa584a3649|x0062616261|ok|ok|gdb|x6c6f6e6765722d6b65792d37,x' +
    '61,xff00,x22,x62,x,x6b6579|True|7|x6c6f6e6765722d6b65792d37,x61,xf' +
    'f00,x22,x62,x,x6b6579|True'),
    ('open gnu n;get 636166c3a9;set 61 610a0a0062*1000;set ff00 ;del ff0' +
    '0;set 636166c3a9 ff62620062*200;set 712778 ff62626162*200;del 5c;s' +
    'et 6b6579 ;len;keys;bool',
     '_gdbm|KeyError x636166c3a9|ok|ok|ok|ok|ok|KeyError x5c|ok|4|x61,x7' +
    '12778,x6b6579,x636166c3a9|True'),
    ('open gnu r;has 6b6579;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;close;close;sync;open gnu cfu;set' +
    ' 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e 00620a610a*6;set  ;set 61 620affff00*200;del 6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;next ;' +
    'has 712778;set 5c ff6161610a*1000;next ff00;open gnu rf;del 6c6f6e' +
    '6765722d6b65792d37;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|_gdbm|ok|ok|ok|ok|None|False|ok|None|' +
    '_gdbm|_gdbm.error 0: Reader can''t delete|3|x61,x,x5c|True'),
    ('open gnu c;set 6b0a 62610a6200*200;set 6c6f6e6765722d6b65792d37 ff' +
    '61616161*1000;open gnu n;sync;bool;next 712778;default 636166c3a9 ' +
    'ff610a0aff*6;open gnu cs;set 6b6579 0a;bool;files;reorganize;getor' +
    ' 62;len;sync;first;first;which;del 6b0a;open gnu cs;has 62;has 62;' +
    'set 712778 ;which;len;keys;bool',
     '_gdbm|ok|ok|_gdbm|ok|False|None|xff610a0affff610a0affff610a0affff6' +
    '10a0affff610a0affff610a0aff|_gdbm|ok|True|gdb|ok|None|2|ok|x6b6579' +
    '|x6b6579|dbm.gnu|KeyError x6b0a|_gdbm|False|False|ok|dbm.gnu|3|x6b' +
    '6579,x712778,x636166c3a9|True'),
    ('open gnu r;bool;sync;which;set 636166c3a9 00;del 6c6f6e6765722d6b6' +
    '5792d37;has 636166c3a9;get 6b0a;first;del ff00;del ff00;len;keys;b' +
    'ool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|None|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noop' +
    'en|noopen|noopen'),
    ('open gnu r;set 5c 0a000a0062*200;get 6b6579;first;open gnu cfu;set' +
    ' 5c 000a616162;first;set 636166c3a9 62;default 712778 6262ff0062*4' +
    '0;get 62;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e;has 712778;len;first;first;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|_gdbm|ok|x5c|ok|L200:d9764050e14603e970847234895c35' +
    '3b|KeyError x62|KeyError L300:28af73996b9b4545b2102e4f1025222d|Tru' +
    'e|3|x712778|x712778|3|x712778,x5c,x636166c3a9|True'),
    ('open gnu n;which;next 5c;sync;del ;set 712778 0a62000000*40;set 62' +
    ' 6200ff0061*6;next 6b0a;bool;get 712778;which;set 712778 ;reorgani' +
    'ze;set 712778 0a0a6162ff;getor 6b0a;which;next 636166c3a9;set 62 6' +
    '20aff0aff;len;next 22;len;keys;bool',
     '_gdbm|dbm.gnu|None|ok|KeyError x|ok|ok|None|True|L200:6a6d6d47bbfb' +
    '1d4554a57a6ed4caf352|dbm.gnu|ok|ok|ok|None|dbm.gnu|None|ok|2|None|' +
    '2|x62,x712778|True'),
    ('open gnu n;get 62;first;next 636166c3a9;len;keys;keys;set 61 ff616' +
    '2000a*40;set 6b0a 006161ff62*6;files;getor 61;bool;set ff00 620062' +
    'ff61*6;default  ;len;bool;set ff00 0000000a00*200;get 6c6f6e676572' +
    '2d6b65792d37;next 62;has 6b6579;keys;bool;reorganize;first;has 62;' +
    'set 5c ff000a0a00*1000;len;keys;bool',
     '_gdbm|KeyError x62|None|None|0|||ok|ok|gdb|L200:788b08b48e5e5b51bb' +
    '25d997a80972ce|True|ok|x|4|True|ok|KeyError x6c6f6e6765722d6b65792' +
    'd37|None|False|x6b0a,x61,xff00,x|True|ok|x6b0a|False|ok|5|x6b0a,x6' +
    '1,xff00,x,x5c|True'),
    ('open gnu c;default 22 ;set 61 00;has 22;len;set 6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 000aff620a*' +
    '1000;first;keys;close;has 61;set 5c 6162620a61*1000;files;next ff0' +
    '0;get 6b0a;set 5c ff61610aff*6;set 6b0a 00ff0aff00;len;set 5c 0a;s' +
    'et 6c6f6e6765722d6b65792d37 ;set 6c6f6e6765722d6b65792d37 0061610a' +
    '62*200;del 6b0a;len;reorganize;set  61620a0aff;get 6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;len;keys' +
    ';bool',
     '_gdbm|x|ok|True|2|ok|x61|x61,x22,L300:28af73996b9b4545b2102e4f1025' +
    '222d|ok|_gdbm.error 0: GDBM object has already been closed|_gdbm.e' +
    'rror 0: GDBM object has already been closed|gdb|_gdbm.error 0: GDB' +
    'M object has already been closed|_gdbm.error 0: GDBM object has al' +
    'ready been closed|_gdbm.error 0: GDBM object has already been clos' +
    'ed|_gdbm.error 0: GDBM object has already been closed|_gdbm.error ' +
    '0: GDBM object has already been closed|_gdbm.error 0: GDBM object ' +
    'has already been closed|_gdbm.error 0: GDBM object has already bee' +
    'n closed|_gdbm.error 0: GDBM object has already been closed|_gdbm.' +
    'error 0: GDBM object has already been closed|_gdbm.error 0: GDBM o' +
    'bject has already been closed|_gdbm.error 0: GDBM object has alrea' +
    'dy been closed|_gdbm.error 0: GDBM object has already been closed|' +
    '_gdbm.error 0: GDBM object has already been closed|_gdbm.error 0: ' +
    'GDBM object has already been closed|_gdbm.error 0: GDBM object has' +
    ' already been closed|_gdbm.error 0: GDBM object has already been c' +
    'losed'),
    ('open gnu c;set 61 ff620aff62*40;which;reorganize;reorganize;sync;n' +
    'ext ;next 22;len;keys;bool',
     '_gdbm|ok|dbm.gnu|ok|ok|ok|None|None|1|x61|True'),
    ('open gnu c;getor 6b0a;del ;files;first;reorganize;getor 61;reorgan' +
    'ize;set  0a61610000*40;bool;keys;set 6b6579 ;keys;set 6c6f6e676572' +
    '2d6b65792d37 62610aff0a;sync;open gnu nu;set ff00 61ff626200;set 6' +
    'b6579 62000a6162*6;set 6b0a 0a626100ff*6;set 6c6f6e6765722d6b65792' +
    'd37 ;getor 6b6579;bool;len;keys;bool',
     '_gdbm|None|KeyError x|gdb|None|ok|None|ok|ok|True|x|ok|x,x6b6579|o' +
    'k|ok|_gdbm|ok|ok|ok|ok|x62000a616262000a616262000a616262000a616262' +
    '000a616262000a6162|True|4|x6c6f6e6765722d6b65792d37,x6b0a,xff00,x6' +
    'b6579|True'),
    ('open gnu r;first;next 62;getor 6c6f6e6765722d6b65792d37;bool;reorg' +
    'anize;del 636166c3a9;set 6b0a ff61ff0000*200;open gnu wsu;default ' +
    '22 00ff620a61*40;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e;reorganize;set ff00 ff62ff0a00*6;len;k' +
    'eys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|_gdbm.error 2: [Errno 2' +
    '] No such file or directory: ''gdb''|noopen|noopen|noopen|noopen|n' +
    'oopen|noopen|noopen'),
    ('open gnu c;del ;files;first;sync;which;files;first;sync;len;keys;b' +
    'ool',
     '_gdbm|KeyError x|gdb|None|ok|dbm.gnu|gdb|None|ok|0||False'),
    ('open gnu c;keys;del 61;next 6b0a;get 6c6f6e6765722d6b65792d37;keys' +
    ';set 61 ;len;bool;has 62;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;next 61;len;del 636166c3a9;del' +
    ' 61;which;set 636166c3a9 ff00ff0a0a*200;next 22;len;keys;bool',
     '_gdbm||KeyError x61|None|KeyError x6c6f6e6765722d6b65792d37||ok|1|' +
    'True|False|KeyError L300:28af73996b9b4545b2102e4f1025222d|None|1|K' +
    'eyError x636166c3a9|ok|dbm.gnu|ok|None|1|x636166c3a9|True'),
    ('open gnu n;files;first;first;set 61 0062620000*1000;bool;set 5c 62' +
    ';first;default 6c6f6e6765722d6b65792d37 620a0062ff;next 6c6f6e6765' +
    '722d6b65792d37;get ;del 6b0a;bool;files;get 5c;reorganize;set 22 0' +
    '00aff620a*40;bool;set ff00 61;bool;next 61;len;keys;bool',
     '_gdbm|gdb|None|None|ok|True|ok|x61|x620a0062ff|x61|KeyError x|KeyE' +
    'rror x6b0a|True|gdb|x62|ok|ok|True|ok|True|xff00|5|x6c6f6e6765722d' +
    '6b65792d37,x61,xff00,x22,x5c|True'),
    ('open gnu n;set 62 0aff000062*6;set 62 00ff61ff61;del 712778;getor ' +
    '61;open gnu r;set 61 6262610aff*1000;bool;len;files;getor 6c6f6e67' +
    '65722d6b65792d37;get 22;len;keys;bool',
     '_gdbm|ok|ok|KeyError x712778|None|_gdbm|_gdbm.error 0: Reader can''' +
    't store|True|1|gdb|None|KeyError x22|1|x62|True'),
    ('open gnu r;get 62;getor 636166c3a9;open gnu cs;len;next 636166c3a9' +
    ';len;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e;which;reorganize;getor ff00;bool;set 6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0a0a' +
    '0a000a;keys;next 6c6f6e6765722d6b65792d37;set ff00 61;set 5c 61ff6' +
    '2ff00*6;len;next 61;default 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 610a6162ff*1000;which;len;keys;' +
    'bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|_gdbm|0|None|0|None|dbm.gnu|ok|None|False|ok|L300:28af7399' +
    '6b9b4545b2102e4f1025222d|None|ok|ok|3|None|x0a0a0a000a|dbm.gnu|3|x' +
    'ff00,x5c,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open gnu c;len;get 62;set 62 000a616262*200;set 6b6579 ;getor 5c;l' +
    'en;set 61 61;which;sync;set 62 ff0a0affff*1000;first;set 62 0a610a' +
    '6161*6;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e;len;del 636166c3a9;set 6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 00620a6' +
    '10a;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e ff0aff61ff*40;set 6c6f6e6765722d6b65792d37 ff;first' +
    ';del 22;next 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e;len;len;keys;bool',
     '_gdbm|0|KeyError x62|ok|ok|None|2|ok|dbm.gnu|ok|ok|x61|ok|False|Ke' +
    'yError L300:28af73996b9b4545b2102e4f1025222d|3|KeyError x636166c3a' +
    '9|ok|ok|ok|x6c6f6e6765722d6b65792d37|KeyError x22|None|5|5|x6c6f6e' +
    '6765722d6b65792d37,x61,x62,x6b6579,L300:28af73996b9b4545b2102e4f10' +
    '25222d|True'),
    ('open gnu n;set 636166c3a9 0aff0a6200*6;set 5c 61;next 61;next 6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e;sync;get 6b6579;first;next 61;files;open gnu nu;next 712778;del' +
    ' 5c;set 5c 6261ff0a0a*6;first;set 5c 62;set ff00 6161620000*1000;s' +
    'et 61 ;bool;len;bool;sync;len;keys;bool',
     '_gdbm|ok|ok|None|None|ok|KeyError x6b6579|x5c|None|gdb|_gdbm|None|' +
    'KeyError x5c|ok|x5c|ok|ok|ok|True|3|True|ok|3|x61,xff00,x5c|True'),
    ('open gnu n;next 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e;del 6c6f6e6765722d6b65792d37;set 6b6579 00f' +
    'f0a000a*1000;reorganize;keys;del 6c6f6e6765722d6b65792d37;len;file' +
    's;set 62 0a0a626200*6;has 6b0a;set 6b0a ;set 636166c3a9 ;set 63616' +
    '6c3a9 0061616262;bool;len;keys;bool',
     '_gdbm|None|KeyError x6c6f6e6765722d6b65792d37|ok|ok|x6b6579|KeyErr' +
    'or x6c6f6e6765722d6b65792d37|1|gdb|ok|False|ok|ok|ok|True|4|x6b0a,' +
    'x62,x6b6579,x636166c3a9|True'),
    ('open gnu r;getor 6b0a;get 5c;sync;del 6b6579;files;reorganize;has ' +
    'ff00;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen||noopen|noopen|noopen|noopen|noopen'),
    ('open gnu c;which;first;keys;del 6b6579;set 5c 6161620061*6;next 6b' +
    '0a;getor 5c;keys;set 712778 6261616200*200;bool;getor 5c;set 6b0a ' +
    '00620affff*40;set  ;del ff00;open gnu n;set 6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ;del 62;set 5c ' +
    '6262ff0062*40;reorganize;next 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;next ff00;len;keys;bool',
     '_gdbm|dbm.gnu|None||KeyError x6b6579|ok|None|x61616200616161620061' +
    '6161620061616162006161616200616161620061|x5c|ok|True|x616162006161' +
    '616200616161620061616162006161616200616161620061|ok|ok|KeyError xf' +
    'f00|_gdbm|ok|KeyError x62|ok|ok|None|None|2|x5c,L300:28af73996b9b4' +
    '545b2102e4f1025222d|True'),
    ('open gnu n;files;getor 5c;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;del 6b0a;del 6c6f6e6765722d6b' +
    '65792d37;set 5c ff0a616261*200;next 6b6579;set 636166c3a9 00;bool;' +
    'files;next 22;sync;sync;files;default 6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0a61006162*6;keys;syn' +
    'c;has 6b6579;bool;set  61616261ff*200;first;len;keys;bool',
     '_gdbm|gdb|None|False|KeyError x6b0a|KeyError x6c6f6e6765722d6b6579' +
    '2d37|ok|None|ok|True|gdb|None|ok|ok|gdb|x0a610061620a610061620a610' +
    '061620a610061620a610061620a61006162|x5c,x636166c3a9,L300:28af73996' +
    'b9b4545b2102e4f1025222d|ok|False|True|ok|x|4|x,x5c,x636166c3a9,L30' +
    '0:28af73996b9b4545b2102e4f1025222d|True'),
    ('open gnu r;del 22;bool;open gnu rf;getor ff00;del 636166c3a9;keys;' +
    'len;has ff00;bool;set  ;getor 712778;keys;sync;which;has ;reorgani' +
    'ze;default 62 ff006261ff*40;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|no' +
    'open|None|noopen|noopen|noopen|noopen|noopen|noopen'),
    ('open gnu n;default 636166c3a9 61ff620062*1000;first;next 61;bool;o' +
    'pen gnu w;next 61;reorganize;has 5c;has 62;files;set 712778 ff;set' +
    ' 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e 0a61ff6200*200;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 000a610062*200;len;keys;bool',
     '_gdbm|L5000:60f104f16485a7548fb63948f1c222b4|x636166c3a9|None|True' +
    '|_gdbm|None|ok|False|False|gdb|ok|ok|ok|3|x712778,x636166c3a9,L300' +
    ':28af73996b9b4545b2102e4f1025222d|True'),
    ('open gnu r;reorganize;default 22 6100616262*6;has 6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 6c6f6' +
    'e6765722d6b65792d37 0a000aff62*1000;open gnu r;getor 712778;del 71' +
    '2778;set  ff6161620a;has 61;set 712778 6262000061*1000;default 5c ' +
    '61620a0062;set 62 62ff00000a*200;set 6b0a 0a00006161*200;getor 6b0' +
    'a;set 636166c3a9 ff;files;get 22;first;reorganize;has 6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;next ' +
    '22;files;set 6b6579 0a610a000a;keys;files;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|_gdbm.error 2: [Errno 2] No such file or dir' +
    'ectory: ''gdb''|noopen|noopen|noopen|noopen|noopen|noopen|noopen|n' +
    'oopen|noopen|noopen||noopen|noopen|noopen|noopen|noopen||noopen|no' +
    'open||noopen|noopen|noopen'),
    ('open gnu c;getor 61;del ;getor 61;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;open gnu nu;len;getor' +
    ' 22;set  ;first;get 22;len;next ;getor 22;set 5c 000a0a0aff*200;bo' +
    'ol;len;has 62;del 712778;sync;which;files;len;keys;bool',
     '_gdbm|None|KeyError x|None|KeyError L300:28af73996b9b4545b2102e4f1' +
    '025222d|_gdbm|0|None|ok|x|KeyError x22|1|None|None|ok|True|2|False' +
    '|KeyError x712778|ok|dbm.gnu|gdb|2|x,x5c|True'),
    ('open gnu n;del 6b6579;set 636166c3a9 61;which;reorganize;set 6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e 61;next 712778;set 61 ffff61ff0a*1000;bool;len;keys;bool',
     '_gdbm|KeyError x6b6579|ok|dbm.gnu|ok|ok|None|ok|True|3|x61,x636166' +
    'c3a9,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open gnu n;set 6b0a 62;bool;which;next 22;has ff00;set 5c ;next 6c' +
    '6f6e6765722d6b65792d37;has 636166c3a9;files;set 22 ;has 712778;nex' +
    't 712778;len;default ff00 62ff0a6100*1000;set 712778 62;first;set ' +
    '6b0a 006200000a*6;bool;set ff00 ;files;len;keys;bool',
     '_gdbm|ok|True|dbm.gnu|None|False|ok|None|False|gdb|ok|False|None|3' +
    '|L5000:5b6de37547c8046fe80d9f87c795e8c1|ok|x6b0a|ok|True|ok|gdb|5|' +
    'x6b0a,xff00,x22,x712778,x5c|True'),
    ('open gnu c;del 636166c3a9;open gnu wsu;set 712778 61;set 6c6f6e676' +
    '5722d6b65792d37 0061610a0a*1000;open gnu c;del ff00;next ;set 62 6' +
    '162ff6162*6;sync;len;keys;bool',
     '_gdbm|KeyError x636166c3a9|_gdbm|ok|ok|_gdbm|KeyError xff00|None|o' +
    'k|ok|3|x6c6f6e6765722d6b65792d37,x62,x712778|True'),
    ('open gnu c;set 6b6579 0aff610a61;next 6b0a;get 712778;set ff00 00;' +
    'reorganize;reorganize;set 6c6f6e6765722d6b65792d37 ;del 22;sync;ne' +
    'xt 6b0a;default 712778 000a620000*40;set 5c ffff610a00*1000;set 63' +
    '6166c3a9 0061000000*6;bool;del ff00;default 5c 0062610000;files;de' +
    'l 61;open gnu r;del 5c;default 6b0a 00;next 636166c3a9;first;len;s' +
    'et 712778 0a610a0062;len;keys;bool',
     '_gdbm|ok|None|KeyError x712778|ok|ok|ok|ok|KeyError x22|ok|None|L2' +
    '00:758745be9bbe9825b3343a9f0dd489b0|ok|ok|True|ok|L5000:37a49af1f1' +
    '752b69db2023fb8ea34fac|gdb|KeyError x61|_gdbm|_gdbm.error 0: Reade' +
    'r can''t delete|_gdbm.error 0: Reader can''t store|None|x6c6f6e676' +
    '5722d6b65792d37|5|_gdbm.error 0: Reader can''t store|5|x6c6f6e6765' +
    '722d6b65792d37,x6b6579,x712778,x5c,x636166c3a9|True'),
    ('open gnu c;set  0061ff61ff*40;first;keys;set ff00 62;which;set 6b0' +
    'a ;sync;len;keys;bool',
     '_gdbm|ok|x|x|ok|dbm.gnu|ok|ok|3|x6b0a,xff00,x|True'),
    ('open gnu n;del 6b6579;keys;has 6b6579;set 712778 ;keys;has 6b0a;bo' +
    'ol;set 62 620a0a00ff*40;len;keys;bool',
     '_gdbm|KeyError x6b6579||False|ok|x712778|False|True|ok|2|x62,x7127' +
    '78|True'),
    ('open gnu c;set 6b6579 610aff0a00*1000;del 22;first;del 61;files;fi' +
    'les;del 712778;getor 22;set ff00 6162000062*1000;len;keys;bool',
     '_gdbm|ok|KeyError x22|x6b6579|KeyError x61|gdb|gdb|KeyError x71277' +
    '8|None|ok|2|xff00,x6b6579|True'),
    ('open gnu r;len;next ff00;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0062ff0a62*6;set 6b0a 62620a62' +
    '00*40;reorganize;len;getor 6b6579;get 62;open gnu c;which;del 62;s' +
    'et 6b6579 ;set  0a;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|noopen|_gdbm|dbm.gnu|Ke' +
    'yError x62|ok|ok|2|x,x6b6579|True'),
    ('open gnu r;set 22 00ff00610a*1000;set 712778 ;set 636166c3a9 00fff' +
    'fff62;set  620000610a*40;set 6b0a 6162ff0a00*1000;set 61 ;next 712' +
    '778;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e;len;get 61;set 61 0a0aff00ff*1000;getor 6b0a;next' +
    ' 5c;set 22 ff0a0a6161*200;open gnu r;first;open gnu cs;files;len;k' +
    'eys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|no' +
    'open|noopen|noopen|noopen|_gdbm.error 2: [Errno 2] No such file or' +
    ' directory: ''gdb''|noopen|_gdbm|gdb|0||False'),
    ('open gnu c;files;keys;next 6c6f6e6765722d6b65792d37;close;len;next' +
    ' 61;set  ff61616200*40;next 6b6579;sync;default 6b0a ;get 6b0a;fil' +
    'es;get 62;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e ff0a61ff61;keys;reorganize;set ff00 0aff00620' +
    'a;set 6b0a 610a6161ff*1000;set 62 61620aff62*6;sync;len;which;set ' +
    '6b0a 610aff620a;open gnu w;set 62 ff000a0000*200;del 712778;len;ke' +
    'ys;bool',
     '_gdbm|gdb||None|ok|_gdbm.error 0: GDBM object has already been clo' +
    'sed|_gdbm.error 0: GDBM object has already been closed|_gdbm.error' +
    ' 0: GDBM object has already been closed|_gdbm.error 0: GDBM object' +
    ' has already been closed|_gdbm.error 0: GDBM object has already be' +
    'en closed|_gdbm.error 0: GDBM object has already been closed|_gdbm' +
    '.error 0: GDBM object has already been closed|gdb|_gdbm.error 0: G' +
    'DBM object has already been closed|_gdbm.error 0: GDBM object has ' +
    'already been closed|_gdbm.error 0: GDBM object has already been cl' +
    'osed|_gdbm.error 0: GDBM object has already been closed|_gdbm.erro' +
    'r 0: GDBM object has already been closed|_gdbm.error 0: GDBM objec' +
    't has already been closed|_gdbm.error 0: GDBM object has already b' +
    'een closed|_gdbm.error 0: GDBM object has already been closed|_gdb' +
    'm.error 0: GDBM object has already been closed|dbm.gnu|_gdbm.error' +
    ' 0: GDBM object has already been closed|_gdbm|ok|KeyError x712778|' +
    '1|x62|True'),
    ('open gnu r;set 712778 6161006262*200;set 62 610a61ff0a*200;set ff0' +
    '0 00;set 5c ff0a0a6161*1000;set 6b0a 0a61000a00*1000;first;open gn' +
    'u wsu;which;sync;set 6b0a 0a00ffff00*200;bool;reorganize;set 6b0a ' +
    '6162620061*40;bool;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;next 22;has 636166c3a9;se' +
    't 6b6579 0a610a0a61;has ff00;set  62ff0062ff;len;keys;bool',
     '_gdbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen' +
    '|noopen|noopen|noopen|noopen|noopen|_gdbm.error 2: [Errno 2] No su' +
    'ch file or directory: ''gdb''|None|noopen|noopen|noopen|noopen|noo' +
    'pen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen' +
    '|noopen|noopen'),
    ('open gnu c;set 6b6579 620a616161;close;bool;next 636166c3a9;keys;o' +
    'pen gnu rf;reorganize;default 22 00ffff6261*40;next 61;getor 71277' +
    '8;open gnu n;which;sync;get 6b0a;len;keys;bool',
     '_gdbm|ok|ok|_gdbm.error 0: GDBM object has already been closed|_gd' +
    'bm.error 0: GDBM object has already been closed|_gdbm.error 0: GDB' +
    'M object has already been closed|_gdbm|_gdbm.error 0: Reader can''' +
    't reorganize|_gdbm.error 0: Reader can''t store|None|None|_gdbm|db' +
    'm.gnu|ok|KeyError x6b0a|0||False'),
    ('open gnu c;keys;default 62 61ff0a610a*1000;next ;set 712778 0a610a' +
    '610a*1000;get 6b0a;set 6c6f6e6765722d6b65792d37 0aff0a0a00*200;nex' +
    't 636166c3a9;set 22 62;get 636166c3a9;sync;next 5c;set ff00 00;syn' +
    'c;default 5c 620a00620a*40;set 62 62620062ff;has 712778;get ;next ' +
    '62;len;keys;bool',
     '_gdbm||L5000:76307bb3db173faecbff5e4df1d0afb7|None|ok|KeyError x6b' +
    '0a|ok|None|ok|KeyError x636166c3a9|ok|None|ok|ok|L200:c02fdeadc6a8' +
    '767528f1d969a03b93fe|ok|True|KeyError x|x712778|6|x6c6f6e6765722d6' +
    'b65792d37,xff00,x22,x62,x712778,x5c|True'),
    ('open ndbm c;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;files;set 6b0a ff62ff000a*40;g' +
    'etor 712778;set 22 00620a0aff*6;len;files;keys;keys;set ff00 00620' +
    'a00ff;getor 22;has 636166c3a9;len;keys;bool',
     '_dbm|None|KeyError L300:28af73996b9b4545b2102e4f1025222d|gdb.db|ok' +
    '|None|ok|2|gdb.db|x22,x6b0a|x22,x6b0a|ok|x00620a0aff00620a0aff0062' +
    '0a0aff00620a0aff00620a0aff00620a0aff|False|3|x22,x6b0a,xff00|True'),
    ('open ndbm c;get 6b0a;del 61;has 5c;len;set 712778 000aff0062*200;w' +
    'hich;set 6b6579 ff;which;set 636166c3a9 0a0061ffff*1000;set  0a620' +
    'a6100;len;keys;bool',
     '_dbm|KeyError x6b0a|KeyError x61|False|0|ok|dbm.ndbm|ok|dbm.ndbm|o' +
    'k|ok|4|x636166c3a9,x712778,x,x6b6579|True'),
    ('open ndbm r;del 22;set 22 00000a6161*200;has 6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;del 636166c3a9' +
    ';default 6b6579 0a6100ffff*200;bool;getor 636166c3a9;getor ;set 62' +
    ' 62ff62610a*40;len;len;del 6c6f6e6765722d6b65792d37;get 6b0a;len;k' +
    'eys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noo' +
    'pen|noopen|noopen|noopen|noopen|noopen'),
    ('open ndbm n;has 5c;del 6b0a;has 636166c3a9;which;bool;len;keys;boo' +
    'l',
     '_dbm|False|KeyError x6b0a|False|dbm.ndbm|False|0||False'),
    ('open ndbm n;open ndbm n;files;get 636166c3a9;len;getor 22;len;keys' +
    ';bool',
     '_dbm|_dbm|gdb.db|KeyError x636166c3a9|0|None|0||False'),
    ('open ndbm n;open ndbm c;default  ;del 5c;which;which;bool;len;keys' +
    ';bool',
     '_dbm|_dbm|x|KeyError x5c|dbm.ndbm|dbm.ndbm|False|0||False'),
    ('open ndbm c;del 6b0a;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 6200610aff*1000;set 61 62;set 6b65' +
    '79 0062ff620a;len;keys;get 5c;del 61;del 22;set ff00 000a0a61ff*6;' +
    'keys;bool;files;which;set 22 0061ff0061*40;set 6b0a ff;set 6c6f6e6' +
    '765722d6b65792d37 006162ff00;del 712778;has 5c;len;keys;bool',
     '_dbm|KeyError x6b0a|ok|ok|ok|3|L300:28af73996b9b4545b2102e4f102522' +
    '2d,x61,x6b6579|KeyError x5c|ok|KeyError x22|ok|L300:28af73996b9b45' +
    '45b2102e4f1025222d,x6b6579,xff00|True|gdb.db|dbm.ndbm|ok|ok|ok|Key' +
    'Error x712778|False|6|x22,L300:28af73996b9b4545b2102e4f1025222d,x6' +
    'b0a,x6b6579,x6c6f6e6765722d6b65792d37,xff00|True'),
    ('open ndbm c;getor 61;set  6261610000;len;set  ;del 6b0a;set 6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    ' 0a;del 636166c3a9;keys;set 712778 ff62006200*200;set  62610a6161*' +
    '200;set 6c6f6e6765722d6b65792d37 000a0a6262;get 6b0a;del 6b6579;se' +
    't 22 6100ff6161;files;get 22;set ff00 ff0a0a0061;set 22 ;getor 62;' +
    'set 61 000a610a61*40;set 62 ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff6100ff00;len;keys;bool',
     '_dbm|None|ok|0|ok|KeyError x6b0a|ok|KeyError x636166c3a9|L300:28af' +
    '73996b9b4545b2102e4f1025222d,x|ok|ok|ok|KeyError x6b0a|KeyError x6' +
    'b6579|ok|gdb.db|x6100ff6161|ok|ok|None|ok|ok|ok|8|x22,x62,L300:28a' +
    'f73996b9b4545b2102e4f1025222d,x712778,x,x61,x6c6f6e6765722d6b65792' +
    'd37,xff00|True'),
    ('open ndbm r;set 62 ff0a610aff*1000;has 636166c3a9;set 712778 62610' +
    'a0aff*40;len;del 6b0a;bool;len;open ndbm n;del 636166c3a9;get 22;s' +
    'et ff00 ff;bool;set ff00 6162000062*40;getor 62;set 6c6f6e6765722d' +
    '6b65792d37 61ff6261ff*40;getor 6b6579;set 22 ;default 712778 62;se' +
    't  61610aff61*1000;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|noopen|noopen|noopen|_dbm|KeyError x636166c3a' +
    '9|KeyError x22|ok|True|ok|None|ok|None|ok|x62|ok|5|x22,x712778,x,x' +
    '6c6f6e6765722d6b65792d37,xff00|True'),
    ('open ndbm c;default  ;default ff00 ff;bool;set 5c 61;set 6b0a ffff' +
    'ffff0a*1000;bool;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e ;len;keys;bool',
     '_dbm|x|xff|False|ok|ok|True|ok|5|x5c,L300:28af73996b9b4545b2102e4f' +
    '1025222d,x,x6b0a,xff00|True'),
    ('open ndbm r;set 62 6100000a0a*200;open ndbm n;set 61 ff0a000000;le' +
    'n;set 6c6f6e6765722d6b65792d37 ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ;default 22 ff61616100*' +
    '6;bool;close;default 61 62;keys;has 5c;len;set 6b6579 0affff0a62*6' +
    ';set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e 61;set 636166c3a9 00620a6262*1000;get 5c;set 5c ffff00' +
    'ff62;files;files;which;keys;del 636166c3a9;default 6b0a 0a;getor 6' +
    'c6f6e6765722d6b65792d37;bool;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    '_dbm|ok|1|ok|ok|xff61616100ff61616100ff61616100ff61616100ff6161610' +
    '0ff61616100|True|ok|_dbm.error 0: DBM object has already been clos' +
    'ed|_dbm.error 0: DBM object has already been closed|_dbm.error 0: ' +
    'DBM object has already been closed|_dbm.error 0: DBM object has al' +
    'ready been closed|_dbm.error 0: DBM object has already been closed' +
    '|_dbm.error 0: DBM object has already been closed|_dbm.error 0: DB' +
    'M object has already been closed|_dbm.error 0: DBM object has alre' +
    'ady been closed|_dbm.error 0: DBM object has already been closed|g' +
    'db.db|gdb.db|dbm.ndbm|_dbm.error 0: DBM object has already been cl' +
    'osed|_dbm.error 0: DBM object has already been closed|_dbm.error 0' +
    ': DBM object has already been closed|_dbm.error 0: DBM object has ' +
    'already been closed|_dbm.error 0: DBM object has already been clos' +
    'ed|_dbm.error 0: DBM object has already been closed|_dbm.error 0: ' +
    'DBM object has already been closed|_dbm.error 0: DBM object has al' +
    'ready been closed'),
    ('open ndbm r;keys;set 61 61ff616262*200;default  626261ff0a*1000;le' +
    'n;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e;set 22 ff;keys;len;has 62;set 6b6579 ;open ndbm r;set' +
    ' 62 ;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|_db' +
    'm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|noo' +
    'pen|noopen|noopen'),
    ('open ndbm n;getor 61;set 5c ffffff0a00*40;get 712778;has 62;set 6b' +
    '0a ff;del 5c;has 62;files;has 62;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 712778 0000610a61*' +
    '1000;set 6b0a 000062000a;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff;set 712778 0a00006162*200;g' +
    'et ff00;len;keys;bool',
     '_dbm|None|ok|KeyError x712778|False|ok|ok|False|gdb.db|False|KeyEr' +
    'ror L300:28af73996b9b4545b2102e4f1025222d|ok|ok|ok|ok|KeyError xff' +
    '00|3|L300:28af73996b9b4545b2102e4f1025222d,x712778,x6b0a|True'),
    ('open ndbm n;set 6c6f6e6765722d6b65792d37 ;del 6c6f6e6765722d6b6579' +
    '2d37;del 6b0a;del 712778;default 6c6f6e6765722d6b65792d37 000a620a' +
    '62*200;del 636166c3a9;set 5c ff0aff6261*1000;len;set 61 ffffff6262' +
    '*1000;set 636166c3a9 ;len;keys;bool',
     '_dbm|ok|ok|KeyError x6b0a|KeyError x712778|L1000:c8361b43d3b3bf54a' +
    'ad77da08bcc6eea|KeyError x636166c3a9|ok|2|ok|ok|4|x5c,x636166c3a9,' +
    'x61,x6c6f6e6765722d6b65792d37|True'),
    ('open ndbm c;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e;getor 636166c3a9;default 6b6579 ff;which;se' +
    't ff00 0a00ffff61*40;len;keys;bool',
     '_dbm|False|None|xff|dbm.ndbm|ok|2|x6b6579,xff00|True'),
    ('open ndbm c;files;bool;set ff00 ;open ndbm r;set 712778 ff00616200' +
    '*200;len;keys;bool',
     '_dbm|gdb.db|False|ok|_dbm|_dbm.error 0: cannot add item to databas' +
    'e|1|xff00|True'),
    ('open ndbm c;set 6b6579 ;del 636166c3a9;del 6b0a;keys;set ff00 ff62' +
    '620a0a*200;len;files;getor 22;set 712778 ;open ndbm c;set 5c ;set ' +
    ' 00;set 6c6f6e6765722d6b65792d37 62ff000aff*40;del 22;len;keys;boo' +
    'l',
     '_dbm|ok|KeyError x636166c3a9|KeyError x6b0a|x6b6579|ok|2|gdb.db|No' +
    'ne|ok|_dbm|ok|ok|ok|KeyError x22|6|x5c,x712778,x,x6b6579,x6c6f6e67' +
    '65722d6b65792d37,xff00|True'),
    ('open ndbm r;set  ff;set 712778 ;default 6b6579 6161626200*6;files;' +
    'set 712778 ff00ff0a61*6;len;set  00;set 636166c3a9 0000ff6200;set ' +
    '5c 00ff61ff61*40;keys;set 6b0a 6262ff6262*200;set 6b6579 0a0a62616' +
    '1*6;del 22;get 712778;del 6b0a;set 6b6579 000a0a0062*40;len;keys;l' +
    'en;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen||noopen|noopen|noopen|noopen|noopen|noopen|noopen|no' +
    'open|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noope' +
    'n'),
    ('open ndbm r;len;get 6b0a;files;del 6c6f6e6765722d6b65792d37;getor ' +
    '5c;default 5c 0a0a61ff62*200;open ndbm c;which;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen||noopen|noopen|noopen|_dbm|dbm.ndbm|0||False'),
    ('open ndbm n;del 61;get 6b6579;del ff00;set 712778 610061000a*200;h' +
    'as 6b0a;del 6b0a;which;default 5c 0a00ff6100*6;del 5c;has 62;set 5' +
    'c 00620a6161;close;del 61;has 5c;set 6c6f6e6765722d6b65792d37 620a' +
    'ff000a*1000;has 712778;set 61 6261626162*200;set 5c 62ff0a0061*200' +
    ';del 636166c3a9;set 5c ;set 62 0a006100ff*1000;open ndbm c;has 6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e;which;bool;len;keys;bool',
     '_dbm|KeyError x61|KeyError x6b6579|KeyError xff00|ok|False|KeyErro' +
    'r x6b0a|dbm.ndbm|x0a00ff61000a00ff61000a00ff61000a00ff61000a00ff61' +
    '000a00ff6100|ok|False|ok|ok|_dbm.error 0: DBM object has already b' +
    'een closed|_dbm.error 0: DBM object has already been closed|_dbm.e' +
    'rror 0: DBM object has already been closed|_dbm.error 0: DBM objec' +
    't has already been closed|_dbm.error 0: DBM object has already bee' +
    'n closed|_dbm.error 0: DBM object has already been closed|_dbm.err' +
    'or 0: DBM object has already been closed|_dbm.error 0: DBM object ' +
    'has already been closed|_dbm.error 0: DBM object has already been ' +
    'closed|_dbm|False|dbm.ndbm|True|2|x5c,x712778|True'),
    ('open ndbm c;has 5c;del 22;set 6b6579 6100ffff61*200;del 61;del 636' +
    '166c3a9;len;keys;bool',
     '_dbm|False|KeyError x22|ok|KeyError x61|KeyError x636166c3a9|1|x6b' +
    '6579|True'),
    ('open ndbm c;bool;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 6c6f6e6765722d6b65792d37 0aff0a620' +
    'a*200;bool;len;set 22 0a00626261;get 6c6f6e6765722d6b65792d37;del ' +
    '6b0a;get ;set 6c6f6e6765722d6b65792d37 ;set 6b0a 6262620061*6;del ' +
    '6c6f6e6765722d6b65792d37;len;keys;bool',
     '_dbm|False|False|ok|True|1|ok|L1000:97a4a6802407ec38d7917b8911dbae' +
    '11|KeyError x6b0a|KeyError x|ok|ok|ok|2|x22,x6b0a|True'),
    ('open ndbm n;set 61 00ff620a0a*200;open ndbm c;get 6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;getor ff0' +
    '0;close;close;bool;len;keys;bool',
     '_dbm|ok|_dbm|KeyError L300:28af73996b9b4545b2102e4f1025222d|None|o' +
    'k|ok|_dbm.error 0: DBM object has already been closed|_dbm.error 0' +
    ': DBM object has already been closed|_dbm.error 0: DBM object has ' +
    'already been closed|_dbm.error 0: DBM object has already been clos' +
    'ed'),
    ('open ndbm r;close;len;keys;get 6b6579;which;open ndbm w;get 6b6579' +
    ';set 61 ff000a61ff*1000;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 62ffff6162*1000;set 6b0a ;len;k' +
    'eys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|None|_dbm.error 2: [Errno 2] No such file or ' +
    'directory: ''gdb''|noopen|noopen|noopen|noopen|noopen|noopen|noope' +
    'n'),
    ('open ndbm c;files;set 61 00ff00000a*1000;open ndbm w;default 6b0a ' +
    'ff0aff61ff*200;which;bool;set 5c 610062ff61*1000;open ndbm r;getor' +
    ' 62;del 22;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e;default ff00 00ff62ff00*6;get 62;open ndbm c' +
    ';which;del 61;len;keys;bool',
     '_dbm|gdb.db|ok|_dbm|L1000:ad906961be90d89b6e45460fe0586650|dbm.ndb' +
    'm|True|ok|_dbm|None|_dbm.error 0: cannot delete item from database' +
    '|_dbm.error 0: cannot delete item from database|_dbm.error 0: cann' +
    'ot add item to database|KeyError x62|_dbm|dbm.ndbm|ok|2|x5c,x6b0a|' +
    'True'),
    ('open ndbm r;open ndbm n;files;len;open ndbm n;has 22;set 22 62610a' +
    '0062*40;files;set 6b6579 00626161ff*1000;close;keys;default 712778' +
    ' 61;set 6b6579 0a00ff000a*6;del 636166c3a9;get 61;len;del 712778;l' +
    'en;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|_dbm|gd' +
    'b.db|0|_dbm|False|ok|gdb.db|ok|ok|_dbm.error 0: DBM object has alr' +
    'eady been closed|_dbm.error 0: DBM object has already been closed|' +
    '_dbm.error 0: DBM object has already been closed|_dbm.error 0: DBM' +
    ' object has already been closed|_dbm.error 0: DBM object has alrea' +
    'dy been closed|_dbm.error 0: DBM object has already been closed|_d' +
    'bm.error 0: DBM object has already been closed|_dbm.error 0: DBM o' +
    'bject has already been closed|_dbm.error 0: DBM object has already' +
    ' been closed|_dbm.error 0: DBM object has already been closed'),
    ('open ndbm c;set 6c6f6e6765722d6b65792d37 ;get ff00;bool;del 636166' +
    'c3a9;has 5c;set  62620a0a00*200;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 712778 61000aff0a' +
    '*6;set 636166c3a9 ff62ff6161*6;set 6b6579 ff0061620a*6;has 6c6f6e6' +
    '765722d6b65792d37;bool;getor 5c;bool;set 6b6579 0a6161ff62;keys;ha' +
    's 61;bool;set 6b6579 61;has 6c6f6e6765722d6b65792d37;set 62 ;del 6' +
    '2;len;keys;bool',
     '_dbm|ok|KeyError xff00|True|KeyError x636166c3a9|False|ok|None|ok|' +
    'ok|ok|False|True|None|True|ok|x636166c3a9,x712778,x,x6b6579,x6c6f6' +
    'e6765722d6b65792d37|False|True|ok|False|ok|ok|5|x636166c3a9,x71277' +
    '8,x,x6b6579,x6c6f6e6765722d6b65792d37|True'),
    ('open ndbm n;set 636166c3a9 62;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ffff0aff61*40;set 6c6f6e6' +
    '765722d6b65792d37 000a0062ff*6;set 6b6579 ;set 22 0a0a000a0a;len;s' +
    'et 62 6100000062*200;set ff00 610a0a6262;len;get 6c6f6e6765722d6b6' +
    '5792d37;del 636166c3a9;which;set 5c 62000a00ff*6;files;len;keys;bo' +
    'ol',
     '_dbm|ok|ok|ok|ok|ok|5|ok|ok|7|x000a0062ff000a0062ff000a0062ff000a0' +
    '062ff000a0062ff000a0062ff|ok|dbm.ndbm|ok|gdb.db|7|x22,x5c,x62,L300' +
    ':28af73996b9b4545b2102e4f1025222d,x6b6579,x6c6f6e6765722d6b65792d3' +
    '7,xff00|True'),
    ('open ndbm r;set 6c6f6e6765722d6b65792d37 ;set  61ffff000a*40;keys;' +
    'bool;set  0a;set 22 62620a0000*200;close;close;keys;default 6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    ' 0a0aff61ff*200;set 62 6162626261*40;set 62 6200ff0062*40;set 22 ;' +
    'set 6b6579 000062ff62*1000;set 61 0a61ffff62*200;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noo' +
    'pen|noopen|noopen|noopen|noopen|noopen|noopen|noopen'),
    ('open ndbm c;files;set 636166c3a9 00;files;keys;del 61;set 61 ff0a0' +
    '0000a*6;bool;set 62 0a0a0a6261;set 636166c3a9 ff;which;has 62;whic' +
    'h;del 6b0a;del 22;set 6b0a 6162000000;del 6b0a;files;set 6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 61' +
    '0a626100*1000;len;keys;bool',
     '_dbm|gdb.db|ok|gdb.db|x636166c3a9|KeyError x61|ok|True|ok|ok|dbm.n' +
    'dbm|True|dbm.ndbm|KeyError x6b0a|KeyError x22|ok|ok|gdb.db|ok|4|x6' +
    '2,x636166c3a9,L300:28af73996b9b4545b2102e4f1025222d,x61|True'),
    ('open ndbm c;get 6b0a;files;set  0a62ff0a61*6;getor 6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;get 6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e;del ff00;get 6b0a;set 22 610a0a0a00*1000;default  0a00ff0a0a*40' +
    ';default 22 62000aff61;has 636166c3a9;open ndbm w;set  61000a0a0a;' +
    'set  6100ffff61*1000;len;keys;bool',
     '_dbm|KeyError x6b0a|gdb.db|ok|None|KeyError L300:28af73996b9b4545b' +
    '2102e4f1025222d|KeyError xff00|KeyError x6b0a|ok|x0a62ff0a610a62ff' +
    '0a610a62ff0a610a62ff0a610a62ff0a610a62ff0a61|L5000:f9174f078039210' +
    'c480456ad0f4d30d7|False|_dbm|ok|ok|2|x22,x|True'),
    ('open ndbm r;which;del 61;has 636166c3a9;which;bool;set 5c 62;has 6' +
    'b0a;has 6b6579;del 5c;del 712778;set 61 620a000aff*40;del 5c;set 6' +
    'b0a 61;len;keys;open ndbm c;getor 712778;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|None|no' +
    'open|noopen|None|noopen|noopen|noopen|noopen|noopen|noopen|noopen|' +
    'noopen|noopen|noopen|noopen|_dbm|None|0||False'),
    ('open ndbm n;set 6b0a 6162ff0000*1000;has 6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;del 6b0a;del 6b657' +
    '9;set 61 ff620a6200*6;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 000a616162;getor 6c6f6e6765722d6b' +
    '65792d37;open ndbm n;set 636166c3a9 ff0a006262*6;del 22;default 5c' +
    ' 00000a6162*40;get ;has 6b0a;bool;set  ;len;keys;bool',
     '_dbm|ok|False|ok|KeyError x6b6579|ok|ok|None|_dbm|ok|KeyError x22|' +
    'L200:9159ba0d6ea8a232fccf7440d8bc904d|KeyError x|False|True|ok|3|x' +
    '5c,x636166c3a9,x|True'),
    ('open ndbm r;keys;files;bool;which;set 22 62;bool;getor 6b6579;set ' +
    '61 62;set ff00 00;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    '|noopen|None|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noop' +
    'en'),
    ('open ndbm c;bool;files;default 6c6f6e6765722d6b65792d37 61ff620aff' +
    '*200;set 6b0a 61ffff0062*40;default 6c6f6e6765722d6b65792d37 0062f' +
    'f6200*6;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e;default 61 ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff6200ffff;files;set  ff' +
    ';close;get 61;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e;set 6c6f6e6765722d6b65792d37 0a6162620a*4' +
    '0;close;keys;set 712778 0062000a62*40;len;set 61 ff;set 6c6f6e6765' +
    '722d6b65792d37 61;which;set 712778 6161ffffff*40;len;keys;bool',
     '_dbm|False|gdb.db|L1000:455dd6f21f396294dbe03b2568213531|ok|L1000:' +
    '455dd6f21f396294dbe03b2568213531|False|x|ok|gdb.db|ok|ok|_dbm.erro' +
    'r 0: DBM object has already been closed|_dbm.error 0: DBM object h' +
    'as already been closed|_dbm.error 0: DBM object has already been c' +
    'losed|ok|_dbm.error 0: DBM object has already been closed|_dbm.err' +
    'or 0: DBM object has already been closed|_dbm.error 0: DBM object ' +
    'has already been closed|_dbm.error 0: DBM object has already been ' +
    'closed|_dbm.error 0: DBM object has already been closed|dbm.ndbm|_' +
    'dbm.error 0: DBM object has already been closed|_dbm.error 0: DBM ' +
    'object has already been closed|_dbm.error 0: DBM object has alread' +
    'y been closed|_dbm.error 0: DBM object has already been closed'),
    ('open ndbm n;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e;set 61 ;files;files;getor 5c;set 636166c3a9' +
    ' 610a0a6100*40;set  0a620a6161*1000;del 712778;keys;del 22;getor 6' +
    '36166c3a9;set 6c6f6e6765722d6b65792d37 62;which;len;set 6c6f6e6765' +
    '722d6b65792d37 ff00626200*6;len;keys;bool',
     '_dbm|False|ok|gdb.db|gdb.db|None|ok|ok|KeyError x712778|x636166c3a' +
    '9,x,x61|KeyError x22|L200:bef1b7029b7bb57e46fca0e126b7afc1|ok|dbm.' +
    'ndbm|4|ok|4|x636166c3a9,x,x61,x6c6f6e6765722d6b65792d37|True'),
    ('open ndbm n;default 5c 000a620aff;set 6b0a 6161620000;set 6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 6' +
    '161626100*200;set  ff620a610a;set 6b0a 610062ff62;close;getor 61;g' +
    'et 5c;del 61;has 6c6f6e6765722d6b65792d37;set 6c6f6e6765722d6b6579' +
    '2d37 ;set 712778 ;files;keys;len;set 61 61ff6200ff*1000;files;set ' +
    '22 ;set  610a62000a*6;len;keys;bool',
     '_dbm|x000a620aff|ok|ok|ok|ok|ok|_dbm.error 0: DBM object has alrea' +
    'dy been closed|_dbm.error 0: DBM object has already been closed|_d' +
    'bm.error 0: DBM object has already been closed|_dbm.error 0: DBM o' +
    'bject has already been closed|_dbm.error 0: DBM object has already' +
    ' been closed|_dbm.error 0: DBM object has already been closed|gdb.' +
    'db|_dbm.error 0: DBM object has already been closed|_dbm.error 0: ' +
    'DBM object has already been closed|_dbm.error 0: DBM object has al' +
    'ready been closed|gdb.db|_dbm.error 0: DBM object has already been' +
    ' closed|_dbm.error 0: DBM object has already been closed|_dbm.erro' +
    'r 0: DBM object has already been closed|_dbm.error 0: DBM object h' +
    'as already been closed|_dbm.error 0: DBM object has already been c' +
    'losed'),
    ('open ndbm n;has 6b0a;set 712778 62610a6161*40;get 6b0a;files;del 6' +
    'b6579;del ;len;del 636166c3a9;keys;get 636166c3a9;which;set ff00 ;' +
    'set 712778 0062616162;set 62 61;set 61 ff;set 62 ;del 6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 6' +
    '2 61620a6262*200;open ndbm r;del 61;set 712778 ;files;len;keys;boo' +
    'l',
     '_dbm|False|ok|KeyError x6b0a|gdb.db|KeyError x6b6579|KeyError x|1|' +
    'KeyError x636166c3a9|x712778|KeyError x636166c3a9|dbm.ndbm|ok|ok|o' +
    'k|ok|ok|KeyError L300:28af73996b9b4545b2102e4f1025222d|ok|_dbm|_db' +
    'm.error 0: cannot delete item from database|_dbm.error 0: cannot a' +
    'dd item to database|gdb.db|4|x62,x712778,x61,xff00|True'),
    ('open ndbm n;set 61 6100620a62;del ff00;getor 6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;bool;del 61;de' +
    'fault ff00 ;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e;set 636166c3a9 6261ff62ff*40;get 5c;set 636' +
    '166c3a9 ff61000a0a;keys;len;set 5c 0000ff00ff*6;files;del 61;open ' +
    'ndbm n;set 636166c3a9 00000aff0a*6;which;which;del 61;set ff00 000' +
    'a610a00*1000;len;keys;bool',
     '_dbm|ok|KeyError xff00|None|True|ok|x|KeyError L300:28af73996b9b45' +
    '45b2102e4f1025222d|ok|KeyError x5c|ok|x636166c3a9,xff00|2|ok|gdb.d' +
    'b|KeyError x61|_dbm|ok|dbm.ndbm|dbm.ndbm|KeyError x61|ok|2|x636166' +
    'c3a9,xff00|True'),
    ('open ndbm c;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e;files;close;close;set ff00 000a0a0a0a*6;def' +
    'ault 6b0a 0062006162*200;set 5c 610aff0062;open ndbm c;has 6b6579;' +
    'which;open ndbm w;files;default 636166c3a9 00610a610a*1000;set 6b0' +
    'a 61626262ff*1000;open ndbm w;keys;set 5c 00;files;len;set 6b0a 61' +
    '62ff0062;keys;set 6b0a 00;set 5c 000a00620a*1000;len;keys;bool',
     '_dbm|KeyError L300:28af73996b9b4545b2102e4f1025222d|gdb.db|ok|ok|_' +
    'dbm.error 0: DBM object has already been closed|_dbm.error 0: DBM ' +
    'object has already been closed|_dbm.error 0: DBM object has alread' +
    'y been closed|_dbm|False|dbm.ndbm|_dbm|gdb.db|L5000:67eb0356cda007' +
    '06942132d085e7a6c1|ok|_dbm|x636166c3a9,x6b0a|ok|gdb.db|3|ok|x5c,x6' +
    '36166c3a9,x6b0a|ok|ok|3|x5c,x636166c3a9,x6b0a|True'),
    ('open ndbm c;set 6b6579 ffff616200*6;set 61 ;set 6b6579 0a0a00ffff*' +
    '200;del ff00;set 6c6f6e6765722d6b65792d37 62;has 6b0a;has ;files;d' +
    'el 5c;len;set  610aff6100*1000;files;which;which;getor 22;del 62;g' +
    'etor 6b0a;len;keys;bool',
     '_dbm|ok|ok|ok|KeyError xff00|ok|False|False|gdb.db|KeyError x5c|3|' +
    'ok|gdb.db|dbm.ndbm|dbm.ndbm|None|KeyError x62|None|4|x,x61,x6b6579' +
    ',x6c6f6e6765722d6b65792d37|True'),
    ('open ndbm n;has 61;default 6c6f6e6765722d6b65792d37 616262610a;set' +
    ' 6b0a 61620a6200;len;set  ff6161ffff*6;set 636166c3a9 616200ff61*2' +
    '00;set 6c6f6e6765722d6b65792d37 0062626161*1000;set 62 ff62ffff00*' +
    '1000;keys;set  62610aff00*1000;len;bool;default 6b0a 61;set 636166' +
    'c3a9 620a0aff00;keys;del ;set  0aff620a62*40;del 636166c3a9;len;ke' +
    'ys;bool',
     '_dbm|False|x616262610a|ok|2|ok|ok|ok|ok|x62,x636166c3a9,x,x6b0a,x6' +
    'c6f6e6765722d6b65792d37|ok|5|True|x61620a6200|ok|x62,x636166c3a9,x' +
    ',x6b0a,x6c6f6e6765722d6b65792d37|ok|ok|ok|4|x62,x,x6b0a,x6c6f6e676' +
    '5722d6b65792d37|True'),
    ('open ndbm c;set 6b0a 0a61616262*40;which;files;default ff00 ff0062' +
    'ffff;getor 712778;open ndbm n;getor 61;set ff00 62ffff0a61*1000;de' +
    'l 6b0a;set 61 ;getor 712778;del ;bool;files;set ff00 610aff0a62*10' +
    '00;set 712778 006161000a*6;has 62;set  00610a0a00*40;len;del 5c;de' +
    'l 22;getor 22;getor 6b0a;bool;keys;len;keys;bool',
     '_dbm|ok|dbm.ndbm|gdb.db|xff0062ffff|None|_dbm|None|ok|KeyError x6b' +
    '0a|ok|None|KeyError x|True|gdb.db|ok|ok|False|ok|4|KeyError x5c|Ke' +
    'yError x22|None|None|True|x712778,x,x61,xff00|4|x712778,x,x61,xff0' +
    '0|True'),
    ('open ndbm n;del 6b0a;keys;bool;get 6c6f6e6765722d6b65792d37;keys;s' +
    'et 6b0a 00ff620a0a*6;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0a;bool;keys;set 22 0aff62000a*6;g' +
    'etor 6b6579;len;set  0a0a000062*6;files;len;keys;bool',
     '_dbm|KeyError x6b0a||False|KeyError x6c6f6e6765722d6b65792d37||ok|' +
    'ok|True|L300:28af73996b9b4545b2102e4f1025222d,x6b0a|ok|None|3|ok|g' +
    'db.db|4|x22,L300:28af73996b9b4545b2102e4f1025222d,x,x6b0a|True'),
    ('open ndbm r;len;default 61 0a0aff610a*6;set 712778 ff6161ff00*6;bo' +
    'ol;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e 0a620a61ff;set ff00 00000a0a00*40;which;get 6b6579;l' +
    'en;set 6b6579 61;set 636166c3a9 006162ffff;bool;keys;set 22 610000' +
    '00ff;which;has 61;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|noopen|noopen|None|noopen|noopen|noopen|noope' +
    'n|noopen|noopen|noopen|None|noopen|noopen|noopen|noopen'),
    ('open ndbm r;set  ffff00ff61*200;get 61;keys;set 61 610a61ff61*200;' +
    'keys;default 61 620a6261ff*6;del 62;default 636166c3a9 ;files;set ' +
    'ff00 ;set 5c 610000ff0a*6;keys;has 712778;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|noopen|' +
    'noopen|noopen|noopen|noopen|noopen|noopen|noopen||noopen|noopen|no' +
    'open|noopen|noopen|noopen|noopen'),
    ('open ndbm c;which;open ndbm c;default ff00 ff6161ff00;which;files;' +
    'keys;set ff00 61;has 5c;which;set 712778 0a0062620a*6;default 6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e ;set 22 61ffff00ff;which;files;bool;getor ;bool;getor 6b6579;le' +
    'n;keys;bool',
     '_dbm|dbm.ndbm|_dbm|xff6161ff00|dbm.ndbm|gdb.db|xff00|ok|False|dbm.' +
    'ndbm|ok|x|ok|dbm.ndbm|gdb.db|True|None|True|None|4|x22,L300:28af73' +
    '996b9b4545b2102e4f1025222d,x712778,xff00|True'),
    ('open ndbm n;set 5c ;which;len;get 712778;set 636166c3a9 62000a0a61' +
    '*200;get ff00;len;which;files;set 22 ;set 22 62000a0a61*6;which;ke' +
    'ys;del ;get 6b6579;which;has 6b6579;len;keys;bool',
     '_dbm|ok|dbm.ndbm|1|KeyError x712778|ok|KeyError xff00|2|dbm.ndbm|g' +
    'db.db|ok|ok|dbm.ndbm|x22,x5c,x636166c3a9|KeyError x|KeyError x6b65' +
    '79|dbm.ndbm|False|3|x22,x5c,x636166c3a9|True'),
    ('open ndbm n;set 22 6261626161*40;get 61;keys;del 6b6579;set 712778' +
    ' 6262ff0aff;bool;open ndbm w;set 5c ;get 6c6f6e6765722d6b65792d37;' +
    'default 636166c3a9 ;which;del 6b0a;which;default 6b6579 62ff616161' +
    '*6;open ndbm c;set ff00 0000ff0aff*40;set 6c6f6e6765722d6b65792d37' +
    ' 0a0a006200*6;set 6b6579 0a;del ;which;set 6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff61000062*1000;' +
    'len;keys;bool',
     '_dbm|ok|KeyError x61|x22|KeyError x6b6579|ok|True|_dbm|ok|KeyError' +
    ' x6c6f6e6765722d6b65792d37|x|dbm.ndbm|KeyError x6b0a|dbm.ndbm|x62f' +
    'f61616162ff61616162ff61616162ff61616162ff61616162ff616161|_dbm|ok|' +
    'ok|ok|KeyError x|dbm.ndbm|ok|8|x22,x5c,x636166c3a9,L300:28af73996b' +
    '9b4545b2102e4f1025222d,x712778,x6b6579,x6c6f6e6765722d6b65792d37,x' +
    'ff00|True'),
    ('open ndbm r;which;keys;set 6b6579 6262620061*200;set 6c6f6e6765722' +
    'd6b65792d37 62ff61ff00*40;set ff00 ff6162000a*200;keys;bool;get 71' +
    '2778;has ff00;len;keys;bool',
     '_dbm.error 2: [Errno 2] No such file or directory: ''gdb''|None|no' +
    'open|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noope' +
    'n|noopen'),
    ('open ndbm n;len;files;has ;which;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;len;set  62;set 712778' +
    ' 6100620062*40;open ndbm c;set 6c6f6e6765722d6b65792d37 62610a6261' +
    '*6;set  ff0aff00ff*200;getor 712778;has 22;open ndbm r;set 6c6f6e6' +
    '765722d6b65792d37 62;len;del 22;keys;set 636166c3a9 ff0a62ffff;set' +
    ' 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e 000a620061*1000;getor 6b0a;del 22;len;keys;bool',
     '_dbm|0|gdb.db|False|dbm.ndbm|False|0|ok|ok|_dbm|ok|ok|L200:220e3f8' +
    'd1927e03f30d6459874ce5377|False|_dbm|_dbm.error 0: cannot add item' +
    ' to database|3|_dbm.error 0: cannot delete item from database|x712' +
    '778,x,x6c6f6e6765722d6b65792d37|_dbm.error 0: cannot add item to d' +
    'atabase|_dbm.error 0: cannot add item to database|None|_dbm.error ' +
    '0: cannot delete item from database|3|x712778,x,x6c6f6e6765722d6b6' +
    '5792d37|True'),
    ('open ndbm n;open ndbm w;del 636166c3a9;files;set 62 ff0aff0a00*100' +
    '0;del ;files;which;set 6c6f6e6765722d6b65792d37 62ff0a000a*200;whi' +
    'ch;files;set  6262616161*6;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 00ff0aff61*6;has 6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;open' +
    ' ndbm n;len;keys;bool',
     '_dbm|_dbm|KeyError x636166c3a9|gdb.db|ok|KeyError x|gdb.db|dbm.ndb' +
    'm|ok|dbm.ndbm|gdb.db|ok|ok|True|_dbm|0||False'),
    ('open ndbm c;set 6c6f6e6765722d6b65792d37 62;len;set 6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ;len;se' +
    't 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e ffff000062;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;which;del 6b0a;getor 61;default 6c6' +
    'f6e6765722d6b65792d37 0a62006261*40;files;set 22 61616161ff;defaul' +
    't 5c ;open ndbm c;set 62 6161616100*1000;getor 6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 636166c3' +
    'a9 ;keys;set ff00 620a62ff62*40;files;which;bool;set ff00 6161000a' +
    '00*6;len;keys;bool',
     '_dbm|ok|1|ok|2|ok|True|dbm.ndbm|KeyError x6b0a|None|x62|gdb.db|ok|' +
    'x|_dbm|ok|xffff000062|ok|x22,x5c,x62,x636166c3a9,L300:28af73996b9b' +
    '4545b2102e4f1025222d,x6c6f6e6765722d6b65792d37|ok|gdb.db|dbm.ndbm|' +
    'True|ok|7|x22,x5c,x62,x636166c3a9,L300:28af73996b9b4545b2102e4f102' +
    '5222d,x6c6f6e6765722d6b65792d37,xff00|True'),
    ('open ndbm n;keys;set 712778 62610061ff*200;bool;files;set 6b0a 626' +
    '2000000*6;set 62 ;set 6c6f6e6765722d6b65792d37 61ff000062;del 6b65' +
    '79;open ndbm r;len;getor 5c;open ndbm n;len;keys;bool',
     '_dbm||ok|True|gdb.db|ok|ok|ok|KeyError x6b6579|_dbm|4|None|_dbm|0|' +
    '|False'),
    ('open ndbm n;del 6b6579;set 636166c3a9 0a61000aff*6;set 61 ;get 61;' +
    'bool;keys;len;keys;bool;which;get 6c6f6e6765722d6b65792d37;default' +
    ' 712778 ff000a620a*1000;len;keys;bool',
     '_dbm|KeyError x6b6579|ok|ok|KeyError x61|True|x636166c3a9,x61|2|x6' +
    '36166c3a9,x61|True|dbm.ndbm|KeyError x6c6f6e6765722d6b65792d37|L50' +
    '00:128ccb728a0a07bfc8b08ee4b5ad6607|2|x636166c3a9,x712778,x61|True'),
    ('open ndbm c;len;files;del 61;set 5c 0a620a0a0a*200;open ndbm r;get' +
    ' 636166c3a9;which;del 6b0a;bool;keys;getor 6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;keys;bool;len;se' +
    't 62 00ffff61ff*200;has 62;getor ff00;has ff00;files;files;len;key' +
    's;bool',
     '_dbm|0|gdb.db|KeyError x61|ok|_dbm|KeyError x636166c3a9|dbm.ndbm|_' +
    'dbm.error 0: cannot delete item from database|True|x5c|None|x5c|Tr' +
    'ue|1|_dbm.error 0: cannot add item to database|False|None|False|gd' +
    'b.db|gdb.db|1|x5c|True'),
    ('open ndbm n;set 5c 6100610a00*1000;default 6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 610a620aff*200;s' +
    'et 636166c3a9 6262ff0a0a*1000;set 61 0a62626161;len;default 6b6579' +
    ' 00610a6200*200;set 61 ff62000061*200;default 62 ff00610a0a*6;len;' +
    'keys;bool',
     '_dbm|ok|L1000:5624c991085cd1d4f6b77da4526ceac9|ok|ok|4|L1000:3e07a' +
    '22e6681567ebbf88a0131dc2408|ok|xff00610a0aff00610a0aff00610a0aff00' +
    '610a0aff00610a0aff00610a0a|6|x5c,x62,x636166c3a9,L300:28af73996b9b' +
    '4545b2102e4f1025222d,x61,x6b6579|True'),
    ('open ndbm c;getor 636166c3a9;del ;set  0aff0aff00*40;files;set 22 ' +
    '0a0aff6162*6;del 6c6f6e6765722d6b65792d37;which;get 6b0a;get 6b657' +
    '9;set  620a0a0a61*40;getor ;has 22;get 22;len;keys;bool',
     '_dbm|None|KeyError x|ok|gdb.db|ok|KeyError x6c6f6e6765722d6b65792d' +
    '37|dbm.ndbm|KeyError x6b0a|KeyError x6b6579|ok|L200:ea770f5914f17e' +
    '47a3a8bab544e9622e|True|x0a0aff61620a0aff61620a0aff61620a0aff61620' +
    'a0aff61620a0aff6162|2|x22,x|True'),
    ('open ndbm n;del 61;set 712778 ;set 6b6579 ;del 712778;keys;del ;de' +
    'l 712778;default 5c 6100626161;del 712778;which;which;del 6c6f6e67' +
    '65722d6b65792d37;set 6c6f6e6765722d6b65792d37 ;open ndbm w;len;set' +
    ' 61 ff62ff6100*1000;getor 22;files;del 22;set 62 ffff620aff*6;len;' +
    'keys;bool',
     '_dbm|KeyError x61|ok|ok|ok|x6b6579|KeyError x|KeyError x712778|x61' +
    '00626161|KeyError x712778|dbm.ndbm|dbm.ndbm|KeyError x6c6f6e676572' +
    '2d6b65792d37|ok|_dbm|3|ok|None|gdb.db|KeyError x22|ok|5|x5c,x62,x6' +
    '1,x6b6579,x6c6f6e6765722d6b65792d37|True'),
    ('open ndbm n;default 61 6261620a62;get 6c6f6e6765722d6b65792d37;fil' +
    'es;set 636166c3a9 0062610a0a*40;set 6b6579 0aff006261*200;del 5c;g' +
    'etor 6b6579;set 22 00ff0a00ff;set 5c ;bool;default 61 ff61ff610a*4' +
    '0;set 712778 0a6261ff0a*40;set 5c 00ffff0061*40;set 636166c3a9 0a6' +
    '20a6100*40;set 712778 62ff00ffff;set 5c 0062000a61;has 6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;len;' +
    'keys;bool',
     '_dbm|x6261620a62|KeyError x6c6f6e6765722d6b65792d37|gdb.db|ok|ok|K' +
    'eyError x5c|L1000:766f7045c3be9343a3d410b127866587|ok|ok|True|x626' +
    '1620a62|ok|ok|ok|ok|ok|False|6|x22,x5c,x636166c3a9,x712778,x61,x6b' +
    '6579|True'),
    ('open any n;open any n;set 22 62620a00ff*200;open any r;set 61 ff62' +
    '61610a*6;set 22 ;which;set  0aff006261*200;set 61 0a626162ff*200;f' +
    'iles;getor 712778;files;keys;set 22 0a0a620062;del 712778;which;ge' +
    'tor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e;set 22 0a61006161*200;set 61 61000a00ff*6;set 6b6579 00' +
    '0a0aff62*200;set 22 ff0a006162*6;len;keys;bool',
     '_gdbm|_gdbm|ok|_gdbm|_gdbm.error 0: Reader can''t store|_gdbm.erro' +
    'r 0: Reader can''t store|dbm.gnu|_gdbm.error 0: Reader can''t stor' +
    'e|_gdbm.error 0: Reader can''t store|gdb|None|gdb|x22|_gdbm.error ' +
    '0: Reader can''t store|_gdbm.error 0: Reader can''t delete|dbm.gnu' +
    '|None|_gdbm.error 0: Reader can''t store|_gdbm.error 0: Reader can' +
    '''t store|_gdbm.error 0: Reader can''t store|_gdbm.error 0: Reader' +
    ' can''t store|1|x22|True'),
    ('open any c;getor 6c6f6e6765722d6b65792d37;bool;del 6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;del 6b65' +
    '79;has 6c6f6e6765722d6b65792d37;set ff00 ;close;keys;bool;has 6b65' +
    '79;len;keys;bool',
     '_gdbm|None|False|KeyError L300:28af73996b9b4545b2102e4f1025222d|Ke' +
    'yError x6b6579|False|ok|ok|_gdbm.error 0: GDBM object has already ' +
    'been closed|_gdbm.error 0: GDBM object has already been closed|_gd' +
    'bm.error 0: GDBM object has already been closed|_gdbm.error 0: GDB' +
    'M object has already been closed|_gdbm.error 0: GDBM object has al' +
    'ready been closed|_gdbm.error 0: GDBM object has already been clos' +
    'ed'),
    ('open any n;keys;keys;files;keys;get 6b0a;set 61 000a0a0a62*200;del' +
    ' 6b6579;del 62;set 22 62000a0a61*1000;set 22 ff61ff0a62*200;del 6b' +
    '6579;keys;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e;set 62 ff;which;set  ;len;keys;bool',
     '_gdbm|||gdb||KeyError x6b0a|ok|KeyError x6b6579|KeyError x62|ok|ok' +
    '|KeyError x6b6579|x61,x22|False|ok|dbm.gnu|ok|4|x61,x22,x62,x|True'),
    ('open any r;set 712778 ffffff0a00*1000;keys;keys;files;set 6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0' +
    '061ff000a*200;getor 5c;set ff00 62;get ;set 5c 6200620000*6;del 22' +
    ';keys;files;getor 5c;get 6c6f6e6765722d6b65792d37;set 5c 006100616' +
    '1*40;len;default 636166c3a9 620a62000a*40;get 6c6f6e6765722d6b6579' +
    '2d37;set ff00 6162620062;set 61 0a0a0a0061*200;del 6b0a;set 636166' +
    'c3a9 0a62610000;len;keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen||noopen|noopen|noopen|noopen|no' +
    'open|noopen|noopen||noopen|noopen|noopen|noopen|noopen|noopen|noop' +
    'en|noopen|noopen|noopen|noopen|noopen|noopen'),
    ('open any n;len;set 6b6579 ff0aff6100*1000;default ff00 000a0062ff*' +
    '40;default 22 ffff620061*6;set ff00 0000006162*200;keys;set 22 ;se' +
    't 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e ff00006162*1000;len;del 636166c3a9;set 6b0a 61ff0a0aff*40' +
    ';len;bool;default 22 ;len;keys;bool',
     '_gdbm|0|ok|L200:5d5dfdfe5b1dad7a48d47b6ca56b9e2e|xffff620061ffff62' +
    '0061ffff620061ffff620061ffff620061ffff620061|ok|xff00,x22,x6b6579|' +
    'ok|ok|4|KeyError x636166c3a9|ok|5|True|x|5|x6b0a,xff00,x22,x6b6579' +
    ',L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;set 22 6162616161;set 636166c3a9 6261ff0000*6;bool;set ' +
    '6b0a 0000626200;set  62ff006262*1000;set 61 62ff616262*1000;getor ' +
    ';set 22 620a610a0a*1000;del 6b0a;which;which;set 61 ff;set 6b6579 ' +
    '626262ffff*200;default 5c 610061ff0a*6;which;set ff00 000aff0a0a;w' +
    'hich;getor 636166c3a9;files;which;has 6b6579;files;which;set 61 00' +
    ';set 636166c3a9 000062000a*40;len;keys;bool',
     '_gdbm|ok|ok|True|ok|ok|ok|L5000:521fc3bda983d9edf3c3edb142446c6e|o' +
    'k|ok|dbm.gnu|dbm.gnu|ok|ok|x610061ff0a610061ff0a610061ff0a610061ff' +
    '0a610061ff0a610061ff0a|dbm.gnu|ok|dbm.gnu|x6261ff00006261ff0000626' +
    '1ff00006261ff00006261ff00006261ff0000|gdb|dbm.gnu|True|gdb|dbm.gnu' +
    '|ok|ok|7|x61,xff00,x22,x,x6b6579,x5c,x636166c3a9|True'),
    ('open any c;getor 6b0a;files;set 6c6f6e6765722d6b65792d37 ;del 5c;o' +
    'pen any w;set ff00 620a0a0000*6;set 636166c3a9 0a00ff000a*200;set ' +
    '62 610affff00*40;keys;files;open any r;len;keys;bool',
     '_gdbm|None|gdb|ok|KeyError x5c|_gdbm|ok|ok|ok|x6c6f6e6765722d6b657' +
    '92d37,xff00,x62,x636166c3a9|gdb|_gdbm|4|x6c6f6e6765722d6b65792d37,' +
    'xff00,x62,x636166c3a9|True'),
    ('open any c;del ;default 6b0a ;del ff00;del 6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 62 6162ff0a0' +
    '0*200;set 636166c3a9 ff62ff6261*6;del 62;len;set 6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ;which;has' +
    ' 6b6579;len;set 5c 00;set  0a0a61610a*1000;keys;del 6c6f6e6765722d' +
    '6b65792d37;keys;keys;set 61 620a0aff0a;set 5c 0a;getor 5c;del ;set' +
    ' 6b6579 62ff61ff61*6;del 6b0a;has 712778;len;keys;bool',
     '_gdbm|KeyError x|x|KeyError xff00|KeyError L300:28af73996b9b4545b2' +
    '102e4f1025222d|ok|ok|ok|2|ok|dbm.gnu|False|3|ok|ok|x6b0a,x,x5c,x63' +
    '6166c3a9,L300:28af73996b9b4545b2102e4f1025222d|KeyError x6c6f6e676' +
    '5722d6b65792d37|x6b0a,x,x5c,x636166c3a9,L300:28af73996b9b4545b2102' +
    'e4f1025222d|x6b0a,x,x5c,x636166c3a9,L300:28af73996b9b4545b2102e4f1' +
    '025222d|ok|ok|x0a|ok|ok|ok|False|5|x61,x6b6579,x5c,x636166c3a9,L30' +
    '0:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;len;default 712778 0a0aff000a*1000;getor 5c;set 6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ' +
    '6262620a00*1000;getor 22;files;bool;set 636166c3a9 ff620aff0a*40;s' +
    'et 6c6f6e6765722d6b65792d37 62610a610a*200;del 712778;len;keys;boo' +
    'l',
     '_gdbm|0|L5000:cbb53f887611a2fe31f0a00a082c8b23|None|ok|None|gdb|Tr' +
    'ue|ok|ok|ok|3|x6c6f6e6765722d6b65792d37,x636166c3a9,L300:28af73996' +
    'b9b4545b2102e4f1025222d|True'),
    ('open any n;has 6b6579;which;open any c;files;set 6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 616261ff00' +
    '*6;set 62 6162610a0a*40;del ff00;has 6b0a;has ;len;set 6c6f6e67657' +
    '22d6b65792d37 000a0a6262*6;open any c;set 62 62;del ;getor 6b0a;de' +
    'l 61;set 6b0a 610062ff0a*1000;del 6b6579;set 62 0062000a0a*40;del ' +
    'ff00;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e ff0000610a*6;default 22 ;len;len;keys;bool',
     '_gdbm|False|dbm.gnu|_gdbm|gdb|ok|ok|KeyError xff00|False|False|2|o' +
    'k|_gdbm|ok|KeyError x|None|KeyError x61|ok|KeyError x6b6579|ok|Key' +
    'Error xff00|ok|x|5|5|x6c6f6e6765722d6b65792d37,x6b0a,x22,x62,L300:' +
    '28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;default 22 00610a610a*1000;has 6b6579;files;getor 71277' +
    '8;set  6262610061*200;files;set 62 ff620aff0a*6;del 6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;files;d' +
    'el 5c;which;open any n;del 61;del 62;has 22;len;len;set 6c6f6e6765' +
    '722d6b65792d37 6262ff0061*40;getor 6c6f6e6765722d6b65792d37;files;' +
    'len;keys;bool',
     '_gdbm|L5000:67eb0356cda00706942132d085e7a6c1|False|gdb|None|ok|gdb' +
    '|ok|KeyError L300:28af73996b9b4545b2102e4f1025222d|gdb|KeyError x5' +
    'c|dbm.gnu|_gdbm|KeyError x61|KeyError x62|False|0|0|ok|L200:4127f2' +
    '3366e1ac3b162755903d86afcd|gdb|1|x6c6f6e6765722d6b65792d37|True'),
    ('open any n;has 61;which;set ff00 ff;files;getor 712778;default 6c6' +
    'f6e6765722d6b65792d37 620a000a00*6;which;set ff00 ff62ff6261*200;d' +
    'el 6c6f6e6765722d6b65792d37;getor ;len;len;keys;bool',
     '_gdbm|False|dbm.gnu|ok|gdb|None|x620a000a00620a000a00620a000a00620' +
    'a000a00620a000a00620a000a00|dbm.gnu|ok|ok|None|1|1|xff00|True'),
    ('open any c;del 636166c3a9;get 6b6579;set 6b0a 6100000000;set 71277' +
    '8 ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e 00;del 5c;set 6b6579 62000a620a;len;open any r;keys;' +
    'files;len;keys;bool',
     '_gdbm|KeyError x636166c3a9|KeyError x6b6579|ok|ok|ok|KeyError x5c|' +
    'ok|4|_gdbm|x6b0a,x712778,x6b6579,L300:28af73996b9b4545b2102e4f1025' +
    '222d|gdb|4|x6b0a,x712778,x6b6579,L300:28af73996b9b4545b2102e4f1025' +
    '222d|True'),
    ('open any c;set 5c 0062006200*6;set 636166c3a9 0a;open any n;close;' +
    'keys;set 62 0a0a6262ff*40;del 6b0a;set 6b0a 00ff0aff61;del 5c;len;' +
    'open any w;default 6b0a 0a;which;len;keys;bool',
     '_gdbm|ok|ok|_gdbm|ok|_gdbm.error 0: GDBM object has already been c' +
    'losed|_gdbm.error 0: GDBM object has already been closed|_gdbm.err' +
    'or 0: GDBM object has already been closed|_gdbm.error 0: GDBM obje' +
    'ct has already been closed|_gdbm.error 0: GDBM object has already ' +
    'been closed|_gdbm.error 0: GDBM object has already been closed|_gd' +
    'bm|x0a|dbm.gnu|1|x6b0a|True'),
    ('open any c;bool;which;which;set  000a0aff62*6;set 6b0a 0a;del 62;s' +
    'et 22 0a0a000aff*1000;close;default 61 62;keys;default 5c 0affff00' +
    '00*40;set 6b6579 ;set 6b0a ff62626161*40;has 6b6579;open any c;set' +
    ' 6b0a 000a620a61*1000;set 6b6579 0a620aff62;getor ;set 62 61ff0a0a' +
    '61;getor 62;len;keys;bool',
     '_gdbm|False|dbm.gnu|dbm.gnu|ok|ok|KeyError x62|ok|ok|_gdbm.error 0' +
    ': GDBM object has already been closed|_gdbm.error 0: GDBM object h' +
    'as already been closed|_gdbm.error 0: GDBM object has already been' +
    ' closed|_gdbm.error 0: GDBM object has already been closed|_gdbm.e' +
    'rror 0: GDBM object has already been closed|_gdbm.error 0: GDBM ob' +
    'ject has already been closed|_gdbm|ok|ok|x000a0aff62000a0aff62000a' +
    '0aff62000a0aff62000a0aff62000a0aff62|ok|x61ff0a0a61|5|x6b0a,x22,x6' +
    '2,x,x6b6579|True'),
    ('open any c;set 22 ;getor 61;get 636166c3a9;bool;open any n;del ff0' +
    '0;len;keys;bool',
     '_gdbm|ok|None|KeyError x636166c3a9|True|_gdbm|KeyError xff00|0||Fa' +
    'lse'),
    ('open any c;set 636166c3a9 0a000a0a62;set  62;bool;get 712778;set 6' +
    '1 0a0a0aff61;keys;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e 6262ff6262*40;del 22;get 5c;set 22 ff' +
    '0a626162*6;del 6c6f6e6765722d6b65792d37;default 636166c3a9 ;set 71' +
    '2778 0a;which;which;has 6b0a;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;has 6b6579;bool;set 6c6f' +
    '6e6765722d6b65792d37 6261620a61;getor 22;getor 636166c3a9;len;keys' +
    ';bool',
     '_gdbm|ok|ok|True|KeyError x712778|ok|x61,x,x636166c3a9|ok|KeyError' +
    ' x22|KeyError x5c|ok|KeyError x6c6f6e6765722d6b65792d37|x0a000a0a6' +
    '2|ok|dbm.gnu|dbm.gnu|False|L200:6c002836f1aa130586ae011cd216f1bf|F' +
    'alse|True|ok|xff0a626162ff0a626162ff0a626162ff0a626162ff0a626162ff' +
    '0a626162|x0a000a0a62|7|x6c6f6e6765722d6b65792d37,x61,x22,x,x712778' +
    ',x636166c3a9,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;has ff00;files;has 6b0a;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 6100620a62*40;set 6b' +
    '6579 00ff000a62*40;set 636166c3a9 ;keys;del 712778;getor 6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;ge' +
    'tor 5c;open any w;set 61 62;set 62 62;keys;set 61 0a0061ff00*200;w' +
    'hich;keys;len;keys;bool',
     '_gdbm|False|gdb|False|ok|ok|ok|x6b6579,x636166c3a9,L300:28af73996b' +
    '9b4545b2102e4f1025222d|KeyError x712778|L200:322848d6ec3704042c494' +
    '44c73938466|None|_gdbm|ok|ok|x61,x62,x6b6579,x636166c3a9,L300:28af' +
    '73996b9b4545b2102e4f1025222d|ok|dbm.gnu|x61,x62,x6b6579,x636166c3a' +
    '9,L300:28af73996b9b4545b2102e4f1025222d|5|x61,x62,x6b6579,x636166c' +
    '3a9,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any r;del ;set 636166c3a9 62616262ff;set 5c 62;set  0a0061006' +
    '1*40;len;del 61;get 6b6579;default ff00 ff0a006100*6;set 22 ;len;f' +
    'iles;set 6b6579 61;get 6c6f6e6765722d6b65792d37;del ff00;bool;len;' +
    'keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noo' +
    'pen|noopen|noopen||noopen|noopen|noopen|noopen|noopen|noopen|noope' +
    'n'),
    ('open any c;del 636166c3a9;keys;default 22 00610a0a62*40;set 5c 616' +
    '2000a00*1000;get 6b6579;set 636166c3a9 6261ffff00*1000;default 6b0' +
    'a 6161626261;set 712778 00ff62620a;has 61;which;del ;set 61 ff000a' +
    '6261*1000;del 5c;del 22;del 5c;default ff00 6162616161*40;len;keys' +
    ';bool',
     '_gdbm|KeyError x636166c3a9||L200:d83be912182bbbb0ea84db9a04895259|' +
    'ok|KeyError x6b6579|ok|x6161626261|ok|False|dbm.gnu|KeyError x|ok|' +
    'ok|ok|KeyError x5c|L200:7b5cd01c5fa925907514c5489e2c0c9c|5|x6b0a,x' +
    '61,xff00,x712778,x636166c3a9|True'),
    ('open any r;which;keys;get 6b0a;keys;open any c;set 62 ff610a62ff*4' +
    '0;has 6c6f6e6765722d6b65792d37;files;set 636166c3a9 0061620000*100' +
    '0;has 6b0a;set 6b6579 6200620061*6;which;which;get ;set 5c 61;len;' +
    'keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|None|noopen|noopen|noopen|_gdbm|ok|False|gdb|ok|Fals' +
    'e|ok|dbm.gnu|dbm.gnu|KeyError x|ok|4|x62,x6b6579,x5c,x636166c3a9|T' +
    'rue'),
    ('open any c;open any c;getor 62;len;get 61;getor 636166c3a9;set ff0' +
    '0 610a616261*1000;open any w;len;keys;bool',
     '_gdbm|_gdbm|None|0|KeyError x61|None|ok|_gdbm|1|xff00|True'),
    ('open any r;set 6b0a ;open any r;len;del 61;set 5c 0a62ff0062*6;get' +
    'or 62;set 5c 61ff6262ff*40;len;keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|dbm.error 0: db file doesn''t exist; use ''c''' +
    ' or ''n'' flag to create a new db|noopen|noopen|noopen|noopen|noop' +
    'en|noopen|noopen|noopen'),
    ('open any r;has 636166c3a9;set 712778 00;len;which;set 712778 0aff0' +
    '00a62*40;keys;set 6b6579 626262000a*6;set 6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 000a0a620a*1000;g' +
    'et 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e ff610a0a61*200;which;has 6b6579;set 712778 61' +
    'ffff6200;which;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e;set 6c6f6e6765722d6b65792d37 ;del 61;get' +
    ' 6b0a;len;keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen|None|noopen|noopen|noopen|noope' +
    'n|noopen|noopen|None|noopen|noopen|None|noopen|noopen|noopen|noope' +
    'n|noopen|noopen|noopen'),
    ('open any n;default 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e 62616100ff;getor ;bool;set  620a0a00ff*4' +
    '0;set 712778 ff000a0000*1000;del 5c;set 6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff61ffff62*6;get 22' +
    ';len;len;keys;bool',
     '_gdbm|x62616100ff|None|True|ok|ok|KeyError x5c|ok|KeyError x22|3|3' +
    '|x,x712778,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any r;has 61;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e 62620aff00;bool;set 712778 ;del 62;se' +
    't 62 610aff0a61;files;set 6b0a 00;set 22 0a0aff0aff*1000;default  ' +
    '6262610aff*40;files;open any n;default 6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff61ff0000*1000;bool' +
    ';getor 6c6f6e6765722d6b65792d37;files;default 6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff0a0a6161*10' +
    '00;getor 6b0a;set 712778 0a62ffff62;set 6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff6100ff0a*40;set 2' +
    '2 61;default 61 0a0a616100*40;set 22 ff620a6100*1000;set  62;len;k' +
    'eys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen|noopen|noopen|noopen||noopen|no' +
    'open|noopen||_gdbm|L5000:91333937df37f1b986ef2d2861634773|True|Non' +
    'e|gdb|L5000:91333937df37f1b986ef2d2861634773|None|ok|ok|ok|L200:6d' +
    'e123db9912636a2a65ca8f82eedf3d|ok|ok|5|x61,x22,x,x712778,L300:28af' +
    '73996b9b4545b2102e4f1025222d|True'),
    ('open any c;del 6b6579;set ff00 ;bool;has 5c;getor ff00;open any w;' +
    'len;len;open any c;set  000a0a610a*1000;default 61 ;open any r;len' +
    ';set 6c6f6e6765722d6b65792d37 0000ffffff;has 712778;len;open any w' +
    ';set 5c ;set 6c6f6e6765722d6b65792d37 ff000a0061*6;len;keys;bool',
     '_gdbm|KeyError x6b6579|ok|True|False|x|_gdbm|1|1|_gdbm|ok|x|_gdbm|' +
    '3|_gdbm.error 0: Reader can''t store|False|3|_gdbm|ok|ok|5|x6c6f6e' +
    '6765722d6b65792d37,x61,xff00,x,x5c|True'),
    ('open any n;bool;del 6c6f6e6765722d6b65792d37;set 6b0a 6200ff6200*1' +
    '000;close;bool;keys;del ff00;set 62 62;set  ;which;len;keys;bool',
     '_gdbm|False|KeyError x6c6f6e6765722d6b65792d37|ok|ok|_gdbm.error 0' +
    ': GDBM object has already been closed|_gdbm.error 0: GDBM object h' +
    'as already been closed|_gdbm.error 0: GDBM object has already been' +
    ' closed|_gdbm.error 0: GDBM object has already been closed|_gdbm.e' +
    'rror 0: GDBM object has already been closed|dbm.gnu|_gdbm.error 0:' +
    ' GDBM object has already been closed|_gdbm.error 0: GDBM object ha' +
    's already been closed|_gdbm.error 0: GDBM object has already been ' +
    'closed'),
    ('open any r;set ff00 ;default 6b6579 0a;del ff00;has 62;bool;files;' +
    'set 6c6f6e6765722d6b65792d37 0061ff0a00*1000;set 62 ;set 6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0a' +
    '61610a61*6;default 61 ;set 22 62ff620000*1000;bool;set 712778 ;len' +
    ';keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen|noopen|noopen||noopen|noopen|no' +
    'open|noopen|noopen|noopen|noopen|noopen|noopen|noopen'),
    ('open any c;has 636166c3a9;set 712778 620a61ff62*1000;set 61 ff62ff' +
    '0061*1000;files;which;del 61;keys;bool;len;which;has 712778;len;ke' +
    'ys;bool',
     '_gdbm|False|ok|ok|gdb|dbm.gnu|ok|x712778|True|1|dbm.gnu|True|1|x71' +
    '2778|True'),
    ('open any n;set ff00 0a620a610a*40;getor 61;set 62 610a0a000a;set 6' +
    'c6f6e6765722d6b65792d37 ;bool;set 6b6579 00ff610aff;set 6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 616' +
    '1616261*200;len;keys;bool',
     '_gdbm|ok|None|ok|ok|True|ok|ok|5|x6c6f6e6765722d6b65792d37,xff00,x' +
    '62,x6b6579,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any n;del 5c;set 5c ;del ff00;set 712778 61610aff62*6;bool;ge' +
    't 5c;getor 5c;open any n;keys;del ;set 6c6f6e6765722d6b65792d37 ff' +
    '0a000062;set 5c 00ffff0000*6;set ff00 6262620062;open any c;set 5c' +
    ' ff000a000a*6;len;set 636166c3a9 610a0a6162*200;has 6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set  61' +
    '620a6262*6;set 6b6579 610a62620a;default  616100ffff*200;len;keys;' +
    'bool',
     '_gdbm|KeyError x5c|ok|KeyError xff00|ok|True|x|x|_gdbm||KeyError x' +
    '|ok|ok|ok|_gdbm|ok|3|ok|False|ok|ok|x61620a626261620a626261620a626' +
    '261620a626261620a626261620a6262|6|x6c6f6e6765722d6b65792d37,xff00,' +
    'x,x6b6579,x5c,x636166c3a9|True'),
    ('open any n;len;bool;get ff00;set 61 ff;get 22;files;set 636166c3a9' +
    ' ff62610061*200;open any c;bool;default  ;set 6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 6161620a62*6;' +
    'set 712778 6162620062;has 6c6f6e6765722d6b65792d37;set ff00 61000a' +
    '6162*6;set 636166c3a9 0a610a6262*40;set 6c6f6e6765722d6b65792d37 6' +
    '20a620a61*6;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e;has 5c;get 636166c3a9;set 6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 61ff00000a' +
    '*40;set 712778 0a;len;keys;bool',
     '_gdbm|0|False|KeyError xff00|ok|KeyError x22|gdb|ok|_gdbm|True|x|o' +
    'k|ok|False|ok|ok|ok|ok|False|L200:34f349f589a6ab5ef849469339160fcf' +
    '|ok|ok|7|x6c6f6e6765722d6b65792d37,x61,xff00,x,x712778,x636166c3a9' +
    ',L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;files;files;len;set 6b6579 ff0a610a0a;files;bool;set ff' +
    '00 6200000062*1000;bool;open any c;set 712778 626262ffff*40;set 6b' +
    '0a 0000ff6262*40;files;open any c;del 62;set 62 0a61610a00;default' +
    ' 5c ;open any w;close;has 61;has ;set 6b6579 ffff620061*1000;which' +
    ';open any c;get 62;del ff00;len;keys;bool',
     '_gdbm|gdb|gdb|0|ok|gdb|True|ok|True|_gdbm|ok|ok|gdb|_gdbm|KeyError' +
    ' x62|ok|x|_gdbm|ok|_gdbm.error 0: GDBM object has already been clo' +
    'sed|_gdbm.error 0: GDBM object has already been closed|_gdbm.error' +
    ' 0: GDBM object has already been closed|dbm.gnu|_gdbm|x0a61610a00|' +
    'ok|5|x6b0a,x62,x6b6579,x712778,x5c|True'),
    ('open any n;set  ff;set 61 ;getor 5c;set ff00 0a0a00ff0a*6;set 6361' +
    '66c3a9 61;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e 6261000a00*200;bool;len;default 5c 620aff6261' +
    ';get ff00;set 6b6579 0061610a61*1000;default 6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 6261006261*200' +
    ';bool;set  61;which;set 712778 ;set 636166c3a9 00;files;del 712778' +
    ';len;set 5c ffff62ff61*200;files;set  ;files;len;keys;bool',
     '_gdbm|ok|ok|None|ok|ok|ok|True|5|x620aff6261|x0a0a00ff0a0a0a00ff0a' +
    '0a0a00ff0a0a0a00ff0a0a0a00ff0a0a0a00ff0a|ok|L1000:8cfed2c81f42af3e' +
    '254ad263600ac2b8|True|ok|dbm.gnu|ok|ok|gdb|ok|7|ok|gdb|ok|gdb|7|x6' +
    '1,xff00,x,x6b6579,x5c,x636166c3a9,L300:28af73996b9b4545b2102e4f102' +
    '5222d|True'),
    ('open any c;which;default 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 61ff000a0a*40;set 6b6579 ffff0a000' +
    'a;which;del 712778;set 6b6579 61ff0affff*200;bool;len;del ff00;del' +
    ' ff00;len;keys;bool',
     '_gdbm|dbm.gnu|L200:118897b7f91e29529b7545dc89a44355|ok|dbm.gnu|Key' +
    'Error x712778|ok|True|2|KeyError xff00|KeyError xff00|2|x6b6579,L3' +
    '00:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;set ff00 62610a0a00*40;set ff00 0a62ff0000*40;open any ' +
    'n;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e 62;getor 5c;len;del ;which;set 6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ;len;keys;bool',
     '_gdbm|ok|ok|_gdbm|ok|None|1|KeyError x|dbm.gnu|ok|1|L300:28af73996' +
    'b9b4545b2102e4f1025222d|True'),
    ('open any n;default 6b6579 ;has 62;open any n;keys;set 22 626261000' +
    'a*200;set ff00 ff6262ff62*1000;has 712778;which;default 6b0a 61620' +
    'affff;set 5c 61ff620a00*200;get 6c6f6e6765722d6b65792d37;which;set' +
    ' 62 ;set 6b6579 62;del 62;del ff00;default 61 6100000a62;set 6c6f6' +
    'e6765722d6b65792d37 ;len;keys;bool',
     '_gdbm|x|False|_gdbm||ok|ok|False|dbm.gnu|x61620affff|ok|KeyError x' +
    '6c6f6e6765722d6b65792d37|dbm.gnu|ok|ok|ok|ok|x6100000a62|ok|6|x6c6' +
    'f6e6765722d6b65792d37,x6b0a,x61,x22,x6b6579,x5c|True'),
    ('open any r;getor 5c;set 712778 ;set 5c 61;default 6b0a ff0a0a6200*' +
    '1000;set 61 ;keys;del ;set 712778 620a616200*6;close;bool;files;le' +
    'n;keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen|noopen|noopen|noopen|noopen|noo' +
    'pen|noopen|noopen||noopen|noopen|noopen'),
    ('open any n;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e 62ff626262;keys;set 6b6579 ;set 6b0a 0000626' +
    '200*6;len;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e ff6161610a*6;getor 61;get 712778;del 6c6f6e67' +
    '65722d6b65792d37;keys;set 62 0a61ff0aff;has 6b6579;has ;files;file' +
    's;len;keys;bool',
     '_gdbm|ok|L300:28af73996b9b4545b2102e4f1025222d|ok|ok|3|ok|None|Key' +
    'Error x712778|KeyError x6c6f6e6765722d6b65792d37|x6b0a,x6b6579,L30' +
    '0:28af73996b9b4545b2102e4f1025222d|ok|True|False|gdb|gdb|4|x6b0a,x' +
    '62,x6b6579,L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any n;getor 636166c3a9;has 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;which;bool;set 5c ff0a6100f' +
    'f*200;has ff00;len;getor 5c;bool;set 22 00;which;set 61 ff610a0000' +
    '*6;which;keys;set 6b0a 6262ff0a00*6;set 61 6162ff0a62*200;len;keys' +
    ';bool',
     '_gdbm|None|False|dbm.gnu|False|ok|False|1|L1000:10ebb9ad5316e95aa0' +
    '3fed8f2f919c05|True|ok|dbm.gnu|ok|dbm.gnu|x61,x22,x5c|ok|ok|4|x6b0' +
    'a,x61,x22,x5c|True'),
    ('open any c;set ff00 61;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff61620aff;bool;has 6b6579;del f' +
    'f00;len;open any c;set  6261620a62*40;del 5c;files;set 5c 00616100' +
    'ff*200;set ff00 0a0061ff0a*6;getor 22;close;keys;getor 6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;file' +
    's;del 6b6579;set 5c ffff62610a*1000;get 22;get 62;getor 22;which;s' +
    'et ff00 ffff006161*1000;keys;files;len;keys;bool',
     '_gdbm|ok|ok|True|False|ok|1|_gdbm|ok|KeyError x5c|gdb|ok|ok|None|o' +
    'k|_gdbm.error 0: GDBM object has already been closed|_gdbm.error 0' +
    ': GDBM object has already been closed|gdb|_gdbm.error 0: GDBM obje' +
    'ct has already been closed|_gdbm.error 0: GDBM object has already ' +
    'been closed|_gdbm.error 0: GDBM object has already been closed|_gd' +
    'bm.error 0: GDBM object has already been closed|_gdbm.error 0: GDB' +
    'M object has already been closed|dbm.gnu|_gdbm.error 0: GDBM objec' +
    't has already been closed|_gdbm.error 0: GDBM object has already b' +
    'een closed|gdb|_gdbm.error 0: GDBM object has already been closed|' +
    '_gdbm.error 0: GDBM object has already been closed|_gdbm.error 0: ' +
    'GDBM object has already been closed'),
    ('open any n;set 6b6579 ;set  0affff620a*6;set 636166c3a9 ffff6161ff' +
    ';set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e 620a00ff61;keys;open any n;set 6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 62000000ff*200;s' +
    'et 5c 62;set 5c 00ff61620a*40;len;len;keys;bool',
     '_gdbm|ok|ok|ok|ok|x,x6b6579,x636166c3a9,L300:28af73996b9b4545b2102' +
    'e4f1025222d|_gdbm|ok|ok|ok|2|2|x5c,L300:28af73996b9b4545b2102e4f10' +
    '25222d|True'),
    ('open any n;keys;len;bool;set ff00 6200626100;getor 22;set 62 00;se' +
    't 5c 0a;set 636166c3a9 6162626162;set 636166c3a9 ;set  ff0a62ff0a*' +
    '200;set 6c6f6e6765722d6b65792d37 ff;default 636166c3a9 62ff626200;' +
    'set 5c ff0000ffff*6;get ;set 636166c3a9 0a000a0a61*200;files;which' +
    ';set 5c ff;del 6c6f6e6765722d6b65792d37;set 636166c3a9 0a61ff610a*' +
    '40;len;keys;bool',
     '_gdbm||0|False|ok|None|ok|ok|ok|ok|ok|ok|x|ok|L1000:dc57bd71064065' +
    '678be2a42a690fbeb9|ok|gdb|dbm.gnu|ok|ok|ok|5|xff00,x62,x,x5c,x6361' +
    '66c3a9|True'),
    ('open any c;set ff00 ;which;has 712778;set 6b6579 616261ff00*200;se' +
    't 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e ff62000a00*1000;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;getor 5c;get 5c;len;keys;bool',
     '_gdbm|ok|dbm.gnu|False|ok|ok|ok|None|KeyError x5c|2|xff00,x6b6579|' +
    'True'),
    ('open any n;set 5c 0a6100ff61*200;set 636166c3a9 0a62620a00*6;bool;' +
    'keys;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e;set 6b0a ;del 6b6579;set 6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 620000000a*1000;se' +
    't  610a616262*200;getor 6b6579;set 6b6579 ff0061620a*40;set 636166' +
    'c3a9 ;has 22;files;which;has 22;set 6b6579 62;len;keys;bool',
     '_gdbm|ok|ok|True|x5c,x636166c3a9|KeyError L300:28af73996b9b4545b21' +
    '02e4f1025222d|ok|KeyError x6b6579|ok|ok|None|ok|ok|False|gdb|dbm.g' +
    'nu|False|ok|6|x6b0a,x,x6b6579,x5c,x636166c3a9,L300:28af73996b9b454' +
    '5b2102e4f1025222d|True'),
    ('open any c;keys;del 61;set 5c ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e 0a0affff00*6;del 5c;keys' +
    ';open any r;set 62 00ffff0061*6;del 636166c3a9;len;keys;bool',
     '_gdbm||KeyError x61|ok|ok|ok|L300:28af73996b9b4545b2102e4f1025222d' +
    '|_gdbm|_gdbm.error 0: Reader can''t store|_gdbm.error 0: Reader ca' +
    'n''t delete|1|L300:28af73996b9b4545b2102e4f1025222d|True'),
    ('open any c;set 5c 0aff0a00ff;set 62 00ffffff62*1000;set 62 00610a0' +
    'aff*200;open any w;set 636166c3a9 61;del 22;files;set ff00 ;getor ' +
    '22;has 5c;default 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e ffff610a62*6;bool;files;del 6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;files;' +
    'files;which;set 22 0aff000062*1000;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 6b0a ff;set 6b0a' +
    ' 610aff6100*1000;get 6b0a;has ff00;del 62;set  006162610a*200;len;' +
    'keys;bool',
     '_gdbm|ok|ok|ok|_gdbm|ok|KeyError x22|gdb|ok|None|True|xffff610a62f' +
    'fff610a62ffff610a62ffff610a62ffff610a62ffff610a62|True|gdb|ok|gdb|' +
    'gdb|dbm.gnu|ok|KeyError L300:28af73996b9b4545b2102e4f1025222d|ok|o' +
    'k|L5000:ba5da7e13ec1e3fd6a777809cc7ddeb7|True|ok|ok|6|x6b0a,xff00,' +
    'x22,x,x5c,x636166c3a9|True'),
    ('open any c;del 5c;keys;del ;set 636166c3a9 000061ff61*200;files;ge' +
    'tor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e;del 5c;getor 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;keys;has ff00;which;open any n;keys' +
    ';del 636166c3a9;del ff00;files;del 22;default  ffff0a0062;which;ge' +
    'tor 22;len;keys;bool',
     '_gdbm|KeyError x5c||KeyError x|ok|gdb|None|KeyError x5c|None|x6361' +
    '66c3a9|False|dbm.gnu|_gdbm||KeyError x636166c3a9|KeyError xff00|gd' +
    'b|KeyError x22|xffff0a0062|dbm.gnu|None|1|x|True'),
    ('open any n;keys;del 22;del 62;len;open any c;has 5c;get ;set 6c6f6' +
    'e6765722d6b65792d37 000aff0a00;set 62 61;get 6b6579;len;files;set ' +
    '712778 620a620062*40;len;keys;bool',
     '_gdbm||KeyError x22|KeyError x62|0|_gdbm|False|KeyError x|ok|ok|Ke' +
    'yError x6b6579|2|gdb|ok|3|x6c6f6e6765722d6b65792d37,x62,x712778|Tr' +
    'ue'),
    ('open any r;len;get 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e;open any r;files;open any n;len;has 62;l' +
    'en;getor 636166c3a9;set 636166c3a9 ;open any n;set 62 0a62626100;g' +
    'etor 5c;del 6c6f6e6765722d6b65792d37;keys;which;len;keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|dbm.error 0: db file doesn''t exist; u' +
    'se ''c'' or ''n'' flag to create a new db||_gdbm|0|False|0|None|ok' +
    '|_gdbm|ok|None|KeyError x6c6f6e6765722d6b65792d37|x62|dbm.gnu|1|x6' +
    '2|True'),
    ('open any r;set 712778 61ffffff0a*1000;set 22 ;default 6b0a 0a62626' +
    '1ff*40;open any c;set ff00 626200ff61;files;keys;set 636166c3a9 ;s' +
    'et 5c ;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e 62ff6161ff*40;len;get 62;has 712778;set  0061626' +
    '162;which;len;keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db|noopen|noopen|noopen|_gdbm|ok|gdb|xff00|ok|ok|ok|4|K' +
    'eyError x62|False|ok|dbm.gnu|5|xff00,x,x5c,x636166c3a9,L300:28af73' +
    '996b9b4545b2102e4f1025222d|True'),
    ('open any c;files;len;which;keys;has ;del 6b6579;has 62;bool;files;' +
    'get 636166c3a9;del 5c;bool;set 61 000a0a6261*200;del 6b6579;del 6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e;has ;set 61 006162ff0a*200;len;keys;bool',
     '_gdbm|gdb|0|dbm.gnu||False|KeyError x6b6579|False|False|gdb|KeyErr' +
    'or x636166c3a9|KeyError x5c|False|ok|KeyError x6b6579|KeyError L30' +
    '0:28af73996b9b4545b2102e4f1025222d|False|ok|1|x61|True'),
    ('open any c;which;open any w;has 5c;get 6b6579;set 6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e ff0a62616' +
    '2*1000;default  6261616162*6;set 22 6261626200*200;which;which;key' +
    's;default 61 6262006162*6;del 6b6579;getor ff00;set 62 00;bool;del' +
    ' 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e;getor 636166c3a9;default 712778 ff;len;len;keys;bool',
     '_gdbm|dbm.gnu|_gdbm|False|KeyError x6b6579|ok|x6261616162626161616' +
    '26261616162626161616262616161626261616162|ok|dbm.gnu|dbm.gnu|x22,x' +
    ',L300:28af73996b9b4545b2102e4f1025222d|x62620061626262006162626200' +
    '6162626200616262620061626262006162|KeyError x6b6579|None|ok|True|o' +
    'k|None|xff|5|5|x61,x22,x62,x,x712778|True'),
    ('open any n;get 22;set 61 0061610062*6;set 22 ;len;set 6b0a ff0afff' +
    'f62*200;len;keys;bool',
     '_gdbm|KeyError x22|ok|ok|2|ok|3|x6b0a,x61,x22|True'),
    ('open any c;files;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e ff0a62ff62*40;del ;set  ff6161ff0a;whi' +
    'ch;set 22 0a62610000*6;len;keys;bool',
     '_gdbm|gdb|ok|KeyError x|ok|dbm.gnu|ok|3|x22,x,L300:28af73996b9b454' +
    '5b2102e4f1025222d|True'),
    ('open any r;files;default 22 006262ff61*200;set ff00 0a0a61ff00*200' +
    ';get 61;get 6c6f6e6765722d6b65792d37;del 5c;set 22 ;open any n;set' +
    ' 6b0a ff0a620a00*1000;bool;set 22 610a0a0a61*200;bool;getor 6c6f6e' +
    '6765722d6b65792d37;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6' +
    'e6e6e6e6e6e6e6e6e6e6e6e6e6e6e;set 5c 620aff0062*200;bool;files;key' +
    's;set 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e ff62616162*200;keys;del 61;set 6b6579 00ff610000;len;' +
    'keys;bool',
     'dbm.error 0: db file doesn''t exist; use ''c'' or ''n'' flag to cr' +
    'eate a new db||noopen|noopen|noopen|noopen|noopen|noopen|_gdbm|ok|' +
    'True|ok|True|None|KeyError L300:28af73996b9b4545b2102e4f1025222d|o' +
    'k|True|gdb|x6b0a,x22,x5c|ok|x6b0a,x22,x5c,L300:28af73996b9b4545b21' +
    '02e4f1025222d|KeyError x61|ok|5|x6b0a,x22,x6b6579,x5c,L300:28af739' +
    '96b9b4545b2102e4f1025222d|True'),
    ('open any c;close;del 61;del 6c6f6e6765722d6b65792d37;bool;len;has ' +
    '5c;set 61 61;set 61 000a620a62*40;set  ;len;keys;bool',
     '_gdbm|ok|_gdbm.error 0: GDBM object has already been closed|_gdbm.' +
    'error 0: GDBM object has already been closed|_gdbm.error 0: GDBM o' +
    'bject has already been closed|_gdbm.error 0: GDBM object has alrea' +
    'dy been closed|_gdbm.error 0: GDBM object has already been closed|' +
    '_gdbm.error 0: GDBM object has already been closed|_gdbm.error 0: ' +
    'GDBM object has already been closed|_gdbm.error 0: GDBM object has' +
    ' already been closed|_gdbm.error 0: GDBM object has already been c' +
    'losed|_gdbm.error 0: GDBM object has already been closed|_gdbm.err' +
    'or 0: GDBM object has already been closed'),
    ('open any c;set 61 0a;bool;bool;getor ;files;default 5c 0061000a61*' +
    '1000;set 712778 6262ff0062*1000;len;keys;bool',
     '_gdbm|ok|True|True|None|gdb|L5000:c8bb010fd1dd5052ade9393a16039ae9' +
    '|ok|3|x61,x712778,x5c|True'),
    ('open any n;set 6b6579 ff00620aff*40;has ;which;del 6b6579;getor 22' +
    ';del ;del 6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e6e' +
    '6e6e6e6e6e6e6e6e;len;del 61;files;bool;bool;len;keys;bool',
     '_gdbm|ok|False|dbm.gnu|ok|None|KeyError x|KeyError L300:28af73996b' +
    '9b4545b2102e4f1025222d|0|KeyError x61|gdb|False|False|0||False'));
