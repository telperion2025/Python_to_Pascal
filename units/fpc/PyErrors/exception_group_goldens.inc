{ Written by src/exception_group_goldens.py from CPython 3.12; do not edit. }

const
  CASES: array[0..699] of string = (
    '(O((V)KI(TIV)))|split|IVO|ExceptionGroup 0 (2 sub-exceptions) [OSE' +
      'rror 1, ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 3 (1 s' +
      'ub-exception) [ValueError 4], IndexError 7, ExceptionGroup 8 (2 su' +
      'b-exceptions) [IndexError 10, ValueError 11]]] + ExceptionGroup 0 ' +
      '(1 sub-exception) [ExceptionGroup 2 (2 sub-exceptions) [KeyError 6' +
      ', ExceptionGroup 8 (1 sub-exception) [TypeError 9]]]',
    '(T((IT)IOT)II)|suppress|TL|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 2 (1 sub-exception) [OSError 8]]',
    '(BB(T(KBK(KIT))))|suppress|KL|BaseExceptionGroup 0 (3 sub-exceptio' +
      'ns) [KeyboardInterrupt 1, KeyboardInterrupt 2, BaseExceptionGroup ' +
      '3 (2 sub-exceptions) [TypeError 4, BaseExceptionGroup 5 (2 sub-exc' +
      'eptions) [KeyboardInterrupt 7, ExceptionGroup 9 (1 sub-exception) ' +
      '[TypeError 12]]]]',
    '(VB)|split|O|None + BaseExceptionGroup 0 (2 sub-exceptions) [Value' +
      'Error 1, KeyboardInterrupt 2]',
    '(VL)|suppress|BTG|None',
    '((T(V)OV))|split|K|None + ExceptionGroup 0 (1 sub-exception) [Exce' +
      'ptionGroup 1 (4 sub-exceptions) [TypeError 2, ExceptionGroup 3 (1 ' +
      'sub-exception) [ValueError 4], OSError 6, ValueError 7]]',
    '(TILL)|suppress|KLI|ExceptionGroup 0 (1 sub-exception) [TypeError ' +
      '1]',
    '(O)|suppress|I|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(OB(T((LV)I)T))|split|T|ExceptionGroup 0 (1 sub-exception) [Except' +
      'ionGroup 3 (2 sub-exceptions) [TypeError 4, TypeError 12]] + BaseE' +
      'xceptionGroup 0 (3 sub-exceptions) [OSError 1, KeyboardInterrupt 2' +
      ', ExceptionGroup 3 (1 sub-exception) [ExceptionGroup 5 (2 sub-exce' +
      'ptions) [ExceptionGroup 6 (2 sub-exceptions) [LookupError 7, Value' +
      'Error 8], IndexError 10]]]',
    '(K)|show|BKO|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(L)|show|VBK|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '((B)V)|suppress|B|ExceptionGroup 0 (1 sub-exception) [ValueError 4' +
      ']',
    '(I)|subgroup|K|None',
    '(K)|subgroup|IT|None',
    '(O)|show|KIB|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(KO)|split|KG|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, OSE' +
      'rror 2] + None',
    '(OV(II))|show|IO|ExceptionGroup 0 (3 sub-exceptions) [OSError 1, V' +
      'alueError 2, ExceptionGroup 3 (2 sub-exceptions) [IndexError 4, In' +
      'dexError 5]]',
    '(O)|suppress|B|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(BVK((V(V)(BLV)O)(K)((LKV)(LOVI)TK)))|suppress|I|BaseExceptionGrou' +
      'p 0 (4 sub-exceptions) [KeyboardInterrupt 1, ValueError 2, KeyErro' +
      'r 3, BaseExceptionGroup 4 (3 sub-exceptions) [BaseExceptionGroup 5' +
      ' (4 sub-exceptions) [ValueError 6, ExceptionGroup 7 (1 sub-excepti' +
      'on) [ValueError 8], BaseExceptionGroup 10 (3 sub-exceptions) [Keyb' +
      'oardInterrupt 11, LookupError 12, ValueError 13], OSError 15], Exc' +
      'eptionGroup 17 (1 sub-exception) [KeyError 18], ExceptionGroup 20 ' +
      '(4 sub-exceptions) [ExceptionGroup 21 (3 sub-exceptions) [LookupEr' +
      'ror 22, KeyError 23, ValueError 24], ExceptionGroup 26 (3 sub-exce' +
      'ptions) [LookupError 27, OSError 28, ValueError 29], TypeError 32,' +
      ' KeyError 33]]]',
    '((((OIV)(K))(V)))|suppress|LVT|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-excep' +
      'tion) [ExceptionGroup 3 (1 sub-exception) [OSError 4]]]]',
    '(LV)|split|KLB|ExceptionGroup 0 (1 sub-exception) [LookupError 1] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ValueError 2]',
    '((L)VT)|subgroup|V|ExceptionGroup 0 (1 sub-exception) [ValueError ' +
      '4]',
    '((O(T(LLKO))O)I(O)(T((LO))VV))|show|K|ExceptionGroup 0 (4 sub-exce' +
      'ptions) [ExceptionGroup 1 (3 sub-exceptions) [OSError 2, Exception' +
      'Group 3 (2 sub-exceptions) [TypeError 4, ExceptionGroup 5 (4 sub-e' +
      'xceptions) [LookupError 6, LookupError 7, KeyError 8, OSError 9]],' +
      ' OSError 12], IndexError 14, ExceptionGroup 15 (1 sub-exception) [' +
      'OSError 16], ExceptionGroup 18 (4 sub-exceptions) [TypeError 19, E' +
      'xceptionGroup 20 (1 sub-exception) [ExceptionGroup 21 (2 sub-excep' +
      'tions) [LookupError 22, OSError 23]], ValueError 26, ValueError 27' +
      ']]',
    '((((O)))L)|split|O|ExceptionGroup 0 (1 sub-exception) [ExceptionGr' +
      'oup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-exception) [Excep' +
      'tionGroup 3 (1 sub-exception) [OSError 4]]]] + ExceptionGroup 0 (1' +
      ' sub-exception) [LookupError 8]',
    '(O(VI)(((L)))(VO(T)))|subgroup|LV|ExceptionGroup 0 (3 sub-exceptio' +
      'ns) [ExceptionGroup 2 (2 sub-exceptions) [ValueError 3, IndexError' +
      ' 4], ExceptionGroup 6 (1 sub-exception) [ExceptionGroup 7 (1 sub-e' +
      'xception) [ExceptionGroup 8 (1 sub-exception) [LookupError 9]]], E' +
      'xceptionGroup 13 (1 sub-exception) [ValueError 14]]',
    '(VK(V(B(LBOL))K((L))))|show|KL|BaseExceptionGroup 0 (3 sub-excepti' +
      'ons) [ValueError 1, KeyError 2, BaseExceptionGroup 3 (4 sub-except' +
      'ions) [ValueError 4, BaseExceptionGroup 5 (2 sub-exceptions) [Keyb' +
      'oardInterrupt 6, BaseExceptionGroup 7 (4 sub-exceptions) [LookupEr' +
      'ror 8, KeyboardInterrupt 9, OSError 10, LookupError 11]], KeyError' +
      ' 14, ExceptionGroup 15 (1 sub-exception) [ExceptionGroup 16 (1 sub' +
      '-exception) [LookupError 17]]]]',
    '(O(IKK))|suppress|B|ExceptionGroup 0 (2 sub-exceptions) [OSError 1' +
      ', ExceptionGroup 2 (3 sub-exceptions) [IndexError 3, KeyError 4, K' +
      'eyError 5]]',
    '((V)(KVT))|suppress|VB|ExceptionGroup 0 (1 sub-exception) [Excepti' +
      'onGroup 4 (2 sub-exceptions) [KeyError 5, TypeError 7]]',
    '((T(TI(BKKV))(O)))|suppress|IB|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (3 sub-exceptions) [TypeError 2, ExceptionGroup ' +
      '3 (2 sub-exceptions) [TypeError 4, ExceptionGroup 6 (3 sub-excepti' +
      'ons) [KeyError 8, KeyError 9, ValueError 10]], ExceptionGroup 13 (' +
      '1 sub-exception) [OSError 14]]]',
    '(O(TTLB))|split|T|ExceptionGroup 0 (1 sub-exception) [ExceptionGro' +
      'up 2 (2 sub-exceptions) [TypeError 3, TypeError 4]] + BaseExceptio' +
      'nGroup 0 (2 sub-exceptions) [OSError 1, BaseExceptionGroup 2 (2 su' +
      'b-exceptions) [LookupError 5, KeyboardInterrupt 6]]',
    '((I)IIT)|suppress|OKV|ExceptionGroup 0 (4 sub-exceptions) [Excepti' +
      'onGroup 1 (1 sub-exception) [IndexError 2], IndexError 4, IndexErr' +
      'or 5, TypeError 6]',
    '((VOO)IL)|subgroup|I|ExceptionGroup 0 (1 sub-exception) [IndexErro' +
      'r 6]',
    '(O)|suppress|LTO|None',
    '(V)|subgroup|BI|None',
    '(V)|split|OKL|None + ExceptionGroup 0 (1 sub-exception) [ValueErro' +
      'r 1]',
    '(VO(L((LIT)BOK)(V(OKIO)VL)(B(TB))))|split|V|ExceptionGroup 0 (2 su' +
      'b-exceptions) [ValueError 1, ExceptionGroup 3 (1 sub-exception) [E' +
      'xceptionGroup 15 (2 sub-exceptions) [ValueError 16, ValueError 23]' +
      ']] + BaseExceptionGroup 0 (2 sub-exceptions) [OSError 2, BaseExcep' +
      'tionGroup 3 (4 sub-exceptions) [LookupError 4, BaseExceptionGroup ' +
      '5 (4 sub-exceptions) [ExceptionGroup 6 (3 sub-exceptions) [LookupE' +
      'rror 7, IndexError 8, TypeError 9], KeyboardInterrupt 11, OSError ' +
      '12, KeyError 13], ExceptionGroup 15 (2 sub-exceptions) [ExceptionG' +
      'roup 17 (4 sub-exceptions) [OSError 18, KeyError 19, IndexError 20' +
      ', OSError 21], LookupError 24], BaseExceptionGroup 26 (2 sub-excep' +
      'tions) [KeyboardInterrupt 27, BaseExceptionGroup 28 (2 sub-excepti' +
      'ons) [TypeError 29, KeyboardInterrupt 30]]]]',
    '(O)|suppress|BLK|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(O)|suppress|KV|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(OTV)|split|ITO|ExceptionGroup 0 (2 sub-exceptions) [OSError 1, Ty' +
      'peError 2] + ExceptionGroup 0 (1 sub-exception) [ValueError 3]',
    '(LT(L)L)|show|OTL|ExceptionGroup 0 (4 sub-exceptions) [LookupError' +
      ' 1, TypeError 2, ExceptionGroup 3 (1 sub-exception) [LookupError 4' +
      '], LookupError 6]',
    '(LV(TI((T)V(T)(TTLV)))I)|suppress|TB|ExceptionGroup 0 (4 sub-excep' +
      'tions) [LookupError 1, ValueError 2, ExceptionGroup 3 (2 sub-excep' +
      'tions) [IndexError 5, ExceptionGroup 6 (2 sub-exceptions) [ValueEr' +
      'ror 10, ExceptionGroup 14 (2 sub-exceptions) [LookupError 17, Valu' +
      'eError 18]]], IndexError 22]',
    '(LO)|suppress|LO|None',
    '(LI((OII)))|suppress|OV|ExceptionGroup 0 (3 sub-exceptions) [Looku' +
      'pError 1, IndexError 2, ExceptionGroup 3 (1 sub-exception) [Except' +
      'ionGroup 4 (2 sub-exceptions) [IndexError 6, IndexError 7]]]',
    '(L)|split|BILG|ExceptionGroup 0 (1 sub-exception) [LookupError 1] ' +
      '+ None',
    '(K(LOOL))|split|K|ExceptionGroup 0 (1 sub-exception) [KeyError 1] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 2 (4 sub-exce' +
      'ptions) [LookupError 3, OSError 4, OSError 5, LookupError 6]]',
    '(K((V)(TTBT)))|subgroup|LV|ExceptionGroup 0 (2 sub-exceptions) [Ke' +
      'yError 1, ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 ' +
      'sub-exception) [ValueError 4]]]',
    '(KB)|suppress|T|BaseExceptionGroup 0 (2 sub-exceptions) [KeyError ' +
      '1, KeyboardInterrupt 2]',
    '(T(((LKL)))T)|show|TK|ExceptionGroup 0 (3 sub-exceptions) [TypeErr' +
      'or 1, ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-' +
      'exception) [ExceptionGroup 4 (3 sub-exceptions) [LookupError 5, Ke' +
      'yError 6, LookupError 7]]], TypeError 11]',
    '(OL(((L))O))|suppress|I|ExceptionGroup 0 (3 sub-exceptions) [OSErr' +
      'or 1, LookupError 2, ExceptionGroup 3 (2 sub-exceptions) [Exceptio' +
      'nGroup 4 (1 sub-exception) [ExceptionGroup 5 (1 sub-exception) [Lo' +
      'okupError 6]], OSError 9]]',
    '(T((VLT(TOVV))(KL))O)|suppress|KOB|ExceptionGroup 0 (2 sub-excepti' +
      'ons) [TypeError 1, ExceptionGroup 2 (2 sub-exceptions) [ExceptionG' +
      'roup 3 (4 sub-exceptions) [ValueError 4, LookupError 5, TypeError ' +
      '6, ExceptionGroup 7 (3 sub-exceptions) [TypeError 8, ValueError 10' +
      ', ValueError 11]], ExceptionGroup 14 (1 sub-exception) [LookupErro' +
      'r 16]]]',
    '((KL)VB)|split|V|ExceptionGroup 0 (1 sub-exception) [ValueError 5]' +
      ' + BaseExceptionGroup 0 (2 sub-exceptions) [ExceptionGroup 1 (2 su' +
      'b-exceptions) [KeyError 2, LookupError 3], KeyboardInterrupt 6]',
    '(((TTIB)I(VV))(L((O))O)(LTL)B)|suppress|OL|BaseExceptionGroup 0 (3' +
      ' sub-exceptions) [BaseExceptionGroup 1 (2 sub-exceptions) [BaseExc' +
      'eptionGroup 2 (3 sub-exceptions) [TypeError 3, TypeError 4, Keyboa' +
      'rdInterrupt 6], ExceptionGroup 9 (2 sub-exceptions) [ValueError 10' +
      ', ValueError 11]], ExceptionGroup 23 (1 sub-exception) [TypeError ' +
      '25], KeyboardInterrupt 28]',
    '(IL)|split|K|None + ExceptionGroup 0 (2 sub-exceptions) [IndexErro' +
      'r 1, LookupError 2]',
    '(((T)((ILL)T)(T))(LIV))|suppress|OTB|ExceptionGroup 0 (2 sub-excep' +
      'tions) [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 5 (1 su' +
      'b-exception) [ExceptionGroup 6 (3 sub-exceptions) [IndexError 7, L' +
      'ookupError 8, LookupError 9]]], ExceptionGroup 17 (3 sub-exception' +
      's) [LookupError 18, IndexError 19, ValueError 20]]',
    '(IV(L)K)|split|L|ExceptionGroup 0 (3 sub-exceptions) [IndexError 1' +
      ', ExceptionGroup 3 (1 sub-exception) [LookupError 4], KeyError 6] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ValueError 2]',
    '(VB)|suppress|B|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '((((KTKV)T)(LK)IO)I)|suppress|LB|ExceptionGroup 0 (1 sub-exception' +
      ') [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 2 (2 sub-ex' +
      'ceptions) [ExceptionGroup 3 (2 sub-exceptions) [TypeError 5, Value' +
      'Error 7], TypeError 9], OSError 16]]',
    '(V)|split|V|ExceptionGroup 0 (1 sub-exception) [ValueError 1] + No' +
      'ne',
    '((T(OK)LT)(BIB))|suppress|V|BaseExceptionGroup 0 (2 sub-exceptions' +
      ') [ExceptionGroup 1 (4 sub-exceptions) [TypeError 2, ExceptionGrou' +
      'p 3 (2 sub-exceptions) [OSError 4, KeyError 5], LookupError 7, Typ' +
      'eError 8], BaseExceptionGroup 10 (3 sub-exceptions) [KeyboardInter' +
      'rupt 11, IndexError 12, KeyboardInterrupt 13]]',
    '(OT(OL((TOI))))|split|BOKG|ExceptionGroup 0 (3 sub-exceptions) [OS' +
      'Error 1, TypeError 2, ExceptionGroup 3 (3 sub-exceptions) [OSError' +
      ' 4, LookupError 5, ExceptionGroup 6 (1 sub-exception) [ExceptionGr' +
      'oup 7 (3 sub-exceptions) [TypeError 8, OSError 9, IndexError 10]]]' +
      '] + None',
    '(K(((KT)KI)O((OI)(T)))LV)|subgroup|TOB|ExceptionGroup 0 (1 sub-exc' +
      'eption) [ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 3 (1 ' +
      'sub-exception) [ExceptionGroup 4 (1 sub-exception) [TypeError 6]],' +
      ' OSError 11, ExceptionGroup 12 (2 sub-exceptions) [ExceptionGroup ' +
      '13 (1 sub-exception) [OSError 14], ExceptionGroup 17 (1 sub-except' +
      'ion) [TypeError 18]]]]',
    '(L(((KBL)(LB)I(LOTT))K))|split|LK|ExceptionGroup 0 (2 sub-exceptio' +
      'ns) [LookupError 1, ExceptionGroup 2 (2 sub-exceptions) [Exception' +
      'Group 3 (4 sub-exceptions) [ExceptionGroup 4 (2 sub-exceptions) [K' +
      'eyError 5, LookupError 7], ExceptionGroup 9 (1 sub-exception) [Loo' +
      'kupError 10], IndexError 13, ExceptionGroup 14 (1 sub-exception) [' +
      'LookupError 15]], KeyError 21]] + BaseExceptionGroup 0 (1 sub-exce' +
      'ption) [BaseExceptionGroup 2 (1 sub-exception) [BaseExceptionGroup' +
      ' 3 (3 sub-exceptions) [BaseExceptionGroup 4 (1 sub-exception) [Key' +
      'boardInterrupt 6], BaseExceptionGroup 9 (1 sub-exception) [Keyboar' +
      'dInterrupt 11], ExceptionGroup 14 (3 sub-exceptions) [OSError 16, ' +
      'TypeError 17, TypeError 18]]]]',
    '(B(LK)V)|show|KO|BaseExceptionGroup 0 (3 sub-exceptions) [Keyboard' +
      'Interrupt 1, ExceptionGroup 2 (2 sub-exceptions) [LookupError 3, K' +
      'eyError 4], ValueError 6]',
    '((LLT)OO(TK))|show|B|ExceptionGroup 0 (4 sub-exceptions) [Exceptio' +
      'nGroup 1 (3 sub-exceptions) [LookupError 2, LookupError 3, TypeErr' +
      'or 4], OSError 6, OSError 7, ExceptionGroup 8 (2 sub-exceptions) [' +
      'TypeError 9, KeyError 10]]',
    '(IIB)|split|IOL|ExceptionGroup 0 (2 sub-exceptions) [IndexError 1,' +
      ' IndexError 2] + BaseExceptionGroup 0 (1 sub-exception) [KeyboardI' +
      'nterrupt 3]',
    '(VBT)|subgroup|IL|None',
    '(I(OO)(TK)V)|show|V|ExceptionGroup 0 (4 sub-exceptions) [IndexErro' +
      'r 1, ExceptionGroup 2 (2 sub-exceptions) [OSError 3, OSError 4], E' +
      'xceptionGroup 6 (2 sub-exceptions) [TypeError 7, KeyError 8], Valu' +
      'eError 10]',
    '(TTT)|subgroup|V|None',
    '((IIO))|subgroup|OL|ExceptionGroup 0 (1 sub-exception) [ExceptionG' +
      'roup 1 (3 sub-exceptions) [IndexError 2, IndexError 3, OSError 4]]',
    '(V(((VLIB)L)(I)KV)O)|suppress|O|BaseExceptionGroup 0 (2 sub-except' +
      'ions) [ValueError 1, BaseExceptionGroup 2 (4 sub-exceptions) [Base' +
      'ExceptionGroup 3 (2 sub-exceptions) [BaseExceptionGroup 4 (4 sub-e' +
      'xceptions) [ValueError 5, LookupError 6, IndexError 7, KeyboardInt' +
      'errupt 8], LookupError 10], ExceptionGroup 12 (1 sub-exception) [I' +
      'ndexError 13], KeyError 15, ValueError 16]]',
    '(K)|subgroup|TLKG|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(O)|split|O|ExceptionGroup 0 (1 sub-exception) [OSError 1] + None',
    '(KK(K((V)KV)(O(LO)B)))|suppress|K|BaseExceptionGroup 0 (1 sub-exce' +
      'ption) [BaseExceptionGroup 3 (2 sub-exceptions) [ExceptionGroup 5 ' +
      '(2 sub-exceptions) [ExceptionGroup 6 (1 sub-exception) [ValueError' +
      ' 7], ValueError 10], BaseExceptionGroup 12 (3 sub-exceptions) [OSE' +
      'rror 13, ExceptionGroup 14 (2 sub-exceptions) [LookupError 15, OSE' +
      'rror 16], KeyboardInterrupt 18]]]',
    '(B(KK)BL)|suppress|L|BaseExceptionGroup 0 (2 sub-exceptions) [Keyb' +
      'oardInterrupt 1, KeyboardInterrupt 6]',
    '(TLI((O(KTL)IT)V))|split|BIO|ExceptionGroup 0 (2 sub-exceptions) [' +
      'IndexError 3, ExceptionGroup 4 (1 sub-exception) [ExceptionGroup 5' +
      ' (2 sub-exceptions) [OSError 6, IndexError 12]]] + ExceptionGroup ' +
      '0 (3 sub-exceptions) [TypeError 1, LookupError 2, ExceptionGroup 4' +
      ' (2 sub-exceptions) [ExceptionGroup 5 (2 sub-exceptions) [Exceptio' +
      'nGroup 7 (3 sub-exceptions) [KeyError 8, TypeError 9, LookupError ' +
      '10], TypeError 13], ValueError 15]]',
    '(VBI)|split|B|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInte' +
      'rrupt 2] + ExceptionGroup 0 (2 sub-exceptions) [ValueError 1, Inde' +
      'xError 3]',
    '((OKL)((IVO(VVTO))K)KO)|subgroup|VT|ExceptionGroup 0 (1 sub-except' +
      'ion) [ExceptionGroup 6 (1 sub-exception) [ExceptionGroup 7 (2 sub-' +
      'exceptions) [ValueError 9, ExceptionGroup 11 (3 sub-exceptions) [V' +
      'alueError 12, ValueError 13, TypeError 14]]]]',
    '(((B)TI)IK)|suppress|TOV|BaseExceptionGroup 0 (3 sub-exceptions) [' +
      'BaseExceptionGroup 1 (2 sub-exceptions) [BaseExceptionGroup 2 (1 s' +
      'ub-exception) [KeyboardInterrupt 3], IndexError 6], IndexError 8, ' +
      'KeyError 9]',
    '(L)|suppress|LBV|None',
    '(B)|subgroup|TB|BaseExceptionGroup 0 (1 sub-exception) [KeyboardIn' +
      'terrupt 1]',
    '((O)OKL)|suppress|I|ExceptionGroup 0 (4 sub-exceptions) [Exception' +
      'Group 1 (1 sub-exception) [OSError 2], OSError 4, KeyError 5, Look' +
      'upError 6]',
    '(LLK)|split|BO|None + ExceptionGroup 0 (3 sub-exceptions) [LookupE' +
      'rror 1, LookupError 2, KeyError 3]',
    '(OBI)|split|IO|ExceptionGroup 0 (2 sub-exceptions) [OSError 1, Ind' +
      'exError 3] + BaseExceptionGroup 0 (1 sub-exception) [KeyboardInter' +
      'rupt 2]',
    '(ITIV)|subgroup|V|ExceptionGroup 0 (1 sub-exception) [ValueError 4' +
      ']',
    '(VBB)|subgroup|I|None',
    '(((VO)(O(IIVO)I)V))|suppress|BOG|None',
    '(I)|suppress|K|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '((L)((TK)((KOBL)T(VTI)))K)|subgroup|K|ExceptionGroup 0 (2 sub-exce' +
      'ptions) [ExceptionGroup 4 (2 sub-exceptions) [ExceptionGroup 5 (1 ' +
      'sub-exception) [KeyError 7], ExceptionGroup 9 (1 sub-exception) [E' +
      'xceptionGroup 10 (1 sub-exception) [KeyError 11]]], KeyError 24]',
    '(TLT)|split|IT|ExceptionGroup 0 (2 sub-exceptions) [TypeError 1, T' +
      'ypeError 3] + ExceptionGroup 0 (1 sub-exception) [LookupError 2]',
    '(VT(KKK((V)O)))|subgroup|KL|ExceptionGroup 0 (1 sub-exception) [Ex' +
      'ceptionGroup 3 (3 sub-exceptions) [KeyError 4, KeyError 5, KeyErro' +
      'r 6]]',
    '(BT(LB))|show|VG|BaseExceptionGroup 0 (3 sub-exceptions) [Keyboard' +
      'Interrupt 1, TypeError 2, BaseExceptionGroup 3 (2 sub-exceptions) ' +
      '[LookupError 4, KeyboardInterrupt 5]]',
    '(IIL)|split|IK|ExceptionGroup 0 (2 sub-exceptions) [IndexError 1, ' +
      'IndexError 2] + ExceptionGroup 0 (1 sub-exception) [LookupError 3]',
    '((O((TLT))(K)V))|split|L|ExceptionGroup 0 (1 sub-exception) [Excep' +
      'tionGroup 1 (2 sub-exceptions) [ExceptionGroup 3 (1 sub-exception)' +
      ' [ExceptionGroup 4 (1 sub-exception) [LookupError 6]], ExceptionGr' +
      'oup 10 (1 sub-exception) [KeyError 11]]] + ExceptionGroup 0 (1 sub' +
      '-exception) [ExceptionGroup 1 (3 sub-exceptions) [OSError 2, Excep' +
      'tionGroup 3 (1 sub-exception) [ExceptionGroup 4 (2 sub-exceptions)' +
      ' [TypeError 5, TypeError 7]], ValueError 13]]',
    '(KOLI)|suppress|IOB|ExceptionGroup 0 (2 sub-exceptions) [KeyError ' +
      '1, LookupError 3]',
    '(KOV)|show|IV|ExceptionGroup 0 (3 sub-exceptions) [KeyError 1, OSE' +
      'rror 2, ValueError 3]',
    '(LVI)|subgroup|LO|ExceptionGroup 0 (2 sub-exceptions) [LookupError' +
      ' 1, IndexError 3]',
    '(L)|show|BTL|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '((O(IB)O)I)|split|BI|BaseExceptionGroup 0 (2 sub-exceptions) [Base' +
      'ExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup 3 (2 sub-ex' +
      'ceptions) [IndexError 4, KeyboardInterrupt 5]], IndexError 9] + Ex' +
      'ceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (2 sub-exceptio' +
      'ns) [OSError 2, OSError 7]]',
    '(V(KIO((VT)(IT)IO))(O(BV(L)I))O)|suppress|IB|ExceptionGroup 0 (4 s' +
      'ub-exceptions) [ValueError 1, ExceptionGroup 2 (3 sub-exceptions) ' +
      '[KeyError 3, OSError 5, ExceptionGroup 6 (3 sub-exceptions) [Excep' +
      'tionGroup 7 (2 sub-exceptions) [ValueError 8, TypeError 9], Except' +
      'ionGroup 11 (1 sub-exception) [TypeError 13], OSError 16]], Except' +
      'ionGroup 19 (2 sub-exceptions) [OSError 20, ExceptionGroup 21 (2 s' +
      'ub-exceptions) [ValueError 23, ExceptionGroup 24 (1 sub-exception)' +
      ' [LookupError 25]]], OSError 30]',
    '(K)|split|OBT|None + ExceptionGroup 0 (1 sub-exception) [KeyError ' +
      '1]',
    '(O(LL(O(LL))T)IT)|suppress|O|ExceptionGroup 0 (3 sub-exceptions) [' +
      'ExceptionGroup 2 (4 sub-exceptions) [LookupError 3, LookupError 4,' +
      ' ExceptionGroup 5 (1 sub-exception) [ExceptionGroup 7 (2 sub-excep' +
      'tions) [LookupError 8, LookupError 9]], TypeError 12], IndexError ' +
      '14, TypeError 15]',
    '((I(BOT)((KKO))(V(KLBB)))(VTL(BTI))(O(BK)(OKO)O)L)|show|V|BaseExce' +
      'ptionGroup 0 (4 sub-exceptions) [BaseExceptionGroup 1 (4 sub-excep' +
      'tions) [IndexError 2, BaseExceptionGroup 3 (3 sub-exceptions) [Key' +
      'boardInterrupt 4, OSError 5, TypeError 6], ExceptionGroup 8 (1 sub' +
      '-exception) [ExceptionGroup 9 (3 sub-exceptions) [KeyError 10, Key' +
      'Error 11, OSError 12]], BaseExceptionGroup 15 (2 sub-exceptions) [' +
      'ValueError 16, BaseExceptionGroup 17 (4 sub-exceptions) [KeyError ' +
      '18, LookupError 19, KeyboardInterrupt 20, KeyboardInterrupt 21]]],' +
      ' BaseExceptionGroup 25 (4 sub-exceptions) [ValueError 26, TypeErro' +
      'r 27, LookupError 28, BaseExceptionGroup 29 (3 sub-exceptions) [Ke' +
      'yboardInterrupt 30, TypeError 31, IndexError 32]], BaseExceptionGr' +
      'oup 35 (4 sub-exceptions) [OSError 36, BaseExceptionGroup 37 (2 su' +
      'b-exceptions) [KeyboardInterrupt 38, KeyError 39], ExceptionGroup ' +
      '41 (3 sub-exceptions) [OSError 42, KeyError 43, OSError 44], OSErr' +
      'or 46], LookupError 48]',
    '((VO((LK)(KTVO))L))|show|I|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 1 (4 sub-exceptions) [ValueError 2, OSError 3, Excepti' +
      'onGroup 4 (2 sub-exceptions) [ExceptionGroup 5 (2 sub-exceptions) ' +
      '[LookupError 6, KeyError 7], ExceptionGroup 9 (4 sub-exceptions) [' +
      'KeyError 10, TypeError 11, ValueError 12, OSError 13]], LookupErro' +
      'r 16]]',
    '(KO)|subgroup|V|None',
    '(VI(OL)(O(KVO)))|suppress|IKB|ExceptionGroup 0 (3 sub-exceptions) ' +
      '[ValueError 1, ExceptionGroup 3 (2 sub-exceptions) [OSError 4, Loo' +
      'kupError 5], ExceptionGroup 7 (2 sub-exceptions) [OSError 8, Excep' +
      'tionGroup 9 (2 sub-exceptions) [ValueError 11, OSError 12]]]',
    '(VBK)|split|BI|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInt' +
      'errupt 2] + ExceptionGroup 0 (2 sub-exceptions) [ValueError 1, Key' +
      'Error 3]',
    '(IL((K)L)K)|suppress|TV|ExceptionGroup 0 (4 sub-exceptions) [Index' +
      'Error 1, LookupError 2, ExceptionGroup 3 (2 sub-exceptions) [Excep' +
      'tionGroup 4 (1 sub-exception) [KeyError 5], LookupError 7], KeyErr' +
      'or 9]',
    '((LITI)(V((LKB)TI)))|subgroup|TVL|ExceptionGroup 0 (2 sub-exceptio' +
      'ns) [ExceptionGroup 1 (4 sub-exceptions) [LookupError 2, IndexErro' +
      'r 3, TypeError 4, IndexError 5], ExceptionGroup 7 (2 sub-exception' +
      's) [ValueError 8, ExceptionGroup 9 (3 sub-exceptions) [ExceptionGr' +
      'oup 10 (2 sub-exceptions) [LookupError 11, KeyError 12], TypeError' +
      ' 15, IndexError 16]]]',
    '(LOB)|split|V|None + BaseExceptionGroup 0 (3 sub-exceptions) [Look' +
      'upError 1, OSError 2, KeyboardInterrupt 3]',
    '((V(IL(IKT)(TKK))))|suppress|LBI|ExceptionGroup 0 (1 sub-exception' +
      ') [ExceptionGroup 1 (2 sub-exceptions) [ValueError 2, ExceptionGro' +
      'up 3 (2 sub-exceptions) [ExceptionGroup 6 (1 sub-exception) [TypeE' +
      'rror 9], ExceptionGroup 11 (1 sub-exception) [TypeError 12]]]]',
    '((B)TV)|suppress|BI|ExceptionGroup 0 (2 sub-exceptions) [TypeError' +
      ' 4, ValueError 5]',
    '(V(TKI))|split|BLT|ExceptionGroup 0 (1 sub-exception) [ExceptionGr' +
      'oup 2 (3 sub-exceptions) [TypeError 3, KeyError 4, IndexError 5]] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '(LII)|suppress|BVO|ExceptionGroup 0 (3 sub-exceptions) [LookupErro' +
      'r 1, IndexError 2, IndexError 3]',
    '(LKO)|subgroup|LIO|ExceptionGroup 0 (3 sub-exceptions) [LookupErro' +
      'r 1, KeyError 2, OSError 3]',
    '((IO(TIL))I)|suppress|TOK|ExceptionGroup 0 (2 sub-exceptions) [Exc' +
      'eptionGroup 1 (2 sub-exceptions) [IndexError 2, ExceptionGroup 4 (' +
      '2 sub-exceptions) [IndexError 6, LookupError 7]], IndexError 10]',
    '(K)|subgroup|B|None',
    '(VI)|suppress|K|ExceptionGroup 0 (2 sub-exceptions) [ValueError 1,' +
      ' IndexError 2]',
    '((OTT(VKOK))L((K(VBOO)T)OTI)K)|subgroup|KV|ExceptionGroup 0 (3 sub' +
      '-exceptions) [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 5' +
      ' (3 sub-exceptions) [ValueError 6, KeyError 7, KeyError 9]], Excep' +
      'tionGroup 13 (1 sub-exception) [ExceptionGroup 14 (2 sub-exception' +
      's) [KeyError 15, ExceptionGroup 16 (1 sub-exception) [ValueError 1' +
      '7]]], KeyError 28]',
    '(OLIO)|split|V|None + ExceptionGroup 0 (4 sub-exceptions) [OSError' +
      ' 1, LookupError 2, IndexError 3, OSError 4]',
    '(LB(OL((BO)(O)(VT)T)(VV(BLV)B)))|split|TVG|BaseExceptionGroup 0 (3' +
      ' sub-exceptions) [LookupError 1, KeyboardInterrupt 2, BaseExceptio' +
      'nGroup 3 (4 sub-exceptions) [OSError 4, LookupError 5, BaseExcepti' +
      'onGroup 6 (4 sub-exceptions) [BaseExceptionGroup 7 (2 sub-exceptio' +
      'ns) [KeyboardInterrupt 8, OSError 9], ExceptionGroup 11 (1 sub-exc' +
      'eption) [OSError 12], ExceptionGroup 14 (2 sub-exceptions) [ValueE' +
      'rror 15, TypeError 16], TypeError 18], BaseExceptionGroup 20 (4 su' +
      'b-exceptions) [ValueError 21, ValueError 22, BaseExceptionGroup 23' +
      ' (3 sub-exceptions) [KeyboardInterrupt 24, LookupError 25, ValueEr' +
      'ror 26], KeyboardInterrupt 28]]] + None',
    '(KIKB)|show|O|BaseExceptionGroup 0 (4 sub-exceptions) [KeyError 1,' +
      ' IndexError 2, KeyError 3, KeyboardInterrupt 4]',
    '((OT)K)|show|K|ExceptionGroup 0 (2 sub-exceptions) [ExceptionGroup' +
      ' 1 (2 sub-exceptions) [OSError 2, TypeError 3], KeyError 5]',
    '(V)|split|KLV|ExceptionGroup 0 (1 sub-exception) [ValueError 1] + ' +
      'None',
    '(V)|split|IVT|ExceptionGroup 0 (1 sub-exception) [ValueError 1] + ' +
      'None',
    '(IT(V(I)IT))|suppress|V|ExceptionGroup 0 (3 sub-exceptions) [Index' +
      'Error 1, TypeError 2, ExceptionGroup 3 (3 sub-exceptions) [Excepti' +
      'onGroup 5 (1 sub-exception) [IndexError 6], IndexError 8, TypeErro' +
      'r 9]]',
    '((L(LV(ITV)(I))O)VL)|show|OTB|ExceptionGroup 0 (3 sub-exceptions) ' +
      '[ExceptionGroup 1 (3 sub-exceptions) [LookupError 2, ExceptionGrou' +
      'p 3 (4 sub-exceptions) [LookupError 4, ValueError 5, ExceptionGrou' +
      'p 6 (3 sub-exceptions) [IndexError 7, TypeError 8, ValueError 9], ' +
      'ExceptionGroup 11 (1 sub-exception) [IndexError 12]], OSError 15],' +
      ' ValueError 17, LookupError 18]',
    '(V(KK)TV)|suppress|KB|ExceptionGroup 0 (3 sub-exceptions) [ValueEr' +
      'ror 1, TypeError 6, ValueError 7]',
    '(((T)((IIK)(BKKV)T)T)VOI)|split|KT|ExceptionGroup 0 (1 sub-excepti' +
      'on) [ExceptionGroup 1 (3 sub-exceptions) [ExceptionGroup 2 (1 sub-' +
      'exception) [TypeError 3], ExceptionGroup 5 (3 sub-exceptions) [Exc' +
      'eptionGroup 6 (1 sub-exception) [KeyError 9], ExceptionGroup 11 (2' +
      ' sub-exceptions) [KeyError 13, KeyError 14], TypeError 17], TypeEr' +
      'ror 19]] + BaseExceptionGroup 0 (4 sub-exceptions) [BaseExceptionG' +
      'roup 1 (1 sub-exception) [BaseExceptionGroup 5 (2 sub-exceptions) ' +
      '[ExceptionGroup 6 (2 sub-exceptions) [IndexError 7, IndexError 8],' +
      ' BaseExceptionGroup 11 (2 sub-exceptions) [KeyboardInterrupt 12, V' +
      'alueError 15]]], ValueError 21, OSError 22, IndexError 23]',
    '((IB)(LKB)(K)(K(BKV)TO))|suppress|BIV|ExceptionGroup 0 (3 sub-exce' +
      'ptions) [ExceptionGroup 5 (2 sub-exceptions) [LookupError 6, KeyEr' +
      'ror 7], ExceptionGroup 10 (1 sub-exception) [KeyError 11], Excepti' +
      'onGroup 13 (4 sub-exceptions) [KeyError 14, ExceptionGroup 15 (1 s' +
      'ub-exception) [KeyError 17], TypeError 20, OSError 21]]',
    '(((LBT))(((LKVT)TLL)(TB))L)|split|VLB|BaseExceptionGroup 0 (3 sub-' +
      'exceptions) [BaseExceptionGroup 1 (1 sub-exception) [BaseException' +
      'Group 2 (2 sub-exceptions) [LookupError 3, KeyboardInterrupt 4]], ' +
      'BaseExceptionGroup 8 (2 sub-exceptions) [ExceptionGroup 9 (3 sub-e' +
      'xceptions) [ExceptionGroup 10 (3 sub-exceptions) [LookupError 11, ' +
      'KeyError 12, ValueError 13], LookupError 17, LookupError 18], Base' +
      'ExceptionGroup 20 (1 sub-exception) [KeyboardInterrupt 22]], Looku' +
      'pError 25] + ExceptionGroup 0 (2 sub-exceptions) [ExceptionGroup 1' +
      ' (1 sub-exception) [ExceptionGroup 2 (1 sub-exception) [TypeError ' +
      '5]], ExceptionGroup 8 (2 sub-exceptions) [ExceptionGroup 9 (2 sub-' +
      'exceptions) [ExceptionGroup 10 (1 sub-exception) [TypeError 14], T' +
      'ypeError 16], ExceptionGroup 20 (1 sub-exception) [TypeError 21]]]',
    '(L)|split|T|None + ExceptionGroup 0 (1 sub-exception) [LookupError' +
      ' 1]',
    '(O)|suppress|ITO|None',
    '(IV)|suppress|OKIG|None',
    '((TO))|suppress|KBTG|None',
    '(K)|suppress|VTL|None',
    '((O((OKT)K(I))(T(KKK)))(IB)V)|split|OG|BaseExceptionGroup 0 (3 sub' +
      '-exceptions) [ExceptionGroup 1 (3 sub-exceptions) [OSError 2, Exce' +
      'ptionGroup 3 (3 sub-exceptions) [ExceptionGroup 4 (3 sub-exception' +
      's) [OSError 5, KeyError 6, TypeError 7], KeyError 9, ExceptionGrou' +
      'p 10 (1 sub-exception) [IndexError 11]], ExceptionGroup 14 (2 sub-' +
      'exceptions) [TypeError 15, ExceptionGroup 16 (3 sub-exceptions) [K' +
      'eyError 17, KeyError 18, KeyError 19]]], BaseExceptionGroup 23 (2 ' +
      'sub-exceptions) [IndexError 24, KeyboardInterrupt 25], ValueError ' +
      '27] + None',
    '(T(L((KKTL)(LOO)(LOIL)K)))|subgroup|TL|ExceptionGroup 0 (2 sub-exc' +
      'eptions) [TypeError 1, ExceptionGroup 2 (2 sub-exceptions) [Lookup' +
      'Error 3, ExceptionGroup 4 (4 sub-exceptions) [ExceptionGroup 5 (4 ' +
      'sub-exceptions) [KeyError 6, KeyError 7, TypeError 8, LookupError ' +
      '9], ExceptionGroup 11 (1 sub-exception) [LookupError 12], Exceptio' +
      'nGroup 16 (3 sub-exceptions) [LookupError 17, IndexError 19, Looku' +
      'pError 20], KeyError 22]]]',
    '(VBV)|suppress|VLI|BaseExceptionGroup 0 (1 sub-exception) [Keyboar' +
      'dInterrupt 2]',
    '((IKV(ITK))(I(K)(K(VOLK)VO)O)V)|subgroup|TKI|ExceptionGroup 0 (2 s' +
      'ub-exceptions) [ExceptionGroup 1 (3 sub-exceptions) [IndexError 2,' +
      ' KeyError 3, ExceptionGroup 5 (3 sub-exceptions) [IndexError 6, Ty' +
      'peError 7, KeyError 8]], ExceptionGroup 11 (3 sub-exceptions) [Ind' +
      'exError 12, ExceptionGroup 13 (1 sub-exception) [KeyError 14], Exc' +
      'eptionGroup 16 (2 sub-exceptions) [KeyError 17, ExceptionGroup 18 ' +
      '(1 sub-exception) [KeyError 22]]]]',
    '(V(V)T)|suppress|LIO|ExceptionGroup 0 (3 sub-exceptions) [ValueErr' +
      'or 1, ExceptionGroup 2 (1 sub-exception) [ValueError 3], TypeError' +
      ' 5]',
    '((T((KLVI)OIL)(TO(IOKV)(T))))|split|L|ExceptionGroup 0 (1 sub-exce' +
      'ption) [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 3 (3 s' +
      'ub-exceptions) [ExceptionGroup 4 (3 sub-exceptions) [KeyError 5, L' +
      'ookupError 6, IndexError 8], IndexError 11, LookupError 12], Excep' +
      'tionGroup 14 (1 sub-exception) [ExceptionGroup 17 (2 sub-exception' +
      's) [IndexError 18, KeyError 20]]]] + ExceptionGroup 0 (1 sub-excep' +
      'tion) [ExceptionGroup 1 (3 sub-exceptions) [TypeError 2, Exception' +
      'Group 3 (2 sub-exceptions) [ExceptionGroup 4 (1 sub-exception) [Va' +
      'lueError 7], OSError 10], ExceptionGroup 14 (4 sub-exceptions) [Ty' +
      'peError 15, OSError 16, ExceptionGroup 17 (2 sub-exceptions) [OSEr' +
      'ror 19, ValueError 21], ExceptionGroup 23 (1 sub-exception) [TypeE' +
      'rror 24]]]]',
    '(T(I(IB))V(K(VB)))|suppress|KI|BaseExceptionGroup 0 (4 sub-excepti' +
      'ons) [TypeError 1, BaseExceptionGroup 2 (1 sub-exception) [BaseExc' +
      'eptionGroup 4 (1 sub-exception) [KeyboardInterrupt 6]], ValueError' +
      ' 9, BaseExceptionGroup 10 (1 sub-exception) [BaseExceptionGroup 12' +
      ' (2 sub-exceptions) [ValueError 13, KeyboardInterrupt 14]]]',
    '((TKK)II(L))|split|K|ExceptionGroup 0 (1 sub-exception) [Exception' +
      'Group 1 (2 sub-exceptions) [KeyError 3, KeyError 4]] + ExceptionGr' +
      'oup 0 (4 sub-exceptions) [ExceptionGroup 1 (1 sub-exception) [Type' +
      'Error 2], IndexError 6, IndexError 7, ExceptionGroup 8 (1 sub-exce' +
      'ption) [LookupError 9]]',
    '((K(I)L))|show|TLK|ExceptionGroup 0 (1 sub-exception) [ExceptionGr' +
      'oup 1 (3 sub-exceptions) [KeyError 2, ExceptionGroup 3 (1 sub-exce' +
      'ption) [IndexError 4], LookupError 6]]',
    '(B(V(OVO)((BKOL)VIL)B)I)|show|LIV|BaseExceptionGroup 0 (3 sub-exce' +
      'ptions) [KeyboardInterrupt 1, BaseExceptionGroup 2 (4 sub-exceptio' +
      'ns) [ValueError 3, ExceptionGroup 4 (3 sub-exceptions) [OSError 5,' +
      ' ValueError 6, OSError 7], BaseExceptionGroup 9 (4 sub-exceptions)' +
      ' [BaseExceptionGroup 10 (4 sub-exceptions) [KeyboardInterrupt 11, ' +
      'KeyError 12, OSError 13, LookupError 14], ValueError 16, IndexErro' +
      'r 17, LookupError 18], KeyboardInterrupt 20], IndexError 22]',
    '(TVVB)|suppress|VKO|BaseExceptionGroup 0 (2 sub-exceptions) [TypeE' +
      'rror 1, KeyboardInterrupt 4]',
    '(I)|show|KB|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '((B))|subgroup|I|None',
    '((T)(TK)T)|show|VBO|ExceptionGroup 0 (3 sub-exceptions) [Exception' +
      'Group 1 (1 sub-exception) [TypeError 2], ExceptionGroup 4 (2 sub-e' +
      'xceptions) [TypeError 5, KeyError 6], TypeError 8]',
    '(T(T(I(VV)O)O((T)T)))|show|ITO|ExceptionGroup 0 (2 sub-exceptions)' +
      ' [TypeError 1, ExceptionGroup 2 (4 sub-exceptions) [TypeError 3, E' +
      'xceptionGroup 4 (3 sub-exceptions) [IndexError 5, ExceptionGroup 6' +
      ' (2 sub-exceptions) [ValueError 7, ValueError 8], OSError 10], OSE' +
      'rror 12, ExceptionGroup 13 (2 sub-exceptions) [ExceptionGroup 14 (' +
      '1 sub-exception) [TypeError 15], TypeError 17]]]',
    '((V(LL)L((V)TO))(IKK)(KIKV)T)|subgroup|IVO|ExceptionGroup 0 (3 sub' +
      '-exceptions) [ExceptionGroup 1 (2 sub-exceptions) [ValueError 2, E' +
      'xceptionGroup 8 (2 sub-exceptions) [ExceptionGroup 9 (1 sub-except' +
      'ion) [ValueError 10], OSError 13]], ExceptionGroup 16 (1 sub-excep' +
      'tion) [IndexError 17], ExceptionGroup 21 (2 sub-exceptions) [Index' +
      'Error 23, ValueError 25]]',
    '(V)|show|VKL|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '((V))|suppress|T|ExceptionGroup 0 (1 sub-exception) [ExceptionGrou' +
      'p 1 (1 sub-exception) [ValueError 2]]',
    '(IBVO)|subgroup|BT|BaseExceptionGroup 0 (1 sub-exception) [Keyboar' +
      'dInterrupt 2]',
    '(K)|show|LVI|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(LIL)|subgroup|TBK|None',
    '(LVKO)|split|VK|ExceptionGroup 0 (2 sub-exceptions) [ValueError 2,' +
      ' KeyError 3] + ExceptionGroup 0 (2 sub-exceptions) [LookupError 1,' +
      ' OSError 4]',
    '(O(((VBTL))K)L)|split|VK|ExceptionGroup 0 (1 sub-exception) [Excep' +
      'tionGroup 2 (2 sub-exceptions) [ExceptionGroup 3 (1 sub-exception)' +
      ' [ExceptionGroup 4 (1 sub-exception) [ValueError 5]], KeyError 11]' +
      '] + BaseExceptionGroup 0 (3 sub-exceptions) [OSError 1, BaseExcept' +
      'ionGroup 2 (1 sub-exception) [BaseExceptionGroup 3 (1 sub-exceptio' +
      'n) [BaseExceptionGroup 4 (3 sub-exceptions) [KeyboardInterrupt 6, ' +
      'TypeError 7, LookupError 8]]], LookupError 13]',
    '(B(TT((KBT)KT)(ITI)))|suppress|TIV|BaseExceptionGroup 0 (2 sub-exc' +
      'eptions) [KeyboardInterrupt 1, BaseExceptionGroup 2 (1 sub-excepti' +
      'on) [BaseExceptionGroup 5 (2 sub-exceptions) [BaseExceptionGroup 6' +
      ' (2 sub-exceptions) [KeyError 7, KeyboardInterrupt 8], KeyError 11' +
      ']]]',
    '(L)|split|TL|ExceptionGroup 0 (1 sub-exception) [LookupError 1] + ' +
      'None',
    '(K(T)K((LBO)K(IIK(VK))))|subgroup|OBK|BaseExceptionGroup 0 (3 sub-' +
      'exceptions) [KeyError 1, KeyError 5, BaseExceptionGroup 6 (3 sub-e' +
      'xceptions) [BaseExceptionGroup 7 (2 sub-exceptions) [KeyboardInter' +
      'rupt 9, OSError 10], KeyError 12, ExceptionGroup 13 (2 sub-excepti' +
      'ons) [KeyError 16, ExceptionGroup 17 (1 sub-exception) [KeyError 1' +
      '9]]]]',
    '(LB)|show|TOI|BaseExceptionGroup 0 (2 sub-exceptions) [LookupError' +
      ' 1, KeyboardInterrupt 2]',
    '(LV(L))|split|T|None + ExceptionGroup 0 (3 sub-exceptions) [Lookup' +
      'Error 1, ValueError 2, ExceptionGroup 3 (1 sub-exception) [LookupE' +
      'rror 4]]',
    '(T)|subgroup|LO|None',
    '((KB)II)|suppress|O|BaseExceptionGroup 0 (3 sub-exceptions) [BaseE' +
      'xceptionGroup 1 (2 sub-exceptions) [KeyError 2, KeyboardInterrupt ' +
      '3], IndexError 5, IndexError 6]',
    '(K(L(KLBV)L))|split|BOK|BaseExceptionGroup 0 (2 sub-exceptions) [K' +
      'eyError 1, BaseExceptionGroup 2 (1 sub-exception) [BaseExceptionGr' +
      'oup 4 (2 sub-exceptions) [KeyError 5, KeyboardInterrupt 7]]] + Exc' +
      'eptionGroup 0 (1 sub-exception) [ExceptionGroup 2 (3 sub-exception' +
      's) [LookupError 3, ExceptionGroup 4 (2 sub-exceptions) [LookupErro' +
      'r 6, ValueError 8], LookupError 10]]',
    '(VL)|show|TIL|ExceptionGroup 0 (2 sub-exceptions) [ValueError 1, L' +
      'ookupError 2]',
    '((V)KBI)|show|TIK|BaseExceptionGroup 0 (4 sub-exceptions) [Excepti' +
      'onGroup 1 (1 sub-exception) [ValueError 2], KeyError 4, KeyboardIn' +
      'terrupt 5, IndexError 6]',
    '((T((LT)I)IL))|suppress|KT|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 1 (3 sub-exceptions) [ExceptionGroup 3 (2 sub-exceptio' +
      'ns) [ExceptionGroup 4 (1 sub-exception) [LookupError 5], IndexErro' +
      'r 8], IndexError 10, LookupError 11]]',
    '(OO(VVV)(I(K)))|split|KVT|ExceptionGroup 0 (2 sub-exceptions) [Exc' +
      'eptionGroup 3 (3 sub-exceptions) [ValueError 4, ValueError 5, Valu' +
      'eError 6], ExceptionGroup 8 (1 sub-exception) [ExceptionGroup 10 (' +
      '1 sub-exception) [KeyError 11]]] + ExceptionGroup 0 (3 sub-excepti' +
      'ons) [OSError 1, OSError 2, ExceptionGroup 8 (1 sub-exception) [In' +
      'dexError 9]]',
    '(KOVT)|split|V|ExceptionGroup 0 (1 sub-exception) [ValueError 3] +' +
      ' ExceptionGroup 0 (3 sub-exceptions) [KeyError 1, OSError 2, TypeE' +
      'rror 4]',
    '(((BTK))BVI)|suppress|K|BaseExceptionGroup 0 (4 sub-exceptions) [B' +
      'aseExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup 2 (2 sub' +
      '-exceptions) [KeyboardInterrupt 3, TypeError 4]], KeyboardInterrup' +
      't 8, ValueError 9, IndexError 10]',
    '(T(TVB)V)|suppress|LIK|BaseExceptionGroup 0 (3 sub-exceptions) [Ty' +
      'peError 1, BaseExceptionGroup 2 (3 sub-exceptions) [TypeError 3, V' +
      'alueError 4, KeyboardInterrupt 5], ValueError 7]',
    '(OVI)|suppress|VBT|ExceptionGroup 0 (2 sub-exceptions) [OSError 1,' +
      ' IndexError 3]',
    '(VVT)|suppress|KL|ExceptionGroup 0 (3 sub-exceptions) [ValueError ' +
      '1, ValueError 2, TypeError 3]',
    '((K(BI)T)O)|show|VOT|BaseExceptionGroup 0 (2 sub-exceptions) [Base' +
      'ExceptionGroup 1 (3 sub-exceptions) [KeyError 2, BaseExceptionGrou' +
      'p 3 (2 sub-exceptions) [KeyboardInterrupt 4, IndexError 5], TypeEr' +
      'ror 7], OSError 9]',
    '((LVL)KL(K))|split|LIV|ExceptionGroup 0 (4 sub-exceptions) [Except' +
      'ionGroup 1 (3 sub-exceptions) [LookupError 2, ValueError 3, Lookup' +
      'Error 4], KeyError 6, LookupError 7, ExceptionGroup 8 (1 sub-excep' +
      'tion) [KeyError 9]] + None',
    '((IKKB))|subgroup|T|None',
    '((K(OIIV)(L)))|split|BL|ExceptionGroup 0 (1 sub-exception) [Except' +
      'ionGroup 1 (3 sub-exceptions) [KeyError 2, ExceptionGroup 3 (2 sub' +
      '-exceptions) [IndexError 5, IndexError 6], ExceptionGroup 9 (1 sub' +
      '-exception) [LookupError 10]]] + ExceptionGroup 0 (1 sub-exception' +
      ') [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 3 (2 sub-exc' +
      'eptions) [OSError 4, ValueError 7]]]',
    '(OI(T(V(II))L)(O))|suppress|KV|ExceptionGroup 0 (4 sub-exceptions)' +
      ' [OSError 1, IndexError 2, ExceptionGroup 3 (3 sub-exceptions) [Ty' +
      'peError 4, ExceptionGroup 5 (1 sub-exception) [ExceptionGroup 7 (2' +
      ' sub-exceptions) [IndexError 8, IndexError 9]], LookupError 12], E' +
      'xceptionGroup 14 (1 sub-exception) [OSError 15]]',
    '((BB)II)|suppress|IL|BaseExceptionGroup 0 (1 sub-exception) [BaseE' +
      'xceptionGroup 1 (2 sub-exceptions) [KeyboardInterrupt 2, KeyboardI' +
      'nterrupt 3]]',
    '((O(I(LB)K)K))|subgroup|BV|BaseExceptionGroup 0 (1 sub-exception) ' +
      '[BaseExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup 3 (1 s' +
      'ub-exception) [BaseExceptionGroup 5 (1 sub-exception) [KeyboardInt' +
      'errupt 7]]]]',
    '(OLK)|split|TVB|None + ExceptionGroup 0 (3 sub-exceptions) [OSErro' +
      'r 1, LookupError 2, KeyError 3]',
    '((((KTK)))VI)|suppress|TB|ExceptionGroup 0 (3 sub-exceptions) [Exc' +
      'eptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-exception' +
      ') [ExceptionGroup 3 (2 sub-exceptions) [KeyError 4, KeyError 6]]],' +
      ' ValueError 10, IndexError 11]',
    '(VT(LI(VO(OVI))))|suppress|LT|ExceptionGroup 0 (2 sub-exceptions) ' +
      '[ValueError 1, ExceptionGroup 3 (1 sub-exception) [ExceptionGroup ' +
      '6 (3 sub-exceptions) [ValueError 7, OSError 8, ExceptionGroup 9 (2' +
      ' sub-exceptions) [OSError 10, ValueError 11]]]]',
    '(VO)|suppress|KT|ExceptionGroup 0 (2 sub-exceptions) [ValueError 1' +
      ', OSError 2]',
    '(ITT)|split|TO|ExceptionGroup 0 (2 sub-exceptions) [TypeError 2, T' +
      'ypeError 3] + ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(K)|show|TI|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '((LK(O(VVK)O))K)|subgroup|O|ExceptionGroup 0 (1 sub-exception) [Ex' +
      'ceptionGroup 1 (1 sub-exception) [ExceptionGroup 4 (2 sub-exceptio' +
      'ns) [OSError 5, OSError 11]]]',
    '(IIO(K))|show|BKV|ExceptionGroup 0 (4 sub-exceptions) [IndexError ' +
      '1, IndexError 2, OSError 3, ExceptionGroup 4 (1 sub-exception) [Ke' +
      'yError 5]]',
    '(OV(K((TV)T(VIKB)(I))))|show|O|BaseExceptionGroup 0 (3 sub-excepti' +
      'ons) [OSError 1, ValueError 2, BaseExceptionGroup 3 (2 sub-excepti' +
      'ons) [KeyError 4, BaseExceptionGroup 5 (4 sub-exceptions) [Excepti' +
      'onGroup 6 (2 sub-exceptions) [TypeError 7, ValueError 8], TypeErro' +
      'r 10, BaseExceptionGroup 11 (4 sub-exceptions) [ValueError 12, Ind' +
      'exError 13, KeyError 14, KeyboardInterrupt 15], ExceptionGroup 17 ' +
      '(1 sub-exception) [IndexError 18]]]]',
    '(V((O(KTIO)V)(V)((L)VO)T)(LK))|suppress|IL|ExceptionGroup 0 (2 sub' +
      '-exceptions) [ValueError 1, ExceptionGroup 2 (4 sub-exceptions) [E' +
      'xceptionGroup 3 (3 sub-exceptions) [OSError 4, ExceptionGroup 5 (2' +
      ' sub-exceptions) [TypeError 7, OSError 9], ValueError 11], Excepti' +
      'onGroup 13 (1 sub-exception) [ValueError 14], ExceptionGroup 16 (2' +
      ' sub-exceptions) [ValueError 20, OSError 21], TypeError 23]]',
    '((V)TT)|split|IT|ExceptionGroup 0 (2 sub-exceptions) [TypeError 4,' +
      ' TypeError 5] + ExceptionGroup 0 (1 sub-exception) [ExceptionGroup' +
      ' 1 (1 sub-exception) [ValueError 2]]',
    '(VL(V(O(OVIL)B)(I)((OK)(OTKK)VL))(((IVOL))))|subgroup|LKI|Exceptio' +
      'nGroup 0 (3 sub-exceptions) [LookupError 2, ExceptionGroup 3 (3 su' +
      'b-exceptions) [ExceptionGroup 5 (1 sub-exception) [ExceptionGroup ' +
      '7 (2 sub-exceptions) [IndexError 10, LookupError 11]], ExceptionGr' +
      'oup 15 (1 sub-exception) [IndexError 16], ExceptionGroup 18 (3 sub' +
      '-exceptions) [ExceptionGroup 19 (1 sub-exception) [KeyError 21], E' +
      'xceptionGroup 23 (2 sub-exceptions) [KeyError 26, KeyError 27], Lo' +
      'okupError 30]], ExceptionGroup 33 (1 sub-exception) [ExceptionGrou' +
      'p 34 (1 sub-exception) [ExceptionGroup 35 (2 sub-exceptions) [Inde' +
      'xError 36, LookupError 39]]]]',
    '((KBV)BK)|show|KG|BaseExceptionGroup 0 (3 sub-exceptions) [BaseExc' +
      'eptionGroup 1 (3 sub-exceptions) [KeyError 2, KeyboardInterrupt 3,' +
      ' ValueError 4], KeyboardInterrupt 6, KeyError 7]',
    '(I(((KK)V))((V(VKOO)O))T)|suppress|IBT|ExceptionGroup 0 (2 sub-exc' +
      'eptions) [ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (2 ' +
      'sub-exceptions) [ExceptionGroup 4 (2 sub-exceptions) [KeyError 5, ' +
      'KeyError 6], ValueError 8]], ExceptionGroup 11 (1 sub-exception) [' +
      'ExceptionGroup 12 (3 sub-exceptions) [ValueError 13, ExceptionGrou' +
      'p 14 (4 sub-exceptions) [ValueError 15, KeyError 16, OSError 17, O' +
      'SError 18], OSError 20]]]',
    '(O(V)(LI)(TILI))|suppress|BO|ExceptionGroup 0 (3 sub-exceptions) [' +
      'ExceptionGroup 2 (1 sub-exception) [ValueError 3], ExceptionGroup ' +
      '5 (2 sub-exceptions) [LookupError 6, IndexError 7], ExceptionGroup' +
      ' 9 (4 sub-exceptions) [TypeError 10, IndexError 11, LookupError 12' +
      ', IndexError 13]]',
    '(TO(KOBV))|split|I|None + BaseExceptionGroup 0 (3 sub-exceptions) ' +
      '[TypeError 1, OSError 2, BaseExceptionGroup 3 (4 sub-exceptions) [' +
      'KeyError 4, OSError 5, KeyboardInterrupt 6, ValueError 7]]',
    '(OLTO)|split|TKL|ExceptionGroup 0 (2 sub-exceptions) [LookupError ' +
      '2, TypeError 3] + ExceptionGroup 0 (2 sub-exceptions) [OSError 1, ' +
      'OSError 4]',
    '(O)|split|K|None + ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '((K((OTII)KIV))O)|suppress|ILO|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 3 (2 sub-excep' +
      'tions) [ExceptionGroup 4 (1 sub-exception) [TypeError 6], ValueErr' +
      'or 12]]]',
    '(LK)|split|KL|ExceptionGroup 0 (2 sub-exceptions) [LookupError 1, ' +
      'KeyError 2] + None',
    '((OI)(K)K)|subgroup|IVO|ExceptionGroup 0 (1 sub-exception) [Except' +
      'ionGroup 1 (2 sub-exceptions) [OSError 2, IndexError 3]]',
    '(T)|suppress|B|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '(LTLT)|split|B|None + ExceptionGroup 0 (4 sub-exceptions) [LookupE' +
      'rror 1, TypeError 2, LookupError 3, TypeError 4]',
    '(V)|suppress|TKB|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '((LBI)II(LLOV))|suppress|TL|BaseExceptionGroup 0 (2 sub-exceptions' +
      ') [BaseExceptionGroup 1 (1 sub-exception) [KeyboardInterrupt 3], E' +
      'xceptionGroup 8 (2 sub-exceptions) [OSError 11, ValueError 12]]',
    '(V((TT)(LI(LKKI))T)(IO)(V))|split|O|ExceptionGroup 0 (1 sub-except' +
      'ion) [ExceptionGroup 19 (1 sub-exception) [OSError 21]] + Exceptio' +
      'nGroup 0 (4 sub-exceptions) [ValueError 1, ExceptionGroup 2 (3 sub' +
      '-exceptions) [ExceptionGroup 3 (2 sub-exceptions) [TypeError 4, Ty' +
      'peError 5], ExceptionGroup 7 (3 sub-exceptions) [LookupError 8, In' +
      'dexError 9, ExceptionGroup 10 (4 sub-exceptions) [LookupError 11, ' +
      'KeyError 12, KeyError 13, IndexError 14]], TypeError 17], Exceptio' +
      'nGroup 19 (1 sub-exception) [IndexError 20], ExceptionGroup 23 (1 ' +
      'sub-exception) [ValueError 24]]',
    '(V)|subgroup|TKV|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '(((K(TVTV)(TO)(V))TT(T)))|suppress|BL|ExceptionGroup 0 (1 sub-exce' +
      'ption) [ExceptionGroup 1 (4 sub-exceptions) [ExceptionGroup 2 (3 s' +
      'ub-exceptions) [ExceptionGroup 4 (4 sub-exceptions) [TypeError 5, ' +
      'ValueError 6, TypeError 7, ValueError 8], ExceptionGroup 10 (2 sub' +
      '-exceptions) [TypeError 11, OSError 12], ExceptionGroup 14 (1 sub-' +
      'exception) [ValueError 15]], TypeError 18, TypeError 19, Exception' +
      'Group 20 (1 sub-exception) [TypeError 21]]]',
    '(VVKI)|split|O|None + ExceptionGroup 0 (4 sub-exceptions) [ValueEr' +
      'ror 1, ValueError 2, KeyError 3, IndexError 4]',
    '(L(O(KB)IL)O)|suppress|KV|BaseExceptionGroup 0 (3 sub-exceptions) ' +
      '[LookupError 1, BaseExceptionGroup 2 (4 sub-exceptions) [OSError 3' +
      ', BaseExceptionGroup 4 (1 sub-exception) [KeyboardInterrupt 6], In' +
      'dexError 8, LookupError 9], OSError 11]',
    '(K)|split|T|None + ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(I)|split|OVL|ExceptionGroup 0 (1 sub-exception) [IndexError 1] + ' +
      'None',
    '(KL(((VKL))L((KV)T))I)|show|BK|ExceptionGroup 0 (4 sub-exceptions)' +
      ' [KeyError 1, LookupError 2, ExceptionGroup 3 (3 sub-exceptions) [' +
      'ExceptionGroup 4 (1 sub-exception) [ExceptionGroup 5 (3 sub-except' +
      'ions) [ValueError 6, KeyError 7, LookupError 8]], LookupError 11, ' +
      'ExceptionGroup 12 (2 sub-exceptions) [ExceptionGroup 13 (2 sub-exc' +
      'eptions) [KeyError 14, ValueError 15], TypeError 17]], IndexError ' +
      '20]',
    '(O(LT((O)TK(TIOO))V)(I(LT)I(V(KT)))((OK)L(L(K)K)L))|split|TLO|Exce' +
      'ptionGroup 0 (4 sub-exceptions) [OSError 1, ExceptionGroup 2 (3 su' +
      'b-exceptions) [LookupError 3, TypeError 4, ExceptionGroup 5 (4 sub' +
      '-exceptions) [ExceptionGroup 6 (1 sub-exception) [OSError 7], Type' +
      'Error 9, KeyError 10, ExceptionGroup 11 (4 sub-exceptions) [TypeEr' +
      'ror 12, IndexError 13, OSError 14, OSError 15]]], ExceptionGroup 2' +
      '0 (4 sub-exceptions) [IndexError 21, ExceptionGroup 22 (2 sub-exce' +
      'ptions) [LookupError 23, TypeError 24], IndexError 26, ExceptionGr' +
      'oup 27 (1 sub-exception) [ExceptionGroup 29 (2 sub-exceptions) [Ke' +
      'yError 30, TypeError 31]]], ExceptionGroup 35 (4 sub-exceptions) [' +
      'ExceptionGroup 36 (2 sub-exceptions) [OSError 37, KeyError 38], Lo' +
      'okupError 40, ExceptionGroup 41 (3 sub-exceptions) [LookupError 42' +
      ', ExceptionGroup 43 (1 sub-exception) [KeyError 44], KeyError 46],' +
      ' LookupError 48]] + ExceptionGroup 0 (2 sub-exceptions) [Exception' +
      'Group 2 (1 sub-exception) [ValueError 18], ExceptionGroup 20 (1 su' +
      'b-exception) [ExceptionGroup 27 (1 sub-exception) [ValueError 28]]' +
      ']',
    '(BI)|split|O|None + BaseExceptionGroup 0 (2 sub-exceptions) [Keybo' +
      'ardInterrupt 1, IndexError 2]',
    '(K)|split|IO|None + ExceptionGroup 0 (1 sub-exception) [KeyError 1' +
      ']',
    '(L((T(I)I)(LKLT)(LL))I)|split|B|None + ExceptionGroup 0 (3 sub-exc' +
      'eptions) [LookupError 1, ExceptionGroup 2 (3 sub-exceptions) [Exce' +
      'ptionGroup 3 (3 sub-exceptions) [TypeError 4, ExceptionGroup 5 (1 ' +
      'sub-exception) [IndexError 6], IndexError 8], ExceptionGroup 10 (4' +
      ' sub-exceptions) [LookupError 11, KeyError 12, LookupError 13, Typ' +
      'eError 14], ExceptionGroup 16 (2 sub-exceptions) [LookupError 17, ' +
      'LookupError 18]], IndexError 21]',
    '(TTT)|suppress|T|None',
    '(V)|split|ILT|None + ExceptionGroup 0 (1 sub-exception) [ValueErro' +
      'r 1]',
    '(BLV)|subgroup|BTK|BaseExceptionGroup 0 (1 sub-exception) [Keyboar' +
      'dInterrupt 1]',
    '(V(O(IT(KL))VK)OV)|subgroup|V|ExceptionGroup 0 (3 sub-exceptions) ' +
      '[ValueError 1, ExceptionGroup 2 (1 sub-exception) [ValueError 12],' +
      ' ValueError 16]',
    '((VLTI)BV)|show|OB|BaseExceptionGroup 0 (3 sub-exceptions) [Except' +
      'ionGroup 1 (4 sub-exceptions) [ValueError 2, LookupError 3, TypeEr' +
      'ror 4, IndexError 5], KeyboardInterrupt 7, ValueError 8]',
    '((IB)OI)|suppress|O|BaseExceptionGroup 0 (2 sub-exceptions) [BaseE' +
      'xceptionGroup 1 (2 sub-exceptions) [IndexError 2, KeyboardInterrup' +
      't 3], IndexError 6]',
    '(IB)|split|VKL|ExceptionGroup 0 (1 sub-exception) [IndexError 1] +' +
      ' BaseExceptionGroup 0 (1 sub-exception) [KeyboardInterrupt 2]',
    '(K(((LKTO)IV(O))OOK))|suppress|BKI|ExceptionGroup 0 (1 sub-excepti' +
      'on) [ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 3 (3 sub-' +
      'exceptions) [ExceptionGroup 4 (3 sub-exceptions) [LookupError 5, T' +
      'ypeError 7, OSError 8], ValueError 11, ExceptionGroup 12 (1 sub-ex' +
      'ception) [OSError 13]], OSError 16, OSError 17]]',
    '(TO)|suppress|OTK|None',
    '(T(B((I)VI(OOO)))O)|show|I|BaseExceptionGroup 0 (3 sub-exceptions)' +
      ' [TypeError 1, BaseExceptionGroup 2 (2 sub-exceptions) [KeyboardIn' +
      'terrupt 3, ExceptionGroup 4 (4 sub-exceptions) [ExceptionGroup 5 (' +
      '1 sub-exception) [IndexError 6], ValueError 8, IndexError 9, Excep' +
      'tionGroup 10 (3 sub-exceptions) [OSError 11, OSError 12, OSError 1' +
      '3]]], OSError 17]',
    '(V(BT)(V)L)|split|I|None + BaseExceptionGroup 0 (4 sub-exceptions)' +
      ' [ValueError 1, BaseExceptionGroup 2 (2 sub-exceptions) [KeyboardI' +
      'nterrupt 3, TypeError 4], ExceptionGroup 6 (1 sub-exception) [Valu' +
      'eError 7], LookupError 9]',
    '(LI(LL))|split|T|None + ExceptionGroup 0 (3 sub-exceptions) [Looku' +
      'pError 1, IndexError 2, ExceptionGroup 3 (2 sub-exceptions) [Looku' +
      'pError 4, LookupError 5]]',
    '(B)|split|T|None + BaseExceptionGroup 0 (1 sub-exception) [Keyboar' +
      'dInterrupt 1]',
    '((T(B))T)|show|I|BaseExceptionGroup 0 (2 sub-exceptions) [BaseExce' +
      'ptionGroup 1 (2 sub-exceptions) [TypeError 2, BaseExceptionGroup 3' +
      ' (1 sub-exception) [KeyboardInterrupt 4]], TypeError 7]',
    '(KTTB)|suppress|O|BaseExceptionGroup 0 (4 sub-exceptions) [KeyErro' +
      'r 1, TypeError 2, TypeError 3, KeyboardInterrupt 4]',
    '((I)I)|suppress|TO|ExceptionGroup 0 (2 sub-exceptions) [ExceptionG' +
      'roup 1 (1 sub-exception) [IndexError 2], IndexError 4]',
    '(((B(BI)(KK)T)(B(IBT))(LV)))|suppress|BK|ExceptionGroup 0 (1 sub-e' +
      'xception) [ExceptionGroup 1 (3 sub-exceptions) [ExceptionGroup 2 (' +
      '2 sub-exceptions) [ExceptionGroup 4 (1 sub-exception) [IndexError ' +
      '6], TypeError 12], ExceptionGroup 14 (1 sub-exception) [ExceptionG' +
      'roup 16 (2 sub-exceptions) [IndexError 17, TypeError 19]], Excepti' +
      'onGroup 22 (2 sub-exceptions) [LookupError 23, ValueError 24]]]',
    '((TIL(KB(OTB)))(O((BIK)VO)K)VO)|suppress|TK|BaseExceptionGroup 0 (' +
      '4 sub-exceptions) [BaseExceptionGroup 1 (3 sub-exceptions) [IndexE' +
      'rror 3, LookupError 4, BaseExceptionGroup 5 (2 sub-exceptions) [Ke' +
      'yboardInterrupt 7, BaseExceptionGroup 8 (2 sub-exceptions) [OSErro' +
      'r 9, KeyboardInterrupt 11]]], BaseExceptionGroup 15 (2 sub-excepti' +
      'ons) [OSError 16, BaseExceptionGroup 17 (3 sub-exceptions) [BaseEx' +
      'ceptionGroup 18 (2 sub-exceptions) [KeyboardInterrupt 19, IndexErr' +
      'or 20], ValueError 23, OSError 24]], ValueError 28, OSError 29]',
    '(IV(V((KT)(KIO)TV))I)|split|I|ExceptionGroup 0 (3 sub-exceptions) ' +
      '[IndexError 1, ExceptionGroup 3 (1 sub-exception) [ExceptionGroup ' +
      '5 (1 sub-exception) [ExceptionGroup 10 (1 sub-exception) [IndexErr' +
      'or 12]]], IndexError 19] + ExceptionGroup 0 (2 sub-exceptions) [Va' +
      'lueError 2, ExceptionGroup 3 (2 sub-exceptions) [ValueError 4, Exc' +
      'eptionGroup 5 (4 sub-exceptions) [ExceptionGroup 6 (2 sub-exceptio' +
      'ns) [KeyError 7, TypeError 8], ExceptionGroup 10 (2 sub-exceptions' +
      ') [KeyError 11, OSError 13], TypeError 15, ValueError 16]]]',
    '(L)|show|K|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '(T)|suppress|V|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '(IV)|suppress|VO|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '((IV((ILK)VVO))K)|show|LK|ExceptionGroup 0 (2 sub-exceptions) [Exc' +
      'eptionGroup 1 (3 sub-exceptions) [IndexError 2, ValueError 3, Exce' +
      'ptionGroup 4 (4 sub-exceptions) [ExceptionGroup 5 (3 sub-exception' +
      's) [IndexError 6, LookupError 7, KeyError 8], ValueError 10, Value' +
      'Error 11, OSError 12]], KeyError 15]',
    '(L(ILLT))|subgroup|L|ExceptionGroup 0 (2 sub-exceptions) [LookupEr' +
      'ror 1, ExceptionGroup 2 (3 sub-exceptions) [IndexError 3, LookupEr' +
      'ror 4, LookupError 5]]',
    '(OL)|suppress|LI|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(VV)|suppress|VK|None',
    '(O(TL(LLTL)(LKO))V(TI))|split|OI|ExceptionGroup 0 (3 sub-exception' +
      's) [OSError 1, ExceptionGroup 2 (1 sub-exception) [ExceptionGroup ' +
      '11 (1 sub-exception) [OSError 14]], ExceptionGroup 18 (1 sub-excep' +
      'tion) [IndexError 20]] + ExceptionGroup 0 (3 sub-exceptions) [Exce' +
      'ptionGroup 2 (4 sub-exceptions) [TypeError 3, LookupError 4, Excep' +
      'tionGroup 5 (4 sub-exceptions) [LookupError 6, LookupError 7, Type' +
      'Error 8, LookupError 9], ExceptionGroup 11 (2 sub-exceptions) [Loo' +
      'kupError 12, KeyError 13]], ValueError 17, ExceptionGroup 18 (1 su' +
      'b-exception) [TypeError 19]]',
    '(T(OBI)(KOIK)(VK))|show|OIB|BaseExceptionGroup 0 (4 sub-exceptions' +
      ') [TypeError 1, BaseExceptionGroup 2 (3 sub-exceptions) [OSError 3' +
      ', KeyboardInterrupt 4, IndexError 5], ExceptionGroup 7 (4 sub-exce' +
      'ptions) [KeyError 8, OSError 9, IndexError 10, KeyError 11], Excep' +
      'tionGroup 13 (2 sub-exceptions) [ValueError 14, KeyError 15]]',
    '(V(LO)T)|show|K|ExceptionGroup 0 (3 sub-exceptions) [ValueError 1,' +
      ' ExceptionGroup 2 (2 sub-exceptions) [LookupError 3, OSError 4], T' +
      'ypeError 6]',
    '((IOL)L)|show|TL|ExceptionGroup 0 (2 sub-exceptions) [ExceptionGro' +
      'up 1 (3 sub-exceptions) [IndexError 2, OSError 3, LookupError 4], ' +
      'LookupError 6]',
    '((ITO)(L(TVLV)T))|suppress|KV|ExceptionGroup 0 (2 sub-exceptions) ' +
      '[ExceptionGroup 1 (3 sub-exceptions) [IndexError 2, TypeError 3, O' +
      'SError 4], ExceptionGroup 6 (3 sub-exceptions) [LookupError 7, Exc' +
      'eptionGroup 8 (2 sub-exceptions) [TypeError 9, LookupError 11], Ty' +
      'peError 14]]',
    '(K)|split|BV|None + ExceptionGroup 0 (1 sub-exception) [KeyError 1' +
      ']',
    '(TVI((T)))|split|TV|ExceptionGroup 0 (3 sub-exceptions) [TypeError' +
      ' 1, ValueError 2, ExceptionGroup 4 (1 sub-exception) [ExceptionGro' +
      'up 5 (1 sub-exception) [TypeError 6]]] + ExceptionGroup 0 (1 sub-e' +
      'xception) [IndexError 3]',
    '(II(TII(OV)))|split|TKI|ExceptionGroup 0 (3 sub-exceptions) [Index' +
      'Error 1, IndexError 2, ExceptionGroup 3 (3 sub-exceptions) [TypeEr' +
      'ror 4, IndexError 5, IndexError 6]] + ExceptionGroup 0 (1 sub-exce' +
      'ption) [ExceptionGroup 3 (1 sub-exception) [ExceptionGroup 7 (2 su' +
      'b-exceptions) [OSError 8, ValueError 9]]]',
    '(KIKV)|suppress|T|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1,' +
      ' IndexError 2, KeyError 3, ValueError 4]',
    '((IOI))|subgroup|TB|None',
    '(LLT(LI))|split|TB|ExceptionGroup 0 (1 sub-exception) [TypeError 3' +
      '] + ExceptionGroup 0 (3 sub-exceptions) [LookupError 1, LookupErro' +
      'r 2, ExceptionGroup 4 (2 sub-exceptions) [LookupError 5, IndexErro' +
      'r 6]]',
    '(B)|subgroup|OLB|BaseExceptionGroup 0 (1 sub-exception) [KeyboardI' +
      'nterrupt 1]',
    '(K)|suppress|KI|None',
    '(TTIT)|subgroup|IVKG|ExceptionGroup 0 (4 sub-exceptions) [TypeErro' +
      'r 1, TypeError 2, IndexError 3, TypeError 4]',
    '(V(T(LK)OK)OL)|show|BTI|ExceptionGroup 0 (4 sub-exceptions) [Value' +
      'Error 1, ExceptionGroup 2 (4 sub-exceptions) [TypeError 3, Excepti' +
      'onGroup 4 (2 sub-exceptions) [LookupError 5, KeyError 6], OSError ' +
      '8, KeyError 9], OSError 11, LookupError 12]',
    '(KK(KK)(IIB))|split|BV|BaseExceptionGroup 0 (1 sub-exception) [Bas' +
      'eExceptionGroup 7 (1 sub-exception) [KeyboardInterrupt 10]] + Exce' +
      'ptionGroup 0 (4 sub-exceptions) [KeyError 1, KeyError 2, Exception' +
      'Group 3 (2 sub-exceptions) [KeyError 4, KeyError 5], ExceptionGrou' +
      'p 7 (2 sub-exceptions) [IndexError 8, IndexError 9]]',
    '(K(KT))|suppress|VBT|ExceptionGroup 0 (2 sub-exceptions) [KeyError' +
      ' 1, ExceptionGroup 2 (1 sub-exception) [KeyError 3]]',
    '(KTOK)|suppress|B|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1,' +
      ' TypeError 2, OSError 3, KeyError 4]',
    '(O((VVK))BI)|subgroup|IL|ExceptionGroup 0 (2 sub-exceptions) [Exce' +
      'ptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception)' +
      ' [KeyError 6]], IndexError 10]',
    '(BOI)|suppress|V|BaseExceptionGroup 0 (3 sub-exceptions) [Keyboard' +
      'Interrupt 1, OSError 2, IndexError 3]',
    '(((K(LVKT))))|subgroup|VKI|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (2 sub-exception' +
      's) [KeyError 3, ExceptionGroup 4 (2 sub-exceptions) [ValueError 6,' +
      ' KeyError 7]]]]',
    '(OV(LVL(II(L))))|split|B|None + ExceptionGroup 0 (3 sub-exceptions' +
      ') [OSError 1, ValueError 2, ExceptionGroup 3 (4 sub-exceptions) [L' +
      'ookupError 4, ValueError 5, LookupError 6, ExceptionGroup 7 (3 sub' +
      '-exceptions) [IndexError 8, IndexError 9, ExceptionGroup 10 (1 sub' +
      '-exception) [LookupError 11]]]]',
    '(K((LO)(OVLO)VK))|subgroup|TG|ExceptionGroup 0 (2 sub-exceptions) ' +
      '[KeyError 1, ExceptionGroup 2 (4 sub-exceptions) [ExceptionGroup 3' +
      ' (2 sub-exceptions) [LookupError 4, OSError 5], ExceptionGroup 7 (' +
      '4 sub-exceptions) [OSError 8, ValueError 9, LookupError 10, OSErro' +
      'r 11], ValueError 13, KeyError 14]]',
    '(V(OLT)T(L(L(LO)(KL)(K))B))|split|BV|BaseExceptionGroup 0 (2 sub-e' +
      'xceptions) [ValueError 1, BaseExceptionGroup 8 (1 sub-exception) [' +
      'KeyboardInterrupt 24]] + ExceptionGroup 0 (3 sub-exceptions) [Exce' +
      'ptionGroup 2 (3 sub-exceptions) [OSError 3, LookupError 4, TypeErr' +
      'or 5], TypeError 7, ExceptionGroup 8 (2 sub-exceptions) [LookupErr' +
      'or 9, ExceptionGroup 10 (4 sub-exceptions) [LookupError 11, Except' +
      'ionGroup 12 (2 sub-exceptions) [LookupError 13, OSError 14], Excep' +
      'tionGroup 16 (2 sub-exceptions) [KeyError 17, LookupError 18], Exc' +
      'eptionGroup 20 (1 sub-exception) [KeyError 21]]]]',
    '(ITO(IK))|split|LKI|ExceptionGroup 0 (2 sub-exceptions) [IndexErro' +
      'r 1, ExceptionGroup 4 (2 sub-exceptions) [IndexError 5, KeyError 6' +
      ']] + ExceptionGroup 0 (2 sub-exceptions) [TypeError 2, OSError 3]',
    '(((B))O((OV(L))((OKV)(KBK))))|split|OIK|ExceptionGroup 0 (2 sub-ex' +
      'ceptions) [OSError 6, ExceptionGroup 7 (2 sub-exceptions) [Excepti' +
      'onGroup 8 (1 sub-exception) [OSError 9], ExceptionGroup 15 (2 sub-' +
      'exceptions) [ExceptionGroup 16 (2 sub-exceptions) [OSError 17, Key' +
      'Error 18], ExceptionGroup 21 (2 sub-exceptions) [KeyError 22, KeyE' +
      'rror 24]]]] + BaseExceptionGroup 0 (2 sub-exceptions) [BaseExcepti' +
      'onGroup 1 (1 sub-exception) [BaseExceptionGroup 2 (1 sub-exception' +
      ') [KeyboardInterrupt 3]], BaseExceptionGroup 7 (2 sub-exceptions) ' +
      '[ExceptionGroup 8 (2 sub-exceptions) [ValueError 10, ExceptionGrou' +
      'p 11 (1 sub-exception) [LookupError 12]], BaseExceptionGroup 15 (2' +
      ' sub-exceptions) [ExceptionGroup 16 (1 sub-exception) [ValueError ' +
      '19], BaseExceptionGroup 21 (1 sub-exception) [KeyboardInterrupt 23' +
      ']]]]',
    '(T(((KKL)TVT)(KK(B)(V))LL))|split|LB|BaseExceptionGroup 0 (1 sub-e' +
      'xception) [BaseExceptionGroup 2 (4 sub-exceptions) [ExceptionGroup' +
      ' 3 (1 sub-exception) [ExceptionGroup 4 (3 sub-exceptions) [KeyErro' +
      'r 5, KeyError 6, LookupError 7]], BaseExceptionGroup 13 (3 sub-exc' +
      'eptions) [KeyError 14, KeyError 15, BaseExceptionGroup 16 (1 sub-e' +
      'xception) [KeyboardInterrupt 17]], LookupError 23, LookupError 24]' +
      '] + ExceptionGroup 0 (2 sub-exceptions) [TypeError 1, ExceptionGro' +
      'up 2 (2 sub-exceptions) [ExceptionGroup 3 (3 sub-exceptions) [Type' +
      'Error 9, ValueError 10, TypeError 11], ExceptionGroup 13 (1 sub-ex' +
      'ception) [ExceptionGroup 19 (1 sub-exception) [ValueError 20]]]]',
    '(O)|split|VO|ExceptionGroup 0 (1 sub-exception) [OSError 1] + None',
    '(IOO(LIOT))|split|O|ExceptionGroup 0 (3 sub-exceptions) [OSError 2' +
      ', OSError 3, ExceptionGroup 4 (1 sub-exception) [OSError 7]] + Exc' +
      'eptionGroup 0 (2 sub-exceptions) [IndexError 1, ExceptionGroup 4 (' +
      '3 sub-exceptions) [LookupError 5, IndexError 6, TypeError 8]]',
    '((III(K(I)O))(K))|split|KO|ExceptionGroup 0 (2 sub-exceptions) [Ex' +
      'ceptionGroup 1 (1 sub-exception) [ExceptionGroup 5 (2 sub-exceptio' +
      'ns) [KeyError 6, OSError 10]], ExceptionGroup 13 (1 sub-exception)' +
      ' [KeyError 14]] + ExceptionGroup 0 (1 sub-exception) [ExceptionGro' +
      'up 1 (4 sub-exceptions) [IndexError 2, IndexError 3, IndexError 4,' +
      ' ExceptionGroup 5 (1 sub-exception) [ExceptionGroup 7 (1 sub-excep' +
      'tion) [IndexError 8]]]]',
    '(IOT)|show|L|ExceptionGroup 0 (3 sub-exceptions) [IndexError 1, OS' +
      'Error 2, TypeError 3]',
    '((LOL)(I((VOVO)(KL))(I)T)T(K(TO(KO)(VK))))|split|L|ExceptionGroup ' +
      '0 (3 sub-exceptions) [ExceptionGroup 1 (2 sub-exceptions) [LookupE' +
      'rror 2, LookupError 4], ExceptionGroup 6 (3 sub-exceptions) [Index' +
      'Error 7, ExceptionGroup 8 (1 sub-exception) [ExceptionGroup 15 (2 ' +
      'sub-exceptions) [KeyError 16, LookupError 17]], ExceptionGroup 20 ' +
      '(1 sub-exception) [IndexError 21]], ExceptionGroup 26 (2 sub-excep' +
      'tions) [KeyError 27, ExceptionGroup 28 (2 sub-exceptions) [Excepti' +
      'onGroup 31 (1 sub-exception) [KeyError 32], ExceptionGroup 35 (1 s' +
      'ub-exception) [KeyError 37]]]] + ExceptionGroup 0 (4 sub-exception' +
      's) [ExceptionGroup 1 (1 sub-exception) [OSError 3], ExceptionGroup' +
      ' 6 (2 sub-exceptions) [ExceptionGroup 8 (1 sub-exception) [Excepti' +
      'onGroup 9 (4 sub-exceptions) [ValueError 10, OSError 11, ValueErro' +
      'r 12, OSError 13]], TypeError 23], TypeError 25, ExceptionGroup 26' +
      ' (1 sub-exception) [ExceptionGroup 28 (4 sub-exceptions) [TypeErro' +
      'r 29, OSError 30, ExceptionGroup 31 (1 sub-exception) [OSError 33]' +
      ', ExceptionGroup 35 (1 sub-exception) [ValueError 36]]]]',
    '((IIL))|subgroup|IBG|ExceptionGroup 0 (1 sub-exception) [Exception' +
      'Group 1 (3 sub-exceptions) [IndexError 2, IndexError 3, LookupErro' +
      'r 4]]',
    '(((OI(VV))BT))|suppress|IO|BaseExceptionGroup 0 (1 sub-exception) ' +
      '[BaseExceptionGroup 1 (3 sub-exceptions) [ExceptionGroup 2 (1 sub-' +
      'exception) [ExceptionGroup 5 (2 sub-exceptions) [ValueError 6, Val' +
      'ueError 7]], KeyboardInterrupt 10, TypeError 11]]',
    '(L(K(B)(TTB))I)|split|O|None + BaseExceptionGroup 0 (3 sub-excepti' +
      'ons) [LookupError 1, BaseExceptionGroup 2 (3 sub-exceptions) [KeyE' +
      'rror 3, BaseExceptionGroup 4 (1 sub-exception) [KeyboardInterrupt ' +
      '5], BaseExceptionGroup 7 (3 sub-exceptions) [TypeError 8, TypeErro' +
      'r 9, KeyboardInterrupt 10]], IndexError 13]',
    '(I)|show|BKL|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(OK)|split|L|ExceptionGroup 0 (1 sub-exception) [KeyError 2] + Exc' +
      'eptionGroup 0 (1 sub-exception) [OSError 1]',
    '(((T)(OB)K)K((T(LOB)))(O((KV))))|suppress|TKL|BaseExceptionGroup 0' +
      ' (3 sub-exceptions) [BaseExceptionGroup 1 (1 sub-exception) [BaseE' +
      'xceptionGroup 5 (2 sub-exceptions) [OSError 6, KeyboardInterrupt 7' +
      ']], BaseExceptionGroup 12 (1 sub-exception) [BaseExceptionGroup 13' +
      ' (1 sub-exception) [BaseExceptionGroup 15 (2 sub-exceptions) [OSEr' +
      'ror 17, KeyboardInterrupt 18]]], ExceptionGroup 22 (2 sub-exceptio' +
      'ns) [OSError 23, ExceptionGroup 24 (1 sub-exception) [ExceptionGro' +
      'up 25 (1 sub-exception) [ValueError 27]]]]',
    '((T(KO)))|split|L|ExceptionGroup 0 (1 sub-exception) [ExceptionGro' +
      'up 1 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception) [KeyErr' +
      'or 4]]] + ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (2 ' +
      'sub-exceptions) [TypeError 2, ExceptionGroup 3 (1 sub-exception) [' +
      'OSError 5]]]',
    '(LB(LB(T)((OTL)(VLK)OI)))|split|LTV|ExceptionGroup 0 (2 sub-except' +
      'ions) [LookupError 1, ExceptionGroup 3 (3 sub-exceptions) [LookupE' +
      'rror 4, ExceptionGroup 6 (1 sub-exception) [TypeError 7], Exceptio' +
      'nGroup 9 (3 sub-exceptions) [ExceptionGroup 10 (2 sub-exceptions) ' +
      '[TypeError 12, LookupError 13], ExceptionGroup 15 (3 sub-exception' +
      's) [ValueError 16, LookupError 17, KeyError 18], IndexError 21]]] ' +
      '+ BaseExceptionGroup 0 (2 sub-exceptions) [KeyboardInterrupt 2, Ba' +
      'seExceptionGroup 3 (2 sub-exceptions) [KeyboardInterrupt 5, Except' +
      'ionGroup 9 (2 sub-exceptions) [ExceptionGroup 10 (1 sub-exception)' +
      ' [OSError 11], OSError 20]]]',
    '(KL)|split|OL|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, Loo' +
      'kupError 2] + None',
    '(KKI)|show|KOI|ExceptionGroup 0 (3 sub-exceptions) [KeyError 1, Ke' +
      'yError 2, IndexError 3]',
    '(KOIV)|subgroup|LI|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1' +
      ', IndexError 3]',
    '(T)|suppress|T|None',
    '(IIV)|split|O|None + ExceptionGroup 0 (3 sub-exceptions) [IndexErr' +
      'or 1, IndexError 2, ValueError 3]',
    '((TO)(TTTT))|show|B|ExceptionGroup 0 (2 sub-exceptions) [Exception' +
      'Group 1 (2 sub-exceptions) [TypeError 2, OSError 3], ExceptionGrou' +
      'p 5 (4 sub-exceptions) [TypeError 6, TypeError 7, TypeError 8, Typ' +
      'eError 9]]',
    '(K)|show|OTV|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '((O(OI(KVIT))T)T(L))|split|TLV|ExceptionGroup 0 (3 sub-exceptions)' +
      ' [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 3 (2 sub-exc' +
      'eptions) [IndexError 5, ExceptionGroup 6 (4 sub-exceptions) [KeyEr' +
      'ror 7, ValueError 8, IndexError 9, TypeError 10]], TypeError 13], ' +
      'TypeError 15, ExceptionGroup 16 (1 sub-exception) [LookupError 17]' +
      '] + ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (2 sub-ex' +
      'ceptions) [OSError 2, ExceptionGroup 3 (1 sub-exception) [OSError ' +
      '4]]]',
    '(KLLO)|suppress|TI|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1' +
      ', LookupError 2, LookupError 3, OSError 4]',
    '(L(I((O))L)(BKK))|show|L|BaseExceptionGroup 0 (3 sub-exceptions) [' +
      'LookupError 1, ExceptionGroup 2 (3 sub-exceptions) [IndexError 3, ' +
      'ExceptionGroup 4 (1 sub-exception) [ExceptionGroup 5 (1 sub-except' +
      'ion) [OSError 6]], LookupError 9], BaseExceptionGroup 11 (3 sub-ex' +
      'ceptions) [KeyboardInterrupt 12, KeyError 13, KeyError 14]]',
    '(OIVK)|subgroup|KLI|ExceptionGroup 0 (2 sub-exceptions) [IndexErro' +
      'r 2, KeyError 4]',
    '(T(OTK((TIVO)I(V)))K)|show|T|ExceptionGroup 0 (3 sub-exceptions) [' +
      'TypeError 1, ExceptionGroup 2 (4 sub-exceptions) [OSError 3, TypeE' +
      'rror 4, KeyError 5, ExceptionGroup 6 (3 sub-exceptions) [Exception' +
      'Group 7 (4 sub-exceptions) [TypeError 8, IndexError 9, ValueError ' +
      '10, OSError 11], IndexError 13, ExceptionGroup 14 (1 sub-exception' +
      ') [ValueError 15]]], KeyError 19]',
    '(T(KL(LK(LV)(TT))T)O)|split|IK|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 2 (2 sub-exceptions) [KeyError 3, ExceptionGroup 5' +
      ' (1 sub-exception) [KeyError 7]]] + ExceptionGroup 0 (3 sub-except' +
      'ions) [TypeError 1, ExceptionGroup 2 (3 sub-exceptions) [LookupErr' +
      'or 4, ExceptionGroup 5 (3 sub-exceptions) [LookupError 6, Exceptio' +
      'nGroup 8 (2 sub-exceptions) [LookupError 9, ValueError 10], Except' +
      'ionGroup 12 (2 sub-exceptions) [TypeError 13, TypeError 14]], Type' +
      'Error 17], OSError 19]',
    '(I)|split|BO|None + ExceptionGroup 0 (1 sub-exception) [IndexError' +
      ' 1]',
    '(V)|split|I|None + ExceptionGroup 0 (1 sub-exception) [ValueError ' +
      '1]',
    '(KTII)|split|IKT|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1, ' +
      'TypeError 2, IndexError 3, IndexError 4] + None',
    '(L(OTO(K))OI)|subgroup|VB|None',
    '((V)((OBK)KO)(K(K(OL))T(BB(KVK)))((O)(K(IIT))))|split|B|BaseExcept' +
      'ionGroup 0 (2 sub-exceptions) [BaseExceptionGroup 4 (1 sub-excepti' +
      'on) [BaseExceptionGroup 5 (1 sub-exception) [KeyboardInterrupt 7]]' +
      ', BaseExceptionGroup 13 (1 sub-exception) [BaseExceptionGroup 23 (' +
      '2 sub-exceptions) [KeyboardInterrupt 24, KeyboardInterrupt 25]]] +' +
      ' ExceptionGroup 0 (4 sub-exceptions) [ExceptionGroup 1 (1 sub-exce' +
      'ption) [ValueError 2], ExceptionGroup 4 (3 sub-exceptions) [Except' +
      'ionGroup 5 (2 sub-exceptions) [OSError 6, KeyError 8], KeyError 10' +
      ', OSError 11], ExceptionGroup 13 (4 sub-exceptions) [KeyError 14, ' +
      'ExceptionGroup 15 (2 sub-exceptions) [KeyError 16, ExceptionGroup ' +
      '17 (2 sub-exceptions) [OSError 18, LookupError 19]], TypeError 22,' +
      ' ExceptionGroup 23 (1 sub-exception) [ExceptionGroup 26 (3 sub-exc' +
      'eptions) [KeyError 27, ValueError 28, KeyError 29]]], ExceptionGro' +
      'up 33 (2 sub-exceptions) [ExceptionGroup 34 (1 sub-exception) [OSE' +
      'rror 35], ExceptionGroup 37 (2 sub-exceptions) [KeyError 38, Excep' +
      'tionGroup 39 (3 sub-exceptions) [IndexError 40, IndexError 41, Typ' +
      'eError 42]]]]',
    '(KV)|suppress|IT|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, ' +
      'ValueError 2]',
    '(VVT)|split|B|None + ExceptionGroup 0 (3 sub-exceptions) [ValueErr' +
      'or 1, ValueError 2, TypeError 3]',
    '(KV(LLB))|split|LO|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1' +
      ', ExceptionGroup 3 (2 sub-exceptions) [LookupError 4, LookupError ' +
      '5]] + BaseExceptionGroup 0 (2 sub-exceptions) [ValueError 2, BaseE' +
      'xceptionGroup 3 (1 sub-exception) [KeyboardInterrupt 6]]',
    '(IK(T(V)LL)T)|subgroup|L|ExceptionGroup 0 (3 sub-exceptions) [Inde' +
      'xError 1, KeyError 2, ExceptionGroup 3 (2 sub-exceptions) [LookupE' +
      'rror 8, LookupError 9]]',
    '(VVL)|suppress|TI|ExceptionGroup 0 (3 sub-exceptions) [ValueError ' +
      '1, ValueError 2, LookupError 3]',
    '(OK)|show|I|ExceptionGroup 0 (2 sub-exceptions) [OSError 1, KeyErr' +
      'or 2]',
    '(K)|suppress|BV|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(LTV)|suppress|TI|ExceptionGroup 0 (2 sub-exceptions) [LookupError' +
      ' 1, ValueError 3]',
    '(VKLK)|suppress|KT|ExceptionGroup 0 (2 sub-exceptions) [ValueError' +
      ' 1, LookupError 3]',
    '(OI)|subgroup|B|None',
    '(L(VOVI)(I(T(IVKK)(O)(O))(IVKT))V)|split|BK|ExceptionGroup 0 (1 su' +
      'b-exception) [ExceptionGroup 8 (2 sub-exceptions) [ExceptionGroup ' +
      '10 (1 sub-exception) [ExceptionGroup 12 (2 sub-exceptions) [KeyErr' +
      'or 15, KeyError 16]], ExceptionGroup 25 (1 sub-exception) [KeyErro' +
      'r 28]]] + ExceptionGroup 0 (4 sub-exceptions) [LookupError 1, Exce' +
      'ptionGroup 2 (4 sub-exceptions) [ValueError 3, OSError 4, ValueErr' +
      'or 5, IndexError 6], ExceptionGroup 8 (3 sub-exceptions) [IndexErr' +
      'or 9, ExceptionGroup 10 (4 sub-exceptions) [TypeError 11, Exceptio' +
      'nGroup 12 (2 sub-exceptions) [IndexError 13, ValueError 14], Excep' +
      'tionGroup 18 (1 sub-exception) [OSError 19], ExceptionGroup 21 (1 ' +
      'sub-exception) [OSError 22]], ExceptionGroup 25 (3 sub-exceptions)' +
      ' [IndexError 26, ValueError 27, TypeError 29]], ValueError 32]',
    '(TV(I(L)O)O)|show|TV|ExceptionGroup 0 (4 sub-exceptions) [TypeErro' +
      'r 1, ValueError 2, ExceptionGroup 3 (3 sub-exceptions) [IndexError' +
      ' 4, ExceptionGroup 5 (1 sub-exception) [LookupError 6], OSError 8]' +
      ', OSError 10]',
    '(K)|subgroup|L|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '((TLT)(I)L)|split|BG|ExceptionGroup 0 (3 sub-exceptions) [Exceptio' +
      'nGroup 1 (3 sub-exceptions) [TypeError 2, LookupError 3, TypeError' +
      ' 4], ExceptionGroup 6 (1 sub-exception) [IndexError 7], LookupErro' +
      'r 9] + None',
    '((T))|split|T|ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 1' +
      ' (1 sub-exception) [TypeError 2]] + None',
    '(KO(T))|suppress|KL|ExceptionGroup 0 (2 sub-exceptions) [OSError 2' +
      ', ExceptionGroup 3 (1 sub-exception) [TypeError 4]]',
    '(V(O(K(VKO)VT)KI)K)|split|IK|ExceptionGroup 0 (2 sub-exceptions) [' +
      'ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 4 (2 sub-excep' +
      'tions) [KeyError 5, ExceptionGroup 6 (1 sub-exception) [KeyError 8' +
      ']], KeyError 14, IndexError 15], KeyError 17] + ExceptionGroup 0 (' +
      '2 sub-exceptions) [ValueError 1, ExceptionGroup 2 (2 sub-exception' +
      's) [OSError 3, ExceptionGroup 4 (3 sub-exceptions) [ExceptionGroup' +
      ' 6 (2 sub-exceptions) [ValueError 7, OSError 9], ValueError 11, Ty' +
      'peError 12]]]',
    '(I)|split|KB|None + ExceptionGroup 0 (1 sub-exception) [IndexError' +
      ' 1]',
    '(L)|suppress|ITB|ExceptionGroup 0 (1 sub-exception) [LookupError 1' +
      ']',
    '(IB)|show|TV|BaseExceptionGroup 0 (2 sub-exceptions) [IndexError 1' +
      ', KeyboardInterrupt 2]',
    '(I)|subgroup|VL|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(TK)|show|B|ExceptionGroup 0 (2 sub-exceptions) [TypeError 1, KeyE' +
      'rror 2]',
    '(I)|suppress|T|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(L)|show|BTO|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '(I((T))L(VO))|suppress|KG|None',
    '(VT(L))|suppress|BT|ExceptionGroup 0 (2 sub-exceptions) [ValueErro' +
      'r 1, ExceptionGroup 3 (1 sub-exception) [LookupError 4]]',
    '(OT)|split|IB|None + ExceptionGroup 0 (2 sub-exceptions) [OSError ' +
      '1, TypeError 2]',
    '(K)|suppress|IBT|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(V)|split|KB|None + ExceptionGroup 0 (1 sub-exception) [ValueError' +
      ' 1]',
    '(I)|show|TO|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(B)|split|OB|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInter' +
      'rupt 1] + None',
    '(KL((KIL(LV)))T)|show|BOV|ExceptionGroup 0 (4 sub-exceptions) [Key' +
      'Error 1, LookupError 2, ExceptionGroup 3 (1 sub-exception) [Except' +
      'ionGroup 4 (4 sub-exceptions) [KeyError 5, IndexError 6, LookupErr' +
      'or 7, ExceptionGroup 8 (2 sub-exceptions) [LookupError 9, ValueErr' +
      'or 10]]], TypeError 14]',
    '(K(IOTK)T)|split|LB|ExceptionGroup 0 (2 sub-exceptions) [KeyError ' +
      '1, ExceptionGroup 2 (2 sub-exceptions) [IndexError 3, KeyError 6]]' +
      ' + ExceptionGroup 0 (2 sub-exceptions) [ExceptionGroup 2 (2 sub-ex' +
      'ceptions) [OSError 4, TypeError 5], TypeError 8]',
    '(OL)|suppress|I|ExceptionGroup 0 (2 sub-exceptions) [OSError 1, Lo' +
      'okupError 2]',
    '(K)|suppress|TL|None',
    '((L((BTLI)L)V)O((V)O))|split|B|BaseExceptionGroup 0 (1 sub-excepti' +
      'on) [BaseExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup 3 ' +
      '(1 sub-exception) [BaseExceptionGroup 4 (1 sub-exception) [Keyboar' +
      'dInterrupt 5]]]] + ExceptionGroup 0 (3 sub-exceptions) [ExceptionG' +
      'roup 1 (3 sub-exceptions) [LookupError 2, ExceptionGroup 3 (2 sub-' +
      'exceptions) [ExceptionGroup 4 (3 sub-exceptions) [TypeError 6, Loo' +
      'kupError 7, IndexError 8], LookupError 10], ValueError 12], OSErro' +
      'r 14, ExceptionGroup 15 (2 sub-exceptions) [ExceptionGroup 16 (1 s' +
      'ub-exception) [ValueError 17], OSError 19]]',
    '((L)(LL(TOIL)T))|split|I|ExceptionGroup 0 (1 sub-exception) [Excep' +
      'tionGroup 4 (1 sub-exception) [ExceptionGroup 7 (1 sub-exception) ' +
      '[IndexError 10]]] + ExceptionGroup 0 (2 sub-exceptions) [Exception' +
      'Group 1 (1 sub-exception) [LookupError 2], ExceptionGroup 4 (4 sub' +
      '-exceptions) [LookupError 5, LookupError 6, ExceptionGroup 7 (3 su' +
      'b-exceptions) [TypeError 8, OSError 9, LookupError 11], TypeError ' +
      '13]]',
    '(((VI)VO)V)|suppress|BOI|ExceptionGroup 0 (2 sub-exceptions) [Exce' +
      'ptionGroup 1 (2 sub-exceptions) [ExceptionGroup 2 (1 sub-exception' +
      ') [ValueError 3], ValueError 6], ValueError 9]',
    '((T)(((IIO)))((KOVB))L)|subgroup|KLT|ExceptionGroup 0 (4 sub-excep' +
      'tions) [ExceptionGroup 1 (1 sub-exception) [TypeError 2], Exceptio' +
      'nGroup 4 (1 sub-exception) [ExceptionGroup 5 (1 sub-exception) [Ex' +
      'ceptionGroup 6 (2 sub-exceptions) [IndexError 7, IndexError 8]]], ' +
      'ExceptionGroup 13 (1 sub-exception) [ExceptionGroup 14 (1 sub-exce' +
      'ption) [KeyError 15]], LookupError 21]',
    '(L)|split|B|None + ExceptionGroup 0 (1 sub-exception) [LookupError' +
      ' 1]',
    '(L)|suppress|BL|None',
    '(VO(OLKB))|split|KO|ExceptionGroup 0 (2 sub-exceptions) [OSError 2' +
      ', ExceptionGroup 3 (2 sub-exceptions) [OSError 4, KeyError 6]] + B' +
      'aseExceptionGroup 0 (2 sub-exceptions) [ValueError 1, BaseExceptio' +
      'nGroup 3 (2 sub-exceptions) [LookupError 5, KeyboardInterrupt 7]]',
    '(II)|split|BVTG|ExceptionGroup 0 (2 sub-exceptions) [IndexError 1,' +
      ' IndexError 2] + None',
    '(VBL)|split|K|None + BaseExceptionGroup 0 (3 sub-exceptions) [Valu' +
      'eError 1, KeyboardInterrupt 2, LookupError 3]',
    '(V(TK))|split|L|ExceptionGroup 0 (1 sub-exception) [ExceptionGroup' +
      ' 2 (1 sub-exception) [KeyError 4]] + ExceptionGroup 0 (2 sub-excep' +
      'tions) [ValueError 1, ExceptionGroup 2 (1 sub-exception) [TypeErro' +
      'r 3]]',
    '(V)|suppress|I|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '((((KT)B)VO)KTI)|split|K|ExceptionGroup 0 (2 sub-exceptions) [Exce' +
      'ptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-exception)' +
      ' [ExceptionGroup 3 (1 sub-exception) [KeyError 4]]], KeyError 12] ' +
      '+ BaseExceptionGroup 0 (3 sub-exceptions) [BaseExceptionGroup 1 (3' +
      ' sub-exceptions) [BaseExceptionGroup 2 (2 sub-exceptions) [Excepti' +
      'onGroup 3 (1 sub-exception) [TypeError 5], KeyboardInterrupt 7], V' +
      'alueError 9, OSError 10], TypeError 13, IndexError 14]',
    '((V))|split|TB|None + ExceptionGroup 0 (1 sub-exception) [Exceptio' +
      'nGroup 1 (1 sub-exception) [ValueError 2]]',
    '(IK)|split|IKT|ExceptionGroup 0 (2 sub-exceptions) [IndexError 1, ' +
      'KeyError 2] + None',
    '(VTL)|suppress|I|ExceptionGroup 0 (3 sub-exceptions) [ValueError 1' +
      ', TypeError 2, LookupError 3]',
    '((IT(III(OOOI)))TV(VV))|split|ILG|ExceptionGroup 0 (4 sub-exceptio' +
      'ns) [ExceptionGroup 1 (3 sub-exceptions) [IndexError 2, TypeError ' +
      '3, ExceptionGroup 4 (4 sub-exceptions) [IndexError 5, IndexError 6' +
      ', IndexError 7, ExceptionGroup 8 (4 sub-exceptions) [OSError 9, OS' +
      'Error 10, OSError 11, IndexError 12]]], TypeError 16, ValueError 1' +
      '7, ExceptionGroup 18 (2 sub-exceptions) [ValueError 19, ValueError' +
      ' 20]] + None',
    '(((T(VO)(T)T)))|split|O|ExceptionGroup 0 (1 sub-exception) [Except' +
      'ionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-exception) [' +
      'ExceptionGroup 4 (1 sub-exception) [OSError 6]]]] + ExceptionGroup' +
      ' 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-exception) [Exceptio' +
      'nGroup 2 (4 sub-exceptions) [TypeError 3, ExceptionGroup 4 (1 sub-' +
      'exception) [ValueError 5], ExceptionGroup 8 (1 sub-exception) [Typ' +
      'eError 9], TypeError 11]]]',
    '(((KVTL)TTV)TL)|split|TLO|ExceptionGroup 0 (3 sub-exceptions) [Exc' +
      'eptionGroup 1 (3 sub-exceptions) [ExceptionGroup 2 (3 sub-exceptio' +
      'ns) [KeyError 3, TypeError 5, LookupError 6], TypeError 8, TypeErr' +
      'or 9], TypeError 12, LookupError 13] + ExceptionGroup 0 (1 sub-exc' +
      'eption) [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 2 (1 ' +
      'sub-exception) [ValueError 4], ValueError 10]]',
    '((T)LL)|split|TL|ExceptionGroup 0 (3 sub-exceptions) [ExceptionGro' +
      'up 1 (1 sub-exception) [TypeError 2], LookupError 4, LookupError 5' +
      '] + None',
    '(O)|split|O|ExceptionGroup 0 (1 sub-exception) [OSError 1] + None',
    '(KKTI)|subgroup|LTO|ExceptionGroup 0 (4 sub-exceptions) [KeyError ' +
      '1, KeyError 2, TypeError 3, IndexError 4]',
    '(BI)|show|BL|BaseExceptionGroup 0 (2 sub-exceptions) [KeyboardInte' +
      'rrupt 1, IndexError 2]',
    '((LO)B)|show|TIO|BaseExceptionGroup 0 (2 sub-exceptions) [Exceptio' +
      'nGroup 1 (2 sub-exceptions) [LookupError 2, OSError 3], KeyboardIn' +
      'terrupt 5]',
    '(K(T)KT)|split|I|None + ExceptionGroup 0 (4 sub-exceptions) [KeyEr' +
      'ror 1, ExceptionGroup 2 (1 sub-exception) [TypeError 3], KeyError ' +
      '5, TypeError 6]',
    '(((OOT(KLOB))I)L)|subgroup|BV|BaseExceptionGroup 0 (1 sub-exceptio' +
      'n) [BaseExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup 2 (' +
      '1 sub-exception) [BaseExceptionGroup 6 (1 sub-exception) [Keyboard' +
      'Interrupt 10]]]]',
    '(BT)|show|B|BaseExceptionGroup 0 (2 sub-exceptions) [KeyboardInter' +
      'rupt 1, TypeError 2]',
    '(V(KLTB)(V((B))(O(VIO)V))I)|show|OVL|BaseExceptionGroup 0 (4 sub-e' +
      'xceptions) [ValueError 1, BaseExceptionGroup 2 (4 sub-exceptions) ' +
      '[KeyError 3, LookupError 4, TypeError 5, KeyboardInterrupt 6], Bas' +
      'eExceptionGroup 8 (3 sub-exceptions) [ValueError 9, BaseExceptionG' +
      'roup 10 (1 sub-exception) [BaseExceptionGroup 11 (1 sub-exception)' +
      ' [KeyboardInterrupt 12]], ExceptionGroup 15 (3 sub-exceptions) [OS' +
      'Error 16, ExceptionGroup 17 (3 sub-exceptions) [ValueError 18, Ind' +
      'exError 19, OSError 20], ValueError 22]], IndexError 25]',
    '(TTV)|show|IG|ExceptionGroup 0 (3 sub-exceptions) [TypeError 1, Ty' +
      'peError 2, ValueError 3]',
    '(TL(((LL)IOI)(K(O)O)(B(IL)VI)B)O)|suppress|VO|BaseExceptionGroup 0' +
      ' (3 sub-exceptions) [TypeError 1, LookupError 2, BaseExceptionGrou' +
      'p 3 (4 sub-exceptions) [ExceptionGroup 4 (3 sub-exceptions) [Excep' +
      'tionGroup 5 (2 sub-exceptions) [LookupError 6, LookupError 7], Ind' +
      'exError 9, IndexError 11], ExceptionGroup 13 (1 sub-exception) [Ke' +
      'yError 14], BaseExceptionGroup 20 (3 sub-exceptions) [KeyboardInte' +
      'rrupt 21, ExceptionGroup 22 (2 sub-exceptions) [IndexError 23, Loo' +
      'kupError 24], IndexError 27], KeyboardInterrupt 29]]',
    '((((OI)OL)((IVB)KTV)(BI))BKV)|split|BIO|BaseExceptionGroup 0 (2 su' +
      'b-exceptions) [BaseExceptionGroup 1 (3 sub-exceptions) [ExceptionG' +
      'roup 2 (2 sub-exceptions) [ExceptionGroup 3 (2 sub-exceptions) [OS' +
      'Error 4, IndexError 5], OSError 7], BaseExceptionGroup 10 (1 sub-e' +
      'xception) [BaseExceptionGroup 11 (2 sub-exceptions) [IndexError 12' +
      ', KeyboardInterrupt 14]], BaseExceptionGroup 20 (2 sub-exceptions)' +
      ' [KeyboardInterrupt 21, IndexError 22]], KeyboardInterrupt 25] + E' +
      'xceptionGroup 0 (3 sub-exceptions) [ExceptionGroup 1 (2 sub-except' +
      'ions) [ExceptionGroup 2 (1 sub-exception) [LookupError 8], Excepti' +
      'onGroup 10 (4 sub-exceptions) [ExceptionGroup 11 (1 sub-exception)' +
      ' [ValueError 13], KeyError 16, TypeError 17, ValueError 18]], KeyE' +
      'rror 26, ValueError 27]',
    '((KKI))|split|LO|ExceptionGroup 0 (1 sub-exception) [ExceptionGrou' +
      'p 1 (3 sub-exceptions) [KeyError 2, KeyError 3, IndexError 4]] + N' +
      'one',
    '(OK(VO)I)|show|TIB|ExceptionGroup 0 (4 sub-exceptions) [OSError 1,' +
      ' KeyError 2, ExceptionGroup 3 (2 sub-exceptions) [ValueError 4, OS' +
      'Error 5], IndexError 7]',
    '(T)|split|VO|None + ExceptionGroup 0 (1 sub-exception) [TypeError ' +
      '1]',
    '(T((LO)L))|subgroup|TLK|ExceptionGroup 0 (2 sub-exceptions) [TypeE' +
      'rror 1, ExceptionGroup 2 (2 sub-exceptions) [ExceptionGroup 3 (1 s' +
      'ub-exception) [LookupError 4], LookupError 7]]',
    '((VKL(T(KTTK)(II)(K)))(I))|show|LV|ExceptionGroup 0 (2 sub-excepti' +
      'ons) [ExceptionGroup 1 (4 sub-exceptions) [ValueError 2, KeyError ' +
      '3, LookupError 4, ExceptionGroup 5 (4 sub-exceptions) [TypeError 6' +
      ', ExceptionGroup 7 (4 sub-exceptions) [KeyError 8, TypeError 9, Ty' +
      'peError 10, KeyError 11], ExceptionGroup 13 (2 sub-exceptions) [In' +
      'dexError 14, IndexError 15], ExceptionGroup 17 (1 sub-exception) [' +
      'KeyError 18]]], ExceptionGroup 22 (1 sub-exception) [IndexError 23' +
      ']]',
    '((I(I(V)VL))KV)|split|LT|ExceptionGroup 0 (2 sub-exceptions) [Exce' +
      'ptionGroup 1 (2 sub-exceptions) [IndexError 2, ExceptionGroup 3 (2' +
      ' sub-exceptions) [IndexError 4, LookupError 9]], KeyError 12] + Ex' +
      'ceptionGroup 0 (2 sub-exceptions) [ExceptionGroup 1 (1 sub-excepti' +
      'on) [ExceptionGroup 3 (2 sub-exceptions) [ExceptionGroup 5 (1 sub-' +
      'exception) [ValueError 6], ValueError 8]], ValueError 13]',
    '(IOOK)|split|V|None + ExceptionGroup 0 (4 sub-exceptions) [IndexEr' +
      'ror 1, OSError 2, OSError 3, KeyError 4]',
    '(((K)O)OOT)|subgroup|IV|None',
    '((TT(K)))|suppress|I|ExceptionGroup 0 (1 sub-exception) [Exception' +
      'Group 1 (3 sub-exceptions) [TypeError 2, TypeError 3, ExceptionGro' +
      'up 4 (1 sub-exception) [KeyError 5]]]',
    '(TLKI)|show|L|ExceptionGroup 0 (4 sub-exceptions) [TypeError 1, Lo' +
      'okupError 2, KeyError 3, IndexError 4]',
    '(B)|suppress|K|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInt' +
      'errupt 1]',
    '(LBL)|split|KOG|BaseExceptionGroup 0 (3 sub-exceptions) [LookupErr' +
      'or 1, KeyboardInterrupt 2, LookupError 3] + None',
    '(L(VOT)T)|subgroup|K|None',
    '(I)|show|VI|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(I(((VOOT)T)(TKI)T))|show|BKO|ExceptionGroup 0 (2 sub-exceptions) ' +
      '[IndexError 1, ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup' +
      ' 3 (2 sub-exceptions) [ExceptionGroup 4 (4 sub-exceptions) [ValueE' +
      'rror 5, OSError 6, OSError 7, TypeError 8], TypeError 10], Excepti' +
      'onGroup 12 (3 sub-exceptions) [TypeError 13, KeyError 14, IndexErr' +
      'or 15], TypeError 17]]',
    '(B(LO))|split|V|None + BaseExceptionGroup 0 (2 sub-exceptions) [Ke' +
      'yboardInterrupt 1, ExceptionGroup 2 (2 sub-exceptions) [LookupErro' +
      'r 3, OSError 4]]',
    '(((VO(BT))(IB)K)B)|split|KIB|BaseExceptionGroup 0 (2 sub-exception' +
      's) [BaseExceptionGroup 1 (3 sub-exceptions) [BaseExceptionGroup 2 ' +
      '(1 sub-exception) [BaseExceptionGroup 5 (1 sub-exception) [Keyboar' +
      'dInterrupt 6]], BaseExceptionGroup 10 (2 sub-exceptions) [IndexErr' +
      'or 11, KeyboardInterrupt 12], KeyError 14], KeyboardInterrupt 16] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-exce' +
      'ption) [ExceptionGroup 2 (3 sub-exceptions) [ValueError 3, OSError' +
      ' 4, ExceptionGroup 5 (1 sub-exception) [TypeError 7]]]]',
    '(K)|suppress|OV|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(B)|split|KBL|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInte' +
      'rrupt 1] + None',
    '((TKK(TT)))|suppress|TKV|None',
    '(V)|split|VB|ExceptionGroup 0 (1 sub-exception) [ValueError 1] + N' +
      'one',
    '(TK(((LLO))I)((I(O)IV)OVI))|suppress|VLI|ExceptionGroup 0 (3 sub-e' +
      'xceptions) [TypeError 1, ExceptionGroup 3 (1 sub-exception) [Excep' +
      'tionGroup 4 (1 sub-exception) [ExceptionGroup 5 (1 sub-exception) ' +
      '[OSError 8]]], ExceptionGroup 13 (2 sub-exceptions) [ExceptionGrou' +
      'p 14 (1 sub-exception) [ExceptionGroup 16 (1 sub-exception) [OSErr' +
      'or 17]], OSError 22]]',
    '(IK(((TVTT)K)((B)TBK))O)|suppress|I|BaseExceptionGroup 0 (3 sub-ex' +
      'ceptions) [KeyError 2, BaseExceptionGroup 3 (2 sub-exceptions) [Ex' +
      'ceptionGroup 4 (2 sub-exceptions) [ExceptionGroup 5 (4 sub-excepti' +
      'ons) [TypeError 6, ValueError 7, TypeError 8, TypeError 9], KeyErr' +
      'or 11], BaseExceptionGroup 13 (4 sub-exceptions) [BaseExceptionGro' +
      'up 14 (1 sub-exception) [KeyboardInterrupt 15], TypeError 17, Keyb' +
      'oardInterrupt 18, KeyError 19]], OSError 22]',
    '(OLT)|subgroup|TO|ExceptionGroup 0 (2 sub-exceptions) [OSError 1, ' +
      'TypeError 3]',
    '(LI)|suppress|OIG|None',
    '(OOO)|suppress|OKB|None',
    '(B(O)V)|split|TI|None + BaseExceptionGroup 0 (3 sub-exceptions) [K' +
      'eyboardInterrupt 1, ExceptionGroup 2 (1 sub-exception) [OSError 3]' +
      ', ValueError 5]',
    '((((VLK))IVK)L(I(LK)T)K)|split|K|ExceptionGroup 0 (3 sub-exception' +
      's) [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 2 (1 sub-e' +
      'xception) [ExceptionGroup 3 (1 sub-exception) [KeyError 6]], KeyEr' +
      'ror 11], ExceptionGroup 14 (1 sub-exception) [ExceptionGroup 16 (1' +
      ' sub-exception) [KeyError 18]], KeyError 22] + ExceptionGroup 0 (3' +
      ' sub-exceptions) [ExceptionGroup 1 (3 sub-exceptions) [ExceptionGr' +
      'oup 2 (1 sub-exception) [ExceptionGroup 3 (2 sub-exceptions) [Valu' +
      'eError 4, LookupError 5]], IndexError 9, ValueError 10], LookupErr' +
      'or 13, ExceptionGroup 14 (3 sub-exceptions) [IndexError 15, Except' +
      'ionGroup 16 (1 sub-exception) [LookupError 17], TypeError 20]]',
    '(T)|suppress|IT|None',
    '(V(IKL))|suppress|T|ExceptionGroup 0 (2 sub-exceptions) [ValueErro' +
      'r 1, ExceptionGroup 2 (3 sub-exceptions) [IndexError 3, KeyError 4' +
      ', LookupError 5]]',
    '((TIT(IT))IO)|subgroup|LT|ExceptionGroup 0 (2 sub-exceptions) [Exc' +
      'eptionGroup 1 (4 sub-exceptions) [TypeError 2, IndexError 3, TypeE' +
      'rror 4, ExceptionGroup 5 (2 sub-exceptions) [IndexError 6, TypeErr' +
      'or 7]], IndexError 10]',
    '((LO))|suppress|OVB|ExceptionGroup 0 (1 sub-exception) [ExceptionG' +
      'roup 1 (1 sub-exception) [LookupError 2]]',
    '(B(VK)T(V((LT)V(LV)V)(IO)(V)))|suppress|KOT|BaseExceptionGroup 0 (' +
      '3 sub-exceptions) [KeyboardInterrupt 1, ExceptionGroup 2 (1 sub-ex' +
      'ception) [ValueError 3], ExceptionGroup 7 (4 sub-exceptions) [Valu' +
      'eError 8, ExceptionGroup 9 (4 sub-exceptions) [ExceptionGroup 10 (' +
      '1 sub-exception) [LookupError 11], ValueError 14, ExceptionGroup 1' +
      '5 (2 sub-exceptions) [LookupError 16, ValueError 17], ValueError 1' +
      '9], ExceptionGroup 21 (1 sub-exception) [IndexError 22], Exception' +
      'Group 25 (1 sub-exception) [ValueError 26]]]',
    '(((VIL(IKK)))K)|split|OL|ExceptionGroup 0 (2 sub-exceptions) [Exce' +
      'ptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (3 sub-exceptions' +
      ') [IndexError 4, LookupError 5, ExceptionGroup 6 (3 sub-exceptions' +
      ') [IndexError 7, KeyError 8, KeyError 9]]], KeyError 13] + Excepti' +
      'onGroup 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-exception) [E' +
      'xceptionGroup 2 (1 sub-exception) [ValueError 3]]]',
    '((BT))|split|TOV|ExceptionGroup 0 (1 sub-exception) [ExceptionGrou' +
      'p 1 (1 sub-exception) [TypeError 3]] + BaseExceptionGroup 0 (1 sub' +
      '-exception) [BaseExceptionGroup 1 (1 sub-exception) [KeyboardInter' +
      'rupt 2]]',
    '(K((LV)TK))|split|IT|ExceptionGroup 0 (1 sub-exception) [Exception' +
      'Group 2 (1 sub-exception) [TypeError 7]] + ExceptionGroup 0 (2 sub' +
      '-exceptions) [KeyError 1, ExceptionGroup 2 (2 sub-exceptions) [Exc' +
      'eptionGroup 3 (2 sub-exceptions) [LookupError 4, ValueError 5], Ke' +
      'yError 8]]',
    '((VI)((IKK)BK(VV))K)|split|KVOG|BaseExceptionGroup 0 (3 sub-except' +
      'ions) [ExceptionGroup 1 (2 sub-exceptions) [ValueError 2, IndexErr' +
      'or 3], BaseExceptionGroup 5 (4 sub-exceptions) [ExceptionGroup 6 (' +
      '3 sub-exceptions) [IndexError 7, KeyError 8, KeyError 9], Keyboard' +
      'Interrupt 11, KeyError 12, ExceptionGroup 13 (2 sub-exceptions) [V' +
      'alueError 14, ValueError 15]], KeyError 18] + None',
    '(LT(KL(I)K)I)|show|TIO|ExceptionGroup 0 (4 sub-exceptions) [Lookup' +
      'Error 1, TypeError 2, ExceptionGroup 3 (4 sub-exceptions) [KeyErro' +
      'r 4, LookupError 5, ExceptionGroup 6 (1 sub-exception) [IndexError' +
      ' 7], KeyError 9], IndexError 11]',
    '((O(LVTT)O)V)|suppress|TVO|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 1 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception' +
      ') [LookupError 4]]]',
    '(I)|suppress|LVKG|None',
    '((IKK)KVO)|show|T|ExceptionGroup 0 (4 sub-exceptions) [ExceptionGr' +
      'oup 1 (3 sub-exceptions) [IndexError 2, KeyError 3, KeyError 4], K' +
      'eyError 6, ValueError 7, OSError 8]',
    '(IK)|split|BKL|ExceptionGroup 0 (2 sub-exceptions) [IndexError 1, ' +
      'KeyError 2] + None',
    '(TBOI)|split|I|ExceptionGroup 0 (1 sub-exception) [IndexError 4] +' +
      ' BaseExceptionGroup 0 (3 sub-exceptions) [TypeError 1, KeyboardInt' +
      'errupt 2, OSError 3]',
    '(K((I)OK)(B(OI)K))|subgroup|VI|ExceptionGroup 0 (2 sub-exceptions)' +
      ' [ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-exce' +
      'ption) [IndexError 4]], ExceptionGroup 9 (1 sub-exception) [Except' +
      'ionGroup 11 (1 sub-exception) [IndexError 13]]]',
    '(O)|show|LI|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(OL)|subgroup|V|None',
    '(OT)|split|KLT|ExceptionGroup 0 (1 sub-exception) [TypeError 2] + ' +
      'ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(VLVI)|split|KT|None + ExceptionGroup 0 (4 sub-exceptions) [ValueE' +
      'rror 1, LookupError 2, ValueError 3, IndexError 4]',
    '((K)T)|split|OV|None + ExceptionGroup 0 (2 sub-exceptions) [Except' +
      'ionGroup 1 (1 sub-exception) [KeyError 2], TypeError 4]',
    '(L(II((KT))O)II)|suppress|K|ExceptionGroup 0 (4 sub-exceptions) [L' +
      'ookupError 1, ExceptionGroup 2 (4 sub-exceptions) [IndexError 3, I' +
      'ndexError 4, ExceptionGroup 5 (1 sub-exception) [ExceptionGroup 6 ' +
      '(1 sub-exception) [TypeError 8]], OSError 11], IndexError 13, Inde' +
      'xError 14]',
    '(LTL)|split|TB|ExceptionGroup 0 (1 sub-exception) [TypeError 2] + ' +
      'ExceptionGroup 0 (2 sub-exceptions) [LookupError 1, LookupError 3]',
    '((VI))|suppress|TBI|ExceptionGroup 0 (1 sub-exception) [ExceptionG' +
      'roup 1 (1 sub-exception) [ValueError 2]]',
    '((K(VTV)(K)K)B)|split|TL|ExceptionGroup 0 (1 sub-exception) [Excep' +
      'tionGroup 1 (4 sub-exceptions) [KeyError 2, ExceptionGroup 3 (1 su' +
      'b-exception) [TypeError 5], ExceptionGroup 8 (1 sub-exception) [Ke' +
      'yError 9], KeyError 11]] + BaseExceptionGroup 0 (2 sub-exceptions)' +
      ' [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 3 (2 sub-exce' +
      'ptions) [ValueError 4, ValueError 6]], KeyboardInterrupt 13]',
    '(B)|split|KT|None + BaseExceptionGroup 0 (1 sub-exception) [Keyboa' +
      'rdInterrupt 1]',
    '((T)V)|split|B|None + ExceptionGroup 0 (2 sub-exceptions) [Excepti' +
      'onGroup 1 (1 sub-exception) [TypeError 2], ValueError 4]',
    '((((IBVB)LK)((O)LV(OKO)))((OK(III))KI(TV))O)|show|BKO|BaseExceptio' +
      'nGroup 0 (3 sub-exceptions) [BaseExceptionGroup 1 (2 sub-exception' +
      's) [BaseExceptionGroup 2 (3 sub-exceptions) [BaseExceptionGroup 3 ' +
      '(4 sub-exceptions) [IndexError 4, KeyboardInterrupt 5, ValueError ' +
      '6, KeyboardInterrupt 7], LookupError 9, KeyError 10], ExceptionGro' +
      'up 12 (4 sub-exceptions) [ExceptionGroup 13 (1 sub-exception) [OSE' +
      'rror 14], LookupError 16, ValueError 17, ExceptionGroup 18 (3 sub-' +
      'exceptions) [OSError 19, KeyError 20, OSError 21]]], ExceptionGrou' +
      'p 25 (4 sub-exceptions) [ExceptionGroup 26 (3 sub-exceptions) [OSE' +
      'rror 27, KeyError 28, ExceptionGroup 29 (3 sub-exceptions) [IndexE' +
      'rror 30, IndexError 31, IndexError 32]], KeyError 35, IndexError 3' +
      '6, ExceptionGroup 37 (2 sub-exceptions) [TypeError 38, ValueError ' +
      '39]], OSError 42]',
    '(I(LOLL)(((VKLI))(VIVK)IL)(LTTB))|split|KI|ExceptionGroup 0 (2 sub' +
      '-exceptions) [IndexError 1, ExceptionGroup 8 (3 sub-exceptions) [E' +
      'xceptionGroup 9 (1 sub-exception) [ExceptionGroup 10 (2 sub-except' +
      'ions) [KeyError 12, IndexError 14]], ExceptionGroup 17 (2 sub-exce' +
      'ptions) [IndexError 19, KeyError 21], IndexError 23]] + BaseExcept' +
      'ionGroup 0 (3 sub-exceptions) [ExceptionGroup 2 (4 sub-exceptions)' +
      ' [LookupError 3, OSError 4, LookupError 5, LookupError 6], Excepti' +
      'onGroup 8 (3 sub-exceptions) [ExceptionGroup 9 (1 sub-exception) [' +
      'ExceptionGroup 10 (2 sub-exceptions) [ValueError 11, LookupError 1' +
      '3]], ExceptionGroup 17 (2 sub-exceptions) [ValueError 18, ValueErr' +
      'or 20], LookupError 24], BaseExceptionGroup 26 (4 sub-exceptions) ' +
      '[LookupError 27, TypeError 28, TypeError 29, KeyboardInterrupt 30]' +
      ']',
    '(O)|subgroup|TI|None',
    '((TI)BLI)|split|BT|BaseExceptionGroup 0 (2 sub-exceptions) [Except' +
      'ionGroup 1 (1 sub-exception) [TypeError 2], KeyboardInterrupt 5] +' +
      ' ExceptionGroup 0 (3 sub-exceptions) [ExceptionGroup 1 (1 sub-exce' +
      'ption) [IndexError 3], LookupError 6, IndexError 7]',
    '(L)|show|L|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '(T(VL))|split|B|None + ExceptionGroup 0 (2 sub-exceptions) [TypeEr' +
      'ror 1, ExceptionGroup 2 (2 sub-exceptions) [ValueError 3, LookupEr' +
      'ror 4]]',
    '(B(OO))|subgroup|I|None',
    '((IOT)KI)|suppress|VL|ExceptionGroup 0 (1 sub-exception) [Exceptio' +
      'nGroup 1 (2 sub-exceptions) [OSError 3, TypeError 4]]',
    '(B)|split|L|None + BaseExceptionGroup 0 (1 sub-exception) [Keyboar' +
      'dInterrupt 1]',
    '(IKV)|suppress|L|ExceptionGroup 0 (1 sub-exception) [ValueError 3]',
    '(KL)|subgroup|LVB|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1,' +
      ' LookupError 2]',
    '(I)|split|B|None + ExceptionGroup 0 (1 sub-exception) [IndexError ' +
      '1]',
    '((TLT)KBT)|split|LB|BaseExceptionGroup 0 (3 sub-exceptions) [Excep' +
      'tionGroup 1 (1 sub-exception) [LookupError 3], KeyError 6, Keyboar' +
      'dInterrupt 7] + ExceptionGroup 0 (2 sub-exceptions) [ExceptionGrou' +
      'p 1 (2 sub-exceptions) [TypeError 2, TypeError 4], TypeError 8]',
    '((VI((VOBO)KK))TVK)|split|LG|BaseExceptionGroup 0 (4 sub-exception' +
      's) [BaseExceptionGroup 1 (3 sub-exceptions) [ValueError 2, IndexEr' +
      'ror 3, BaseExceptionGroup 4 (3 sub-exceptions) [BaseExceptionGroup' +
      ' 5 (4 sub-exceptions) [ValueError 6, OSError 7, KeyboardInterrupt ' +
      '8, OSError 9], KeyError 11, KeyError 12]], TypeError 15, ValueErro' +
      'r 16, KeyError 17] + None',
    '(V)|suppress|OV|None',
    '(V(V)K(I))|suppress|OVT|ExceptionGroup 0 (2 sub-exceptions) [KeyEr' +
      'ror 5, ExceptionGroup 6 (1 sub-exception) [IndexError 7]]',
    '(V(V(OBV)I)I(L((I))VT))|subgroup|K|None',
    '((T)(K((LOT)(KT)K(KTOI))L))|subgroup|LTK|ExceptionGroup 0 (2 sub-e' +
      'xceptions) [ExceptionGroup 1 (1 sub-exception) [TypeError 2], Exce' +
      'ptionGroup 4 (3 sub-exceptions) [KeyError 5, ExceptionGroup 6 (4 s' +
      'ub-exceptions) [ExceptionGroup 7 (2 sub-exceptions) [LookupError 8' +
      ', TypeError 10], ExceptionGroup 12 (2 sub-exceptions) [KeyError 13' +
      ', TypeError 14], KeyError 16, ExceptionGroup 17 (3 sub-exceptions)' +
      ' [KeyError 18, TypeError 19, IndexError 21]], LookupError 24]]',
    '((L(I))K)|split|BKL|ExceptionGroup 0 (2 sub-exceptions) [Exception' +
      'Group 1 (2 sub-exceptions) [LookupError 2, ExceptionGroup 3 (1 sub' +
      '-exception) [IndexError 4]], KeyError 7] + None',
    '(O)|split|LO|ExceptionGroup 0 (1 sub-exception) [OSError 1] + None',
    '(V(I))|subgroup|B|None',
    '(LK)|split|V|None + ExceptionGroup 0 (2 sub-exceptions) [LookupErr' +
      'or 1, KeyError 2]',
    '(B(T((TBL))))|split|IVT|ExceptionGroup 0 (1 sub-exception) [Except' +
      'ionGroup 2 (2 sub-exceptions) [TypeError 3, ExceptionGroup 4 (1 su' +
      'b-exception) [ExceptionGroup 5 (1 sub-exception) [TypeError 6]]]] ' +
      '+ BaseExceptionGroup 0 (2 sub-exceptions) [KeyboardInterrupt 1, Ba' +
      'seExceptionGroup 2 (1 sub-exception) [BaseExceptionGroup 4 (1 sub-' +
      'exception) [BaseExceptionGroup 5 (2 sub-exceptions) [KeyboardInter' +
      'rupt 7, LookupError 8]]]]',
    '(V)|suppress|ITO|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '(KIIB)|suppress|LVO|BaseExceptionGroup 0 (1 sub-exception) [Keyboa' +
      'rdInterrupt 4]',
    '((K(IV(L)O)V))|split|BT|None + ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (3 sub-exceptions) [KeyError 2, ExceptionGroup 3' +
      ' (4 sub-exceptions) [IndexError 4, ValueError 5, ExceptionGroup 6 ' +
      '(1 sub-exception) [LookupError 7], OSError 9], ValueError 11]]',
    '(L)|suppress|B|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '(II)|show|T|ExceptionGroup 0 (2 sub-exceptions) [IndexError 1, Ind' +
      'exError 2]',
    '(VB)|suppress|LVO|BaseExceptionGroup 0 (1 sub-exception) [Keyboard' +
      'Interrupt 2]',
    '((KITB)(IO(T)I)V)|show|TI|BaseExceptionGroup 0 (3 sub-exceptions) ' +
      '[BaseExceptionGroup 1 (4 sub-exceptions) [KeyError 2, IndexError 3' +
      ', TypeError 4, KeyboardInterrupt 5], ExceptionGroup 7 (4 sub-excep' +
      'tions) [IndexError 8, OSError 9, ExceptionGroup 10 (1 sub-exceptio' +
      'n) [TypeError 11], IndexError 13], ValueError 15]',
    '(LBTK)|split|TVL|ExceptionGroup 0 (3 sub-exceptions) [LookupError ' +
      '1, TypeError 3, KeyError 4] + BaseExceptionGroup 0 (1 sub-exceptio' +
      'n) [KeyboardInterrupt 2]',
    '(OIV)|show|K|ExceptionGroup 0 (3 sub-exceptions) [OSError 1, Index' +
      'Error 2, ValueError 3]',
    '((((I)T))((I))((VL(VOLI))KB)V)|split|IV|ExceptionGroup 0 (4 sub-ex' +
      'ceptions) [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1' +
      ' sub-exception) [ExceptionGroup 3 (1 sub-exception) [IndexError 4]' +
      ']], ExceptionGroup 9 (1 sub-exception) [ExceptionGroup 10 (1 sub-e' +
      'xception) [IndexError 11]], ExceptionGroup 14 (1 sub-exception) [E' +
      'xceptionGroup 15 (2 sub-exceptions) [ValueError 16, ExceptionGroup' +
      ' 18 (2 sub-exceptions) [ValueError 19, IndexError 22]]], ValueErro' +
      'r 28] + BaseExceptionGroup 0 (2 sub-exceptions) [ExceptionGroup 1 ' +
      '(1 sub-exception) [ExceptionGroup 2 (1 sub-exception) [TypeError 6' +
      ']], BaseExceptionGroup 14 (3 sub-exceptions) [ExceptionGroup 15 (2' +
      ' sub-exceptions) [LookupError 17, ExceptionGroup 18 (2 sub-excepti' +
      'ons) [OSError 20, LookupError 21]], KeyError 25, KeyboardInterrupt' +
      ' 26]]',
    '(LKK)|show|KLI|ExceptionGroup 0 (3 sub-exceptions) [LookupError 1,' +
      ' KeyError 2, KeyError 3]',
    '(KL)|subgroup|VG|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, ' +
      'LookupError 2]',
    '(KV(OTL))|split|TVO|ExceptionGroup 0 (2 sub-exceptions) [ValueErro' +
      'r 2, ExceptionGroup 3 (2 sub-exceptions) [OSError 4, TypeError 5]]' +
      ' + ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, ExceptionGroup' +
      ' 3 (1 sub-exception) [LookupError 6]]',
    '(VOO)|split|VIB|ExceptionGroup 0 (1 sub-exception) [ValueError 1] ' +
      '+ ExceptionGroup 0 (2 sub-exceptions) [OSError 2, OSError 3]',
    '((B(KKT(BL)))OI)|split|IO|ExceptionGroup 0 (2 sub-exceptions) [OSE' +
      'rror 13, IndexError 14] + BaseExceptionGroup 0 (1 sub-exception) [' +
      'BaseExceptionGroup 1 (2 sub-exceptions) [KeyboardInterrupt 2, Base' +
      'ExceptionGroup 3 (4 sub-exceptions) [KeyError 4, KeyError 5, TypeE' +
      'rror 6, BaseExceptionGroup 7 (2 sub-exceptions) [KeyboardInterrupt' +
      ' 8, LookupError 9]]]]',
    '(((B)L)I((KT(I)O)KK(TO)))|show|ITK|BaseExceptionGroup 0 (3 sub-exc' +
      'eptions) [BaseExceptionGroup 1 (2 sub-exceptions) [BaseExceptionGr' +
      'oup 2 (1 sub-exception) [KeyboardInterrupt 3], LookupError 5], Ind' +
      'exError 7, ExceptionGroup 8 (4 sub-exceptions) [ExceptionGroup 9 (' +
      '4 sub-exceptions) [KeyError 10, TypeError 11, ExceptionGroup 12 (1' +
      ' sub-exception) [IndexError 13], OSError 15], KeyError 17, KeyErro' +
      'r 18, ExceptionGroup 19 (2 sub-exceptions) [TypeError 20, OSError ' +
      '21]]]',
    '(BI)|suppress|K|BaseExceptionGroup 0 (2 sub-exceptions) [KeyboardI' +
      'nterrupt 1, IndexError 2]',
    '((B(I))(VK)V)|suppress|IOB|ExceptionGroup 0 (2 sub-exceptions) [Ex' +
      'ceptionGroup 7 (2 sub-exceptions) [ValueError 8, KeyError 9], Valu' +
      'eError 11]',
    '(V(I)L)|subgroup|KOI|ExceptionGroup 0 (1 sub-exception) [Exception' +
      'Group 2 (1 sub-exception) [IndexError 3]]',
    '(L(I(OB(O)))(VI(O))(K(V(VVKK))(L)O))|split|KLB|BaseExceptionGroup ' +
      '0 (4 sub-exceptions) [LookupError 1, BaseExceptionGroup 2 (2 sub-e' +
      'xceptions) [IndexError 3, BaseExceptionGroup 4 (1 sub-exception) [' +
      'KeyboardInterrupt 6]], ExceptionGroup 12 (1 sub-exception) [IndexE' +
      'rror 14], ExceptionGroup 19 (3 sub-exceptions) [KeyError 20, Excep' +
      'tionGroup 21 (1 sub-exception) [ExceptionGroup 23 (2 sub-exception' +
      's) [KeyError 26, KeyError 27]], ExceptionGroup 30 (1 sub-exception' +
      ') [LookupError 31]]] + ExceptionGroup 0 (3 sub-exceptions) [Except' +
      'ionGroup 2 (1 sub-exception) [ExceptionGroup 4 (2 sub-exceptions) ' +
      '[OSError 5, ExceptionGroup 7 (1 sub-exception) [OSError 8]]], Exce' +
      'ptionGroup 12 (2 sub-exceptions) [ValueError 13, ExceptionGroup 15' +
      ' (1 sub-exception) [OSError 16]], ExceptionGroup 19 (2 sub-excepti' +
      'ons) [ExceptionGroup 21 (2 sub-exceptions) [ValueError 22, Excepti' +
      'onGroup 23 (2 sub-exceptions) [ValueError 24, ValueError 25]], OSE' +
      'rror 33]]',
    '(LK)|show|O|ExceptionGroup 0 (2 sub-exceptions) [LookupError 1, Ke' +
      'yError 2]',
    '(OBL(TLV((LVV)(LV)OV)))|suppress|TV|BaseExceptionGroup 0 (4 sub-ex' +
      'ceptions) [OSError 1, KeyboardInterrupt 2, LookupError 3, Exceptio' +
      'nGroup 4 (2 sub-exceptions) [LookupError 6, ExceptionGroup 8 (3 su' +
      'b-exceptions) [ExceptionGroup 9 (1 sub-exception) [LookupError 10]' +
      ', ExceptionGroup 14 (1 sub-exception) [LookupError 15], OSError 18' +
      ']]]',
    '((B(V))VT)|suppress|BIO|ExceptionGroup 0 (3 sub-exceptions) [Excep' +
      'tionGroup 1 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception) ' +
      '[ValueError 4]], ValueError 7, TypeError 8]',
    '(((K(B)))T(((I)K)KL))|split|VTK|ExceptionGroup 0 (3 sub-exceptions' +
      ') [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-exc' +
      'eption) [KeyError 3]], TypeError 9, ExceptionGroup 10 (2 sub-excep' +
      'tions) [ExceptionGroup 11 (1 sub-exception) [KeyError 15], KeyErro' +
      'r 17]] + BaseExceptionGroup 0 (2 sub-exceptions) [BaseExceptionGro' +
      'up 1 (1 sub-exception) [BaseExceptionGroup 2 (1 sub-exception) [Ba' +
      'seExceptionGroup 4 (1 sub-exception) [KeyboardInterrupt 5]]], Exce' +
      'ptionGroup 10 (2 sub-exceptions) [ExceptionGroup 11 (1 sub-excepti' +
      'on) [ExceptionGroup 12 (1 sub-exception) [IndexError 13]], LookupE' +
      'rror 18]]',
    '(I)|suppress|VOBG|None',
    '(L(O))|suppress|K|ExceptionGroup 0 (2 sub-exceptions) [LookupError' +
      ' 1, ExceptionGroup 2 (1 sub-exception) [OSError 3]]',
    '(KV)|suppress|OTG|None',
    '(II(I))|show|V|ExceptionGroup 0 (3 sub-exceptions) [IndexError 1, ' +
      'IndexError 2, ExceptionGroup 3 (1 sub-exception) [IndexError 4]]',
    '(O(IVII)K)|suppress|V|ExceptionGroup 0 (3 sub-exceptions) [OSError' +
      ' 1, ExceptionGroup 2 (3 sub-exceptions) [IndexError 3, IndexError ' +
      '5, IndexError 6], KeyError 8]',
    '((L)BI)|subgroup|O|None',
    '(K)|show|B|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(BT((K)(BT)))|subgroup|LTB|BaseExceptionGroup 0 (3 sub-exceptions)' +
      ' [KeyboardInterrupt 1, TypeError 2, BaseExceptionGroup 3 (2 sub-ex' +
      'ceptions) [ExceptionGroup 4 (1 sub-exception) [KeyError 5], BaseEx' +
      'ceptionGroup 7 (2 sub-exceptions) [KeyboardInterrupt 8, TypeError ' +
      '9]]]',
    '(OV)|subgroup|VI|ExceptionGroup 0 (1 sub-exception) [ValueError 2]',
    '(KO)|suppress|V|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, O' +
      'SError 2]',
    '(TB(I)B)|split|IBT|BaseExceptionGroup 0 (4 sub-exceptions) [TypeEr' +
      'ror 1, KeyboardInterrupt 2, ExceptionGroup 3 (1 sub-exception) [In' +
      'dexError 4], KeyboardInterrupt 6] + None',
    '(T(((VK))VTO)OL)|subgroup|LOK|ExceptionGroup 0 (3 sub-exceptions) ' +
      '[ExceptionGroup 2 (2 sub-exceptions) [ExceptionGroup 3 (1 sub-exce' +
      'ption) [ExceptionGroup 4 (1 sub-exception) [KeyError 6]], OSError ' +
      '11], OSError 13, LookupError 14]',
    '((OILI)OV(BV))|split|I|ExceptionGroup 0 (1 sub-exception) [Excepti' +
      'onGroup 1 (2 sub-exceptions) [IndexError 3, IndexError 5]] + BaseE' +
      'xceptionGroup 0 (4 sub-exceptions) [ExceptionGroup 1 (2 sub-except' +
      'ions) [OSError 2, LookupError 4], OSError 7, ValueError 8, BaseExc' +
      'eptionGroup 9 (2 sub-exceptions) [KeyboardInterrupt 10, ValueError' +
      ' 11]]',
    '((O)K(V)K)|show|OI|ExceptionGroup 0 (4 sub-exceptions) [ExceptionG' +
      'roup 1 (1 sub-exception) [OSError 2], KeyError 4, ExceptionGroup 5' +
      ' (1 sub-exception) [ValueError 6], KeyError 8]',
    '(KKOI)|show|K|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1, Key' +
      'Error 2, OSError 3, IndexError 4]',
    '(KI)|show|IKV|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, Ind' +
      'exError 2]',
    '(LLI)|split|VK|None + ExceptionGroup 0 (3 sub-exceptions) [LookupE' +
      'rror 1, LookupError 2, IndexError 3]',
    '((KV)(LLK))|split|LTO|ExceptionGroup 0 (2 sub-exceptions) [Excepti' +
      'onGroup 1 (1 sub-exception) [KeyError 2], ExceptionGroup 5 (3 sub-' +
      'exceptions) [LookupError 6, LookupError 7, KeyError 8]] + Exceptio' +
      'nGroup 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-exception) [Va' +
      'lueError 3]]',
    '((L))|subgroup|I|None',
    '(OB(B(LVK(T))IB)T)|show|T|BaseExceptionGroup 0 (4 sub-exceptions) ' +
      '[OSError 1, KeyboardInterrupt 2, BaseExceptionGroup 3 (4 sub-excep' +
      'tions) [KeyboardInterrupt 4, ExceptionGroup 5 (4 sub-exceptions) [' +
      'LookupError 6, ValueError 7, KeyError 8, ExceptionGroup 9 (1 sub-e' +
      'xception) [TypeError 10]], IndexError 13, KeyboardInterrupt 14], T' +
      'ypeError 16]',
    '(OI(L(OTBK)V)L)|split|VLB|BaseExceptionGroup 0 (3 sub-exceptions) ' +
      '[IndexError 2, BaseExceptionGroup 3 (3 sub-exceptions) [LookupErro' +
      'r 4, BaseExceptionGroup 5 (2 sub-exceptions) [KeyboardInterrupt 8,' +
      ' KeyError 9], ValueError 11], LookupError 13] + ExceptionGroup 0 (' +
      '2 sub-exceptions) [OSError 1, ExceptionGroup 3 (1 sub-exception) [' +
      'ExceptionGroup 5 (2 sub-exceptions) [OSError 6, TypeError 7]]]',
    '((((T)(KTIK)L)VL)L)|split|VL|ExceptionGroup 0 (2 sub-exceptions) [' +
      'ExceptionGroup 1 (3 sub-exceptions) [ExceptionGroup 2 (2 sub-excep' +
      'tions) [ExceptionGroup 6 (3 sub-exceptions) [KeyError 7, IndexErro' +
      'r 9, KeyError 10], LookupError 12], ValueError 14, LookupError 15]' +
      ', LookupError 17] + ExceptionGroup 0 (1 sub-exception) [ExceptionG' +
      'roup 1 (1 sub-exception) [ExceptionGroup 2 (2 sub-exceptions) [Exc' +
      'eptionGroup 3 (1 sub-exception) [TypeError 4], ExceptionGroup 6 (1' +
      ' sub-exception) [TypeError 8]]]]',
    '(TL)|subgroup|T|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '(V(((TIL))(VLK)BK)(OK))|split|VTB|BaseExceptionGroup 0 (2 sub-exce' +
      'ptions) [ValueError 1, BaseExceptionGroup 2 (3 sub-exceptions) [Ex' +
      'ceptionGroup 3 (1 sub-exception) [ExceptionGroup 4 (1 sub-exceptio' +
      'n) [TypeError 5]], ExceptionGroup 10 (1 sub-exception) [ValueError' +
      ' 11], KeyboardInterrupt 15]] + ExceptionGroup 0 (2 sub-exceptions)' +
      ' [ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 3 (1 sub-exc' +
      'eption) [ExceptionGroup 4 (2 sub-exceptions) [IndexError 6, Lookup' +
      'Error 7]], ExceptionGroup 10 (2 sub-exceptions) [LookupError 12, K' +
      'eyError 13], KeyError 16], ExceptionGroup 18 (2 sub-exceptions) [O' +
      'SError 19, KeyError 20]]',
    '(O(OT(O)I)(K)(TB))|suppress|B|ExceptionGroup 0 (4 sub-exceptions) ' +
      '[OSError 1, ExceptionGroup 2 (4 sub-exceptions) [OSError 3, TypeEr' +
      'ror 4, ExceptionGroup 5 (1 sub-exception) [OSError 6], IndexError ' +
      '8], ExceptionGroup 10 (1 sub-exception) [KeyError 11], ExceptionGr' +
      'oup 13 (1 sub-exception) [TypeError 14]]',
    '(O(B)B)|split|TI|None + BaseExceptionGroup 0 (3 sub-exceptions) [O' +
      'SError 1, BaseExceptionGroup 2 (1 sub-exception) [KeyboardInterrup' +
      't 3], KeyboardInterrupt 5]',
    '(VL)|suppress|LBG|None',
    '(((TT)L(V(LBKB))))|split|TLO|ExceptionGroup 0 (1 sub-exception) [E' +
      'xceptionGroup 1 (3 sub-exceptions) [ExceptionGroup 2 (2 sub-except' +
      'ions) [TypeError 3, TypeError 4], LookupError 6, ExceptionGroup 7 ' +
      '(1 sub-exception) [ExceptionGroup 9 (2 sub-exceptions) [LookupErro' +
      'r 10, KeyError 12]]]] + BaseExceptionGroup 0 (1 sub-exception) [Ba' +
      'seExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup 7 (2 sub-' +
      'exceptions) [ValueError 8, BaseExceptionGroup 9 (2 sub-exceptions)' +
      ' [KeyboardInterrupt 11, KeyboardInterrupt 13]]]]',
    '(I)|split|KIO|ExceptionGroup 0 (1 sub-exception) [IndexError 1] + ' +
      'None',
    '(L(KKO)(TOIK)V)|split|I|ExceptionGroup 0 (1 sub-exception) [Except' +
      'ionGroup 7 (1 sub-exception) [IndexError 10]] + ExceptionGroup 0 (' +
      '4 sub-exceptions) [LookupError 1, ExceptionGroup 2 (3 sub-exceptio' +
      'ns) [KeyError 3, KeyError 4, OSError 5], ExceptionGroup 7 (3 sub-e' +
      'xceptions) [TypeError 8, OSError 9, KeyError 11], ValueError 13]',
    '(L(((I)IVO))VB)|subgroup|O|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception' +
      ') [OSError 9]]]',
    '((KV(TO(KV)))TT(T))|subgroup|LV|ExceptionGroup 0 (1 sub-exception)' +
      ' [ExceptionGroup 1 (3 sub-exceptions) [KeyError 2, ValueError 3, E' +
      'xceptionGroup 4 (1 sub-exception) [ExceptionGroup 7 (2 sub-excepti' +
      'ons) [KeyError 8, ValueError 9]]]]',
    '(O(I(K(TKL)(LVV)V))T)|split|O|ExceptionGroup 0 (1 sub-exception) [' +
      'OSError 1] + ExceptionGroup 0 (2 sub-exceptions) [ExceptionGroup 2' +
      ' (2 sub-exceptions) [IndexError 3, ExceptionGroup 4 (4 sub-excepti' +
      'ons) [KeyError 5, ExceptionGroup 6 (3 sub-exceptions) [TypeError 7' +
      ', KeyError 8, LookupError 9], ExceptionGroup 11 (3 sub-exceptions)' +
      ' [LookupError 12, ValueError 13, ValueError 14], ValueError 16]], ' +
      'TypeError 19]',
    '(LVT)|split|K|None + ExceptionGroup 0 (3 sub-exceptions) [LookupEr' +
      'ror 1, ValueError 2, TypeError 3]',
    '((O)O(L)L)|subgroup|OLT|ExceptionGroup 0 (4 sub-exceptions) [Excep' +
      'tionGroup 1 (1 sub-exception) [OSError 2], OSError 4, ExceptionGro' +
      'up 5 (1 sub-exception) [LookupError 6], LookupError 8]',
    '(T(V))|suppress|VBL|ExceptionGroup 0 (1 sub-exception) [TypeError ' +
      '1]',
    '((V(TVK)KI)(TTLI)VL)|show|KTL|ExceptionGroup 0 (4 sub-exceptions) ' +
      '[ExceptionGroup 1 (4 sub-exceptions) [ValueError 2, ExceptionGroup' +
      ' 3 (3 sub-exceptions) [TypeError 4, ValueError 5, KeyError 6], Key' +
      'Error 8, IndexError 9], ExceptionGroup 11 (4 sub-exceptions) [Type' +
      'Error 12, TypeError 13, LookupError 14, IndexError 15], ValueError' +
      ' 17, LookupError 18]',
    '((LVB(B(KO))))|show|BV|BaseExceptionGroup 0 (1 sub-exception) [Bas' +
      'eExceptionGroup 1 (4 sub-exceptions) [LookupError 2, ValueError 3,' +
      ' KeyboardInterrupt 4, BaseExceptionGroup 5 (2 sub-exceptions) [Key' +
      'boardInterrupt 6, ExceptionGroup 7 (2 sub-exceptions) [KeyError 8,' +
      ' OSError 9]]]]',
    '(OTL)|split|TLB|ExceptionGroup 0 (2 sub-exceptions) [TypeError 2, ' +
      'LookupError 3] + ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(ITIV)|suppress|LO|ExceptionGroup 0 (2 sub-exceptions) [TypeError ' +
      '2, ValueError 4]',
    '(I)|split|B|None + ExceptionGroup 0 (1 sub-exception) [IndexError ' +
      '1]',
    '((((KKLB)VL(OIB)))V)|suppress|IB|ExceptionGroup 0 (2 sub-exception' +
      's) [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (4 sub-ex' +
      'ceptions) [ExceptionGroup 3 (3 sub-exceptions) [KeyError 4, KeyErr' +
      'or 5, LookupError 6], ValueError 9, LookupError 10, ExceptionGroup' +
      ' 11 (1 sub-exception) [OSError 12]]], ValueError 18]',
    '((O(LV)(KV)(I))(T))|subgroup|V|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 3 (1 sub-exce' +
      'ption) [ValueError 5], ExceptionGroup 7 (1 sub-exception) [ValueEr' +
      'ror 9]]]',
    '(TK)|split|KLVG|ExceptionGroup 0 (2 sub-exceptions) [TypeError 1, ' +
      'KeyError 2] + None',
    '(LOB)|show|K|BaseExceptionGroup 0 (3 sub-exceptions) [LookupError ' +
      '1, OSError 2, KeyboardInterrupt 3]',
    '(T)|subgroup|T|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '(LVL)|suppress|KOB|ExceptionGroup 0 (3 sub-exceptions) [LookupErro' +
      'r 1, ValueError 2, LookupError 3]',
    '((TO))|suppress|O|ExceptionGroup 0 (1 sub-exception) [ExceptionGro' +
      'up 1 (1 sub-exception) [TypeError 2]]',
    '(B(((IO)O)))|suppress|VTL|BaseExceptionGroup 0 (2 sub-exceptions) ' +
      '[KeyboardInterrupt 1, ExceptionGroup 2 (1 sub-exception) [Exceptio' +
      'nGroup 3 (2 sub-exceptions) [ExceptionGroup 4 (1 sub-exception) [O' +
      'SError 6], OSError 8]]]',
    '(BBL(KL))|suppress|TB|ExceptionGroup 0 (2 sub-exceptions) [LookupE' +
      'rror 3, ExceptionGroup 4 (2 sub-exceptions) [KeyError 5, LookupErr' +
      'or 6]]',
    '((VI)OV(TI(OK)O))|show|ITG|ExceptionGroup 0 (4 sub-exceptions) [Ex' +
      'ceptionGroup 1 (2 sub-exceptions) [ValueError 2, IndexError 3], OS' +
      'Error 5, ValueError 6, ExceptionGroup 7 (4 sub-exceptions) [TypeEr' +
      'ror 8, IndexError 9, ExceptionGroup 10 (2 sub-exceptions) [OSError' +
      ' 11, KeyError 12], OSError 14]]',
    '(OK)|split|IKV|ExceptionGroup 0 (1 sub-exception) [KeyError 2] + E' +
      'xceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(T(KT)KB)|split|L|ExceptionGroup 0 (2 sub-exceptions) [ExceptionGr' +
      'oup 2 (1 sub-exception) [KeyError 3], KeyError 6] + BaseExceptionG' +
      'roup 0 (3 sub-exceptions) [TypeError 1, ExceptionGroup 2 (1 sub-ex' +
      'ception) [TypeError 4], KeyboardInterrupt 7]',
    '((((IOLI))OKB)V)|split|KG|BaseExceptionGroup 0 (2 sub-exceptions) ' +
      '[BaseExceptionGroup 1 (4 sub-exceptions) [ExceptionGroup 2 (1 sub-' +
      'exception) [ExceptionGroup 3 (4 sub-exceptions) [IndexError 4, OSE' +
      'rror 5, LookupError 6, IndexError 7]], OSError 10, KeyError 11, Ke' +
      'yboardInterrupt 12], ValueError 14] + None',
    '(K)|show|B|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(ILI)|suppress|BL|None',
    '((KVOL)B(TKO(T)))|split|TILG|BaseExceptionGroup 0 (3 sub-exception' +
      's) [ExceptionGroup 1 (4 sub-exceptions) [KeyError 2, ValueError 3,' +
      ' OSError 4, LookupError 5], KeyboardInterrupt 7, ExceptionGroup 8 ' +
      '(4 sub-exceptions) [TypeError 9, KeyError 10, OSError 11, Exceptio' +
      'nGroup 12 (1 sub-exception) [TypeError 13]]] + None',
    '((((O)(TI)))K((T)))|show|LI|ExceptionGroup 0 (3 sub-exceptions) [E' +
      'xceptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (2 sub-excepti' +
      'ons) [ExceptionGroup 3 (1 sub-exception) [OSError 4], ExceptionGro' +
      'up 6 (2 sub-exceptions) [TypeError 7, IndexError 8]]], KeyError 12' +
      ', ExceptionGroup 13 (1 sub-exception) [ExceptionGroup 14 (1 sub-ex' +
      'ception) [TypeError 15]]]',
    '(B)|show|BTVG|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInte' +
      'rrupt 1]',
    '(TLKT)|show|O|ExceptionGroup 0 (4 sub-exceptions) [TypeError 1, Lo' +
      'okupError 2, KeyError 3, TypeError 4]',
    '(B((O)OI))|show|KL|BaseExceptionGroup 0 (2 sub-exceptions) [Keyboa' +
      'rdInterrupt 1, ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup' +
      ' 3 (1 sub-exception) [OSError 4], OSError 6, IndexError 7]]',
    '((K((L)O)(I)(TLIO)))|suppress|LV|ExceptionGroup 0 (1 sub-exception' +
      ') [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 3 (1 sub-ex' +
      'ception) [OSError 7], ExceptionGroup 12 (2 sub-exceptions) [TypeEr' +
      'ror 13, OSError 16]]]',
    '((V)L)|split|TK|None + ExceptionGroup 0 (2 sub-exceptions) [Except' +
      'ionGroup 1 (1 sub-exception) [ValueError 2], LookupError 4]',
    '(T(KTO)I)|show|LIO|ExceptionGroup 0 (3 sub-exceptions) [TypeError ' +
      '1, ExceptionGroup 2 (3 sub-exceptions) [KeyError 3, TypeError 4, O' +
      'SError 5], IndexError 7]',
    '(KBVV)|split|IOV|ExceptionGroup 0 (2 sub-exceptions) [ValueError 3' +
      ', ValueError 4] + BaseExceptionGroup 0 (2 sub-exceptions) [KeyErro' +
      'r 1, KeyboardInterrupt 2]',
    '(V(V)(T(IK(KVIL))OI))|suppress|BT|ExceptionGroup 0 (3 sub-exceptio' +
      'ns) [ValueError 1, ExceptionGroup 2 (1 sub-exception) [ValueError ' +
      '3], ExceptionGroup 5 (3 sub-exceptions) [ExceptionGroup 7 (3 sub-e' +
      'xceptions) [IndexError 8, KeyError 9, ExceptionGroup 10 (4 sub-exc' +
      'eptions) [KeyError 11, ValueError 12, IndexError 13, LookupError 1' +
      '4]], OSError 17, IndexError 18]]',
    '(I((OK(OV))B)VO)|split|VT|ExceptionGroup 0 (2 sub-exceptions) [Exc' +
      'eptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception' +
      ') [ExceptionGroup 6 (1 sub-exception) [ValueError 8]]], ValueError' +
      ' 13] + BaseExceptionGroup 0 (3 sub-exceptions) [IndexError 1, Base' +
      'ExceptionGroup 2 (2 sub-exceptions) [ExceptionGroup 3 (3 sub-excep' +
      'tions) [OSError 4, KeyError 5, ExceptionGroup 6 (1 sub-exception) ' +
      '[OSError 7]], KeyboardInterrupt 11], OSError 14]',
    '(I(ITLV)T)|subgroup|OVI|ExceptionGroup 0 (2 sub-exceptions) [Index' +
      'Error 1, ExceptionGroup 2 (2 sub-exceptions) [IndexError 3, ValueE' +
      'rror 6]]',
    '(L(I)OV)|split|IV|ExceptionGroup 0 (2 sub-exceptions) [ExceptionGr' +
      'oup 2 (1 sub-exception) [IndexError 3], ValueError 6] + ExceptionG' +
      'roup 0 (2 sub-exceptions) [LookupError 1, OSError 5]',
    '((L((LT))(I(VBO)))(L))|show|KVO|BaseExceptionGroup 0 (2 sub-except' +
      'ions) [BaseExceptionGroup 1 (3 sub-exceptions) [LookupError 2, Exc' +
      'eptionGroup 3 (1 sub-exception) [ExceptionGroup 4 (2 sub-exception' +
      's) [LookupError 5, TypeError 6]], BaseExceptionGroup 9 (2 sub-exce' +
      'ptions) [IndexError 10, BaseExceptionGroup 11 (3 sub-exceptions) [' +
      'ValueError 12, KeyboardInterrupt 13, OSError 14]]], ExceptionGroup' +
      ' 18 (1 sub-exception) [LookupError 19]]',
    '(L)|suppress|VBG|None',
    '(VIT)|split|B|None + ExceptionGroup 0 (3 sub-exceptions) [ValueErr' +
      'or 1, IndexError 2, TypeError 3]',
    '((VLV)T((IK)TT)I)|suppress|B|ExceptionGroup 0 (4 sub-exceptions) [' +
      'ExceptionGroup 1 (3 sub-exceptions) [ValueError 2, LookupError 3, ' +
      'ValueError 4], TypeError 6, ExceptionGroup 7 (3 sub-exceptions) [E' +
      'xceptionGroup 8 (2 sub-exceptions) [IndexError 9, KeyError 10], Ty' +
      'peError 12, TypeError 13], IndexError 15]',
    '(TO(K)B)|subgroup|LG|BaseExceptionGroup 0 (4 sub-exceptions) [Type' +
      'Error 1, OSError 2, ExceptionGroup 3 (1 sub-exception) [KeyError 4' +
      '], KeyboardInterrupt 6]',
    '(OIBL)|split|I|ExceptionGroup 0 (1 sub-exception) [IndexError 2] +' +
      ' BaseExceptionGroup 0 (3 sub-exceptions) [OSError 1, KeyboardInter' +
      'rupt 3, LookupError 4]',
    '((B)(IK)V)|split|B|BaseExceptionGroup 0 (1 sub-exception) [BaseExc' +
      'eptionGroup 1 (1 sub-exception) [KeyboardInterrupt 2]] + Exception' +
      'Group 0 (2 sub-exceptions) [ExceptionGroup 4 (2 sub-exceptions) [I' +
      'ndexError 5, KeyError 6], ValueError 8]',
    '(L((BL)))|suppress|OT|BaseExceptionGroup 0 (2 sub-exceptions) [Loo' +
      'kupError 1, BaseExceptionGroup 2 (1 sub-exception) [BaseExceptionG' +
      'roup 3 (2 sub-exceptions) [KeyboardInterrupt 4, LookupError 5]]]',
    '(LB((O(OK)V)O))|show|IL|BaseExceptionGroup 0 (3 sub-exceptions) [L' +
      'ookupError 1, KeyboardInterrupt 2, ExceptionGroup 3 (2 sub-excepti' +
      'ons) [ExceptionGroup 4 (3 sub-exceptions) [OSError 5, ExceptionGro' +
      'up 6 (2 sub-exceptions) [OSError 7, KeyError 8], ValueError 10], O' +
      'SError 12]]',
    '(KV(V)(K((T)TKV)T))|split|TV|ExceptionGroup 0 (3 sub-exceptions) [' +
      'ValueError 2, ExceptionGroup 3 (1 sub-exception) [ValueError 4], E' +
      'xceptionGroup 6 (2 sub-exceptions) [ExceptionGroup 8 (3 sub-except' +
      'ions) [ExceptionGroup 9 (1 sub-exception) [TypeError 10], TypeErro' +
      'r 12, ValueError 14], TypeError 16]] + ExceptionGroup 0 (2 sub-exc' +
      'eptions) [KeyError 1, ExceptionGroup 6 (2 sub-exceptions) [KeyErro' +
      'r 7, ExceptionGroup 8 (1 sub-exception) [KeyError 13]]]',
    '((T)KK)|suppress|KTB|None',
    '((T))|suppress|L|ExceptionGroup 0 (1 sub-exception) [ExceptionGrou' +
      'p 1 (1 sub-exception) [TypeError 2]]',
    '(TO)|split|B|None + ExceptionGroup 0 (2 sub-exceptions) [TypeError' +
      ' 1, OSError 2]',
    '((I)KKV)|suppress|T|ExceptionGroup 0 (4 sub-exceptions) [Exception' +
      'Group 1 (1 sub-exception) [IndexError 2], KeyError 4, KeyError 5, ' +
      'ValueError 6]',
    '(LL(LO(O(LOL)(L))(KV)))|suppress|B|ExceptionGroup 0 (3 sub-excepti' +
      'ons) [LookupError 1, LookupError 2, ExceptionGroup 3 (4 sub-except' +
      'ions) [LookupError 4, OSError 5, ExceptionGroup 6 (3 sub-exception' +
      's) [OSError 7, ExceptionGroup 8 (3 sub-exceptions) [LookupError 9,' +
      ' OSError 10, LookupError 11], ExceptionGroup 13 (1 sub-exception) ' +
      '[LookupError 14]], ExceptionGroup 17 (2 sub-exceptions) [KeyError ' +
      '18, ValueError 19]]]',
    '(B((KK)K)BV)|split|IKBG|BaseExceptionGroup 0 (4 sub-exceptions) [K' +
      'eyboardInterrupt 1, ExceptionGroup 2 (2 sub-exceptions) [Exception' +
      'Group 3 (2 sub-exceptions) [KeyError 4, KeyError 5], KeyError 7], ' +
      'KeyboardInterrupt 9, ValueError 10] + None',
    '(B(((B))VV)IT)|split|LOK|ExceptionGroup 0 (1 sub-exception) [Index' +
      'Error 11] + BaseExceptionGroup 0 (3 sub-exceptions) [KeyboardInter' +
      'rupt 1, BaseExceptionGroup 2 (3 sub-exceptions) [BaseExceptionGrou' +
      'p 3 (1 sub-exception) [BaseExceptionGroup 4 (1 sub-exception) [Key' +
      'boardInterrupt 5]], ValueError 8, ValueError 9], TypeError 12]',
    '(KVLV)|split|VT|ExceptionGroup 0 (2 sub-exceptions) [ValueError 2,' +
      ' ValueError 4] + ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, ' +
      'LookupError 3]',
    '((KITO))|split|LO|ExceptionGroup 0 (1 sub-exception) [ExceptionGro' +
      'up 1 (3 sub-exceptions) [KeyError 2, IndexError 3, OSError 5]] + E' +
      'xceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-excepti' +
      'on) [TypeError 4]]',
    '((KT)KL)|show|OK|ExceptionGroup 0 (3 sub-exceptions) [ExceptionGro' +
      'up 1 (2 sub-exceptions) [KeyError 2, TypeError 3], KeyError 5, Loo' +
      'kupError 6]',
    '(BO)|suppress|VIB|ExceptionGroup 0 (1 sub-exception) [OSError 2]',
    '(TK((OB(K))(OB)V))|suppress|O|BaseExceptionGroup 0 (3 sub-exceptio' +
      'ns) [TypeError 1, KeyError 2, BaseExceptionGroup 3 (3 sub-exceptio' +
      'ns) [BaseExceptionGroup 4 (2 sub-exceptions) [KeyboardInterrupt 6,' +
      ' ExceptionGroup 7 (1 sub-exception) [KeyError 8]], BaseExceptionGr' +
      'oup 11 (1 sub-exception) [KeyboardInterrupt 13], ValueError 15]]',
    '(L)|suppress|OT|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '(O)|split|OI|ExceptionGroup 0 (1 sub-exception) [OSError 1] + None',
    '(TIV(LT))|show|VO|ExceptionGroup 0 (4 sub-exceptions) [TypeError 1' +
      ', IndexError 2, ValueError 3, ExceptionGroup 4 (2 sub-exceptions) ' +
      '[LookupError 5, TypeError 6]]',
    '(K)|subgroup|VG|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(L)|split|LO|ExceptionGroup 0 (1 sub-exception) [LookupError 1] + ' +
      'None',
    '(L(ILI)(VL))|show|BO|ExceptionGroup 0 (3 sub-exceptions) [LookupEr' +
      'ror 1, ExceptionGroup 2 (3 sub-exceptions) [IndexError 3, LookupEr' +
      'ror 4, IndexError 5], ExceptionGroup 7 (2 sub-exceptions) [ValueEr' +
      'ror 8, LookupError 9]]',
    '(TLV)|split|LKB|ExceptionGroup 0 (1 sub-exception) [LookupError 2]' +
      ' + ExceptionGroup 0 (2 sub-exceptions) [TypeError 1, ValueError 3]',
    '(IKL)|show|LK|ExceptionGroup 0 (3 sub-exceptions) [IndexError 1, K' +
      'eyError 2, LookupError 3]',
    '(T(OKV)KO)|suppress|B|ExceptionGroup 0 (4 sub-exceptions) [TypeErr' +
      'or 1, ExceptionGroup 2 (3 sub-exceptions) [OSError 3, KeyError 4, ' +
      'ValueError 5], KeyError 7, OSError 8]',
    '(((V))K)|split|KI|ExceptionGroup 0 (1 sub-exception) [KeyError 6] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-exce' +
      'ption) [ExceptionGroup 2 (1 sub-exception) [ValueError 3]]]',
    '((LIKL))|suppress|O|ExceptionGroup 0 (1 sub-exception) [ExceptionG' +
      'roup 1 (4 sub-exceptions) [LookupError 2, IndexError 3, KeyError 4' +
      ', LookupError 5]]',
    '(BTTV)|subgroup|IOB|BaseExceptionGroup 0 (1 sub-exception) [Keyboa' +
      'rdInterrupt 1]',
    '(((B)B)I)|suppress|VOI|BaseExceptionGroup 0 (1 sub-exception) [Bas' +
      'eExceptionGroup 1 (2 sub-exceptions) [BaseExceptionGroup 2 (1 sub-' +
      'exception) [KeyboardInterrupt 3], KeyboardInterrupt 5]]',
    '(((O))VL)|subgroup|IB|None',
    '(LV)|suppress|OI|ExceptionGroup 0 (2 sub-exceptions) [LookupError ' +
      '1, ValueError 2]',
    '((TIT)((L)T((TTT)(L)BV)K)K)|suppress|L|BaseExceptionGroup 0 (2 sub' +
      '-exceptions) [ExceptionGroup 1 (2 sub-exceptions) [TypeError 2, Ty' +
      'peError 4], BaseExceptionGroup 6 (2 sub-exceptions) [TypeError 10,' +
      ' BaseExceptionGroup 11 (3 sub-exceptions) [ExceptionGroup 12 (3 su' +
      'b-exceptions) [TypeError 13, TypeError 14, TypeError 15], Keyboard' +
      'Interrupt 20, ValueError 21]]]',
    '((TO)(T))|subgroup|TIK|ExceptionGroup 0 (2 sub-exceptions) [Except' +
      'ionGroup 1 (1 sub-exception) [TypeError 2], ExceptionGroup 5 (1 su' +
      'b-exception) [TypeError 6]]',
    '((I)((L(VTBL)TO)O((TTO)IB))B((OII)))|subgroup|K|None',
    '(IOO((LLKV)V(ILB)))|split|V|ExceptionGroup 0 (1 sub-exception) [Ex' +
      'ceptionGroup 4 (2 sub-exceptions) [ExceptionGroup 5 (1 sub-excepti' +
      'on) [ValueError 9], ValueError 11]] + BaseExceptionGroup 0 (4 sub-' +
      'exceptions) [IndexError 1, OSError 2, OSError 3, BaseExceptionGrou' +
      'p 4 (2 sub-exceptions) [ExceptionGroup 5 (3 sub-exceptions) [Looku' +
      'pError 6, LookupError 7, KeyError 8], BaseExceptionGroup 12 (3 sub' +
      '-exceptions) [IndexError 13, LookupError 14, KeyboardInterrupt 15]' +
      ']]',
    '(O)|split|LTK|None + ExceptionGroup 0 (1 sub-exception) [OSError 1' +
      ']',
    '((VL((LKO)(VKK))))|split|O|ExceptionGroup 0 (1 sub-exception) [Exc' +
      'eptionGroup 1 (1 sub-exception) [ExceptionGroup 4 (1 sub-exception' +
      ') [ExceptionGroup 5 (1 sub-exception) [OSError 8]]]] + ExceptionGr' +
      'oup 0 (1 sub-exception) [ExceptionGroup 1 (3 sub-exceptions) [Valu' +
      'eError 2, LookupError 3, ExceptionGroup 4 (2 sub-exceptions) [Exce' +
      'ptionGroup 5 (2 sub-exceptions) [LookupError 6, KeyError 7], Excep' +
      'tionGroup 10 (3 sub-exceptions) [ValueError 11, KeyError 12, KeyEr' +
      'ror 13]]]]',
    '((OL)KT)|suppress|ITV|ExceptionGroup 0 (2 sub-exceptions) [Excepti' +
      'onGroup 1 (2 sub-exceptions) [OSError 2, LookupError 3], KeyError ' +
      '5]',
    '(LV)|suppress|T|ExceptionGroup 0 (2 sub-exceptions) [LookupError 1' +
      ', ValueError 2]',
    '(TK((OT(L)(TV))))|show|T|ExceptionGroup 0 (3 sub-exceptions) [Type' +
      'Error 1, KeyError 2, ExceptionGroup 3 (1 sub-exception) [Exception' +
      'Group 4 (4 sub-exceptions) [OSError 5, TypeError 6, ExceptionGroup' +
      ' 7 (1 sub-exception) [LookupError 8], ExceptionGroup 10 (2 sub-exc' +
      'eptions) [TypeError 11, ValueError 12]]]]',
    '(B)|split|BTI|BaseExceptionGroup 0 (1 sub-exception) [KeyboardInte' +
      'rrupt 1] + None',
    '(K)|show|T|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '((O(BKT)((KOT)K(VI)O)L))|suppress|O|BaseExceptionGroup 0 (1 sub-ex' +
      'ception) [BaseExceptionGroup 1 (3 sub-exceptions) [BaseExceptionGr' +
      'oup 3 (3 sub-exceptions) [KeyboardInterrupt 4, KeyError 5, TypeErr' +
      'or 6], ExceptionGroup 8 (3 sub-exceptions) [ExceptionGroup 9 (2 su' +
      'b-exceptions) [KeyError 10, TypeError 12], KeyError 14, ExceptionG' +
      'roup 15 (2 sub-exceptions) [ValueError 16, IndexError 17]], Lookup' +
      'Error 21]]',
    '((KOI)(BIL)(KT)(TVLB))|suppress|K|BaseExceptionGroup 0 (4 sub-exce' +
      'ptions) [ExceptionGroup 1 (2 sub-exceptions) [OSError 3, IndexErro' +
      'r 4], BaseExceptionGroup 6 (3 sub-exceptions) [KeyboardInterrupt 7' +
      ', IndexError 8, LookupError 9], ExceptionGroup 11 (1 sub-exception' +
      ') [TypeError 13], BaseExceptionGroup 15 (4 sub-exceptions) [TypeEr' +
      'ror 16, ValueError 17, LookupError 18, KeyboardInterrupt 19]]',
    '(O)|split|IB|None + ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(I(LV)TV)|suppress|OVT|ExceptionGroup 0 (2 sub-exceptions) [IndexE' +
      'rror 1, ExceptionGroup 2 (1 sub-exception) [LookupError 3]]',
    '((((TK)BB))((OLO)))|subgroup|T|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-excep' +
      'tion) [ExceptionGroup 3 (1 sub-exception) [TypeError 4]]]]',
    '(O(((VL)KB)II))|suppress|BK|ExceptionGroup 0 (2 sub-exceptions) [O' +
      'SError 1, ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 3 (1' +
      ' sub-exception) [ExceptionGroup 4 (2 sub-exceptions) [ValueError 5' +
      ', LookupError 6]], IndexError 11, IndexError 12]]',
    '(T(LKV))|split|L|ExceptionGroup 0 (1 sub-exception) [ExceptionGrou' +
      'p 2 (2 sub-exceptions) [LookupError 3, KeyError 4]] + ExceptionGro' +
      'up 0 (2 sub-exceptions) [TypeError 1, ExceptionGroup 2 (1 sub-exce' +
      'ption) [ValueError 5]]',
    '((OIT)IIB)|suppress|BO|ExceptionGroup 0 (3 sub-exceptions) [Except' +
      'ionGroup 1 (2 sub-exceptions) [IndexError 3, TypeError 4], IndexEr' +
      'ror 6, IndexError 7]',
    '(LL)|subgroup|IOT|None',
    '(T)|subgroup|VIO|None',
    '(T)|suppress|VO|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '(IV)|split|TKV|ExceptionGroup 0 (1 sub-exception) [ValueError 2] +' +
      ' ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(T)|show|TB|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '((V((BOOO))(LB))LLB)|suppress|ITL|BaseExceptionGroup 0 (2 sub-exce' +
      'ptions) [BaseExceptionGroup 1 (3 sub-exceptions) [ValueError 2, Ba' +
      'seExceptionGroup 3 (1 sub-exception) [BaseExceptionGroup 4 (4 sub-' +
      'exceptions) [KeyboardInterrupt 5, OSError 6, OSError 7, OSError 8]' +
      '], BaseExceptionGroup 11 (1 sub-exception) [KeyboardInterrupt 13]]' +
      ', KeyboardInterrupt 18]',
    '((T(KLO)LB)(I)((OT)(LV)KK)L)|suppress|OKI|BaseExceptionGroup 0 (3 ' +
      'sub-exceptions) [BaseExceptionGroup 1 (4 sub-exceptions) [TypeErro' +
      'r 2, ExceptionGroup 3 (1 sub-exception) [LookupError 5], LookupErr' +
      'or 8, KeyboardInterrupt 9], ExceptionGroup 14 (2 sub-exceptions) [' +
      'ExceptionGroup 15 (1 sub-exception) [TypeError 17], ExceptionGroup' +
      ' 19 (2 sub-exceptions) [LookupError 20, ValueError 21]], LookupErr' +
      'or 26]',
    '(KOTK)|suppress|I|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1,' +
      ' OSError 2, TypeError 3, KeyError 4]',
    '(OLK)|suppress|KBT|ExceptionGroup 0 (2 sub-exceptions) [OSError 1,' +
      ' LookupError 2]',
    '(T)|show|BG|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '((LI)TIO)|split|B|None + ExceptionGroup 0 (4 sub-exceptions) [Exce' +
      'ptionGroup 1 (2 sub-exceptions) [LookupError 2, IndexError 3], Typ' +
      'eError 5, IndexError 6, OSError 7]',
    '((TIT)T(KL(K(LBKI)(BOVK))K)V)|split|KIL|ExceptionGroup 0 (2 sub-ex' +
      'ceptions) [ExceptionGroup 1 (1 sub-exception) [IndexError 3], Exce' +
      'ptionGroup 7 (4 sub-exceptions) [KeyError 8, LookupError 9, Except' +
      'ionGroup 10 (3 sub-exceptions) [KeyError 11, ExceptionGroup 12 (3 ' +
      'sub-exceptions) [LookupError 13, KeyError 15, IndexError 16], Exce' +
      'ptionGroup 18 (1 sub-exception) [KeyError 22]], KeyError 25]] + Ba' +
      'seExceptionGroup 0 (4 sub-exceptions) [ExceptionGroup 1 (2 sub-exc' +
      'eptions) [TypeError 2, TypeError 4], TypeError 6, BaseExceptionGro' +
      'up 7 (1 sub-exception) [BaseExceptionGroup 10 (2 sub-exceptions) [' +
      'BaseExceptionGroup 12 (1 sub-exception) [KeyboardInterrupt 14], Ba' +
      'seExceptionGroup 18 (3 sub-exceptions) [KeyboardInterrupt 19, OSEr' +
      'ror 20, ValueError 21]]], ValueError 27]',
    '((B(V(OIL)L(O)))V)|split|VB|BaseExceptionGroup 0 (2 sub-exceptions' +
      ') [BaseExceptionGroup 1 (2 sub-exceptions) [KeyboardInterrupt 2, E' +
      'xceptionGroup 3 (1 sub-exception) [ValueError 4]], ValueError 16] ' +
      '+ ExceptionGroup 0 (1 sub-exception) [ExceptionGroup 1 (1 sub-exce' +
      'ption) [ExceptionGroup 3 (3 sub-exceptions) [ExceptionGroup 5 (3 s' +
      'ub-exceptions) [OSError 6, IndexError 7, LookupError 8], LookupErr' +
      'or 10, ExceptionGroup 11 (1 sub-exception) [OSError 12]]]]',
    '(LI(T((KIKB)VO)(L))I)|suppress|TLG|None',
    '(VT)|suppress|L|ExceptionGroup 0 (2 sub-exceptions) [ValueError 1,' +
      ' TypeError 2]',
    '((B)VT)|suppress|KIL|BaseExceptionGroup 0 (3 sub-exceptions) [Base' +
      'ExceptionGroup 1 (1 sub-exception) [KeyboardInterrupt 2], ValueErr' +
      'or 4, TypeError 5]',
    '((OV))|subgroup|IBK|None',
    '(L)|split|I|None + ExceptionGroup 0 (1 sub-exception) [LookupError' +
      ' 1]',
    '(I(OO))|suppress|KTL|ExceptionGroup 0 (1 sub-exception) [Exception' +
      'Group 2 (2 sub-exceptions) [OSError 3, OSError 4]]',
    '(T)|subgroup|LVT|ExceptionGroup 0 (1 sub-exception) [TypeError 1]',
    '(KOV)|split|OL|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, OS' +
      'Error 2] + ExceptionGroup 0 (1 sub-exception) [ValueError 3]',
    '(VI)|split|BI|ExceptionGroup 0 (1 sub-exception) [IndexError 2] + ' +
      'ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '(KT)|subgroup|BL|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(TTTK)|split|TLB|ExceptionGroup 0 (4 sub-exceptions) [TypeError 1,' +
      ' TypeError 2, TypeError 3, KeyError 4] + None',
    '(V)|subgroup|KBI|None',
    '(VLB)|suppress|KT|BaseExceptionGroup 0 (3 sub-exceptions) [ValueEr' +
      'ror 1, LookupError 2, KeyboardInterrupt 3]',
    '(K)|split|KTI|ExceptionGroup 0 (1 sub-exception) [KeyError 1] + No' +
      'ne',
    '(VVOL)|subgroup|TBL|ExceptionGroup 0 (1 sub-exception) [LookupErro' +
      'r 4]',
    '(K(B(VL(OBT)))((I(L)L(K))((LT)K)))|suppress|TV|BaseExceptionGroup ' +
      '0 (3 sub-exceptions) [KeyError 1, BaseExceptionGroup 2 (2 sub-exce' +
      'ptions) [KeyboardInterrupt 3, BaseExceptionGroup 4 (2 sub-exceptio' +
      'ns) [LookupError 6, BaseExceptionGroup 7 (2 sub-exceptions) [OSErr' +
      'or 8, KeyboardInterrupt 9]]], ExceptionGroup 14 (2 sub-exceptions)' +
      ' [ExceptionGroup 15 (4 sub-exceptions) [IndexError 16, ExceptionGr' +
      'oup 17 (1 sub-exception) [LookupError 18], LookupError 20, Excepti' +
      'onGroup 21 (1 sub-exception) [KeyError 22]], ExceptionGroup 25 (2 ' +
      'sub-exceptions) [ExceptionGroup 26 (1 sub-exception) [LookupError ' +
      '27], KeyError 30]]]',
    '(((K(LOVB)(IL))OK)IK)|subgroup|O|ExceptionGroup 0 (1 sub-exception' +
      ') [ExceptionGroup 1 (2 sub-exceptions) [ExceptionGroup 2 (1 sub-ex' +
      'ception) [ExceptionGroup 4 (1 sub-exception) [OSError 6]], OSError' +
      ' 15]]',
    '((LO(IVOO))(LIV)K(((VKKV)I)LI))|split|KLT|ExceptionGroup 0 (4 sub-' +
      'exceptions) [ExceptionGroup 1 (2 sub-exceptions) [LookupError 2, E' +
      'xceptionGroup 4 (1 sub-exception) [IndexError 5]], ExceptionGroup ' +
      '11 (2 sub-exceptions) [LookupError 12, IndexError 13], KeyError 16' +
      ', ExceptionGroup 17 (3 sub-exceptions) [ExceptionGroup 18 (2 sub-e' +
      'xceptions) [ExceptionGroup 19 (2 sub-exceptions) [KeyError 21, Key' +
      'Error 22], IndexError 25], LookupError 27, IndexError 28]] + Excep' +
      'tionGroup 0 (3 sub-exceptions) [ExceptionGroup 1 (2 sub-exceptions' +
      ') [OSError 3, ExceptionGroup 4 (3 sub-exceptions) [ValueError 6, O' +
      'SError 7, OSError 8]], ExceptionGroup 11 (1 sub-exception) [ValueE' +
      'rror 14], ExceptionGroup 17 (1 sub-exception) [ExceptionGroup 18 (' +
      '1 sub-exception) [ExceptionGroup 19 (2 sub-exceptions) [ValueError' +
      ' 20, ValueError 23]]]]',
    '(TI(IOOL)O)|show|KVIG|ExceptionGroup 0 (4 sub-exceptions) [TypeErr' +
      'or 1, IndexError 2, ExceptionGroup 3 (4 sub-exceptions) [IndexErro' +
      'r 4, OSError 5, OSError 6, LookupError 7], OSError 9]',
    '(I((L)VOO)IT)|split|VL|ExceptionGroup 0 (3 sub-exceptions) [IndexE' +
      'rror 1, ExceptionGroup 2 (2 sub-exceptions) [ExceptionGroup 3 (1 s' +
      'ub-exception) [LookupError 4], ValueError 6], IndexError 10] + Exc' +
      'eptionGroup 0 (2 sub-exceptions) [ExceptionGroup 2 (2 sub-exceptio' +
      'ns) [OSError 7, OSError 8], TypeError 11]',
    '(OO(K(L)K))|split|VT|None + ExceptionGroup 0 (3 sub-exceptions) [O' +
      'SError 1, OSError 2, ExceptionGroup 3 (3 sub-exceptions) [KeyError' +
      ' 4, ExceptionGroup 5 (1 sub-exception) [LookupError 6], KeyError 8' +
      ']]',
    '(V)|show|TVBG|ExceptionGroup 0 (1 sub-exception) [ValueError 1]',
    '(I)|suppress|OT|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '((L(O(KB)(OBT))K)I)|subgroup|TBI|BaseExceptionGroup 0 (2 sub-excep' +
      'tions) [BaseExceptionGroup 1 (1 sub-exception) [BaseExceptionGroup' +
      ' 3 (2 sub-exceptions) [BaseExceptionGroup 5 (1 sub-exception) [Key' +
      'boardInterrupt 7], BaseExceptionGroup 9 (2 sub-exceptions) [Keyboa' +
      'rdInterrupt 11, TypeError 12]]], IndexError 17]',
    '(I)|split|KB|None + ExceptionGroup 0 (1 sub-exception) [IndexError' +
      ' 1]',
    '(O((V)))|suppress|O|ExceptionGroup 0 (1 sub-exception) [ExceptionG' +
      'roup 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception) [Valu' +
      'eError 4]]]',
    '(I((VT(K)L)(IOI)(V)O)(LT((IL)KB)((OOOO)))T)|suppress|LIT|BaseExcep' +
      'tionGroup 0 (2 sub-exceptions) [ExceptionGroup 2 (4 sub-exceptions' +
      ') [ExceptionGroup 3 (1 sub-exception) [ValueError 4], ExceptionGro' +
      'up 11 (1 sub-exception) [OSError 13], ExceptionGroup 16 (1 sub-exc' +
      'eption) [ValueError 17], OSError 19], BaseExceptionGroup 21 (2 sub' +
      '-exceptions) [BaseExceptionGroup 24 (1 sub-exception) [KeyboardInt' +
      'errupt 30], ExceptionGroup 32 (1 sub-exception) [ExceptionGroup 33' +
      ' (4 sub-exceptions) [OSError 34, OSError 35, OSError 36, OSError 3' +
      '7]]]]',
    '(I)|show|L|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(T)|subgroup|VO|None',
    '((((IOTI))OT(O(IITL)(TI))))|show|KL|ExceptionGroup 0 (1 sub-except' +
      'ion) [ExceptionGroup 1 (4 sub-exceptions) [ExceptionGroup 2 (1 sub' +
      '-exception) [ExceptionGroup 3 (4 sub-exceptions) [IndexError 4, OS' +
      'Error 5, TypeError 6, IndexError 7]], OSError 10, TypeError 11, Ex' +
      'ceptionGroup 12 (3 sub-exceptions) [OSError 13, ExceptionGroup 14 ' +
      '(4 sub-exceptions) [IndexError 15, IndexError 16, TypeError 17, Lo' +
      'okupError 18], ExceptionGroup 20 (2 sub-exceptions) [TypeError 21,' +
      ' IndexError 22]]]]',
    '((TLI)(VL))|split|VT|ExceptionGroup 0 (2 sub-exceptions) [Exceptio' +
      'nGroup 1 (1 sub-exception) [TypeError 2], ExceptionGroup 6 (1 sub-' +
      'exception) [ValueError 7]] + ExceptionGroup 0 (2 sub-exceptions) [' +
      'ExceptionGroup 1 (2 sub-exceptions) [LookupError 3, IndexError 4],' +
      ' ExceptionGroup 6 (1 sub-exception) [LookupError 8]]',
    '(K)|show|LOG|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(TOV)|suppress|IT|ExceptionGroup 0 (2 sub-exceptions) [OSError 2, ' +
      'ValueError 3]',
    '(VBK(((OV)(KOLI))(KT(TBK)T)))|split|I|ExceptionGroup 0 (1 sub-exce' +
      'ption) [ExceptionGroup 4 (1 sub-exception) [ExceptionGroup 5 (1 su' +
      'b-exception) [ExceptionGroup 10 (1 sub-exception) [IndexError 14]]' +
      ']] + BaseExceptionGroup 0 (4 sub-exceptions) [ValueError 1, Keyboa' +
      'rdInterrupt 2, KeyError 3, BaseExceptionGroup 4 (2 sub-exceptions)' +
      ' [ExceptionGroup 5 (2 sub-exceptions) [ExceptionGroup 6 (2 sub-exc' +
      'eptions) [OSError 7, ValueError 8], ExceptionGroup 10 (3 sub-excep' +
      'tions) [KeyError 11, OSError 12, LookupError 13]], BaseExceptionGr' +
      'oup 17 (4 sub-exceptions) [KeyError 18, TypeError 19, BaseExceptio' +
      'nGroup 20 (3 sub-exceptions) [TypeError 21, KeyboardInterrupt 22, ' +
      'KeyError 23], TypeError 25]]]',
    '(TK(O(VT)TI))|show|OT|ExceptionGroup 0 (3 sub-exceptions) [TypeErr' +
      'or 1, KeyError 2, ExceptionGroup 3 (4 sub-exceptions) [OSError 4, ' +
      'ExceptionGroup 5 (2 sub-exceptions) [ValueError 6, TypeError 7], T' +
      'ypeError 9, IndexError 10]]',
    '(OLLV)|split|BK|None + ExceptionGroup 0 (4 sub-exceptions) [OSErro' +
      'r 1, LookupError 2, LookupError 3, ValueError 4]',
    '(TI)|suppress|VO|ExceptionGroup 0 (2 sub-exceptions) [TypeError 1,' +
      ' IndexError 2]',
    '(KIL)|split|TOV|None + ExceptionGroup 0 (3 sub-exceptions) [KeyErr' +
      'or 1, IndexError 2, LookupError 3]',
    '((O(V)((LTOB))(IV)))|split|IOT|ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 1 (3 sub-exceptions) [OSError 2, ExceptionGroup 6 ' +
      '(1 sub-exception) [ExceptionGroup 7 (2 sub-exceptions) [TypeError ' +
      '9, OSError 10]], ExceptionGroup 14 (1 sub-exception) [IndexError 1' +
      '5]]] + BaseExceptionGroup 0 (1 sub-exception) [BaseExceptionGroup ' +
      '1 (3 sub-exceptions) [ExceptionGroup 3 (1 sub-exception) [ValueErr' +
      'or 4], BaseExceptionGroup 6 (1 sub-exception) [BaseExceptionGroup ' +
      '7 (2 sub-exceptions) [LookupError 8, KeyboardInterrupt 11]], Excep' +
      'tionGroup 14 (1 sub-exception) [ValueError 16]]]',
    '(I(V)OV)|subgroup|OT|ExceptionGroup 0 (1 sub-exception) [OSError 5' +
      ']',
    '(O)|split|O|ExceptionGroup 0 (1 sub-exception) [OSError 1] + None',
    '(OBKT)|suppress|TKI|BaseExceptionGroup 0 (2 sub-exceptions) [OSErr' +
      'or 1, KeyboardInterrupt 2]',
    '((OI(BB)T)(O)(VT))|split|VKO|ExceptionGroup 0 (3 sub-exceptions) [' +
      'ExceptionGroup 1 (1 sub-exception) [OSError 2], ExceptionGroup 10 ' +
      '(1 sub-exception) [OSError 11], ExceptionGroup 13 (1 sub-exception' +
      ') [ValueError 14]] + BaseExceptionGroup 0 (2 sub-exceptions) [Base' +
      'ExceptionGroup 1 (3 sub-exceptions) [IndexError 3, BaseExceptionGr' +
      'oup 4 (2 sub-exceptions) [KeyboardInterrupt 5, KeyboardInterrupt 6' +
      '], TypeError 8], ExceptionGroup 13 (1 sub-exception) [TypeError 15' +
      ']]',
    '(TO)|suppress|B|ExceptionGroup 0 (2 sub-exceptions) [TypeError 1, ' +
      'OSError 2]',
    '((B)BO)|show|B|BaseExceptionGroup 0 (3 sub-exceptions) [BaseExcept' +
      'ionGroup 1 (1 sub-exception) [KeyboardInterrupt 2], KeyboardInterr' +
      'upt 4, OSError 5]',
    '(TK)|subgroup|OLT|ExceptionGroup 0 (2 sub-exceptions) [TypeError 1' +
      ', KeyError 2]',
    '(ILOI)|suppress|L|ExceptionGroup 0 (1 sub-exception) [OSError 3]',
    '(L)|show|VTI|ExceptionGroup 0 (1 sub-exception) [LookupError 1]',
    '(OTB(L(K)KT))|show|VLK|BaseExceptionGroup 0 (4 sub-exceptions) [OS' +
      'Error 1, TypeError 2, KeyboardInterrupt 3, ExceptionGroup 4 (4 sub' +
      '-exceptions) [LookupError 5, ExceptionGroup 6 (1 sub-exception) [K' +
      'eyError 7], KeyError 9, TypeError 10]]',
    '(T((TV)VTO)(L((TOKO)OK)LT)L)|subgroup|K|ExceptionGroup 0 (1 sub-ex' +
      'ception) [ExceptionGroup 11 (1 sub-exception) [ExceptionGroup 13 (' +
      '2 sub-exceptions) [ExceptionGroup 14 (1 sub-exception) [KeyError 1' +
      '7], KeyError 21]]]',
    '((O)(VK))|show|OTL|ExceptionGroup 0 (2 sub-exceptions) [ExceptionG' +
      'roup 1 (1 sub-exception) [OSError 2], ExceptionGroup 4 (2 sub-exce' +
      'ptions) [ValueError 5, KeyError 6]]',
    '(L(I)(OLLL)K)|subgroup|VK|ExceptionGroup 0 (1 sub-exception) [KeyE' +
      'rror 11]',
    '(V((OV))(((LTL)KVV)(L(KKVI)T)(IO)T)(IO))|split|LVT|ExceptionGroup ' +
      '0 (4 sub-exceptions) [ValueError 1, ExceptionGroup 2 (1 sub-except' +
      'ion) [ExceptionGroup 3 (1 sub-exception) [ValueError 5]], Exceptio' +
      'nGroup 8 (4 sub-exceptions) [ExceptionGroup 9 (4 sub-exceptions) [' +
      'ExceptionGroup 10 (3 sub-exceptions) [LookupError 11, TypeError 12' +
      ', LookupError 13], KeyError 15, ValueError 16, ValueError 17], Exc' +
      'eptionGroup 19 (3 sub-exceptions) [LookupError 20, ExceptionGroup ' +
      '21 (4 sub-exceptions) [KeyError 22, KeyError 23, ValueError 24, In' +
      'dexError 25], TypeError 27], ExceptionGroup 29 (1 sub-exception) [' +
      'IndexError 30], TypeError 33], ExceptionGroup 35 (1 sub-exception)' +
      ' [IndexError 36]] + ExceptionGroup 0 (3 sub-exceptions) [Exception' +
      'Group 2 (1 sub-exception) [ExceptionGroup 3 (1 sub-exception) [OSE' +
      'rror 4]], ExceptionGroup 8 (1 sub-exception) [ExceptionGroup 29 (1' +
      ' sub-exception) [OSError 31]], ExceptionGroup 35 (1 sub-exception)' +
      ' [OSError 37]]',
    '(I((IT)KT((IBO)(LLO)BK))(((O)V(BLBT))(O)OV)(TTV((OLBI))))|split|OV' +
      '|ExceptionGroup 0 (3 sub-exceptions) [ExceptionGroup 2 (1 sub-exce' +
      'ption) [ExceptionGroup 9 (2 sub-exceptions) [ExceptionGroup 10 (1 ' +
      'sub-exception) [OSError 13], ExceptionGroup 15 (1 sub-exception) [' +
      'OSError 18]]], ExceptionGroup 24 (4 sub-exceptions) [ExceptionGrou' +
      'p 25 (2 sub-exceptions) [ExceptionGroup 26 (1 sub-exception) [OSEr' +
      'ror 27], ValueError 29], ExceptionGroup 37 (1 sub-exception) [OSEr' +
      'ror 38], OSError 40, ValueError 41], ExceptionGroup 43 (2 sub-exce' +
      'ptions) [ValueError 46, ExceptionGroup 47 (1 sub-exception) [Excep' +
      'tionGroup 48 (1 sub-exception) [OSError 49]]]] + BaseExceptionGrou' +
      'p 0 (4 sub-exceptions) [IndexError 1, BaseExceptionGroup 2 (4 sub-' +
      'exceptions) [ExceptionGroup 3 (2 sub-exceptions) [IndexError 4, Ty' +
      'peError 5], KeyError 7, TypeError 8, BaseExceptionGroup 9 (4 sub-e' +
      'xceptions) [BaseExceptionGroup 10 (2 sub-exceptions) [IndexError 1' +
      '1, KeyboardInterrupt 12], ExceptionGroup 15 (2 sub-exceptions) [Lo' +
      'okupError 16, LookupError 17], KeyboardInterrupt 20, KeyError 21]]' +
      ', BaseExceptionGroup 24 (1 sub-exception) [BaseExceptionGroup 25 (' +
      '1 sub-exception) [BaseExceptionGroup 30 (4 sub-exceptions) [Keyboa' +
      'rdInterrupt 31, LookupError 32, KeyboardInterrupt 33, TypeError 34' +
      ']]], BaseExceptionGroup 43 (3 sub-exceptions) [TypeError 44, TypeE' +
      'rror 45, BaseExceptionGroup 47 (1 sub-exception) [BaseExceptionGro' +
      'up 48 (3 sub-exceptions) [LookupError 50, KeyboardInterrupt 51, In' +
      'dexError 52]]]]',
    '(L((VLOL)OI)K)|suppress|OTI|ExceptionGroup 0 (3 sub-exceptions) [L' +
      'ookupError 1, ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3' +
      ' (3 sub-exceptions) [ValueError 4, LookupError 5, LookupError 7]],' +
      ' KeyError 12]',
    '(IV(LVK))|subgroup|KI|ExceptionGroup 0 (2 sub-exceptions) [IndexEr' +
      'ror 1, ExceptionGroup 3 (1 sub-exception) [KeyError 6]]',
    '((VO)(TK((K)TV)((VOLK)(I)(OLL)I))(V(TT)))|show|K|ExceptionGroup 0 ' +
      '(3 sub-exceptions) [ExceptionGroup 1 (2 sub-exceptions) [ValueErro' +
      'r 2, OSError 3], ExceptionGroup 5 (4 sub-exceptions) [TypeError 6,' +
      ' KeyError 7, ExceptionGroup 8 (3 sub-exceptions) [ExceptionGroup 9' +
      ' (1 sub-exception) [KeyError 10], TypeError 12, ValueError 13], Ex' +
      'ceptionGroup 15 (4 sub-exceptions) [ExceptionGroup 16 (4 sub-excep' +
      'tions) [ValueError 17, OSError 18, LookupError 19, KeyError 20], E' +
      'xceptionGroup 22 (1 sub-exception) [IndexError 23], ExceptionGroup' +
      ' 25 (3 sub-exceptions) [OSError 26, LookupError 27, LookupError 28' +
      '], IndexError 30]], ExceptionGroup 33 (2 sub-exceptions) [ValueErr' +
      'or 34, ExceptionGroup 35 (2 sub-exceptions) [TypeError 36, TypeErr' +
      'or 37]]]',
    '(V(((LIT)LVL)(L))K)|split|TBVG|ExceptionGroup 0 (3 sub-exceptions)' +
      ' [ValueError 1, ExceptionGroup 2 (2 sub-exceptions) [ExceptionGrou' +
      'p 3 (4 sub-exceptions) [ExceptionGroup 4 (3 sub-exceptions) [Looku' +
      'pError 5, IndexError 6, TypeError 7], LookupError 9, ValueError 10' +
      ', LookupError 11], ExceptionGroup 13 (1 sub-exception) [LookupErro' +
      'r 14]], KeyError 17] + None',
    '((KIV)T)|subgroup|LTO|ExceptionGroup 0 (2 sub-exceptions) [Excepti' +
      'onGroup 1 (2 sub-exceptions) [KeyError 2, IndexError 3], TypeError' +
      ' 6]',
    '((I((L)(KKL)I))(LTLV)(K))|split|K|ExceptionGroup 0 (2 sub-exceptio' +
      'ns) [ExceptionGroup 1 (1 sub-exception) [ExceptionGroup 3 (1 sub-e' +
      'xception) [ExceptionGroup 7 (2 sub-exceptions) [KeyError 8, KeyErr' +
      'or 9]]], ExceptionGroup 21 (1 sub-exception) [KeyError 22]] + Exce' +
      'ptionGroup 0 (2 sub-exceptions) [ExceptionGroup 1 (2 sub-exception' +
      's) [IndexError 2, ExceptionGroup 3 (3 sub-exceptions) [ExceptionGr' +
      'oup 4 (1 sub-exception) [LookupError 5], ExceptionGroup 7 (1 sub-e' +
      'xception) [LookupError 10], IndexError 12]], ExceptionGroup 15 (4 ' +
      'sub-exceptions) [LookupError 16, TypeError 17, LookupError 18, Val' +
      'ueError 19]]',
    '(((TLLL)KVL)V)|show|LVT|ExceptionGroup 0 (2 sub-exceptions) [Excep' +
      'tionGroup 1 (4 sub-exceptions) [ExceptionGroup 2 (4 sub-exceptions' +
      ') [TypeError 3, LookupError 4, LookupError 5, LookupError 6], KeyE' +
      'rror 8, ValueError 9, LookupError 10], ValueError 12]',
    '((((T)BKT)IO)O)|suppress|VIL|BaseExceptionGroup 0 (2 sub-exception' +
      's) [BaseExceptionGroup 1 (2 sub-exceptions) [BaseExceptionGroup 2 ' +
      '(3 sub-exceptions) [ExceptionGroup 3 (1 sub-exception) [TypeError ' +
      '4], KeyboardInterrupt 6, TypeError 8], OSError 11], OSError 13]',
    '(O(((L)LO)))|subgroup|LTBG|ExceptionGroup 0 (2 sub-exceptions) [OS' +
      'Error 1, ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (3 s' +
      'ub-exceptions) [ExceptionGroup 4 (1 sub-exception) [LookupError 5]' +
      ', LookupError 7, OSError 8]]]',
    '(TT)|split|O|None + ExceptionGroup 0 (2 sub-exceptions) [TypeError' +
      ' 1, TypeError 2]',
    '(KVKL)|subgroup|K|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1,' +
      ' KeyError 3]',
    '(LT)|subgroup|LIB|ExceptionGroup 0 (1 sub-exception) [LookupError ' +
      '1]',
    '(V(((IOB)L)VII)(((I)O))(L))|subgroup|O|ExceptionGroup 0 (2 sub-exc' +
      'eptions) [ExceptionGroup 2 (1 sub-exception) [ExceptionGroup 3 (1 ' +
      'sub-exception) [ExceptionGroup 4 (1 sub-exception) [OSError 6]]], ' +
      'ExceptionGroup 15 (1 sub-exception) [ExceptionGroup 16 (1 sub-exce' +
      'ption) [OSError 20]]]',
    '(K(O))|show|TB|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, Ex' +
      'ceptionGroup 2 (1 sub-exception) [OSError 3]]',
    '(KK(V)(V))|show|TB|ExceptionGroup 0 (4 sub-exceptions) [KeyError 1' +
      ', KeyError 2, ExceptionGroup 3 (1 sub-exception) [ValueError 4], E' +
      'xceptionGroup 6 (1 sub-exception) [ValueError 7]]',
    '(K)|show|OV|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(OLTL)|suppress|VLT|ExceptionGroup 0 (1 sub-exception) [OSError 1]',
    '(TIT)|suppress|TBK|ExceptionGroup 0 (1 sub-exception) [IndexError ' +
      '2]',
    '(K)|show|T|ExceptionGroup 0 (1 sub-exception) [KeyError 1]',
    '(KLK)|show|KT|ExceptionGroup 0 (3 sub-exceptions) [KeyError 1, Loo' +
      'kupError 2, KeyError 3]',
    '((V(B(VVO)))BK(O(B)((OTIB)(TVK))T))|subgroup|TL|ExceptionGroup 0 (' +
      '2 sub-exceptions) [KeyError 13, ExceptionGroup 14 (2 sub-exception' +
      's) [ExceptionGroup 19 (2 sub-exceptions) [ExceptionGroup 20 (2 sub' +
      '-exceptions) [TypeError 22, IndexError 23], ExceptionGroup 26 (2 s' +
      'ub-exceptions) [TypeError 27, KeyError 29]], TypeError 32]]',
    '((O(V)BB)V)|suppress|LV|BaseExceptionGroup 0 (1 sub-exception) [Ba' +
      'seExceptionGroup 1 (3 sub-exceptions) [OSError 2, KeyboardInterrup' +
      't 6, KeyboardInterrupt 7]]',
    '(ILO)|split|K|None + ExceptionGroup 0 (3 sub-exceptions) [IndexErr' +
      'or 1, LookupError 2, OSError 3]',
    '(K)|split|OVG|ExceptionGroup 0 (1 sub-exception) [KeyError 1] + No' +
      'ne',
    '((((TKKO)(TTV)(OK))TT(K(VBT)(OOOT)I))O)|suppress|IKT|BaseException' +
      'Group 0 (2 sub-exceptions) [BaseExceptionGroup 1 (2 sub-exceptions' +
      ') [ExceptionGroup 2 (3 sub-exceptions) [ExceptionGroup 3 (1 sub-ex' +
      'ception) [OSError 7], ExceptionGroup 9 (1 sub-exception) [ValueErr' +
      'or 12], ExceptionGroup 14 (1 sub-exception) [OSError 15]], BaseExc' +
      'eptionGroup 21 (2 sub-exceptions) [BaseExceptionGroup 23 (2 sub-ex' +
      'ceptions) [ValueError 24, KeyboardInterrupt 25], ExceptionGroup 28' +
      ' (3 sub-exceptions) [OSError 29, OSError 30, OSError 31]]], OSErro' +
      'r 37]',
    '(IKK)|subgroup|KOT|ExceptionGroup 0 (2 sub-exceptions) [KeyError 2' +
      ', KeyError 3]',
    '(KVLT)|subgroup|OV|ExceptionGroup 0 (1 sub-exception) [ValueError ' +
      '2]',
    '(I(T((V)OLT)TL)(L))|split|BVL|ExceptionGroup 0 (3 sub-exceptions) ' +
      '[IndexError 1, ExceptionGroup 2 (2 sub-exceptions) [ExceptionGroup' +
      ' 4 (2 sub-exceptions) [ExceptionGroup 5 (1 sub-exception) [ValueEr' +
      'ror 6], LookupError 9], LookupError 13], ExceptionGroup 15 (1 sub-' +
      'exception) [LookupError 16]] + ExceptionGroup 0 (1 sub-exception) ' +
      '[ExceptionGroup 2 (3 sub-exceptions) [TypeError 3, ExceptionGroup ' +
      '4 (2 sub-exceptions) [OSError 8, TypeError 10], TypeError 12]]',
    '(L)|split|OIL|ExceptionGroup 0 (1 sub-exception) [LookupError 1] +' +
      ' None',
    '(OVT)|show|VK|ExceptionGroup 0 (3 sub-exceptions) [OSError 1, Valu' +
      'eError 2, TypeError 3]',
    '(ITIT)|suppress|O|ExceptionGroup 0 (4 sub-exceptions) [IndexError ' +
      '1, TypeError 2, IndexError 3, TypeError 4]',
    '(I)|show|OIV|ExceptionGroup 0 (1 sub-exception) [IndexError 1]',
    '(OT)|suppress|LO|ExceptionGroup 0 (1 sub-exception) [TypeError 2]',
    '((L)OO(KTK))|subgroup|VK|ExceptionGroup 0 (1 sub-exception) [Excep' +
      'tionGroup 6 (2 sub-exceptions) [KeyError 7, KeyError 9]]',
    '(KK)|suppress|O|ExceptionGroup 0 (2 sub-exceptions) [KeyError 1, K' +
      'eyError 2]',
    '((T(TV(TOOO)O)B))|suppress|L|BaseExceptionGroup 0 (1 sub-exception' +
      ') [BaseExceptionGroup 1 (3 sub-exceptions) [TypeError 2, Exception' +
      'Group 3 (4 sub-exceptions) [TypeError 4, ValueError 5, ExceptionGr' +
      'oup 6 (4 sub-exceptions) [TypeError 7, OSError 8, OSError 9, OSErr' +
      'or 10], OSError 12], KeyboardInterrupt 14]]',
    '(VTO)|show|LTO|ExceptionGroup 0 (3 sub-exceptions) [ValueError 1, ' +
      'TypeError 2, OSError 3]',
    '(((OK)(K))K)|suppress|LK|ExceptionGroup 0 (1 sub-exception) [Excep' +
      'tionGroup 1 (1 sub-exception) [ExceptionGroup 2 (1 sub-exception) ' +
      '[OSError 3]]]');
