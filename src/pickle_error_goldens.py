#!/usr/bin/env python3
"""pickle_error_goldens - regenerate units/fpc/Pickle/pickle_goldens.inc.

Run with CPython 3.12 (the version the port follows):

    python3.12 src/pickle_error_goldens.py > units/fpc/Pickle/pickle_goldens.inc

Every expected value in the include file is recorded from the running
interpreter's C pickle module (pickle.loads / pickle.dumps):

* MalformedCases: hand-written malformed or hostile streams with the
  exception class name and message CPython raises, or, for streams CPython
  accepts, CPython's protocol-4 re-dump of the loaded value.
* TruncEof: for every golden stream already embedded in test_Pickle.pas
  (46 cases x protocols 0-5), the prefix lengths at which CPython raises
  EOFError('Ran out of input'); every other proper prefix raises
  UnpicklingError('pickle data was truncated') (checked here too).
* SharedCases: structures with shared subobjects (memo GET) and the
  protocol-4 dump of an unshared copy they must load equal to.
* RecursiveCases: self-referencing structures CPython can load but the
  port's tree value model cannot hold.
* ForeignCases: objects outside the port's value model (class instances,
  complex, OrderedDict, a __reduce__ that names os.system, ...).
* GlobalCases: global references with non-ASCII identifiers, dumped at
  protocols 0-5 (PicklingError below protocol 3).
"""

import argparse
import collections
import decimal
import fractions
import os
import pickle
import re
import sys
import types
import warnings

warnings.simplefilter("ignore", DeprecationWarning)

if sys.version_info[:2] != (3, 12):
    sys.stderr.write("warning: goldens are defined against CPython 3.12, "
                     "running %s\n" % sys.version.split()[0])

HERE = os.path.dirname(os.path.abspath(__file__))
TEST_PAS = os.path.join(HERE, "..", "units", "fpc", "Pickle", "test_Pickle.pas")

MALFORMED = [
    # opcode dispatch and end of input
    ("badop", b"\xff."), ("badop_ascii", b"z."), ("badop_quote", b"'."),
    ("badop_backslash", b"\\."), ("badop_after_proto", b"\x80\x04\xff"),
    ("empty", b""), ("no_stop", b"N"), ("trailing_data", b"N.xyz"),
    # STOP and the MARK fence
    ("stop_empty", b"."), ("mark_at_stop", b"(."), ("mark_left", b"N(N."),
    ("stop_mark_top", b"(N."),
    # stack underflow per opcode
    ("append_empty", b"a."), ("append_one", b"Na."), ("append_mark", b"N(a."),
    ("appends_nomark", b"e."), ("appends_only_mark", b"(e."),
    ("appends_empty_items", b"N(e."),
    ("setitem_empty", b"s."), ("setitem_mark", b"(s."), ("setitem_mark2", b"N(s."),
    ("setitems_nomark", b"u."), ("setitems_only_mark", b"(u."),
    ("additems_nomark", b"\x90."), ("additems_only_mark", b"(\x90."),
    ("tuple_nomark", b"t."), ("list_nomark", b"l."), ("dict_nomark", b"d."),
    ("frozenset_nomark", b"\x91."), ("tuple1_empty", b"\x85."),
    ("tuple1_mark", b"(\x85."), ("tuple2_short", b"N\x86."),
    ("tuple2_mark", b"(N\x86."), ("tuple3_short", b"NN\x87."),
    ("tuple_in_mark", b"K\x01(t\x86."), ("tuple2_after_lists", b"](K\x01K\x02e\x86."),
    ("pop_empty", b"0."), ("pop_mark", b"(0."), ("popmark_nomark", b"1."),
    ("dup_empty", b"2."), ("dup_mark", b"(2."),
    ("put_empty", b"p0\n."), ("put_mark", b"(p0\n."), ("binput_empty", b"q\x00."),
    ("binput_mark", b"(q\x00."), ("longbinput_empty", b"r\x00\x00\x00\x00."),
    ("memoize_empty", b"\x80\x04\x94."), ("memoize_mark", b"(\x94."),
    ("memoize_tuple_mark", b"(K\x01\x94\x86."), ("mark_memoize", b"K\x01(\x94."),
    ("reduce_empty", b"R."), ("reduce_mark", b"(R."), ("reduce_one", b")R."),
    ("readonly_empty", b"\x80\x05\x98."), ("readonly_mark", b"(\x98."),
    ("stack_global_empty", b"\x80\x04\x93."), ("stack_global_one", b"\x80\x04\x8c\x01a\x93."),
    ("build_empty", b"b."), ("build_one", b"Nb."),
    ("newobj_empty", b"\x81."), ("newobj_one", b"N\x81."),
    ("newobj_ex_two", b"NN\x92."), ("obj_nomark", b"o."), ("obj_empty", b"(o."),
    ("inst_nomark", b"iabc\nx\n."),
    # odd item counts
    ("dict_odd", b"(Nd."), ("dict_odd_dict", b"(}d."), ("setitems_odd", b"}(Nu."),
    ("setitems_odd_unhashable", b"}(K\x01]\x85K\x01u."),
    # type errors from duck-typed targets
    ("append_notlist", b"NNa."), ("append_int", b"K\x01K\x02a."),
    ("append_dict", b"}K\x01a."), ("append_set", b"\x8fK\x01a."),
    ("appends_none", b"N(K\x01e."), ("appends_int", b"K\x01(K\x01e."),
    ("appends_str", b"\x8c\x01a(K\x01e."), ("appends_dict", b"}(K\x01e."),
    ("appends_set", b"\x8f(K\x01e."),
    ("setitem_none", b"NNNs."), ("setitem_tuple", b")K\x01K\x02s."),
    ("setitem_int", b"K\x05K\x01K\x02s."), ("setitem_str", b"\x8c\x01aK\x01K\x02s."),
    ("setitem_set", b"\x8fK\x01K\x02s."), ("setitems_tuple", b")(K\x01K\x02u."),
    ("setitem_list_range", b"]K\x00K\x02s."), ("setitem_list_range1", b"]K\x01K\x02s."),
    ("setitem_list_bool", b"]\x88K\x07s."), ("setitem_list_strkey", b"]\x8c\x01aK\x02s."),
    ("setitems_list_nonekey", b"](NNu."),
    ("additems_list", b"](N\x90."), ("additems_none", b"N(K\x01\x90."),
    ("additems_str", b"\x8c\x01a(K\x01\x90."), ("additems_frozenset", b"(\x91(K\x01\x90."),
    ("additems_frozenset_empty", b"(K\x01\x91(\x90."),
    ("reduce_notcallable", b"N)R."), ("reduce_args_none", b"NNR."),
    ("reduce_args_notuple", b"cbuiltins\nlist\nNR."), ("reduce_args_first", b")NR."),
    ("newobj_cls_none", b"NN\x81."), ("obj_cls_none", b"(No."),
    ("readonly_none", b"\x80\x05N\x98."), ("readonly_int", b"\x80\x05K\x01\x98."),
    ("readonly_list", b"\x80\x05]\x98."),
    ("stack_global_ints", b"\x80\x04K\x01K\x02\x93."),
    ("stack_global_name_int", b"\x80\x04\x8c\x01aK\x02\x93."),
    ("stack_global_mod_none", b"\x80\x04N\x8c\x01a\x93."),
    # bytearray targets (extend / item assignment)
    ("bytearray_append", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00K\x01a."),
    ("bytearray_appends", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00(K\x01K\xffe."),
    ("bytearray_append_none", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00Na."),
    ("bytearray_append_256", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00M\x00\x01a."),
    ("bytearray_append_neg", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00J\xff\xff\xff\xffa."),
    ("bytearray_append_true", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00\x88a."),
    ("bytearray_append_float", b"\x80\x05\x96\x00\x00\x00\x00\x00\x00\x00\x00G?\xf0\x00\x00\x00\x00\x00\x00a."),
    ("bytearray_setitem", b"\x80\x05\x96\x01\x00\x00\x00\x00\x00\x00\x00xK\x00K\x41s."),
    ("bytearray_setitem_range", b"\x80\x05\x96\x01\x00\x00\x00\x00\x00\x00\x00xK\x01K\x41s."),
    ("bytearray_setitem_256", b"\x80\x05\x96\x01\x00\x00\x00\x00\x00\x00\x00xK\x00M\x00\x01s."),
    ("bytearray_setitem_none", b"\x80\x05\x96\x01\x00\x00\x00\x00\x00\x00\x00xK\x00Ns."),
    ("bytearray_setitem_nonekey", b"\x80\x05\x96\x01\x00\x00\x00\x00\x00\x00\x00xNK\x00s."),
    ("bytearray_readonly", b"\x80\x05\x96\x01\x00\x00\x00\x00\x00\x00\x00x\x98."),
    ("bytes_readonly", b"\x80\x05C\x01x\x98."),
    # unhashable keys and set members
    ("setitem_unhashable", b"}]K\x01s."), ("setitems_unhashable", b"}(]K\x01u."),
    ("dict_unhashable", b"(]Nd."), ("dict_unhashable_tuple", b"(K\x01]\x86Nd."),
    ("frozenset_unhashable", b"(]\x91."), ("frozenset_unhashable_tuple", b"(K\x01]\x86\x91."),
    ("frozenset_set", b"(\x8f\x91."), ("additems_unhashable", b"\x8f(]\x90."),
    ("additems_unhashable2", b"\x8f(K\x01]\x90."), ("additems_set", b"\x8f(\x8f\x90."),
    ("frozenset_dedupe", b"(K\x01K\x01K\x02\x91."), ("dict_dup_keys", b"(K\x01K\x02K\x01K\x03d."),
    # INT
    ("int_bad", b"Ixyz\n."), ("int_empty", b"I\n."), ("int_hex", b"I0x10\n."),
    ("int_octal", b"I010\n."), ("int_octal17", b"I017\n."), ("int_bad_octal", b"I08\n."),
    ("int_space", b"I 5\n."), ("int_plus", b"I+5\n."), ("int_underscore", b"I1_000\n."),
    ("int_false", b"I00\n."), ("int_true", b"I01\n."), ("int_negzero", b"I-0\n."),
    ("int_plus01", b"I+01\n."), ("int_space0", b"I 0\n."), ("int_tab1", b"I\t1\n."),
    ("int_crlf", b"I1\r\n."), ("int_trailing_space", b"I12 \n."),
    ("int_big", b"I99999999999999999999\n."), ("int_int64_over", b"I9223372036854775808\n."),
    ("int_int64_under", b"I-9223372036854775809\n."), ("int_0x", b"I0x\n."),
    ("int_minus", b"I-\n."), ("int_blank", b"I \n."), ("int_exp", b"I1e3\n."),
    ("int_0o", b"I0o17\n."), ("int_0b", b"I0b11\n."), ("int_nul", b"I1\x002\n."),
    ("int_noline", b"I5"),
    # LONG
    ("long_bad", b"Lxyz\n."), ("long_empty", b"L\n."), ("long_L_only", b"LL\n."),
    ("long_plain", b"L5\n."), ("long_suffix", b"L5L\n."), ("long_hex", b"L0x10\n."),
    ("long_neg", b"L-7L\n."), ("long_underscore", b"L1_0\n."), ("long_bad_hex", b"L0xzz\n."),
    ("long_bad_bin", b"L0b2\n."), ("long_spaces", b"L 5 \n."), ("long_space_L", b"L5 L\n."),
    ("long_minus", b"L-\n."), ("long_octal", b"L010\n."), ("long_zeros", b"L000\n."),
    ("long_double_us", b"L1__0\n."), ("long_lead_us", b"L_1\n."),
    ("long_quote", b"La'b\n."), ("long_both_quotes", b"La'\"b\n."),
    ("long1_zero", b"\x8a\x00."), ("long4_neg", b"\x8b\xff\xff\xff\xff."),
    ("long1_short", b"\x8a\x05\x01"),
    # FLOAT
    ("float_bad", b"Fxyz\n."), ("float_empty", b"F\n."), ("float_partial", b"F1.5x\n."),
    ("float_inf", b"Finf\n."), ("float_neginfinity", b"F-Infinity\n."),
    ("float_nan", b"FNaN\n."), ("float_underflow", b"F1e-500\n."), ("float_dot5", b"F.5\n."),
    ("float_5dot", b"F5.\n."), ("float_underscore", b"F1_0\n."), ("float_plusexp", b"F+1E3\n."),
    ("float_bare_e", b"F1e\n."), ("float_minus", b"F-\n."), ("float_trailing_space", b"F1.5 \n."),
    ("float_hex", b"F0x10\n."), ("float_nanx", b"Fnanx\n."), ("float_infinityx", b"Finfinityx\n."),
    ("float_leading_space", b"F 1.5\n."), ("float_overflow", b"F1e500\n."),
    ("float_leading_zeros", b"F007.25e-1\n."),
    # STRING / BINSTRING / UNICODE / BINUNICODE
    ("string_unquoted", b"Sabc\n."), ("string_mismatch", b"S'abc\"\n."),
    ("string_short", b"S'\n."), ("string_nonascii", b"S'\\xe9'\n."),
    ("string_bad_x", b"S'ab\\xZZ'\n."), ("string_trailing_bs", b"S'ab\\'\n."),
    ("string_octal", b"S'\\101\\0'\n."), ("string_unknown_escape", b"S'\\q'\n."),
    ("string_noline", b"S'abc'"),
    ("binstring_nonascii", b"U\x01\xe9."), ("binstring_neg", b"T\xff\xff\xff\xff."),
    ("binstring_short", b"T\x05\x00\x00\x00ab."), ("shortbinstring_short", b"U\x05ab."),
    ("unicode_backslash_x", b"V\\x\n."), ("unicode_backslash_n", b"Va\\nb\n."),
    ("unicode_trunc_u", b"V\\u12\n."), ("unicode_bad_u", b"V\\uzzzz\n."),
    ("unicode_trunc_mid", b"Va\\u1\n."), ("unicode_big_U", b"V\\U00110000\n."),
    ("unicode_emoji", b"V\\U0001F600\n."), ("unicode_latin1", b"Vab\xff\n."),
    ("unicode_surrogate", b"V\\ud800\n."), ("unicode_trailing_bs", b"V\\\n."),
    ("unicode_double_bs", b"V\\\\u0041\n."),
    ("binunicode_badutf8", b"X\x01\x00\x00\x00\xff."),
    ("binunicode_c3_28", b"X\x02\x00\x00\x00\xc3(."), ("binunicode_c3_end", b"X\x01\x00\x00\x00\xc3."),
    ("binunicode_surrogate", b"X\x03\x00\x00\x00\xed\xa0\x80."),
    ("binunicode_e2_82_end", b"X\x02\x00\x00\x00\xe2\x82."),
    ("binunicode_e2_82_28", b"X\x03\x00\x00\x00\xe2\x82(."),
    ("binunicode_overlong2", b"X\x02\x00\x00\x00\xc0\x80."),
    ("binunicode_overlong3", b"X\x03\x00\x00\x00\xe0\x80\x80."),
    ("binunicode_over_max", b"X\x04\x00\x00\x00\xf4\x90\x80\x80."),
    ("binunicode_f0_end", b"X\x03\x00\x00\x00\xf0\x9f\x98."),
    ("binunicode_f8", b"X\x05\x00\x00\x00ab\xf8cd."),
    ("binunicode_e2_28_mid", b"X\x04\x00\x00\x00ab\xe2(."),
    ("binunicode_cont_start", b"X\x01\x00\x00\x00\x80."),
    ("binunicode_ed_a0_end", b"X\x02\x00\x00\x00\xed\xa0."),
    ("binunicode_surrogate_bad3", b"X\x03\x00\x00\x00\xed\xa0("),
    ("binunicode_f4_8f_bad4", b"X\x04\x00\x00\x00\xf4\x8f\xbf(."),
    ("shortbinunicode_badutf8", b"\x8c\x02\xc3\x28."),
    ("binunicode_huge", b"X\xff\xff\xff\x7f."),
    ("binunicode8_huge", b"\x80\x04\x8d\xff\xff\xff\xff\xff\xff\xff\x7f."),
    ("binunicode8_over", b"\x80\x04\x8d\xff\xff\xff\xff\xff\xff\xff\xff."),
    ("binunicode8_short", b"\x8d\x00\x01\x00\x00\x00\x00\x00\x00ab."),
    # BINBYTES / BYTEARRAY8
    ("binbytes8_over", b"\x80\x04\x8e\xff\xff\xff\xff\xff\xff\xff\xff."),
    ("bytearray8_over", b"\x80\x05\x96\xff\xff\xff\xff\xff\xff\xff\xff."),
    ("binbytes8_short", b"\x80\x04\x8e\x00\x00\x01\x00\x00\x00\x00\x00abc."),
    ("bytearray8_short", b"\x80\x05\x96\x00\x00\x01\x00\x00\x00\x00\x00abc."),
    ("binbytes_short", b"B\x00\x00\x01\x00abc."), ("shortbinbytes_short", b"C\x05ab."),
    # memo
    ("get_missing", b"g5\n."), ("get_bad", b"gx\n."), ("get_empty", b"g\n."),
    ("get_negative", b"g-1\n."), ("get_leading_zero", b"g01\n."), ("get_space", b"g 0\n."),
    ("get_huge", b"g99999999999999999999\n."), ("binget_missing", b"h\x05."),
    ("longbinget_missing", b"j\x05\x00\x00\x00."), ("put_negative", b"Np-1\n."),
    ("put_text", b"Npx\n."), ("put_noarg", b"Np\n."), ("put_space", b"Np 1\n."),
    ("put_zeros", b"Np007\n."), ("put_huge", b"Np99999999999999999999\n."),
    ("put_then_mark_get", b"N(p0\n0g0\n."),
    # protocol, frames, extensions, persistent ids, buffers
    ("proto_6", b"\x80\x06N."), ("proto_99", b"\x80\x63N."), ("proto_noarg", b"\x80"),
    ("frame_overlap", b"\x80\x04\x95\x05\x00\x00\x00\x00\x00\x00\x00\x00\x95\x01\x00\x00\x00\x00\x00\x00\x00N."),
    ("frame_short", b"\x80\x04\x95\x10\x00\x00\x00\x00\x00\x00\x00N."),
    ("frame_huge", b"\x80\x04\x95\xff\xff\xff\xff\xff\xff\xff\x7fN."),
    ("frame_over", b"\x80\x04\x95\xff\xff\xff\xff\xff\xff\xff\xff."),
    ("frame_header_short", b"\x95\x01\x00"),
    ("frame_split_opcode", b"\x80\x04\x95\x02\x00\x00\x00\x00\x00\x00\x00I1\n."),
    ("frame_exact", b"\x80\x04\x95\x01\x00\x00\x00\x00\x00\x00\x00N\x95\x01\x00\x00\x00\x00\x00\x00\x00."),
    ("persid", b"Pabc\n."), ("binpersid", b"N\x51."), ("persid_noline", b"P"),
    ("ext1", b"\x82\x01."), ("ext1_zero", b"\x82\x00."), ("ext2_zero", b"\x83\x00\x00."),
    ("ext2", b"\x83\x01\x00."), ("ext4", b"\x84\x01\x00\x00\x00."),
    ("ext4_neg", b"\x84\xff\xff\xff\xff."), ("ext1_short", b"\x82"), ("ext2_short", b"\x83\x01"),
    ("next_buffer", b"\x80\x05\x97."),
    # globals
    ("global_noline", b"c\n."), ("global_empty_name", b"cmod\n\n."),
    ("global_trunc_name", b"cmod\n"), ("global_trunc_mod", b"cmod"),
    ("global_bad_utf8", b"c\xff\nx\n."), ("global_surrogate", b"c\xed\xa0\x80\nx\n."),
    ("inst_noline", b"(i\n."), ("inst_nonascii", b"(i\xc3\xa9\nx\n."),
    # BUILD with the default __setstate__ on value-model objects
    ("build_none_state", b"K\x01Nb."), ("build_dict_state", b"K\x01}b."),
    ("build_int_state", b"K\x01K\x02b."), ("build_list_dict", b"]}b."),
    ("build_list_list", b"]]b."), ("build_slotstate_empty", b"]N}\x86b."),
    ("build_slotstate_none", b"]NN\x86b."), ("build_slotstate_attr", b"]N}\x8c\x01xK\x01s\x86b."),
    ("build_slotstate_intkey", b"]N}K\x01K\x01s\x86b."), ("build_str_slotstate", b"\x8c\x01aN}\x86b."),
    ("build_then_reduce", b"(K\x01X\x03\x00\x00\x00twoNb]}R\x01."),
    # REDUCE of the builtins CPython emits, with odd arguments
    ("set_reduce_dups", b"c__builtin__\nset\n((lp0\nI1\naI1\naI2\natR."),
    ("set_reduce_unhashable", b"c__builtin__\nset\n((lp0\n(lp1\natR."),
    ("frozenset_reduce_unhashable", b"c__builtin__\nfrozenset\n((lp0\nI1\naI1\na(lp1\natR."),
    ("encode_unencodable", b"c_codecs\nencode\n(V\\u0b00\nVlatin1\ntR."),
    ("encode_unencodable_astral", b"c_codecs\nencode\n(Vab\\U0001f600\nVlatin1\ntR."),
    ("encode_unencodable_run", b"c_codecs\nencode\n(Vab\\u0100\\u0101cd\nVlatin1\ntR."),
    ("encode_unencodable_mid", b"c_codecs\nencode\n(Vab\\u0100cd\\u0101\nVlatin1\ntR."),
    # truncated fixed-size arguments
    ("binint_short", b"J\x01\x00\x00"), ("binfloat_short", b"G\x00\x00"),
    ("binint1_short", b"K"), ("binint2_short", b"M\x01"), ("binget_short", b"h"),
    ("longbinget_short", b"j\x00\x00"),
    # the states and arguments of the types of datetime
    ('datetime_date_month', b'\x80\x04cdatetime\ndate\n(C\x04\x07\xe8\r\x01tR.'),
    ('datetime_date_short', b'\x80\x04cdatetime\ndate\n(C\x03\x07\xe8\x01tR.'),
    ('datetime_date_two', b'\x80\x04cdatetime\ndate\n(C\x04\x07\xe8\x01\x01NtR.'),
    ('datetime_date_none', b'\x80\x04cdatetime\ndate\n(tR.'),
    ('datetime_date_ok', b'\x80\x04cdatetime\ndate\n(C\x04\x07\xe8\x02\x1dtR.'),
    ('datetime_date_bit', b'\x80\x04cdatetime\ndate\n(C\x04\x07\xe8\x82\x1dtR.'),
    ('datetime_time_hour', b'\x80\x04cdatetime\ntime\n(C\x06\x18\x00\x00\x00\x00\x00tR.'),
    ('datetime_time_hour2', b'\x80\x04cdatetime\ntime\n(C\x06\x98\x00\x00\x00\x00\x00tR.'),
    ('datetime_time_nil', b'\x80\x04cdatetime\ntime\n(C\x06\x01\x00\x00\x00\x00\x00NtR.'),
    ('datetime_time_tz', b'\x80\x04cdatetime\ntime\n(C\x06\x01\x00\x00\x00\x00\x00K\x03tR.'),
    ('datetime_time_none', b'\x80\x04cdatetime\ntime\n(tR.'),
    ('datetime_time_empty', b'\x80\x04cdatetime\ntime\n(C\x00tR.'),
    ('datetime_dt_month', b'\x80\x04cdatetime\ndatetime\n(C\n\x07\xe8\x8d\x01\x00\x00\x00\x00\x00\x00tR.'),
    ('datetime_dt_nil', b'\x80\x04cdatetime\ndatetime\n(C\n\x07\xe8\x81\x01\x00\x00\x00\x00\x00\x00NtR.'),
    ('datetime_dt_tz', b'\x80\x04cdatetime\ndatetime\n(C\n\x07\xe8\x81\x01\x00\x00\x00\x00\x00\x00X\x01\x00\x00\x00xtR.'),
    ('datetime_dt_three', b'\x80\x04cdatetime\ndatetime\n(C\n\x07\xe8\x81\x01\x00\x00\x00\x00\x00\x00NK\x01tR.'),
    ('datetime_dt_none', b'\x80\x04cdatetime\ndatetime\n(tR.'),
    ('datetime_dt_empty', b'\x80\x04cdatetime\ndatetime\n(C\x00tR.'),
    ('datetime_td_days', b'\x80\x04cdatetime\ntimedelta\n(J\x00\xca\x9a;K\x00K\x00tR.'),
    ('datetime_td_min', b'\x80\x04cdatetime\ntimedelta\n(J\x016e\xc4J\xff\xff\xff\xffK\x00tR.'),
    ('datetime_td_max', b'\x80\x04cdatetime\ntimedelta\n(J\xff\xc9\x9a;J\x7fQ\x01\x00J?B\x0f\x00tR.'),
    ('datetime_td_str', b'\x80\x04cdatetime\ntimedelta\n(X\x01\x00\x00\x00aK\x00K\x00tR.'),
    ('datetime_td_str3', b'\x80\x04cdatetime\ntimedelta\n(K\x00K\x00X\x01\x00\x00\x00atR.'),
    ('datetime_td_huge', b'\x80\x04cdatetime\ntimedelta\n(\x8a\t\x00\x00\x00\x00\x00\x00\x00\x00@K\x00K\x00tR.'),
    ('datetime_td_one', b'\x80\x04cdatetime\ntimedelta\n(K\x03tR.'),
    ('datetime_td_none', b'\x80\x04cdatetime\ntimedelta\n(tR.'),
    ('datetime_td_carry', b'\x80\x04cdatetime\ntimedelta\n(K\x01J\x006e\xc4\x8a\x07\x07\x80\xc6\xa4~\x8d\x03tR.'),
    ('datetime_td_carry2', b'\x80\x04cdatetime\ntimedelta\n(J\xff\xff\xff\xffJ\x7fQ\x01\x00J@B\x0f\x00tR.'),
    ('datetime_tz_int', b'\x80\x04cdatetime\ntimezone\n(K\x05tR.'),
    ('datetime_tz_day', b'\x80\x04cdatetime\ntimezone\n(cdatetime\ntimedelta\n(K\x01K\x00K\x00tRtR.'),
    ('datetime_tz_day2', b'\x80\x04cdatetime\ntimezone\n(cdatetime\ntimedelta\n(J\xff\xff\xff\xffK\x00K\x00tRtR.'),
    ('datetime_tz_far', b'\x80\x04cdatetime\ntimezone\n(cdatetime\ntimedelta\n(J\xfe\xff\xff\xffK\x03K\x04tRtR.'),
    ('datetime_tz_name', b'\x80\x04cdatetime\ntimezone\n(cdatetime\ntimedelta\n(K\x00K<K\x00tRK\x01tR.'),
    ('datetime_tz_ok', b'\x80\x04cdatetime\ntimezone\n(cdatetime\ntimedelta\n(J\xff\xff\xff\xffK\x00K\x01tRX\x00\x00\x00\x00tR.'),
]

# Streams whose CPython result depends on allocation limits or which
# CPython accepts by importing arbitrary modules are left out on purpose:
# LONG_BINPUT 0xffffffff (MemoryError), BINBYTES8/BYTEARRAY8 counts near
# 2**63 (MemoryError / 'byte string is too large'), GLOBAL of a missing
# module (ModuleNotFoundError - the port does not import).


class Unpicklable:
    """Instances reduce to os.system('...'): the classic hostile pickle."""

    def __reduce__(self):
        return (os.system, ("echo pwned",))


class Point:
    def __init__(self, x, y):
        self.x, self.y = x, y


class Slotted:
    __slots__ = ("a",)

    def __init__(self):
        self.a = 1


def foreign_values():
    sys.modules.setdefault("pickle_goldens_mod", types.ModuleType("pickle_goldens_mod"))
    mod = sys.modules["pickle_goldens_mod"]
    mod.Unpicklable, mod.Point, mod.Slotted = Unpicklable, Point, Slotted
    for c in (Unpicklable, Point, Slotted):
        c.__module__ = "pickle_goldens_mod"
    return [
        ("complex", complex(1, 2)),
        ("ordereddict", collections.OrderedDict([("a", 1)])),
        ("fraction", fractions.Fraction(1, 3)),
        ("decimal", decimal.Decimal("1.5")),
        ("range", range(3)),
        ("slice", slice(1, 2)),
        ("namespace", types.SimpleNamespace(a=1)),
        ("instance", Point(1, 2)),
        ("slotted", Slotted()),
        ("os_system_reduce", Unpicklable()),
        ("deque", collections.deque([1, 2])),
        ("defaultdict", collections.defaultdict(list, {"a": [1]})),
        ("counter", collections.Counter("aab")),
        ("type_none", type(None)),
    ]


def global_ref_values():
    """Objects CPython pickles as a bare global reference: the port loads
    them as an inert pkGlobal value (it never imports or calls)."""
    return [
        ("ellipsis", Ellipsis, "builtins", "Ellipsis"),
        ("notimplemented", NotImplemented, "builtins", "NotImplemented"),
        ("len", len, "builtins", "len"),
        ("os_system", os.system, os.system.__module__, "system"),
        ("list_type", list, "builtins", "list"),
    ]


def shared_values():
    a = [1, 2]
    d = {"k": a}
    s = "shared string " * 3
    b = b"shared bytes"
    t = (a, a)
    ba = bytearray(b"xy")
    big = [a, d, a, (d, a)]
    fs = frozenset({(1, 2)})
    return [
        ("list_twice", [a, a]),
        ("dict_values", {"x": a, "y": a}),
        ("tuple_shared", (a, a, [a])),
        ("nested", big),
        ("str_twice", [s, s, s]),
        ("bytes_twice", [b, b]),
        ("tuple_twice", [t, t]),
        ("bytearray_twice", [ba, ba]),
        ("frozenset_twice", [fs, fs]),
        ("dict_shared_dict", [d, d, {"z": d}]),
    ]


def recursive_values():
    l1 = []
    l1.append(l1)
    d1 = {}
    d1["self"] = d1
    l2 = []
    t2 = (l2,)
    l2.append(t2)
    l3 = [1]
    d3 = {"l": l3}
    l3.append(d3)
    l4 = []
    l4.extend([l4, l4])
    d5 = {}
    d5["a"] = [d5]
    return [
        ("list_self", l1),
        ("dict_self", d1),
        ("list_in_tuple_list", l2),
        ("tuple_in_list_tuple", t2),
        ("list_dict_cycle", l3),
        ("list_twice_self", l4),
        ("dict_list_cycle", d5),
    ]


def unshare(v):
    """Rebuild v with every container copied, so the dump has no GETs."""
    if isinstance(v, list):
        return [unshare(x) for x in v]
    if isinstance(v, tuple):
        return tuple(unshare(x) for x in v)
    if isinstance(v, dict):
        return {unshare(k): unshare(x) for k, x in v.items()}
    if isinstance(v, frozenset):
        return frozenset(unshare(x) for x in v)
    if isinstance(v, set):
        return {unshare(x) for x in v}
    if isinstance(v, bytearray):
        return bytearray(v)
    if isinstance(v, str):
        return "".join(list(v))
    if isinstance(v, bytes):
        return bytes(bytearray(v))
    return v


def run_loads(data):
    try:
        value = pickle.loads(data)
    except Exception as e:  # noqa: BLE001 - we record every class
        return ("err", type(e).__name__, str(e))
    if isinstance(value, memoryview):
        # READONLY_BUFFER makes a read-only memoryview; the port's
        # documented equivalent is bytes with the same content.
        value = value.tobytes()
    try:
        return ("ok", pickle.dumps(value, 4).hex())
    except Exception as e:  # noqa: BLE001
        return ("okfg", type(e).__name__, str(e))


def pas(s):
    """Pascal literal for the UTF-8 bytes of s."""
    data = s.encode("utf-8") if isinstance(s, str) else s
    if not data:
        return "''"
    out, buf = [], ""
    for byte in data:
        if 32 <= byte < 127:
            buf += "''" if byte == 39 else chr(byte)
        else:
            if buf:
                out.append("'" + buf + "'")
                buf = ""
            out.append("#%d" % byte)
    if buf:
        out.append("'" + buf + "'")
    return "".join(out)


def golden_streams():
    src = open(TEST_PAS, encoding="utf-8").read()
    arrays = re.findall(r"CaseHexP(\d): array\[0\.\.45\] of string = \((.*?)\);", src, re.S)
    streams = []
    for proto, body in arrays:
        for i, h in enumerate(re.findall(r"'([0-9a-f]*)'", body)):
            streams.append((int(proto), i, bytes.fromhex(h)))
    assert len(streams) == 276, len(streams)
    return streams


def main():
    argparse.ArgumentParser(description=__doc__.splitlines()[0]).parse_args()
    lines = []
    w = lines.append
    w("{ pickle_goldens.inc - generated by src/pickle_error_goldens.py")
    w("  from CPython %s (pickle C accelerator). Do not edit by hand. }" %
      sys.version.split()[0])
    w("")
    w("type")
    w("  TMalformedCase = record")
    w("    Name, Hex, ErrName, ErrMsg, ValueHex: string;")
    w("  end;")
    w("  TSharedCase = record")
    w("    Name: string; Proto: Integer; Hex, UnsharedHex: string;")
    w("  end;")
    w("  TStreamCase = record")
    w("    Name: string; Proto: Integer; Hex: string;")
    w("  end;")
    w("  TGlobalRefCase = record")
    w("    Name: string; Proto: Integer; Hex, Module, GlobalName: string;")
    w("  end;")
    w("  TGlobalCase = record")
    w("    Module, Name: string; Proto: Integer; Hex, ErrName, ErrMsg: string;")
    w("  end;")
    w("")

    entries = []
    for name, data in MALFORMED:
        r = run_loads(data)
        if r[0] == "ok":
            entries.append((name, data.hex(), "", "", r[1]))
        elif r[0] == "err":
            entries.append((name, data.hex(), r[1], r[2], ""))
        else:
            raise SystemExit("case %s loads to a value pickle cannot re-dump" % name)
    w("const")
    w("  MalformedCount = %d;" % len(entries))
    w("  MalformedCases: array[0..%d] of TMalformedCase = (" % (len(entries) - 1))
    for k, (name, h, en, em, vh) in enumerate(entries):
        sep = "," if k < len(entries) - 1 else ""
        w("    (Name: %s; Hex: '%s'; ErrName: '%s';" % (pas(name), h, en))
        w("     ErrMsg: %s; ValueHex: '%s')%s" % (pas(em), vh, sep))
    w("  );")
    w("")

    eof_rows = []
    for proto, i, data in golden_streams():
        eofs = []
        for n in range(len(data)):
            r = run_loads(data[:n])
            if r[1:] == ("EOFError", "Ran out of input"):
                eofs.append(n)
            elif r[1:] != ("UnpicklingError", "pickle data was truncated"):
                raise SystemExit("unexpected truncation result %r" % (r,))
        eof_rows.append(",".join(map(str, eofs)))
    w("  { TruncEof[P * 46 + I]: prefix lengths of golden stream I at")
    w("    protocol P that raise EOFError('Ran out of input'); every")
    w("    other proper prefix raises UnpicklingError('pickle data was")
    w("    truncated'). }")
    w("  TruncEof: array[0..%d] of string = (" % (len(eof_rows) - 1))
    for k, row in enumerate(eof_rows):
        w("    '%s'%s" % (row, "," if k < len(eof_rows) - 1 else ""))
    w("  );")
    w("")

    shared = []
    for name, value in shared_values():
        flat = pickle.dumps(unshare(value), 4)
        for proto in range(6):
            data = pickle.dumps(value, proto)
            assert pickle.loads(data) == value
            shared.append((name, proto, data.hex(), flat.hex()))
    w("  SharedCount = %d;" % len(shared))
    w("  SharedCases: array[0..%d] of TSharedCase = (" % (len(shared) - 1))
    for k, (name, proto, h, fh) in enumerate(shared):
        w("    (Name: %s; Proto: %d; Hex: '%s';" % (pas(name), proto, h))
        w("     UnsharedHex: '%s')%s" % (fh, "," if k < len(shared) - 1 else ""))
    w("  );")
    w("")

    for title, values in (("Recursive", recursive_values()), ("Foreign", foreign_values())):
        rows = []
        for name, value in values:
            for proto in range(6):
                try:
                    data = pickle.dumps(value, proto)
                except Exception:  # noqa: BLE001 - e.g. slots below proto 2
                    continue
                if title == "Recursive":
                    # CPython itself rebuilds the cycle. (Foreign streams
                    # are never loaded here: one of them calls os.system.)
                    assert repr(pickle.loads(data)) == repr(value)
                rows.append((name, proto, data.hex()))
        w("  %sCount = %d;" % (title, len(rows)))
        w("  %sCases: array[0..%d] of TStreamCase = (" % (title, len(rows) - 1))
        for k, (name, proto, h) in enumerate(rows):
            w("    (Name: %s; Proto: %d; Hex: '%s')%s" %
              (pas(name), proto, h, "," if k < len(rows) - 1 else ""))
        w("  );")
        w("")

    refs = []
    for name, value, modname, gname in global_ref_values():
        for proto in range(6):
            refs.append((name, proto, pickle.dumps(value, proto).hex(), modname, gname))
    w("  GlobalRefCount = %d;" % len(refs))
    w("  GlobalRefCases: array[0..%d] of TGlobalRefCase = (" % (len(refs) - 1))
    for k, (name, proto, h, m, g) in enumerate(refs):
        w("    (Name: %s; Proto: %d; Hex: '%s';" % (pas(name), proto, h))
        w("     Module: %s; GlobalName: %s)%s" % (pas(m), pas(g), "," if k < len(refs) - 1 else ""))
    w("  );")
    w("")

    glob = []
    for modname, fname in (("mod\u00e9", "f"), ("m", "f\u00e9"), ("mod\u00e9", "f\u00e9"),
                           ("builtins", "len"), ("posixpath", "join")):
        if modname not in sys.modules:
            sys.modules[modname] = types.ModuleType(modname)
        mod = sys.modules[modname]
        if not hasattr(mod, fname):
            exec("def %s(): pass" % fname, mod.__dict__)
            getattr(mod, fname).__module__ = modname
        fn = getattr(mod, fname)
        for proto in range(6):
            try:
                glob.append((modname, fname, proto, pickle.dumps(fn, proto).hex(), "", ""))
            except Exception as e:  # noqa: BLE001
                glob.append((modname, fname, proto, "", type(e).__name__, str(e)))
    w("  GlobalCount = %d;" % len(glob))
    w("  GlobalCases: array[0..%d] of TGlobalCase = (" % (len(glob) - 1))
    for k, (m, f, proto, h, en, em) in enumerate(glob):
        w("    (Module: %s; Name: %s; Proto: %d; Hex: '%s';" % (pas(m), pas(f), proto, h))
        w("     ErrName: '%s'; ErrMsg: %s)%s" % (en, pas(em), "," if k < len(glob) - 1 else ""))
    w("  );")
    sys.stdout.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
